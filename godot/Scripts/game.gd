extends Node3D

const CarScript = preload("res://Scripts/car_controller.gd")
const MenuFlowScript = preload("res://Scripts/menu_flow.gd")
const OnboardingScript = preload("res://Scripts/onboarding_manager.gd")
const SteeringWheelScript = preload("res://Scripts/steering_wheel_control.gd")
const SpeedometerScript = preload("res://Scripts/speedometer_control.gd")
const MinimapScript = preload("res://Scripts/minimap_control.gd")
const ROAD := Color(0.105, 0.115, 0.13)
const GRASS := Color(0.16, 0.28, 0.19)
const SIDEWALK := Color(0.48, 0.49, 0.47)
const CURB := Color(0.76, 0.75, 0.68)

enum DriveMode { FREE_DRIVE, PARKING, RACE }

var car: CityDriveCar
var car_visual: Node3D
var camera: Camera3D
var camera_view := 2
var session_ready := false
var hud_layer: CanvasLayer
var onboarding: CityDriveOnboarding
var menu_flow: CityDriveMenuFlow
var steering_wheel: CityDriveSteeringWheel
var gear_selector: CityDriveGearSelector
var configured_steering_axis := -1
var configured_steering_device := 0
var steering_deadzone := 0.08
var steering_inverted := false
var world_environment: WorldEnvironment
var sun_light: DirectionalLight3D
var route_probes: Array[ReflectionProbe] = []
var day_phase := 0.42
var _last_throttle_input := false
var _last_brake_input := false
var _last_abs_state := false
var mode := DriveMode.FREE_DRIVE
var mode_time := 0.0
var checkpoint_index := 0
var race_points: Array[Vector3] = []
var parking_target := Vector3(68.0, 0.15, 38.0)
var current_level := 1
var level_time_limit := 180.0
var parking_bay_width := 6.5
var parking_bay_depth := 9.0
var parking_bay_marker: Node3D
var mission_route_instance: MeshInstance3D
var mission_started := false
var mission_finished := false
var mission_time_left := 180.0
var mission_route_points: Array[Vector3] = []
var mission_route_index := 1
var mission_result_overlay: ColorRect
var mission_result_label: Label
var mission_retry_button: Button
var mission_next_button: Button
var mission_crash_penalty := 0
var mission_failure_reason := "TIME EXPIRED"
var traffic_help_active := false

var info_label: Label
var speed_label: Label
var rpm_label: Label
var gear_label: Label
var mode_label: Label
var timer_label: Label
var coin_label: Label
var clock_label: Label
var speedometer: CityDriveSpeedometer
var minimap: CityDriveMinimap
var left_indicator: Button
var right_indicator: Button
var horn_player: AudioStreamPlayer
var horn_button_control: Button
var handbrake_button_control: Button
var engine_player: AudioStreamPlayer
var music_player: AudioStreamPlayer
var tyre_squeal_player: AudioStreamPlayer
var gear_click_player: AudioStreamPlayer
var indicator_click_player: AudioStreamPlayer
var manual_up_button: Button
var manual_down_button: Button
var brake_lamps: Array[MeshInstance3D] = []
var reverse_lamps: Array[MeshInstance3D] = []
var crash_scratches: Array[MeshInstance3D] = []
var cockpit_dials: Array[MeshInstance3D] = []
var vehicle_wheels: Array[Node3D] = []
var vehicle_wheel_pivots: Array[Node3D] = []
var vehicle_door_pivots: Array[Node3D] = []
var indicator_lamps: Array[MeshInstance3D] = []
var cockpit_steering_wheel: MeshInstance3D
var fuel_level := 0.82
var pause_button: Button
var engine_start_button: Button
var pause_overlay: Control
var settings_values := {"graphics": "Medium", "shadows": "On", "traffic": "Low", "view_distance": "Near", "steering": "Wheel", "sensitivity": 0.85, "control_size": 1.0, "gearbox": "Auto", "traffic_help": "On", "route_line": "On", "music": 0.65, "engine_sound": 0.8, "horn_sound": 0.8}
var setting_buttons: Dictionary = {}
var settings_tab_buttons: Dictionary = {}
var settings_content: VBoxContainer
var brake_pedal_control: CityDrivePedalControl
var accelerator_pedal_control: CityDrivePedalControl
var route_line_instance: MeshInstance3D
var moving_vehicle_probe: ReflectionProbe
var mirror_viewports: Array[SubViewport] = []
var mirror_cameras: Array[Camera3D] = []
var mirror_controls: Array[TextureRect] = []
var mirror_frames: Array[Panel] = []
var mirror_toggle_buttons: Array[Button] = []
var steering_buttons: HBoxContainer
var indicator_direction := 0
var indicator_clock := 0.0
var session_elapsed := 0.0
var _traffic_note_sent := false
var _parking_note_sent := false

var touch := {
	"left": false,
	"right": false,
	"accel": false,
	"brake": false,
	"handbrake": false
}

var traffic: Array[Node3D] = []
var traffic_signals: Array = []
var traffic_brake_lamps: Array = []
var traffic_light_phase := 0.0
var traffic_distance: Array[float] = []
var traffic_speed: Array[float] = []
var pedestrians: Array[Dictionary] = []
var material_cache: Dictionary = {}
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	Engine.max_fps = 30 if OS.get_name() == "Android" else 0
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	if OS.get_name() == "Android":
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	rng.seed = 20261223
	_ensure_audio_bus("Engine")
	_ensure_audio_bus("Music")
	_ensure_audio_bus("SFX")
	# Engine remains silent and off until the player presses START.
	_build_world()
	_build_player()
	_build_hud()
	_set_setting("graphics", settings_values["graphics"])
	_set_setting("shadows", settings_values["shadows"])
	_set_setting("traffic", settings_values["traffic"])
	_set_setting("view_distance", settings_values["view_distance"])
	_set_setting("steering", settings_values["steering"])
	_set_setting("gearbox", settings_values["gearbox"])
	_set_setting("route_line", settings_values["route_line"])
	_set_mode(DriveMode.FREE_DRIVE)
	onboarding = OnboardingScript.new()
	add_child(onboarding)
	menu_flow = MenuFlowScript.new()
	menu_flow.driving_started.connect(_on_driving_started)
	add_child(menu_flow)

func _play_boot_engine_sting() -> void:
	# Short synthetic engine-rev sting while the brand screen is visible.
	var sample_rate := 22050
	var sample_count := int(sample_rate * 0.72)
	var bytes := PackedByteArray()
	bytes.resize(sample_count * 2)
	for i in range(sample_count):
		var t := float(i) / float(sample_rate)
		var frequency := lerpf(58.0, 178.0, t / 0.72)
		var envelope := sin(PI * t / 0.72) * 0.52
		var sample := sin(TAU * frequency * t) * envelope
		bytes.encode_s16(i * 2, int(sample * 19000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.data = bytes
	var player := AudioStreamPlayer.new()
	player.stream = wav
	player.finished.connect(player.queue_free)
	add_child(player)
	player.play()

func _process(delta: float) -> void:
	if car == null:
		return

	_update_camera(delta)
	_update_mirrors()
	for reverse_lamp in reverse_lamps:
		var reverse_material := reverse_lamp.material_override as StandardMaterial3D
		if reverse_material != null:
			reverse_material.emission_energy_multiplier = 1.6 if car.selector == "R" else 0.0
	_update_day_cycle(delta)
	if session_ready:
		session_elapsed += delta
		clock_label.text = "TIME  %02d:%02d" % [int(session_elapsed) / 60, int(session_elapsed) % 60]
	if mission_started and not mission_finished:
		mission_time_left = maxf(mission_time_left - delta, 0.0)
		var seconds_left := int(ceil(mission_time_left))
		timer_label.visible = true
		timer_label.text = "LEVEL %d  %02d:%02d" % [current_level, seconds_left / 60, seconds_left % 60]
		_update_mission_route_progress()
		if mission_time_left <= 0.0:
			mission_failure_reason = "TIME EXPIRED"
			_finish_mission(false)
		elif mission_route_index >= mission_route_points.size() and _is_vehicle_inside_parking_bay() and car.speed_kmh < 1.0 and car.selector == "P":
			_finish_mission(true)
	for brake_lamp in brake_lamps:
		if is_instance_valid(brake_lamp):
			var lamp_material := brake_lamp.material_override as StandardMaterial3D
			if lamp_material != null:
				lamp_material.emission_energy_multiplier = 2.4 if car.brake else 0.75
	if car.engine_running:
		fuel_level = maxf(fuel_level - car.throttle * delta * 0.0003, 0.0)
	for needle in cockpit_dials:
		if is_instance_valid(needle):
			var dial_kind := str(needle.get_meta("dial_kind", "speed"))
			if dial_kind == "speed": needle.rotation.z = lerpf(-0.85, 0.85, clampf(car.speed_kmh / 240.0, 0.0, 1.0))
			elif dial_kind == "rpm": needle.rotation.z = lerpf(-0.85, 0.85, clampf(car.rpm / 6500.0, 0.0, 1.0))
			else: needle.rotation.z = lerpf(-0.85, 0.85, 1.0 - fuel_level)
	if engine_player != null:
		if car.engine_running:
			if not engine_player.playing: engine_player.play()
			engine_player.pitch_scale = clampf(car.rpm / 1250.0, 0.65, 3.2)
			engine_player.volume_db = lerpf(-17.0, -7.0, clampf(car.speed_kmh / 150.0, 0.0, 1.0))
		elif engine_player.playing:
			engine_player.stop()
	if tyre_squeal_player != null:
		if car.tyre_squeal_level > 0.18:
			if not tyre_squeal_player.playing: tyre_squeal_player.play()
			tyre_squeal_player.volume_db = linear_to_db(maxf(car.tyre_squeal_level * 0.65, 0.001))
			tyre_squeal_player.pitch_scale = 0.82 + car.tyre_squeal_level * 0.55
		elif tyre_squeal_player.playing:
			tyre_squeal_player.stop()
	if speedometer != null:
		speedometer.speed_kmh = car.speed_kmh
		speedometer.queue_redraw()
	if minimap != null:
		minimap.player_position = Vector2(clampf((car.global_position.x + 125.0) / 250.0, 0.0, 1.0), clampf((car.global_position.z + 125.0) / 250.0, 0.0, 1.0))
		minimap.route_points = PackedVector2Array()
		for point in mission_route_points:
			minimap.route_points.append(Vector2((point.x + 125.0) / 250.0, (point.z + 125.0) / 250.0))
		minimap.route_index = mission_route_index
		minimap.heading = car.rotation.y
		minimap.queue_redraw()
	_update_indicator_ui(delta)
	_update_vehicle_indicators()
	if not _traffic_note_sent and car.speed_kmh > 5.0:
		_traffic_note_sent = true
		onboarding.trigger("traffic")
	if not _parking_note_sent and car.global_position.distance_to(parking_target) < 20.0:
		_parking_note_sent = true
		onboarding.trigger("parking")
	_update_pedestrians(delta)
	traffic_light_phase = fposmod(traffic_light_phase + delta, 18.0)
	_update_traffic_signals()
	_update_player_traffic_help()
	for i in range(traffic.size()):
		var safe_speed := traffic_speed[i]
		for other_index in range(traffic.size()):
			if other_index != i and traffic[i].global_position.distance_to(traffic[other_index].global_position) < 9.0:
				safe_speed = minf(safe_speed, 3.0)
		if car.global_position.distance_to(traffic[i].global_position) < 8.0:
			safe_speed = minf(safe_speed, 2.0)
		for pedestrian in pedestrians:
			var person: Node3D = pedestrian["node"]
			if traffic[i].global_position.distance_to(person.global_position) < 5.0:
				safe_speed = 0.0
				break
		var side := int(traffic_distance[i] / 144.0)
		var along := fposmod(traffic_distance[i], 144.0)
		if (side == 1 or side == 3) and absf(along - 72.0) < 14.0:
			if traffic_light_phase < 8.0:
				safe_speed = 0.0
			elif traffic_light_phase < 10.0:
				safe_speed = minf(safe_speed, 2.0)
		for brake_lamp in traffic_brake_lamps[i]:
			brake_lamp.visible = safe_speed < traffic_speed[i] - 0.5
		traffic_distance[i] = fposmod(traffic_distance[i] + delta * safe_speed, 576.0)
		_place_traffic(traffic[i], traffic_distance[i])

	speed_label.text = "%03d KM/H" % roundi(car.speed_kmh)
	rpm_label.text = "RPM %04d" % roundi(car.rpm)
	gear_label.text = car.selector + (" %d" % car.gear if car.selector in ["D", "R"] else "")
	if gear_selector != null and gear_selector.selected_gear != car.selector: gear_selector.set_selected_gear(car.selector)
	mode_label.text = ["FREE DRIVE", "PARKING", "RACE"][mode]

	if mode != DriveMode.FREE_DRIVE:
		mode_time -= delta
		timer_label.text = "TIME  %.1f" % maxf(mode_time, 0.0)
		if mode == DriveMode.PARKING:
			var distance := Vector2(car.global_position.x - parking_target.x, car.global_position.z - parking_target.z).length()
			info_label.text = "PARK IN BAY  %.0fm" % distance
			if distance < 3.0 and car.speed_kmh < 3.0:
				_finish_mode("PARKING SUCCESS")
		elif mode == DriveMode.RACE:
			if checkpoint_index < race_points.size():
				var distance_to_gate := car.global_position.distance_to(race_points[checkpoint_index])
				info_label.text = "CHECKPOINT %d/%d" % [checkpoint_index + 1, race_points.size()]
				if distance_to_gate < 10.0:
					checkpoint_index += 1
					if checkpoint_index >= race_points.size():
						_finish_mode("RACE FINISHED")
		if mode != DriveMode.FREE_DRIVE and mode_time <= 0.0:
			_set_mode(DriveMode.FREE_DRIVE)
			info_label.text = "TIME UP - FREE DRIVE"

func _physics_process(_delta: float) -> void:
	if car == null or not session_ready: return
	var axis_value := 0.0
	if configured_steering_axis >= 0:
		axis_value = Input.get_joy_axis(configured_steering_device, configured_steering_axis)
	elif Input.get_connected_joypads().size() > 0:
		axis_value = Input.get_joy_axis(Input.get_connected_joypads()[0], JOY_AXIS_LEFT_X)
	if absf(axis_value) < steering_deadzone: axis_value = 0.0
	else: axis_value = signf(axis_value) * (absf(axis_value) - steering_deadzone) / (1.0 - steering_deadzone)
	if steering_inverted: axis_value = -axis_value
	var touch_steer := 0.0
	match str(settings_values["steering"]):
		"Wheel":
			touch_steer = steering_wheel.steering_value if steering_wheel != null else 0.0
		"Buttons":
			touch_steer = float(int(bool(touch.get("right", false))) - int(bool(touch.get("left", false))))
		"Tilt":
			if OS.get_name() == "Android": touch_steer = clampf(Input.get_accelerometer().x / 5.0, -1.0, 1.0)
	car.steer = clampf(axis_value + touch_steer, -1.0, 1.0)
	var keyboard_throttle := Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
	car.throttle = maxf(float(touch.get("accel", 0.0)), 1.0 if keyboard_throttle else 0.0)
	car.brake = bool(touch.get("brake", false)) or Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
	var requested_handbrake := bool(touch.get("handbrake", false)) or Input.is_key_pressed(KEY_SPACE)
	if car.engine_running and car.selector == "D" and car.throttle > 0.01:
		# Pressing the accelerator in Drive releases the parking brake automatically.
		requested_handbrake = false
		touch["handbrake"] = false
		if handbrake_button_control != null:
			handbrake_button_control.button_pressed = false
	car.handbrake = requested_handbrake
	if car.selector == "D" and car.engine_running and car.throttle > 0.08 and not car.drive_block_reason.is_empty():
		if car.drive_block_reason in ["FOOT BRAKE HELD", "HANDBRAKE HELD", "NO WHEEL-ROAD CONTACT"]:
			info_label.text = "MOVEMENT BLOCKED: " + car.drive_block_reason
	if car.throttle > 0.01 and not _last_throttle_input: onboarding.trigger("acceleration")
	if car.brake and not _last_brake_input: onboarding.trigger("braking")
	if car.abs_active and not _last_abs_state: onboarding.trigger("abs")
	_last_throttle_input = car.throttle > 0.01
	_last_brake_input = car.brake
	_last_abs_state = car.abs_active

func _on_driving_started(settings: Dictionary) -> void:
	session_ready = true
	hud_layer.visible = true
	camera_view = 0
	car.automatic = str(settings.get("transmission", "Auto")) == "Auto"
	_set_setting("gearbox", "Auto" if car.automatic else "Manual")
	configured_steering_axis = int(settings.get("axis", -1))
	configured_steering_device = int(settings.get("device", 0))
	steering_deadzone = float(settings.get("deadzone", 0.08))
	steering_inverted = bool(settings.get("invert", false))
	var compound := str(settings.get("tyres", "Road"))
	car.tyre_compound_grip = 1.12 if compound == "Sport" else (0.92 if compound == "Wet" else 1.0)
	var paint_name := str(settings.get("paint", "Midnight Blue"))
	var paint := Color(0.045, 0.12, 0.30) if paint_name == "Midnight Blue" else (Color(0.12, 0.14, 0.17) if paint_name == "Graphite" else (Color(0.82, 0.84, 0.82) if paint_name == "Pearl White" else Color(0.55, 0.035, 0.025)))
	if car_visual == null:
		car_visual = _make_cc0_vehicle_model("suv", paint, Vector3(4.9, 2.0, 1.9), true)
		car_visual.name = "PlayerVehicleVisual"
		car.add_child(car_visual)
	else:
		_set_cc0_vehicle_paint(car_visual, paint)
	var traffic_setting := str(settings.get("traffic", "Medium"))
	_set_setting("traffic", traffic_setting)
	car.wet_surface = str(settings.get("weather", "Clear")) == "Rain"
	if car.wet_surface: onboarding.trigger("wet_road")
	if bool(settings.get("ssr", true)) and RenderingServer.get_current_rendering_method() == "forward_plus": onboarding.trigger("reflection")
	onboarding.trigger("city")
	if world_environment != null:
		world_environment.environment.background_mode = Environment.BG_SKY if bool(settings.get("sky", true)) else Environment.BG_COLOR
	_set_setting("graphics", str(settings.get("quality", "Low")))
	_set_setting("shadows", str(settings.get("shadows", settings_values["shadows"])))
	_set_setting("view_distance", str(settings.get("view_distance", settings_values["view_distance"])))
	if str(settings.get("scenario", "Free Roam")) == "Time Trial": _set_mode(DriveMode.RACE)
	else: _set_mode(DriveMode.FREE_DRIVE)
	car.engine_running = false
	car.brake = true
	car.select_gear("P")
	engine_start_button.text = "ENGINE"
	engine_start_button.disabled = false
	onboarding.trigger("first_launch")
	if str(settings.get("control_preset", "Touch Wheel")) == "USB Wheel": onboarding.trigger("steering_calibration")
	elif str(settings.get("control_preset", "Touch Wheel")) == "Gamepad": onboarding.trigger("gamepad")
	call_deferred("_start_city_music")

func _start_city_music() -> void:
	if music_player != null:
		music_player.stream_paused = false
		music_player.play()

func _build_world() -> void:
	_build_environment()
	_add_box("Terrain", Vector3(0, -0.4, 0), Vector3(250, 0.5, 250), GRASS, true)
	_build_roads()
	_build_roadside_details()
	_build_city_blocks()
	_build_civic_landmarks()
	_build_market_district()
	_build_trees_and_street_furniture()
	_build_pedestrians()
	_build_traffic()

	race_points = [
		Vector3(55, 0.5, 68),
		Vector3(68, 0.5, -55),
		Vector3(-55, 0.5, -68),
		Vector3(-68, 0.5, 55)
	]
	for point in race_points:
		_add_box("Race gate", point + Vector3(0, 1.2, 0), Vector3(3.2, 2.4, 0.35), Color(1.0, 0.56, 0.06), false)
	_add_box("Starting parking bay", Vector3(0.0, 0.15, 75.0), Vector3(6.5, 0.12, 9.0), Color(0.18, 0.30, 0.72), false)
	_configure_mission_level()

func _configure_mission_level() -> void:
	match current_level:
		1:
			parking_target = Vector3(68.0, 0.15, 38.0)
			parking_bay_width = 6.5
			parking_bay_depth = 9.0
			level_time_limit = 180.0
		2:
			parking_target = Vector3(-68.0, 0.15, -38.0)
			parking_bay_width = 5.5
			parking_bay_depth = 8.2
			level_time_limit = 240.0
		_:
			parking_target = Vector3(68.0, 0.15, -38.0)
			parking_bay_width = 4.8
			parking_bay_depth = 7.5
			level_time_limit = 300.0
	mission_time_left = level_time_limit
	_build_parking_bay_marker()
	_build_mission_route()

func _build_parking_bay_marker() -> void:
	if parking_bay_marker != null and is_instance_valid(parking_bay_marker):
		parking_bay_marker.queue_free()
	parking_bay_marker = Node3D.new()
	parking_bay_marker.name = "Level%dGreenParkingBay" % current_level
	parking_bay_marker.position = parking_target
	var green := Color(0.08, 0.82, 0.30)
	var half_width := parking_bay_width * 0.5
	var half_depth := parking_bay_depth * 0.5
	_add_child_box(parking_bay_marker, Vector3(parking_bay_width, 0.05, 0.12), Vector3(0, 0.08, -half_depth), green)
	_add_child_box(parking_bay_marker, Vector3(parking_bay_width, 0.05, 0.12), Vector3(0, 0.08, half_depth), green)
	_add_child_box(parking_bay_marker, Vector3(0.12, 0.05, parking_bay_depth), Vector3(-half_width, 0.08, 0), green)
	_add_child_box(parking_bay_marker, Vector3(0.12, 0.05, parking_bay_depth), Vector3(half_width, 0.08, 0), green)
	add_child(parking_bay_marker)

func _build_mission_route() -> void:
	if mission_route_instance != null and is_instance_valid(mission_route_instance):
		mission_route_instance.queue_free()
	match current_level:
		1:
			mission_route_points = [Vector3(0.0, 0.24, 75.0), Vector3(48.0, 0.24, 72.0), Vector3(68.0, 0.24, 72.0), Vector3(68.0, 0.24, 38.0)]
		2:
			mission_route_points = [Vector3(0.0, 0.24, 75.0), Vector3(0.0, 0.24, 72.0), Vector3(-68.0, 0.24, 72.0), Vector3(-68.0, 0.24, -72.0), Vector3(-68.0, 0.24, -38.0)]
		_:
			mission_route_points = [Vector3(0.0, 0.24, 75.0), Vector3(48.0, 0.24, 72.0), Vector3(68.0, 0.24, 72.0), Vector3(-68.0, 0.24, 72.0), Vector3(-68.0, 0.24, -72.0), Vector3(68.0, 0.24, -72.0), Vector3(68.0, 0.24, -38.0)]
	var route_mesh := ImmediateMesh.new()
	var route_material := StandardMaterial3D.new()
	route_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	route_material.albedo_color = Color(0.08, 0.78, 1.0, 0.95)
	route_material.emission_enabled = true
	route_material.emission = Color(0.04, 0.55, 1.0)
	route_material.emission_energy_multiplier = 1.8
	route_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, route_material)
	for point in mission_route_points:
		route_mesh.surface_add_vertex(point)
	route_mesh.surface_end()
	mission_route_instance = MeshInstance3D.new()
	mission_route_instance.name = "Level%dRouteLine" % current_level
	mission_route_instance.mesh = route_mesh
	mission_route_instance.visible = str(settings_values.get("route_line", "On")) == "On"
	route_line_instance = mission_route_instance
	add_child(mission_route_instance)

func _update_mission_route_progress() -> void:
	while mission_route_index < mission_route_points.size():
		if car.global_position.distance_to(mission_route_points[mission_route_index]) > 9.0:
			break
		mission_route_index += 1
	if minimap != null:
		minimap.route_index = mission_route_index
		minimap.queue_redraw()

func _is_vehicle_inside_parking_bay() -> bool:
	for x in [-0.99, 0.99]:
		for z in [-2.44, 2.44]:
			var corner: Vector3 = car.global_transform * Vector3(x, 0.0, z)
			if absf(corner.x - parking_target.x) > parking_bay_width * 0.5 - 0.08 or absf(corner.z - parking_target.z) > parking_bay_depth * 0.5 - 0.08:
				return false
	return true

func _on_collision_damage(amount: int, total_damage: int) -> void:
	if not mission_started or mission_finished:
		return
	mission_crash_penalty += amount * 10
	_add_crash_scratches(amount)
	if total_damage >= 70:
		mission_failure_reason = "HEAVY DAMAGE"
		_finish_mission(false)

func _add_crash_scratches(amount: int) -> void:
	if car_visual == null:
		return
	var scratch_count := clampi(amount, 1, 5)
	for i in range(scratch_count):
		if crash_scratches.size() >= 24:
			break
		var scratch := MeshInstance3D.new()
		var scratch_mesh := BoxMesh.new()
		scratch_mesh.size = Vector3(0.018, 0.018, rng.randf_range(0.18, 0.42))
		scratch.mesh = scratch_mesh
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		scratch.position = Vector3(side * 1.005, rng.randf_range(0.42, 0.72), rng.randf_range(-1.55, 1.55))
		scratch.rotation.y = rng.randf_range(-0.22, 0.22)
		scratch.material_override = _material(Color(0.64, 0.65, 0.63))
		car_visual.add_child(scratch)
		crash_scratches.append(scratch)

func _finish_mission(success: bool) -> void:
	mission_finished = true
	mission_started = false
	_reset_touch_controls()
	car.brake = true
	var center_error := Vector2(car.global_position.x - parking_target.x, car.global_position.z - parking_target.z).length()
	var alignment := absf(car.global_basis.z.dot(Vector3.FORWARD))
	var parking_accuracy := maxi(0, 1000 - roundi(center_error * 120.0) - roundi((1.0 - alignment) * 500.0))
	var score := maxi(0, int(mission_time_left * 10.0) + (parking_accuracy if success else 0) - mission_crash_penalty)
	mission_result_label.text = ("LEVEL %d COMPLETE" % current_level if success else mission_failure_reason) + "\nSCORE  %d" % score
	mission_retry_button.text = "RETRY"
	mission_retry_button.position = Vector2(24, 135)
	mission_next_button.visible = success and current_level < 3
	mission_result_overlay.visible = true

func _start_next_level() -> void:
	if current_level >= 3:
		return
	current_level += 1
	mission_result_overlay.visible = false
	mission_finished = false
	mission_started = false
	mission_crash_penalty = 0
	mission_failure_reason = "TIME EXPIRED"
	for scratch in crash_scratches:
		if is_instance_valid(scratch): scratch.queue_free()
	crash_scratches.clear()
	mission_route_index = 1
	_configure_mission_level()
	car.reset_car(Vector3(0.0, 0.55, 75.0), PI * 0.5)
	if gear_selector != null: gear_selector.set_selected_gear("P")
	engine_start_button.text = "ENGINE"
	engine_start_button.disabled = false
	timer_label.visible = false
	info_label.text = "LEVEL %d  /  CITY MARKET DISTRICT" % current_level
	if minimap != null:
		minimap.route_index = 1
		minimap.queue_redraw()

func _retry_mission() -> void:
	get_tree().paused = false
	if pause_overlay != null: pause_overlay.visible = false
	if pause_button != null: pause_button.text = "Ⅱ"
	mission_result_overlay.visible = false
	mission_finished = false
	mission_started = false
	mission_time_left = level_time_limit
	mission_route_index = 1
	mission_crash_penalty = 0
	mission_failure_reason = "TIME EXPIRED"
	for scratch in crash_scratches:
		if is_instance_valid(scratch): scratch.queue_free()
	crash_scratches.clear()
	car.reset_car(Vector3(0.0, 0.55, 75.0), PI * 0.5)
	if gear_selector != null: gear_selector.set_selected_gear("P")
	engine_start_button.text = "ENGINE"
	engine_start_button.disabled = false
	timer_label.visible = false
	info_label.text = "CITY MARKET DISTRICT"
	if minimap != null:
		minimap.route_index = 1
		minimap.queue_redraw()

func _build_environment() -> void:
	var world_env := WorldEnvironment.new()
	world_environment = world_env
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.16, 0.38, 0.62)
	sky_material.sky_horizon_color = Color(0.63, 0.76, 0.86)
	sky_material.ground_bottom_color = Color(0.18, 0.22, 0.18)
	sky_material.ground_horizon_color = Color(0.57, 0.64, 0.60)
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.73, 0.78, 0.82)
	environment.ambient_light_energy = 0.78
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# SSR/SSAO only render on supported Forward+ hardware; probes are the mobile fallback.
	environment.ssr_enabled = false
	environment.ssr_max_steps = 64
	environment.ssr_fade_in = 0.15
	environment.ssr_fade_out = 2.0
	environment.ssao_enabled = false
	environment.ssao_radius = 2.0
	environment.ssao_intensity = 1.15
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.68, 0.76, 0.81)
	environment.fog_density = 0.0012
	world_env.environment = environment
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun_light = sun
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.light_energy = 1.28
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	add_child(sun)
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		environment.volumetric_fog_enabled = true
		environment.volumetric_fog_density = 0.008
		var cloud := FogVolume.new()
		cloud.shape = 0 # FogVolume ellipsoid shape enum value in Godot 4.4
		cloud.size = Vector3(180, 18, 180)
		cloud.position = Vector3(0, 62, 0)
		var cloud_material := FogMaterial.new()
		cloud_material.density = 0.035
		cloud_material.albedo = Color(0.72, 0.78, 0.84)
		cloud.material = cloud_material
		add_child(cloud)

