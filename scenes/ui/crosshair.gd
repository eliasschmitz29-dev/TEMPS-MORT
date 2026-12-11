class_name Crosshair
extends Control
## Réticule discret (GDD §11) : un point encre cerclé de clair, lisible sur fond
## clair comme sombre, et quatre traits fins.

@export var dot_radius: float = 2.0
@export var gap: float = 6.0
@export var tick_length: float = 5.0
@export var ink: Color = Color(0.16, 0.15, 0.14, 0.9)
@export var halo: Color = Color(0.97, 0.95, 0.91, 0.75)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _draw() -> void:
	var c: Vector2 = size * 0.5
	draw_circle(c, dot_radius + 1.5, halo)
	draw_circle(c, dot_radius, ink)
	for dir: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var a: Vector2 = c + dir * gap
		var b: Vector2 = c + dir * (gap + tick_length)
		draw_line(a, b, halo, 3.0, true)
		draw_line(a, b, ink, 1.4, true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()
