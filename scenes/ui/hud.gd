class_name Hud
extends CanvasLayer
## HUD minimal : réticule + écrans d'état (accueil, pause, GAME OVER).
## Construit en code. Les écrans d'accueil et de GAME OVER affichent une image plein écran fournie
## par le producteur si elle existe dans assets/ui/ ; sinon un fond uni : le jeu ne casse jamais.
## Le style définitif (typo, animations) viendra avec l'interface V2.

enum Screen { NONE, START, PAUSE, DEAD, WON, FINISHED }

const PAPER: Color = Color(0.93, 0.91, 0.87, 0.82)
const INK: Color = Color(0.16, 0.15, 0.14, 1.0)
const DANGER: Color = Color(1.0, 0.42, 0.1, 1.0)
const VICTORY: Color = Color(0.35, 0.9, 1.0, 1.0)
const HUD_TEXT: Color = Color(0.96, 0.93, 0.88, 1.0)
const HUD_DIM: Color = Color(0.96, 0.93, 0.88, 0.7)
const HUD_MARGIN: float = 28.0
const LEVEL_TITLE_HOLD: float = 3.5
const LEVEL_TITLE_FADE: float = 1.2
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
# Éléments de jeu (hors écrans d'état).
var _game_layer: Control
var _level_title: Label
var _level_subtitle: Label
var _enemies_label: Label
var _weapon_label: Label
var _pips: AmmoPips
var _prompt: Label
var _title_tween: Tween

## Munitions : une pastille par balle, pleine ou vide (dessinée, indépendante de la police).
class AmmoPips extends Control:
	var total: int = 0
	var left: int = 0
	const PIP: float = 9.0
	const STEP: float = 15.0
	const FULL: Color = Color(1.0, 0.82, 0.5, 1.0)
	const EMPTY: Color = Color(1.0, 1.0, 1.0, 0.22)

	func set_ammo(ammo_left: int, ammo_total: int) -> void:
		left = ammo_left
		total = ammo_total
		custom_minimum_size = Vector2(maxf(total * STEP, 1.0), PIP * 2.0)
		queue_redraw()

	func _draw() -> void:
		for i: int in total:
			var center := Vector2(size.x - (i + 0.5) * STEP, size.y * 0.5)
			var full: bool = i < left
			draw_circle(center, PIP * 0.5 + 1.5, Color(0, 0, 0, 0.6))
			draw_circle(center, PIP * 0.5, FULL if full else EMPTY)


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
	_build_game_layer()
	show_screen(Screen.NONE)


func show_screen(screen: Screen) -> void:
	_panel.visible = screen != Screen.NONE
	_crosshair.visible = screen == Screen.NONE
	_game_layer.visible = screen == Screen.NONE or screen == Screen.DEAD
	var texture: Texture2D = _textures.get(screen, null)
	var on_image := texture != null
	_image.texture = texture
	_image.visible = on_image
	_scrim.visible = on_image
	_spacer.custom_minimum_size.y = TEXT_DROP_ON_IMAGE if on_image else 0.0
	var dark := on_image or screen in [Screen.START, Screen.DEAD, Screen.WON, Screen.FINISHED]
	_title.add_theme_constant_override(&"outline_size", TITLE_OUTLINE if dark else 0)
	_subtitle.add_theme_constant_override(&"outline_size", SUBTITLE_OUTLINE if dark else 0)
	_subtitle.add_theme_color_override(&"font_color", PAPER if dark else INK)
	_title.visible = true
	match screen:
		Screen.START:
			# DA V2 (nuit) : sans illustration, fond bleu nuit et titre clair.
			_panel.color = Color.TRANSPARENT if on_image else DARK_FALLBACK
			_title.add_theme_color_override(&"font_color", HUD_TEXT)
			_title.text = "TEMPS MORT"
			# L'illustration d'accueil porte déjà le logo : pas de titre texte en double.
			_title.visible = not on_image
			_subtitle.text = "Cliquer pour jouer\nLe temps n'avance que quand tu bouges.\nZQSD : bouger · clic : tirer · clic droit : lancer · E : ramasser"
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
		Screen.WON:
			_panel.color = DARK_FALLBACK
			_title.add_theme_color_override(&"font_color", VICTORY)
			_title.text = "NIVEAU TERMINÉ"
			_subtitle.text = "Clic pour le niveau suivant · R pour rejouer"
		Screen.FINISHED:
			_panel.color = DARK_FALLBACK
			_title.add_theme_color_override(&"font_color", VICTORY)
			_title.text = "TEMPS. MORT."
			_subtitle.text = "Fin de la démo V2 : les niveaux suivants arrivent.\nClic pour recommencer au niveau 1 · R pour rejouer celui-ci"
	if on_image and not _title.visible:
		_spacer.custom_minimum_size.y = TEXT_DROP_CAPTION_ONLY


