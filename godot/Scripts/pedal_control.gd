extends Control
class_name CityDrivePedalControl

signal state_changed(active: bool)
signal pressure_changed(value: float)

@export_enum("accelerator", "brake") var pedal_kind := "accelerator"
var pressed := false
var pressure := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		var amount := 1.0
		if event is InputEventScreenTouch and event.pressed:
			amount = event.pressure if event.pressure > 0.0 else clampf(1.0 - event.position.y / maxf(size.y, 1.0) * 0.35, 0.25, 1.0)
		_set_pressed(event.pressed, amount)
		accept_event()
	elif event is InputEventScreenDrag or event is InputEventMouseMotion:
		if pressed:
			var amount := 1.0
			if event is InputEventScreenDrag:
				amount = event.pressure if event.pressure > 0.0 else clampf(1.0 - event.position.y / maxf(size.y, 1.0) * 0.35, 0.25, 1.0)
			_set_pressed(true, amount)
			accept_event()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_set_pressed(false)

func _set_pressed(value: bool, amount: float = 1.0) -> void:
	pressed = value
	pressure = clampf(amount, 0.0, 1.0) if pressed else 0.0
	state_changed.emit(pressed)
	pressure_changed.emit(pressure)
	queue_redraw()

func _draw() -> void:
	var rect := Rect2(Vector2(7, 6), size - Vector2(14, 12))
	var tilt := -0.055 * pressure if pressed and pedal_kind == "accelerator" else (0.035 * pressure if pressed else 0.0)
	var sink := 6.0 * pressure if pressed and pedal_kind == "brake" else 0.0
	draw_set_transform(rect.position + rect.size * 0.5 + Vector2(0, sink), tilt, Vector2.ONE)
	var local_rect := Rect2(-rect.size * 0.5, rect.size)
	draw_style_box(_make_pedal_style(), local_rect)
	if pedal_kind == "accelerator":
		for row in range(5):
			for col in range(3):
				var p := Vector2(-17.0 + float(col) * 17.0, -48.0 + float(row) * 19.0)
				draw_circle(p, 3.2, Color(0.13, 0.16, 0.19))
		# Labels intentionally omitted: pedal dimensions are too compact for legible text.
	else:
		for row in range(5):
			var y := -27.0 + float(row) * 14.0
			draw_line(Vector2(-rect.size.x * 0.36, y), Vector2(rect.size.x * 0.36, y), Color(0.17, 0.20, 0.23), 4.0, true)
		# Brake label intentionally omitted to keep the pedal face uncluttered.
	draw_set_transform(Vector2.ZERO)

func _make_pedal_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.62, 0.67, 0.71) if not pressed else Color(0.78, 0.83, 0.87)
	style.border_color = Color(0.10, 0.13, 0.16)
	style.set_border_width_all(4)
	style.set_corner_radius_all(13)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	style.shadow_size = 5
	return style
