extends Control
class_name CityDriveSpeedometer

var speed_kmh := 0.0
var speed_limit := 120.0
const MAX_SPEED := 220.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(200, 120)

func _draw() -> void:
	var center := Vector2(size.x * 0.5, size.y * 0.83)
	var radius := minf(size.x * 0.43, size.y * 0.76)
	draw_arc(center, radius, PI, 0.0, 48, Color(0.07, 0.10, 0.14, 0.92), 12.0, true)
	var limit_angle := PI - clampf(speed_limit / MAX_SPEED, 0.0, 1.0) * PI
	draw_arc(center, radius, PI, limit_angle, 24, Color(0.90, 0.20, 0.16), 12.0, true)
	draw_arc(center, radius, limit_angle, 0.0, 24, Color(0.25, 0.78, 0.91), 12.0, true)
	for tick in range(0, 23):
		var fraction := float(tick) / 22.0
		var angle := PI - fraction * PI
		var outer := center + Vector2(cos(angle), sin(angle)) * (radius - 2.0)
		var inner := center + Vector2(cos(angle), sin(angle)) * (radius - (13.0 if tick % 2 == 0 else 8.0))
		draw_line(inner, outer, Color(0.87, 0.91, 0.95), 2.0, true)
	var fraction := clampf(speed_kmh / MAX_SPEED, 0.0, 1.0)
	var needle_angle := PI - fraction * PI
	var tip := center + Vector2(cos(needle_angle), sin(needle_angle)) * radius * 0.72
	draw_line(center, tip, Color(1.0, 0.25, 0.19) if speed_kmh > speed_limit else Color(0.96, 0.97, 1.0), 4.0, true)
	draw_circle(center, 6.0, Color(0.88, 0.92, 0.96))
	var speed_color := Color(1.0, 0.25, 0.19) if speed_kmh > speed_limit else Color.WHITE
	var speed_text := "%03d" % roundi(speed_kmh)
	draw_string(ThemeDB.fallback_font, Vector2(center.x - 34.0, center.y - 18.0), speed_text, HORIZONTAL_ALIGNMENT_CENTER, 68.0, 25, speed_color)
	draw_string(ThemeDB.fallback_font, Vector2(center.x - 28.0, center.y + 2.0), "KM/H", HORIZONTAL_ALIGNMENT_CENTER, 56.0, 12, Color(0.72, 0.80, 0.87))