func _build_roads() -> void:
	var road_lines: Array[float] = [-72.0, 0.0, 72.0]
	for z in road_lines:
		_add_box("East west asphalt", Vector3(0, -0.02, z), Vector3(250, 0.18, 15.0), ROAD, true)
		_add_box("North pavement", Vector3(0, 0.0, z + 10.0), Vector3(250, 0.28, 4.2), SIDEWALK, true)
		_add_box("South pavement", Vector3(0, 0.0, z - 10.0), Vector3(250, 0.28, 4.2), SIDEWALK, true)
		_add_box("North curb", Vector3(0, 0.14, z + 7.85), Vector3(250, 0.24, 0.36), CURB, false)
		_add_box("South curb", Vector3(0, 0.14, z - 7.85), Vector3(250, 0.24, 0.36), CURB, false)
		for x in range(-116, 117, 12):
			_add_box("Broken lane marker", Vector3(float(x), 0.09, z), Vector3(5.0, 0.025, 0.18), Color(0.94, 0.84, 0.53), false)

	for x in road_lines:
		_add_box("North south asphalt", Vector3(x, -0.02, 0), Vector3(15.0, 0.18, 250), ROAD, true)
		_add_box("East pavement", Vector3(x + 10.0, 0.0, 0), Vector3(4.2, 0.28, 250), SIDEWALK, true)
		_add_box("West pavement", Vector3(x - 10.0, 0.0, 0), Vector3(4.2, 0.28, 250), SIDEWALK, true)
		_add_box("East curb", Vector3(x + 7.85, 0.14, 0), Vector3(0.36, 0.24, 250), CURB, false)
		_add_box("West curb", Vector3(x - 7.85, 0.14, 0), Vector3(0.36, 0.24, 250), CURB, false)
		for z in range(-116, 117, 12):
			_add_box("Broken lane marker", Vector3(x, 0.09, float(z)), Vector3(0.18, 0.025, 5.0), Color(0.94, 0.84, 0.53), false)

	for crossing in [-72.0, 0.0, 72.0]:
		for stripe in range(-5, 6):
			_add_box("Zebra crossing horizontal", Vector3(crossing, 0.095, stripe * 1.15), Vector3(11.0, 0.025, 0.62), Color(0.86, 0.88, 0.84), false)
			_add_box("Zebra crossing vertical", Vector3(stripe * 1.15, 0.095, crossing), Vector3(0.62, 0.025, 11.0), Color(0.86, 0.88, 0.84), false)

func _build_roadside_details() -> void:
	for x in [-54.0, -18.0, 18.0, 54.0]:
		for z in [-80.0, 80.0]:
			_add_box("Road drain grate", Vector3(x, 0.17, z), Vector3(1.35, 0.035, 0.48), Color(0.10, 0.12, 0.13), false)
			for bar in range(6):
				_add_box("Drain grate slot", Vector3(x - 0.48 + float(bar) * 0.19, 0.195, z), Vector3(0.035, 0.018, 0.38), Color(0.42, 0.45, 0.47), false)
	for x in [-10.0, 10.0]:
		_add_road_sign(Vector3(x, 0, 72.0), "STOP", Color(0.78, 0.08, 0.05))
		_add_road_sign(Vector3(x, 0, -72.0), "40", Color(0.12, 0.32, 0.62))
	_add_road_sign(Vector3(0, 0, 10.0), "SCHOOL", Color(0.86, 0.62, 0.08))
	_add_road_sign(Vector3(0, 0, -10.0), "MARKET", Color(0.18, 0.46, 0.26))
	for i in range(4):
		var parked := _make_cc0_vehicle_model(["sedan", "suv_luxury", "taxi", "hatchback_sports"][i], [Color(0.60, 0.62, 0.64), Color(0.12, 0.14, 0.17), Color(0.70, 0.68, 0.60), Color(0.18, 0.28, 0.48)][i], Vector3(4.6, 1.9, 1.75))
		parked.name = _unique_child_name(self, "Parked roadside vehicle")
		parked.scale = Vector3.ONE * 0.78
		parked.position = Vector3(-45.0 + float(i) * 30.0, 0.0, 77.0)
		parked.rotation.y = PI
		add_child(parked)

func _add_road_sign(at: Vector3, caption: String, tint: Color) -> void:
	var sign := Node3D.new()
	sign.name = _unique_child_name(self, "RoadSign - " + caption)
	sign.position = at
	_add_child_cylinder(sign, 0.07, 0.09, 3.2, Vector3(0, 1.6, 0), Color(0.18, 0.20, 0.21))
	_add_child_box(sign, Vector3(1.25, 0.88, 0.12), Vector3(0, 3.05, 0), tint)
	var label := Label3D.new()
	label.text = caption
	label.font_size = 34
	label.outline_size = 6
	label.modulate = Color.WHITE
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0, 3.05, 0.08)
	sign.add_child(label)
	add_child(sign)

func _build_city_blocks() -> void:
	var coords: Array[float] = [-104.0, -48.0, -20.0, 20.0, 48.0, 104.0]
	var reserved_landmarks: Array[Vector2] = [Vector2(-48, -48), Vector2(48, -48), Vector2(-48, 20), Vector2(48, 20), Vector2(-20, -104), Vector2(20, -104), Vector2(48, -104), Vector2(104, 20)]
	var district_noise := FastNoiseLite.new()
	district_noise.seed = 20261223
	district_noise.frequency = 0.018
	for x in coords:
		for z in coords:
			if Vector2(x, z) in reserved_landmarks:
				continue
			if _near_road_corridor(x) or _near_road_corridor(z):
				continue
			if absf(z - 52.0) < 17.0:
				continue
			var district_value := district_noise.get_noise_2d(x, z)
			var width := rng.randf_range(17.0, 23.0)
			var depth := rng.randf_range(15.0, 22.0)
			var height := rng.randf_range(8.0, 15.0) if district_value < -0.2 else (rng.randf_range(45.0, 82.0) if district_value > 0.35 else rng.randf_range(18.0, 38.0))
			if district_value > 0.35:
				width = rng.randf_range(24.0, 31.0)
				depth = rng.randf_range(22.0, 29.0)
			var palette := [
				Color(0.60, 0.56, 0.48),
				Color(0.48, 0.52, 0.55),
				Color(0.66, 0.61, 0.53),
				Color(0.42, 0.47, 0.48),
				Color(0.70, 0.66, 0.57),
				Color(0.45, 0.43, 0.39)
			]
			var tint: Color = palette[rng.randi_range(0, palette.size() - 1)]
			_create_building(Vector3(x, 0, z), width, depth, height, tint)

func _near_road_corridor(value: float) -> bool:
	return absf(value) < 10.0 or absf(absf(value) - 72.0) < 12.0

func _create_building(at: Vector3, width: float, depth: float, height: float, tint: Color) -> void:
	# Reusable level modules are batched: facade panels, corner piers, windows and balconies.
	var building := StaticBody3D.new()
	building.name = "Procedural facade building"
	building.position = Vector3(at.x, height * 0.5 - 0.12, at.z)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, height, depth)
	collision.shape = shape
	building.add_child(collision)
	var floors := maxi(1, int(ceil(height / 3.25)))
	var floor_h := height / float(floors)
	var front: Array[Transform3D] = []
	var sides: Array[Transform3D] = []
	var corners: Array[Transform3D] = []
	var balconies: Array[Transform3D] = []
	var windows: Array[Vector3] = []
	var side_windows: Array[Vector3] = []
	var columns := maxi(2, int(width / 4.2))
	var tower := height > 34.0
	var residential := height < 17.0
	var facade := _facade_material(tint, 0.18 if tower else 0.08, 0.48 if tower else 0.76)
	for floor_index in range(floors):
		var y := -height * 0.5 + floor_h * (float(floor_index) + 0.5)
		front.append(Transform3D(Basis.IDENTITY, Vector3(0, y, depth * 0.5 - 0.08)))
		front.append(Transform3D(Basis.IDENTITY, Vector3(0, y, -depth * 0.5 + 0.08)))
		sides.append(Transform3D(Basis.IDENTITY, Vector3(-width * 0.5 + 0.08, y, 0)))
		sides.append(Transform3D(Basis.IDENTITY, Vector3(width * 0.5 - 0.08, y, 0)))
		for cx in [-1.0, 1.0]:
			for cz in [-1.0, 1.0]:
				corners.append(Transform3D(Basis.IDENTITY, Vector3(cx * (width * 0.5 - 0.17), y, cz * (depth * 0.5 - 0.17))))
		for col in range(columns):
			var x := -width * 0.5 + width / float(columns + 1) * float(col + 1)
			windows.append(Vector3(x, y, depth * 0.5 + 0.085))
			side_windows.append(Vector3(width * 0.5 + 0.085, y, -x))
		if residential and floor_index > 0 and rng.randf() < 0.55:
			balconies.append(Transform3D(Basis.IDENTITY, Vector3(0, y - 0.72, depth * 0.5 + 0.32)))
	_add_box_instances(building, Vector3(width - 0.42, floor_h - 0.12, 0.28), front, facade)
	_add_box_instances(building, Vector3(0.28, floor_h - 0.12, depth - 0.42), sides, facade)
	_add_box_instances(building, Vector3(0.34, floor_h, 0.34), corners, _material(tint.darkened(0.12)))
	_add_box_instances(building, Vector3(width * 0.48, 0.14, 0.72), balconies, _material(tint.darkened(0.22)))
	_add_window_instances(building, windows, Vector3(1.45, 1.55, 0.09), Color(0.16, 0.30, 0.38))
	_add_window_instances(building, side_windows, Vector3(1.45, 1.55, 0.09), Color(0.13, 0.25, 0.33), PI * 0.5)
	_add_child_box(building, Vector3(width + 0.22, 0.48, depth + 0.22), Vector3(0, -height * 0.5 + 0.24, 0), tint.darkened(0.22))
	_add_child_box(building, Vector3(width + 0.55, 0.32, depth + 0.55), Vector3(0, height * 0.5 + 0.04, 0), tint.darkened(0.18))
	if tower: _add_child_box(building, Vector3(width * 0.34, 1.8, depth * 0.34), Vector3(0, height * 0.5 + 1.1, 0), tint.darkened(0.15))
	add_child(building)

