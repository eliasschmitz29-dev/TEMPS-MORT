class_name Hud
extends CanvasLayer
## HUD minimal de la phase 1 : réticule + écrans d'état (départ, pause, mort).
## Construit en code : peu de nœuds, aucune ressource externe.
## Les textes sont en français (GDD §11). Le style définitif viendra en phase 6/7.

enum Screen { NONE, START, PAUSE, DEAD }

const PAPER: Color = Color(0.93, 0.91, 0.87, 0.82)
const INK: Color = Color(0.16, 0.15, 0.14, 1.0)
const DANGER: Color = Color(1.0, 0.42, 0.1, 1.0)

var _crosshair: Crosshair
var _panel: ColorRect
var _title: Label
var _subtitle: Label


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_crosshair = Crosshair.new()
	add_child(_crosshair)
	_panel = ColorRect.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(box)
	_title = _make_label(64, INK)
	_subtitle = _make_label(20, INK)
	box.add_child(_title)
	box.add_child(_subtitle)
	show_screen(Screen.NONE)


func show_screen(screen: Screen) -> void:
	_panel.visible = screen != Screen.NONE
	_crosshair.visible = screen == Screen.NONE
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
			_panel.color = Color(INK, 0.55)
			_title.add_theme_color_override(&"font_color", DANGER)
			_title.text = "TOUCHÉ"
			_subtitle.text = "R ou clic pour recommencer"
			_subtitle.add_theme_color_override(&"font_color", PAPER)
	if screen != Screen.DEAD:
		_subtitle.add_theme_color_override(&"font_color", INK)


func _make_label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
