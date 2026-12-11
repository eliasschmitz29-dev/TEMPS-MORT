extends SceneTree
## Génère la map d'inputs par défaut dans project.godot.
##
## Pourquoi un script plutôt qu'une édition à la main : le format sérialisé des
## InputEvent dans project.godot est verbeux et fragile. Ici, c'est Godot lui-même
## qui l'écrit, et la définition reste lisible et versionnée.
##
## Toutes les touches clavier utilisent `physical_keycode` : la position physique
## de la touche. Ainsi WASD en QWERTY et ZQSD en AZERTY sont la même touche.
##
## Usage : godot --headless --path . --script res://tools/setup_input_map.gd

const DEADZONE_DEFAULT: float = 0.2
const DEADZONE_STICK: float = 0.15
const DEADZONE_TRIGGER: float = 0.3


func _init() -> void:
	var actions: Dictionary = {
		# Déplacement (positions physiques WASD = ZQSD en AZERTY) + stick gauche.
		"move_forward": [_key(KEY_W), _axis(JOY_AXIS_LEFT_Y, -1.0)],
		"move_back": [_key(KEY_S), _axis(JOY_AXIS_LEFT_Y, 1.0)],
		"move_left": [_key(KEY_A), _axis(JOY_AXIS_LEFT_X, -1.0)],
		"move_right": [_key(KEY_D), _axis(JOY_AXIS_LEFT_X, 1.0)],
		# Visée manette (la souris est lue directement en InputEventMouseMotion).
		"look_up": [_axis(JOY_AXIS_RIGHT_Y, -1.0)],
		"look_down": [_axis(JOY_AXIS_RIGHT_Y, 1.0)],
		"look_left": [_axis(JOY_AXIS_RIGHT_X, -1.0)],
		"look_right": [_axis(JOY_AXIS_RIGHT_X, 1.0)],
		# Actions.
		"fire": [_mouse(MOUSE_BUTTON_LEFT), _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)],
		"throw": [_mouse(MOUSE_BUTTON_RIGHT), _axis(JOY_AXIS_TRIGGER_LEFT, 1.0)],
		"interact": [_key(KEY_E), _joy(JOY_BUTTON_X)],
		"jump": [_key(KEY_SPACE), _joy(JOY_BUTTON_A)],
		"restart": [_key(KEY_R), _joy(JOY_BUTTON_BACK)],
		"pause": [_key(KEY_ESCAPE), _joy(JOY_BUTTON_START)],
		"debug_overlay": [_key(KEY_F3)],
	}

	# On repart de zéro pour que le script soit idempotent.
	for prop: Dictionary in ProjectSettings.get_property_list():
		var prop_name: String = prop["name"]
		if prop_name.begins_with("input/"):
			ProjectSettings.clear(prop_name)

	for action_name: String in actions:
		var deadzone: float = DEADZONE_DEFAULT
		if action_name.begins_with("move_") or action_name.begins_with("look_"):
			deadzone = DEADZONE_STICK
		elif action_name in ["fire", "throw"]:
			deadzone = DEADZONE_TRIGGER
		ProjectSettings.set_setting("input/" + action_name, {
			"deadzone": deadzone,
			"events": actions[action_name],
		})

	var err: Error = ProjectSettings.save()
	if err != OK:
		push_error("Échec de l'écriture de project.godot : %s" % error_string(err))
		quit(1)
		return
	print("Map d'inputs écrite : %d actions." % actions.size())
	quit(0)


func _key(physical: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = physical
	ev.device = -1 # Tous les claviers (comme les événements créés dans l'éditeur).
	return ev


func _mouse(button: MouseButton) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.device = -1
	return ev


func _joy(button: JoyButton) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.device = -1 # Toutes les manettes.
	return ev


func _axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	ev.device = -1
	return ev
