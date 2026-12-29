extends CanvasLayer
class_name CityDriveOnboarding

## One-at-a-time context tutorial queue; seen IDs persist across sessions.
const MANIFEST := "res://Data/onboarding.json"
const SAVE := "user://onboarding_seen.cfg"
const PRIORITY := {"first_launch": 100, "acceleration": 90, "braking": 90, "indicators": 80, "traffic": 70, "parking": 60}
var tips: Array[Dictionary] = []
var seen: Dictionary = {}
var pending: Array[String] = []
var active := false
var card: PanelContainer
var text_label: Label
var count_label: Label

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var file := FileAccess.open(MANIFEST, FileAccess.READ)
	if file != null:
		var parsed: Variant = JSON.parse_string(file.get_as_text())
		if parsed is Dictionary:
			for item in parsed.get("tips", []):
				if item is Dictionary: tips.append(item)
	var cfg := ConfigFile.new()
	if cfg.load(SAVE) == OK: seen = cfg.get_value("onboarding", "seen", {})
	_build_ui()

func _build_ui() -> void:
	card = PanelContainer.new()
	card.visible = false
	card.anchor_left = 0.16
	card.anchor_right = 0.84
	card.anchor_top = 0.72
	card.anchor_bottom = 0.96
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.04, 0.06, 0.96)
	style.border_color = Color(0.18, 0.55, 0.76)
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", style)
	add_child(card)
	var box := VBoxContainer.new()
	card.add_child(box)
	count_label = Label.new()
	count_label.add_theme_font_size_override("font_size", 12)
	count_label.modulate = Color(0.4, 0.72, 0.9)
	box.add_child(count_label)
	text_label = Label.new()
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.add_theme_font_size_override("font_size", 17)
	box.add_child(text_label)
	var dismiss := Button.new()
	dismiss.text = "GOT IT"
	dismiss.pressed.connect(_dismiss)
	box.add_child(dismiss)

func trigger(tag: String) -> void:
	if tag.is_empty() or not _has_unseen_tip(tag): return
	if not pending.has(tag): pending.append(tag)
	_show_next()

func _has_unseen_tip(tag: String) -> bool:
	for tip in tips:
		var id: String = str(tip.get("id", ""))
		if not seen.has(id) and (tip.get("triggers", []) as Array).has(tag):
			return true
	return false

func _show_next() -> void:
	if active or pending.is_empty(): return
	pending.sort_custom(func(a: String, b: String) -> bool:
		return int(PRIORITY.get(a, 0)) > int(PRIORITY.get(b, 0)))
	var tag: String = pending.pop_front()
	for tip in tips:
		var id: String = str(tip.get("id", ""))
		if seen.has(id): continue
		if not (tip.get("triggers", []) as Array).has(tag): continue
		seen[id] = true
		var cfg := ConfigFile.new()
		cfg.set_value("onboarding", "seen", seen)
		cfg.save(SAVE)
		count_label.text = "DRIVING NOTE  •  %d / 5" % int(tip["id"])
		text_label.text = str(tip["text"])
		active = true
		card.visible = true
		return
	_show_next()

func _dismiss() -> void:
	card.visible = false
	active = false
	_show_next()

func replay_tutorial() -> void:
	seen.clear()
	pending.clear()
	var cfg := ConfigFile.new()
	cfg.set_value("onboarding", "seen", seen)
	cfg.save(SAVE)
	card.visible = false
	active = false
	pending.append_array(["first_launch", "acceleration", "indicators", "traffic", "parking"])
	_show_next()

func reset_onboarding() -> void:
	seen.clear()
	pending.clear()
	var cfg := ConfigFile.new()
	cfg.set_value("onboarding", "seen", seen)
	cfg.save(SAVE)
	card.visible = false
	active = false
