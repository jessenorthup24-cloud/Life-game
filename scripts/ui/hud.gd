extends Control
## In-game HUD: touch controls, desktop keys, crosshair with spread,
## hit markers, health/ammo, weapon chips, tools menu and the animation
## browser for every character and clip.

var world: Node3D
var player: Player
var touch: TouchControls
var crosshair: Control
var health_bar: ProgressBar
var ammo_label: Label
var info_label: Label
var hit_marker := 0.0
var hit_kill := false
var weapon_bar: HBoxContainer
var tools_bar: HBoxContainer
var browser: PanelContainer
var anim_list: ItemList
var anim_filter: OptionButton
var char_pick: OptionButton
var speed_slider: HSlider
var yaw_slider: HSlider
var now_label: Label
var settings: PanelContainer
var _all_anims := PackedStringArray()
var _shown := PackedStringArray()
var _mouse_captured := false
var _slowmo := false
var _fps_t := 0.0
var _touch_mode := false

func setup(w: Node3D) -> void:
	world = w
	player = w.player
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch_mode = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	GameInput.touch_active = _touch_mode
	_build()
	player.health_changed.connect(func(hp): health_bar.value = hp)
	player.weapons.ammo_changed.connect(func(t): ammo_label.text = t)
	player.weapons.hit_confirmed.connect(_on_hit)
	player.weapon_changed.connect(_on_weapon)
	_on_weapon(player.weapons.current)
	player.weapons._emit_ammo()

func _theme_button(b: Button, font_size := 22) -> void:
	b.add_theme_font_size_override("font_size", font_size)
	b.custom_minimum_size = Vector2(0, 54)
	b.focus_mode = Control.FOCUS_NONE

func _build() -> void:
	touch = TouchControls.new()
	add_child(touch)
	touch.visible = _touch_mode
	crosshair = Control.new()
	crosshair.set_anchors_preset(Control.PRESET_FULL_RECT)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.draw.connect(_draw_crosshair)
	add_child(crosshair)
	# top-left tools
	tools_bar = HBoxContainer.new()
	tools_bar.position = Vector2(16, 12)
	tools_bar.add_theme_constant_override("separation", 8)
	add_child(tools_bar)
	for t in [["Anims", _open_browser], ["+3 Zombies", func(): world.spawn_zombies(3)],
			["Character", _cycle_character], ["Slow-mo", _toggle_slowmo], ["Ragdoll me", _ragdoll_me],
			["Settings", _toggle_settings], ["Respawn", func(): player.respawn()]]:
		var b := Button.new()
		b.text = t[0]
		_theme_button(b, 20)
		b.pressed.connect(t[1])
		tools_bar.add_child(b)
	# weapon chips under the tools
	weapon_bar = HBoxContainer.new()
	weapon_bar.position = Vector2(16, 74)
	weapon_bar.add_theme_constant_override("separation", 6)
	add_child(weapon_bar)
	for id in WeaponData.ORDER:
		var b := Button.new()
		b.text = WeaponData.W[id].label
		b.toggle_mode = true
		b.name = id
		_theme_button(b, 18)
		b.pressed.connect(func(): GameInput.weapon_select = id)
		weapon_bar.add_child(b)
	# health + ammo
	health_bar = ProgressBar.new()
	health_bar.max_value = 100
	health_bar.value = 100
	health_bar.show_percentage = false
	health_bar.custom_minimum_size = Vector2(320, 18)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.8, 0.15, 0.12)
	health_bar.add_theme_stylebox_override("fill", sb)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.45)
	health_bar.add_theme_stylebox_override("background", bg)
	health_bar.anchor_left = 0.5
	health_bar.anchor_right = 0.5
	health_bar.anchor_top = 1.0
	health_bar.anchor_bottom = 1.0
	health_bar.offset_left = -160
	health_bar.offset_right = 160
	health_bar.offset_top = -40
	health_bar.offset_bottom = -22
	add_child(health_bar)
	ammo_label = Label.new()
	ammo_label.add_theme_font_size_override("font_size", 30)
	ammo_label.add_theme_constant_override("outline_size", 8)
	ammo_label.add_theme_color_override("font_outline_color", Color.BLACK)
	ammo_label.anchor_left = 0.5
	ammo_label.anchor_right = 0.5
	ammo_label.anchor_top = 1.0
	ammo_label.anchor_bottom = 1.0
	ammo_label.offset_left = -200
	ammo_label.offset_right = 200
	ammo_label.offset_top = -86
	ammo_label.offset_bottom = -46
	ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(ammo_label)
	info_label = Label.new()
	info_label.add_theme_font_size_override("font_size", 16)
	info_label.add_theme_constant_override("outline_size", 6)
	info_label.add_theme_color_override("font_outline_color", Color.BLACK)
	info_label.anchor_left = 1.0
	info_label.anchor_right = 1.0
	info_label.offset_left = -420
	info_label.offset_right = -14
	info_label.offset_top = 12
	info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(info_label)
	_build_browser()
	_build_settings()

