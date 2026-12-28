extends CanvasLayer
class_name CityDriveMenuFlow

signal driving_started(settings: Dictionary)

var screen := 0
var settings := {
	"player_name": "Driver", "difficulty": "Assist", "control_preset": "Touch Wheel",
	"quality": "Balanced", "sky": true, "ssr": true, "probe_density": "Medium",
	"deadzone": 0.08, "invert": false, "wheel_range": "900", "axis": -1, "device": 0,
	"paint": "Midnight Blue", "transmission": "Auto", "tyres": "Road",
	"scenario": "Free Roam", "traffic": "Medium", "weather": "Clear"
}
var root: Control
var stack: VBoxContainer
var progress: ProgressBar
var start_button: Button
var tip_label: Label
var load_elapsed := 0.0
var tip_elapsed := 0.0
var tip_index := 2 # briefing starts with tips 3-5; manager owns the first brake/creep tips
var tips: Array[String] = []
var calibration_stage := 0
var axis_rest := 0.0
var axis_left := -1.0
var axis_right := 1.0
var axis_value := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var f := FileAccess.open("res://Data/onboarding.json", FileAccess.READ)
	if f != null:
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary:
			for item in parsed.get("tips", []): tips.append(str(item.get("text", "")))
	_build_root()
	_show(0)

func _build_root() -> void:
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.012, 0.025, 0.04, 0.99)
	root.add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 46)
	margin.add_theme_constant_override("margin_right", 46)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	root.add_child(margin)
	stack = VBoxContainer.new()
	stack.add_theme_constant_override("separation", 12)
	margin.add_child(stack)

func _clear() -> void:
	for c in stack.get_children(): c.queue_free()
	progress = null
	start_button = null
	tip_label = null

func _title(kicker: String, heading: String, description: String) -> void:
	var k := Label.new()
	k.text = kicker.to_upper()
	k.modulate = Color(0.32, 0.7, 0.9)
	k.add_theme_font_size_override("font_size", 13)
	stack.add_child(k)
	var h := Label.new()
	h.text = heading
	h.add_theme_font_size_override("font_size", 34)
	h.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	stack.add_child(h)
	var d := Label.new()
	d.text = description
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.modulate = Color(0.65, 0.72, 0.78)
	stack.add_child(d)

func _button(caption: String, callback: Callable, disabled := false) -> Button:
	var b := Button.new()
	b.text = caption
	b.custom_minimum_size.y = 46
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.disabled = disabled
	b.pressed.connect(callback)
	stack.add_child(b)
	return b

func _select_row(label_text: String, key: String, options: Array) -> void:
	var row := HBoxContainer.new()
	stack.add_child(row)
	var label := Label.new()
	label.text = label_text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var option := OptionButton.new()
	option.custom_minimum_size.x = 190
	for value in options:
		option.add_item(str(value))
		if str(value) == str(settings[key]): option.select(option.item_count - 1)
	option.item_selected.connect(func(i: int): settings[key] = option.get_item_text(i))
	row.add_child(option)

func _check(text: String, key: String) -> void:
	var c := CheckBox.new()
	c.text = text
	c.button_pressed = bool(settings[key])
	c.toggled.connect(func(value: bool): settings[key] = value)
	stack.add_child(c)

func _show(next: int) -> void:
	screen = next
	_clear()
	match screen:
		0: _boot()
		1: _main_menu()
		2: _profile()
		3: _graphics()
		4: _controls()
		5: _car()
		6: _route()
		7: _briefing()

func _boot() -> void:
	stack.add_spacer(false)
	var logo := Label.new()
	logo.text = "CITY DRIVE"
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_theme_font_size_override("font_size", 58)
	stack.add_child(logo)
	var sub := Label.new()
	sub.text = "A DRIVER'S WORLD"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.modulate = Color(0.4, 0.72, 0.9)
	stack.add_child(sub)
	stack.add_spacer(false)
	_button("PRESS ANY KEY / TAP TO CONTINUE", func(): _show(1))

func _main_menu() -> void:
	_title("CITY DRIVE • DRIVER HUB", "Welcome back", "Choose a session. Settings remain available from this hub.")
	_button("CONTINUE", func(): _show(2))
	_button("NEW GAME", func(): _show(2))
	_button("SETTINGS — GRAPHICS", func(): _show(3))
	_button("SETTINGS — CONTROLS", func(): _show(4))
	_button("QUIT", func(): get_tree().quit())

func _profile() -> void:
	_title("01 / DRIVER PROFILE", "Set up your profile", "Choose your driving assistance and preferred input device.")
	var name := LineEdit.new()
	name.text = str(settings.player_name)
	name.placeholder_text = "Driver name"
	name.text_changed.connect(func(v: String): settings.player_name = v)
	stack.add_child(name)
	_select_row("Control preset", "control_preset", ["Touch Wheel", "Gamepad", "USB Wheel"])
	_select_row("Difficulty", "difficulty", ["Assist", "Sim"])
	_button("CONTINUE", func(): _show(3))
	_button("BACK", func(): _show(1))

