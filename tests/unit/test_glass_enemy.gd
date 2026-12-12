extends GutTest
## Ennemis en verre (GDD §6) : bris à la balle, désarmement, poing, télégraphie obligatoire.

const PlayerScene: PackedScene = preload("res://scenes/player/player.tscn")
const PISTOL: WeaponData = preload("res://data/weapons/pistol.tres")

var _field: ShardField
var _saved_scale: float = 1.0
var _telegraph_frame: int = -1
var _fire_frame: int = -1


func before_each() -> void:
	_saved_scale = Engine.time_scale
	Engine.time_scale = 1.0
	_telegraph_frame = -1
	_fire_frame = -1
	var floor_block := GreyboxBlock.new()
	floor_block.size = Vector3(60, 1, 60)
	add_child_autofree(floor_block)
	floor_block.position = Vector3(0, -0.5, 0)
	_field = ShardField.new()
	add_child_autofree(_field)
	var pool := ProjectilePool.new()
	pool.prewarm_count = 8
	add_child_autofree(pool)


func after_each() -> void:
	Engine.time_scale = _saved_scale
	for node: Node in get_tree().get_nodes_in_group(&"pickups"):
		node.queue_free()


func _spawn_enemy(weapon: WeaponData, pos: Vector3 = Vector3.ZERO) -> GlassEnemy:
	var enemy := GlassEnemy.new()
	enemy.start_weapon = weapon
	add_child_autofree(enemy)
	enemy.global_position = pos
	return enemy


func _pickups_with(weapon: WeaponData) -> int:
	var n: int = 0
	for node: Node in get_tree().get_nodes_in_group(&"pickups"):
		var p := node as WeaponPickup
		if p != null and p.weapon == weapon and not p.is_queued_for_deletion():
			n += 1
	return n


func test_bullet_shatters_into_shards_and_drops_weapon() -> void:
	var enemy := _spawn_enemy(PISTOL)
	await wait_physics_frames(1)
	watch_signals(enemy)
	enemy.take_bullet_hit(null, enemy.global_position + Vector3.UP, Vector3.BACK)
	assert_signal_emitted(enemy, "shattered")
	assert_false(enemy.is_alive())
	assert_eq(_field.active_count(), GlassEnemy.SHARD_COUNT, "le verre se brise en éclats (pool)")
	assert_eq(_pickups_with(PISTOL), 1, "l'arme tombe au sol, prête à être ramassée")


func test_shards_freeze_with_world_time() -> void:
	await wait_physics_frames(1)
	_field.burst(Vector3.ZERO, Vector3.FORWARD * 3.0, 10)
	Engine.time_scale = 0.03
	var first: Vector3 = _field.shard_position(0)
	await wait_physics_frames(10)
	var moved_slow: float = _field.shard_position(0).distance_to(first)
	Engine.time_scale = 1.0
	var second: Vector3 = _field.shard_position(0)
	await wait_physics_frames(10)
	var moved_fast: float = _field.shard_position(0).distance_to(second)
	assert_lt(moved_slow, moved_fast * 0.2, "au ralenti, les éclats restent suspendus (%.3f m contre %.3f m)" % [moved_slow, moved_fast])


func test_thrown_object_stuns_and_disarms() -> void:
	var enemy := _spawn_enemy(PISTOL)
	await wait_physics_frames(1)
	watch_signals(enemy)
	enemy.take_throw_hit(null)
	assert_eq(enemy.state, GlassEnemy.State.STUNNED)
	assert_null(enemy.weapon, "désarmé")
	assert_signal_emitted(enemy, "disarmed")
	assert_eq(_pickups_with(PISTOL), 1, "son arme part en l'air")


func test_two_punches_shatter() -> void:
	var enemy := _spawn_enemy(null)
	await wait_physics_frames(1)
	watch_signals(enemy)
	enemy.take_punch(null)
	assert_eq(enemy.state, GlassEnemy.State.STUNNED, "premier coup : étourdi")
	enemy.take_punch(null)
	assert_signal_emitted(enemy, "shattered", "second coup : brisé")


func _on_telegraph() -> void:
	if _telegraph_frame < 0:
		_telegraph_frame = Engine.get_physics_frames()


func _on_fired(_dir: Vector3) -> void:
	if _fire_frame < 0:
		_fire_frame = Engine.get_physics_frames()


func test_armed_enemy_always_telegraphs_before_shooting() -> void:
	var player: Player = PlayerScene.instantiate() as Player
	add_child_autofree(player)
	player.global_position = Vector3(0, 0, -9)
	var enemy := GlassEnemy.new()
	enemy.start_weapon = PISTOL
	enemy.start_alert = true
	enemy.reaction_time = 0.1
	enemy.telegraph_time = 0.4
	add_child_autofree(enemy)
	enemy.telegraph_started.connect(_on_telegraph)
	enemy.fired.connect(_on_fired)
	var start: int = Engine.get_physics_frames()
	while Engine.get_physics_frames() - start < 150 and _fire_frame < 0:
		await wait_physics_frames(1)
	assert_gt(_fire_frame, 0, "l'ennemi armé finit par tirer")
	assert_gt(_telegraph_frame, 0, "avec télégraphie")
	var waited: float = float(_fire_frame - _telegraph_frame) / float(Engine.physics_ticks_per_second)
	assert_gte(waited + 0.0001, enemy.telegraph_time, "télégraphie complète avant le tir (%.3f s)" % waited)


func test_unarmed_recruit_rushes_and_strikes_after_windup() -> void:
	var player: Player = PlayerScene.instantiate() as Player
	add_child_autofree(player)
	player.global_position = Vector3(0, 0, -5)
	var enemy := GlassEnemy.new()
	enemy.start_alert = true
	enemy.reaction_time = 0.1
	add_child_autofree(enemy)
	enemy.telegraph_started.connect(_on_telegraph)
	var start: int = Engine.get_physics_frames()
	while Engine.get_physics_frames() - start < 240 and not player.is_dead:
		await wait_physics_frames(1)
	assert_true(player.is_dead, "la recrue rejoint le joueur et frappe")
	assert_gt(_telegraph_frame, 0, "le coup est annoncé (bras levé, verre qui blanchit)")