func _facade_material(tint: Color, metalness: float, roughness: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://Shaders/facade_pbr.gdshader")
	material.set_shader_parameter("facade_tint", tint)
	material.set_shader_parameter("facade_metallic", metalness)
	material.set_shader_parameter("facade_roughness", roughness)
	return material

func _add_box_instances(parent: Node3D, size: Vector3, transforms: Array[Transform3D], material: Material) -> void:
	if transforms.is_empty(): return
	var mesh := BoxMesh.new()
	mesh.size = size
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = transforms.size()
	for i in range(transforms.size()): multi.set_instance_transform(i, transforms[i])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multi
	instance.material_override = material
	parent.add_child(instance)

func _add_window_instances(parent: Node3D, transforms: Array[Vector3], size: Vector3, tint: Color, rotation_y: float = 0.0) -> void:
	if transforms.is_empty():
		return
	var window_mesh := BoxMesh.new()
	window_mesh.size = size
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = window_mesh
	multi.instance_count = transforms.size()
	for index in range(transforms.size()):
		multi.set_instance_transform(index, Transform3D(Basis.IDENTITY, transforms[index]))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multi
	instance.rotation.y = rotation_y
	instance.material_override = _material(tint)
	parent.add_child(instance)

func _build_civic_landmarks() -> void:
	var bank := _create_landmark("Nexa Bank", Vector3(-48, 0, -48), Vector3(22, 9, 20), Color(0.36, 0.43, 0.50), "BANK")
	for x in [-8.0, -2.7, 2.7, 8.0]:
		_add_child_cylinder(bank, 0.24, 0.24, 7.4, Vector3(x, -0.2, 10.2), Color(0.78, 0.72, 0.56))
	var school := _create_landmark("City School", Vector3(48, 0, -48), Vector3(28, 8, 22), Color(0.75, 0.67, 0.48), "CITY SCHOOL")
	_add_child_box(school, Vector3(28, 0.28, 5.0), Vector3(0, -3.6, 14.0), Color(0.15, 0.34, 0.18))
	_add_child_box(school, Vector3(12, 0.08, 0.16), Vector3(0, -3.38, 14.0), Color.WHITE)
	var mosque := _create_landmark("Central Mosque", Vector3(-48, 0, 20), Vector3(20, 7, 19), Color(0.78, 0.76, 0.67), "MOSQUE")
	var dome := MeshInstance3D.new()
	var dome_mesh := SphereMesh.new()
	dome_mesh.radius = 3.2
	dome_mesh.height = 3.4
	dome.mesh = dome_mesh
	dome.position = Vector3(0, 5.0, 0)
	dome.material_override = _material(Color(0.18, 0.48, 0.43))
	mosque.add_child(dome)
	_add_child_cylinder(mosque, 0.58, 0.78, 11.0, Vector3(12.0, 5.2, -6.0), Color(0.80, 0.78, 0.68))
	_add_child_cylinder(mosque, 0.78, 0.82, 0.45, Vector3(12.0, 10.8, -6.0), Color(0.80, 0.78, 0.68))
	var church := _create_landmark("Community Church", Vector3(48, 0, 20), Vector3(20, 8, 19), Color(0.72, 0.64, 0.53), "CHURCH")
	_add_child_box(church, Vector3(4.0, 11.0, 4.0), Vector3(0, 1.5, 9.5), Color(0.60, 0.52, 0.43))
	_add_child_box(church, Vector3(0.28, 2.0, 0.28), Vector3(0, 8.2, 9.5), Color(0.88, 0.82, 0.66))
	_add_child_box(church, Vector3(1.0, 0.28, 0.28), Vector3(0, 8.3, 9.5), Color(0.88, 0.82, 0.66))
	var station := _create_landmark("Unity Filling Station", Vector3(-20, 0, -104), Vector3(20, 5, 14), Color(0.70, 0.72, 0.73), "FUEL STOP")
	_add_child_box(station, Vector3(26, 0.45, 13), Vector3(0, 5.0, 8.0), Color(0.82, 0.14, 0.08))
	for x in [-6.0, 0.0, 6.0]:
		_add_child_box(station, Vector3(1.1, 2.0, 1.0), Vector3(x, 1.0, 5.0), Color(0.82, 0.83, 0.84))
		_add_child_box(station, Vector3(0.72, 0.10, 0.08), Vector3(x, 1.5, 5.55), Color(0.08, 0.12, 0.14))
	for house_index in range(3):
		var house_x := 20.0 + float(house_index) * 11.0
		var house := _create_landmark("Market Residence %d" % (house_index + 1), Vector3(house_x, 0, -104), Vector3(9.0, 5.0, 10.0), Color(0.74, 0.60, 0.43), "HOME")
		_add_child_box(house, Vector3(9.8, 0.45, 10.8), Vector3(0, 2.7, 0), Color(0.35, 0.16, 0.10))
	var car_park := _create_landmark("Central Car Park", Vector3(104, 0, 20), Vector3(22, 8, 20), Color(0.48, 0.52, 0.54), "CAR PARK")
	for floor_index in range(3):
		_add_child_box(car_park, Vector3(22.2, 0.14, 20.2), Vector3(0, -2.4 + float(floor_index) * 2.6, 0), Color(0.28, 0.31, 0.33))
		_add_child_box(car_park, Vector3(0.16, 2.1, 20.0), Vector3(-10.8, -1.2 + float(floor_index) * 2.6, 0), Color(0.62, 0.65, 0.67))

func _create_landmark(landmark_name: String, at: Vector3, dimensions: Vector3, tint: Color, sign_text: String) -> StaticBody3D:
	var building := StaticBody3D.new()
	building.name = landmark_name
	building.position = Vector3(at.x, dimensions.y * 0.5 - 0.12, at.z)
	var body := MeshInstance3D.new()
	body.name = "FacadeWall"
	var body_mesh := BoxMesh.new()
	body_mesh.size = dimensions
	body.mesh = body_mesh
	body.material_override = _facade_material(tint, 0.06, 0.80)
	building.add_child(body)
	var roof := _add_child_box(building, Vector3(dimensions.x * 1.08, 0.30, dimensions.z * 1.08), Vector3(0, dimensions.y * 0.5 + 0.16, 0), tint.darkened(0.34))
	roof.name = "Roof"
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = dimensions
	collision.shape = shape
	building.add_child(collision)
	var front_z := dimensions.z * 0.5 + 0.12
	for side in [-1.0, 1.0]:
		var window := _add_child_box(building, Vector3(dimensions.x * 0.32, dimensions.y * 0.42, 0.10), Vector3(side * dimensions.x * 0.27, 0.2, front_z), Color(0.08, 0.20, 0.28))
		window.name = "WindowLeft" if side < 0.0 else "WindowRight"
	var entrance := _add_child_box(building, Vector3(2.2, 3.2, 0.16), Vector3(0, -dimensions.y * 0.18, front_z), Color(0.18, 0.13, 0.10))
	entrance.name = "EntranceDoor"
	var signboard := _add_child_box(building, Vector3(dimensions.x * 0.78, 0.75, 0.28), Vector3(0, dimensions.y * 0.40, front_z + 0.10), Color(0.12, 0.22, 0.30))
	signboard.name = "Signboard"
	var balcony := _add_child_box(building, Vector3(dimensions.x * 0.42, 0.16, 1.0), Vector3(0, -dimensions.y * 0.02, front_z + 0.48), tint.lightened(0.18))
	balcony.name = "Balcony"
	var sign := Label3D.new()
	sign.text = sign_text
	sign.font_size = 56
	sign.outline_size = 8
	sign.modulate = Color(0.96, 0.93, 0.82)
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.position = Vector3(0, dimensions.y * 0.42, front_z + 0.28)
	building.add_child(sign)
	add_child(building)
	return building

func _build_market_district() -> void:
	var names: Array[String] = [
		" CITY MARKET ", "FRESH FOODS", "PHARMACY", "PHONE HUB", "FASHION", "AUTO PARTS"
	]
	var colors: Array[Color] = [
		Color(0.78, 0.24, 0.10),
		Color(0.18, 0.48, 0.24),
		Color(0.15, 0.39, 0.62),
		Color(0.55, 0.25, 0.58),
		Color(0.78, 0.43, 0.12),
		Color(0.18, 0.30, 0.38)
	]
	var awnings: Array[Color] = [
		Color(0.84, 0.20, 0.13),
		Color(0.92, 0.76, 0.28),
		Color(0.18, 0.52, 0.72),
		Color(0.82, 0.82, 0.75),
		Color(0.78, 0.23, 0.35),
		Color(0.20, 0.55, 0.34)
	]
	var shop_x: Array[float] = [-60.0, -40.0, -20.0, 20.0, 40.0, 60.0]
	for i in range(shop_x.size()):
		_create_shop(Vector3(shop_x[i], 0, 53.5), 17.0, 10.0, 13.0, names[i], colors[i], awnings[i], false)
		_create_shop(Vector3(shop_x[i], 0, 90.5), 17.0, 10.0, 13.0, names[(i + 2) % names.size()], colors[(i + 2) % colors.size()], awnings[(i + 2) % awnings.size()], true)

	var stall_names: Array[String] = ["FRUIT", "VEGETABLES", "GRAINS", "DRINKS", "FISH", "SNACKS"]
	for i in range(6):
		var stall_color := awnings[i]
		_create_market_stall(Vector3(-52.0 + float(i) * 20.8, 0.1, 62.1), stall_names[i], stall_color)

	_add_billboard_text("CITY MARKET DISTRICT", Vector3(0, 7.2, 63.6), Color(1.0, 0.89, 0.57), 48)

func _create_shop(at: Vector3, width: float, height: float, depth: float, shop_name: String, sign_color: Color, awning_color: Color, face_south: bool) -> void:
	var shop := StaticBody3D.new()
	shop.name = "Shop - " + shop_name
	shop.position = Vector3(at.x, height * 0.5 - 0.12, at.z)
	if face_south:
		shop.rotation.y = PI

	var body := MeshInstance3D.new()
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(width, height, depth)
	body.mesh = body_mesh
	body.material_override = _facade_material(Color(0.65, 0.61, 0.52), 0.04, 0.84)
	shop.add_child(body)

	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, height, depth)
	collision.shape = shape
	shop.add_child(collision)

	_add_child_box(shop, Vector3(width * 0.78, 1.2, 0.22), Vector3(0, 2.0, depth * 0.5 + 0.12), sign_color)
	_add_child_box(shop, Vector3(4.2, 2.7, 0.18), Vector3(-4.1, -1.73, depth * 0.5 + 0.12), Color(0.12, 0.25, 0.31))
	_add_child_box(shop, Vector3(4.2, 2.7, 0.18), Vector3(4.1, -1.73, depth * 0.5 + 0.12), Color(0.12, 0.25, 0.31))
	_add_child_box(shop, Vector3(2.0, 3.0, 0.22), Vector3(0, -2.93, depth * 0.5 + 0.16), Color(0.22, 0.16, 0.11))
	_add_child_box(shop, Vector3(width * 0.90, 0.28, 1.65), Vector3(0, -0.33, depth * 0.5 + 0.78), awning_color)
	_add_child_box(shop, Vector3(0.16, 1.5, 0.16), Vector3(-width * 0.40, -1.13, depth * 0.5 + 1.35), Color(0.25, 0.25, 0.24))
	_add_child_box(shop, Vector3(0.16, 1.5, 0.16), Vector3(width * 0.40, -1.13, depth * 0.5 + 1.35), Color(0.25, 0.25, 0.24))

	var sign_label := Label3D.new()
	sign_label.text = shop_name
	sign_label.font_size = 54
	sign_label.outline_size = 8
	sign_label.modulate = Color.WHITE
	sign_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign_label.position = Vector3(0, 6.55 - shop.position.y, depth * 0.5 + 0.32)
	shop.add_child(sign_label)
	add_child(shop)

func _create_market_stall(at: Vector3, stall_name: String, canopy_color: Color) -> void:
	var stall := Node3D.new()
	stall.name = _unique_child_name(self, "Market stall - " + stall_name)
	stall.position = at

	_add_child_box(stall, Vector3(5.0, 0.26, 3.2), Vector3(0, 3.45, 0), canopy_color)
	_add_child_box(stall, Vector3(5.0, 0.16, 0.18), Vector3(0, 3.26, 1.55), canopy_color.lightened(0.20))
	_add_child_box(stall, Vector3(4.7, 0.85, 1.25), Vector3(0, 1.0, 0.25), Color(0.34, 0.22, 0.12))
	for x in [-2.25, 2.25]:
		for z in [-1.25, 1.25]:
			_add_child_box(stall, Vector3(0.13, 3.5, 0.13), Vector3(x, 1.72, z), Color(0.24, 0.22, 0.18))
	for crate_index in range(3):
		var crate_color: Color = [Color(0.42, 0.22, 0.10), Color(0.56, 0.30, 0.12), Color(0.38, 0.33, 0.18)][crate_index]
		_add_child_box(stall, Vector3(1.05, 0.68, 0.85), Vector3(-1.55 + float(crate_index) * 1.55, 1.75, 0.35), crate_color)
	for fruit_index in range(7):
		var fruit := MeshInstance3D.new()
		var fruit_mesh := SphereMesh.new()
		fruit_mesh.radius = 0.22
		fruit_mesh.height = 0.42
		fruit.mesh = fruit_mesh
		fruit.position = Vector3(-1.8 + float(fruit_index) * 0.58, 2.22 + rng.randf_range(0.0, 0.12), 0.35)
		var fruit_colors: Array[Color] = [Color(0.88, 0.18, 0.10), Color(0.95, 0.66, 0.10), Color(0.22, 0.58, 0.18)]
		fruit.material_override = _material(fruit_colors[fruit_index % fruit_colors.size()])
		stall.add_child(fruit)

	var label := Label3D.new()
	label.text = stall_name
	label.font_size = 42
	label.outline_size = 7
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0, 3.95, 1.7)
	stall.add_child(label)
	add_child(stall)

func _build_trees_and_street_furniture() -> void:
	var tree_positions: Array[Vector3] = [
		Vector3(-88, 0, 56), Vector3(-88, 0, 92), Vector3(88, 0, 56), Vector3(88, 0, 92),
		Vector3(-58, 0, 20), Vector3(-30, 0, 20), Vector3(30, 0, 20), Vector3(58, 0, 20),
		Vector3(-58, 0, -20), Vector3(-30, 0, -20), Vector3(30, 0, -20), Vector3(58, 0, -20),
		Vector3(-104, 0, -48), Vector3(104, 0, -48), Vector3(-104, 0, 48), Vector3(104, 0, 48),
		Vector3(-50, 0, -104), Vector3(-20, 0, -104), Vector3(20, 0, -104), Vector3(50, 0, -104)
	]
	for pos in tree_positions:
		_add_tree(pos)

	for x in [-54.0, -18.0, 18.0, 54.0]:
		_add_street_lamp(Vector3(x, 0, 64.0), 1.0)
		_add_street_lamp(Vector3(x, 0, 80.0), -1.0)
	for z in [-54.0, -18.0, 18.0, 54.0]:
		_add_street_lamp(Vector3(64.0, 0, z), -1.0)
		_add_street_lamp(Vector3(80.0, 0, z), 1.0)

	_add_traffic_signal(Vector3(9.2, 0, 9.2), PI)
	_add_traffic_signal(Vector3(-9.2, 0, -9.2), 0.0)
	_add_traffic_signal(Vector3(70.5, 0, 0), 0.0)
	_add_traffic_signal(Vector3(-70.5, 0, 0), PI)
	_add_bench(Vector3(-12.0, 0.15, 58.0), 0.0)
	_add_bench(Vector3(72.0, 0.15, 12.0), PI * 0.5)

func _add_tree(at: Vector3) -> void:
	var tree := Node3D.new()
	tree.name = _unique_child_name(self, "StreetTree")
	tree.position = at
	var trunk := MeshInstance3D.new()
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.20
	trunk_mesh.bottom_radius = 0.33
	trunk_mesh.height = 2.5
	trunk.mesh = trunk_mesh
	trunk.position.y = 1.25
	trunk.material_override = _material(Color(0.28, 0.16, 0.08))
	tree.add_child(trunk)

	for offset in [Vector3(0, 3.1, 0), Vector3(-0.55, 2.7, 0.15), Vector3(0.55, 2.75, -0.12)]:
		var crown := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = rng.randf_range(1.0, 1.35)
		sphere.height = sphere.radius * 2.0
		crown.mesh = sphere
		crown.position = offset
		crown.material_override = _material(Color(0.10 + rng.randf_range(0, 0.06), 0.30 + rng.randf_range(0, 0.08), 0.13))
		tree.add_child(crown)
	add_child(tree)

func _add_street_lamp(at: Vector3, side: float) -> void:
	var lamp := Node3D.new()
	lamp.name = _unique_child_name(self, "StreetLamp")
	lamp.position = at
	_add_child_cylinder(lamp, 0.10, 0.14, 6.4, Vector3(0, 3.2, 0), Color(0.16, 0.18, 0.18))
	_add_child_box(lamp, Vector3(1.35, 0.13, 0.13), Vector3(side * 0.60, 6.25, 0), Color(0.18, 0.19, 0.18))
	_add_child_box(lamp, Vector3(0.72, 0.15, 0.42), Vector3(side * 1.20, 6.15, 0), Color(0.90, 0.84, 0.60))
	add_child(lamp)

func _add_traffic_signal(at: Vector3, facing: float) -> void:
	var signal_node := Node3D.new()
	signal_node.name = _unique_child_name(self, "TrafficSignal")
	signal_node.position = at
	signal_node.rotation.y = facing
	_add_child_cylinder(signal_node, 0.10, 0.12, 4.8, Vector3(0, 2.4, 0), Color(0.16, 0.17, 0.18))
	_add_child_box(signal_node, Vector3(0.85, 1.75, 0.42), Vector3(0, 4.0, -0.25), Color(0.07, 0.08, 0.08))
	var bulbs: Array[MeshInstance3D] = []
	var light_colors: Array[Color] = [Color(0.92, 0.08, 0.06), Color(0.96, 0.61, 0.04), Color(0.08, 0.76, 0.20)]
	for i in range(3):
		var bulb := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.19
		sphere.height = 0.38
		bulb.mesh = sphere
		bulb.position = Vector3(0, 4.52 - float(i) * 0.52, -0.49)
		bulb.material_override = _emissive_material(light_colors[i])
		signal_node.add_child(bulb)
		bulbs.append(bulb)
	add_child(signal_node)
	traffic_signals.append(bulbs)

