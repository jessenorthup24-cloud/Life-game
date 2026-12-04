class_name TouchControls
extends Control
## AAA-style multi-touch controls, drawn and hit-tested by hand so every
## finger is tracked independently (Godot Buttons only follow one finger).
##
## Left:  floating joystick (full push = run, hold at the rim = sprint,
##        slide up onto the lock chip = sprint lock), left-hand fire for guns.
## Right: fire/attack with ammo ring + reload progress, aim, jump, crouch,
##        reload or heavy attack arranged in an arc; weapon card opens a wheel.
## Fire and aim also steer the camera while held. Everything is laid out in
## screen-height units from the safe area, so it fits any phone.

signal menu_pressed

const ACCENT := Color(1.0, 0.72, 0.22)
const GLASS := Color(0.04, 0.05, 0.07, 0.42)
const RIM := Color(1, 1, 1, 0.38)
const ICON := Color(1, 1, 1, 0.92)

var player: Player
var buttons := {}          # id -> {c, r, held, press_t, hidden}
var _fingers := {}         # index -> {kind, id}
var _stick_origin := Vector2.ZERO
var _stick_pos := Vector2.ZERO
var _stick_active := false
var _stick_vec := Vector2.ZERO
var _rim_time := 0.0
var _sprint_lock := false
var _sprint_auto := false
var wheel_open := false
var _wheel_hover := -1
var _font: Font
var _h := 1080.0
var _safe := Rect2()
var _hurt := 0.0
var _last_hp := 100.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	for id in ["fire", "fire_l", "aim", "jump", "crouch", "reload", "heavy", "weapon", "menu"]:
		buttons[id] = {"c": Vector2.ZERO, "r": 10.0, "held": false, "press_t": 0.0, "hidden": false}
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	_h = maxf(size.y, 1.0)
	# respect notches / rounded corners
	var safe := DisplayServer.get_display_safe_area()
	var win := DisplayServer.window_get_size()
	if safe.size.x > 0 and win.x > 0 and OS.has_feature("mobile"):
		var sc := size / Vector2(win)
		_safe = Rect2(Vector2(safe.position) * sc, Vector2(safe.size) * sc)
	else:
		_safe = Rect2(Vector2.ZERO, size)
	var h := _h
	var R := _safe.end.x
	var B := _safe.end.y
	var L := _safe.position.x
	var T := _safe.position.y
	var fire_c := Vector2(R - h * 0.2, B - h * 0.22)
	_place("fire", fire_c, h * 0.105)
	var arc := h * 0.245
	_place("aim", fire_c + Vector2.from_angle(deg_to_rad(172)) * arc, h * 0.068)
	_place("reload", fire_c + Vector2.from_angle(deg_to_rad(212)) * arc, h * 0.056)
	_place("heavy", fire_c + Vector2.from_angle(deg_to_rad(212)) * arc, h * 0.056)
	_place("crouch", fire_c + Vector2.from_angle(deg_to_rad(246)) * arc, h * 0.056)
	_place("jump", fire_c + Vector2.from_angle(deg_to_rad(282)) * (arc * 1.02), h * 0.07)
	_place("fire_l", Vector2(L + h * 0.2, B - h * 0.62), h * 0.06)
	_place("weapon", Vector2(R - h * 0.27, T + h * 0.13), h * 0.075)
	_place("menu", Vector2(L + h * 0.07, T + h * 0.07), h * 0.04)

func _place(id: String, c: Vector2, r: float) -> void:
	buttons[id].c = c
	buttons[id].r = r

func set_button_visible(id: String, v: bool) -> void:
	if buttons.has(id):
		buttons[id].hidden = not v
		queue_redraw()

func _card_rect() -> Rect2:
	var b: Dictionary = buttons.weapon
	return Rect2(b.c - Vector2(b.r * 2.2, b.r * 0.75), Vector2(b.r * 4.4, b.r * 1.5))

func _btn_at(p: Vector2) -> String:
	for id in buttons:
		var b: Dictionary = buttons[id]
		if b.hidden:
			continue
		if id == "weapon":
			if _card_rect().has_point(p):
				return id
		elif p.distance_to(b.c) <= b.r * 1.25:
			return id
	return ""

