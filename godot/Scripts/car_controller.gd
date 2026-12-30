extends RigidBody3D
class_name CityDriveCar

signal collision_damage(amount: int, total_damage: int)

## Four contact-patch forces, simplified brush tyre model and torque-based drivetrain.
## Torque is converted through engine curve, selected ratio, final drive and wheel radius.
@export var vehicle_mass_kg := 1480.0
@export var final_drive := 3.42
@export var wheel_radius := 0.335
@export var gear_ratios: Array[float] = [3.60, 2.19, 1.41, 1.00, 0.83, 0.68]
@export var dry_friction := 1.05
@export var wet_friction := 0.62
@export var tyre_compound_grip := 1.0
@export var wet_surface := false
@export var steering_lock_low_speed := 0.58
@export var steering_lock_high_speed := 0.16
@export var wheelbase := 2.72
@export var track_width := 1.58

var engine_running := false
var damage_percent := 0
var tyre_squeal_level := 0.0
var throttle := 0.0
var brake := false
var handbrake := false
var steer := 0.0
var speed_kmh := 0.0
var rpm := 780.0
var gear := 1
var automatic := true
var selector := "P"
var abs_active := false
var traction_control_active := false
var _smooth_steer := 0.0
var _shift_timer := 0.0
var _shift_cut := false
var _drive_force := 0.0
var _last_forward_speed := 0.0
var _wheel_omega := [0.0, 0.0, 0.0, 0.0]
var grounded_wheel_count := 0
var drive_block_reason := ""

const WHEEL_MOUNTS := [Vector3(-0.79, -0.10, -1.28), Vector3(0.79, -0.10, -1.28), Vector3(-0.79, -0.10, 1.28), Vector3(0.79, -0.10, 1.28)]
const BRAKE_MAX_FORCE := 11200.0
const LONG_STIFFNESS := 9200.0
const LAT_STIFFNESS := 7600.0
const ABS_SLIP_LIMIT := 0.19
const REDLINE := 6500.0
const IDLE_RPM := 780.0

func _ready() -> void:
	contact_monitor = true
	max_contacts_reported = 8
	body_entered.connect(_on_body_entered)
	mass = vehicle_mass_kg
	linear_damp = 0.015
	angular_damp = 1.8
	can_sleep = false
	continuous_cd = true

func _physics_process(delta: float) -> void:
	_smooth_steer = move_toward(_smooth_steer, steer, delta * (4.5 + absf(speed_kmh) * 0.025))
	_shift_timer = maxf(_shift_timer - delta, 0.0)
	_shift_cut = _shift_timer > 0.0
	# Accelerator in Drive is an explicit release command for the parking brake.
	if engine_running and selector == "D" and throttle > 0.01:
		handbrake = false
	_update_powertrain(delta)
	_apply_tyre_forces(delta)
	speed_kmh = Vector2(linear_velocity.x, linear_velocity.z).length() * 3.6

func _on_body_entered(_body: Node) -> void:
	var impact_speed := linear_velocity.length()
	if impact_speed < 7.0:
		return
	var amount := clampi(roundi((impact_speed - 6.0) * 5.0), 5, 35)
	damage_percent = mini(100, damage_percent + amount)
	collision_damage.emit(amount, damage_percent)

func _engine_torque(engine_rpm: float) -> float:
	var normalized := clampf((engine_rpm - 800.0) / 5700.0, 0.0, 1.0)
	return 245.0 * smoothstep(0.0, 0.55, normalized) * (1.0 - 0.34 * smoothstep(0.55, 1.0, normalized))

