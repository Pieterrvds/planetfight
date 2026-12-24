class_name EnergyBar
extends Control
## Ten blocks that fill up by themselves. The blocks the chosen card will use light up.

const FULL := Color("ffc93c")
const SPEND := Color("fff4dc")
const EMPTY := Color(0.09, 0.05, 0.2, 0.82)
const INK := Color("170d33")
const GAP := 6.0

## Energy fills up at double speed: the blocks glow and the number says so.
var rush := false

var _amount := 0.0
var _spend := 0
var _number := Label.new()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var icon := Icon.new("energy", 44)
	add_child(icon)
	_number.position = Vector2(40, 0)
	_number.size = Vector2(48, 46)
	_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_number.add_theme_font_size_override("font_size", 38)
	_number.add_theme_color_override("font_outline_color", INK)
	_number.add_theme_constant_override("outline_size", 10)
	add_child(_number)


func show_amount(amount: float, spend: int) -> void:
	_amount = amount
	_spend = spend
	_number.text = str(floori(amount))
	queue_redraw()


func _draw() -> void:
	const LEFT := 94.0
	var glow := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012)
	var blocks := int(Balance.MAX_ENERGY)
	var wide := (size.x - LEFT + GAP) / blocks - GAP
	var whole := floori(_amount)
	for i in blocks:
		var box := Rect2(LEFT + i * (wide + GAP), 6, wide, size.y - 12)
		draw_rect(box.grow(4), INK.lerp(Color("ff7a2f"), 0.4 + 0.6 * glow) if rush else INK)
		draw_rect(box, EMPTY.lightened(0.12))
		var filled := clampf(_amount - i, 0.0, 1.0)
		if filled > 0.0:
			var color := FULL if filled >= 1.0 else FULL.darkened(0.45)
			if _spend <= whole and i < whole and i >= whole - _spend:
				color = SPEND
			draw_rect(Rect2(box.position, Vector2(box.size.x * filled, box.size.y)), color)