## Vibration needs the VIBRATE permission in the APK (calling it without
## the permission crashes on Android). APKs from build 3 on declare it;
## older installs just skip haptics.
const HAPTICS_MIN_APK := 3

func _haptic(ms := 12) -> void:
	if OS.has_feature("mobile") and OTA.apk_build >= HAPTICS_MIN_APK:
		Input.vibrate_handheld(ms, 0.4)

# ------------------------------------------------------------------ input
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if wheel_open:
			_wheel_input(t)
			get_viewport().set_input_as_handled()
			return
		if t.pressed:
			var id := _btn_at(t.position)
			if id != "":
				_fingers[t.index] = {"kind": "button", "id": id}
				_press(id, true)
			elif t.position.x < size.x * 0.45 and t.position.y > size.y * 0.28:
				_fingers[t.index] = {"kind": "stick"}
				_stick_active = true
				_stick_origin = t.position
				_stick_pos = t.position
				_stick_vec = Vector2.ZERO
			else:
				_fingers[t.index] = {"kind": "look"}
			get_viewport().set_input_as_handled()
		elif _fingers.has(t.index):
			var f: Dictionary = _fingers[t.index]
			if f.kind == "button":
				_press(f.id, false)
			elif f.kind == "stick":
				_stick_active = false
				_stick_vec = Vector2.ZERO
				_rim_time = 0.0
				GameInput.move = Vector2.ZERO
			_fingers.erase(t.index)
			get_viewport().set_input_as_handled()
		queue_redraw()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if wheel_open:
			_wheel_hover = _wheel_slice(d.position)
			get_viewport().set_input_as_handled()
			return
		if not _fingers.has(d.index):
			return
		var f: Dictionary = _fingers[d.index]
		var k := 1920.0 / maxf(size.x, 1.0)
		match f.kind:
			"stick":
				_stick_pos = d.position
				var r := _h * 0.12
				var v := (_stick_pos - _stick_origin) / r
				# sprint lock: slide the thumb up onto the chip above the ring
				if v.y < -1.6 and absf(v.x) < 0.9 and not _sprint_lock:
					_sprint_lock = true
					_haptic(25)
				if v.length() > 1.0 and not (v.y < -1.0 and absf(v.x) < 0.9 and v.y > -2.4):
					_stick_origin = _stick_pos - v.normalized() * r
				v = v.limit_length(1.0)
				_stick_vec = v
				if _sprint_lock and v.y > 0.35:
					_sprint_lock = false  # pull back to cancel
				GameInput.move = Vector2(v.x, -v.y)
			"look":
				# slight acceleration: precise when slow, flicks still turn fast
				var rel := d.relative * k
				GameInput.look += rel * (1.25 + clampf(rel.length() / 40.0, 0.0, 0.9))
			"button":
				if f.id in ["fire", "fire_l", "aim"]:
					GameInput.look += d.relative * k * 1.2
		get_viewport().set_input_as_handled()

func _press(id: String, down: bool) -> void:
	var b: Dictionary = buttons[id]
	b.held = down
	if down:
		b.press_t = 1.0
		_haptic(14 if id == "fire" else 10)
	match id:
		"fire", "fire_l":
			GameInput.fire = buttons.fire.held or buttons.fire_l.held
		"aim":
			if down:
				GameInput.aim = not GameInput.aim
		"crouch":
			if down:
				GameInput.crouch = not GameInput.crouch
				if GameInput.crouch:
					_sprint_lock = false
		"jump":
			if down:
				GameInput.jump_pressed = true
				GameInput.crouch = false
		"reload":
			if down:
				GameInput.reload_pressed = true
		"heavy":
			if down:
				GameInput.heavy_pressed = true
		"weapon":
			if down:
				wheel_open = true
				_wheel_hover = -1
				b.held = false
		"menu":
			if down:
				b.held = false
				menu_pressed.emit()

