class_name Fx
## Visual effects: muzzle flashes, tracers, impact sparks, blood, decals,
## shell casings, hit-stop. Everything is capped so mobile stays smooth.

static var _decals := []
static var _shells := []
static var _mats := {}
const MAX_DECALS := 48
const MAX_SHELLS := 24

static func _mat(key: String, color: Color, emission := 0.0, unshaded := true, additive := false) -> StandardMaterial3D:
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		if unshaded:
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if emission > 0.0:
			m.emission_enabled = true
			m.emission = color
			m.emission_energy_multiplier = emission
		if color.a < 1.0 or additive:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if additive:
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[key] = m
	return _mats[key]

static func _root(n: Node) -> Node:
	return n.get_tree().current_scene

static func muzzle_flash(at: Node3D, scale := 1.0) -> void:
	var f := Node3D.new()
	at.add_child(f)
	var mat := _mat("flash", Color(1.0, 0.8, 0.35, 0.95), 4.0, true, true)
	for i in 3:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.28, 0.12) * scale
		q.mesh = qm
		q.material_override = mat
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.rotation = Vector3(i * PI / 3.0 + randf() * 0.6, PI / 2, 0)
		q.position = Vector3(0.1 * scale, 0, 0)
		f.add_child(q)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.75, 0.4)
	l.light_energy = 3.0 * scale
	l.omni_range = 4.0
	f.add_child(l)
	f.rotation.x = randf() * TAU
	f.get_tree().create_timer(0.045, true, false, true).timeout.connect(f.queue_free)

static func tracer(from: Node, a: Vector3, b: Vector3) -> void:
	var len := a.distance_to(b)
	if len < 1.0:
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.012, 0.012, minf(len, 14.0))
	mi.mesh = bm
	mi.material_override = _mat("tracer", Color(1.0, 0.85, 0.5, 0.8), 3.0, true, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root(from).add_child(mi)
	var dir := (b - a).normalized()
	mi.look_at_from_position(a + dir * minf(len, 14.0) * 0.5, b)
	var tw := mi.create_tween()
	tw.tween_property(mi, "global_position", b - dir * minf(len, 14.0) * 0.5, clampf(len / 400.0, 0.02, 0.15))
	tw.tween_callback(mi.queue_free)

static func burst(from: Node, pos: Vector3, normal: Vector3, color: Color, amount := 12, speed := 4.0,
		size := 0.04, life := 0.4, gravity := 9.8) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = amount
	p.lifetime = life
	p.explosiveness = 1.0
	p.direction = Vector3(0, 0, -1)
	p.spread = 55.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -gravity, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var m := BoxMesh.new()
	m.size = Vector3.ONE * size
	p.mesh = m
	p.material_override = _mat("p" + color.to_html(), color, 1.5 if color.r > 0.8 and color.g > 0.5 else 0.0, true)
	_root(from).add_child(p)
	p.global_position = pos
	if normal.length() > 0.1:
		var up := Vector3.UP if absf(normal.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		p.look_at(pos - normal, up)
	p.emitting = true
	p.get_tree().create_timer(life + 0.2).timeout.connect(p.queue_free)

static func impact(from: Node, pos: Vector3, normal: Vector3, kind: String) -> void:
	match kind:
		"flesh":
			burst(from, pos, normal, Color(0.55, 0.02, 0.02), 16, 3.5, 0.035, 0.5)
		"wood":
			burst(from, pos, normal, Color(0.55, 0.38, 0.2), 10, 4.0, 0.04, 0.6)
			burst(from, pos, normal, Color(1.0, 0.8, 0.4), 4, 6.0, 0.015, 0.15, 0.0)
		"metal":
			burst(from, pos, normal, Color(1.0, 0.85, 0.45), 14, 7.0, 0.018, 0.25)
		_:
			burst(from, pos, normal, Color(0.6, 0.6, 0.58), 10, 3.0, 0.04, 0.6)
			burst(from, pos, normal, Color(1.0, 0.8, 0.4), 5, 6.0, 0.015, 0.12, 0.0)
	if kind != "flesh":
		decal(from, pos, normal)

static func decal(from: Node, pos: Vector3, normal: Vector3, parent: Node3D = null) -> void:
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.07, 0.07)
	q.mesh = qm
	q.material_override = _mat("hole", Color(0.05, 0.05, 0.05, 0.9), 0.0, true)
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if parent:
		parent.add_child(q)
	else:
		_root(from).add_child(q)
	var up := Vector3.UP if absf(normal.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	q.look_at_from_position(pos + normal * 0.004, pos + normal * 1.0, up)
	q.rotate_object_local(Vector3.FORWARD, randf() * TAU)
	_decals.append(q)
	while _decals.size() > MAX_DECALS:
		var old = _decals.pop_front()
		if is_instance_valid(old):
			old.queue_free()

static func shell(from: Node, pos: Vector3, eject_dir: Vector3, big := false) -> void:
	var rb := RigidBody3D.new()
	rb.mass = 0.02
	rb.collision_layer = 0
	rb.collision_mask = 1
	var cs := CollisionShape3D.new()
	var shp := CylinderShape3D.new()
	shp.radius = 0.008 if not big else 0.011
	shp.height = 0.03 if not big else 0.06
	cs.shape = shp
	rb.add_child(cs)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = shp.radius
	cm.bottom_radius = shp.radius
	cm.height = shp.height
	cm.radial_segments = 6
	mi.mesh = cm
	var brass := _mat("brass", Color(0.85, 0.65, 0.25), 0.0, false)
	brass.metallic = 0.9
	brass.roughness = 0.3
	mi.material_override = brass
	rb.add_child(mi)
	_root(from).add_child(rb)
	rb.global_position = pos
	rb.rotation = Vector3(randf() * TAU, randf() * TAU, 0)
	rb.linear_velocity = eject_dir * randf_range(2.0, 3.2) + Vector3.UP * randf_range(1.5, 2.5)
	rb.angular_velocity = Vector3(randf_range(-30, 30), randf_range(-30, 30), randf_range(-30, 30))
	_shells.append(rb)
	while _shells.size() > MAX_SHELLS:
		var old = _shells.pop_front()
		if is_instance_valid(old):
			old.queue_free()

## Brief slow-down on heavy hits so impacts land with weight.
static var _hitstop_until := 0
static func hitstop(from: Node, duration := 0.06, scale := 0.05) -> void:
	var now := Time.get_ticks_msec()
	if now < _hitstop_until:
		return
	_hitstop_until = now + int(duration * 1000.0)
	var prev := Engine.time_scale
	if prev < 0.9:
		return  # slow-mo is on; leave it alone
	Engine.time_scale = scale
	from.get_tree().create_timer(duration, true, false, true).timeout.connect(func(): Engine.time_scale = prev)
