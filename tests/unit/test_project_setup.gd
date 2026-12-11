extends GutTest
## Garde-fous de configuration : si quelqu'un casse un réglage fondamental du
## projet (renderer, map d'inputs, couches), ces tests le signalent tout de suite.

const REQUIRED_ACTIONS: Array[StringName] = [
	&"move_forward", &"move_back", &"move_left", &"move_right",
	&"look_up", &"look_down", &"look_left", &"look_right",
	&"fire", &"throw", &"interact", &"jump", &"restart", &"pause", &"debug_overlay",
]

const EXPECTED_LAYERS: Dictionary = {
	1: "world", 2: "player", 3: "enemies", 4: "player_projectiles",
	5: "enemy_projectiles", 6: "pickups", 7: "debris", 8: "interaction",
}

## Touches physiques attendues : position QWERTY = même touche qu'en AZERTY.
const EXPECTED_PHYSICAL_KEYS: Dictionary = {
	&"move_forward": KEY_W, # Z en AZERTY
	&"move_back": KEY_S,
	&"move_left": KEY_A, # Q en AZERTY
	&"move_right": KEY_D,
	&"jump": KEY_SPACE,
	&"interact": KEY_E,
	&"restart": KEY_R,
	&"pause": KEY_ESCAPE,
	&"debug_overlay": KEY_F3,
}


func test_renderer_is_compatibility_for_webgl2() -> void:
	assert_eq(ProjectSettings.get_setting("rendering/renderer/rendering_method"), "gl_compatibility")
	assert_eq(ProjectSettings.get_setting("rendering/renderer/rendering_method.mobile"), "gl_compatibility")


func test_all_required_actions_exist() -> void:
	for action: StringName in REQUIRED_ACTIONS:
		assert_true(InputMap.has_action(action), "Action manquante : %s" % action)


func test_keyboard_bindings_use_physical_keycodes_only() -> void:
	for action: StringName in REQUIRED_ACTIONS:
		for ev: InputEvent in InputMap.action_get_events(action):
			if ev is InputEventKey:
				var key_ev := ev as InputEventKey
				assert_eq(key_ev.keycode, KEY_NONE, "%s : keycode logique interdit" % action)
				assert_ne(key_ev.physical_keycode, KEY_NONE, "%s : physical_keycode requis" % action)


func test_expected_physical_keys() -> void:
	for action: StringName in EXPECTED_PHYSICAL_KEYS:
		var found: bool = false
		for ev: InputEvent in InputMap.action_get_events(action):
			if ev is InputEventKey and (ev as InputEventKey).physical_keycode == EXPECTED_PHYSICAL_KEYS[action]:
				found = true
		assert_true(found, "%s devrait être sur la touche physique %s" % [
			action, OS.get_keycode_string(EXPECTED_PHYSICAL_KEYS[action])
		])


func test_mouse_buttons_bound() -> void:
	var fire_has_lmb: bool = InputMap.action_get_events(&"fire").any(
		func(e: InputEvent) -> bool: return e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT)
	var throw_has_rmb: bool = InputMap.action_get_events(&"throw").any(
		func(e: InputEvent) -> bool: return e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT)
	assert_true(fire_has_lmb, "Tirer = clic gauche")
	assert_true(throw_has_rmb, "Lancer = clic droit")


func test_collision_layer_names() -> void:
	for layer: int in EXPECTED_LAYERS:
		var key: String = "layer_names/3d_physics/layer_%d" % layer
		assert_eq(ProjectSettings.get_setting(key), EXPECTED_LAYERS[layer], key)


func test_audio_buses() -> void:
	for bus_name: String in ["Master", "Music", "SFX", "UI"]:
		assert_ne(AudioServer.get_bus_index(bus_name), -1, "Bus audio manquant : %s" % bus_name)