func release_all() -> void:
	for id in buttons:
		buttons[id].held = false
	_fingers.clear()
	_stick_active = false
	_stick_vec = Vector2.ZERO
	GameInput.fire = false
	GameInput.move = Vector2.ZERO

func sync_toggles() -> void:
	queue_redraw()

# ------------------------------------------------------------------ weapon wheel
func _wheel_center() -> Vector2:
	return size * 0.5

func _wheel_slice(p: Vector2) -> int:
	var v := p - _wheel_center()
	if v.length() < _h * 0.09 or v.length() > _h * 0.42:
		return -1
	var n := WeaponData.ORDER.size()
	var a := fposmod(v.angle() + PI / 2 + PI / n, TAU)
	return int(a / (TAU / n)) % n

func _wheel_input(t: InputEventScreenTouch) -> void:
	var s := _wheel_slice(t.position)
	var dist := (t.position - _wheel_center()).length()
	if t.pressed:
		_wheel_hover = s
		if s == -1 and dist > _h * 0.42:
			wheel_open = false
	else:
		if s != -1:
			GameInput.weapon_select = WeaponData.ORDER[s]
			_haptic(18)
			wheel_open = false
		elif dist < _h * 0.09:
			wheel_open = false
	_fingers.clear()

# ------------------------------------------------------------------ frame
func _process(delta: float) -> void:
	if not visible:
		return
	for id in buttons:
		buttons[id].press_t = maxf(buttons[id].press_t - delta * 5.0, 0.0)
	# hold the stick at the rim to break into a sprint
	if _stick_active and _stick_vec.length() > 0.96 and _stick_vec.y < 0.3:
		_rim_time += delta
	else:
		_rim_time = 0.0
	_sprint_auto = _rim_time > 0.35
	GameInput.sprint = (_sprint_lock and _stick_active) or _sprint_auto
	if player:
		if player.hp < _last_hp - 0.5:
			_hurt = 1.0
		_last_hp = player.hp
	_hurt = maxf(_hurt - delta * 1.6, 0.0)
	queue_redraw()

# ------------------------------------------------------------------ drawing
func _disc(c: Vector2, r: float, active: bool, accent := false) -> void:
	var fill := GLASS
	if active:
		fill = Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.32) if accent else Color(1, 1, 1, 0.16)
	draw_circle(c, r, fill)
	var rim := RIM
	if active:
		rim = ACCENT if accent else Color(1, 1, 1, 0.75)
	draw_arc(c, r, 0, TAU, 64, rim, maxf(2.0, r * 0.035), true)

func _draw() -> void:
	var w: WeaponSystem = player.weapons if player else null
	var gun: bool = w != null and w.is_gun()
	if _hurt > 0.0 or (player and player.hp < 35.0):
		var low := player != null and player.hp < 35.0
		var a := _hurt * 0.45 + ((0.18 + 0.1 * sin(Time.get_ticks_msec() * 0.006)) if low else 0.0)
		for i in 6:
			var m := float(i) * _h * 0.025
			draw_rect(Rect2(Vector2(m, m), size - Vector2(m, m) * 2.0), Color(0.6, 0.0, 0.0, a * (0.2 - i * 0.03)), false, _h * 0.025)
	_draw_stick()
	for id in ["aim", "reload", "heavy", "crouch", "jump", "fire_l"]:
		var b: Dictionary = buttons[id]
		if b.hidden:
			continue
		var toggled: bool = (id == "aim" and GameInput.aim) or (id == "crouch" and GameInput.crouch)
		var on: bool = b.held or toggled
		var r: float = b.r * (1.0 - b.press_t * 0.06)
		_disc(b.c, r, on, toggled)
		_icon(id, b.c, r, ACCENT if toggled else ICON, gun)
		if id == "reload" and w and w._reloading > 0.0:
			var p: float = 1.0 - w._reloading / float(w.data().reload)
			draw_arc(b.c, r + 5, -PI / 2, -PI / 2 + TAU * p, 48, ACCENT, 4.0, true)
	_draw_fire(w, gun)
	_draw_weapon_card(w, gun)
	_draw_menu()
	if wheel_open:
		_draw_wheel(w)