func _update_player_traffic_help() -> void:
	if str(settings_values.get("traffic_help", "On")) != "On":
		if traffic_help_active:
			info_label.text = "FOLLOW THE BLUE ROUTE" if mission_started else "CITY MARKET DISTRICT"
			traffic_help_active = false
		return
	var near_signal := minf(car.global_position.distance_to(Vector3(70.5, 0.0, 0.0)), car.global_position.distance_to(Vector3(-70.5, 0.0, 0.0)))
	if near_signal < 18.0:
		traffic_help_active = true
		if traffic_light_phase < 8.0:
			info_label.text = "RED LIGHT - STOP"
		elif traffic_light_phase < 10.0:
			info_label.text = "AMBER - PREPARE"
		else:
			info_label.text = "GREEN - GO"
	elif traffic_help_active:
		info_label.text = "FOLLOW THE BLUE ROUTE" if mission_started else "CITY MARKET DISTRICT"
		traffic_help_active = false

func _update_traffic_signals() -> void:
	var red_active := traffic_light_phase < 8.0
	var amber_active := traffic_light_phase >= 8.0 and traffic_light_phase < 10.0
	for bulbs in traffic_signals:
		if bulbs.size() >= 3:
			bulbs[0].visible = red_active
			bulbs[1].visible = amber_active
			bulbs[2].visible = not red_active and not amber_active

func _add_bench(at: Vector3, rotation: float) -> void:
	var bench := Node3D.new()
	bench.position = at
	bench.rotation.y = rotation
	_add_child_box(bench, Vector3(2.3, 0.16, 0.62), Vector3(0, 0.65, 0), Color(0.35, 0.21, 0.10))
	_add_child_box(bench, Vector3(2.3, 0.9, 0.16), Vector3(0, 1.0, 0.25), Color(0.35, 0.21, 0.10))
	for x in [-0.9, 0.9]:
		_add_child_box(bench, Vector3(0.12, 0.65, 0.48), Vector3(x, 0.3, 0), Color(0.22, 0.23, 0.23))
	add_child(bench)

func _build_pedestrians() -> void:
	var clothes: Array[Color] = [
		Color(0.12, 0.23, 0.46), Color(0.62, 0.22, 0.13), Color(0.18, 0.40, 0.24),
		Color(0.72, 0.58, 0.30), Color(0.33, 0.28, 0.42), Color(0.75, 0.73, 0.66)
	]
	var styles: Array[String] = ["native", "hijab", "child", "casual", "vendor", "native", "casual"]
	var skin_tones: Array[Color] = [Color(0.28, 0.16, 0.10), Color(0.42, 0.25, 0.17), Color(0.58, 0.37, 0.26), Color(0.68, 0.46, 0.34), Color(0.36, 0.21, 0.14), Color(0.50, 0.31, 0.21), Color(0.74, 0.53, 0.40)]
	for i in range(7):
		_add_pedestrian(
			Vector3(-62.0 + float(i) * 19.0, 0, 60.0),
			Vector3.RIGHT, -66.0, 66.0, 1.0 if i % 2 == 0 else -1.0,
			rng.randf_range(1.0, 1.6), clothes[i % clothes.size()], styles[i % styles.size()], skin_tones[i % skin_tones.size()]
		)
	for i in range(7):
		_add_pedestrian(
			Vector3(-62.0 + float(i) * 19.0, 0, 84.0),
			Vector3.RIGHT, -66.0, 66.0, -1.0 if i % 2 == 0 else 1.0,
			rng.randf_range(0.9, 1.5), clothes[(i + 2) % clothes.size()], styles[(i + 2) % styles.size()], skin_tones[(i + 2) % skin_tones.size()]
		)
	for i in range(5):
		_add_pedestrian(
			Vector3(60.0, 0, -52.0 + float(i) * 24.0),
			Vector3.BACK, -66.0, 66.0, 1.0 if i % 2 == 0 else -1.0,
			rng.randf_range(0.9, 1.35), clothes[(i + 3) % clothes.size()], styles[(i + 4) % styles.size()], skin_tones[(i + 4) % skin_tones.size()]
		)
	for crossing_index in range(3):
		_add_pedestrian(Vector3(-7.0 + float(crossing_index) * 7.0, 0, 0.0), Vector3.RIGHT, -9.0, 9.0, 1.0 if crossing_index % 2 == 0 else -1.0, 1.0, clothes[crossing_index], "child" if crossing_index == 1 else "casual", skin_tones[crossing_index])
	for stripe in range(8):
		_add_box("Zebra crossing stripe", Vector3(-4.2 + float(stripe) * 1.2, 0.085, 0.0), Vector3(0.55, 0.025, 8.0), Color(0.88, 0.90, 0.92), false)

func _add_pedestrian(at: Vector3, axis: Vector3, min_limit: float, max_limit: float, direction: float, speed: float, clothing: Color, style: String = "casual", skin: Color = Color(0.42, 0.27, 0.19)) -> void:
	var person := Node3D.new()
	var gender_label := "woman" if style == "hijab" else ("man" if style == "native" or style == "vendor" else ("child" if style == "child" else "adult"))
	person.name = "Pedestrian - " + gender_label + " - " + style
	person.set_meta("style", style)
	person.set_meta("gender", gender_label)
	person.set_meta("skin_tone", skin)
	person.set_meta("clothing_color", clothing)
	person.position = at
	if style == "child":
		person.scale = Vector3(0.76, 0.76, 0.76)

	var human_skeleton: Skeleton3D = null
	var left_arm_bone := -1
	var right_arm_bone := -1
	var left_leg_bone := -1
	var right_leg_bone := -1
	var arm_left: MeshInstance3D = null
	var arm_right: MeshInstance3D = null
	var leg_left: MeshInstance3D = null
	var leg_right: MeshInstance3D = null
	var imported_human := false
	var human_scene := load("res://Models/pedestrian_base_male.glb") as PackedScene
	if human_scene != null:
		var human_model := human_scene.instantiate() as Node3D
		if human_model != null:
			human_model.name = "CC0 Human Model"
			person.add_child(human_model)
			imported_human = true
			for part in human_model.find_children("*", "MeshInstance3D", true, false):
				var mesh_part := part as MeshInstance3D
				var part_material := StandardMaterial3D.new()
				part_material.albedo_color = skin if str(mesh_part.name).begins_with("Face") else clothing
				part_material.roughness = 0.74
				mesh_part.material_override = part_material
			var skeleton_nodes := human_model.find_children("*", "Skeleton3D", true, false)
			if not skeleton_nodes.is_empty():
				human_skeleton = skeleton_nodes[0] as Skeleton3D
			if human_skeleton != null:
				left_arm_bone = human_skeleton.find_bone("upperarm_l")
				right_arm_bone = human_skeleton.find_bone("upperarm_r")
				left_leg_bone = human_skeleton.find_bone("thigh_l")
				right_leg_bone = human_skeleton.find_bone("thigh_r")
				if left_arm_bone >= 0: human_skeleton.set_bone_pose_rotation(left_arm_bone, Quaternion(Vector3.RIGHT, 0.18))
				if right_arm_bone >= 0: human_skeleton.set_bone_pose_rotation(right_arm_bone, Quaternion(Vector3.RIGHT, -0.18))
	if not imported_human:
		var torso := MeshInstance3D.new()
		var torso_mesh := CapsuleMesh.new()
		torso_mesh.radius = 0.30 if style != "native" else 0.36
		torso_mesh.height = 1.12 if style != "native" else 1.28
		torso.mesh = torso_mesh
		torso.position.y = 1.08
		torso.material_override = _material(clothing)
		person.add_child(torso)
	
		var head := MeshInstance3D.new()
		var head_mesh := SphereMesh.new()
		head_mesh.radius = 0.23 if style != "child" else 0.25
		head_mesh.height = 0.46 if style != "child" else 0.50
		head.mesh = head_mesh
		head.position.y = 1.82
		head.material_override = _material(skin)
		person.add_child(head)
	
		if style == "hijab":
			var scarf := MeshInstance3D.new()
			var scarf_mesh := SphereMesh.new()
			scarf_mesh.radius = 0.27
			scarf_mesh.height = 0.54
			scarf.mesh = scarf_mesh
			scarf.position.y = 1.96
			scarf.material_override = _material(clothing.darkened(0.12))
			person.add_child(scarf)
			_add_child_box(person, Vector3(0.50, 0.36, 0.12), Vector3(0, 1.40, -0.05), clothing)
		else:
			var hair := MeshInstance3D.new()
			var hair_mesh := SphereMesh.new()
			hair_mesh.radius = 0.235
			hair_mesh.height = 0.22
			hair.mesh = hair_mesh
			hair.position.y = 1.98
			hair.material_override = _material(Color(0.08, 0.065, 0.05))
			person.add_child(hair)
		if style == "native":
			_add_child_cylinder(person, 0.22, 0.24, 0.12, Vector3(0, 2.08, 0), Color(0.16, 0.10, 0.06))
			_add_child_box(person, Vector3(0.42, 0.18, 0.12), Vector3(0, 1.68, -0.05), clothing.lightened(0.08))
	
		var eye_left := MeshInstance3D.new()
		var eye_mesh := SphereMesh.new()
		eye_mesh.radius = 0.025
		eye_mesh.height = 0.05
		eye_left.mesh = eye_mesh
		eye_left.position = Vector3(-0.075, 1.84, -0.195)
		eye_left.material_override = _material(Color(0.025, 0.02, 0.018))
		person.add_child(eye_left)
		var eye_right := MeshInstance3D.new()
		eye_right.mesh = eye_mesh
		eye_right.position = Vector3(0.075, 1.84, -0.195)
		eye_right.material_override = _material(Color(0.025, 0.02, 0.018))
		person.add_child(eye_right)
	
		arm_left = _add_limb(person, Vector3(-0.38, 1.15, 0), skin, 0.13, 0.72)
		arm_right = _add_limb(person, Vector3(0.38, 1.15, 0), skin, 0.13, 0.72)
		leg_left = _add_limb(person, Vector3(-0.15, 0.42, 0), Color(0.12, 0.13, 0.15), 0.15, 0.78)
		leg_right = _add_limb(person, Vector3(0.15, 0.42, 0), Color(0.12, 0.13, 0.15), 0.15, 0.78)
		_add_child_box(person, Vector3(0.18, 0.10, 0.30), Vector3(-0.15, 0.05, -0.04), Color(0.045, 0.05, 0.06))
		_add_child_box(person, Vector3(0.18, 0.10, 0.30), Vector3(0.15, 0.05, -0.04), Color(0.045, 0.05, 0.06))
		var hand_left := MeshInstance3D.new()
		var hand_mesh := SphereMesh.new()
		hand_mesh.radius = 0.085
		hand_mesh.height = 0.17
		hand_left.mesh = hand_mesh
		hand_left.position = Vector3(-0.38, 0.78, 0)
		hand_left.material_override = _material(skin)
		person.add_child(hand_left)
		var hand_right := MeshInstance3D.new()
		hand_right.mesh = hand_mesh
		hand_right.position = Vector3(0.38, 0.78, 0)
		hand_right.material_override = _material(skin)
		person.add_child(hand_right)
	else:
		if style == "hijab":
			var scarf := MeshInstance3D.new()
			var scarf_mesh := SphereMesh.new()
			scarf_mesh.radius = 0.31
			scarf_mesh.height = 0.62
			scarf.mesh = scarf_mesh
			scarf.position = Vector3(0, 1.72, 0.04)
			scarf.scale = Vector3(1.0, 1.15, 1.0)
			scarf.material_override = _material(clothing.darkened(0.10))
			person.add_child(scarf)
		elif style == "native":
			_add_child_cylinder(person, 0.24, 0.24, 0.10, Vector3(0, 1.86, 0), Color(0.16, 0.10, 0.06))

	add_child(person)
	if style == "vendor":
		var stall := Node3D.new()
		stall.name = "Market goods stall"
		stall.position = at + Vector3(0, 0, 1.2)
		_add_child_box(stall, Vector3(1.65, 0.12, 0.78), Vector3(0, 0.82, 0), Color(0.30, 0.16, 0.08))
		_add_child_box(stall, Vector3(1.70, 0.12, 0.82), Vector3(0, 1.45, 0), Color(0.55, 0.20, 0.10))
		for goods_index in range(5):
			_add_child_box(stall, Vector3(0.22, 0.18, 0.22), Vector3(-0.58 + float(goods_index) * 0.29, 0.98, 0), [Color(0.80, 0.18, 0.08), Color(0.92, 0.62, 0.08), Color(0.12, 0.52, 0.18)][goods_index % 3])
		add_child(stall)
	var behaviour := "sell" if style == "vendor" else ("talk" if style == "native" else ("wait" if style == "hijab" else ("cross" if absf(at.z) < 1.0 else "walk")))
	pedestrians.append({
		"node": person,
		"behaviour": behaviour,
		"axis": axis,
		"min": min_limit,
		"max": max_limit,
		"direction": direction,
		"speed": speed,
		"phase": rng.randf_range(0.0, TAU),
		"left_arm": arm_left,
		"right_arm": arm_right,
		"left_leg": leg_left,
		"right_leg": leg_right,
		"human_skeleton": human_skeleton,
		"left_arm_bone": left_arm_bone,
		"right_arm_bone": right_arm_bone,
		"left_leg_bone": left_leg_bone,
		"right_leg_bone": right_leg_bone
	})

func _add_limb(parent: Node3D, at: Vector3, tint: Color, radius: float, height: float) -> MeshInstance3D:
	var limb := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	limb.mesh = mesh
	limb.position = at
	limb.material_override = _material(tint)
	parent.add_child(limb)
	return limb

func _update_pedestrians(delta: float) -> void:
	for pedestrian in pedestrians:
		var person: Node3D = pedestrian["node"]
		var behaviour := str(pedestrian["behaviour"])
		var axis: Vector3 = pedestrian["axis"]
		var direction: float = pedestrian["direction"]
		var speed: float = pedestrian["speed"]
		var near_vehicle := car.global_position.distance_to(person.global_position) < 5.5
		if behaviour == "walk" or behaviour == "cross":
			if not near_vehicle:
				person.position += axis * direction * speed * delta
			var coordinate: float = person.position.x if absf(axis.x) > 0.5 else person.position.z
			if coordinate > float(pedestrian["max"]):
				direction = -1.0
			elif coordinate < float(pedestrian["min"]):
				direction = 1.0
			pedestrian["direction"] = direction
		var facing := axis * direction
		person.rotation.y = atan2(-facing.x, -facing.z)
		var phase: float = float(pedestrian["phase"]) + delta * speed * 5.5
		pedestrian["phase"] = phase
		var swing := sin(phase) * (0.28 if behaviour == "walk" or behaviour == "cross" else 0.10)
		var human_skeleton: Skeleton3D = pedestrian.get("human_skeleton") as Skeleton3D
		if human_skeleton != null:
			if person.global_position.distance_to(car.global_position) < 70.0:
				var left_arm_bone := int(pedestrian.get("left_arm_bone", -1))
				var right_arm_bone := int(pedestrian.get("right_arm_bone", -1))
				var left_leg_bone := int(pedestrian.get("left_leg_bone", -1))
				var right_leg_bone := int(pedestrian.get("right_leg_bone", -1))
				if left_arm_bone >= 0: human_skeleton.set_bone_pose_rotation(left_arm_bone, Quaternion(Vector3.RIGHT, swing))
				if right_arm_bone >= 0: human_skeleton.set_bone_pose_rotation(right_arm_bone, Quaternion(Vector3.RIGHT, -swing))
				if left_leg_bone >= 0: human_skeleton.set_bone_pose_rotation(left_leg_bone, Quaternion(Vector3.RIGHT, -swing if behaviour == "walk" or behaviour == "cross" else 0.0))
				if right_leg_bone >= 0: human_skeleton.set_bone_pose_rotation(right_leg_bone, Quaternion(Vector3.RIGHT, swing if behaviour == "walk" or behaviour == "cross" else 0.0))
		else:
			var left_arm := pedestrian.get("left_arm") as MeshInstance3D
			var right_arm := pedestrian.get("right_arm") as MeshInstance3D
			var left_leg := pedestrian.get("left_leg") as MeshInstance3D
			var right_leg := pedestrian.get("right_leg") as MeshInstance3D
			if left_arm != null and right_arm != null and left_leg != null and right_leg != null:
				left_arm.rotation.x = swing
				right_arm.rotation.x = -swing
				left_leg.rotation.x = -swing if behaviour == "walk" or behaviour == "cross" else 0.0
				right_leg.rotation.x = swing if behaviour == "walk" or behaviour == "cross" else 0.0
				if behaviour == "sell":
					left_arm.rotation.z = sin(phase * 0.55) * 0.35
					right_arm.rotation.z = -sin(phase * 0.55) * 0.35
		if behaviour == "talk":
			person.rotation.y += sin(phase * 0.25) * 0.08

func _build_traffic() -> void:
	var specs: Array[Dictionary] = [
		{"name": "Nexa Tour", "paint": Color(0.82, 0.84, 0.86), "dimensions": Vector3(4.91, 1.84, 1.45), "hp": 232, "class": "family"},
		{"name": "Velora S", "paint": Color(0.035, 0.045, 0.055), "dimensions": Vector3(4.76, 1.82, 1.44), "hp": 255, "class": "luxury"},
		{"name": "Voltline E", "paint": Color(0.72, 0.08, 0.07), "dimensions": Vector3(4.72, 1.85, 1.44), "hp": 271, "class": "electric"},
		{"name": "Aero GT", "paint": Color(0.34, 0.37, 0.40), "dimensions": Vector3(4.83, 1.86, 1.45), "hp": 268, "class": "premium"},
		{"name": "Kestrel Sport", "paint": Color(0.035, 0.16, 0.58), "dimensions": Vector3(4.72, 1.83, 1.44), "hp": 255, "class": "sport"},
		{"name": "Maroq X", "paint": Color(0.22, 0.27, 0.30), "dimensions": Vector3(4.90, 2.00, 1.90), "hp": 250, "class": "suv"},
		{"name": "Doka Trail", "paint": Color(0.18, 0.30, 0.19), "dimensions": Vector3(5.20, 2.00, 1.90), "hp": 210, "class": "pickup"},
		{"name": "Metroline 8", "paint": Color(0.88, 0.65, 0.12), "dimensions": Vector3(8.20, 2.50, 3.20), "hp": 280, "class": "bus"}
	]
	for i in range(specs.size()):
		var spec: Dictionary = specs[i]
		var vehicle_class := str(spec["class"])
		var paint_color: Color = spec["paint"]
		var dimensions: Vector3 = spec["dimensions"]
		var model_by_class := {"family": "sedan", "luxury": "suv_luxury", "electric": "hatchback_sports", "premium": "sedan", "sport": "hatchback_sports", "suv": "suv", "pickup": "truck", "bus": "van"}
		var vehicle := _make_cc0_vehicle_model(str(model_by_class.get(vehicle_class, "sedan")), paint_color, dimensions)
		vehicle.name = str(spec["name"])
		vehicle.set_meta("vehicle_class", vehicle_class)
		vehicle.set_meta("length_m", dimensions.x)
		vehicle.set_meta("width_m", dimensions.y)
		vehicle.set_meta("height_m", dimensions.z)
		vehicle.set_meta("horsepower", int(spec["hp"]))
		# The imported CC0 models already contain their bodywork, glass, wheels and lamps.
		add_child(vehicle)
		traffic.append(vehicle)
		var brake_pair: Array[MeshInstance3D] = []
		for side in [-1.0, 1.0]:
			var brake_lamp := MeshInstance3D.new()
			brake_lamp.name = "TrafficBrakeLampLeft" if side < 0.0 else "TrafficBrakeLampRight"
			var lamp_mesh := BoxMesh.new()
			lamp_mesh.size = Vector3(0.24, 0.10, 0.045)
			brake_lamp.mesh = lamp_mesh
			brake_lamp.position = Vector3(side * 0.47, 0.78, 1.20)
			brake_lamp.material_override = _emissive_material(Color(0.95, 0.025, 0.012))
			vehicle.add_child(brake_lamp)
			brake_pair.append(brake_lamp)
		for side in [-1.0, 1.0]:
			for front in [true, false]:
				var indicator := MeshInstance3D.new()
				var side_name := "Left" if side < 0.0 else "Right"
				indicator.name = ("IndicatorFront" if front else "IndicatorRear") + side_name
				var indicator_mesh := BoxMesh.new()
				indicator_mesh.size = Vector3(0.15, 0.08, 0.05)
				indicator.mesh = indicator_mesh
				indicator.position = Vector3(side * dimensions.y * 0.46, dimensions.z * 0.58, -dimensions.x * 0.47 if front else dimensions.x * 0.47)
				indicator.material_override = _emissive_material(Color(1.0, 0.42, 0.025))
				vehicle.add_child(indicator)
		traffic_brake_lamps.append(brake_pair)
		traffic_distance.append(float(i) * 576.0 / float(specs.size()))
		var horsepower := float(spec["hp"])
		var cruise_speed := lerpf(8.0, 13.0, clampf((horsepower - 200.0) / 100.0, 0.0, 1.0))
		traffic_speed.append(cruise_speed + rng.randf_range(-0.6, 0.6))
		_place_traffic(vehicle, traffic_distance[i])

