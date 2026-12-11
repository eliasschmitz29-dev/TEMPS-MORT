extends SceneTree
## Outil de captures (prompt V2 §1.2).
##
## Charge chaque niveau, se place sur chaque nœud `Marker3D` nommé `Shot_*` et enregistre une image
## PNG dans `docs/captures/<phase>/<niveau>_<shot>.png`.
##
## Nécessite un vrai rendu (pas `--headless`). Dans le conteneur : `./tools/capture.sh <phase>`
## (Xvfb + OpenGL). Sur une machine avec écran :
##   godot --path . --rendering-driver opengl3 --resolution 1280x720 \
##         --script res://tools/capture_shots.gd -- --phase=V0
##
## Options (après `--`) :
##   --phase=<nom>        dossier de sortie (obligatoire)
##   --levels=a,b         noms de scènes à capturer (sans .tscn) ; par défaut tous les niveaux
##   --dir=res://…/        dossier des scènes (défaut : les niveaux) ; ex. les spikes de rendu
##   --settle=<images>    images rendues avant chaque capture (ombres, glow) ; défaut 12
##
## Un `Shot_*` peut porter une métadonnée `fov` (float, degrés) ; sinon FOV = DEFAULT_FOV.

const LEVELS_DIR := "res://scenes/levels/"
const OUTPUT_ROOT := "res://docs/captures/"
const SHOT_PREFIX := "Shot_"
const DEFAULT_FOV := 75.0
const DEFAULT_SETTLE_FRAMES := 12
## Images laissées au niveau pour finir son `_ready()` et figer le temps.
const LEVEL_WARMUP_FRAMES := 20

var _phase: String = ""
var _levels_dir: String = LEVELS_DIR
var _only_levels: PackedStringArray = PackedStringArray()
var _settle_frames: int = DEFAULT_SETTLE_FRAMES
var _saved: int = 0
var _failed: int = 0
## Mesures de rendu par vue, écrites dans metrics.json (lues par la page HTML).
var _metrics: Dictionary = {}


func _initialize() -> void:
	_parse_args()
	if _phase.is_empty():
		push_error("capture_shots : argument --phase=<nom> obligatoire")
		quit(2)
		return
	if DisplayServer.get_name() == "headless":
		push_error("capture_shots : rendu réel requis (pas --headless). Utiliser tools/capture.sh.")
		quit(2)
		return
	_run.call_deferred()


func _parse_args() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--phase="):
			_phase = arg.trim_prefix("--phase=")
		elif arg.begins_with("--levels="):
			_only_levels = arg.trim_prefix("--levels=").split(",", false)
		elif arg.begins_with("--dir="):
			_levels_dir = arg.trim_prefix("--dir=")
			if not _levels_dir.ends_with("/"):
				_levels_dir += "/"
		elif arg.begins_with("--settle="):
			_settle_frames = maxi(arg.trim_prefix("--settle=").to_int(), 1)


func _run() -> void:
	var out_dir := OUTPUT_ROOT + _phase + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	# Le mode banc d'essai saute l'écran de départ et la capture du pointeur.
	# Accès par chemin : ce script est compilé avant l'enregistrement des autoloads.
	_overlay().set("bench_mode", true)
	for level_name: String in _list_levels():
		await _capture_level(level_name, out_dir)
	var json := FileAccess.open(ProjectSettings.globalize_path(out_dir + "metrics.json"), FileAccess.WRITE)
	json.store_string(JSON.stringify({
		"phase": _phase,
		"adapter": RenderingServer.get_video_adapter_name(),
		"godot": Engine.get_version_info()["string"],
		"shots": _metrics,
	}, "\t"))
	json.close()
	print("CAPTURE_DONE phase=%s saved=%d failed=%d" % [_phase, _saved, _failed])
	quit(1 if _failed > 0 else 0)


func _list_levels() -> PackedStringArray:
	var names := PackedStringArray()
	for file: String in DirAccess.get_files_at(_levels_dir):
		if not file.ends_with(".tscn"):
			continue
		var level_name := file.get_basename()
		if _only_levels.is_empty() or _only_levels.has(level_name):
			names.append(level_name)
	names.sort()
	return names


func _capture_level(level_name: String, out_dir: String) -> void:
	var packed := load(_levels_dir + level_name + ".tscn") as PackedScene
	if packed == null:
		push_error("capture_shots : impossible de charger %s" % level_name)
		_failed += 1
		return
	var level := packed.instantiate()
	root.add_child(level)
	current_scene = level
	await _frames(LEVEL_WARMUP_FRAMES)
	_hide_ui(level)

	var shots := _find_shots(level)
	if shots.is_empty():
		push_warning("capture_shots : aucun %s* dans %s" % [SHOT_PREFIX, level_name])
	var camera := Camera3D.new()
	camera.near = 0.05
	camera.far = 500.0
	level.add_child(camera)

	for shot: Marker3D in shots:
		camera.global_transform = shot.global_transform
		camera.fov = float(shot.get_meta("fov", DEFAULT_FOV))
		camera.make_current()
		await _frames(_settle_frames)
		var image := root.get_texture().get_image()
		var file := "%s%s_%s.png" % [out_dir, level_name, shot.name.trim_prefix(SHOT_PREFIX).to_lower()]
		if image.save_png(ProjectSettings.globalize_path(file)) == OK:
			_saved += 1
			_metrics[file.get_file()] = _render_stats()
			print("CAPTURE_SAVED ", file)
		else:
			_failed += 1
			push_error("capture_shots : échec d'écriture de %s" % file)

	level.queue_free()
	current_scene = null
	await _frames(2)


func _find_shots(level: Node) -> Array[Marker3D]:
	var shots: Array[Marker3D] = []
	for node: Node in level.find_children(SHOT_PREFIX + "*", "Marker3D", true, false):
		shots.append(node as Marker3D)
	shots.sort_custom(func(a: Marker3D, b: Marker3D) -> bool: return String(a.name) < String(b.name))
	return shots


## Masque l'interface du niveau et l'overlay : une capture montre le monde, pas le HUD.
func _hide_ui(level: Node) -> void:
	for node: Node in level.find_children("*", "CanvasLayer", true, false):
		(node as CanvasLayer).visible = false
	(_overlay() as CanvasLayer).visible = false


## Statistiques de la dernière image rendue (draw calls, primitives = triangles, mémoire vidéo).
func _render_stats() -> Dictionary:
	return {
		"draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"primitives": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		"objects": int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		"video_mem_mb": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
		"texture_mem_mb": snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, 0.1),
		"physics_active": int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)),
	}


func _overlay() -> Node:
	return root.get_node("DebugOverlay")


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame
