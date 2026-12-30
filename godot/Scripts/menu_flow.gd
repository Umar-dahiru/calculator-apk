extends CanvasLayer
class_name CityDriveMenuFlow

signal driving_started(settings: Dictionary)

var progress: ProgressBar
var elapsed := 0.0
var launch_sent := false
const LOAD_SECONDS := 1.8

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_loading_screen()

func _build_loading_screen() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	var background := ColorRect.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.color = Color(0.012, 0.022, 0.035, 1.0)
	root.add_child(background)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var content := VBoxContainer.new()
	content.custom_minimum_size = Vector2(440, 0)
	content.add_theme_constant_override("separation", 18)
	center.add_child(content)

	var title := Label.new()
	title.text = "CITY DRIVE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 42)
	title.add_theme_color_override("font_color", Color(0.94, 0.97, 1.0))
	content.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Preparing your drive"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 18)
	subtitle.add_theme_color_override("font_color", Color(0.48, 0.72, 0.88))
	content.add_child(subtitle)

	progress = ProgressBar.new()
	progress.custom_minimum_size = Vector2(440, 18)
	progress.min_value = 0.0
	progress.max_value = 100.0
	progress.value = 0.0
	progress.show_percentage = false
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.08, 0.12, 0.16)
	track.corner_radius_top_left = 9
	track.corner_radius_top_right = 9
	track.corner_radius_bottom_left = 9
	track.corner_radius_bottom_right = 9
	progress.add_theme_stylebox_override("background", track)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.12, 0.68, 0.94)
	fill.corner_radius_top_left = 9
	fill.corner_radius_top_right = 9
	fill.corner_radius_bottom_left = 9
	fill.corner_radius_bottom_right = 9
	progress.add_theme_stylebox_override("fill", fill)
	content.add_child(progress)

func _process(delta: float) -> void:
	if launch_sent:
		return
	elapsed += delta
	if progress != null:
		progress.value = clampf(elapsed / LOAD_SECONDS * 100.0, 0.0, 100.0)
	if elapsed >= LOAD_SECONDS:
		launch_sent = true
		driving_started.emit({
			"transmission": "Auto",
			"quality": "Medium",
			"tyres": "Road",
			"paint": "Midnight Blue",
			"traffic": "Low",
			"weather": "Clear",
			"scenario": "Free Roam",
			"control_preset": "Touch Wheel",
			"axis": -1,
			"device": 0,
			"deadzone": 0.08,
			"invert": false,
			"sky": true,
			"ssr": false,
			"probe_density": "Low"
		})
		queue_free()
