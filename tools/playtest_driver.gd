extends Node
## Partie scriptée dans le VRAI rendu (Xvfb + OpenGL) : enchaîne les actions d'un joueur et capture
## les moments clés, HUD compris. Sert de preuve que la boucle de jeu fonctionne de bout en bout
## (ramasser, tirer, balle figée, bris du verre, victoire), pas seulement le décor.
##
## Lancé par tools/playtest_shots.gd (voir ce fichier pour l'usage).

const DEFAULT_DIR := "res://docs/captures/V2x/play/"

var _dir: String = DEFAULT_DIR
var _level: LevelController
var _shots: int = 0
var _log: PackedStringArray = PackedStringArray()


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--dir="):
			_dir = arg.trim_prefix("--dir=")
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	get_tree().root.get_node("DebugOverlay").set(&"bench_mode", true)
	_level = (load(Campaign.LEVELS[0]) as PackedScene).instantiate() as LevelController
	get_tree().root.add_child(_level)
	get_tree().current_scene = _level
	await _frames(20)
	var player: Player = _level.player
	var holder: WeaponHolder = player.weapon_holder
	# 1. Le joueur avance jusqu'à la console et regarde le pistolet : liseré + invite.
	player.global_position = Vector3(0.4, 0.0, -3.0)
	_look_at(player, Vector3(1.55, 0.95, -4.1))
	player.input_enabled = true
	await _frames(15)
	_check("objet visé", holder.candidate != null)
	await _shot("01_ramasser")
	holder.pick_up(holder.candidate)
	_check("pistolet en main", holder.weapon != null and holder.ammo == 6)
	await _frames(20)
	# 2. Il avance dans le couloir : la recrue derrière le pilastre se montre.
	player.global_position = Vector3(-0.6, 0.0, -10.5)
	var recruit: GlassEnemy = _level.get_node("Enemies/Glass00") as GlassEnemy
	recruit.global_position = Vector3(0.4, 0.0, -16.0)
	_look_at(player, recruit.global_position + Vector3.UP * 1.3)
	await _frames(10)
	await _shot("02_couloir_arme")
	# 3. Tir : la salve de temps lance la balle, puis le monde se refige (balle suspendue).
	holder.fire()
	await _real_wait(0.1)
	await _shot("03_balle_figee")
	# Le joueur bouge : le temps coule, la balle arrive, le verre éclate.
	await _flow_time(0.45)
	_check("recrue brisée", not is_instance_valid(recruit) or not recruit.is_alive())
	await _real_wait(0.05)
	await _shot("04_eclats_suspendus")
	await _flow_time(0.25)
	await _shot("05_eclats_retombent")
	# 4. Le palier du fond : le tireur télégraphie (laser + verre blanchi).
	player.global_position = Vector3(1.0, 0.0, -27.0)
	var shooter: GlassEnemy = _level.get_node("Enemies/Glass01") as GlassEnemy
	_look_at(player, shooter.global_position + Vector3.UP * 1.3)
	shooter.hear_noise(player.global_position)
	var telegraphed: bool = false
	for i: int in 120:
		await _flow_time(0.05)
		if shooter.state == GlassEnemy.State.AIM:
			telegraphed = true
			break
	_check("le tireur télégraphie", telegraphed)
	await _flow_time(0.25)
	await _shot("06_telegraphie")
	# 5. Riposte : on brise les deux derniers, puis l'écran de victoire. Le joueur scripté ne sait pas
	# esquiver : il est rendu invulnérable ici (la mort est couverte par tests/unit/test_glass_enemy.gd).
	player.invulnerable = true
	for enemy_name: String in ["Glass01", "Glass02"]:
		var e := _level.get_node_or_null("Enemies/" + enemy_name) as GlassEnemy
		if e != null and e.is_alive():
			_look_at(player, e.global_position + Vector3.UP * 1.3)
			await _real_wait(0.35)
			holder.fire()
			await _flow_time(0.5)
	_check("niveau terminé", _level.enemies_left() == 0)
	await _real_wait(LevelController.WIN_SCREEN_DELAY + 0.3)
	_check("écran de victoire", _level.state == LevelController.State.WON)
	await _shot("07_victoire")
	var ok: bool = true
	for line: String in _log:
		print(line)
		if line.begins_with("PLAYTEST_FAIL"):
			ok = false
	print("PLAYTEST_DONE shots=%d ok=%s" % [_shots, ok])
	get_tree().quit(0 if ok else 1)


func _check(label: String, cond: bool) -> void:
	_log.append("%s %s" % ["PLAYTEST_OK  " if cond else "PLAYTEST_FAIL", label])


func _look_at(player: Player, target: Vector3) -> void:
	var eye: Vector3 = player.camera.global_position
	var to: Vector3 = target - eye
	player.rotation.y = atan2(-to.x, -to.z)
	player.head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())


## Fait couler le temps du monde comme si le joueur bougeait, pendant [param seconds] réelles.
func _flow_time(seconds: float) -> void:
	var tm: Node = get_tree().root.get_node("TimeManager")
	tm.call(&"burst", seconds, 1.0)
	await _real_wait(seconds)


func _real_wait(seconds: float) -> void:
	var end: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _shot(label: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var image: Image = get_tree().root.get_texture().get_image()
	var path: String = "%s%s.png" % [_dir, label]
	image.save_png(path)
	_shots += 1
	print("PLAYTEST_SHOT %s scale=%.3f draw_calls=%d" % [path, Engine.time_scale,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
