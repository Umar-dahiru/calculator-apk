extends CharacterBody3D
class_name CityDriveCar

@export var acceleration := 24.0
@export var braking := 42.0
@export var max_speed := 40.0
@export var reverse_speed := 11.0
@export var steering_rate := 1.55
@export var handbrake_strength := 0.88

var throttle := false
var brake := false
var handbrake := false
var steer := 0.0
var speed_kmh := 0.0
var rpm := 850.0
var gear := 1
var automatic := true
var _horizontal_velocity := Vector3.ZERO

func _physics_process(delta: float) -> void:
	var forward := -global_basis.z
	var current_speed := _horizontal_velocity.length()
	var reverse := brake and current_speed < 1.0 and not throttle
	var target_speed := max_speed if throttle else 0.0
	if reverse:
		target_speed = -reverse_speed
	var target_velocity := forward * target_speed
	var rate := acceleration if throttle or reverse else braking
	if brake and not reverse:
		rate = braking * 1.6
	_horizontal_velocity = _horizontal_velocity.move_toward(target_velocity, rate * delta)
	if handbrake:
		_horizontal_velocity *= 1.0 - handbrake_strength * delta
	var steering_factor: float = clampf(current_speed / 5.0, 0.0, 1.0)
	if reverse:
		steering_factor = -steering_factor
	rotate_y(-steer * steering_rate * steering_factor * delta)
	velocity.x = _horizontal_velocity.x
	velocity.z = _horizontal_velocity.z
	if not is_on_floor():
		velocity.y -= 9.8 * delta
	else:
		velocity.y = -0.2
	move_and_slide()
	speed_kmh = _horizontal_velocity.length() * 3.6
	rpm = clampf(850.0 + speed_kmh * 75.0 + (1100.0 if throttle else 0.0), 800.0, 7200.0)
	if automatic:
		gear = -1 if reverse else clampi(1 + int(speed_kmh / 38.0), 1, 5)
	else:
		gear = -1 if reverse else clampi(gear, 1, 5)

func reset_car(at: Vector3, facing: float) -> void:
	global_position = at
	rotation.y = facing
	_horizontal_velocity = Vector3.ZERO
	velocity = Vector3.ZERO

func toggle_transmission() -> void:
	automatic = not automatic

func shift_gear() -> void:
	if not automatic:
		gear = gear % 5 + 1
