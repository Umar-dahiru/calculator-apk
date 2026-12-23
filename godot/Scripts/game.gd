extends Node3D

const CarScript = preload("res://Scripts/car_controller.gd")
const ROAD := Color(0.105, 0.12, 0.14)
const GRASS := Color(0.20, 0.32, 0.22)

enum DriveMode { FREE_DRIVE, PARKING, RACE }
var car: CityDriveCar
var camera: Camera3D
var camera_view := 0
var mode := DriveMode.FREE_DRIVE
var mode_time := 0.0
var checkpoint_index := 0
var race_points: Array[Vector3] = []
var parking_target := Vector3(15, 0.15, 60)
var info_label: Label
var speed_label: Label
var rpm_label: Label
var gear_label: Label
var mode_label: Label
var timer_label: Label
var touch := {"left": false, "right": false, "accel": false, "brake": false, "handbrake": false}
var traffic: Array[Node3D] = []
var traffic_distance := [0.0, 68.0, 142.0, 214.0]

func _ready() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	_build_world()
	_build_player()
	_build_hud()
	_set_mode(DriveMode.FREE_DRIVE)

func _process(delta: float) -> void:
	if car == null:
		return
	_update_camera(delta)
	speed_label.text = "%03d KM/H" % roundi(car.speed_kmh)
	rpm_label.text = "RPM %04d" % roundi(car.rpm)
	gear_label.text = "R" if car.gear == -1 else str(car.gear)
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
				var d := car.global_position.distance_to(race_points[checkpoint_index])
				info_label.text = "CHECKPOINT %d/%d" % [checkpoint_index + 1, race_points.size()]
				if d < 9.0:
					checkpoint_index += 1
					if checkpoint_index >= race_points.size():
						_finish_mode("RACE FINISHED")
		if mode_time <= 0.0:
			_set_mode(DriveMode.FREE_DRIVE)
			info_label.text = "TIME UP - FREE DRIVE"
	for i in range(traffic.size()):
		traffic_distance[i] = fposmod(traffic_distance[i] + delta * (8.0 + i * 2.0), 576.0)
		_place_traffic(traffic[i], traffic_distance[i])

func _physics_process(_delta: float) -> void:
	if car == null:
		return
	var keyboard_steer := Input.get_axis("ui_left", "ui_right")
	car.steer = keyboard_steer
	if touch.left:
		car.steer = -1.0
	elif touch.right:
		car.steer = 1.0
	car.throttle = touch.accel or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
	car.brake = touch.brake or Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
	car.handbrake = touch.handbrake or Input.is_key_pressed(KEY_SPACE)

func _build_world() -> void:
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.68, 0.73, 0.80)
	environment.ambient_light_energy = 0.8
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = environment
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.light_energy = 1.15
	add_child(sun)
	_add_box("Ground", Vector3(0, -0.4, 0), Vector3(250, 0.5, 250), GRASS, true)
	_add_box("North Road", Vector3(0, -0.02, 72), Vector3(150, 0.18, 15), ROAD, true)
	_add_box("South Road", Vector3(0, -0.02, -72), Vector3(150, 0.18, 15), ROAD, true)
	_add_box("East Road", Vector3(72, -0.02, 0), Vector3(15, 0.18, 150), ROAD, true)
	_add_box("West Road", Vector3(-72, -0.02, 0), Vector3(15, 0.18, 150), ROAD, true)
	for i in range(-6, 7):
		_add_box("Lane marking", Vector3(i * 11, 0.09, 72), Vector3(4, 0.025, 0.22), Color.WHITE, false)
		_add_box("Lane marking", Vector3(i * 11, 0.09, -72), Vector3(4, 0.025, 0.22), Color.WHITE, false)
		_add_box("Lane marking", Vector3(72, 0.09, i * 11), Vector3(0.22, 0.025, 4), Color.WHITE, false)
		_add_box("Lane marking", Vector3(-72, 0.09, i * 11), Vector3(0.22, 0.025, 4), Color.WHITE, false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261223
	for x in range(-5, 6):
		for z in range(-5, 6):
			var p := Vector3(x * 22.0, 0, z * 22.0)
			if absf(p.x) > 83 or absf(p.z) > 83:
				continue
			if absf(absf(p.x) - 72.0) < 17 or absf(absf(p.z) - 72.0) < 17:
				continue
			var h := rng.randf_range(7.0, 23.0)
			var tint := Color(rng.randf_range(0.28, 0.55), rng.randf_range(0.32, 0.55), rng.randf_range(0.38, 0.62))
			_add_box("City building", p + Vector3(0, h * 0.5, 0), Vector3(rng.randf_range(9, 14), h, rng.randf_range(9, 14)), tint, true)
			_add_tree(p + Vector3(rng.randf_range(-7, 7), 0, rng.randf_range(-7, 7)))
	_add_box("Parking bay", parking_target, Vector3(6, 0.12, 9), Color(0.08, 0.72, 0.32), false)
	race_points = [Vector3(55, 0, 72), Vector3(72, 0, -55), Vector3(-55, 0, -72), Vector3(-72, 0, 55)]
	for point in race_points:
		_add_box("Race marker", point + Vector3(0, 1.2, 0), Vector3(3, 2.4, 0.35), Color(1.0, 0.62, 0.06), false)
	for i in range(4):
		var traffic_car := _make_vehicle_mesh(Color(0.72, 0.16 + i * 0.06, 0.12))
		traffic_car.position = Vector3(-45 + i * 30, 0.55, 72)
		add_child(traffic_car)
		traffic.append(traffic_car)

func _build_player() -> void:
	car = CarScript.new()
	car.name = "PlayerCar"
	car.position = Vector3(0, 0.9, 62)
	car.rotation.y = PI * 0.5
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.8, 1.1, 4.1)
	shape.shape = box
	shape.position.y = 0.25
	car.add_child(shape)
	var visual := _make_vehicle_mesh(Color(0.06, 0.28, 0.78))
	car.add_child(visual)
	add_child(car)
	camera = Camera3D.new()
	camera.current = true
	camera.fov = 68
	add_child(camera)
	_update_camera(1.0)

