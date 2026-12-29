extends Control
class_name CityDriveMinimap

var heading := 0.0
var player_position := Vector2(0.5, 0.72)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(126, 90)

func _draw() -> void:
	var bounds := Rect2(Vector2.ZERO, size)
	draw_style_box(_panel_style(), bounds)
	var inner := Rect2(8, 8, size.x - 16, size.y - 16)
	draw_rect(inner, Color(0.10, 0.17, 0.18, 0.96), true)
	var cx := inner.position.x + inner.size.x * 0.5
	var cy := inner.position.y + inner.size.y * 0.5
	for offset in [-0.24, 0.0, 0.24]:
		var x: float = cx + float(offset) * inner.size.x
		var y: float = cy + float(offset) * inner.size.y
		draw_line(Vector2(x, inner.position.y), Vector2(x, inner.end.y), Color(0.66, 0.70, 0.68, 0.75), 5.0, true)
		draw_line(Vector2(inner.position.x, y), Vector2(inner.end.x, y), Color(0.66, 0.70, 0.68, 0.75), 5.0, true)
	draw_line(Vector2(inner.position.x + 10, inner.end.y - 10), Vector2(cx, cy), Color(0.18, 0.78, 0.96), 2.5, true)
	var dot := Vector2(inner.position.x + player_position.x * inner.size.x, inner.position.y + player_position.y * inner.size.y)
	draw_circle(dot, 5.0, Color(1.0, 0.78, 0.18))
	draw_arc(dot, 8.0, heading - 0.55, heading + 0.55, 12, Color(1.0, 0.78, 0.18), 2.0, true)

func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.04, 0.055, 0.94)
	style.border_color = Color(0.82, 0.88, 0.94)
	style.set_border_width_all(3)
	style.set_corner_radius_all(12)
	return style
