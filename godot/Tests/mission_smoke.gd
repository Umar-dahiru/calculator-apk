extends SceneTree

func _initialize() -> void:
	call_deferred("_run_mission_smoke")

func _run_mission_smoke() -> void:
	var packed_scene := load("res://Main.tscn") as PackedScene
	assert(packed_scene != null, "Main scene failed to load")
	var game: Node = packed_scene.instantiate()
	root.add_child(game)
	await process_frame
	game.call("_on_driving_started", {"transmission": "Auto"})
	await process_frame

	var car := game.get("car") as RigidBody3D
	assert(car != null, "Player car was not created")
	assert(not bool(car.get("engine_running")), "Engine must start off")
	assert(str(car.get("selector")) == "P", "Vehicle must start in Park")
	assert(int(game.get("current_level")) == 1, "Level 1 must be the first mission")
	var traffic: Array = game.get("traffic")
	var mirrors: Array = game.get("mirror_viewports")
	var settings_tabs: Dictionary = game.get("settings_tab_buttons")
	assert(traffic.size() == 8, "Expected five sedans, SUV, pickup and bus")
	assert(mirrors.size() == 3, "Expected three live mirrors")
	assert(settings_tabs.size() == 4, "Expected four settings tabs")
	assert(is_equal_approx(float(game.get("mission_time_left")), 180.0), "Level 1 timer should be three minutes")
	assert(game.get("mission_route_instance") != null, "Level 1 route line should exist")
	var minimap: Node = game.get("minimap")
	var minimap_route: PackedVector2Array = minimap.get("route_points")
	assert(minimap_route.size() == 4, "Mini-map should contain Level 1 route points")
	game.call("_toggle_pause")
	assert(bool(game.get("pause_overlay").visible) and is_instance_valid(game.get("pause_overlay")), "Pause overlay should cover the HUD")
	game.call("_toggle_pause")

	game.call("_start_engine")
	car.set("brake", false)
	game.call("_select_gear", "D")
	assert(str(car.get("selector")) == "P", "Drive must be blocked without brake")
	car.set("brake", true)
	game.call("_select_gear", "D")
	assert(str(car.get("selector")) == "D", "Drive should engage with brake held")
	assert(bool(game.get("mission_started")), "Mission timer should start when Drive is selected")

	var target: Vector3 = game.get("parking_target")
	car.global_position = Vector3(target.x, 0.55, target.z)
	car.rotation.y = 0.0
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.set("brake", true)
	var route_before_parking: Array = game.get("mission_route_points")
	game.set("mission_route_index", route_before_parking.size())
	game.call("_select_gear", "P")
	assert(bool(game.call("_is_vehicle_inside_parking_bay")), "Full SUV footprint should fit in Level 1 bay")
	game.call("_process", 0.016)
	assert(bool(game.get("mission_finished")), "Stopped vehicle in bay with P should complete mission")
	var result_label: Label = game.get("mission_result_label")
	assert(result_label.text.contains("SCORE"), "Mission result should include a score")
	assert(int(game.get("mission_crash_penalty")) == 0, "A clean run should have no crash penalty")
	var next_button: Button = game.get("mission_next_button")
	assert(next_button.visible, "Successful Level 1 should offer Next Level")

	game.call("_start_next_level")
	assert(int(game.get("current_level")) == 2, "Next Level should load Level 2")
	assert(is_equal_approx(float(game.get("parking_bay_width")), 5.5), "Level 2 bay should be narrower")
	var level_two_route: Array = game.get("mission_route_points")
	assert(level_two_route.size() == 5, "Level 2 should have a longer route")
	game.call("_retry_mission")
	assert(not bool(game.get("mission_finished")), "Retry should clear mission result")
	assert(str(car.get("selector")) == "P", "Retry should reset gear to Park")
	assert(not bool(car.get("engine_running")), "Retry should turn engine off")

	game.set("mission_started", true)
	game.set("mission_time_left", 0.01)
	game.call("_process", 0.016)
	assert(bool(game.get("mission_finished")), "Timer expiry should fail the mission")
	assert(str(game.get("mission_failure_reason")) == "TIME EXPIRED", "Timeout reason should be reported")

	game.call("_retry_mission")
	game.set("mission_started", true)
	game.call("_on_collision_damage", 35, 70)
	assert(int(game.get("mission_crash_penalty")) == 350, "Crash penalty should be applied")
	assert(bool(game.get("mission_finished")), "Heavy damage should fail the mission")
	assert(str(game.get("mission_failure_reason")) == "HEAVY DAMAGE", "Damage reason should be reported")

	print("CITY DRIVE MISSION SMOKE: startup, brake interlock, parking success, level progression, retry, timeout and damage failure passed.")
	quit()