func _build_player() -> void:
	car = CarScript.new()
	car.name = "PlayerCar"
	car.position = Vector3(0, 0.55, 75.0)
	car.rotation.y = PI * 0.5

	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 1.5, 4.9)
	shape.shape = box
	shape.position.y = 0.40
	car.add_child(shape)
	car.collision_damage.connect(_on_collision_damage)

	car_visual = _make_cc0_vehicle_model("suv", Color(0.045, 0.12, 0.30), Vector3(4.9, 2.0, 1.9), true)
	car_visual.name = "PlayerVehicleVisual"
	car.add_child(car_visual)
	moving_vehicle_probe = ReflectionProbe.new()
	moving_vehicle_probe.name = "MovingVehicleReflectionProbe"
	moving_vehicle_probe.size = Vector3(46, 24, 46)
	moving_vehicle_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	moving_vehicle_probe.intensity = 1.0
	car.add_child(moving_vehicle_probe)
	add_child(car)

	camera = Camera3D.new()
	camera.current = true
	camera.fov = 68.0
	camera.near = 0.1
	camera.far = 320.0
	add_child(camera)
	_update_camera(1.0)

func _add_cockpit_dial(parent: Node3D, at: Vector3, radius: float, caption: String, kind: String) -> void:
	var rim := MeshInstance3D.new()
	var rim_mesh := CylinderMesh.new()
	rim_mesh.top_radius = radius + 0.018
	rim_mesh.bottom_radius = radius + 0.018
	rim_mesh.height = 0.045
	rim.mesh = rim_mesh
	rim.rotation.x = -PI * 0.5
	rim.position = at
	rim.material_override = _material(Color(0.58, 0.62, 0.66))
	parent.add_child(rim)
	var face := MeshInstance3D.new()
	var face_mesh := CylinderMesh.new()
	face_mesh.top_radius = radius
	face_mesh.bottom_radius = radius
	face_mesh.height = 0.05
	face.mesh = face_mesh
	face.rotation.x = -PI * 0.5
	face.position = at + Vector3(0, 0, -0.018)
	face.material_override = _material(Color(0.025, 0.035, 0.045))
	parent.add_child(face)
	var needle := MeshInstance3D.new()
	var needle_mesh := BoxMesh.new()
	needle_mesh.size = Vector3(0.018, radius * 1.25, 0.018)
	needle.mesh = needle_mesh
	needle.position = at + Vector3(0, radius * 0.20, -0.055)
	needle.material_override = _material(Color(0.92, 0.12, 0.08))
	needle.set_meta("dial_kind", kind)
	parent.add_child(needle)
	cockpit_dials.append(needle)
	var label := Label3D.new()
	label.text = caption
	label.font_size = 12
	label.outline_size = 3
	label.modulate = Color(0.82, 0.88, 0.92)
	label.position = at + Vector3(0, -radius * 1.45, -0.07)
	parent.add_child(label)

func _set_cc0_vehicle_paint(vehicle_root: Node3D, paint: Color) -> void:
	if vehicle_root == null:
		return
	vehicle_root.set_meta("paint_color", paint)
	var body := vehicle_root.find_child("body", true, false) as MeshInstance3D
	if body == null or body.mesh == null or body.mesh.get_surface_count() <= 1:
		return
	var paint_material := body.get_surface_override_material(1) as StandardMaterial3D
	if paint_material != null:
		paint_material.albedo_color = paint

func _make_cc0_vehicle_model(model_name: String, paint: Color, dimensions: Vector3, player_vehicle: bool = false) -> Node3D:
	var packed_scene := load("res://Models/" + model_name + ".glb") as PackedScene
	if packed_scene == null:
		return _make_vehicle_mesh(paint, player_vehicle)
	var vehicle_model := packed_scene.instantiate() as Node3D
	if vehicle_model == null:
		return _make_vehicle_mesh(paint, player_vehicle)
	var source_size := Vector3(1.5, 1.1, 2.5)
	match model_name:
		"hatchback_sports":
			source_size = Vector3(1.3, 0.9, 2.8)
		"suv_luxury":
			source_size = Vector3(1.5, 1.1, 2.8)
		"taxi":
			source_size = Vector3(1.5, 1.3, 2.7)
		"truck":
			source_size = Vector3(1.5, 1.1, 2.9)
		"van":
			source_size = Vector3(1.5, 1.1, 2.7)
	vehicle_model.scale = Vector3(dimensions.y / source_size.x, dimensions.z / source_size.y, dimensions.x / source_size.z)
	var root := Node3D.new()
	root.name = "ImportedCC0Vehicle"
	root.set_meta("length_m", dimensions.x)
	root.set_meta("width_m", dimensions.y)
	root.set_meta("height_m", dimensions.z)
	root.set_meta("paint_color", paint)
	var rim_palette := {
		"sedan": Color(0.62, 0.66, 0.70),
		"suv_luxury": Color(0.25, 0.28, 0.32),
		"hatchback_sports": Color(0.12, 0.14, 0.17),
		"suv": Color(0.76, 0.79, 0.82),
		"taxi": Color(0.50, 0.52, 0.54),
		"truck": Color(0.35, 0.38, 0.40),
		"van": Color(0.68, 0.66, 0.58)
	}
	var headlamp_palette := {
		"sedan": Vector3(0.22, 0.12, 0.07),
		"suv_luxury": Vector3(0.24, 0.13, 0.08),
		"hatchback_sports": Vector3(0.20, 0.10, 0.06),
		"suv": Vector3(0.26, 0.14, 0.08),
		"taxi": Vector3(0.18, 0.12, 0.07),
		"truck": Vector3(0.30, 0.16, 0.09),
		"van": Vector3(0.28, 0.15, 0.08)
	}
	root.set_meta("rim_color", rim_palette.get(model_name, Color(0.62, 0.66, 0.70)))
	root.set_meta("headlamp_dimensions", headlamp_palette.get(model_name, Vector3(0.22, 0.12, 0.07)))
	root.add_child(vehicle_model)
	var body := vehicle_model.find_child("body", true, false) as MeshInstance3D
	if body != null and body.mesh != null and body.mesh.get_surface_count() > 1:
		var paint_material := StandardMaterial3D.new()
		paint_material.albedo_color = paint
		paint_material.metallic = 0.48
		paint_material.roughness = 0.28
		paint_material.clearcoat_enabled = true
		paint_material.clearcoat = 0.82
		paint_material.clearcoat_roughness = 0.16
		body.set_surface_override_material(1, paint_material)
		var glass_material := StandardMaterial3D.new()
		glass_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass_material.albedo_color = Color(0.035, 0.10, 0.15, 0.84)
		glass_material.metallic = 0.28
		glass_material.roughness = 0.16
		glass_material.clearcoat_enabled = true
		glass_material.clearcoat = 0.88
		var glass_surface_index := 3 if model_name == "suv" else (5 if model_name == "van" else 4)
		body.set_surface_override_material(glass_surface_index, glass_material)
	if model_name == "hatchback_sports":
		var electric_panel := MeshInstance3D.new()
		electric_panel.name = "SmoothElectricFrontPanel"
		var panel_mesh := BoxMesh.new()
		panel_mesh.size = Vector3(1.0, 0.08, 0.14)
		electric_panel.mesh = panel_mesh
		electric_panel.position = Vector3(0, 0.58, -1.18)
		electric_panel.material_override = _material(paint.darkened(0.08))
		root.add_child(electric_panel)
		var glass_roof := MeshInstance3D.new()
		glass_roof.name = "GlassRoof"
		var roof_mesh := BoxMesh.new()
		roof_mesh.size = Vector3(1.08, 0.035, 0.72)
		glass_roof.mesh = roof_mesh
		glass_roof.position = Vector3(0, 1.12, 0.02)
		glass_roof.material_override = _material(Color(0.025, 0.055, 0.075))
		root.add_child(glass_roof)
	if player_vehicle:
		var interior := _make_vehicle_mesh(paint, true)
		var interior_parts := [
			"LeatherSeatCushion", "LeatherSeatBack", "SeatHeadrest", "RearSeatCushion", "RearSeatBack",
			"SeatBelt", "Dashboard", "CenterScreen", "ACKnobLeft", "ACKnobRight", "AirVentLeft",
			"AirVentRight", "GearConsole", "GearKnob", "HandbrakeLever", "DoorPanel", "CabinPillar",
			"SunVisor", "RearViewMirror", "DriverHead", "DriverTorso", "DriverHand", "CockpitSteeringWheel"
		]
		for part in interior.find_children("*", "MeshInstance3D", true, false):
			var part_name := str(part.name)
			if not interior_parts.has(part_name) and not cockpit_dials.has(part) and not part_name.begins_with("BrakeLamp") and not part_name.begins_with("ReverseLamp") and not part_name.begins_with("Indicator"):
				part.visible = false
		root.add_child(interior)
		vehicle_wheels.clear()
		vehicle_wheel_pivots.clear()
		vehicle_door_pivots.clear()
		indicator_lamps.clear()
		cockpit_steering_wheel = null
		for item in root.find_children("*", "Node3D", true, false):
			var item_name := str(item.name)
			var wheel_name := item_name.to_lower()
			if wheel_name.begins_with("wheel_") and wheel_name != "wheel_back":
				vehicle_wheels.append(item as Node3D)
			elif item_name.begins_with("WheelPivot"):
				vehicle_wheel_pivots.append(item as Node3D)
			elif item_name == "DoorPivotLeft" or item_name == "DoorPivotRight":
				vehicle_door_pivots.append(item as Node3D)
			elif item_name == "CockpitSteeringWheel":
				cockpit_steering_wheel = item as MeshInstance3D
		for part in root.find_children("*", "MeshInstance3D", true, false):
			if str(part.name).begins_with("Indicator"):
				indicator_lamps.append(part as MeshInstance3D)
	return root

