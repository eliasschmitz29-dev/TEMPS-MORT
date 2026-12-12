extends GutTest
## Armes du joueur (GDD §5) : tir, munitions, cadence, plombs, lancer, ramassage.

const PlayerScene: PackedScene = preload("res://scenes/player/player.tscn")
const PISTOL: WeaponData = preload("res://data/weapons/pistol.tres")
const SHOTGUN: WeaponData = preload("res://data/weapons/shotgun.tres")
const BOTTLE: WeaponData = preload("res://data/weapons/bottle.tres")

var _pool: ProjectilePool
var _player: Player
var _saved_scale: float = 1.0


func before_each() -> void:
	_saved_scale = Engine.time_scale
	Engine.time_scale = 1.0
	_pool = ProjectilePool.new()
	_pool.prewarm_count = 8
	add_child_autofree(_pool)
	_player = PlayerScene.instantiate() as Player
	add_child_autofree(_player)
	await wait_physics_frames(2)


func after_each() -> void:
	Engine.time_scale = _saved_scale
	for node: Node in get_tree().get_nodes_in_group(&"pickups"):
		node.queue_free()


func _active_bullets() -> Array[Bullet]:
	var out: Array[Bullet] = []
	for child: Node in _pool.get_children():
		var b := child as Bullet
		if b != null and b.active:
			out.append(b)
	return out


func test_data_files_are_consistent() -> void:
	assert_eq(PISTOL.max_ammo, 6, "pistolet : 6 balles (GDD §5)")
	assert_eq(SHOTGUN.max_ammo, 2, "fusil à pompe : 2 cartouches")
	assert_eq(SHOTGUN.pellets, 6, "fusil à pompe : 6 plombs")
	assert_false(BOTTLE.is_firearm(), "la bouteille ne tire pas, elle se lance")


func test_fire_consumes_ammo_and_launches_player_bullet() -> void:
	var holder: WeaponHolder = _player.weapon_holder
	holder.equip(PISTOL)
	assert_eq(holder.ammo, 6)
	assert_true(holder.fire(), "le tir part")
	assert_eq(holder.ammo, 5)
	var bullets := _active_bullets()
	assert_eq(bullets.size(), 1)
	if bullets.size() == 1:
		assert_eq(bullets[0].collision_mask, WeaponHolder.BULLET_MASK, "balle du joueur : monde + ennemis")
		assert_eq(bullets[0].shooter, _player)


func test_cooldown_blocks_an_immediate_second_shot() -> void:
	var holder: WeaponHolder = _player.weapon_holder
	holder.equip(PISTOL)
	assert_true(holder.fire())
	assert_false(holder.fire(), "cadence : pas de second tir dans la même image")
	assert_eq(holder.ammo, 5)


func test_empty_gun_does_not_fire() -> void:
	var holder: WeaponHolder = _player.weapon_holder
	holder.equip(PISTOL, 0)
	assert_false(holder.fire())
	assert_eq(_active_bullets().size(), 0)


func test_shotgun_fires_six_pellets_in_a_cone() -> void:
	var holder: WeaponHolder = _player.weapon_holder
	holder.equip(SHOTGUN)
	assert_true(holder.fire())
	var bullets := _active_bullets()
	assert_eq(bullets.size(), 6)
	var forward: Vector3 = -_player.camera.global_basis.z
	for b: Bullet in bullets:
		var angle: float = rad_to_deg(b.direction.angle_to(forward))
		assert_lt(angle, SHOTGUN.spread_degrees + 1.0, "plomb dans le cône (%.1f°)" % angle)


func test_fire_makes_time_flow_briefly() -> void:
	var tm: Node = get_tree().root.get_node("TimeManager")
	tm.call(&"begin_level")
	watch_signals(tm)
	_player.weapon_holder.equip(PISTOL)
	_player.weapon_holder.fire()
	tm.call(&"end_level")
	assert_signal_emitted(tm, "burst_started", "chaque tir déclenche une salve de temps")


func test_throw_spawns_a_moving_pickup_and_empties_hands() -> void:
	var holder: WeaponHolder = _player.weapon_holder
	holder.equip(PISTOL, 0)
	var pickup: WeaponPickup = holder.throw_weapon()
	assert_not_null(pickup)
	assert_false(holder.has_weapon(), "mains vides après le lancer")
	assert_true(pickup.thrown)
	assert_eq(pickup.ammo, 0, "l'arme lancée garde ses munitions (ici : vide)")
	assert_gt(pickup.linear_velocity.length(), 10.0, "l'arme part vite")
	assert_false(pickup.can_be_picked(), "pas de rattrapage instantané par le lanceur")


func test_pick_up_equips_with_remaining_ammo() -> void:
	var pickup := WeaponPickup.create(PISTOL, 3)
	add_child(pickup)
	pickup.global_position = _player.global_position + Vector3(0, 1, -1)
	await wait_physics_frames(1)
	_player.weapon_holder.pick_up(pickup)
	assert_eq(_player.weapon_holder.weapon, PISTOL)
	assert_eq(_player.weapon_holder.ammo, 3)
	assert_true(pickup.is_queued_for_deletion())


func test_candidate_is_the_pickup_in_front() -> void:
	var front := WeaponPickup.create(PISTOL, -1)
	add_child(front)
	front.freeze = true
	front.global_position = _player.camera.global_position - _player.camera.global_basis.z * 1.8
	var behind := WeaponPickup.create(SHOTGUN, -1)
	add_child(behind)
	behind.freeze = true
	behind.global_position = _player.camera.global_position + _player.camera.global_basis.z * 2.0
	_player.input_enabled = true
	await wait_physics_frames(2)
	assert_eq(_player.weapon_holder.candidate, front, "on ramasse ce qu'on regarde, pas ce qui est derrière")
