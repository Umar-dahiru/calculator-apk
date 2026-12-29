extends Control
class_name CityDriveSteeringWheel

signal steering_changed(value: float)

var steering_value := 0.0
var wheel_angle := 0.0
var dragging := false
var _last_x := 0.0

@export_range(0.1, 1.0) var sensitivity := 0.85

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(160, 160)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		if event.pressed:
			dragging = true
			_last_x = event.position.x
		else:
			dragging = false
			accept_event()
	elif dragging and (event is InputEventScreenDrag or event is InputEventMouseMotion):
		var dx := event.position.x - _last_x
		_last_x = event.position.x
		wheel_angle = clampf(wheel_angle + dx * 0.025 * sensitivity, -PI, PI)
		steering_value = wheel_angle / PI
		steering_changed.emit(steering_value)
		queue_redraw()
		accept_event()

func _process(delta: float) -> void:
	if not dragging and absf(wheel_angle) > 0.001:
		wheel_angle = move_toward(wheel_angle, 0.0, delta * 2.2)
		steering_value = wheel_angle / PI
		steering_changed.emit(steering_value)
		queue_redraw()

func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.43
	# Thick black grip with a subtle silver outer rim.
	draw_arc(c, r, 0.0, TAU, 72, Color(0.68, 0.73, 0.78), 19.0, true)
	draw_arc(c, r, 0.0, TAU, 72, Color(0.018, 0.022, 0.028), 15.0, true)
	# Three silver spokes rotate with the wheel.
	for index in range(3):
		var angle := wheel_angle + float(index) * TAU / 3.0 - PI * 0.5
		var inner := c + Vector2(cos(angle), sin(angle)) * 12.0
		var outer := c + Vector2(cos(angle), sin(angle)) * (r - 9.0)
		draw_line(inner, outer, Color(0.76, 0.81, 0.86), 9.0, true)
		draw_line(inner, outer, Color(0.34, 0.39, 0.44), 2.0, true)
	draw_circle(c, 17.0, Color(0.12, 0.15, 0.18))
	draw_circle(c, 12.0, Color(0.55, 0.60, 0.65))
	draw_circle(c, 5.0, Color(0.16, 0.19, 0.22))
