class_name Player
extends CharacterBody3D
## Joueur à la première personne (GDD §4).
##
## Le joueur ÉCHAPPE au ralenti du monde. Toute sa cinématique est calculée en
## unités RÉELLES (`real_velocity`, accélérations en m/s² réels), puis convertie
## juste avant move_and_slide() :
##     velocity = real_velocity × (1 / Engine.time_scale)
## move_and_slide() multiplie par le delta mis à l'échelle : le déplacement par
## tick est donc celui du temps réel. Après la collision, on reconvertit pour
## récupérer les composantes annulées par les murs, le sol ou le plafond.
## Vérifié par tests/unit/test_player_movement.gd.
##
## À chaque tick, le joueur rapporte son état au TimeManager : c'est ce qui fait
## avancer le temps du monde.

signal died

@export_group("Déplacement (unités réelles)")
@export var walk_speed: float = 5.0
## Accélération au sol (m/s²) : ~0,1 s pour atteindre la vitesse de marche.
@export var ground_acceleration: float = 50.0
## Décélération au sol (m/s²) : arrêt net, pour que l'immobilité soit précise.
@export var ground_deceleration: float = 70.0
@export var air_acceleration: float = 12.0
## Gravité (m/s²). Plus forte que 9,81 : saut plus sec et plus lisible.
@export var gravity: float = 20.0
@export var jump_height: float = 1.0

@export_group("Visée")
## Radians par pixel de souris.
@export var mouse_sensitivity: float = 0.0022
## Vitesse de rotation au stick (rad/s réelles) à pleine déflexion.
@export var pad_look_speed: float = 3.2
@export var invert_y: bool = false

## Chrome envoie parfois, au moment où la souris est capturée, un premier mouvement énorme et faux
## (la caméra « saute » vers le ciel). On ignore la souris pendant ce délai après la capture...
const CAPTURE_LOOK_GRACE_MS: int = 120
## ... et tout événement isolé plus grand que ceci (aucun geste réel n'y arrive en un événement).
const MAX_LOOK_EVENT_PX: float = 500.0

var _was_captured: bool = false
var _look_grace_until_ms: int = 0
@export_range(60.0, 89.9) var pitch_limit_degrees: float = 89.0

@export_group("Temps")
## Durée réelle de la salve de temps déclenchée par un saut.
@export var jump_time_burst: float = 0.2

## Désactivé tant que la partie n'a pas commencé, pendant la pause et après la mort.
var input_enabled: bool = false
var is_dead: bool = false
## Vrai après la victoire : les dernières balles en vol ne comptent plus.
var invulnerable: bool = false
## Vitesse en unités réelles (m/s), indépendante de l'échelle de temps.
var real_velocity: Vector3 = Vector3.ZERO

var _look_accumulated: float = 0.0

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var weapon_holder: WeaponHolder = $Head/Camera3D/WeaponHolder


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled or is_dead:
		return
	var motion := event as InputEventMouseMotion
	if motion != null and accept_look_event(motion.screen_relative, Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, Time.get_ticks_msec()):
		# screen_relative : non affecté par l'étirement de la fenêtre, donc la
		# sensibilité ne dépend pas de la résolution.
		var y_sign: float = -1.0 if invert_y else 1.0
		_apply_look(-motion.screen_relative.x * mouse_sensitivity,
			-motion.screen_relative.y * mouse_sensitivity * y_sign)


## Filtre des mouvements de souris : vrai si celui-ci doit tourner la caméra.
func accept_look_event(relative: Vector2, captured: bool, now_ms: int) -> bool:
	if captured != _was_captured:
		_was_captured = captured
		if captured:
			_look_grace_until_ms = now_ms + CAPTURE_LOOK_GRACE_MS
	if not captured or now_ms < _look_grace_until_ms:
		return false
	return relative.length() <= MAX_LOOK_EVENT_PX


func _physics_process(delta: float) -> void:
	var real_dt: float = TimeManager.real_delta(delta)
	var move_input: Vector2 = Vector2.ZERO
	if input_enabled and not is_dead:
		move_input = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
		_process_pad_look(real_dt)
		if is_on_floor() and Input.is_action_just_pressed(&"jump"):
			real_velocity.y = sqrt(2.0 * gravity * jump_height)
			TimeManager.burst(jump_time_burst)

	var intensity: float = clampf(move_input.length(), 0.0, 1.0)
	_update_real_velocity(move_input, real_dt)

	# Conversion réel → monde, déplacement, puis retour en réel.
	var factor: float = TimeManager.world_to_real_factor()
	velocity = real_velocity * factor
	move_and_slide()
	real_velocity = velocity / factor

	var look_speed: float = _look_accumulated / maxf(real_dt, 1e-4)
	_look_accumulated = 0.0
	if not is_dead:
		TimeManager.report_player_state(intensity, look_speed, not is_on_floor())


## Point d'entrée des projectiles (voir Bullet). Une balle = la mort (GDD §4).
func take_bullet_hit(_bullet: Node, _hit_position: Vector3, _hit_normal: Vector3) -> void:
	die()


func die() -> void:
	if is_dead or invulnerable:
		return
	is_dead = true
	input_enabled = false
	real_velocity = Vector3.ZERO
	TimeManager.cut_on_death()
	died.emit()


## Position visée par les tireurs : le haut du torse.
func get_aim_point() -> Vector3:
	return global_position + Vector3.UP * 1.35


func _update_real_velocity(move_input: Vector2, real_dt: float) -> void:
	var wish: Vector3 = global_basis * Vector3(move_input.x, 0.0, move_input.y)
	wish.y = 0.0
	if wish.length_squared() > 1.0:
		wish = wish.normalized()
	var target: Vector3 = wish * walk_speed
	var horizontal := Vector3(real_velocity.x, 0.0, real_velocity.z)
	var rate: float
	if is_on_floor():
		rate = ground_acceleration if target.length_squared() > 0.0001 else ground_deceleration
	else:
		rate = air_acceleration
	horizontal = horizontal.move_toward(target, rate * real_dt)
	var vertical: float = real_velocity.y
	if is_on_floor() and vertical < 0.0:
		vertical = 0.0
	elif not is_on_floor():
		vertical -= gravity * real_dt
	real_velocity = Vector3(horizontal.x, vertical, horizontal.z)


func _process_pad_look(real_dt: float) -> void:
	var stick: Vector2 = Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
	if stick == Vector2.ZERO:
		return
	var y_sign: float = -1.0 if invert_y else 1.0
	_apply_look(-stick.x * pad_look_speed * real_dt, -stick.y * pad_look_speed * real_dt * y_sign)


func _apply_look(yaw: float, pitch: float) -> void:
	rotate_y(yaw)
	var limit: float = deg_to_rad(pitch_limit_degrees)
	head.rotation.x = clampf(head.rotation.x + pitch, -limit, limit)
	_look_accumulated += Vector2(yaw, pitch).length()