func _draw_stick() -> void:
	var r := _h * 0.12
	var o := _stick_origin if _stick_active else Vector2(_safe.position.x + _h * 0.3, _safe.end.y - _h * 0.27)
	var alpha := 1.0 if _stick_active else 0.45
	draw_circle(o, r, Color(0.04, 0.05, 0.07, 0.3 * alpha))
	draw_arc(o, r, 0, TAU, 64, Color(1, 1, 1, 0.35 * alpha), 2.0, true)
	if _stick_active and _stick_vec.length() > 0.15:
		var ang := _stick_vec.angle()
		draw_arc(o, r, ang - 0.5, ang + 0.5, 24, ACCENT if GameInput.sprint else Color(1, 1, 1, 0.85), 4.0, true)
	var knob := o + _stick_vec * r * 0.62
	draw_circle(knob, r * 0.36, Color(1, 1, 1, 0.22 * alpha + 0.1))
	draw_arc(knob, r * 0.36, 0, TAU, 40, Color(1, 1, 1, 0.8 * alpha), 2.0, true)
	if _stick_active or _sprint_lock:
		var chip := o + Vector2(0, -r * 1.9)
		var lit := _sprint_lock or _sprint_auto
		draw_circle(chip, r * 0.3, Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.35) if lit else GLASS)
		draw_arc(chip, r * 0.3, 0, TAU, 32, ACCENT if lit else RIM, 2.0, true)
		_chevrons(chip, r * 0.12, ACCENT if lit else ICON, -1, 2)
		if not _sprint_lock and _stick_active:
			_text(chip + Vector2(0, -r * 0.48), "SLIDE UP: SPRINT LOCK", int(_h * 0.016), Color(1, 1, 1, 0.55))
	else:
		_text(o + Vector2(0, r + _h * 0.03), "MOVE", int(_h * 0.018), Color(1, 1, 1, 0.4))

func _draw_fire(w: WeaponSystem, gun: bool) -> void:
	var b: Dictionary = buttons.fire
	var r: float = b.r * (1.0 - b.press_t * 0.07)
	var c: Vector2 = b.c
	draw_circle(c, r, Color(0.55, 0.06, 0.05, 0.55) if b.held else Color(0.08, 0.02, 0.02, 0.45))
	draw_arc(c, r, 0, TAU, 72, Color(1, 0.35, 0.3, 0.9) if b.held else Color(1, 1, 1, 0.45), maxf(2.5, r * 0.03), true)
	if gun and w:
		var mag: int = w.data().mag
		var left: int = w.ammo[w.current]
		var ring := r + _h * 0.018
		if w._reloading > 0.0:
			var p: float = 1.0 - w._reloading / float(w.data().reload)
			draw_arc(c, ring, -PI / 2, -PI / 2 + TAU * p, 64, ACCENT, 5.0, true)
		elif mag <= 12:
			var gap := 0.08
			var seg := TAU / mag
			for i in mag:
				var a0 := -PI / 2 + i * seg + gap * 0.5
				draw_arc(c, ring, a0, a0 + seg - gap, 8, Color(1, 1, 1, 0.9) if i < left else Color(1, 1, 1, 0.15), 5.0, true)
		else:
			draw_arc(c, ring, -PI / 2, -PI / 2 + TAU, 64, Color(1, 1, 1, 0.15), 5.0, true)
			if left > 0:
				var frac := float(left) / mag
				draw_arc(c, ring, -PI / 2, -PI / 2 + TAU * frac, 64, Color(1, 0.4, 0.3) if frac < 0.25 else Color(1, 1, 1, 0.9), 5.0, true)
	_icon("fire", c, r, ICON, gun)

