extends SceneTree
## Analyse statique de tous les scripts du projet, dans le contexte complet
## (autoloads et class_name connus), hors addons tiers.
## Les erreurs de compilation sont imprimées par Godot sur stderr ; le script
## shell appelant les détecte. Ce script liste ce qu'il charge et compte les échecs.

const SKIP_DIRS: Array[String] = ["res://addons", "res://.godot", "res://build"]
const SELF_PATH: String = "res://tools/check_scripts.gd"


var _done: bool = false


## Exécuté à la première image : les autoloads sont alors enregistrés, ce qui
## n'est pas encore le cas pendant _init().
func _process(_delta: float) -> bool:
	if _done:
		return true
	_done = true
	_check_all()
	return false


func _check_all() -> void:
	var files: Array[String] = []
	_collect("res://", files)
	var failures: int = 0
	for path: String in files:
		var script: Script = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as Script
		if script == null or not script.can_instantiate() and not _is_abstract_ok(script):
			failures += 1
			printerr("CHECK_FAIL %s" % path)
	print("CHECK_DONE files=%d failures=%d" % [files.size(), failures])
	quit(1 if failures > 0 else 0)


func _is_abstract_ok(script: Script) -> bool:
	# Un script valide mais non instanciable (ex. classe abstraite) n'est pas une erreur.
	return script != null and script.get_instance_base_type() != &""


func _collect(dir_path: String, out: Array[String]) -> void:
	for skip: String in SKIP_DIRS:
		if dir_path.begins_with(skip):
			return
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return
	for sub: String in dir.get_directories():
		_collect(dir_path.path_join(sub), out)
	for file: String in dir.get_files():
		if file.ends_with(".gd") and dir_path.path_join(file) != SELF_PATH:
			out.append(dir_path.path_join(file))