func _make_vehicle_mesh(paint: Color) -> Node3D:
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1.8, 0.55, 4.0)
	body.mesh = mesh
	body.position.y = 0.25
	body.material_override = _material(paint)
	root.add_child(body)
	var cabin := MeshInstance3D.new()
	var cabin_mesh := BoxMesh.new()
	cabin_mesh.size = Vector3(1.48, 0.68, 1.95)
	cabin.mesh = cabin_mesh
	cabin.position = Vector3(0, 0.82, -0.28)
	cabin.material_override = _material(Color(0.06, 0.12, 0.17))
	root.add_child(cabin)
	for x in [-0.92, 0.92]:
		for z in [-1.28, 1.28]:
			var wheel := MeshInstance3D.new()
			var cylinder := CylinderMesh.new()
			cylinder.top_radius = 0.36
			cylinder.bottom_radius = 0.36
			cylinder.height = 0.22
			wheel.mesh = cylinder
			wheel.rotation.z = PI * 0.5
			wheel.position = Vector3(x, -0.12, z)
			wheel.material_override = _material(Color(0.035, 0.04, 0.045))
			root.add_child(wheel)
	return root

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := Control.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(panel)
	mode_label = _label(panel, "FREE DRIVE", 0.43, 0.015, 0.18, 0.06, 24)
	speed_label = _label(panel, "000 KM/H", 0.39, 0.08, 0.22, 0.08, 34)
	rpm_label = _label(panel, "RPM 0850", 0.42, 0.16, 0.16, 0.05, 18)
	gear_label = _label(panel, "1", 0.88, 0.08, 0.08, 0.12, 38)
	timer_label = _label(panel, "", 0.42, 0.22, 0.16, 0.05, 18)
	info_label = _label(panel, "Explore the city", 0.34, 0.28, 0.32, 0.06, 18)
	_add_hold_button(panel, "◀", "left", 0.04, 0.73, 0.11, 0.22)
	_add_hold_button(panel, "▶", "right", 0.17, 0.73, 0.11, 0.22)
	_add_hold_button(panel, "ACCEL", "accel", 0.86, 0.70, 0.12, 0.25)
	_add_hold_button(panel, "BRAKE / REV", "brake", 0.72, 0.79, 0.13, 0.16)
	_add_hold_button(panel, "HANDBRAKE", "handbrake", 0.58, 0.82, 0.13, 0.13)
	_add_action_button(panel, "CAM", 0.89, 0.43, 0.08, 0.09, _cycle_camera)
	_add_action_button(panel, "MODE", 0.04, 0.43, 0.09, 0.09, _cycle_mode)
	_add_action_button(panel, "CAR", 0.15, 0.43, 0.08, 0.09, _change_car)
	_add_action_button(panel, "AUTO", 0.25, 0.43, 0.08, 0.09, func(): car.toggle_transmission())
	_add_action_button(panel, "GEAR +", 0.35, 0.43, 0.09, 0.09, func(): car.shift_gear())

