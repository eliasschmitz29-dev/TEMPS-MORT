extends GutTest
## Règle de lisibilité (GDD §6) : aucune balle ne part sans télégraphie complète.
## On observe une tourelle réelle pendant plusieurs tirs et on mesure, en ticks
## physiques, le temps monde écoulé entre l'apparition du laser et le tir.

const TurretScene: PackedScene = preload("res://scenes/props/test_turret.tscn")
const PlayerScene: PackedScene = preload("res://scenes/player/player.tscn")

var _saved_scale: float = 1.0
var _telegraph_frame: int = -1
var _durations: Array[float] = []
var _shots_without_telegraph: int = 0


func before_each() -> void:
	_saved_scale = Engine.time_scale
	_durations.clear()
	_telegraph_frame = -1
	_shots_without_telegraph = 0


func after_each() -> void:
	Engine.time_scale = _saved_scale


func _on_telegraph_started() -> void:
	_telegraph_frame = Engine.get_physics_frames()


func _on_fired(_bullet: Bullet) -> void:
	if _telegraph_frame < 0:
		_shots_without_telegraph += 1
		return
	var frames: int = Engine.get_physics_frames() - _telegraph_frame
	_durations.append(float(frames) / float(Engine.physics_ticks_per_second) * Engine.time_scale)
	_telegraph_frame = -1


func _run_turret(time_scale: float, seconds_world: float) -> TestTurret:
	Engine.time_scale = time_scale
	var pool := ProjectilePool.new()
	pool.prewarm_count = 8
	add_child_autofree(pool)
	var player: Player = PlayerScene.instantiate() as Player
	add_child_autofree(player)
	player.global_position = Vector3(0, 0, -30) # hors de portée des balles pendant le test
	var turret: TestTurret = TurretScene.instantiate() as TestTurret
	turret.initial_delay_jitter = 0.0
	turret.fire_interval = 0.3
	turret.telegraph_time = 0.4
	turret.telegraph_started.connect(_on_telegraph_started)
	turret.fired.connect(_on_fired)
	add_child_autofree(turret)
	var ticks: int = ceili(seconds_world / time_scale * Engine.physics_ticks_per_second)
	var start: int = Engine.get_physics_frames()
	while Engine.get_physics_frames() - start < ticks:
		await wait_physics_frames(1)
	return turret


func test_every_shot_is_preceded_by_full_telegraph() -> void:
	var turret: TestTurret = await _run_turret(1.0, 3.0)
	gut.p("télégraphies mesurées (s monde) : %s" % [_durations])
	assert_gt(_durations.size(), 2, "plusieurs tirs observés")
	assert_eq(_shots_without_telegraph, 0, "aucun tir sans télégraphie")
	for d: float in _durations:
		assert_gte(d + 0.0001, turret.telegraph_time, "télégraphie %.3f s ≥ %.3f s" % [d, turret.telegraph_time])
	TimeManager.reset()


func test_telegraph_is_in_world_time_so_slow_motion_stretches_it() -> void:
	# À ×0,25, la même télégraphie dure 4 fois plus longtemps en temps réel :
	# le joueur qui reste immobile a tout le temps de la voir venir.
	await _run_turret(0.25, 1.5)
	assert_gt(_durations.size(), 0)
	for d: float in _durations:
		assert_almost_eq(d, 0.4, 0.05, "durée monde inchangée par le ralenti")
	TimeManager.reset()