func _graphics() -> void:
	_title("02 / DISPLAY & LIGHT", "Graphics settings", "Effects depend on renderer and device capability.")
	_select_row("Quality preset", "quality", ["Low", "Balanced", "High"])
	_select_row("Reflection probe density", "probe_density", ["Low", "Medium", "High"])
	_check("Dynamic sky and time-of-day", "sky")
	_check("Screen-space reflections (Forward+ only)", "ssr")
	_button("CONTINUE", func(): _show(4))
	_button("BACK TO HUB", func(): _show(1))

func _controls() -> void:
	_title("03 / INPUT SETUP", "Steering calibration", "Keep the wheel centred, then turn fully left and fully right before capturing each step.")
	_select_row("Input device", "control_preset", ["Touch Wheel", "Gamepad", "USB Wheel"])
	var status := Label.new()
	status.name = "CalibrationStatus"
	status.text = ["1/3 — centre the wheel", "2/3 — full left", "3/3 — full right", "Calibration saved"][calibration_stage]
	stack.add_child(status)
	_button("CAPTURE AXIS POSITION", func():
		if calibration_stage == 0: axis_rest = axis_value
		elif calibration_stage == 1: axis_left = axis_value
		elif calibration_stage == 2: axis_right = axis_value
		calibration_stage = mini(calibration_stage + 1, 3)
		status.text = ["1/3 — centre the wheel", "2/3 — full left", "3/3 — full right", "Calibration saved"][calibration_stage]
		if calibration_stage == 3:
			settings.deadzone = clampf(absf(axis_rest - (axis_left + axis_right) * 0.5) * 0.5, 0.03, 0.2)
			settings.invert = axis_left > axis_right
	)
	_select_row("Wheel rotation", "wheel_range", ["270", "540", "900", "1080"])
	_check("Invert steering axis", "invert")
	_button("CONTINUE", func(): _show(5))
	_button("BACK TO HUB", func(): _show(1))

func _car() -> void:
	_title("04 / VEHICLE", "Choose your car setup", "Set the paint, transmission and tyre compound.")
	_select_row("Paint", "paint", ["Midnight Blue", "Graphite", "Pearl White", "Racing Red"])
	_select_row("Transmission", "transmission", ["Auto", "Manual"])
	_select_row("Tyre compound", "tyres", ["Road", "Sport", "Wet"])
	_button("CONTINUE", func(): _show(6))
	_button("BACK", func(): _show(4))

func _route() -> void:
	_title("05 / ROUTE & CONDITIONS", "Choose your drive", "Select a scenario, traffic level and weather.")
	_select_row("Scenario", "scenario", ["Free Roam", "Time Trial"])
	_select_row("Traffic density", "traffic", ["Low", "Medium", "High"])
	_select_row("Weather", "weather", ["Clear", "Overcast", "Rain"])
	_button("CONTINUE TO BRIEFING", func(): _show(7))
	_button("BACK", func(): _show(5))

func _briefing() -> void:
	_title("06 / READY TO DRIVE", "Briefing", "One last loading step. Next you enter the cockpit; no more menus before driving.")
	var reminder := Label.new()
	reminder.text = "HOLD BRAKE  →  SELECT D  →  RELEASE BRAKE  →  APPLY THROTTLE"
	reminder.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reminder.add_theme_font_size_override("font_size", 18)
	stack.add_child(reminder)
	tip_label = Label.new()
	tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_label.text = _next_tip()
	stack.add_child(tip_label)
	progress = ProgressBar.new()
	progress.max_value = 100
	progress.value = 0
	progress.custom_minimum_size.y = 12
	stack.add_child(progress)
	load_elapsed = 0.0
	tip_elapsed = 0.0
	start_button = _button("ENTER COCKPIT — START DRIVING", func():
		driving_started.emit(settings.duplicate(true))
		queue_free()
	, true)
	_button("BACK", func(): _show(6))

func _next_tip() -> String:
	if tips.is_empty(): return "Smooth steering and progressive braking make the car easier to control."
	var value := tips[tip_index % mini(3, tips.size())]
	tip_index += 1
	return value

func _process(delta: float) -> void:
	if screen != 7: return
	load_elapsed += delta
	tip_elapsed += delta
	if progress != null:
		progress.value = minf(100.0, load_elapsed * 42.0)
		if progress.value >= 100.0 and start_button != null: start_button.disabled = false
	if tip_elapsed >= 4.0:
		tip_elapsed = 0.0
		if tip_label != null: tip_label.text = _next_tip()

func _input(event: InputEvent) -> void:
	if screen == 0:
		if event is InputEventKey and not event.pressed: return
		if event is InputEventScreenTouch and not event.pressed: return
		if event is InputEventKey or event is InputEventScreenTouch or event is InputEventMouseButton:
			_show(1)
			get_viewport().set_input_as_handled()
	elif screen == 4 and event is InputEventJoypadMotion:
		settings.axis = event.axis
		settings.device = event.device
		axis_value = event.axis_value
