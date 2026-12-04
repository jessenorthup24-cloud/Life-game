class_name TouchControls
extends Control
## Multi-touch controls drawn and hit-tested by hand (Godot Buttons only
## track one finger). Left: floating joystick. Right: look-drag area and
## action buttons. The fire button also steers the camera while held.

var buttons := []          # [{id, pos(0..1 of screen), r(fraction of height), label, toggle, on}]
var _fingers := {}         # index -> {kind, id, origin, pos}
var _stick_origin := Vector2.ZERO
var _stick_pos := Vector2.ZERO
var _stick_active := false
var _font: Font

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	buttons = [
		{"id": "fire", "pos": Vector2(0.885, 0.74), "r": 0.105, "label": "FIRE"},
		{"id": "aim", "pos": Vector2(0.745, 0.8), "r": 0.07, "label": "AIM", "toggle": true},
		{"id": "jump", "pos": Vector2(0.94, 0.47), "r": 0.065, "label": "JUMP"},
		{"id": "crouch", "pos": Vector2(0.815, 0.53), "r": 0.06, "label": "CROUCH", "toggle": true},
		{"id": "reload", "pos": Vector2(0.69, 0.6), "r": 0.055, "label": "RELOAD"},
		{"id": "heavy", "pos": Vector2(0.69, 0.6), "r": 0.055, "label": "HEAVY"},
		{"id": "next", "pos": Vector2(0.94, 0.27), "r": 0.05, "label": "NEXT\nWEAPON"},
		{"id": "sprint", "pos": Vector2(0.09, 0.42), "r": 0.06, "label": "SPRINT", "toggle": true},
	]
	for b in buttons:
		b["on"] = false
		b["held"] = false

func set_button_visible(id: String, v: bool) -> void:
	for b in buttons:
		if b.id == id:
			b["hidden"] = not v

func _btn_at(p: Vector2) -> Dictionary:
	var s := size
	for b in buttons:
		if b.get("hidden", false):
			continue
		var c: Vector2 = b.pos * s
		if p.distance_to(c) <= b.r * s.y * 1.15:
			return b
	return {}

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			var b := _btn_at(t.position)
			if not b.is_empty():
				_fingers[t.index] = {"kind": "button", "id": b.id, "pos": t.position}
				_press(b, true)
			elif t.position.x < size.x * 0.42 and t.position.y > size.y * 0.3:
				_fingers[t.index] = {"kind": "stick"}
				_stick_active = true
				_stick_origin = t.position
				_stick_pos = t.position
			elif t.position.y > size.y * 0.1:
				_fingers[t.index] = {"kind": "look", "pos": t.position}
			get_viewport().set_input_as_handled()
		else:
			if _fingers.has(t.index):
				var f: Dictionary = _fingers[t.index]
				if f.kind == "button":
					for b in buttons:
						if b.id == f.id:
							_press(b, false)
				elif f.kind == "stick":
					_stick_active = false
					GameInput.move = Vector2.ZERO
				_fingers.erase(t.index)
		queue_redraw()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if not _fingers.has(d.index):
			return
		var f: Dictionary = _fingers[d.index]
		match f.kind:
			"stick":
				_stick_pos = d.position
				var r := size.y * 0.13
				var v := (_stick_pos - _stick_origin) / r
				if v.length() > 1.0:
					# drag the origin along so the stick never "sticks" at the rim
					_stick_origin = _stick_pos - v.normalized() * r
					v = v.normalized()
				GameInput.move = Vector2(v.x, -v.y)
			"look":
				GameInput.look += d.relative * 1.6 * (1920.0 / maxf(size.x, 1.0))
			"button":
				if f.id == "fire" or f.id == "aim":
					GameInput.look += d.relative * 1.3 * (1920.0 / maxf(size.x, 1.0))
		get_viewport().set_input_as_handled()
		queue_redraw()

func _press(b: Dictionary, down: bool) -> void:
	b.held = down
	if b.get("toggle", false):
		if down:
			b.on = not b.on
	match b.id:
		"fire":
			GameInput.fire = down
		"aim":
			GameInput.aim = b.on
		"crouch":
			GameInput.crouch = b.on
		"sprint":
			GameInput.sprint = b.on
		"jump":
			if down:
				GameInput.jump_pressed = true
				if GameInput.crouch:
					GameInput.crouch = false
					_set_toggle("crouch", false)
		"reload":
			if down:
				GameInput.reload_pressed = true
		"heavy":
			if down:
				GameInput.heavy_pressed = true
		"next":
			if down:
				GameInput.weapon_step = 1

func _set_toggle(id: String, on: bool) -> void:
	for b in buttons:
		if b.id == id:
			b.on = on

func sync_toggles() -> void:
	_set_toggle("aim", GameInput.aim)
	_set_toggle("crouch", GameInput.crouch)
	_set_toggle("sprint", GameInput.sprint)
	queue_redraw()

func _draw() -> void:
	var s := size
	for b in buttons:
		if b.get("hidden", false):
			continue
		var c: Vector2 = b.pos * s
		var r: float = b.r * s.y
		var active: bool = b.held or b.on
		draw_circle(c, r, Color(1, 1, 1, 0.28) if active else Color(0, 0, 0, 0.28))
		draw_arc(c, r, 0, TAU, 48, Color(1, 1, 1, 0.75 if active else 0.45), 3.0, true)
		var fs := int(clampf(r * 0.34, 12, 30))
		var lines: PackedStringArray = String(b.label).split("\n")
		for i in lines.size():
			var w := _font.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
			draw_string(_font, c + Vector2(-w * 0.5, fs * 0.35 + (i - (lines.size() - 1) * 0.5) * fs * 1.1),
				lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.9))
	if _stick_active:
		var r := s.y * 0.13
		draw_circle(_stick_origin, r, Color(0, 0, 0, 0.22))
		draw_arc(_stick_origin, r, 0, TAU, 48, Color(1, 1, 1, 0.5), 3.0, true)
		draw_circle(_stick_origin + (GameInput.move * Vector2(1, -1)) * r, r * 0.42, Color(1, 1, 1, 0.55))
	else:
		var c := Vector2(s.x * 0.16, s.y * 0.75)
		draw_arc(c, s.y * 0.13, 0, TAU, 48, Color(1, 1, 1, 0.18), 2.0, true)
		var t := "MOVE"
		draw_string(_font, c - Vector2(_font.get_string_size(t, 0, -1, 20).x * 0.5, -7), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.35))