func _make_vehicle_mesh(paint: Color, player_vehicle: bool = false, vehicle_class: String = "SUV") -> Node3D:
	if player_vehicle:
		brake_lamps.clear()
		reverse_lamps.clear()
		cockpit_dials.clear()
	var root := Node3D.new()
	root.set_meta("vehicle_class", vehicle_class)
	if player_vehicle:
		root.set_meta("length_m", 4.9)
		root.set_meta("width_m", 2.0)
		root.set_meta("height_m", 1.9)
	var rim_tint := Color(0.62, 0.66, 0.70)
	if vehicle_class == "luxury": rim_tint = Color(0.30, 0.33, 0.37)
	elif vehicle_class == "sport": rim_tint = Color(0.12, 0.14, 0.17)
	elif vehicle_class == "electric": rim_tint = Color(0.76, 0.79, 0.82)
	root.set_meta("paint_color", paint)
	root.set_meta("rim_color", rim_tint)
	var body_material := _material(paint)
	body_material.metallic = 0.68
	body_material.roughness = 0.23
	body_material.clearcoat = 0.88
	body_material.clearcoat_roughness = 0.12

	var shadow := MeshInstance3D.new()
	shadow.name = "GroundShadow"
	var shadow_mesh := PlaneMesh.new()
	shadow_mesh.size = Vector2(2.35, 5.25)
	shadow.mesh = shadow_mesh
	shadow.position.y = 0.025
	var shadow_material := StandardMaterial3D.new()
	shadow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_material.albedo_color = Color(0.01, 0.015, 0.02, 0.28)
	shadow.material_override = shadow_material
	root.add_child(shadow)

	# SUV-sized rounded visual volumes: 4.9 m long, 2.0 m wide, about 1.9 m high.
	var rounded_body := MeshInstance3D.new()
	rounded_body.name = "RoundedBodyPanels"
	var rounded_body_mesh := SphereMesh.new()
	rounded_body_mesh.radius = 1.0
	rounded_body_mesh.height = 2.0
	rounded_body.mesh = rounded_body_mesh
	rounded_body.scale = Vector3(1.0, 0.29, 2.45)
	rounded_body.position = Vector3(0, 0.36, 0)
	rounded_body.material_override = body_material
	root.add_child(rounded_body)
	var bonnet_length := 1.42 if vehicle_class != "luxury" else 1.62
	var bonnet := _add_child_box(root, Vector3(1.88, 0.24, bonnet_length), Vector3(0, 0.72, -1.62), paint.lightened(0.07))
	bonnet.name = "Bonnet"
	var rear_deck := _add_child_box(root, Vector3(1.86, 0.26, 1.30), Vector3(0, 0.70, 1.70), paint.darkened(0.04))
	rear_deck.name = "RearDeck"
	if vehicle_class == "premium": rear_deck.rotation.x = -0.13
	_add_child_box(root, Vector3(1.70, 0.82, 2.55), Vector3(0, 0.91, 0.0), paint.darkened(0.025))
	_add_child_box(root, Vector3(1.62, 0.12, 2.48), Vector3(0, 1.38, 0.0), paint.darkened(0.10))

	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.045, 0.11, 0.16, 0.76)
	glass.metallic = 0.28
	glass.roughness = 0.16
	glass.clearcoat_enabled = true
	glass.clearcoat = 0.9
	var windshield := _add_child_box(root, Vector3(1.40, 0.52, 0.07), Vector3(0, 1.08, -1.29), Color(0.06, 0.14, 0.19))
	windshield.name = "TintedWindshield"
	windshield.material_override = glass
	var rear_glass := _add_child_box(root, Vector3(1.40, 0.48, 0.07), Vector3(0, 1.08, 1.29), Color(0.06, 0.14, 0.19))
	rear_glass.name = "TintedRearGlass"
	rear_glass.material_override = glass
	for side in [-1.0, 1.0]:
		var side_glass := _add_child_box(root, Vector3(0.07, 0.48, 1.95), Vector3(side * 0.84, 1.08, -0.02), Color(0.055, 0.13, 0.18))
		side_glass.name = "TintedSideGlassLeft" if side < 0.0 else "TintedSideGlassRight"
		side_glass.material_override = glass
		_add_child_box(root, Vector3(0.07, 0.76, 0.10), Vector3(side * 0.83, 0.97, -1.18), Color(0.12, 0.14, 0.16))
		var mirror_arm := _add_child_box(root, Vector3(0.10, 0.12, 0.38), Vector3(side * 1.02, 1.08, -0.95), Color(0.07, 0.09, 0.11))
		mirror_arm.name = "MirrorArmLeft" if side < 0.0 else "MirrorArmRight"
		var side_mirror := _add_child_box(root, Vector3(0.18, 0.12, 0.30), Vector3(side * 1.08, 1.12, -0.95), Color(0.10, 0.16, 0.20))
		side_mirror.name = "SideMirrorLeft" if side < 0.0 else "SideMirrorRight"
		var handle_size := Vector3(0.035, 0.045, 0.22) if vehicle_class == "electric" else Vector3(0.05, 0.07, 0.28)
		var front_handle := _add_child_box(root, handle_size, Vector3(side * 1.01, 0.82, 0.34), Color(0.68, 0.72, 0.75))
		front_handle.name = "DoorHandleFrontLeft" if side < 0.0 else "DoorHandleFrontRight"
		var rear_handle := _add_child_box(root, handle_size, Vector3(side * 1.01, 0.82, 1.05), Color(0.68, 0.72, 0.75))
		rear_handle.name = "DoorHandleRearLeft" if side < 0.0 else "DoorHandleRearRight"
		var front_door_gap := _add_child_box(root, Vector3(0.025, 0.42, 0.025), Vector3(side * 1.005, 0.75, 0.68), Color(0.025, 0.030, 0.035))
		front_door_gap.name = "DoorPanelGapFrontLeft" if side < 0.0 else "DoorPanelGapFrontRight"
		var rear_door_gap := _add_child_box(root, Vector3(0.025, 0.42, 0.025), Vector3(side * 1.005, 0.75, 1.48), Color(0.025, 0.030, 0.035))
		rear_door_gap.name = "DoorPanelGapRearLeft" if side < 0.0 else "DoorPanelGapRearRight"
		# Roof rails and window pillars.
		var roof_rail := _add_child_box(root, Vector3(0.07, 0.07, 2.55), Vector3(side * 0.68, 1.50, 0.0), Color(0.20, 0.23, 0.26))
		roof_rail.name = "RoofRailLeft" if side < 0.0 else "RoofRailRight"
		_add_child_box(root, Vector3(0.07, 0.58, 0.09), Vector3(side * 0.80, 1.08, -1.22), Color(0.16, 0.18, 0.20))
		_add_child_box(root, Vector3(0.07, 0.58, 0.09), Vector3(side * 0.80, 1.08, 1.22), Color(0.16, 0.18, 0.20))

	# Visible cabin furniture and driver silhouette.
	for side in [-0.42, 0.42]:
		var front_seat := _add_child_box(root, Vector3(0.58, 0.18, 0.62), Vector3(side, 0.63, -0.43), Color(0.055, 0.065, 0.075))
		front_seat.name = "LeatherSeatCushion"
		var seat_back := _add_child_box(root, Vector3(0.58, 0.72, 0.18), Vector3(side, 0.98, -0.67), Color(0.055, 0.065, 0.075))
		seat_back.name = "LeatherSeatBack"
		var head_rest := _add_child_box(root, Vector3(0.25, 0.24, 0.14), Vector3(side, 1.42, -0.67), Color(0.055, 0.065, 0.075))
		head_rest.name = "SeatHeadrest"
		var rear_cushion := _add_child_box(root, Vector3(0.58, 0.16, 0.65), Vector3(side, 0.61, 0.78), Color(0.055, 0.065, 0.075))
		rear_cushion.name = "RearSeatCushion"
		var rear_back := _add_child_box(root, Vector3(0.58, 0.56, 0.16), Vector3(side, 0.91, 1.00), Color(0.055, 0.065, 0.075))
		rear_back.name = "RearSeatBack"
		var seat_belt := _add_child_box(root, Vector3(0.055, 0.66, 0.045), Vector3(side * 0.78, 1.02, -0.54), Color(0.58, 0.58, 0.54))
		seat_belt.name = "SeatBelt"
		seat_belt.rotation.z = -0.34 if side < 0.0 else 0.34
	var dashboard := _add_child_box(root, Vector3(1.50, 0.18, 0.28), Vector3(0, 0.83, -1.02), Color(0.045, 0.055, 0.065))
	dashboard.name = "Dashboard"
	var center_console := _add_child_box(root, Vector3(0.72, 0.12, 0.55), Vector3(0, 0.70, 0.05), Color(0.10, 0.12, 0.14))
	center_console.name = "CenterConsole"
	var center_screen := _add_child_box(root, Vector3(0.38, 0.08, 0.18), Vector3(0, 0.82, -0.18), Color(0.12, 0.42, 0.55))
	center_screen.name = "CenterScreen"
	var ac_knob_left := _add_child_box(root, Vector3(0.16, 0.08, 0.16), Vector3(-0.34, 0.84, -0.18), Color(0.35, 0.38, 0.40))
	ac_knob_left.name = "ACKnobLeft"
	var ac_knob_right := _add_child_box(root, Vector3(0.16, 0.08, 0.16), Vector3(0.34, 0.84, -0.18), Color(0.35, 0.38, 0.40))
	ac_knob_right.name = "ACKnobRight"
	var left_air_vent := _add_child_box(root, Vector3(0.30, 0.055, 0.04), Vector3(-0.34, 0.91, -1.17), Color(0.24, 0.28, 0.31))
	left_air_vent.name = "AirVentLeft"
	var right_air_vent := _add_child_box(root, Vector3(0.30, 0.055, 0.04), Vector3(0.34, 0.91, -1.17), Color(0.24, 0.28, 0.31))
	right_air_vent.name = "AirVentRight"
	if player_vehicle:
		_add_cockpit_dial(root, Vector3(-0.28, 0.94, -0.96), 0.13, "KM/H", "speed")
		_add_cockpit_dial(root, Vector3(0.10, 0.94, -0.96), 0.13, "RPM", "rpm")
		_add_cockpit_dial(root, Vector3(0.39, 0.94, -0.96), 0.09, "FUEL", "fuel")
	var gear_console := _add_child_box(root, Vector3(0.34, 0.12, 0.48), Vector3(0.30, 0.70, 0.30), Color(0.07, 0.08, 0.09))
	gear_console.name = "GearConsole"
	var gear_knob := _add_child_cylinder(root, 0.07, 0.07, 0.14, Vector3(0.30, 0.84, 0.24), Color(0.68, 0.72, 0.75))
	gear_knob.name = "GearKnob"
	var handbrake_lever := _add_child_box(root, Vector3(0.05, 0.20, 0.32), Vector3(0.53, 0.75, 0.38), Color(0.16, 0.17, 0.18))
	handbrake_lever.name = "HandbrakeLever"
	var sun_visor := _add_child_box(root, Vector3(0.70, 0.08, 0.10), Vector3(0, 1.40, -1.10), Color(0.12, 0.13, 0.14))
	sun_visor.name = "SunVisor"
	var rear_view_mirror := _add_child_box(root, Vector3(0.34, 0.07, 0.08), Vector3(0, 1.34, -1.18), Color(0.25, 0.28, 0.30))
	rear_view_mirror.name = "RearViewMirror"
	for side in [-1.0, 1.0]:
		var door_panel := _add_child_box(root, Vector3(0.08, 0.42, 1.50), Vector3(side * 0.79, 0.78, 0.05), Color(0.055, 0.065, 0.075))
		door_panel.name = "DoorPanel"
		var front_pillar := _add_child_box(root, Vector3(0.045, 0.48, 0.06), Vector3(side * 0.25, 1.03, -0.48), Color(0.66, 0.68, 0.70))
		front_pillar.name = "CabinPillar"
		var hand := MeshInstance3D.new()
		var hand_mesh := SphereMesh.new()
		hand_mesh.radius = 0.075
		hand_mesh.height = 0.15
		hand.mesh = hand_mesh
		hand.name = "DriverHand"
		hand.position = Vector3(side * 0.18, 1.00, -0.70)
		hand.material_override = _material(Color(0.42, 0.27, 0.19))
		root.add_child(hand)
	var driver_head := MeshInstance3D.new()
	driver_head.name = "DriverHead"
	var driver_head_mesh := SphereMesh.new()
	driver_head_mesh.radius = 0.17
	driver_head_mesh.height = 0.34
	driver_head.mesh = driver_head_mesh
	driver_head.position = Vector3(-0.42, 1.34, -0.42)
	driver_head.material_override = _material(Color(0.42, 0.27, 0.19))
	root.add_child(driver_head)
	var driver_torso := _add_child_box(root, Vector3(0.34, 0.42, 0.22), Vector3(-0.42, 1.00, -0.40), Color(0.10, 0.14, 0.20))
	driver_torso.name = "DriverTorso"

	var cockpit_wheel := MeshInstance3D.new()
	cockpit_wheel.name = "CockpitSteeringWheel"
	var wheel_mesh := TorusMesh.new()
	wheel_mesh.inner_radius = 0.235
	wheel_mesh.outer_radius = 0.285
	wheel_mesh.rings = 24
	wheel_mesh.ring_segments = 12
	cockpit_wheel.mesh = wheel_mesh
	cockpit_wheel.position = Vector3(0, 0.98, -0.78)
	cockpit_wheel.rotation.x = PI * 0.5
	cockpit_wheel.material_override = _material(Color(0.045, 0.055, 0.065))
	root.add_child(cockpit_wheel)

	# Front fascia, grille-free EV nose, LED lamps and rear lighting.
	var headlamp_size := Vector3(0.42, 0.20, 0.10)
	var tail_lamp_size := Vector3(0.42, 0.20, 0.10)
	if vehicle_class == "family":
		headlamp_size = Vector3(0.50, 0.18, 0.10)
		tail_lamp_size = Vector3(0.48, 0.20, 0.10)
	elif vehicle_class == "luxury":
		headlamp_size = Vector3(0.38, 0.16, 0.10)
		tail_lamp_size = Vector3(0.40, 0.16, 0.10)
	elif vehicle_class == "electric":
		headlamp_size = Vector3(0.50, 0.10, 0.10)
		tail_lamp_size = Vector3(0.50, 0.12, 0.10)
	elif vehicle_class == "premium":
		headlamp_size = Vector3(0.46, 0.12, 0.10)
		tail_lamp_size = Vector3(0.44, 0.12, 0.10)
	elif vehicle_class == "sport":
		headlamp_size = Vector3(0.36, 0.14, 0.10)
		tail_lamp_size = Vector3(0.38, 0.15, 0.10)
	elif vehicle_class == "bus":
		headlamp_size = Vector3(0.56, 0.26, 0.10)
		tail_lamp_size = Vector3(0.55, 0.25, 0.10)
	root.set_meta("headlamp_dimensions", headlamp_size)
	root.set_meta("tail_lamp_dimensions", tail_lamp_size)
	for side in [-0.72, 0.72]:
		var headlamp := _add_child_box(root, headlamp_size, Vector3(side, 0.65, -2.48), Color(0.78, 0.88, 1.0))
		headlamp.name = "LEDHeadlampLeft" if side < 0.0 else "LEDHeadlampRight"
		headlamp.material_override = _emissive_material(Color(0.78, 0.88, 1.0))
		var front_indicator := _add_child_box(root, Vector3(0.18, 0.14, 0.08), Vector3(side * 1.10, 0.64, -2.47), Color(1.0, 0.52, 0.08))
		front_indicator.name = "IndicatorFrontLeft" if side < 0.0 else "IndicatorFrontRight"
		front_indicator.material_override = _emissive_material(Color(1.0, 0.42, 0.03))
		var tail_lamp := _add_child_box(root, tail_lamp_size, Vector3(side, 0.62, 2.48), Color(0.72, 0.035, 0.025))
		tail_lamp.name = "TailLampLeft" if side < 0.0 else "TailLampRight"
		tail_lamp.material_override = _emissive_material(Color(0.82, 0.025, 0.015))
		if player_vehicle: brake_lamps.append(tail_lamp)
		var rear_indicator := _add_child_box(root, Vector3(0.18, 0.14, 0.08), Vector3(side * 1.10, 0.61, 2.48), Color(1.0, 0.48, 0.05))
		rear_indicator.name = "IndicatorRearLeft" if side < 0.0 else "IndicatorRearRight"
		if not player_vehicle:
			var traffic_brake_lamp := _add_child_box(root, Vector3(0.30, 0.16, 0.07), Vector3(side * 0.72, 0.68, 2.51), Color(1.0, 0.025, 0.012))
			traffic_brake_lamp.name = "TrafficBrakeLampLeft" if side < 0.0 else "TrafficBrakeLampRight"
			traffic_brake_lamp.visible = false
			traffic_brake_lamp.material_override = _emissive_material(Color(1.0, 0.025, 0.012))
		rear_indicator.material_override = _emissive_material(Color(1.0, 0.38, 0.02))
		var reverse_lamp := _add_child_box(root, Vector3(0.20, 0.12, 0.08), Vector3(side * 0.48, 0.40, 2.49), Color(0.90, 0.92, 0.96))
		reverse_lamp.name = "ReverseLampLeft" if side < 0.0 else "ReverseLampRight"
		reverse_lamp.material_override = _emissive_material(Color(0.85, 0.90, 1.0))
		if player_vehicle:
			reverse_lamps.append(reverse_lamp)
			(reverse_lamp.material_override as StandardMaterial3D).emission_energy_multiplier = 0.0
	var front_bumper := _add_child_box(root, Vector3(1.94, 0.18, 0.24), Vector3(0, 0.22, -2.48), Color(0.13, 0.15, 0.17))
	front_bumper.name = "FrontBumper"
	var rear_bumper := _add_child_box(root, Vector3(1.94, 0.18, 0.24), Vector3(0, 0.22, 2.48), Color(0.13, 0.15, 0.17))
	rear_bumper.name = "RearBumper"
	var front_plate := _add_child_box(root, Vector3(0.78, 0.22, 0.07), Vector3(0, 0.36, -2.56), Color(0.88, 0.90, 0.92))
	front_plate.name = "FrontNumberPlate"
	var rear_plate := _add_child_box(root, Vector3(0.78, 0.22, 0.07), Vector3(0, 0.36, 2.56), Color(0.88, 0.90, 0.92))
	rear_plate.name = "RearNumberPlate"
	if vehicle_class != "electric":
		for side in [-1.0, 1.0]:
			var exhaust_tip := _add_child_cylinder(root, 0.07, 0.07, 0.22, Vector3(side * 0.62, 0.25, 2.52), Color(0.38, 0.41, 0.44))
			exhaust_tip.name = "ExhaustTipLeft" if side < 0.0 else "ExhaustTipRight"
		var front_grille := _add_child_box(root, Vector3(0.82, 0.26, 0.10), Vector3(0, 0.59, -2.51), Color(0.018, 0.024, 0.030))
		front_grille.name = "FrontGrille"
		for grille_bar in range(5):
			var grille_slat := _add_child_box(root, Vector3(0.025, 0.22, 0.025), Vector3(-0.30 + float(grille_bar) * 0.15, 0.59, -2.57), Color(0.36, 0.40, 0.44))
			grille_slat.name = "GrilleSlat"
	else:
		var electric_front_panel := _add_child_box(root, Vector3(0.86, 0.28, 0.08), Vector3(0, 0.59, -2.50), paint.lightened(0.04))
		electric_front_panel.name = "SmoothElectricFrontPanel"
	for side in [-1.0, 1.0]:
		_add_child_box(root, Vector3(0.025, 0.34, 0.025), Vector3(side * 1.01, 0.53, -0.78), Color(0.08, 0.09, 0.10))
		_add_child_box(root, Vector3(0.025, 0.34, 0.025), Vector3(side * 1.01, 0.53, 0.72), Color(0.08, 0.09, 0.10))
	for side in [-0.48, 0.48]:
		_add_child_cylinder(root, 0.075, 0.075, 0.18, Vector3(side, 0.20, 2.55), Color(0.18, 0.19, 0.20))

	# Wipers, number plate, spare wheel and side mirrors.
	var left_wiper := _add_child_box(root, Vector3(0.72, 0.025, 0.045), Vector3(-0.30, 0.80, -1.34), Color(0.08, 0.10, 0.12))
	left_wiper.name = "WiperLeft"
	var right_wiper := _add_child_box(root, Vector3(0.72, 0.025, 0.045), Vector3(0.30, 0.80, -1.34), Color(0.08, 0.10, 0.12))
	right_wiper.name = "WiperRight"
	var spare := MeshInstance3D.new()
	spare.name = "SpareWheel"
	var spare_mesh := CylinderMesh.new()
	spare_mesh.top_radius = 0.34
	spare_mesh.bottom_radius = 0.34
	spare_mesh.height = 0.20
	spare.mesh = spare_mesh
	spare.position = Vector3(0, 0.58, 2.58)
	spare.rotation.x = PI * 0.5
	spare.material_override = _material(Color(0.035, 0.04, 0.045))
	root.add_child(spare)

	for side in [-1.0, 1.0]:
		if player_vehicle:
			var door_pivot := Node3D.new()
			door_pivot.name = "DoorPivotLeft" if side < 0.0 else "DoorPivotRight"
			door_pivot.position = Vector3(side * 0.84, 0.78, 0.0)
			door_pivot.rotation.y = -0.30 if side < 0.0 else 0.30
			_add_child_box(door_pivot, Vector3(0.08, 0.68, 1.10), Vector3(side * 0.22, 0.0, 0.0), paint.darkened(0.04))
			_add_child_box(door_pivot, Vector3(0.05, 0.38, 0.84), Vector3(side * 0.26, 0.14, 0.0), Color(0.05, 0.12, 0.17))
			root.add_child(door_pivot)

	for x in [-0.98, 0.98]:
		for z in [-1.62, 1.62]:
			var wheel_pivot := Node3D.new()
			wheel_pivot.name = "WheelPivotFrontLeft" if z < 0.0 and x < 0.0 else ("WheelPivotFrontRight" if z < 0.0 else ("WheelPivotRearLeft" if x < 0.0 else "WheelPivotRearRight"))
			wheel_pivot.position = Vector3(x, -0.12, z)
			root.add_child(wheel_pivot)
			var tire := MeshInstance3D.new()
			tire.name = "TreadedTyre"
			var tire_mesh := CylinderMesh.new()
			tire_mesh.top_radius = 0.38
			tire_mesh.bottom_radius = 0.38
			tire_mesh.height = 0.30
			tire.mesh = tire_mesh
			tire.rotation.z = PI * 0.5
			tire.material_override = _material(Color(0.025, 0.03, 0.035))
			wheel_pivot.add_child(tire)
			var disc := MeshInstance3D.new()
			disc.name = "BrakeDisc"
			var disc_mesh := CylinderMesh.new()
			disc_mesh.top_radius = 0.235
			disc_mesh.bottom_radius = 0.235
			disc_mesh.height = 0.055
			disc.mesh = disc_mesh
			disc.rotation.z = PI * 0.5
			disc.position.x = 0.17
			disc.material_override = _material(Color(0.30, 0.33, 0.36))
			wheel_pivot.add_child(disc)
			var rim := MeshInstance3D.new()
			rim.name = "AlloyRim"
			var rim_mesh := CylinderMesh.new()
			rim_mesh.top_radius = 0.205
			rim_mesh.bottom_radius = 0.205
			rim_mesh.height = 0.32
			rim.mesh = rim_mesh
			rim.rotation.z = PI * 0.5
			rim.material_override = _material(rim_tint)
			wheel_pivot.add_child(rim)
			for spoke in range(5):
				var angle := float(spoke) * TAU / 5.0
				var spoke_mesh := BoxMesh.new()
				spoke_mesh.size = Vector3(0.045, 0.30, 0.065)
				var spoke_instance := MeshInstance3D.new()
				spoke_instance.mesh = spoke_mesh
				spoke_instance.position = Vector3(0.18, sin(angle) * 0.08, cos(angle) * 0.08)
				spoke_instance.rotation.x = angle
				spoke_instance.material_override = _material(rim_tint.lightened(0.12))
				wheel_pivot.add_child(spoke_instance)
			for tread in range(10):
				var angle := float(tread) * TAU / 10.0
				var tread_mesh := BoxMesh.new()
				tread_mesh.size = Vector3(0.27, 0.035, 0.075)
				var tread_instance := MeshInstance3D.new()
				tread_instance.mesh = tread_mesh
				tread_instance.position = Vector3(0.0, sin(angle) * 0.355, cos(angle) * 0.355)
				tread_instance.rotation.x = angle
				tread_instance.material_override = _material(Color(0.07, 0.075, 0.08))
				wheel_pivot.add_child(tread_instance)
			var arch := MeshInstance3D.new()
			arch.name = "WheelArchFrontLeft" if z < 0.0 and x < 0.0 else ("WheelArchFrontRight" if z < 0.0 else ("WheelArchRearLeft" if x < 0.0 else "WheelArchRearRight"))
			var arch_mesh := TorusMesh.new()
			arch_mesh.inner_radius = 0.39
			arch_mesh.outer_radius = 0.47
			arch.mesh = arch_mesh
			arch.rotation.y = PI * 0.5
			arch.position = Vector3(x * 0.98, -0.12, z)
			arch.material_override = _material(paint.darkened(0.18))
			root.add_child(arch)
	# Keep full vehicle geometry active at every distance. The former hard 150 m
	# cutoff and 140-280 m proxy switch caused visible pop-in and flicker.

	return root

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	hud_layer = layer
	hud_layer.visible = false
	add_child(layer)
	var panel := Control.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(panel)

	mode_label = _label(panel, "FREE DRIVE", 0.39, 0.018, 0.22, 0.05, 22)
	mode_label.visible = false
	speed_label = _label(panel, "000 KM/H", 0.385, 0.065, 0.23, 0.075, 34)
	speed_label.visible = false
	rpm_label = _label(panel, "RPM 0850", 0.405, 0.14, 0.19, 0.045, 17)
	rpm_label.visible = false
	gear_label = _label(panel, "", 0.70, 0.035, 0.07, 0.12, 30)
	gear_label.visible = false
	timer_label = _label(panel, "", 0.02, 0.085, 0.18, 0.05, 16)
	timer_label.visible = false
	info_label = _label(panel, "CITY MARKET DISTRICT", 0.02, 0.19, 0.18, 0.045, 14)
	info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	coin_label = _label(panel, "●  1,250", 0.018, 0.025, 0.13, 0.055, 23)
	clock_label = _label(panel, "TIME  00:00", 0.018, 0.085, 0.15, 0.05, 19)
	clock_label.visible = false
	coin_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.22))
	clock_label.add_theme_color_override("font_color", Color(0.91, 0.95, 0.98))

	var speedometer_control := SpeedometerScript.new()
	speedometer = speedometer_control
	speedometer_control.position = Vector2(430, 32)
	speedometer_control.size = Vector2(100, 60)
	panel.add_child(speedometer_control)

	var minimap_control := MinimapScript.new()
	minimap = minimap_control
	minimap_control.position = Vector2(800, 12)
	minimap_control.size = Vector2(110, 78)
	panel.add_child(minimap_control)

	engine_start_button = _add_hud_button(panel, "ENGINE", Vector2(202, 18), Vector2(124, 52))
	engine_start_button.add_theme_font_size_override("font_size", 18)
	engine_start_button.add_theme_stylebox_override("normal", _round_button_style(Color(0.07, 0.30, 0.18, 0.98), Color(0.52, 0.94, 0.62)))
	engine_start_button.add_theme_stylebox_override("hover", _round_button_style(Color(0.10, 0.42, 0.24, 0.98), Color(0.72, 1.0, 0.76)))
	engine_start_button.pressed.connect(_start_engine)
	var camera_button := _add_hud_button(panel, "CAM", Vector2(24, 198), Vector2(70, 58))
	camera_button.pressed.connect(_cycle_camera)
	horn_button_control = _add_hud_button(panel, "HORN", Vector2(104, 198), Vector2(70, 58))
	horn_player = AudioStreamPlayer.new()
	horn_player.stream = _make_horn_stream()
	horn_player.volume_db = -3.0
	panel.add_child(horn_player)
	horn_button_control.button_down.connect(func(): horn_player.play())
	horn_button_control.button_up.connect(func(): horn_player.stop())
	engine_player = AudioStreamPlayer.new()
	engine_player.name = "EngineLoopPlayer"
	engine_player.stream = _make_engine_stream()
	engine_player.bus = "Engine"
	engine_player.volume_db = -17.0
	panel.add_child(engine_player)
	music_player = AudioStreamPlayer.new()
	music_player.name = "OriginalCityMusic"
	music_player.stream = _make_music_stream()
	music_player.bus = "Music"
	music_player.volume_db = 0.0
	panel.add_child(music_player)
	tyre_squeal_player = AudioStreamPlayer.new()
	tyre_squeal_player.name = "TyreSquealPlayer"
	tyre_squeal_player.stream = _make_tyre_squeal_stream()
	tyre_squeal_player.bus = "SFX"
	panel.add_child(tyre_squeal_player)

	left_indicator = _add_hud_button(panel, "◀", Vector2(202, 262), Vector2(72, 54))
	right_indicator = _add_hud_button(panel, "▶", Vector2(282, 262), Vector2(72, 54))
	left_indicator.add_theme_font_size_override("font_size", 30)
	right_indicator.add_theme_font_size_override("font_size", 30)
	left_indicator.pressed.connect(func(): _set_indicator(-1))
	right_indicator.pressed.connect(func(): _set_indicator(1))

	pause_button = _add_hud_button(panel, "Ⅱ", Vector2(914, 12), Vector2(44, 44))
	pause_button.add_theme_font_size_override("font_size", 28)
	pause_button.pressed.connect(_toggle_pause)
	hud_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_build_pause_settings(panel)

	# 960x480 touch-control layout. Keep all controls in the lower corners.
	steering_wheel = SteeringWheelScript.new()
	steering_wheel.position = Vector2(24, 320)
	steering_wheel.size = Vector2(160, 160)
	steering_wheel.custom_minimum_size = Vector2(160, 160)
	panel.add_child(steering_wheel)
	steering_buttons = HBoxContainer.new()
	steering_buttons.position = Vector2(24, 340)
	steering_buttons.size = Vector2(160, 90)
	steering_buttons.add_theme_constant_override("separation", 10)
	var steer_left := _add_hud_button(steering_buttons, "◀", Vector2.ZERO, Vector2(75, 75))
	var steer_right := _add_hud_button(steering_buttons, "▶", Vector2(85, 0), Vector2(75, 75))
	steer_left.button_down.connect(func(): touch["left"] = true)
	steer_left.button_up.connect(func(): touch["left"] = false)
	steer_right.button_down.connect(func(): touch["right"] = true)
	steer_right.button_up.connect(func(): touch["right"] = false)
	steering_buttons.visible = false
	panel.add_child(steering_buttons)

	var gear_control := preload("res://Scripts/gear_selector_control.gd").new()
	gear_selector = gear_control
	gear_control.position = Vector2(610, 282)
	gear_control.size = Vector2(62, 170)
	gear_control.custom_minimum_size = Vector2(62, 170)
	gear_control.gear_selected.connect(_select_gear)
	gear_control.set_selected_gear("P")
	panel.add_child(gear_control)
	manual_up_button = _add_hud_button(panel, "+", Vector2(540, 328), Vector2(54, 48))
	manual_down_button = _add_hud_button(panel, "−", Vector2(540, 386), Vector2(54, 48))
	manual_up_button.visible = false
	manual_down_button.visible = false
	manual_up_button.pressed.connect(_manual_shift_up)
	manual_down_button.pressed.connect(_manual_shift_down)
	gear_click_player = AudioStreamPlayer.new()
	gear_click_player.stream = _make_gear_click_stream()
	gear_click_player.bus = "SFX"
	panel.add_child(gear_click_player)
	indicator_click_player = AudioStreamPlayer.new()
	indicator_click_player.name = "IndicatorClickPlayer"
	indicator_click_player.stream = _make_gear_click_stream()
	indicator_click_player.bus = "SFX"
	panel.add_child(indicator_click_player)

	var brake_pedal := preload("res://Scripts/pedal_control.gd").new()
	brake_pedal_control = brake_pedal
	brake_pedal.pedal_kind = "brake"
	brake_pedal.position = Vector2(694, 350)
	brake_pedal.size = Vector2(126, 102)
	brake_pedal.custom_minimum_size = Vector2(126, 102)
	brake_pedal.state_changed.connect(func(active: bool): touch["brake"] = active)
	panel.add_child(brake_pedal)

	var accelerator := preload("res://Scripts/pedal_control.gd").new()
	accelerator_pedal_control = accelerator
	accelerator.pedal_kind = "accelerator"
	accelerator.position = Vector2(825, 302)
	accelerator.size = Vector2(110, 150)
	accelerator.custom_minimum_size = Vector2(110, 150)
	accelerator.state_changed.connect(func(active: bool):
		if not active: touch["accel"] = 0.0)
	accelerator.pressure_changed.connect(func(amount: float): touch["accel"] = amount)
	panel.add_child(accelerator)

	var handbrake := Button.new()
	handbrake_button_control = handbrake
	handbrake.text = "P"
	handbrake.position = Vector2(722, 266)
	handbrake.size = Vector2(70, 70)
	handbrake.add_theme_font_size_override("font_size", 28)
	handbrake.add_theme_color_override("font_color", Color.WHITE)
	handbrake.add_theme_stylebox_override("normal", _round_button_style(Color(0.55, 0.045, 0.035), Color(1.0, 0.35, 0.28)))
	handbrake.add_theme_stylebox_override("pressed", _round_button_style(Color(0.82, 0.08, 0.04), Color(1.0, 0.60, 0.42)))
	handbrake.focus_mode = Control.FOCUS_NONE
	handbrake.button_down.connect(func(): touch["handbrake"] = true)
	handbrake.button_up.connect(func(): touch["handbrake"] = false)
	panel.add_child(handbrake)
	_build_mirrors(panel)

	mission_result_overlay = ColorRect.new()
	mission_result_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mission_result_overlay.color = Color(0.01, 0.02, 0.03, 0.86)
	mission_result_overlay.visible = false
	mission_result_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	panel.add_child(mission_result_overlay)
	var result_card := Panel.new()
	result_card.position = Vector2(300, 130)
	result_card.size = Vector2(360, 220)
	mission_result_overlay.add_child(result_card)
	mission_result_label = _label(result_card, "MISSION COMPLETE", 0.05, 0.12, 0.90, 0.40, 28)
	mission_retry_button = _add_hud_button(result_card, "RETRY", Vector2(24, 135), Vector2(145, 58))
	mission_retry_button.pressed.connect(_retry_mission)
	mission_next_button = _add_hud_button(result_card, "NEXT LEVEL", Vector2(190, 135), Vector2(145, 58))
	mission_next_button.visible = false
	mission_next_button.pressed.connect(_start_next_level)