func _build_browser() -> void:
	browser = PanelContainer.new()
	browser.anchor_left = 0.0
	browser.anchor_right = 0.36
	browser.anchor_top = 0.0
	browser.anchor_bottom = 1.0
	browser.offset_left = 10
	browser.offset_top = 10
	browser.offset_bottom = -10
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.08, 0.09, 0.11, 0.9)
	st.set_corner_radius_all(10)
	st.set_content_margin_all(12)
	browser.add_theme_stylebox_override("panel", st)
	browser.visible = false
	add_child(browser)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	browser.add_child(v)
	var title := Label.new()
	title.text = "Animation Browser"
	title.add_theme_font_size_override("font_size", 26)
	v.add_child(title)
	now_label = Label.new()
	now_label.add_theme_font_size_override("font_size", 16)
	now_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(now_label)
	char_pick = OptionButton.new()
	char_pick.add_theme_font_size_override("font_size", 20)
	for c in world.CHARACTERS:
		char_pick.add_item(c.replace("_", " "))
	char_pick.item_selected.connect(func(i): world.set_viewer_character(world.CHARACTERS[i]))
	v.add_child(char_pick)
	anim_filter = OptionButton.new()
	anim_filter.add_theme_font_size_override("font_size", 20)
	anim_filter.add_item("All packs")
	for l in AnimDB.LIBS:
		anim_filter.add_item(l)
	anim_filter.item_selected.connect(func(_i): _refresh_list())
	v.add_child(anim_filter)
	anim_list = ItemList.new()
	anim_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	anim_list.add_theme_font_size_override("font_size", 20)
	anim_list.item_selected.connect(_play_selected)
	v.add_child(anim_list)
	var row := HBoxContainer.new()
	v.add_child(row)
	for t in [["< Prev", -1], ["Next >", 1]]:
		var b := Button.new()
		b.text = t[0]
		_theme_button(b)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var step: int = t[1]
		b.pressed.connect(func(): _step_anim(step))
		row.add_child(b)
	var sl := Label.new()
	sl.text = "Speed"
	v.add_child(sl)
	speed_slider = HSlider.new()
	speed_slider.min_value = 0.1
	speed_slider.max_value = 2.0
	speed_slider.step = 0.05
	speed_slider.value = 1.0
	speed_slider.custom_minimum_size = Vector2(0, 40)
	speed_slider.value_changed.connect(func(x): world.viewer_player.speed_scale = x)
	v.add_child(speed_slider)
	var yl := Label.new()
	yl.text = "Turn model"
	v.add_child(yl)
	yaw_slider = HSlider.new()
	yaw_slider.min_value = -180
	yaw_slider.max_value = 180
	yaw_slider.value = 0
	yaw_slider.custom_minimum_size = Vector2(0, 40)
	yaw_slider.value_changed.connect(func(x): world.viewer_body.rotation_degrees.y = x)
	v.add_child(yaw_slider)
	var close := Button.new()
	close.text = "Close"
	_theme_button(close)
	close.pressed.connect(_close_browser)
	v.add_child(close)
	_all_anims = AnimDB.all_names()
	_refresh_list()

