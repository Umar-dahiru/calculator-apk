extends Control
class_name CityDriveGearSelector

signal gear_selected(value: String)

const GEARS := ["P", "R", "N", "D"]
var selected_gear := "D"
var dragging := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(62, 170)

func set_selected_gear(value: String) -> void:
	if GEARS.has(value):
		selected_gear = value
		queue_redraw()

func _gear_at(y: float) -> String:
	var index := clampi(int(floor(y / maxf(size.y / 4.0, 1.0))), 0, 3)
	return GEARS[index]

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		if event.pressed:
			dragging = true
			_choose(_gear_at(event.position.y))
		else:
			dragging = false
			accept_event()
	elif dragging and (event is InputEventScreenDrag or event is InputEventMouseMotion):
		_choose(_gear_at(event.position.y))
		accept_event()

func _choose(value: String) -> void:
	if value != selected_gear:
		gear_selected.emit(value)

func _draw() -> void:
	var slot := Rect2(8, 5, size.x - 16, size.y - 10)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.025, 0.035, 0.048, 0.94)
	bg.border_color = Color(0.78, 0.84, 0.90)
	bg.set_border_width_all(3)
	bg.set_corner_radius_all(22)
	draw_style_box(bg, slot)
	var row_h := slot.size.y / 4.0
	for i in range(4):
		var gear: String = GEARS[i]
		var y := slot.position.y + row_h * (float(i) + 0.5)
		var active: bool = gear == selected_gear
		draw_string(ThemeDB.fallback_font, Vector2(17, y + 8), gear, HORIZONTAL_ALIGNMENT_LEFT, 24, 24, Color(0.30, 0.88, 1.0) if active else Color(0.82, 0.86, 0.90))
		if active:
			draw_circle(Vector2(size.x - 17, y), 14, Color(0.70, 0.74, 0.78))
			draw_circle(Vector2(size.x - 17, y), 10, Color(0.10, 0.07, 0.055))
			draw_arc(Vector2(size.x - 17, y), 8, 0.0, TAU, 24, Color(0.48, 0.34, 0.25), 1.4, true)
