class_name Icon
extends Control
## Small drawn icons, so we do not depend on emoji fonts.

const CREAM := Color("fff4dc")

@export_enum("energy", "effects", "music", "star") var kind := "energy"
## Drawn with a line through it.
var crossed := false:
	set(value):
		crossed = value
		queue_redraw()


func _init(which := "energy", size_px := 34.0) -> void:
	kind = which
	custom_minimum_size = Vector2(size_px, size_px)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_set_transform((size - custom_minimum_size) * 0.5, 0.0, custom_minimum_size / 100.0)
	match kind:
		"energy":
			_shape([58, 4, 18, 56, 46, 56, 38, 96, 82, 40, 54, 40], Color("ffd34d"))
		"effects":
			_shape([10, 36, 30, 36, 56, 12, 56, 88, 30, 64, 10, 64], CREAM)
			for r: float in [20.0, 36.0]:
				draw_arc(Vector2(58, 50), r, -0.8, 0.8, 12, CREAM, 8.0)
		"music":
			_shape([38, 14, 86, 4, 86, 24, 38, 34], CREAM)
			for x: float in [38.0, 86.0]:
				draw_line(Vector2(x - 4, 14), Vector2(x - 4, 80 if x < 50 else 70), CREAM, 8.0)
				draw_circle(Vector2(x - 16, 80 if x < 50 else 70), 15.0, CREAM)
		"star":
			var points := []
			for i in 10:
				var r := 48.0 if i % 2 == 0 else 21.0
				points.append_array([50.0 + r * sin(TAU * i / 10), 52.0 - r * cos(TAU * i / 10)])
			_shape(points, Color("ffd34d"))
	if crossed:
		draw_line(Vector2(8, 92), Vector2(92, 8), Color("170d33"), 22.0)
		draw_line(Vector2(8, 92), Vector2(92, 8), Color("ff5470"), 11.0)


func _shape(xy: Array, color: Color) -> void:
	var points := PackedVector2Array()
	for i in range(0, xy.size(), 2):
		points.append(Vector2(xy[i], xy[i + 1]))
	draw_colored_polygon(points, color)
