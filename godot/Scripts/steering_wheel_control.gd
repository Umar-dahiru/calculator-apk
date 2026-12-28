extends Control
class_name CityDriveSteeringWheel

signal steering_changed(value: float)
var steering_value := 0.0
var dragging := false
@export_range(0.1, 1.0) var sensitivity := 0.85

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(140, 140)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		if event.pressed:
			dragging = true
		else:
			dragging = false
			steering_value = 0.0
			steering_changed.emit(steering_value)
		queue_redraw()
		accept_event()
	elif dragging and (event is InputEventScreenDrag or event is InputEventMouseMotion):
		steering_value = clampf((event.position.x - size.x * 0.5) / maxf(size.x * 0.42, 1.0) * sensitivity, -1.0, 1.0)
		steering_changed.emit(steering_value)
		queue_redraw()
		accept_event()

func _process(delta: float) -> void:
	if not dragging:
		steering_value = move_toward(steering_value, 0.0, delta * 2.8)
		steering_changed.emit(steering_value)
		queue_redraw()

func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.43
	draw_circle(c, r, Color(0.025, 0.04, 0.055, 0.9))
	draw_arc(c, r, 0.0, TAU, 64, Color(0.7, 0.76, 0.8), 7.0, true)
	var a := steering_value * 2.2
	for angle in [a, a + TAU / 3.0, a + TAU * 2.0 / 3.0]:
		draw_line(c, c + Vector2(cos(angle), sin(angle)) * (r - 8.0), Color(0.75, 0.8, 0.84), 8.0, true)
	draw_circle(c, r * 0.18, Color(0.12, 0.17, 0.21))