func _update_powertrain(delta: float) -> void:
	if not engine_running:
		rpm = 0.0
		_drive_force = 0.0
		return
	var forward_speed := -global_basis.z.dot(linear_velocity)
	var ratio := gear_ratios[clampi(gear - 1, 0, 5)]
	var wheel_rpm := absf(forward_speed) / (TAU * wheel_radius) * 60.0
	var coupled_rpm := wheel_rpm * ratio * final_drive
	if selector == "P" or selector == "N":
		rpm = move_toward(rpm, IDLE_RPM + 900.0 * throttle, delta * 1700.0)
	else:
		rpm = clampf(maxf(IDLE_RPM, coupled_rpm), IDLE_RPM, REDLINE + 250.0)
		if throttle > 0.01 and absf(forward_speed) < 1.0:
			rpm = move_toward(rpm, 1900.0, delta * 2400.0)
	var load := clampf(throttle, 0.0, 1.0) if throttle > 0.01 else (0.18 if selector == "D" else 0.0)
	if automatic and selector == "D" and not _shift_cut:
		var upshift_at := 3000.0 - load * 380.0
		var downshift_at := 1350.0 + load * 250.0
		if throttle > 0.88 and load > 0.88 and rpm < 4200.0 and gear > 1:
			_downshift() # kickdown under high accelerator demand
		elif rpm > upshift_at and gear < 6:
			_upshift()
		elif rpm < downshift_at and gear > 1:
			_downshift()
	if rpm > REDLINE:
		_shift_cut = true # over-rev protection cuts engine torque
	_drive_force = 0.0
	if selector == "D" or selector == "R":
		var selected_ratio := ratio if selector == "D" else 3.25
		var torque_input := clampf(throttle, 0.0, 1.0) if throttle > 0.01 else (0.17 if selector == "D" else 0.0)
		if _shift_cut: torque_input = 0.0 # torque interruption during gear change
		_drive_force = _engine_torque(rpm) * selected_ratio * final_drive * 0.88 / wheel_radius * torque_input
		if selector == "R": _drive_force = -_drive_force
		if throttle <= 0.01 and selector == "D" and absf(forward_speed) > 1.0:
			_drive_force -= signf(forward_speed) * 170.0 # engine braking

func _upshift() -> void:
	if gear < 6:
		gear += 1
		_shift_timer = 0.34

func _downshift() -> void:
	if gear > 1:
		gear -= 1
		_shift_timer = 0.34

func select_gear(next_selector: String) -> bool:
	var requested := next_selector.to_upper()
	if not ["P", "R", "N", "D"].has(requested): return false
	if selector == "P" and requested != "P" and not brake: return false
	if absf(speed_kmh) > 1.5 and requested in ["P", "R"]: return false
	selector = requested
	if requested in ["D", "R"]: gear = 1
	return true

