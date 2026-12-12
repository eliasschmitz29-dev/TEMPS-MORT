extends GutTest
## Campagne V2 express : les niveaux existent, se chargent, se gagnent et s'enchaînent.

var _saved_bench: bool = false


func before_each() -> void:
	var overlay: Node = get_tree().root.get_node("DebugOverlay")
	_saved_bench = overlay.get(&"bench_mode")
	# Banc d'essai : pas d'écran de départ (l'arbre ne se met pas en pause pendant le test).
	overlay.set(&"bench_mode", true)


func after_each() -> void:
	get_tree().root.get_node("DebugOverlay").set(&"bench_mode", _saved_bench)
	get_tree().paused = false
	get_tree().root.get_node("TimeManager").call(&"end_level")


func test_campaign_levels_load_with_required_nodes() -> void:
	assert_eq(Campaign.LEVELS.size(), 3)
	for path: String in Campaign.LEVELS:
		var packed := load(path) as PackedScene
		assert_not_null(packed, "chargeable : %s" % path)
		if packed == null:
			continue
		var level := packed.instantiate()
		assert_true(level is LevelController, "%s : racine LevelController" % path)
		assert_not_null(level.get_node_or_null("Player"), "%s : joueur" % path)
		assert_not_null(level.get_node_or_null("Hud"), "%s : HUD" % path)
		assert_gt(level.get_node("Enemies").get_child_count(), 1, "%s : des ennemis" % path)
		level.free()


func test_campaign_order() -> void:
	assert_eq(Campaign.next_of(Campaign.LEVELS[0]), Campaign.LEVELS[1])
	assert_eq(Campaign.next_of(Campaign.LEVELS[2]), "", "le dernier niveau n'a pas de suivant")
	assert_eq(Campaign.next_of("res://scenes/levels/level_test.tscn"), "", "le niveau de test est hors campagne")


func test_clearing_all_enemies_wins_the_level() -> void:
	var level := (load(Campaign.LEVELS[0]) as PackedScene).instantiate() as LevelController
	add_child_autofree(level)
	await wait_physics_frames(2)
	var total: int = level.enemies_left()
	assert_eq(total, 3, "niveau 1 : trois ennemis")
	assert_eq(level.hud.enemies_text(), "VERRE RESTANT  3 / 3")
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as GlassEnemy
		if enemy != null:
			enemy.shatter()
	assert_eq(level.enemies_left(), 0)
	assert_true(level.player.invulnerable, "après la victoire, une balle perdue ne tue plus")
	await wait_seconds(LevelController.WIN_SCREEN_DELAY + 0.4)
	assert_eq(level.state, LevelController.State.WON, "écran de victoire")


func test_navigation_mesh_is_baked_at_load() -> void:
	var level := (load(Campaign.LEVELS[1]) as PackedScene).instantiate() as LevelController
	add_child_autofree(level)
	await wait_physics_frames(2)
	var region := level.get_node("Nav") as NavigationRegion3D
	assert_gt(region.navigation_mesh.get_polygon_count(), 10, "maillage de navigation calculé au chargement")


func test_recruits_find_a_path_to_the_player() -> void:
	var level := (load(Campaign.LEVELS[2]) as PackedScene).instantiate() as LevelController
	add_child_autofree(level)
	await wait_physics_frames(2)
	level.player.invulnerable = true
	# Temps normal pour ce test (sinon le TimeManager fige le monde : le joueur ne bouge pas).
	get_tree().root.get_node("TimeManager").call(&"end_level")
	var recruits: Array[GlassEnemy] = []
	var start_dist: Array[float] = []
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e := node as GlassEnemy
		if e != null and e.weapon != null:
			# Les tireurs sont retirés : leurs balles (tir ami) pourraient briser une recrue en route.
			e.queue_free()
		elif e != null:
			e.hear_noise(level.player.global_position)
			recruits.append(e)
			start_dist.append(e.global_position.distance_to(level.player.global_position))
	assert_gt(recruits.size(), 0, "le bar a des recrues à mains nues")
	var start: int = Engine.get_physics_frames()
	while Engine.get_physics_frames() - start < 180:
		await wait_physics_frames(1)
	for i: int in recruits.size():
		assert_true(is_instance_valid(recruits[i]), "recrue %d intacte" % i)
		if not is_instance_valid(recruits[i]):
			continue
		var d: float = recruits[i].global_position.distance_to(level.player.global_position)
		assert_lt(d, start_dist[i] - 3.0, "la recrue %d contourne le décor et se rapproche (%.1f → %.1f m)" % [i, start_dist[i], d])