func _build_mirrors(panel: Control) -> void:
	var mirror_positions: Array[Vector2] = [Vector2(18, 118), Vector2(405, 118), Vector2(790, 115)]
	var mirror_sizes: Array[Vector2] = [Vector2(150, 60), Vector2(150, 60), Vector2(150, 60)]
	for i in range(3):
		var viewport := SubViewport.new()
		viewport.name = ["LeftMirrorViewport", "CentreMirrorViewport", "RightMirrorViewport"][i]
		viewport.size = Vector2i(160, 64)
		viewport.world_3d = get_viewport().world_3d
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		viewport.transparent_bg = false
		add_child(viewport)
		var mirror_camera := Camera3D.new()
		mirror_camera.current = true
		mirror_camera.fov = 82.0
		mirror_camera.near = 0.1
		mirror_camera.far = 110.0
		viewport.add_child(mirror_camera)
		mirror_viewports.append(viewport)
		mirror_cameras.append(mirror_camera)
		var frame := Panel.new()
		frame.position = mirror_positions[i] - Vector2(4, 4)
		frame.size = mirror_sizes[i] + Vector2(8, 8)
		frame.visible = false
		var frame_style := StyleBoxFlat.new()
		frame_style.bg_color = Color(0.025, 0.035, 0.045, 0.96)
		frame_style.border_color = Color(0.68, 0.76, 0.82)
		frame_style.set_border_width_all(3)
		frame_style.set_corner_radius_all(10)
		frame.add_theme_stylebox_override("panel", frame_style)
		panel.add_child(frame)
		mirror_frames.append(frame)
		var mirror := TextureRect.new()
		mirror.position = mirror_positions[i]
		mirror.size = mirror_sizes[i]
		mirror.texture = viewport.get_texture()
		mirror.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mirror.stretch_mode = TextureRect.STRETCH_SCALE
		mirror.mouse_filter = Control.MOUSE_FILTER_PASS
		mirror.visible = false
		panel.add_child(mirror)
		mirror_controls.append(mirror)
		var toggle_x := minf(mirror_positions[i].x + mirror_sizes[i].x - 24.0, 936.0)
		var toggle := _add_hud_button(panel, "M", Vector2(toggle_x, mirror_positions[i].y - 5.0), Vector2(24, 24))
		toggle.add_theme_font_size_override("font_size", 16)
		toggle.pressed.connect(_toggle_mirror.bind(i))
		mirror_toggle_buttons.append(toggle)
	_update_mirrors()

func _toggle_mirror(index: int) -> void:
	if index < 0 or index >= mirror_controls.size():
		return
	var show_mirror := not mirror_controls[index].visible
	mirror_controls[index].visible = show_mirror
	mirror_frames[index].visible = show_mirror
	mirror_viewports[index].render_target_update_mode = SubViewport.UPDATE_ALWAYS if show_mirror else SubViewport.UPDATE_DISABLED
	mirror_toggle_buttons[index].text = "×" if show_mirror else "M"

func _update_mirrors() -> void:
	if car == null or mirror_cameras.size() != 3:
		return
	var camera_positions: Array[Vector3] = [
		Vector3(-1.0, 1.35, 0.15),
		Vector3(0.0, 1.50, 2.15),
		Vector3(1.0, 1.35, 0.15)
	]
	var look_targets: Array[Vector3] = [
		Vector3(-7.0, 1.10, 9.0),
		Vector3(0.0, 1.20, 14.0),
		Vector3(7.0, 1.10, 9.0)
	]
	for i in range(3):
		var mirror_camera := mirror_cameras[i]
		mirror_camera.global_position = car.global_position + car.global_basis * camera_positions[i]
		mirror_camera.look_at(car.global_position + car.global_basis * look_targets[i], Vector3.UP)

func _add_hud_button(parent: Control, caption: String, at: Vector2, dimensions: Vector2) -> Button:
	var button := Button.new()
	button.text = caption
	button.position = at
	button.size = dimensions
	button.add_theme_font_size_override("font_size", 19)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", Color(0.35, 0.88, 1.0))
	button.add_theme_stylebox_override("normal", _round_button_style(Color(0.055, 0.085, 0.12, 0.94), Color(0.82, 0.89, 0.96)))
	button.add_theme_stylebox_override("pressed", _round_button_style(Color(0.05, 0.40, 0.56), Color(0.32, 0.86, 1.0)))
	button.focus_mode = Control.FOCUS_NONE
	parent.add_child(button)
	return button

func _ensure_audio_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return
	AudioServer.add_bus()
	var bus_index := AudioServer.get_bus_count() - 1
	AudioServer.set_bus_name(bus_index, bus_name)
	AudioServer.set_bus_send(bus_index, "Master")

