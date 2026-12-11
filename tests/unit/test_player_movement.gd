extends GutTest
## Le joueur échappe au ralenti (GDD §3.3) : sa vitesse, son saut et sa gravité
## sont identiques en temps RÉEL quelle que soit l'échelle de temps du monde.
## On utilise la vraie scène du joueur sur un vrai sol, et de vraies actions d'input.

const PlayerScene: PackedScene = preload("res://scenes/player/player.tscn")
const SCALES: Array[float] = [0.03, 0.5, 1.0]
const TICK_REAL: float = 1.0 / 60.0

var _saved_scale: float = 1.0
var _player: Player


func before_each() -> void:
	_saved_scale = Engine.time_scale
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 1, 400)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	add_child_autofree(floor_body)
	_player = PlayerScene.instantiate() as Player
	add_child_autofree(_player)
	_player.input_enabled = true


func after_each() -> void:
	for action: StringName in [&"move_forward", &"jump"]:
		Input.action_release(action)
	Engine.time_scale = _saved_scale


func _settle() -> void:
	await wait_physics_frames(10)


## Vitesse horizontale réelle mesurée sur [param ticks] ticks, après accélération.
func _measure_walk_speed(time_scale: float, ticks: int) -> float:
	Engine.time_scale = time_scale
	await _settle()
	Input.action_press(&"move_forward")
	await wait_physics_frames(20) # accélération (≈ 0,1 s réelle)
	# On compte les ticks réellement écoulés (wait_physics_frames peut en laisser
	# passer plus d'un par attente en headless).
	var start: Vector3 = _player.global_position
	var start_frame: int = Engine.get_physics_frames()
	await wait_physics_frames(ticks)
	var elapsed_ticks: int = Engine.get_physics_frames() - start_frame
	Input.action_release(&"move_forward")
	var moved: Vector3 = _player.global_position - start
	moved.y = 0.0
	return moved.length() / (float(elapsed_ticks) * TICK_REAL)


func test_walk_speed_is_real_at_every_time_scale() -> void:
	for s: float in SCALES:
		_player.global_position = Vector3.ZERO
		_player.real_velocity = Vector3.ZERO
		var speed: float = await _measure_walk_speed(s, 30)
		gut.p("échelle %.2f → vitesse réelle %.3f m/s" % [s, speed])
		assert_almost_eq(speed, _player.walk_speed, 0.1, "à l'échelle %.2f" % s)


func test_player_stops_crisply() -> void:
	Engine.time_scale = 0.03
	await _settle()
	Input.action_press(&"move_forward")
	await wait_physics_frames(30)
	Input.action_release(&"move_forward")
	await wait_physics_frames(8) # 8 ticks réels ≈ 0,13 s
	assert_almost_eq(_player.real_velocity.length(), 0.0, 0.01, "arrêt en moins de 0,15 s réelle")


func _measure_jump(time_scale: float) -> Dictionary:
	Engine.time_scale = time_scale
	_player.global_position = Vector3.ZERO
	_player.real_velocity = Vector3.ZERO
	await _settle()
	var base_y: float = _player.global_position.y
	Input.action_press(&"jump")
	await wait_physics_frames(1)
	Input.action_release(&"jump")
	var peak: float = 0.0
	var start_frame: int = Engine.get_physics_frames()
	for i: int in 240:
		await wait_physics_frames(1)
		peak = maxf(peak, _player.global_position.y - base_y)
		if i > 3 and _player.is_on_floor():
			break
	return {"peak": peak, "air_ticks": Engine.get_physics_frames() - start_frame}


func test_jump_height_and_airtime_identical_at_every_time_scale() -> void:
	var reference: Dictionary = {}
	for s: float in SCALES:
		var jump: Dictionary = await _measure_jump(s)
		gut.p("échelle %.2f → saut %.3f m, %d ticks en l'air" % [s, jump["peak"], jump["air_ticks"]])
		assert_almost_eq(float(jump["peak"]), _player.jump_height, 0.08, "hauteur à l'échelle %.2f" % s)
		if reference.is_empty():
			reference = jump
		else:
			assert_almost_eq(int(jump["air_ticks"]), int(reference["air_ticks"]), 3, "durée en l'air à l'échelle %.2f" % s)


func test_player_reports_movement_to_time_manager() -> void:
	# Le joueur doit rapporter une intensité de 1 en marchant (le TimeManager global est inactif ici).
	TimeManager.reset()
	Engine.time_scale = 1.0
	await _settle()
	Input.action_press(&"move_forward")
	await wait_physics_frames(3)
	assert_almost_eq(TimeManager.compute_target(), TimeManager.move_max_scale, 0.001)
	Input.action_release(&"move_forward")
	await wait_physics_frames(3)
	assert_almost_eq(TimeManager.compute_target(), TimeManager.min_scale, 0.001)


func test_bullet_hit_kills_player_and_disables_input() -> void:
	watch_signals(_player)
	_player.take_bullet_hit(null, Vector3.ZERO, Vector3.UP)
	assert_true(_player.is_dead)
	assert_false(_player.input_enabled)
	assert_signal_emitted(_player, "died")
	TimeManager.begin_level() # la mort a coupé le temps global : on le remet en état
	TimeManager.end_level()
