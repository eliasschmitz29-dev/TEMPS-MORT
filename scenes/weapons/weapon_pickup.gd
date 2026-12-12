class_name WeaponPickup
extends RigidBody3D
## Arme ou objet au sol, en vol (lancé) ou éjecté d'un ennemi désarmé (GDD §5).
##
## C'est un corps physique du MONDE : il ralentit avec le temps, il se fige en l'air quand le
## joueur est immobile. Lancé sur un ennemi assez vite, il l'étourdit et le désarme.
## Le liseré lumineux pulse quand le joueur peut le ramasser (piloté par WeaponHolder).

## Émis quand l'objet lancé percute un ennemi.
signal thrown_hit(target: Node)

## Couches : pickups (6). Masque : monde (1) + ennemis (3) + pickups (6).
const LAYER_PICKUPS: int = 1 << 5
const MASK: int = 1 | (1 << 2) | (1 << 5)
## Vitesse minimale (m/s monde) pour qu'un objet lancé assomme un ennemi.
const STUN_MIN_SPEED: float = 4.0
## Après un lancer, l'objet ne peut pas être rattrapé tout de suite par le lanceur (ms réelles).
const REPICK_LOCK_MS: int = 250
const OUTLINE_IDLE: float = 0.35
const OUTLINE_FOCUS_MIN: float = 1.1
const OUTLINE_FOCUS_MAX: float = 2.6
const OUTLINE_SHADER: Shader = preload("res://shaders/pickup_outline.gdshader")

@export var weapon: WeaponData
## -1 = arme pleine.
@export var ammo: int = -1

var thrown: bool = false
var _lock_until_ms: int = 0
var _outline: ShaderMaterial
var _model: Node3D


## Crée un objet prêt à être ajouté à l'arbre.
static func create(data: WeaponData, ammo_left: int) -> WeaponPickup:
	var pickup := WeaponPickup.new()
	pickup.weapon = data
	pickup.ammo = ammo_left
	return pickup


func _ready() -> void:
	add_to_group(&"pickups")
	collision_layer = LAYER_PICKUPS
	collision_mask = MASK
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 4
	mass = 1.2
	angular_damp = 1.5
	if ammo < 0 and weapon != null:
		ammo = weapon.max_ammo
	_model = WeaponModel.build(weapon.model if weapon != null else WeaponData.Model.PISTOL)
	add_child(_model)
	_outline = ShaderMaterial.new()
	_outline.shader = OUTLINE_SHADER
	_outline.set_shader_parameter(&"intensity", OUTLINE_IDLE)
	WeaponModel.set_overlay(_model, _outline)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = _collision_size()
	shape.shape = box
	shape.position = Vector3(0, 0.03, -0.08) if weapon == null or weapon.model != WeaponData.Model.BOTTLE else Vector3.ZERO
	add_child(shape)
	body_entered.connect(_on_body_entered)


## Lance l'objet depuis [param origin] dans la direction [param dir] (vitesse en m/s monde).
func throw_from(origin: Vector3, dir: Vector3, speed: float) -> void:
	global_position = origin
	global_basis = Basis.looking_at(dir, Vector3.UP)
	linear_velocity = dir.normalized() * speed
	angular_velocity = global_basis.x * -9.0
	thrown = true
	_lock_until_ms = Time.get_ticks_msec() + REPICK_LOCK_MS


func can_be_picked() -> bool:
	return is_inside_tree() and Time.get_ticks_msec() >= _lock_until_ms


## Liseré : 0 = au repos, 1 = visé par le joueur (pulsation en temps réel).
func set_focus(focused: bool) -> void:
	var value: float = OUTLINE_IDLE
	if focused:
		var pulse: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.012)
		value = lerpf(OUTLINE_FOCUS_MIN, OUTLINE_FOCUS_MAX, pulse)
	_outline.set_shader_parameter(&"intensity", value)


func _on_body_entered(body: Node) -> void:
	if not thrown:
		return
	if body.has_method(&"take_throw_hit") and linear_velocity.length() >= STUN_MIN_SPEED:
		body.call(&"take_throw_hit", self)
		thrown_hit.emit(body)
		# L'objet rebondit mollement : il a fait son travail.
		linear_velocity *= -0.25
	thrown = false


func _collision_size() -> Vector3:
	if weapon == null:
		return Vector3(0.06, 0.15, 0.25)
	match weapon.model:
		WeaponData.Model.SHOTGUN:
			return Vector3(0.07, 0.12, 0.8)
		WeaponData.Model.BOTTLE:
			return Vector3(0.09, 0.3, 0.09)
	return Vector3(0.06, 0.15, 0.25)