## Branche le HUD sur l'arme du joueur (munitions, invite de ramassage).
func bind_player(player: Player) -> void:
	var holder: WeaponHolder = player.weapon_holder
	holder.weapon_changed.connect(_on_weapon_changed)
	holder.prompt_changed.connect(_on_prompt_changed)
	_on_weapon_changed(holder.weapon, holder.ammo)


func set_level_info(title: String, subtitle: String) -> void:
	_level_title.text = title
	_level_subtitle.text = subtitle
	_level_title.modulate.a = 1.0
	_level_subtitle.modulate.a = 1.0
	if _title_tween != null:
		_title_tween.kill()
	_title_tween = create_tween().set_ignore_time_scale(true)
	_title_tween.tween_interval(LEVEL_TITLE_HOLD)
	_title_tween.tween_property(_level_title, ^"modulate:a", 0.0, LEVEL_TITLE_FADE)
	_title_tween.parallel().tween_property(_level_subtitle, ^"modulate:a", 0.0, LEVEL_TITLE_FADE)


func set_enemies(left: int, total: int) -> void:
	_enemies_label.text = "" if total == 0 else ("VERRE RESTANT  %d / %d" % [left, total])


func ammo_text() -> String:
	return _weapon_label.text


func enemies_text() -> String:
	return _enemies_label.text


func prompt_text() -> String:
	return _prompt.text


func _on_weapon_changed(weapon: WeaponData, ammo: int) -> void:
	if weapon == null:
		_weapon_label.text = "MAINS NUES · clic : frapper"
		_pips.set_ammo(0, 0)
	elif weapon.is_firearm():
		_weapon_label.text = weapon.display_name.to_upper()
		_pips.set_ammo(ammo, weapon.max_ammo)
	else:
		_weapon_label.text = "%s · clic : lancer" % weapon.display_name.to_upper()
		_pips.set_ammo(0, 0)


func _on_prompt_changed(text: String) -> void:
	_prompt.text = text


func _build_game_layer() -> void:
	_game_layer = Control.new()
	_game_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_game_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_game_layer)
	move_child(_game_layer, 0)
	var top_left := VBoxContainer.new()
	top_left.position = Vector2(HUD_MARGIN, HUD_MARGIN - 6.0)
	top_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game_layer.add_child(top_left)
	_level_title = _make_hud_label(34, HUD_TEXT)
	_level_subtitle = _make_hud_label(17, HUD_DIM)
	top_left.add_child(_level_title)
	top_left.add_child(_level_subtitle)
	_enemies_label = _make_hud_label(17, Color(0.55, 0.93, 1.0, 0.95))
	_enemies_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_enemies_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_enemies_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_enemies_label.offset_right = -HUD_MARGIN
	_enemies_label.offset_top = HUD_MARGIN
	_game_layer.add_child(_enemies_label)
	var bottom_right := VBoxContainer.new()
	bottom_right.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	bottom_right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bottom_right.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom_right.offset_right = -HUD_MARGIN
	bottom_right.offset_bottom = -HUD_MARGIN
	bottom_right.alignment = BoxContainer.ALIGNMENT_END
	bottom_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game_layer.add_child(bottom_right)
	_weapon_label = _make_hud_label(18, HUD_TEXT)
	_weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bottom_right.add_child(_weapon_label)
	_pips = AmmoPips.new()
	_pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pips.size_flags_horizontal = Control.SIZE_SHRINK_END
	bottom_right.add_child(_pips)
	_prompt = _make_hud_label(19, Color(1.0, 0.85, 0.6, 1.0))
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.offset_bottom = -150.0
	_game_layer.add_child(_prompt)


func _make_hud_label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override(&"outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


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