func _label(parent: Control, text: String, ax: float, ay: float, aw: float, ah: float, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_shadow_color", Color.BLACK)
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
	button.modulate = Color(0.88, 0.94, 1.0, 0.88)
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
	button.add_theme_font_size_override("font_size", 17)
	button.pressed.connect(callback)
	parent.add_child(button)

func _update_camera(delta: float) -> void:
	if camera == null or car == null:
		return
	var offsets := [Vector3(0, 5.2, 9.4), Vector3(0, 1.5, -1.0), Vector3(0, 1.15, -0.18)]
	var desired: Vector3 = car.global_position + car.global_basis * offsets[camera_view]
	camera.global_position = camera.global_position.lerp(desired, clampf(delta * 5.0, 0.0, 1.0))
	var look_distance := 18.0 if camera_view == 1 else (22.0 if camera_view == 2 else 5.0)
	camera.look_at(car.global_position - car.global_basis.z * look_distance + Vector3(0, 1.0, 0), Vector3.UP)

func _cycle_camera() -> void:
	camera_view = (camera_view + 1) % 3

func _cycle_mode() -> void:
	_set_mode((mode + 1) % 3)

func _set_mode(next_mode: int) -> void:
	mode = next_mode
	mode_time = 60.0 if mode == DriveMode.PARKING else (120.0 if mode == DriveMode.RACE else 0.0)
	checkpoint_index = 0
	touch = {"left": false, "right": false, "accel": false, "brake": false, "handbrake": false}
	if car:
		if mode == DriveMode.RACE:
			car.reset_car(Vector3(-62, 0.9, 72), PI * 0.5)
		else:
			car.reset_car(Vector3(0, 0.9, 62), PI * 0.5)
	info_label.text = "Explore the city" if mode == DriveMode.FREE_DRIVE else ("Find the green parking bay" if mode == DriveMode.PARKING else "Drive through all checkpoints")

func _finish_mode(message: String) -> void:
	mode = DriveMode.FREE_DRIVE
	mode_time = 0.0
	touch = {"left": false, "right": false, "accel": false, "brake": false, "handbrake": false}
	info_label.text = message

func _change_car() -> void:
	for child in car.get_children():
		if child is MeshInstance3D:
			child.queue_free()
	var style := Color(0.78, 0.14, 0.06) if car.get_meta("rally", false) else Color(0.06, 0.28, 0.78)
	car.set_meta("rally", not car.get_meta("rally", false))
	car.add_child(_make_vehicle_mesh(style))

func _place_traffic(vehicle: Node3D, distance: float) -> void:
	var side := int(distance / 144.0)
	var t := fposmod(distance, 144.0)
	var p := Vector3.ZERO
	var direction := Vector3.FORWARD
	match side:
		0:
			p = Vector3(-72 + t, 0.55, 72)
			direction = Vector3.RIGHT
		1:
			p = Vector3(72, 0.55, 72 - t)
			direction = Vector3.BACK
		2:
			p = Vector3(72 - t, 0.55, -72)
			direction = Vector3.LEFT
		_:
			p = Vector3(-72, 0.55, -72 + t)
			direction = Vector3.FORWARD
	vehicle.position = p
	vehicle.look_at(p + direction, Vector3.UP)

func _add_tree(p: Vector3) -> void:
	_add_box("Tree trunk", p + Vector3(0, 1.1, 0), Vector3(0.35, 2.2, 0.35), Color(0.25, 0.13, 0.06), false)
	var crown := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.3
	sphere.height = 2.6
	crown.mesh = sphere
	crown.position = p + Vector3(0, 2.8, 0)
	crown.material_override = _material(Color(0.12, 0.34, 0.16))
	add_child(crown)

func _add_box(label: String, pos: Vector3, size: Vector3, color: Color, solid: bool) -> Node3D:
	var root: Node3D = StaticBody3D.new() if solid else Node3D.new()
	root.name = label
	root.position = pos
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	visual.material_override = _material(color)
	root.add_child(visual)
	if solid:
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		root.add_child(collision)
	add_child(root)
	return root

func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.86
	return material
