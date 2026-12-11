class_name Hud
extends CanvasLayer
## HUD minimal : réticule + écrans d'état (accueil, pause, GAME OVER).
## Construit en code. Les écrans d'accueil et de GAME OVER affichent une image plein écran fournie
## par le producteur si elle existe dans assets/ui/ ; sinon un fond uni : le jeu ne casse jamais.
## Le style définitif (typo, animations) viendra avec l'interface V2.

enum Screen { NONE, START, PAUSE, DEAD }

const PAPER: Color = Color(0.93, 0.91, 0.87, 0.82)
const INK: Color = Color(0.16, 0.15, 0.14, 1.0)
const DANGER: Color = Color(1.0, 0.42, 0.1, 1.0)
const OUTLINE_COLOR: Color = Color(0.0, 0.0, 0.0, 0.88)
## Noms de base des images plein écran par écran ; extensions essayées dans cet ordre.
const SCREEN_IMAGES: Dictionary = {
	Screen.START: "res://assets/ui/title",
	Screen.DEAD: "res://assets/ui/game_over",
}
const IMAGE_EXTENSIONS: PackedStringArray = [".png", ".webp", ".jpg"]
## Voile sombre posé sur l'image pour que le texte reste lisible.
const SCRIM: Color = Color(0.0, 0.02, 0.05, 0.35)
const DARK_FALLBACK: Color = Color(0.02, 0.04, 0.08, 0.92)
const TITLE_OUTLINE: int = 14
const SUBTITLE_OUTLINE: int = 6
## Sur une image, le texte descend dans le tiers inférieur pour laisser l'illustration visible.
const TEXT_DROP_ON_IMAGE: float = 470.0
## Quand l'image porte elle-même son titre, la consigne seule descend tout en bas de l'écran.
const TEXT_DROP_CAPTION_ONLY: float = 610.0

var _crosshair: Crosshair
var _panel: ColorRect
var _title: Label
var _subtitle: Label
var _image: TextureRect
var _scrim: ColorRect
var _spacer: Control
var _textures: Dictionary = {}


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	for screen: Screen in SCREEN_IMAGES:
		var texture := load_screen_texture(screen)
		if texture != null:
			_textures[screen] = texture
	_crosshair = Crosshair.new()
	add_child(_crosshair)
	_panel = ColorRect.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	_image = TextureRect.new()
	_image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_image)
	_scrim = ColorRect.new()
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.color = SCRIM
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
	_title = _make_label(64)
	_subtitle = _make_label(20)
	box.add_child(_title)
	box.add_child(_subtitle)
	show_screen(Screen.NONE)


func show_screen(screen: Screen) -> void:
	_panel.visible = screen != Screen.NONE
	_crosshair.visible = screen == Screen.NONE
	var texture: Texture2D = _textures.get(screen, null)
	var on_image := texture != null
	_image.texture = texture
	_image.visible = on_image
	_scrim.visible = on_image
	_spacer.custom_minimum_size.y = TEXT_DROP_ON_IMAGE if on_image else 0.0
	var dark := on_image or screen == Screen.DEAD
	_title.add_theme_constant_override(&"outline_size", TITLE_OUTLINE if dark else 0)
	_subtitle.add_theme_constant_override(&"outline_size", SUBTITLE_OUTLINE if dark else 0)
	_subtitle.add_theme_color_override(&"font_color", PAPER if dark else INK)
	_title.visible = true
	match screen:
		Screen.START:
			_panel.color = Color.TRANSPARENT if on_image else PAPER
			_title.add_theme_color_override(&"font_color", INK)
			_title.text = "TEMPS MORT"
			# L'illustration d'accueil porte déjà le logo : pas de titre texte en double.
			_title.visible = not on_image
			_subtitle.text = "Cliquer pour jouer\nLe temps n'avance que quand tu bouges."
		Screen.PAUSE:
			_panel.color = PAPER
			_title.add_theme_color_override(&"font_color", INK)
			_title.text = "PAUSE"
			_subtitle.text = "Cliquer pour reprendre · R pour recommencer"
		Screen.DEAD:
			_panel.color = Color.TRANSPARENT if on_image else DARK_FALLBACK
			_title.add_theme_color_override(&"font_color", DANGER)
			_title.text = "GAME OVER"
			# L'illustration de GAME OVER porte déjà le texte : pas de titre en double.
			_title.visible = not on_image
			_subtitle.text = "R ou clic pour recommencer"
	if on_image and not _title.visible:
		_spacer.custom_minimum_size.y = TEXT_DROP_CAPTION_ONLY


func current_title() -> String:
	return _title.text


func is_title_shown() -> bool:
	return _title.visible


func is_screen_image_shown() -> bool:
	return _image.visible


## Première image trouvée pour cet écran (png, webp, jpg), ou null.
static func load_screen_texture(screen: Screen) -> Texture2D:
	if not SCREEN_IMAGES.has(screen):
		return null
	for ext: String in IMAGE_EXTENSIONS:
		var path: String = SCREEN_IMAGES[screen] + ext
		if ResourceLoader.exists(path):
			return load(path) as Texture2D
	return null


func _make_label(font_size: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", INK)
	label.add_theme_color_override(&"font_outline_color", OUTLINE_COLOR)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