func _draw_weapon_card(w: WeaponSystem, gun: bool) -> void:
	if w == null:
		return
	var rect := _card_rect()
	var sl := rect.size.y * 0.3
	var pts := PackedVector2Array([rect.position + Vector2(sl, 0), rect.position + Vector2(rect.size.x, 0),
		rect.end - Vector2(sl, 0), rect.position + Vector2(0, rect.size.y)])
	draw_colored_polygon(pts, Color(0.04, 0.05, 0.07, 0.55))
	pts.append(pts[0])
	draw_polyline(pts, RIM, 2.0, true)
	draw_line(pts[0] + Vector2(0, 2), pts[1] + Vector2(0, 2), ACCENT, 3.0, true)
	_text(rect.position + Vector2(rect.size.x * 0.46, rect.size.y * 0.36), String(w.data().label).to_upper(), int(_h * 0.024), ICON)
	var sub := "MELEE"
	if gun:
		sub = ("%d / %d" % [w.ammo[w.current], w.data().mag]) if w._reloading <= 0.0 else "RELOADING"
	_text(rect.position + Vector2(rect.size.x * 0.46, rect.size.y * 0.72), sub, int(_h * 0.03), ACCENT if w._reloading > 0.0 else Color(1, 1, 1, 0.75))
	_swap_icon(rect.end - Vector2(rect.size.y * 0.6, rect.size.y * 0.5), rect.size.y * 0.2, Color(1, 1, 1, 0.7))

func _draw_menu() -> void:
	var b: Dictionary = buttons.menu
	_disc(b.c, b.r, b.press_t > 0.5)
	for i in 3:
		var y: float = b.c.y + (i - 1) * b.r * 0.35
		draw_line(Vector2(b.c.x - b.r * 0.45, y), Vector2(b.c.x + b.r * 0.45, y), ICON, 2.5, true)
	if player == null:
		return
	# slanted, segmented health bar beside the menu button
	var x0: float = b.c.x + b.r + _h * 0.025
	var y0: float = b.c.y - _h * 0.012
	var segs := 10
	var sw := _h * 0.042
	var hgt := _h * 0.024
	var hp := clampf(player.hp / 100.0, 0.0, 1.0)
	for i in segs:
		var f := clampf(hp * segs - i, 0.0, 1.0)
		var p0 := Vector2(x0 + i * (sw + 4), y0)
		var poly := PackedVector2Array([p0 + Vector2(6, 0), p0 + Vector2(sw + 6, 0), p0 + Vector2(sw, hgt), p0 + Vector2(0, hgt)])
		draw_colored_polygon(poly, Color(0, 0, 0, 0.4))
		if f > 0.0:
			var col := Color(0.95, 0.95, 0.95, 0.9) if hp > 0.35 else Color(1.0, 0.28, 0.22, 0.95)
			draw_colored_polygon(PackedVector2Array([poly[0], poly[0].lerp(poly[1], f), poly[3].lerp(poly[2], f), poly[3]]), col)

func _draw_wheel(w: WeaponSystem) -> void:
	var c := _wheel_center()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.45))
	var n := WeaponData.ORDER.size()
	var r0 := _h * 0.1
	var r1 := _h * 0.4
	for i in n:
		var a0 := -PI / 2 - PI / n + i * TAU / n + 0.02
		var a1 := a0 + TAU / n - 0.04
		var pts := PackedVector2Array()
		for k in 9:
			pts.append(c + Vector2.from_angle(lerpf(a0, a1, k / 8.0)) * r1)
		for k in 9:
			pts.append(c + Vector2.from_angle(lerpf(a1, a0, k / 8.0)) * r0)
		var id: String = WeaponData.ORDER[i]
		var cur: bool = w != null and w.current == id
		var fill := Color(0.05, 0.06, 0.08, 0.72)
		if i == _wheel_hover:
			fill = Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.45)
		elif cur:
			fill = Color(1, 1, 1, 0.18)
		draw_colored_polygon(pts, fill)
		var mid := c + Vector2.from_angle((a0 + a1) * 0.5) * (r0 + r1) * 0.5
		_text(mid, String(WeaponData.W[id].label).to_upper(), int(_h * 0.02), ACCENT if cur else ICON)
	draw_circle(c, r0 * 0.9, Color(0.05, 0.06, 0.08, 0.85))
	_text(c, "CLOSE", int(_h * 0.02), Color(1, 1, 1, 0.7))

