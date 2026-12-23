extends CharacterBody3D
class_name CityDriveCar

@export var acceleration := 15.0
@export var braking := 26.0
@export var max_speed := 36.0
@export var reverse_speed := 9.0
@export var steering_rate := 1.42
@export var coast_drag := 3.0

var throttle := false
var brake := false
var handbrake := false
var steer := 0.0
var speed_kmh := 0.0
var rpm := 850.0
var gear := 1
var automatic := true

var _signed_speed := 0.0
var _horizontal_velocity := Vector3.ZERO

func _physics_process(delta: float) -> void:
	var reversing := brake and absf(_signed_speed) < 1.1 and not throttle
	if throttle:
		_signed_speed = move_toward(_signed_speed, max_speed, acceleration * delta)
	elif brake and not reversing:
		_signed_speed = move_toward(_signed_speed, 0.0, braking * delta)
	elif reversing:
		_signed_speed = move_toward(_signed_speed, -reverse_speed, acceleration * 0.55 * delta)
	else:
		_signed_speed = move_toward(_signed_speed, 0.0, coast_drag * delta)

	if handbrake:
		_signed_speed = move_toward(_signed_speed, 0.0, braking * 0.42 * delta)

	var speed_ratio: float = clampf(absf(_signed_speed) / max_speed, 0.0, 1.0)
	var steering_response: float = 0.28 + speed_ratio * 0.72
	var direction_sign: float = -1.0 if _signed_speed < 0.0 else 1.0
	rotate_y(-steer * steering_rate * steering_response * direction_sign * delta)

	var forward := -global_basis.z
	var target_velocity := forward * _signed_speed
	var grip: float = 3.0 if handbrake else 10.0
	_horizontal_velocity = _horizontal_velocity.lerp(target_velocity, clampf(delta * grip, 0.0, 1.0))

	velocity.x = _horizontal_velocity.x
	velocity.z = _horizontal_velocity.z
	if not is_on_floor():
		velocity.y -= 16.0 * delta
	else:
		velocity.y = -0.35
	move_and_slide()

	speed_kmh = absf(_signed_speed) * 3.6
	rpm = clampf(850.0 + speed_kmh * 62.0 + (900.0 if throttle else 0.0), 800.0, 7200.0)
	if automatic:
		gear = -1 if reversing else clampi(1 + int(speed_kmh / 32.0), 1, 6)
	else:
		gear = -1 if reversing else clampi(gear, 1, 6)

func reset_car(at: Vector3, facing: float) -> void:
	global_position = at
	rotation.y = facing
	_signed_speed = 0.0
	_horizontal_velocity = Vector3.ZERO
	velocity = Vector3.ZERO
	steer = 0.0
	throttle = false
	brake = false
	handbrake = false

func toggle_transmission() -> void:
	automatic = not automatic

func shift_gear() -> void:
	if not automatic:
		gear = gear % 6 + 1
