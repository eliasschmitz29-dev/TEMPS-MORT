extends CanvasLayer
## Overlay de debug (F3, GDD §2.5) : FPS, draw calls, primitives, objets
## physiques actifs, échelle de temps du monde + courbe des 5 dernières secondes.
##
## Mode banc d'essai (`?bench=1` dans l'URL web, ou `-- --bench` en ligne de
## commande) : imprime une ligne `TM_STAT` par seconde réelle dans la console.
## Le test navigateur automatisé (tools/web_smoke_test.cjs) s'en sert pour
## mesurer le jeu dans Chromium.

const HISTORY_SECONDS: float = 5.0
const HISTORY_SAMPLES: int = 150
const STAT_PERIOD_USEC: int = 1_000_000

var bench_mode: bool = false

var _label: Label
var _graph: Control
var _history := PackedFloat32Array()
var _sample_accum: float = 0.0
var _last_usec: int = 0
var _last_stat_usec: int = 0
var _frames_since_stat: int = 0


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	bench_mode = _detect_bench_mode()
	_history.resize(HISTORY_SAMPLES)
	_history.fill(0.0)
	var panel := PanelContainer.new()
	panel.position = Vector2(8, 8)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.08, 0.08, 0.72)
	style.set_content_margin_all(8)
	panel.add_theme_stylebox_override(&"panel", style)
	add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	_label = Label.new()
	_label.add_theme_font_size_override(&"font_size", 13)
	_label.add_theme_color_override(&"font_color", Color(0.95, 0.95, 0.92))
	box.add_child(_label)
	_graph = Control.new()
	_graph.custom_minimum_size = Vector2(240, 60)
	_graph.draw.connect(_draw_graph)
	box.add_child(_graph)
	visible = false
	_last_usec = Time.get_ticks_usec()
	_last_stat_usec = _last_usec


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_overlay"):
		visible = not visible
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	var real_dt: float = float(now - _last_usec) / 1_000_000.0
	_last_usec = now
	_frames_since_stat += 1
	_sample_accum += real_dt
	var sample_period: float = HISTORY_SECONDS / float(HISTORY_SAMPLES)
	while _sample_accum >= sample_period:
		_sample_accum -= sample_period
		_history.remove_at(0)
		_history.append(Engine.time_scale)
	if visible:
		_label.text = _build_text()
		_graph.queue_redraw()
	if bench_mode and now - _last_stat_usec >= STAT_PERIOD_USEC:
		var fps: float = float(_frames_since_stat) * 1_000_000.0 / float(now - _last_stat_usec)
		print("TM_STAT fps=%.1f draw=%d prims=%d phys=%d scale=%.3f" % [
			fps, _draw_calls(), _primitives(), _physics_objects(), Engine.time_scale])
		_last_stat_usec = now
		_frames_since_stat = 0


func _build_text() -> String:
	return "FPS %d   (%.1f ms)\nDraw calls %d   ·   primitives %d\nObjets physiques actifs %d\nTemps du monde ×%.3f" % [
		Engine.get_frames_per_second(), 1000.0 / maxf(Engine.get_frames_per_second(), 1.0),
		_draw_calls(), _primitives(), _physics_objects(), Engine.time_scale]


func _draw_graph() -> void:
	var size: Vector2 = _graph.size
	_graph.draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.06))
	# Repère 0,15 (rotation caméra) en pointillés discrets.
	var y_look: float = size.y * (1.0 - 0.15)
	_graph.draw_dashed_line(Vector2(0, y_look), Vector2(size.x, y_look), Color(1, 1, 1, 0.25), 1.0, 4.0)
	var points := PackedVector2Array()
	for i: int in _history.size():
		var x: float = size.x * float(i) / float(_history.size() - 1)
		points.append(Vector2(x, size.y * (1.0 - clampf(_history[i], 0.0, 1.0))))
	_graph.draw_polyline(points, Color(1.0, 0.42, 0.1), 2.0, true)


static func _draw_calls() -> int:
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)


static func _primitives() -> int:
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)


static func _physics_objects() -> int:
	return int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS))


static func _detect_bench_mode() -> bool:
	if OS.get_cmdline_user_args().has("--bench"):
		return true
	if OS.has_feature("web"):
		var found: Variant = JavaScriptBridge.eval("new URLSearchParams(window.location.search).has('bench')", true)
		# Le pont JavaScript renvoie les booléens JS sous forme d'entier (1/0) dans
		# l'export web : on convertit explicitement (constaté sur Godot 4.8).
		return found != null and bool(found)
	return false