func _build_settings() -> void:
	settings = PanelContainer.new()
	settings.anchor_left = 0.3
	settings.anchor_right = 0.7
	settings.anchor_top = 0.2
	settings.anchor_bottom = 0.8
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.08, 0.09, 0.11, 0.92)
	st.set_corner_radius_all(10)
	st.set_content_margin_all(16)
	settings.add_theme_stylebox_override("panel", st)
	settings.visible = false
	add_child(settings)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	settings.add_child(v)
	var t := Label.new()
	t.text = "Settings"
	t.add_theme_font_size_override("font_size", 26)
	v.add_child(t)
	var l := Label.new()
	l.text = "Look sensitivity"
	v.add_child(l)
	var s := HSlider.new()
	s.min_value = 0.3
	s.max_value = 3.0
	s.step = 0.05
	s.value = GameInput.look_sensitivity
	s.custom_minimum_size = Vector2(0, 40)
	s.value_changed.connect(func(x): GameInput.look_sensitivity = x)
	v.add_child(s)
	var sh := CheckButton.new()
	sh.text = "Shadows"
	sh.button_pressed = true
	sh.add_theme_font_size_override("font_size", 20)
	sh.toggled.connect(func(on): world.sun.shadow_enabled = on)
	v.add_child(sh)
	var rs := CheckButton.new()
	rs.text = "Performance mode (lower resolution)"
	rs.add_theme_font_size_override("font_size", 20)
	rs.toggled.connect(func(on): get_viewport().scaling_3d_scale = 0.7 if on else 1.0)
	v.add_child(rs)
	var upd := Button.new()
	upd.text = "Check for update"
	_theme_button(upd)
	upd.pressed.connect(func(): OTA.check_now())
	v.add_child(upd)
	var ota_label := Label.new()
	ota_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	OTA.status.connect(func(msg): ota_label.text = msg)
	ota_label.text = OTA.last_status
	v.add_child(ota_label)
	var c := Button.new()
	c.text = "Close"
	_theme_button(c)
	c.pressed.connect(_toggle_settings)
	v.add_child(c)

# ------------------------------------------------------------ browser
func _refresh_list() -> void:
	anim_list.clear()
	_shown = PackedStringArray()
	var f := anim_filter.get_selected_id()
	for a in _all_anims:
		if f == 0 or a.begins_with(AnimDB.LIBS[f - 1] + "/"):
			_shown.append(a)
			anim_list.add_item(a.replace("_", " "))

func _play_selected(i: int) -> void:
	var a := _shown[i]
	var anim := AnimDB.get_anim(a)
	world.viewer_player.play(a, 0.25)
	now_label.text = "%s\n%.2fs  %s  %s" % [a, anim.length, "loop" if anim.loop_mode != 0 else "one-shot",
		("%.2f m/s" % anim.get_meta("speed", 0.0)) if anim.get_meta("speed", 0.0) > 0.0 else ""]

func _step_anim(d: int) -> void:
	if _shown.is_empty():
		return
	var sel := anim_list.get_selected_items()
	var i := 0 if sel.is_empty() else wrapi(sel[0] + d, 0, _shown.size())
	anim_list.select(i)
	anim_list.ensure_current_is_visible()
	_play_selected(i)

func _open_browser() -> void:
	browser.visible = true
	touch.visible = false
	crosshair.visible = false
	world.viewer_cam.current = true
	_release_mouse()
	if anim_list.get_selected_items().is_empty():
		_step_anim(0)

func _close_browser() -> void:
	browser.visible = false
	touch.visible = _touch_mode
	crosshair.visible = true
	player.rig.cam.current = true

# ------------------------------------------------------------ tools
func _cycle_character() -> void:
	var i: int = world.CHARACTERS.find(player.character_name)
	player.set_character(world.CHARACTERS[wrapi(i + 1, 0, world.CHARACTERS.size())])

func _toggle_slowmo() -> void:
	_slowmo = not _slowmo
	Engine.time_scale = 0.3 if _slowmo else 1.0

func _ragdoll_me() -> void:
	player.die(-player.global_transform.basis.z * 150.0 + Vector3.UP * 60.0, player.global_position + Vector3.UP * 1.4)

func _toggle_settings() -> void:
	settings.visible = not settings.visible
	if settings.visible:
		_release_mouse()

