extends SceneTree

func _initialize() -> void:
	call_deferred("_run_mission_smoke")

func _check(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error("CITY DRIVE SMOKE FAILED: " + message)
	quit(1)
	return false

func _count_named_nodes(root_node: Node, name_prefix: String, type_name: String) -> int:
	var count := 0
	for candidate in root_node.get_children():
		if candidate.is_class(type_name) and str(candidate.name).begins_with(name_prefix):
			count += 1
		count += _count_named_nodes(candidate, name_prefix, type_name)
	return count

func _run_mission_smoke() -> void:
	var packed_scene := load("res://Main.tscn") as PackedScene
	if not _check(packed_scene != null, "Main scene failed to load"):
		return
	var game: Node = packed_scene.instantiate()
	print("[SMOKE] adding main game scene")
	root.add_child(game)
	print("[SMOKE] main game scene ready; waiting for driving state")
	var wait_started_msec := Time.get_ticks_msec()
	while not bool(game.get("session_ready")) and Time.get_ticks_msec() - wait_started_msec < 10000:
		await process_frame
	print("[SMOKE] driving state reached=", bool(game.get("session_ready")), " elapsed_ms=", Time.get_ticks_msec() - wait_started_msec)
	if not _check(bool(game.get("session_ready")), "Loading flow did not enter driving state within 10 seconds"):
		return
	await process_frame

	var car := game.get("car") as RigidBody3D
	if not _check(car != null, "Player car was not created"):
		return
	if not _check(not bool(car.get("engine_running")), "Engine must start off"):
		return
	if not _check(str(car.get("selector")) == "P", "Vehicle must start in Park"):
		return
	var steering_wheel_input: Control = game.get("steering_wheel")
	var wheel_press := InputEventScreenTouch.new()
	wheel_press.pressed = true
	wheel_press.position = Vector2(80, 80)
	steering_wheel_input.call("_gui_input", wheel_press)
	var wheel_drag := InputEventScreenDrag.new()
	wheel_drag.position = Vector2(5000, 80)
	steering_wheel_input.call("_gui_input", wheel_drag)
	if not _check(is_equal_approx(float(steering_wheel_input.get("wheel_angle")), PI), "Steering wheel should clamp at 180 degrees"):
		return
	var wheel_release := InputEventScreenTouch.new()
	wheel_release.pressed = false
	wheel_release.position = Vector2(5000, 80)
	steering_wheel_input.call("_gui_input", wheel_release)
	steering_wheel_input.call("_process", 0.1)
	if not _check(float(steering_wheel_input.get("wheel_angle")) < PI, "Steering wheel should begin returning to centre"):
		return
	steering_wheel_input.call("_process", 2.0)
	if not _check(absf(float(steering_wheel_input.get("wheel_angle"))) < 0.001, "Steering wheel should spring back to centre"):
		return
	var music_player: AudioStreamPlayer = game.get("music_player")
	if not _check(music_player.playing, "Original city music should start after loading"):
		return
	var player_visual: Node3D = game.get("car_visual")
	if not _check(is_equal_approx(float(player_visual.get_meta("length_m")), 4.9) and is_equal_approx(float(player_visual.get_meta("width_m")), 2.0) and is_equal_approx(float(player_visual.get_meta("height_m")), 1.9), "Player SUV should be approximately 4.9 x 2.0 x 1.9 metres"):
		return
	var body_mesh: MeshInstance3D = player_visual.find_child("body", true, false) as MeshInstance3D
	if not _check(body_mesh != null and body_mesh.mesh != null and body_mesh.mesh.get_surface_count() >= 6, "Player SUV must load the detailed CC0 glTF body with separate glass, lights and paint surfaces"):
		return
	var paint_material := body_mesh.get_surface_override_material(1) as StandardMaterial3D
	if not _check(paint_material != null and paint_material.metallic > 0.3 and paint_material.clearcoat > 0.5, "Player SUV should use glossy metallic paint on its imported body"):
		return
	var vehicle_reflection_probe: ReflectionProbe = game.get("moving_vehicle_probe")
	if not _check(vehicle_reflection_probe != null, "Glossy vehicle paint should have a reflection probe"):
		return
	var wheel_nodes: Array[Node] = []
	for scene_node in player_visual.find_children("*", "Node3D", true, false):
		var wheel_name := str(scene_node.name)
		if wheel_name.begins_with("wheel_front") or wheel_name in ["wheel_backLeft", "wheel_backRight"]:
			wheel_nodes.append(scene_node)
	if not _check(wheel_nodes.size() == 4, "CC0 SUV model should contain four independently animated road wheels"):
		return
	var front_wheel: Node3D
	for wheel_node in wheel_nodes:
		if str(wheel_node.name).begins_with("wheel_front"):
			front_wheel = wheel_node
			break
	if not _check(front_wheel != null, "Imported SUV should contain front wheel pivots"):
		return
	var world_environment: WorldEnvironment = game.get("world_environment")
	if not _check(world_environment != null and world_environment.environment.sky != null, "City should render a sky environment"):
		return
	car.set("steer", 0.5)
	car.set("speed_kmh", 72.0)
	car.linear_velocity = Vector3(0.0, -2.0, -20.0)
	game.call("_process", 0.016)
	if not _check(absf(front_wheel.rotation.y) > 0.1 and absf(front_wheel.rotation.x) > 0.01, "Imported front wheels should steer and tyres should spin"):
		return
	if not _check(absf(player_visual.rotation.z) > 0.0001 and absf(player_visual.rotation.x) > 0.0001, "Player vehicle body should respond to steering and load"):
		return
	car.set("steer", 0.0)
	car.linear_velocity = Vector3.ZERO
	player_visual.rotation = Vector3.ZERO
	for wheel_node in wheel_nodes:
		wheel_node.rotation = Vector3.ZERO
	var pedestrian_agents: Array = game.get("pedestrians")
	if not _check(pedestrian_agents.size() > 0 and pedestrian_agents[0].get("human_skeleton") is Skeleton3D, "Pedestrians should use the rigged CC0 human model"):
		return
	game.call("_add_crash_scratches", 3)
	var visible_scratches: Array = game.get("crash_scratches")
	if not _check(visible_scratches.size() == 3, "Crashes should create visible body scratch marks"):
		return
	for cockpit_part in ["LeatherSeatCushion", "LeatherSeatBack", "SeatHeadrest", "RearSeatCushion", "RearSeatBack", "SeatBelt", "Dashboard", "CenterScreen", "ACKnobLeft", "ACKnobRight", "AirVentLeft", "AirVentRight", "GearConsole", "GearKnob", "HandbrakeLever", "DoorPanel", "CabinPillar", "SunVisor", "RearViewMirror", "DriverHead", "DriverTorso", "DriverHand"]:
		if not _check(player_visual.find_child(cockpit_part, true, false) != null, "Cockpit missing component: " + cockpit_part):
			return
	var onboarding: Node = game.get("onboarding")
	onboarding.call("replay_tutorial")
	var note_count_label: Label = onboarding.get("count_label")
	var seen_notes: Dictionary = onboarding.get("seen")
	for expected_note in range(1, 6):
		if not _check(bool(onboarding.get("active")), "Replay tutorial should show each note"):
			return
		if not _check(note_count_label.text.contains("%d / 5" % expected_note), "Tutorial notes should appear once in order"):
			return
		if not _check(seen_notes.size() == expected_note, "Each tutorial note should be marked seen once"):
			return
		onboarding.call("_dismiss")
	var pending_notes: Array = onboarding.get("pending")
	if not _check(not bool(onboarding.get("active")) and pending_notes.is_empty() and seen_notes.size() == 5, "Tutorial should finish after exactly five notes"):
		return
	if not _check(int(game.get("current_level")) == 1, "Level 1 must be the first mission"):
		return

	var traffic: Array = game.get("traffic")
	var mirrors: Array = game.get("mirror_viewports")
	var settings_tabs: Dictionary = game.get("settings_tab_buttons")
	if not _check(traffic.size() == 8, "Expected five sedans, SUV, pickup and bus"):
		return
	var expected_classes := ["family", "luxury", "electric", "premium", "sport", "suv", "pickup", "bus"]
	var expected_specs := [Vector4(4.91, 1.84, 1.45, 232), Vector4(4.76, 1.82, 1.44, 255), Vector4(4.72, 1.85, 1.44, 271), Vector4(4.83, 1.86, 1.45, 268), Vector4(4.72, 1.83, 1.44, 255)]
	var unique_paints: Dictionary = {}
	var unique_rims: Dictionary = {}
	var unique_headlamps: Dictionary = {}
	for vehicle_index in range(traffic.size()):
		var vehicle: Node3D = traffic[vehicle_index]
		if not _check(str(vehicle.get_meta("vehicle_class")) == expected_classes[vehicle_index], "Traffic vehicle class order mismatch"):
			return
		if vehicle_index < expected_specs.size():
			var spec: Vector4 = expected_specs[vehicle_index]
			if not _check(is_equal_approx(float(vehicle.get_meta("length_m")), spec.x) and is_equal_approx(float(vehicle.get_meta("width_m")), spec.y) and is_equal_approx(float(vehicle.get_meta("height_m")), spec.z) and int(vehicle.get_meta("horsepower")) == int(spec.w), "Sedan dimensions or horsepower mismatch"):
				return
		unique_paints[str(vehicle.get_meta("paint_color"))] = true
		unique_rims[str(vehicle.get_meta("rim_color"))] = true
		unique_headlamps[str(vehicle.get_meta("headlamp_dimensions"))] = true
	if not _check(unique_paints.size() >= 7 and unique_rims.size() >= 4 and unique_headlamps.size() >= 5, "Traffic vehicles should have distinct paint, rims and lamps"):
		return
	var electric_sedan: Node3D = traffic[2]
	if not _check(electric_sedan.find_child("FrontGrille", true, false) == null and electric_sedan.find_child("SmoothElectricFrontPanel", true, false) != null and electric_sedan.find_child("GlassRoof", true, false) != null and electric_sedan.find_children("ExhaustTip*", "MeshInstance3D", true, false).is_empty(), "Electric sedan should have a grille-free nose, glass roof and no exhaust"):
		return
	var invented_names := ["Nexa Tour", "Velora S", "Voltline E", "Aero GT", "Kestrel Sport", "Maroq X", "Doka Trail", "Metroline 8"]
	for vehicle_index in range(traffic.size()):
		if not _check(traffic[vehicle_index].name == invented_names[vehicle_index], "Traffic vehicles should use invented names without real brands"):
			return
	var traffic_distances: Array = game.get("traffic_distance")
	var traffic_brake_pairs: Array = game.get("traffic_brake_lamps")
	for index in range(traffic_distances.size()):
		traffic_distances[index] = 0.0
	traffic_distances[0] = 216.0
	game.set("traffic_light_phase", 0.0)
	game.call("_process", 0.016)
	if not _check(is_equal_approx(float(traffic_distances[0]), 216.0), "Traffic should stop at a red light"):
		return
	if not _check(traffic[0].position.x > 70.0 and traffic[0].position.x < 71.0, "Traffic should keep its lane through the intersection"):
		return
	var first_traffic_brakes: Array = traffic_brake_pairs[0]
	if not _check(first_traffic_brakes[0].visible, "Traffic brake lamps should glow while stopped"):
		return
	game.set("traffic_light_phase", 9.0)
	game.call("_process", 0.016)
	if not _check(float(traffic_distances[0]) > 216.0 and float(traffic_distances[0]) < 216.1, "Traffic should creep through amber"):
		return
	game.set("traffic_light_phase", 11.0)
	game.call("_process", 0.016)
	if not _check(float(traffic_distances[0]) > 216.1 and not first_traffic_brakes[0].visible, "Traffic should proceed on green and release brake lamps"):
		return
	traffic_distances[0] = 2.0
	game.set("session_elapsed", 0.0)
	game.call("_update_vehicle_indicators")
	var traffic_front_indicator: MeshInstance3D = traffic[0].get_node_or_null("IndicatorFrontLeft") as MeshInstance3D
	if not _check(traffic_front_indicator != null, "Imported traffic model should include a front-left indicator node"):
		return
	if not _check(traffic_front_indicator.visible, "Traffic should blink its indicator at a turn"):
		return
	traffic_distances[0] = 100.0
	traffic_distances[1] = 100.5
	game.call("_place_traffic", traffic[0], 100.0)
	game.call("_place_traffic", traffic[1], 100.5)
	game.set("traffic_light_phase", 11.0)
	game.call("_process", 0.016)
	if not _check(float(traffic_distances[0]) - 100.0 < 0.06 and float(traffic_distances[1]) - 100.5 < 0.06, "Traffic should slow to avoid another vehicle"):
		return
	traffic_distances[0] = 100.0
	game.call("_place_traffic", traffic[0], 100.0)
	var crossing_test_person: Node3D = pedestrian_agents[0]["node"] if pedestrian_agents.size() > 0 else null
	var original_pedestrian_position := crossing_test_person.global_position if crossing_test_person != null else Vector3.ZERO
	if crossing_test_person != null:
		crossing_test_person.global_position = traffic[0].global_position
	game.call("_process", 0.016)
	if not _check(float(traffic_distances[0]) == 100.0, "Traffic should stop to avoid a pedestrian"):
		return
	if crossing_test_person != null:
		crossing_test_person.global_position = original_pedestrian_position
	for index in range(traffic_distances.size()):
		traffic_distances[index] = float(index) * 72.0
	game.set("traffic_light_phase", 0.0)
	var pedestrians: Array = game.get("pedestrians")
	if not _check(pedestrians.size() == 22, "City should include 22 pedestrian agents"):
		return
	var pedestrian_styles: Dictionary = {}
	var pedestrian_behaviours: Dictionary = {}
	var pedestrian_genders: Dictionary = {}
	var pedestrian_skin_tones: Dictionary = {}
	var pedestrian_clothes: Dictionary = {}
	var crossing_people := 0
	for pedestrian in pedestrians:
		var person: Node3D = pedestrian.get("node")
		var style_name := str(person.get_meta("style"))
		pedestrian_styles[style_name] = true
		pedestrian_genders[str(person.get_meta("gender"))] = true
		pedestrian_behaviours[str(pedestrian.get("behaviour", ""))] = true
		pedestrian_skin_tones[str(person.get_meta("skin_tone"))] = true
		pedestrian_clothes[str(person.get_meta("clothing_color"))] = true
		if absf(person.position.z) < 0.01: crossing_people += 1
		var human_skeleton: Skeleton3D = pedestrian.get("human_skeleton") as Skeleton3D
		var pedestrian_mesh_parts := person.find_children("*", "MeshInstance3D", true, false)
		var pedestrian_body := person.find_child("SuperHero_Male", true, false) as MeshInstance3D
		var pedestrian_eyes := person.find_child("Eyes", true, false) as MeshInstance3D
		var pedestrian_brows := person.find_child("Eyebrows", true, false) as MeshInstance3D
		var rig_has_limbs_and_hands := human_skeleton != null and human_skeleton.find_bone("upperarm_l") >= 0 and human_skeleton.find_bone("upperarm_r") >= 0 and human_skeleton.find_bone("hand_l") >= 0 and human_skeleton.find_bone("hand_r") >= 0 and human_skeleton.find_bone("thigh_l") >= 0 and human_skeleton.find_bone("thigh_r") >= 0
		if not _check(pedestrian_mesh_parts.size() >= 3 and pedestrian_body != null and pedestrian_eyes != null and pedestrian_brows != null and rig_has_limbs_and_hands, "CC0 pedestrians should include a skinned body, facial details, articulated limbs and hands"):
			return
	if not _check(pedestrian_styles.has("native") and pedestrian_styles.has("hijab") and pedestrian_styles.has("child") and pedestrian_styles.has("vendor"), "Pedestrians should include native wear, hijab, children and vendors"):
		return
	if not _check(pedestrian_skin_tones.size() >= 6 and pedestrian_clothes.size() >= 5, "Pedestrians should use varied skin tones and clothing colours"):
		return
	if not _check(pedestrian_genders.has("man") and pedestrian_genders.has("woman") and pedestrian_genders.has("child"), "City should include men, women and children"):
		return
	if not _check(crossing_people == 3 and game.find_child("Market goods stall", true, false) != null, "People should cross at zebra crossings and sell goods"):
		return
	for landmark_name in ["Nexa Bank", "City School", "Central Mosque", "Community Church", "Unity Filling Station", "Central Car Park", "Market Residence 1"]:
		var landmark := game.find_child(landmark_name, true, false)
		if not _check(landmark != null, "Missing civic or residential landmark: " + landmark_name):
			return
		if not _check(landmark.find_child("Roof", false, false) != null, "Landmark should have a roof: " + landmark_name):
			return
		if not _check(landmark.find_child("FacadeWall", false, false) != null and landmark.find_children("Window*", "MeshInstance3D", true, false).size() >= 2, "Landmark should have a facade and windows: " + landmark_name):
			return
		var facade_wall: MeshInstance3D = landmark.find_child("FacadeWall", false, false)
		var facade_material := facade_wall.material_override as ShaderMaterial
		if not _check(facade_material != null and facade_material.shader != null, "Landmark facade should use procedural wall texture: " + landmark_name):
			return
		if not _check(landmark.find_child("EntranceDoor", true, false) != null and landmark.find_child("Balcony", true, false) != null and landmark.find_child("Signboard", true, false) != null, "Landmark should have a door, balcony and signboard: " + landmark_name):
			return
	if not _check(game.find_child("Shop -  CITY MARKET ", true, false) != null, "Market shops should be present"):
		return
	var east_west_roads := _count_named_nodes(game, "East west asphalt", "StaticBody3D")
	var north_south_roads := _count_named_nodes(game, "North south asphalt", "StaticBody3D")
	if not _check(east_west_roads == 3 and north_south_roads == 3, "City should have asphalt roads in both directions (east-west=%d, north-south=%d)" % [east_west_roads, north_south_roads]):
		return
	if not _check(_count_named_nodes(game, "Broken lane marker", "Node3D") >= 100, "Roads should include broken lane markings"):
		return
	if not _check(_count_named_nodes(game, "Zebra crossing horizontal", "Node3D") == 33 and _count_named_nodes(game, "Zebra crossing vertical", "Node3D") == 33, "Intersections should include zebra crossings"):
		return
	if not _check(_count_named_nodes(game, "Road drain grate", "Node3D") == 8, "Roadside drains should be present"):
		return
	if not _check(_count_named_nodes(game, "TrafficSignal", "Node3D") == 4 and _count_named_nodes(game, "RoadSign - STOP", "Node3D") == 2, "Traffic signals and road signs should be present"):
		return
	if not _check(_count_named_nodes(game, "StreetLamp", "Node3D") == 16 and _count_named_nodes(game, "StreetTree", "Node3D") == 20, "City should include street lamps and trees"):
		return
	if not _check(_count_named_nodes(game, "Parked roadside vehicle", "Node3D") == 4 and _count_named_nodes(game, "Market stall - ", "Node3D") == 6, "City should include parked cars and market stalls"):
		return
	if not _check(pedestrian_behaviours.has("walk") and pedestrian_behaviours.has("wait") and pedestrian_behaviours.has("talk") and pedestrian_behaviours.has("sell") and pedestrian_behaviours.has("cross"), "Pedestrians should walk, wait, talk, sell and cross"):
		return
	var visible_traffic := 0
	for vehicle in traffic:
		if vehicle.visible: visible_traffic += 1
	if not _check(visible_traffic == 2, "Low traffic setting should show two vehicles"):
		return
	var main_camera: Camera3D = game.get("camera")
	if not _check(_count_named_nodes(game, "Parked roadside vehicle", "Node3D") == 4, "Parked vehicles should remain instantiated throughout the drive"):
		return
	for visual in game.find_children("*", "GeometryInstance3D", true, false):
		if not _check((visual as GeometryInstance3D).visibility_range_end == 0.0, "City geometry must not have a hard visibility cutoff"):
			return
	if not _check(is_equal_approx(main_camera.far, 320.0), "City view distance should not cull objects while driving"):
		return
	if not _check(mirrors.size() == 3, "Expected three live mirrors"):
		return
	if not _check(settings_tabs.size() == 4, "Expected four settings tabs"):
		return
	game.call("_set_setting", "gearbox", "Manual")
	if not _check(bool(game.get("manual_up_button").visible) and bool(game.get("manual_down_button").visible), "Manual gearbox should show shift paddles"):
		return
	game.call("_set_setting", "gearbox", "Auto")
	if not _check(is_equal_approx(float(game.get("mission_time_left")), 180.0), "Level 1 timer should be three minutes"):
		return
	if not _check(game.get("mission_route_instance") != null, "Level 1 route line should exist"):
		return
	var minimap: Node = game.get("minimap")
	var minimap_route: PackedVector2Array = minimap.get("route_points")
	if not _check(minimap_route.size() == 4, "Mini-map should contain Level 1 route points"):
		return

	var mirror_viewports: Array = game.get("mirror_viewports")
	if not _check(mirror_viewports.size() == 3, "Player should have left, centre and right mirror viewports available"):
		return
	var mirror_controls: Array = game.get("mirror_controls")
	var mirror_frames: Array = game.get("mirror_frames")
	var mirror_toggle_buttons: Array = game.get("mirror_toggle_buttons")
	for mirror_index in range(mirror_viewports.size()):
		if not _check(mirror_viewports[mirror_index].size.x <= 320 and mirror_viewports[mirror_index].size.y <= 180 and mirror_viewports[mirror_index].render_target_update_mode == SubViewport.UPDATE_DISABLED and not mirror_controls[mirror_index].visible and not mirror_frames[mirror_index].visible and mirror_toggle_buttons[mirror_index].visible and mirror_toggle_buttons[mirror_index].text == "M", "Mirrors should start hidden, stop rendering and keep their M toggle visible"):
			return
	game.call("_toggle_mirror", 0)
	if not _check(mirror_controls[0].visible and mirror_frames[0].visible and mirror_viewports[0].render_target_update_mode == SubViewport.UPDATE_ALWAYS, "Mirror tap should enable and show its rear-view panel"):
		return
	game.call("_toggle_mirror", 0)
	if not _check(not mirror_controls[0].visible and not mirror_frames[0].visible and mirror_viewports[0].render_target_update_mode == SubViewport.UPDATE_DISABLED, "Second mirror tap should hide and stop its rear-view feed"):
		return
	game.call("_cycle_camera")
	if not _check(int(game.get("camera_view")) == 1, "Camera button should switch to cockpit view"):
		return
	var cockpit_camera: Camera3D = game.get("camera")
	for camera_frame in range(20): game.call("_process", 0.1)
	var cockpit_forward := -cockpit_camera.global_basis.z
	var vehicle_forward := -car.global_basis.z
	if not _check(cockpit_camera.global_position.distance_to(car.global_position) < 3.0 and cockpit_forward.dot(vehicle_forward) > 0.95, "Cockpit camera should sit inside the cabin and look clearly forward"):
		return
	game.call("_cycle_camera")
	if not _check(int(game.get("camera_view")) == 2, "Camera button should switch to top view"):
		return
	game.call("_cycle_camera")
	if not _check(int(game.get("camera_view")) == 0, "Camera button should return to chase view"):
		return
	game.call("_set_indicator", -1)
	if not _check(int(game.get("indicator_direction")) == -1, "Left indicator should activate"):
		return
	var indicator_click_player: AudioStreamPlayer = game.get("indicator_click_player")
	if not _check(indicator_click_player.playing, "Indicator should click when activated"):
		return
	game.set("session_elapsed", 0.0)
	game.call("_update_vehicle_indicators")
	var player_left_indicator: MeshInstance3D = player_visual.find_child("IndicatorFrontLeft", true, false)
	var player_right_indicator: MeshInstance3D = player_visual.find_child("IndicatorFrontRight", true, false)
	if not _check(player_left_indicator.visible and not player_right_indicator.visible, "Left indicator should blink on the left side only"):
		return
	game.call("_set_indicator", -1)
	if not _check(int(game.get("indicator_direction")) == 0, "Second indicator tap should deactivate it"):
		return

	var hud_steering_wheel: Control = game.get("steering_wheel")
	if not _check(hud_steering_wheel.position.y >= 320.0 and hud_steering_wheel.position.y + hud_steering_wheel.size.y <= 480.0, "Steering wheel should sit below indicators without leaving the screen"):
		return
	var speedometer_dial: Control = game.get("speedometer")
	if not _check(speedometer_dial.position.x >= 420.0 and speedometer_dial.position.x <= 440.0 and speedometer_dial.position.y <= 40.0 and speedometer_dial.size.x <= 110.0 and speedometer_dial.size.y <= 64.0 and is_zero_approx(speedometer_dial.rotation), "Speedometer should be small, upright and centred near the top"):
		return
	var engine_button: Button = game.get("engine_start_button")
	if not _check(engine_button != null and engine_button.text == "ENGINE" and engine_button.size.x >= 120.0 and engine_button.visible, "Engine control should be a clearly labelled button"):
		return
	var screen_location_label: Label = game.get("info_label")
	if not _check(screen_location_label.position.x >= 0.0 and screen_location_label.position.y >= 0.0 and screen_location_label.position.x + screen_location_label.size.x <= 960.0 and screen_location_label.position.y + screen_location_label.size.y <= 480.0, "Location label should remain inside the 960x480 screen"):
		return
	var pause_overlay: Control = game.get("pause_overlay")
	game.call("_toggle_pause")
	if not _check(pause_overlay.visible and paused, "Pause overlay should cover the HUD"):
		return
	var quit_button: Button
	for candidate in pause_overlay.find_children("*", "Button", true, false):
		var candidate_button := candidate as Button
		if candidate_button != null and candidate_button.text == "QUIT": quit_button = candidate_button
	if not _check(quit_button != null and quit_button.get_signal_connection_list("pressed").size() > 0, "Quit button should be present and connected"):
		return
	game.call("_toggle_pause")
	if not _check(not pause_overlay.visible and not paused, "Resume should unpause the game"):
		return

	var viewport: Viewport = game.get_viewport()
	var default_graphics: Dictionary = game.get("settings_values")
	if not _check(str(default_graphics.get("graphics", "")) == "Medium" and viewport.msaa_3d == Viewport.MSAA_2X and is_equal_approx(viewport.scaling_3d_scale, 1.0), "Default graphics should use native resolution and 2x MSAA"):
		return
	game.call("_set_setting", "graphics", "High")
	if not _check(viewport.msaa_3d == Viewport.MSAA_2X, "High graphics should retain 2x MSAA"):
		return
	game.call("_set_setting", "graphics", "Low")
	if not _check(viewport.msaa_3d == Viewport.MSAA_DISABLED, "Low graphics should disable MSAA"):
		return
	var sun: DirectionalLight3D = game.get("sun_light")
	game.call("_set_setting", "shadows", "On")
	if not _check(sun.shadow_enabled, "Shadow setting should enable sun shadows"):
		return
	game.call("_set_setting", "shadows", "Off")
	game.call("_set_setting", "traffic", "High")
	var high_traffic_count := 0
	for vehicle in traffic:
		if vehicle.visible: high_traffic_count += 1
	if not _check(high_traffic_count == 8, "High traffic setting should show all vehicle variants"):
		return
	game.call("_set_setting", "traffic", "Low")
	game.call("_set_setting", "view_distance", "Far")
	if not _check(is_equal_approx(main_camera.far, 320.0), "Far view-distance option should retain full city draw distance"):
		return
	game.call("_set_setting", "view_distance", "Near")
	var steering_buttons: Control = game.get("steering_buttons")
	var steering_wheel: Control = game.get("steering_wheel")
	game.call("_set_setting", "steering", "Buttons")
	if not _check(steering_buttons.visible and not steering_wheel.visible, "Button steering mode should show button controls"):
		return
	game.call("_set_setting", "steering", "Tilt")
	if not _check(not steering_buttons.visible and not steering_wheel.visible, "Tilt steering should hide wheel and button controls"):
		return
	game.call("_set_setting", "steering", "Wheel")
	if not _check(steering_wheel.visible, "Wheel steering mode should show the wheel"):
		return
	game.call("_set_setting", "sensitivity", 0.55)
	if not _check(is_equal_approx(float(steering_wheel.get("sensitivity")), 0.55), "Steering sensitivity slider should update the wheel"):
		return
	game.call("_set_setting", "control_size", 1.1)
	if not _check(is_equal_approx(steering_wheel.scale.x, 1.1), "Control-size slider should scale the wheel"):
		return
	game.call("_set_setting", "control_size", 1.0)
	game.call("_set_setting", "route_line", "Off")
	var route_line: MeshInstance3D = game.get("route_line_instance")
	if not _check(not route_line.visible and not bool(minimap.get("show_route")), "Route-line setting should hide route on road and mini-map"):
		return
	game.call("_set_setting", "route_line", "On")
	game.set("traffic_light_phase", 0.0)
	car.global_position = Vector3(70.5, 0.55, 0.0)
	game.call("_set_setting", "traffic_help", "On")
	game.call("_update_player_traffic_help")
	var traffic_help_label: Label = game.get("info_label")
	if not _check(traffic_help_label.text == "RED LIGHT - STOP", "Traffic-light help should warn at a red signal"):
		return
	game.call("_set_setting", "traffic_help", "Off")
	game.call("_update_player_traffic_help")
	car.reset_car(Vector3(0.0, 0.55, 75.0), PI * 0.5)
	game.call("_set_setting", "music", 0.3)
	game.call("_set_setting", "engine_sound", 0.4)
	game.call("_set_setting", "horn_sound", 0.5)
	if not _check(is_equal_approx(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index("Music")), 0.3), "Music slider should update the Music bus"):
		return
	if not _check(is_equal_approx(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index("Engine")), 0.4), "Engine slider should update the Engine bus"):
		return
	var horn_player: AudioStreamPlayer = game.get("horn_player")
	if not _check(is_equal_approx(horn_player.volume_db, linear_to_db(0.5)), "Horn slider should update horn volume"):
		return
	var horn_button: Button = game.get("horn_button_control")
	horn_button.button_down.emit()
	if not _check(horn_player.playing, "Horn should sound while its button is held"):
		return
	horn_button.button_up.emit()
	if not _check(not horn_player.playing, "Horn should stop when its button is released"):
		return

	game.call("_start_engine")
	if not _check(bool(car.get("engine_running")), "Start button should start the parked engine"):
		return
	var engine_player: AudioStreamPlayer = game.get("engine_player")
	game.call("_process", 0.016)
	if not _check(engine_player.playing, "Engine loop should play after engine start"):
		return
	var idle_pitch := engine_player.pitch_scale
	car.set("rpm", 4000.0)
	game.call("_process", 0.016)
	if not _check(engine_player.pitch_scale > idle_pitch, "Engine sound pitch should rise with RPM"):
		return
	var tyre_squeal_player: AudioStreamPlayer = game.get("tyre_squeal_player")
	car.set("tyre_squeal_level", 0.7)
	game.call("_process", 0.016)
	if not _check(tyre_squeal_player.playing, "Tyre squeal should play during high slip"):
		return
	car.set("tyre_squeal_level", 0.0)
	game.call("_process", 0.016)
	if not _check(not tyre_squeal_player.playing, "Tyre squeal should stop when grip returns"):
		return
	var reverse_lamps: Array = game.get("reverse_lamps")
	if not _check(reverse_lamps.size() == 2, "Player car should have two reverse lamps"):
		return
	game.call("_select_gear", "R")
	game.call("_process", 0.016)
	var reverse_material := reverse_lamps[0].material_override as StandardMaterial3D
	if not _check(str(car.get("selector")) == "R" and reverse_material.emission_energy_multiplier > 1.0, "Reverse gear should illuminate white reverse lamps"):
		return
	game.call("_select_gear", "N")
	if not _check(str(car.get("selector")) == "N", "Gear selector should support Neutral"):
		return
	game.call("_select_gear", "P")
	game.call("_process", 0.016)
	if not _check(str(car.get("selector")) == "P" and reverse_material.emission_energy_multiplier == 0.0, "Park should switch reverse lamps off"):
		return
	car.set("brake", false)
	game.call("_select_gear", "D")
	if not _check(str(car.get("selector")) == "P", "Drive must be blocked without brake"):
		return
	car.set("brake", true)
	game.call("_select_gear", "D")
	if not _check(str(car.get("selector")) == "D", "Drive should engage with brake held"):
		return
	var gear_click_player: AudioStreamPlayer = game.get("gear_click_player")
	if not _check(gear_click_player.playing, "Successful gear selection should play a click"):
		return
	if not _check(bool(game.get("mission_started")), "Mission timer should start when Drive is selected"):
		return
	var accelerator: Control = game.get("accelerator_pedal_control")
	accelerator.pressure_changed.emit(0.65)
	game.call("_physics_process", 0.016)
	if not _check(is_equal_approx(float(car.get("throttle")), 0.65), "Accelerator pressure should produce proportional throttle"):
		return
	accelerator.pressure_changed.emit(0.0)
	game.call("_physics_process", 0.016)
	var brake_pedal: Control = game.get("brake_pedal_control")
	brake_pedal.call("_set_pressed", true, 0.8)
	game.call("_physics_process", 0.016)
	if not _check(is_equal_approx(float(brake_pedal.get("pressure")), 0.8) and bool(car.get("brake")), "Brake pedal pressure should sink the pedal and apply braking"):
		return
	brake_pedal.call("_set_pressed", false)
	game.call("_physics_process", 0.016)
	var handbrake_button: Button = game.get("handbrake_button_control")
	handbrake_button.button_down.emit()
	game.call("_physics_process", 0.016)
	if not _check(bool(car.get("handbrake")), "Red P handbrake button should apply the handbrake while held"):
		return
	handbrake_button.button_up.emit()
	game.call("_physics_process", 0.016)
	if not _check(not bool(car.get("handbrake")), "Handbrake should release when the button is released"):
		return
	var auto_release_touch: Dictionary = game.get("touch")
	auto_release_touch["handbrake"] = true
	auto_release_touch["accel"] = 0.55
	game.set("touch", auto_release_touch)
	game.call("_physics_process", 0.016)
	if not _check(not bool(car.get("handbrake")), "Accelerator in Drive should automatically release the handbrake"):
		return
	auto_release_touch["accel"] = 0.0
	auto_release_touch["handbrake"] = false
	game.set("touch", auto_release_touch)
	game.call("_physics_process", 0.016)
	game.call("_set_setting", "gearbox", "Manual")
	var gear_before := int(car.get("gear"))
	game.call("_manual_shift_up")
	if not _check(int(car.get("gear")) > gear_before, "Manual + paddle should upshift"):
		return
	var gear_after_up := int(car.get("gear"))
	game.call("_manual_shift_down")
	if not _check(int(car.get("gear")) < gear_after_up, "Manual - paddle should downshift"):
		return
	game.call("_set_setting", "gearbox", "Auto")
	var touch_state: Dictionary = game.get("touch")
	touch_state["brake"] = true
	touch_state["handbrake"] = true
	game.set("touch", touch_state)
	game.call("_physics_process", 0.016)
	if not _check(bool(car.get("brake")) and bool(car.get("handbrake")), "Brake and handbrake inputs should reach vehicle physics"):
		return
	game.call("_process", 0.016)
	var player_brake_lamps: Array = game.get("brake_lamps")
	if not _check(player_brake_lamps.size() == 2, "Player vehicle should have two brake lamps"):
		return
	var brake_material := player_brake_lamps[0].material_override as StandardMaterial3D
	if not _check(brake_material != null and brake_material.emission_energy_multiplier > 2.0, "Brake lamps should brighten under braking"):
		return
	touch_state["brake"] = false
	touch_state["handbrake"] = false
	game.set("touch", touch_state)
	game.call("_physics_process", 0.016)

	var target: Vector3 = game.get("parking_target")
	car.global_position = Vector3(target.x, 0.55, target.z)
	car.rotation.y = 0.0
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.set("brake", true)
	var route_before_parking: Array = game.get("mission_route_points")
	game.set("mission_route_index", route_before_parking.size())
	game.call("_select_gear", "P")
	if not _check(bool(game.call("_is_vehicle_inside_parking_bay")), "Full SUV footprint should fit in Level 1 bay"):
		return
	game.call("_process", 0.016)
	if not _check(bool(game.get("mission_finished")), "Stopped vehicle in bay with P should complete mission"):
		return
	var result_label: Label = game.get("mission_result_label")
	if not _check(result_label.text.contains("SCORE"), "Mission result should include a score"):
		return
	if not _check(result_label.text.contains("2799"), "Clean parking score should combine remaining time and parking accuracy"):
		return
	if not _check(int(game.get("mission_crash_penalty")) == 0, "A clean run should have no crash penalty"):
		return
	var next_button: Button = game.get("mission_next_button")
	if not _check(next_button.visible, "Successful Level 1 should offer Next Level"):
		return

	game.call("_start_next_level")
	if not _check(int(game.get("current_level")) == 2, "Next Level should load Level 2"):
		return
	if not _check(is_equal_approx(float(game.get("parking_bay_width")), 5.5), "Level 2 bay should be narrower"):
		return
	var level_two_route: Array = game.get("mission_route_points")
	if not _check(level_two_route.size() == 5, "Level 2 should have a longer route"):
		return
	if not _check(is_equal_approx(float(game.get("mission_time_left")), 240.0), "Level 2 should have a longer timer"):
		return
	game.call("_start_next_level")
	if not _check(int(game.get("current_level")) == 3, "Next Level should load Level 3"):
		return
	if not _check(is_equal_approx(float(game.get("parking_bay_width")), 4.8), "Level 3 bay should be the tightest"):
		return
	var level_three_route: Array = game.get("mission_route_points")
	if not _check(level_three_route.size() == 7, "Level 3 should have the longest route"):
		return
	if not _check(is_equal_approx(float(game.get("mission_time_left")), 300.0), "Level 3 should have the longest timer"):
		return
	game.call("_retry_mission")
	if not _check(not bool(game.get("mission_finished")), "Retry should clear mission result"):
		return
	if not _check(str(car.get("selector")) == "P", "Retry should reset gear to Park"):
		return
	if not _check(not bool(car.get("engine_running")), "Retry should turn engine off"):
		return

	game.set("mission_started", true)
	game.set("mission_time_left", 0.01)
	game.call("_process", 0.016)
	if not _check(bool(game.get("mission_finished")), "Timer expiry should fail the mission"):
		return
	if not _check(str(game.get("mission_failure_reason")) == "TIME EXPIRED", "Timeout reason should be reported"):
		return

	game.call("_retry_mission")
	game.set("mission_started", true)
	game.call("_on_collision_damage", 35, 70)
	if not _check(int(game.get("mission_crash_penalty")) == 350, "Crash penalty should be applied"):
		return
	if not _check(bool(game.get("mission_finished")), "Heavy damage should fail the mission"):
		return
	if not _check(str(game.get("mission_failure_reason")) == "HEAVY DAMAGE", "Damage reason should be reported"):
		return

	print("CITY DRIVE MISSION SMOKE: startup, brake interlock, parking success, level progression, retry, timeout and damage failure passed.")
	quit(0)
