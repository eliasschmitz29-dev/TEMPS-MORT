extends SceneTree
## Lanceur de la partie scriptée (tools/playtest_driver.gd).
## Le pilote est chargé à l'exécution : en mode --script, ce fichier est compilé avant
## l'enregistrement des autoloads (TimeManager…), contrairement au pilote.
##
## Usage : xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 \\
##           --script res://tools/playtest_shots.gd -- --dir=res://docs/captures/V2x/play/


func _initialize() -> void:
	var driver: Node = (load("res://tools/playtest_driver.gd") as GDScript).new() as Node
	root.add_child.call_deferred(driver)