func _on_weapon(id: String) -> void:
	for b in weapon_bar.get_children():
		(b as Button).button_pressed = b.name == id
	var gun: bool = WeaponData.W[id].kind == "gun"
	touch.set_button_visible("reload", gun)
	touch.set_button_visible("heavy", not gun)
	touch.set_button_visible("aim", gun)
	if not gun and GameInput.aim:
		GameInput.aim = false
		touch.sync_toggles()
	touch.buttons[0].label = "FIRE" if gun else "ATTACK"
	touch.queue_redraw()

func _on_hit(kill: bool) -> void:
	hit_marker = 0.25
	hit_kill = kill

# ------------------------------------------------------------ desktop input
func _release_mouse() -> void:
	_mouse_captured = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _unhandled_input(event: InputEvent) -> void:
	if _touch_mode:
		return
	if browser.visible or settings.visible:
		return
	if event is InputEventMouseButton and event.pressed and not _mouse_captured:
		_mouse_captured = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if event is InputEventMouseMotion and _mouse_captured:
		GameInput.look += event.relative
	if event is InputEventMouseButton and _mouse_captured:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				GameInput.fire = event.pressed
			MOUSE_BUTTON_RIGHT:
				GameInput.aim = event.pressed
			MOUSE_BUTTON_WHEEL_UP:
				if event.pressed:
					GameInput.weapon_step = -1
			MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					GameInput.weapon_step = 1
			MOUSE_BUTTON_MIDDLE:
				if event.pressed:
					GameInput.heavy_pressed = true
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				_release_mouse()
			KEY_SPACE:
				GameInput.jump_pressed = true
			KEY_C, KEY_CTRL:
				GameInput.crouch = not GameInput.crouch
			KEY_R:
				GameInput.reload_pressed = true
			KEY_F:
				GameInput.heavy_pressed = true
			KEY_G:
				world.spawn_zombies(3)
			KEY_T:
				_toggle_slowmo()
			KEY_X:
				_ragdoll_me()
			KEY_TAB:
				_open_browser()
			KEY_V:
				_cycle_character()
		if event.keycode >= KEY_1 and event.keycode <= KEY_9:
			GameInput.weapon_select = WeaponData.ORDER[event.keycode - KEY_1]

func _process(delta: float) -> void:
	if not _touch_mode and not browser.visible:
		var m := Vector2(
			float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
			float(Input.is_key_pressed(KEY_W)) - float(Input.is_key_pressed(KEY_S)))
		# Alt = walk
		if Input.is_key_pressed(KEY_ALT):
			m = m.normalized() * 0.4
		GameInput.move = m.limit_length(1.0)
		GameInput.sprint = Input.is_key_pressed(KEY_SHIFT)
	hit_marker = maxf(hit_marker - delta, 0.0)
	crosshair.queue_redraw()
	_fps_t -= delta
	if _fps_t <= 0.0:
		_fps_t = 0.5
		var hv := Vector3(player.velocity.x, 0, player.velocity.z).length()
		info_label.text = "%d FPS  |  build %d  |  %.1f m/s  |  %s" % [Engine.get_frames_per_second(), OTA.build,
			hv, player.body.stance]

func _draw_crosshair() -> void:
	if not crosshair.visible or player == null or player.dead:
		return
	var c := crosshair.size * 0.5
	var w := player.weapons
	var col := Color(1, 1, 1, 0.85)
	if w.is_gun():
		var d := w.data()
		var spread: float = d.spread * (0.45 if GameInput.aim else 1.0) + w._bloom
		var px := 6.0 + tan(deg_to_rad(spread)) * crosshair.size.y / (2.0 * tan(deg_to_rad(player.rig.cam.fov * 0.5)))
		for dir in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			crosshair.draw_line(c + dir * px, c + dir * (px + 10), col, 2.0, true)
		crosshair.draw_circle(c, 1.6, col)
	else:
		crosshair.draw_circle(c, 3.0, Color(1, 1, 1, 0.5))
	if hit_marker > 0.0:
		var hc := Color(1, 0.2, 0.15, hit_marker * 4.0) if hit_kill else Color(1, 1, 1, hit_marker * 4.0)
		for dir in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			crosshair.draw_line(c + dir * 7, c + dir * 15, hc, 2.5, true)
