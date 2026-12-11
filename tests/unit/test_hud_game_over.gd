extends GutTest
## Écran de mort : titre « GAME OVER », image affichée si et seulement si elle existe.

var _hud: Hud


func before_each() -> void:
	_hud = Hud.new()
	add_child_autofree(_hud)


func test_dead_screen_title_is_game_over() -> void:
	_hud.show_screen(Hud.Screen.DEAD)
	assert_eq(_hud.current_title(), "GAME OVER")


func test_image_shown_only_on_dead_screen_when_available() -> void:
	var available := Hud.load_game_over_texture() != null
	_hud.show_screen(Hud.Screen.DEAD)
	assert_eq(_hud.is_game_over_image_shown(), available)
	_hud.show_screen(Hud.Screen.PAUSE)
	assert_false(_hud.is_game_over_image_shown())
	_hud.show_screen(Hud.Screen.NONE)
	assert_false(_hud.is_game_over_image_shown())
