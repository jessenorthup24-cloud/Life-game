extends Control
## Boot screen: checks for an OTA update (a few seconds at most), then
## loads the testing ground.

var label: Label
var bar: ProgressBar

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.07, 0.09)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.custom_minimum_size = Vector2(700, 200)
	v.position = Vector2(-350, -100)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(v)
	var t := Label.new()
	t.text = "LIFE GAME — testing ground"
	t.add_theme_font_size_override("font_size", 46)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	label = Label.new()
	label.add_theme_font_size_override("font_size", 24)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(label)
	bar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(600, 24)
	bar.max_value = 1.0
	bar.show_percentage = false
	v.add_child(bar)
	OTA.status.connect(func(m): label.text = m)
	OTA.progress.connect(func(p): bar.value = p)
	label.text = OTA.last_status
	if OS.has_feature("editor") or "--skip-ota" in OS.get_cmdline_user_args():
		_go()
		return
	OTA.check_now()
	var timer := get_tree().create_timer(10.0)
	timer.timeout.connect(func():
		if not OTA.last_status.begins_with("Downloading"):
			_go())
	await OTA.finished
	_go()

var _gone := false
func _go() -> void:
	if _gone:
		return
	_gone = true
	label.text = "Loading..."
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().change_scene_to_file("res://scenes/testing_ground.tscn")
