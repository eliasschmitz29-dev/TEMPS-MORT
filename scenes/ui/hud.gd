class_name Hud
extends CanvasLayer
## HUD minimal de la phase 1 : réticule + écrans d'état (départ, pause, GAME OVER).
## Construit en code : peu de nœuds, aucune ressource externe.
## Les textes sont en français (GDD §11). Le style définitif viendra en phase 6/7.

enum Screen { NONE, START, PAUSE, DEAD }

const PAPER: Color = Color(0.93, 0.91, 0.87, 0.82)
const INK: Color = Color(0.16, 0.15, 0.14, 1.0)
const DANGER: Color = Color(1.0, 0.42, 0.1, 1.0)
## Image plein écran de l'écran de mort (fournie par le producteur). Premier fichier trouvé utilisé.
## Si aucune n'existe, l'écran reste lisible sur un fond sombre : le jeu ne casse pas.
const GAME_OVER_IMAGES: PackedStringArray = [
	"res://assets/ui/game_over.png", "res://assets/ui/game_over.webp", "res://assets/ui/game_over.jpg",
]
## Voile sombre posé sur l'image pour que le texte reste lisible.
const GAME_OVER_SCRIM: Color = Color(0.0, 0.02, 0.05, 0.35)
const GAME_OVER_FALLBACK: Color = Color(0.02, 0.04, 0.08, 0.92)
const TITLE_OUTLINE: int = 14
const SUBTITLE_OUTLINE: int = 6
## Avec l'image, le texte descend dans le tiers inférieur pour laisser le crâne visible.
const GAME_OVER_TEXT_DROP: float = 470.0

var _crosshair: Crosshair
var _panel: ColorRect
var _title: Label
var _subtitle: Label
var _game_over_image: TextureRect
var _scrim: ColorRect
var _spacer: Control


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_crosshair = Crosshair.new()
	add_child(_crosshair)
	_panel = ColorRect.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	_game_over_image = TextureRect.new()
	_game_over_image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_game_over_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_game_over_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_game_over_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game_over_image.texture = load_game_over_texture()
	_panel.add_child(_game_over_image)
	_scrim = ColorRect.new()
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.color = GAME_OVER_SCRIM
	_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_scrim)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(box)
	_spacer = Control.new()
	_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_spacer)
	_title = _make_label(64, INK)
	_subtitle = _make_label(20, INK)
	box.add_child(_title)
	box.add_child(_subtitle)
	show_screen(Screen.NONE)


func show_screen(screen: Screen) -> void:
	_panel.visible = screen != Screen.NONE
	_crosshair.visible = screen == Screen.NONE
	var has_image := _game_over_image.texture != null
	_game_over_image.visible = screen == Screen.DEAD and has_image
	_scrim.visible = screen == Screen.DEAD and has_image
	_spacer.custom_minimum_size.y = GAME_OVER_TEXT_DROP if screen == Screen.DEAD and has_image else 0.0
	_title.add_theme_constant_override(&"outline_size", TITLE_OUTLINE if screen == Screen.DEAD else 0)
	_subtitle.add_theme_constant_override(&"outline_size", SUBTITLE_OUTLINE if screen == Screen.DEAD else 0)
	_subtitle.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.9))
	match screen:
		Screen.START:
			_panel.color = PAPER
			_title.add_theme_color_override(&"font_color", INK)
			_title.text = "TEMPS MORT"
			_subtitle.text = "Cliquer pour jouer\nLe temps n'avance que quand tu bouges."
		Screen.PAUSE:
			_panel.color = PAPER
			_title.add_theme_color_override(&"font_color", INK)
			_title.text = "PAUSE"
			_subtitle.text = "Cliquer pour reprendre · R pour recommencer"
		Screen.DEAD:
			_panel.color = Color.TRANSPARENT if has_image else GAME_OVER_FALLBACK
			_title.add_theme_color_override(&"font_color", DANGER)
			_title.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.85))
			_title.text = "GAME OVER"
			_subtitle.text = "R ou clic pour recommencer"
			_subtitle.add_theme_color_override(&"font_color", PAPER)
	if screen != Screen.DEAD:
		_subtitle.add_theme_color_override(&"font_color", INK)


func current_title() -> String:
	return _title.text


func is_game_over_image_shown() -> bool:
	return _game_over_image.visible


static func load_game_over_texture() -> Texture2D:
	for path: String in GAME_OVER_IMAGES:
		if ResourceLoader.exists(path):
			return load(path) as Texture2D
	return null


func _make_label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