# ------------------------------------------------------------------ icons
func _text(c: Vector2, s: String, fs: int, col: Color) -> void:
	var sz := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var p := c - Vector2(sz.x * 0.5, -fs * 0.35)
	draw_string_outline(_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.5))
	draw_string(_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

func _chevrons(c: Vector2, s: float, col: Color, dir := -1, count := 2) -> void:
	# dir -1 points up, +1 points down
	for i in count:
		var y := c.y + (i - (count - 1) * 0.5) * s * 0.9 * -dir
		draw_polyline(PackedVector2Array([Vector2(c.x - s, y - s * 0.5 * dir), Vector2(c.x, y + s * 0.5 * dir),
			Vector2(c.x + s, y - s * 0.5 * dir)]), col, maxf(2.5, s * 0.22), true)

func _swap_icon(c: Vector2, s: float, col: Color) -> void:
	draw_line(c + Vector2(-s, -s * 0.4), c + Vector2(s, -s * 0.4), col, 2.0, true)
	draw_polyline(PackedVector2Array([c + Vector2(s * 0.5, -s * 0.85), c + Vector2(s, -s * 0.4), c + Vector2(s * 0.5, s * 0.05)]), col, 2.0, true)
	draw_line(c + Vector2(s, s * 0.45), c + Vector2(-s, s * 0.45), col, 2.0, true)
	draw_polyline(PackedVector2Array([c + Vector2(-s * 0.5, 0.0), c + Vector2(-s, s * 0.45), c + Vector2(-s * 0.5, s * 0.9)]), col, 2.0, true)

func _icon(id: String, c: Vector2, r: float, col: Color, gun: bool) -> void:
	var s := r * 0.42
	var lw := maxf(2.5, r * 0.06)
	match id:
		"fire", "fire_l":
			if gun:
				var bw := s * 0.42
				draw_rect(Rect2(c + Vector2(-bw, -s * 0.2), Vector2(bw * 2, s * 1.1)), col)
				var tip := PackedVector2Array()
				for k in 13:
					var a := PI + k * PI / 12.0
					tip.append(c + Vector2(0, -s * 0.2) + Vector2(cos(a) * bw, sin(a) * s * 0.85))
				draw_colored_polygon(tip, col)
				draw_line(c + Vector2(-bw, s * 0.62), c + Vector2(bw, s * 0.62), Color(0, 0, 0, 0.5), lw * 0.6)
			else:
				for k in 3:
					var off := Vector2(-s * 0.45 + k * s * 0.45, 0)
					draw_arc(c + off + Vector2(s * 1.2, s * 0.6), s * 1.5, PI * 1.08, PI * 1.38, 16, col, lw, true)
		"aim":
			draw_arc(c, s * 0.8, 0, TAU, 40, col, lw, true)
			for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				draw_line(c + d * s * 0.45, c + d * s * 1.15, col, lw, true)
			draw_circle(c, lw * 0.6, col)
		"jump":
			_chevrons(c, s * 0.7, col, -1, 2)
		"crouch":
			_chevrons(c + Vector2(0, -s * 0.15), s * 0.7, col, 1, 1)
			draw_line(c + Vector2(-s * 0.8, s * 0.6), c + Vector2(s * 0.8, s * 0.6), col, lw, true)
		"reload":
			draw_arc(c, s * 0.75, -PI * 0.15, PI * 1.45, 32, col, lw, true)
			var tp := c + Vector2.from_angle(-PI * 0.15) * s * 0.75
			draw_colored_polygon(PackedVector2Array([tp + Vector2(-s * 0.4, -s * 0.05), tp + Vector2(s * 0.25, -s * 0.35), tp + Vector2(s * 0.15, s * 0.35)]), col)
		"heavy":
			for k in 8:
				var a := k * TAU / 8.0
				var l0 := s * (0.3 if k % 2 == 0 else 0.45)
				draw_line(c + Vector2.from_angle(a) * l0, c + Vector2.from_angle(a) * s * (1.1 if k % 2 == 0 else 0.8), col, lw, true)
			draw_circle(c, s * 0.18, col)