func _make_music_stream() -> AudioStreamWAV:
	var sample_rate := 22050
	var sample_count := sample_rate * 8
	var bytes := PackedByteArray()
	bytes.resize(sample_count * 2)
	var chord_roots: Array[float] = [130.81, 174.61, 196.00, 130.81]
	var thirds: Array[float] = [164.81, 220.00, 246.94, 164.81]
	var fifths: Array[float] = [196.00, 261.63, 293.66, 196.00]
	for i in range(sample_count):
		var t := float(i) / float(sample_rate)
		var chord_index := int(t / 2.0) % 4
		var fade_in := minf(t / 0.35, 1.0)
		var fade_out := minf((8.0 - t) / 0.35, 1.0)
		var envelope := maxf(0.0, minf(fade_in, fade_out)) * (0.70 + 0.12 * sin(TAU * 0.18 * t))
		var pad := sin(TAU * chord_roots[chord_index] * t) * 0.30
		pad += sin(TAU * thirds[chord_index] * t) * 0.23
		pad += sin(TAU * fifths[chord_index] * t) * 0.18
		var bass := sin(TAU * chord_roots[chord_index] * 0.5 * t) * 0.12
		var wave := (pad + bass) * envelope
		bytes.encode_s16(i * 2, int(clampf(wave, -1.0, 1.0) * 4300.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = sample_count
	stream.data = bytes
	return stream

func _make_gear_click_stream() -> AudioStreamWAV:
	var sample_rate := 22050
	var sample_count := 1800
	var bytes := PackedByteArray()
	bytes.resize(sample_count * 2)
	for i in range(sample_count):
		var envelope := exp(-float(i) / 220.0)
		var wave := sin(TAU * 1250.0 * float(i) / float(sample_rate)) * envelope
		bytes.encode_s16(i * 2, int(wave * 9000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = bytes
	return stream

func _make_tyre_squeal_stream() -> AudioStreamWAV:
	var sample_rate := 22050
	var sample_count := sample_rate
	var bytes := PackedByteArray()
	bytes.resize(sample_count * 2)
	for i in range(sample_count):
		var t := float(i) / float(sample_rate)
		var wave := sin(TAU * 920.0 * t) * 0.42 + sin(TAU * 1370.0 * t) * 0.30 + sin(TAU * 2110.0 * t) * 0.18
		bytes.encode_s16(i * 2, int(wave * 5200.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = bytes
	return stream

func _make_engine_stream() -> AudioStreamWAV:
	var sample_rate := 22050
	var sample_count := sample_rate
	var bytes := PackedByteArray()
	bytes.resize(sample_count * 2)
	for i in range(sample_count):
		var t := float(i) / float(sample_rate)
		var wave := sin(TAU * 74.0 * t) * 0.62 + sin(TAU * 148.0 * t) * 0.25 + sin(TAU * 222.0 * t) * 0.13
		bytes.encode_s16(i * 2, int(wave * 7800.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = sample_count
	stream.data = bytes
	return stream

func _make_horn_stream() -> AudioStreamWAV:
	var sample_rate := 22050
	var sample_count := sample_rate
	var bytes := PackedByteArray()
	bytes.resize(sample_count * 2)
	for i in range(sample_count):
		var t := float(i) / float(sample_rate)
		var wave := sin(TAU * 420.0 * t) * 0.62 + sin(TAU * 510.0 * t) * 0.38
		bytes.encode_s16(i * 2, int(wave * 10500.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = sample_count
	stream.data = bytes
	return stream

func _set_indicator(direction: int) -> void:
	onboarding.trigger("indicators")
	indicator_direction = 0 if indicator_direction == direction else direction
	indicator_clock = 0.0
	if indicator_click_player != null: indicator_click_player.play()
	_update_indicator_ui(0.0)

func _update_vehicle_indicators() -> void:
	var blink_on := fposmod(session_elapsed, 1.0) < 0.5
	if car_visual != null:
		for item in indicator_lamps:
			var is_left := str(item.name).ends_with("Left")
			item.visible = blink_on and indicator_direction != 0 and ((indicator_direction < 0 and is_left) or (indicator_direction > 0 and not is_left))
	for i in range(traffic.size()):
		var along := fposmod(traffic_distance[i], 144.0)
		var turning := along < 10.0 or along > 134.0
		for item in traffic[i].get_children():
			if item is MeshInstance3D and str(item.name).begins_with("Indicator"):
				item.visible = turning and blink_on

func _update_indicator_ui(delta: float) -> void:
	if left_indicator == null or right_indicator == null:
		return
	indicator_clock += delta
	var flash_on := indicator_direction != 0 and fposmod(indicator_clock, 0.8) < 0.42
	left_indicator.modulate = Color(1.0, 0.72, 0.18) if indicator_direction == -1 and flash_on else Color.WHITE
	right_indicator.modulate = Color(1.0, 0.72, 0.18) if indicator_direction == 1 and flash_on else Color.WHITE

func _toggle_pause() -> void:
	var opening := not get_tree().paused
	if opening:
		# Release held touch inputs before freezing the simulation.
		_reset_touch_controls()
	get_tree().paused = opening
	pause_button.text = "▶" if opening else "Ⅱ"
	if pause_overlay != null:
		pause_overlay.visible = opening
		if opening:
			# The settings overlay is created before the driving controls.
			# Raise it above the entire HUD so no steering/pedal/gear control
			# remains visible or touchable while the game is paused.
			pause_overlay.move_to_front()

func _build_pause_settings(parent: Control) -> void:
	setting_buttons.clear()
	settings_tab_buttons.clear()
	var shade := ColorRect.new()
	pause_overlay = shade
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.015, 0.025, 0.04, 0.90)
	shade.visible = false
	shade.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(shade)
	var card := Panel.new()
	card.position = Vector2(80, 20)
	card.size = Vector2(800, 440)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.085, 0.12, 0.99)
	style.border_color = Color(0.30, 0.72, 0.88)
	style.set_border_width_all(3)
	style.set_corner_radius_all(20)
	card.add_theme_stylebox_override("panel", style)
	shade.add_child(card)
	var heading := _label(card, "PAUSED  /  SETTINGS", 0.03, 0.02, 0.94, 0.10, 26)
	heading.add_theme_color_override("font_color", Color(0.42, 0.86, 1.0))
	var tabs := HBoxContainer.new()
	tabs.position = Vector2(24, 66)
	tabs.size = Vector2(752, 48)
	tabs.add_theme_constant_override("separation", 10)
	card.add_child(tabs)
	for tab_name in ["Graphics", "Controls", "Driving", "Sound"]:
		var tab := Button.new()
		tab.text = tab_name.to_upper()
		tab.custom_minimum_size = Vector2(180, 46)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.add_theme_font_size_override("font_size", 17)
		tab.focus_mode = Control.FOCUS_NONE
		tab.pressed.connect(func(): _show_settings_tab(tab_name))
		tabs.add_child(tab)
		settings_tab_buttons[tab_name] = tab
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(24, 124)
	scroll.size = Vector2(752, 226)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	card.add_child(scroll)
	settings_content = VBoxContainer.new()
	settings_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_content.add_theme_constant_override("separation", 10)
	scroll.add_child(settings_content)
	var footer := HBoxContainer.new()
	footer.position = Vector2(18, 370)
	footer.size = Vector2(764, 54)
	footer.add_theme_constant_override("separation", 8)
	card.add_child(footer)
	var resume := _settings_action_button("RESUME", _toggle_pause)
	var restart := _settings_action_button("RESTART", _retry_mission)
	var replay := _settings_action_button("REPLAY TUTORIAL", func(): onboarding.replay_tutorial())
	var quit := _settings_action_button("QUIT", func(): get_tree().quit())
	for action_button in [resume, restart, replay, quit]:
		footer.add_child(action_button)
	_show_settings_tab("Graphics")

func _settings_action_button(caption: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(175, 52)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 16)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_stylebox_override("normal", _round_button_style(Color(0.055, 0.085, 0.12, 0.96), Color(0.82, 0.89, 0.96)))
	button.pressed.connect(callback)
	return button

func _show_settings_tab(tab_name: String) -> void:
	if settings_content == null:
		return
	for child in settings_content.get_children():
		child.queue_free()
	setting_buttons.clear()
	for name in settings_tab_buttons.keys():
		var tab: Button = settings_tab_buttons[name]
		var active := str(name) == tab_name
		tab.add_theme_stylebox_override("normal", _round_button_style(Color(0.04, 0.38, 0.53) if active else Color(0.055, 0.085, 0.12), Color(0.32, 0.86, 1.0) if active else Color(0.82, 0.89, 0.96)))
	match tab_name:
		"Graphics":
			_add_settings_choice_row("QUALITY", "graphics", ["Low", "Medium", "High"])
			_add_settings_choice_row("SHADOWS", "shadows", ["On", "Off"])
			_add_settings_choice_row("TRAFFIC AMOUNT", "traffic", ["Low", "Medium", "High"])
			_add_settings_choice_row("VIEW DISTANCE", "view_distance", ["Near", "Medium", "Far"])
		"Controls":
			_add_settings_choice_row("STEERING", "steering", ["Wheel", "Buttons", "Tilt"])
			_add_settings_slider_row("SENSITIVITY", "sensitivity", 0.1, 1.0, 0.05)
			_add_settings_slider_row("CONTROL SIZE", "control_size", 0.75, 1.15, 0.05)
		"Driving":
			_add_settings_choice_row("GEARBOX", "gearbox", ["Auto", "Manual"])
			_add_settings_choice_row("TRAFFIC LIGHT HELP", "traffic_help", ["On", "Off"])
			_add_settings_choice_row("ROUTE LINE", "route_line", ["On", "Off"])
		"Sound":
			_add_settings_slider_row("MUSIC", "music", 0.0, 1.0, 0.05)
			_add_settings_slider_row("ENGINE", "engine_sound", 0.0, 1.0, 0.05)
			_add_settings_slider_row("HORN", "horn_sound", 0.0, 1.0, 0.05)

func _add_settings_choice_row(caption: String, key: String, choices: Array) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 48
	row.add_theme_constant_override("separation", 8)
	settings_content.add_child(row)
	var label := Label.new()
	label.text = caption
	label.custom_minimum_size = Vector2(190, 46)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 17)
	row.add_child(label)
	var option_box := HBoxContainer.new()
	option_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option_box.add_theme_constant_override("separation", 8)
	row.add_child(option_box)
	if not setting_buttons.has(key):
		setting_buttons[key] = {}
	for choice_value in choices:
		var choice := str(choice_value)
		var button := Button.new()
		button.text = choice.to_upper()
		button.custom_minimum_size = Vector2(112, 46)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 15)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(func(): _set_setting(key, choice))
		option_box.add_child(button)
		setting_buttons[key][choice] = button
	_update_setting_button_styles()

func _add_settings_slider_row(caption: String, key: String, minimum: float, maximum: float, step: float) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 48
	row.add_theme_constant_override("separation", 10)
	settings_content.add_child(row)
	var label := Label.new()
	label.text = caption
	label.custom_minimum_size = Vector2(190, 46)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 17)
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = step
	slider.value = float(settings_values.get(key, minimum))
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size.y = 42
	slider.value_changed.connect(func(next_value: float): _set_setting(key, next_value))
	row.add_child(slider)

func _set_setting(key: String, value: Variant) -> void:
	settings_values[key] = value
	_update_setting_button_styles()
	if key == "gearbox":
		car.automatic = str(value) == "Auto"
		if manual_up_button != null: manual_up_button.visible = str(value) == "Manual"
		if manual_down_button != null: manual_down_button.visible = str(value) == "Manual"
	elif key == "graphics":
		var low := str(value) == "Low"
		var high := str(value) == "High"
		if world_environment != null:
			world_environment.environment.ssao_enabled = false
			world_environment.environment.ssr_enabled = false
		var viewport := get_viewport()
		viewport.msaa_3d = Viewport.MSAA_DISABLED if low else Viewport.MSAA_2X
		viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		viewport.scaling_3d_scale = 0.78 if low else 1.0
		_build_reflection_probes("High" if high else ("Low" if low else "Medium"))
		if moving_vehicle_probe != null:
			moving_vehicle_probe.update_mode = ReflectionProbe.UPDATE_ALWAYS if high else ReflectionProbe.UPDATE_ONCE
	elif key == "shadows":
		if sun_light != null:
			sun_light.shadow_enabled = str(value) == "On"
	elif key == "traffic":
		var visible_count := 2 if str(value) == "Low" else (4 if str(value) == "Medium" else traffic.size())
		for i in range(traffic.size()):
			traffic[i].visible = i < visible_count
	elif key == "view_distance":
		if camera != null:
			camera.far = 320.0
	elif key == "steering":
		if steering_wheel != null: steering_wheel.visible = str(value) == "Wheel"
		if steering_buttons != null: steering_buttons.visible = str(value) == "Buttons"
		if str(value) != "Buttons":
			touch["left"] = false
			touch["right"] = false
		if steering_wheel != null:
			steering_wheel.set_process(str(value) == "Wheel")
	elif key == "sensitivity":
		if steering_wheel != null:
			steering_wheel.sensitivity = float(value)
	elif key == "control_size":
		var scale_value := float(value)
		if steering_wheel != null: steering_wheel.scale = Vector2.ONE * scale_value
		if brake_pedal_control != null: brake_pedal_control.scale = Vector2.ONE * scale_value
		if accelerator_pedal_control != null: accelerator_pedal_control.scale = Vector2.ONE * scale_value
	elif key == "route_line":
		if route_line_instance != null: route_line_instance.visible = str(value) == "On"
		if minimap != null: minimap.show_route = str(value) == "On"
	elif key == "horn_sound":
		if horn_player != null:
			horn_player.volume_db = linear_to_db(maxf(float(value), 0.001))
	elif key == "music":
		var music_bus := AudioServer.get_bus_index("Music")
		if music_bus >= 0: AudioServer.set_bus_volume_linear(music_bus, maxf(float(value), 0.001))
	elif key == "engine_sound":
		var engine_bus := AudioServer.get_bus_index("Engine")
		if engine_bus >= 0: AudioServer.set_bus_volume_linear(engine_bus, maxf(float(value), 0.001))

func _update_setting_button_styles() -> void:
	for key in setting_buttons.keys():
		for choice in setting_buttons[key].keys():
			var button: Button = setting_buttons[key][choice]
			var active := str(settings_values[key]) == str(choice)
			button.add_theme_stylebox_override("normal", _round_button_style(Color(0.04, 0.38, 0.53) if active else Color(0.055, 0.085, 0.12, 0.94), Color(0.32, 0.86, 1.0) if active else Color(0.82, 0.89, 0.96)))



func _round_button_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(3)
	style.set_corner_radius_all(36)
	style.content_margin_left = 4
	style.content_margin_right = 4
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	return style

func _label(parent: Control, caption: String, ax: float, ay: float, aw: float, ah: float, size: int) -> Label:
	var label := Label.new()
	label.text = caption
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.04, 0.95))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.anchor_left = ax
	label.anchor_top = ay
	label.anchor_right = ax + aw
	label.anchor_bottom = ay + ah
	parent.add_child(label)
	return label

func _add_hold_button(parent: Control, caption: String, action: String, x: float, y: float, w: float, h: float) -> void:
	var button := Button.new()
	button.text = caption
	button.anchor_left = x
	button.anchor_top = y
	button.anchor_right = x + w
	button.anchor_bottom = y + h
	button.add_theme_font_size_override("font_size", 20)
	button.modulate = Color(0.84, 0.90, 0.97, 0.91)
	button.focus_mode = Control.FOCUS_NONE
	button.button_down.connect(func(): touch[action] = true)
	button.button_up.connect(func(): touch[action] = false)
	parent.add_child(button)

func _add_action_button(parent: Control, caption: String, x: float, y: float, w: float, h: float, callback: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.anchor_left = x
	button.anchor_top = y
	button.anchor_right = x + w
	button.anchor_bottom = y + h
	button.add_theme_font_size_override("font_size", 16)
	button.modulate = Color(0.82, 0.88, 0.94, 0.9)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(callback)
	parent.add_child(button)

func _update_camera(delta: float) -> void:
	if camera == null or car == null:
		return
	var offsets: Array[Vector3] = [
		Vector3(0, 5.8, 10.8),
		Vector3(0, 1.55, -1.20),
		Vector3(0, 1.05, 0.25)
	]
	var desired: Vector3 = car.global_position + car.global_basis * offsets[camera_view]
	camera.global_position = camera.global_position.lerp(desired, clampf(delta * 5.5, 0.0, 1.0))
	var look_distance := 7.0 if camera_view == 0 else 28.0
	var look_target: Vector3 = car.global_position - car.global_basis.z * look_distance + Vector3(0, 1.15, 0)
	camera.look_at(look_target, Vector3.UP)
	camera.fov = lerpf(camera.fov, 68.0 + minf(car.speed_kmh * 0.035, 7.0), clampf(delta * 2.0, 0.0, 1.0))

	if car_visual != null:
		car_visual.rotation.z = lerpf(car_visual.rotation.z, -car.steer * 0.035, clampf(delta * 5.0, 0.0, 1.0))
		car_visual.rotation.x = lerpf(car_visual.rotation.x, (0.025 if car.brake else (-0.018 if car.throttle > 0.01 else 0.0)) + clampf(car.linear_velocity.y * 0.02, -0.04, 0.04), clampf(delta * 4.0, 0.0, 1.0))
		for wheel in vehicle_wheels:
			var wheel_name := str(wheel.name).to_lower()
			wheel.rotate_object_local(Vector3.RIGHT, delta * car.speed_kmh * 0.035)
			if wheel_name.begins_with("wheel_front"):
				wheel.rotation.y = car.steer * 0.55
		for wheel_pivot in vehicle_wheel_pivots:
			wheel_pivot.rotate_object_local(Vector3.RIGHT, delta * car.speed_kmh * 0.035)
			wheel_pivot.position.y = -0.12 + clampf(-car.linear_velocity.y * 0.018, -0.06, 0.06)
			if wheel_pivot.position.z < 0.0: wheel_pivot.rotation.y = car.steer * 0.55
		if cockpit_steering_wheel != null:
			cockpit_steering_wheel.rotation.z = lerpf(cockpit_steering_wheel.rotation.z, -car.steer * 0.72, clampf(delta * 9.0, 0.0, 1.0))
		for door_pivot in vehicle_door_pivots:
			if door_pivot.name == "DoorPivotLeft":
				door_pivot.rotation.y = lerpf(door_pivot.rotation.y, -0.30 if not car.engine_running else 0.0, clampf(delta * 2.2, 0.0, 1.0))
			else:
				door_pivot.rotation.y = lerpf(door_pivot.rotation.y, 0.30 if not car.engine_running else 0.0, clampf(delta * 2.2, 0.0, 1.0))

func _manual_shift_up() -> void:
	car.manual_shift_up()
	if gear_click_player != null: gear_click_player.play()

func _manual_shift_down() -> void:
	car.manual_shift_down()
	if gear_click_player != null: gear_click_player.play()

func _start_engine() -> void:
	if car.start_engine():
		engine_start_button.text = "ENGINE ON"
		engine_start_button.disabled = true
		info_label.text = "HOLD BRAKE AND SELECT D"
	else:
		info_label.text = "SELECT P AND STOP TO START ENGINE"

func _select_gear(value: String) -> void:
	if value == "D" and not car.engine_running:
		info_label.text = "PRESS START BEFORE SELECTING D"
		if gear_selector != null: gear_selector.set_selected_gear(car.selector)
		return
	if car.select_gear(value):
		if gear_click_player != null: gear_click_player.play()
		if gear_selector != null: gear_selector.set_selected_gear(value)
		if value == "D":
			onboarding.trigger("gear_select")
			if not mission_started and not mission_finished:
				mission_started = true
				mission_time_left = level_time_limit
				mission_route_index = 1
				mission_crash_penalty = 0
				info_label.text = "FOLLOW THE BLUE ROUTE"
	else:
		if gear_selector != null: gear_selector.set_selected_gear(car.selector)
		info_label.text = "STOP AND HOLD BRAKE TO SELECT P OR R"
		onboarding.trigger("brake_interlock")

func _build_reflection_probes(density: String) -> void:
	for probe in route_probes:
		if is_instance_valid(probe): probe.queue_free()
	route_probes.clear()
	var count := 0 if density == "Low" else (2 if density == "Medium" else 6)
	var positions: Array[Vector3] = [Vector3(0, 7, 0), Vector3(0, 7, 64), Vector3(64, 7, 0), Vector3(0, 7, -64), Vector3(-64, 7, 0), Vector3(0, 7, 112)]
	for i in range(count):
		var probe := ReflectionProbe.new()
		probe.name = "DistrictReflectionProbe_%02d" % i
		probe.position = positions[i]
		probe.size = Vector3(48, 26, 48)
		probe.update_mode = ReflectionProbe.UPDATE_ONCE
		probe.box_projection = true
		add_child(probe)
		route_probes.append(probe)

func _update_day_cycle(delta: float) -> void:
	if world_environment == null or sun_light == null: return
	day_phase = fposmod(day_phase + delta * 0.00012, 1.0)
	var solar_angle := day_phase * TAU - PI * 0.5
	var elevation := sin(solar_angle)
	var daylight := clampf((elevation + 0.12) / 0.72, 0.0, 1.0)
	var sky := world_environment.environment.sky.sky_material as ProceduralSkyMaterial
	if sky != null:
		sky.sky_top_color = Color(0.055, 0.16, 0.38).lerp(Color(0.16, 0.38, 0.62), daylight)
		sky.sky_horizon_color = Color(0.13, 0.16, 0.24).lerp(Color(0.72, 0.72, 0.68), daylight)
		sky.ground_bottom_color = Color(0.018, 0.025, 0.04).lerp(Color(0.18, 0.22, 0.18), daylight)
		sky.ground_horizon_color = Color(0.08, 0.10, 0.14).lerp(Color(0.57, 0.64, 0.60), daylight)
	var sun_direction := Vector3(cos(solar_angle), -maxf(elevation, -0.12), sin(solar_angle)).normalized()
	sun_light.look_at(sun_light.global_position + sun_direction, Vector3.UP)
	sun_light.light_energy = lerpf(0.035, 1.35, daylight)
	sun_light.light_color = Color(1.0, 0.56, 0.34).lerp(Color(1.0, 0.95, 0.86), daylight)
	world_environment.environment.ambient_light_energy = lerpf(0.12, 0.9, daylight)

func _cycle_camera() -> void:
	onboarding.trigger("camera")
	camera_view = (camera_view + 1) % 3

func _cycle_mode() -> void:
	_set_mode((mode + 1) % 3)

func _set_mode(next_mode: int) -> void:
	mode = next_mode
	mode_time = 60.0 if mode == DriveMode.PARKING else (120.0 if mode == DriveMode.RACE else 0.0)
	checkpoint_index = 0
	_reset_touch_controls()
	if car != null:
		if mode == DriveMode.RACE:
			car.reset_car(Vector3(-62.0, 0.55, 68.0), PI * 0.5)
		else:
			car.reset_car(Vector3(0.0, 0.55, 75.0), PI * 0.5)
	info_label.text = "CITY MARKET DISTRICT" if mode == DriveMode.FREE_DRIVE else ("Find the green parking bay" if mode == DriveMode.PARKING else "Drive through every checkpoint")
	timer_label.text = ""

func _finish_mode(message: String) -> void:
	mode = DriveMode.FREE_DRIVE
	mode_time = 0.0
	_reset_touch_controls()
	info_label.text = message
	timer_label.text = ""

func _reset_touch_controls() -> void:
	touch = {
		"left": false,
		"right": false,
		"accel": false,
		"brake": false,
		"handbrake": false
	}

func _change_car() -> void:
	var style: Color = Color(0.78, 0.12, 0.055) if car.get_meta("rally", false) else Color(0.05, 0.24, 0.78)
	car.set_meta("rally", not car.get_meta("rally", false))
	if car_visual == null:
		car_visual = _make_cc0_vehicle_model("suv", style, Vector3(4.9, 2.0, 1.9), true)
		car_visual.name = "PlayerVehicleVisual"
		car.add_child(car_visual)
	else:
		_set_cc0_vehicle_paint(car_visual, style)

func _place_traffic(vehicle: Node3D, distance: float) -> void:
	var side := int(distance / 144.0)
	var along := fposmod(distance, 144.0)
	var position := Vector3.ZERO
	var direction := Vector3.FORWARD
	match side:
		0:
			position = Vector3(-72.0 + along, 0.55, 68.0)
			direction = Vector3.RIGHT
		1:
			position = Vector3(68.0, 0.55, 72.0 - along)
			direction = Vector3.FORWARD
		2:
			position = Vector3(72.0 - along, 0.55, -68.0)
			direction = Vector3.LEFT
		_:
			position = Vector3(-68.0, 0.55, -72.0 + along)
			direction = Vector3.BACK
	var lane_offset := 2.5
	position += Vector3(-direction.z, 0.0, direction.x) * lane_offset
	vehicle.position = position
	vehicle.look_at(position + direction, Vector3.UP)

func _add_billboard_text(caption: String, at: Vector3, tint: Color, size: int) -> void:
	var label := Label3D.new()
	label.text = caption
	label.font_size = size
	label.outline_size = 8
	label.modulate = tint
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = at
	add_child(label)

func _add_child_box(parent: Node3D, size: Vector3, at: Vector3, tint: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.position = at
	instance.material_override = _material(tint)
	parent.add_child(instance)
	return instance

func _add_child_cylinder(parent: Node3D, top_radius: float, bottom_radius: float, height: float, at: Vector3, tint: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_radius
	mesh.bottom_radius = bottom_radius
	mesh.height = height
	instance.mesh = mesh
	instance.position = at
	instance.material_override = _material(tint)
	parent.add_child(instance)
	return instance

func _add_box(label: String, pos: Vector3, size: Vector3, tint: Color, solid: bool) -> Node3D:
	var root: Node3D = StaticBody3D.new() if solid else Node3D.new()
	root.name = _unique_child_name(self, label)
	root.position = pos
	_add_child_box(root, size, Vector3.ZERO, tint)
	if solid:
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		root.add_child(collision)
	add_child(root)
	return root

func _unique_child_name(parent: Node, base_name: String) -> String:
	var candidate := base_name
	var suffix := 2
	while parent.has_node(NodePath(candidate)):
		candidate = "%s %d" % [base_name, suffix]
		suffix += 1
	return candidate

func _material(tint: Color) -> StandardMaterial3D:
	var key := tint.to_html()
	if material_cache.has(key):
		return material_cache[key] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = 0.36
	material.metallic = 0.22
	material.clearcoat_enabled = true
	material.clearcoat = 0.72
	material.clearcoat_roughness = 0.12
	material_cache[key] = material
	return material

func _emissive_material(tint: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.emission_enabled = true
	material.emission = tint
	material.emission_energy_multiplier = 1.2
	return material