func _apply_tyre_forces(delta: float) -> void:
	var space := get_world_3d().direct_space_state
	var speed_ms := linear_velocity.length()
	var max_steer := lerpf(steering_lock_low_speed, steering_lock_high_speed, clampf(speed_ms / 48.0, 0.0, 1.0))
	var front_angle := _smooth_steer * max_steer
	var forward_speed := -linear_velocity.dot(global_basis.z)
	var longitudinal_accel := (forward_speed - _last_forward_speed) / maxf(delta, 0.001)
	_last_forward_speed = forward_speed
	var load_transfer := clampf(-longitudinal_accel * 0.012, -0.10, 0.10)
	var total_load := vehicle_mass_kg * 9.81
	var front_load := total_load * (0.54 + load_transfer)
	var rear_load := total_load - front_load
	var mu := (wet_friction if wet_surface else dry_friction) * tyre_compound_grip
	grounded_wheel_count = 0
	var abs_brake := brake
	abs_active = false
	traction_control_active = false
	tyre_squeal_level = 0.0
	for i in range(4):
		var origin: Vector3 = global_transform * WHEEL_MOUNTS[i] + Vector3.UP * 0.30
		var query := PhysicsRayQueryParameters3D.create(origin, origin - Vector3.UP * 0.78)
		query.exclude = [get_rid()]
		var hit := space.intersect_ray(query)
		if hit.is_empty(): continue
		grounded_wheel_count += 1
		var normal: Vector3 = hit.normal
		var wheel_forward := -global_basis.z
		if i < 2:
			var angle := front_angle
			if absf(front_angle) > 0.001:
				var turn_radius := wheelbase / tan(front_angle)
				var half_track := track_width * 0.5
				angle = atan(wheelbase / (turn_radius + (half_track if i == 0 else -half_track)))
			wheel_forward = (global_basis * Vector3(sin(angle), 0.0, -cos(angle))).normalized()
		var wheel_right := wheel_forward.cross(normal).normalized()
		var arm: Vector3 = hit.position - global_position
		var contact_velocity := linear_velocity + angular_velocity.cross(arm)
		var longitudinal_speed := contact_velocity.dot(wheel_forward)
		var lateral_speed := contact_velocity.dot(wheel_right)
		var slip_ratio: float = (_wheel_omega[i] * wheel_radius - longitudinal_speed) / maxf(absf(longitudinal_speed), 2.0)
		var slip_angle: float = atan2(lateral_speed, maxf(absf(longitudinal_speed), 1.0))
		tyre_squeal_level = maxf(tyre_squeal_level, clampf((absf(slip_angle) - 0.10) * 3.0 + (absf(slip_ratio) - 0.18) * 0.8, 0.0, 1.0))
		var axle_load := front_load * 0.5 if i < 2 else rear_load * 0.5
		var max_force := mu * axle_load
		var long_force := clampf(slip_ratio * LONG_STIFFNESS, -max_force, max_force)
		var lat_force := clampf(-slip_angle * LAT_STIFFNESS, -max_force, max_force)
		if selector == "P":
			long_force -= signf(longitudinal_speed) * minf(9000.0, max_force)
		if abs_brake:
			var brake_request := BRAKE_MAX_FORCE * (0.31 if i < 2 else 0.19)
			if absf(slip_ratio) > ABS_SLIP_LIMIT:
				brake_request *= 0.58
				abs_active = true
			long_force -= signf(longitudinal_speed) * minf(brake_request, max_force)
		if i >= 2 and handbrake:
			long_force -= signf(longitudinal_speed) * minf(7200.0, max_force)
		if i >= 2 and selector in ["D", "R"]:
			long_force += _drive_force * 0.5
		if absf(slip_ratio) > 0.28 and throttle > 0.01:
			traction_control_active = true
			long_force *= 0.72
		var combined := Vector2(long_force, lat_force)
		if combined.length() > max_force:
			combined = combined.normalized() * max_force
		long_force = combined.x
		lat_force = combined.y
		apply_force(wheel_forward * long_force + wheel_right * lat_force, arm)
		_wheel_omega[i] = lerpf(_wheel_omega[i], longitudinal_speed / wheel_radius, 0.12)
	if not engine_running:
		drive_block_reason = "ENGINE OFF"
	elif selector != "D":
		drive_block_reason = "SELECT DRIVE"
	elif brake:
		drive_block_reason = "FOOT BRAKE HELD"
	elif handbrake:
		drive_block_reason = "HANDBRAKE HELD"
	elif grounded_wheel_count == 0:
		drive_block_reason = "NO WHEEL-ROAD CONTACT"
	elif throttle <= 0.01:
		drive_block_reason = "NO ACCELERATOR INPUT"
	else:
		drive_block_reason = ""

func reset_car(at: Vector3, facing: float) -> void:
	engine_running = false
	damage_percent = 0
	global_transform = Transform3D(Basis(Vector3.UP, facing), at)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	speed_kmh = 0.0
	rpm = 0.0
	_last_forward_speed = 0.0
	_smooth_steer = 0.0
	tyre_squeal_level = 0.0
	steer = 0.0
	throttle = 0.0
	brake = true
	handbrake = false
	selector = "P"
	gear = 1
	for i in range(4): _wheel_omega[i] = 0.0

func start_engine() -> bool:
	if engine_running:
		return true
	if selector != "P" or speed_kmh > 0.5:
		return false
	engine_running = true
	rpm = IDLE_RPM
	return true

func stop_engine() -> void:
	engine_running = false
	throttle = 0.0
	rpm = 0.0
	_drive_force = 0.0

func manual_shift_up() -> void:
	if not automatic and selector == "D": _upshift()

func manual_shift_down() -> void:
	if not automatic and selector == "D": _downshift()

func toggle_transmission() -> void:
	automatic = not automatic

func shift_gear(direction: int = 1) -> void:
	if not automatic and selector == "D":
		gear = clampi(gear + signi(direction), 1, 6)
