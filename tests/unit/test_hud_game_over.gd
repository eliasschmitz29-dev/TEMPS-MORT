extends GutTest
## Écrans d'accueil et de GAME OVER : titres, et image plein écran affichée si et seulement si
## elle existe dans assets/ui/ (le jeu ne casse pas quand elle manque).

var _hud: Hud


func before_each() -> void:
	_hud = Hud.new()
	add_child_autofree(_hud)


func test_dead_screen_title_is_game_over() -> void:
	_hud.show_screen(Hud.Screen.DEAD)
	assert_eq(_hud.current_title(), "GAME OVER")
	# L'illustration porte le texte « GAME OVER » : le titre écrit ne s'affiche que sans elle.
	assert_eq(_hud.is_title_shown(), Hud.load_screen_texture(Hud.Screen.DEAD) == null)


func test_dead_image_follows_file_presence() -> void:
	var available := Hud.load_screen_texture(Hud.Screen.DEAD) != null
	_hud.show_screen(Hud.Screen.DEAD)
	assert_eq(_hud.is_screen_image_shown(), available)


func test_start_image_follows_file_presence_and_hides_text_title() -> void:
	var available := Hud.load_screen_texture(Hud.Screen.START) != null
	_hud.show_screen(Hud.Screen.START)
	assert_eq(_hud.is_screen_image_shown(), available)
	# L'illustration porte le logo : le titre texte ne s'affiche que sans elle.
	assert_eq(_hud.is_title_shown(), not available)


func test_no_image_on_pause_or_in_game() -> void:
	_hud.show_screen(Hud.Screen.PAUSE)
	assert_false(_hud.is_screen_image_shown())
	_hud.show_screen(Hud.Screen.NONE)
	assert_false(_hud.is_screen_image_shown())


func test_screens_without_image_slot_return_null() -> void:
	assert_null(Hud.load_screen_texture(Hud.Screen.PAUSE))
