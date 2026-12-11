extends GutTest
## SPIKE « règle de l'évidence » (phase 0) : on vérifie, dans la version de
## Godot réellement installée, les hypothèses sur lesquelles repose toute
## l'architecture du temps (§3.3) AVANT de construire le TimeManager.
##
## Hypothèses testées :
##  H1. Engine.time_scale réduit le delta passé à _physics_process.
##  H2. Un projectile déplacé par vitesse * delta parcourt ~3 % de la distance à 0,03.
##  H3. Un RigidBody3D (moteur physique) ralentit aussi d'environ 97 %.
##  H4. Un CharacterBody3D dont la vitesse est compensée par 1 / time_scale
##      conserve sa vitesse « réelle » (par tick physique) avec move_and_slide().
##  H5. Tween et Timer savent ignorer l'échelle de temps.
##
## Ces tests restent dans la suite : si une future version de Godot change ces
## comportements, on le saura immédiatement.

const SLOW_SCALE: float = 0.03
const TICKS: int = 30
const SPEED: float = 25.0 # m/s en temps monde (vitesse des balles, §3.5)
const PLAYER_SPEED: float = 5.0 # m/s (§3.4)
const TOLERANCE: float = 0.02 # 2 % d'écart relatif accepté

var _saved_scale: float = 1.0


## Projectile minimal : avance de SPEED * delta à chaque tick physique.
class DeltaMover:
	extends Node3D
	var speed: float = 0.0
	var deltas: Array[float] = []

	func _physics_process(delta: float) -> void:
		deltas.append(delta)
		position.z -= speed * delta


## Joueur minimal compensé : vitesse divisée par time_scale avant move_and_slide().
class CompensatedBody:
	extends CharacterBody3D
	var speed: float = 0.0
	var ticks: int = 0

	func _physics_process(_delta: float) -> void:
		var scale_now: float = maxf(Engine.time_scale, 0.0001)
		velocity = Vector3(0.0, 0.0, -speed / scale_now)
		move_and_slide()
		ticks += 1


func before_each() -> void:
	_saved_scale = Engine.time_scale


func after_each() -> void:
	Engine.time_scale = _saved_scale


## Distance attendue en temps monde pour `ticks` ticks à l'échelle donnée.
func _expected_distance(speed: float, ticks: int, scale: float) -> float:
	var tick_dt: float = 1.0 / float(Engine.physics_ticks_per_second)
	return speed * tick_dt * float(ticks) * scale


func test_h1_physics_delta_is_scaled() -> void:
	var mover := DeltaMover.new()
	add_child_autofree(mover)
	Engine.time_scale = SLOW_SCALE
	await wait_physics_frames(5)
	var tick_dt: float = 1.0 / float(Engine.physics_ticks_per_second)
	var last: float = mover.deltas[-1]
	assert_almost_eq(last, tick_dt * SLOW_SCALE, tick_dt * SLOW_SCALE * TOLERANCE,
		"delta physique attendu = (1/ticks) × time_scale")


func test_h2_projectile_travels_three_percent() -> void:
	var mover := DeltaMover.new()
	mover.speed = SPEED
	add_child_autofree(mover)
	Engine.time_scale = SLOW_SCALE
	await wait_physics_frames(2) # laisse le nouveau time_scale s'appliquer
	var start_z: float = mover.position.z
	var start_ticks: int = mover.deltas.size()
	await wait_physics_frames(TICKS)
	var ticks_done: int = mover.deltas.size() - start_ticks
	var travelled: float = start_z - mover.position.z
	var full_speed: float = _expected_distance(SPEED, ticks_done, 1.0)
	var ratio: float = travelled / full_speed
	gut.p("H2 : %d ticks, %.4f m parcourus, ratio %.4f (attendu %.2f)" % [ticks_done, travelled, ratio, SLOW_SCALE])
	assert_almost_eq(ratio, SLOW_SCALE, SLOW_SCALE * TOLERANCE)


func test_h3_rigidbody_is_slowed_by_physics_server() -> void:
	var body := RigidBody3D.new()
	body.gravity_scale = 0.0
	body.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	body.linear_damp = 0.0
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	body.add_child(shape)
	add_child_autofree(body)
	body.linear_velocity = Vector3(0.0, 0.0, -SPEED)
	Engine.time_scale = SLOW_SCALE
	await wait_physics_frames(2)
	var start_z: float = body.global_position.z
	await wait_physics_frames(TICKS)
	var travelled: float = start_z - body.global_position.z
	var ratio: float = travelled / _expected_distance(SPEED, TICKS, 1.0)
	gut.p("H3 [%s] : RigidBody3D %.4f m, ratio %.4f (attendu %.2f)" % [
		ProjectSettings.get_setting("physics/3d/physics_engine"), travelled, ratio, SLOW_SCALE])
	# Tolérance plus large : l'intégration du moteur physique peut décaler d'un tick.
	assert_almost_eq(ratio, SLOW_SCALE, SLOW_SCALE * 0.1)


func test_h4_compensated_character_keeps_real_speed() -> void:
	var body := CompensatedBody.new()
	body.speed = PLAYER_SPEED
	body.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.8
	capsule.radius = 0.35
	shape.shape = capsule
	body.add_child(shape)
	add_child_autofree(body)
	Engine.time_scale = SLOW_SCALE
	await wait_physics_frames(2)
	var start_z: float = body.global_position.z
	var start_ticks: int = body.ticks
	await wait_physics_frames(TICKS)
	var ticks_done: int = body.ticks - start_ticks
	var travelled: float = start_z - body.global_position.z
	# Vitesse réelle attendue : PLAYER_SPEED × durée réelle (ticks × 1/ticks_par_seconde).
	var expected: float = _expected_distance(PLAYER_SPEED, ticks_done, 1.0)
	gut.p("H4 : joueur compensé %.4f m en %d ticks (attendu %.4f m)" % [travelled, ticks_done, expected])
	assert_almost_eq(travelled, expected, expected * TOLERANCE)


func test_h5_tween_and_timer_can_ignore_time_scale() -> void:
	var tween: Tween = create_tween()
	tween.set_ignore_time_scale(true)
	tween.kill()
	pass_test("Tween.set_ignore_time_scale existe")
	var timer := Timer.new()
	timer.ignore_time_scale = true
	assert_true(timer.ignore_time_scale)
	timer.free()
	var scene_timer: SceneTreeTimer = get_tree().create_timer(1.0, true, false, true)
	assert_not_null(scene_timer, "create_timer(..., ignore_time_scale = true) disponible")
