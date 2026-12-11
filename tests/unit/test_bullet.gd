extends GutTest
## Balles (GDD §5) : vitesse en temps monde, détection continue, dégâts.

const BulletScene: PackedScene = preload("res://scenes/projectiles/bullet.tscn")
const SLOW: float = 0.03
const SPEED: float = 25.0

var _saved_scale: float = 1.0


func before_each() -> void:
	_saved_scale = Engine.time_scale


func after_each() -> void:
	Engine.time_scale = _saved_scale


func _make_bullet() -> Bullet:
	var bullet: Bullet = BulletScene.instantiate() as Bullet
	add_child_autofree(bullet)
	return bullet


func _make_wall(z: float, thickness: float) -> StaticBody3D:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(10, 10, thickness)
	shape.shape = box
	wall.add_child(shape)
	wall.position = Vector3(0, 0, z)
	add_child_autofree(wall)
	return wall


func test_bullet_travels_three_percent_at_min_scale() -> void:
	var bullet: Bullet = _make_bullet()
	Engine.time_scale = SLOW
	await wait_physics_frames(2)
	bullet.launch(Vector3.ZERO, Vector3.FORWARD, SPEED, 1)
	var start: int = Engine.get_physics_frames()
	await wait_physics_frames(60)
	var ticks: int = Engine.get_physics_frames() - start
	var full_speed_distance: float = SPEED * float(ticks) / float(Engine.physics_ticks_per_second)
	var ratio: float = bullet.global_position.length() / full_speed_distance
	gut.p("balle : %.3f m en %d ticks réels à ×%.2f → ratio %.4f" % [bullet.global_position.length(), ticks, SLOW, ratio])
	assert_almost_eq(ratio, SLOW, SLOW * 0.05)


func test_bullet_at_full_speed_covers_its_speed_per_second() -> void:
	var bullet: Bullet = _make_bullet()
	Engine.time_scale = 1.0
	bullet.launch(Vector3.ZERO, Vector3.FORWARD, SPEED, 1)
	var start: int = Engine.get_physics_frames()
	await wait_physics_frames(60)
	var seconds: float = float(Engine.get_physics_frames() - start) / float(Engine.physics_ticks_per_second)
	assert_almost_eq(bullet.global_position.length(), SPEED * seconds, SPEED * 0.03)


func test_fast_bullet_never_tunnels_through_thin_wall() -> void:
	_make_wall(-5.0, 0.05)
	var bullet: Bullet = _make_bullet()
	Engine.time_scale = 1.0
	await wait_physics_frames(2)
	watch_signals(bullet)
	# 600 m/s : 10 m par tick, soit 200 fois l'épaisseur du mur.
	bullet.launch(Vector3.ZERO, Vector3.FORWARD, 600.0, 1)
	await wait_physics_frames(3)
	assert_signal_emitted(bullet, "expired", "la balle s'arrête sur le mur")
	assert_gt(bullet.global_position.z, -5.1, "elle n'est pas passée derrière")


func test_bullet_calls_take_bullet_hit_on_target() -> void:
	var target: StaticBody3D = _make_wall(-2.0, 0.5)
	target.set_script(load("res://tests/helpers/hit_recorder.gd"))
	var bullet: Bullet = _make_bullet()
	Engine.time_scale = 1.0
	await wait_physics_frames(2)
	bullet.launch(Vector3.ZERO, Vector3.FORWARD, SPEED, 1)
	await wait_physics_frames(12)
	assert_eq(target.get(&"hits"), 1)


func test_bullet_ignores_excluded_shooter() -> void:
	var shooter: StaticBody3D = _make_wall(-1.0, 0.5)
	var bullet: Bullet = _make_bullet()
	Engine.time_scale = 1.0
	await wait_physics_frames(2)
	watch_signals(bullet)
	bullet.launch(Vector3.ZERO, Vector3.FORWARD, SPEED, 1, [shooter.get_rid()])
	await wait_physics_frames(10)
	assert_signal_not_emitted(bullet, "expired")
	assert_lt(bullet.global_position.z, -2.0, "la balle traverse son propre tireur")
