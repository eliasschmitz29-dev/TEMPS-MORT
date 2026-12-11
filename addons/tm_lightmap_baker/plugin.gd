@tool
extends EditorPlugin
## Précalcul des lightmaps sans intervention humaine.
##
## Godot 4.8 ne propose le précalcul que dans l'éditeur (bouton « Bake Lightmaps »), via un
## périphérique Vulkan local, même pour un projet Compatibility. Ce plugin reste inerte, sauf si la
## variable d'environnement TM_BAKE_SCENES liste des scènes (séparées par « ; »). Il ouvre alors
## chacune, sélectionne son LightmapGI, presse le bouton de l'éditeur, enregistre la scène et quitte.
## Utilisation : tools/bake_lightmaps.sh res://chemin/scene.tscn [...]

const ENV_SCENES := "TM_BAKE_SCENES"
const BAKE_BUTTON_TEXT := "Bake Lightmaps"
const SETTLE_FRAMES := 30


func _enter_tree() -> void:
	var scenes := OS.get_environment(ENV_SCENES)
	if scenes.is_empty():
		return
	_bake_all.call_deferred(scenes.split(";", false))


func _bake_all(scenes: PackedStringArray) -> void:
	await _frames(SETTLE_FRAMES)
	var failures := 0
	for path: String in scenes:
		if not await _bake_scene(path):
			failures += 1
	print("TM_BAKE_DONE scenes=%d failures=%d" % [scenes.size(), failures])
	EditorInterface.get_base_control().get_tree().quit(1 if failures > 0 else 0)


func _bake_scene(path: String) -> bool:
	EditorInterface.open_scene_from_path(path)
	await _frames(SETTLE_FRAMES)
	var root := EditorInterface.get_edited_scene_root()
	if root == null or root.scene_file_path != path:
		printerr("TM_BAKE_FAIL %s : scène non ouverte" % path)
		return false
	var found := root.find_children("*", "LightmapGI", true, false)
	if found.is_empty():
		printerr("TM_BAKE_FAIL %s : aucun LightmapGI" % path)
		return false
	var lightmap := found[0] as LightmapGI
	EditorInterface.get_selection().clear()
	EditorInterface.get_selection().add_node(lightmap)
	EditorInterface.edit_node(lightmap)
	await _frames(5)

	var button := _find_bake_button()
	if button == null:
		printerr("TM_BAKE_FAIL %s : bouton « %s » introuvable" % [path, BAKE_BUTTON_TEXT])
		return false
	if button.disabled:
		printerr("TM_BAKE_FAIL %s : précalcul indisponible (%s)" % [path, button.tooltip_text])
		return false
	var started := Time.get_ticks_msec()
	button.pressed.emit()
	if lightmap.light_data == null:
		# Première fois : l'éditeur demande où enregistrer. On répond à sa place.
		var dialog := _find_file_dialog(button)
		if dialog == null:
			printerr("TM_BAKE_FAIL %s : pas de données et pas de boîte de dialogue" % path)
			return false
		dialog.hide()
		dialog.file_selected.emit(path.get_basename() + ".lmbake")
	if lightmap.light_data == null:
		printerr("TM_BAKE_FAIL %s : le précalcul n'a produit aucune donnée" % path)
		return false
	EditorInterface.save_scene()
	await _frames(5)
	print("TM_BAKE_OK %s ms=%d" % [path, Time.get_ticks_msec() - started])
	return true


func _find_bake_button() -> Button:
	for node: Node in EditorInterface.get_base_control().find_children("*", "Button", true, false):
		var button := node as Button
		if button.text == BAKE_BUTTON_TEXT:
			return button
	return null


func _find_file_dialog(button: Button) -> EditorFileDialog:
	for child: Node in button.get_children(true):
		if child is EditorFileDialog:
			return child as EditorFileDialog
	return null


func _frames(count: int) -> void:
	for i: int in count:
		await EditorInterface.get_base_control().get_tree().process_frame
