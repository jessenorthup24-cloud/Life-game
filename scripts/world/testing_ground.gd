extends Node3D
## Builds the testing ground: movement course, shooting range, physics
## playground, melee yard, zombie pen, character lineup and the animation
## viewer. Everything is generated here so it stays easy to tweak.

const CHARACTERS := ["BusinessMan_Shirt", "BusinessMan_Suit", "BusinessWoman", "FactoryMan", "Male_Beach",
	"Male_Casual1", "Male_Casual2", "Male_Constructor", "Male_Doctor", "Male_Engineer", "Male_FireMan",
	"Male_Greengrocer", "Male_Hoodie", "Male_Jacket", "Male_Police", "Male_Prisoner", "Male_Teacher",
	"Male_T_shirt", "Male_Waiter1", "Male_Waiter2", "Man_Fitness", "Woman_Casual1", "Woman_Casual3",
	"Woman_Waiter1", "Woman_Waiter2", "Women_Beach", "Women_Casual2", "Women_Coat", "Women_Doctor",
	"Women_Fitness", "Women_Greengrocer", "Women_Police", "Women_Prisoner", "Women_Teacher"]

const LINEUP_ANIMS := ["action_adventure/idle", "action_adventure/idle_2", "action_adventure/idle_3",
	"pro_melee_axe/standing_taunt_battlecry", "pro_melee_axe/unarmed_idle_looking_ver_1",
	"male_injured/injured_wave_idle", "pro_melee_axe/standing_taunt_chest_thump", "locomotion/idle",
	"action_adventure/idle_4", "action_adventure/idle_5", "male_injured/injured_hurting_idle",
	"pro_melee_axe/standing_idle_looking_ver_2", "scary_zombie/zombie_scream", "pistol/pistol_kneeling_idle",
	"rifle_8_way/idle_aiming", "male_injured/injured_stumble_idle"]

var player: Player
var hud: Control
var viewer: Node3D
var viewer_body: Humanoid
var viewer_player: AnimationPlayer
var viewer_cam: Camera3D
var sun: DirectionalLight3D
var _grid_mat: StandardMaterial3D
var _mats := {}
var _zombie_spawn := Vector3(34, 0, 34)

func _ready() -> void:
	_environment()
	_ground()
	_movement_course(Vector3(0, 0, -30))
	_shooting_range(Vector3(30, 0, 0))
	_physics_playground(Vector3(-32, 0, 0))
	_melee_yard(Vector3(0, 0, 30))
	_zombie_pen(_zombie_spawn)
	_lineup(Vector3(-34, 0, -34))
	_viewer(Vector3(-60, 0, -60))
	_weapon_table(Vector3(4, 0, 3))
	player = Player.new()
	player.name = "Player"
	add_child(player)
	player.global_position = Vector3(0, 0.1, 6)
	player.spawn_point = player.global_position
	hud = load("res://scripts/ui/hud.gd").new()
	hud.name = "HUD"
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(hud)
	hud.setup(self)

# ------------------------------------------------------------ helpers
func mat(color: Color, rough := 0.85, metal := 0.0) -> StandardMaterial3D:
	var key := "%s_%s_%s" % [color.to_html(), rough, metal]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = rough
		m.metallic = metal
		_mats[key] = m
	return _mats[key]

func static_box(pos: Vector3, size: Vector3, m: Material, rot := Vector3.ZERO, surface := "concrete") -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.set_meta("surface", surface)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	sb.add_child(mi)
	add_child(sb)
	sb.position = pos
	sb.rotation = rot
	return sb

func rigid_box(pos: Vector3, size: Vector3, mass: float, m: Material, surface := "wood") -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.mass = mass
	rb.collision_layer = 8
	rb.collision_mask = 1 | 2 | 4 | 8 | 16
	rb.set_meta("surface", surface)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	rb.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	rb.add_child(mi)
	rb.can_sleep = true
	add_child(rb)
	rb.position = pos
	return rb

func rigid_cyl(pos: Vector3, radius: float, height: float, mass: float, m: Material, surface := "metal") -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.mass = mass
	rb.collision_layer = 8
	rb.collision_mask = 1 | 2 | 4 | 8 | 16
	rb.set_meta("surface", surface)
	var cs := CollisionShape3D.new()
	var shp := CylinderShape3D.new()
	shp.radius = radius
	shp.height = height
	cs.shape = shp
	rb.add_child(cs)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 14
	mi.mesh = cm
	mi.material_override = m
	rb.add_child(mi)
	add_child(rb)
	rb.position = pos
	return rb

func label(pos: Vector3, text: String, size := 96) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = 18
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	l.modulate = Color(1, 1, 1, 0.95)
	add_child(l)
	l.position = pos

# ------------------------------------------------------------ world
func _environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.32, 0.5, 0.78)
	sm.sky_horizon_color = Color(0.72, 0.78, 0.86)
	sm.ground_horizon_color = Color(0.6, 0.62, 0.64)
	sm.ground_bottom_color = Color(0.25, 0.25, 0.27)
	sm.sun_angle_max = 20.0
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.05
	env.fog_enabled = true
	env.fog_light_color = Color(0.7, 0.76, 0.84)
	env.fog_density = 0.0025
	env.fog_sky_affect = 0.3
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.light_energy = 1.25
	sun.light_color = Color(1.0, 0.96, 0.9)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 55.0
	sun.shadow_blur = 1.2
	add_child(sun)

func _grid_texture() -> ImageTexture:
	var s := 256
	var img := Image.create(s, s, true, Image.FORMAT_RGB8)
	img.fill(Color(0.42, 0.44, 0.45))
	for i in s:
		for j in s:
			var major := i < 3 or j < 3
			var minor := (i % 64) < 1 or (j % 64) < 1
			if major:
				img.set_pixel(i, j, Color(0.25, 0.27, 0.28))
			elif minor:
				img.set_pixel(i, j, Color(0.36, 0.38, 0.39))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _ground() -> void:
	_grid_mat = StandardMaterial3D.new()
	_grid_mat.albedo_texture = _grid_texture()
	_grid_mat.uv1_triplanar = true
	_grid_mat.uv1_world_triplanar = true
	_grid_mat.uv1_scale = Vector3(0.25, 0.25, 0.25)  # 4 m major grid
	_grid_mat.roughness = 0.9
	_grid_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var g := static_box(Vector3(0, -0.5, 0), Vector3(240, 1, 240), _grid_mat)
	g.name = "Ground"
	# perimeter walls
	var wm := mat(Color(0.55, 0.57, 0.6))
	for i in 4:
		var a := i * PI / 2
		static_box(Vector3(sin(a) * 120, 2, cos(a) * 120), Vector3(240, 4, 1), wm, Vector3(0, a, 0))

# ------------------------------------------------------------ zones
func _movement_course(o: Vector3) -> void:
	label(o + Vector3(0, 4.5, 6), "MOVEMENT")
	var cm := mat(Color(0.82, 0.62, 0.32))
	# ramps of increasing angle
	var angles := [10, 20, 30, 40, 50]
	for i in angles.size():
		var a := deg_to_rad(angles[i])
		var length := 6.0
		var h := sin(a) * length
		var x := -14.0 + i * 4.0
		static_box(o + Vector3(x, h * 0.5 - 0.05, -cos(a) * length * 0.5), Vector3(3, 0.1, length), cm, Vector3(a, 0, 0))
		static_box(o + Vector3(x, h * 0.5, -cos(a) * length - 1.5), Vector3(3, h, 3), _grid_mat)
		label(o + Vector3(x, h + 1.2, -cos(a) * length - 1.5), "%d°" % angles[i], 64)
	# stairs: visual steps, smooth collision ramp underneath
	var sm := mat(Color(0.7, 0.7, 0.72))
	var steps := 16
	var rise := 0.18
	var run := 0.3
	for i in steps:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(3, rise * (i + 1), run)
		mi.mesh = bm
		mi.material_override = sm
		add_child(mi)
		mi.position = o + Vector3(8, rise * (i + 1) * 0.5, -i * run)
	var total_h := rise * steps
	var total_l := run * steps
	var ra := atan2(total_h, total_l)
	var ramp := static_box(o + Vector3(8, total_h * 0.5 - 0.02, -total_l * 0.5 + run * 0.5), Vector3(3, 0.04, sqrt(total_h * total_h + total_l * total_l)), sm, Vector3(ra, 0, 0))
	ramp.get_child(1).visible = false
	static_box(o + Vector3(8, total_h * 0.5, -total_l - 2.0), Vector3(3, total_h, 4), _grid_mat)
	label(o + Vector3(8, total_h + 1.4, -total_l - 2), "STAIRS", 64)
	# jump boxes
	for i in 4:
		var h2 := 0.4 + i * 0.35
		static_box(o + Vector3(14 + i * 2.2, h2 * 0.5, -2), Vector3(1.6, h2, 1.6), cm)
	# drop towers: 4.5 m (roll / hard landing) and 7 m
	for t in [[Vector3(20, 0, -10), 4.5], [Vector3(25, 0, -10), 7.0]]:
		var p: Vector3 = o + t[0]
		var h3: float = t[1]
		static_box(p + Vector3(0, h3 * 0.5, 0), Vector3(3, h3, 3), _grid_mat)
		var ra2 := atan2(h3, 12.0)
		static_box(p + Vector3(0, h3 * 0.5, 6.0 + 1.5), Vector3(2, 0.1, sqrt(h3 * h3 + 144.0)), cm, Vector3(ra2, 0, 0))
		label(p + Vector3(0, h3 + 1.2, 0), "%.1fm drop" % h3, 56)
	# low ceiling crawl tunnel for crouch
	static_box(o + Vector3(-20, 1.4, -6), Vector3(3, 0.2, 6), sm)
	static_box(o + Vector3(-21.6, 0.7, -6), Vector3(0.2, 1.4, 6), sm)
	static_box(o + Vector3(-18.4, 0.7, -6), Vector3(0.2, 1.4, 6), sm)
	label(o + Vector3(-20, 2.4, -6), "CROUCH", 56)

func _shooting_range(o: Vector3) -> void:
	label(o + Vector3(0, 4.5, 0), "SHOOTING RANGE")
	var wood := mat(Color(0.62, 0.45, 0.28))
	var steel := mat(Color(0.35, 0.37, 0.4), 0.4, 0.8)
	# firing line bench
	static_box(o + Vector3(0, 0.45, 2), Vector3(10, 0.9, 0.8), wood, Vector3.ZERO, "wood")
	for i in 4:
		var dist: float = [10.0, 25.0, 50.0, 100.0][i]
		var x := -6.0 + i * 4.0
		var p := o + Vector3(dist, 0, x)
		var board := static_box(p + Vector3(0, 1.2, 0), Vector3(0.1, 1.8, 1.0), mat(Color(0.92, 0.9, 0.84)), Vector3.ZERO, "wood")
		board.name = "Target%d" % i
		static_box(p + Vector3(-0.06, 1.35, 0), Vector3(0.02, 0.5, 0.5), mat(Color(0.85, 0.15, 0.1)), Vector3.ZERO, "wood")
		label(p + Vector3(0, 2.6, 0), "%dm" % int(dist), 64)
	# swinging steel plates on hinges
	for i in 5:
		var p := o + Vector3(18, 0, -8 + i * 1.2)
		static_box(p + Vector3(0, 2.0, 0), Vector3(0.1, 0.1, 1.0), steel, Vector3.ZERO, "metal")
		var plate := rigid_box(p + Vector3(0, 1.55, 0), Vector3(0.04, 0.6, 0.45), 6.0, steel, "metal")
		var hj := HingeJoint3D.new()
		add_child(hj)
		hj.global_position = p + Vector3(0, 1.95, 0)
		hj.node_a = hj.get_path_to(plate)
		hj.node_b = NodePath("")
	# cans and bottles on a table
	static_box(o + Vector3(12, 0.5, 6), Vector3(1, 1, 4), wood, Vector3.ZERO, "wood")
	for i in 10:
		var c := rigid_cyl(o + Vector3(12, 1.09, 4.4 + i * 0.35), 0.035, 0.12, 0.35,
			mat(Color.from_hsv(i * 0.1, 0.7, 0.85), 0.4, 0.6), "metal")
		c.name = "Can%d" % i
	# barrel row at the back
	for i in 6:
		rigid_cyl(o + Vector3(35, 0.45, -6 + i * 1.6), 0.3, 0.9, 30.0, mat(Color(0.2, 0.35, 0.6), 0.5, 0.5))

func _physics_playground(o: Vector3) -> void:
	label(o + Vector3(0, 5, 0), "PHYSICS")
	var crate := mat(Color(0.7, 0.52, 0.3))
	# crate pyramid
	var size := 0.7
	for row in 5:
		for i in 5 - row:
			rigid_box(o + Vector3(-4, size * 0.5 + row * size, -2 + i * (size + 0.02) + row * size * 0.5), Vector3.ONE * size, 18.0, crate)
	# barrels
	for i in 5:
		rigid_cyl(o + Vector3(2, 0.45, -4 + i * 0.8), 0.3, 0.9, 35.0, mat(Color(0.75, 0.18, 0.12), 0.5, 0.4))
	# dominoes
	for i in 18:
		rigid_box(o + Vector3(-8 + i * 0.45, 0.6, 6), Vector3(0.12, 1.2, 0.6), 6.0, mat(Color(0.95, 0.95, 0.95)))
	# heavy vs light boxes
	rigid_box(o + Vector3(5, 0.6, 3), Vector3(1.2, 1.2, 1.2), 400.0, mat(Color(0.3, 0.3, 0.32), 0.5, 0.6), "metal").name = "HeavyBox"
	rigid_box(o + Vector3(7, 0.3, 3), Vector3(0.6, 0.6, 0.6), 3.0, mat(Color(0.95, 0.85, 0.5)), "wood").name = "LightBox"
	# wrecking ball on a pin
	var post := o + Vector3(-2, 0, -9)
	static_box(post + Vector3(0, 6, 0), Vector3(6, 0.3, 0.3), mat(Color(0.4, 0.4, 0.42), 0.5, 0.7), Vector3.ZERO, "metal")
	var ball := RigidBody3D.new()
	ball.mass = 120.0
	ball.collision_layer = 8
	ball.collision_mask = 1 | 2 | 4 | 8 | 16
	ball.set_meta("surface", "metal")
	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 0.6
	cs.shape = sp
	ball.add_child(cs)
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.6
	sm.height = 1.2
	mi.mesh = sm
	mi.material_override = mat(Color(0.15, 0.15, 0.16), 0.3, 0.9)
	ball.add_child(mi)
	add_child(ball)
	ball.global_position = post + Vector3(2.5, 4.0, 0)
	var pj := PinJoint3D.new()
	add_child(pj)
	pj.global_position = post + Vector3(0, 6, 0)
	pj.node_a = pj.get_path_to(ball)
	var chain := MeshInstance3D.new()
	var chm := CylinderMesh.new()
	chm.top_radius = 0.03
	chm.bottom_radius = 0.03
	chm.height = 1.0
	chain.mesh = chm
	chain.material_override = mat(Color(0.3, 0.3, 0.3), 0.4, 0.9)
	add_child(chain)
	chain.set_script(load("res://scripts/world/rope_visual.gd"))
	chain.set("a", pj)
	chain.set("b", ball)
	# seesaw
	static_box(o + Vector3(8, 0.35, -6), Vector3(0.4, 0.7, 2), mat(Color(0.4, 0.4, 0.4)))
	var plank := rigid_box(o + Vector3(8, 0.78, -6), Vector3(6, 0.12, 1.6), 25.0, crate)
	var hj := HingeJoint3D.new()
	add_child(hj)
	hj.global_position = o + Vector3(8, 0.72, -6)
	hj.node_a = hj.get_path_to(plank)

func _melee_yard(o: Vector3) -> void:
	label(o + Vector3(0, 4.5, 0), "MELEE YARD")
	for i in 4:
		var d := Enemy.new()
		d.mode = "dummy"
		add_child(d)
		d.global_position = o + Vector3(-6 + i * 4, 0, -2)
		d.rotation.y = 0.0
	# hanging heavy bags
	var beam := mat(Color(0.35, 0.25, 0.18))
	static_box(o + Vector3(0, 3.2, 5), Vector3(12, 0.25, 0.25), beam, Vector3.ZERO, "wood")
	for x in [-4.0, 0.0, 4.0]:
		if absf(x) > 3.5:
			static_box(o + Vector3(x * 1.5, 1.6, 5), Vector3(0.25, 3.2, 0.25), beam, Vector3.ZERO, "wood")
		var bag := RigidBody3D.new()
		bag.mass = 35.0
		bag.collision_layer = 8
		bag.collision_mask = 1 | 2 | 4 | 8 | 16
		bag.set_meta("surface", "flesh")
		bag.angular_damp = 1.5
		bag.linear_damp = 0.3
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.3
		cap.height = 1.3
		cs.shape = cap
		bag.add_child(cs)
		var mi := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.radius = 0.3
		cm.height = 1.3
		mi.mesh = cm
		mi.material_override = mat(Color(0.55, 0.12, 0.1), 0.7)
		bag.add_child(mi)
		add_child(bag)
		bag.global_position = o + Vector3(x, 1.95, 5)
		var pj := PinJoint3D.new()
		add_child(pj)
		pj.global_position = o + Vector3(x, 3.1, 5)
		pj.node_a = pj.get_path_to(bag)
	# breakable-looking crate stack and posts to hit
	for i in 3:
		static_box(o + Vector3(8, 0.9, -6 + i * 2), Vector3(0.3, 1.8, 0.3), beam, Vector3.ZERO, "wood")
	for i in 6:
		rigid_box(o + Vector3(-9, 0.35 + (i % 3) * 0.7, -4 + int(i / 3.0) * 0.8), Vector3(0.6, 0.6, 0.6), 10.0, mat(Color(0.7, 0.52, 0.3)))

func _zombie_pen(o: Vector3) -> void:
	label(o + Vector3(0, 4.5, 0), "ZOMBIES")
	var fm := mat(Color(0.45, 0.45, 0.42), 0.6, 0.5)
	for side in 4:
		var a := side * PI / 2
		var p := o + Vector3(sin(a), 0, cos(a)) * 10
		if side == 2:
			# gap in the fence facing the spawn
			static_box(p + Vector3(-6.5, 0.9, 0), Vector3(7, 1.8, 0.15), fm, Vector3(0, a, 0), "metal")
			static_box(p + Vector3(6.5, 0.9, 0), Vector3(7, 1.8, 0.15), fm, Vector3(0, a, 0), "metal")
		else:
			static_box(p + Vector3(0, 0.9, 0), Vector3(20, 1.8, 0.15), fm, Vector3(0, a, 0), "metal")
	spawn_zombies(3)

func spawn_zombies(n: int) -> void:
	for i in n:
		var z := Enemy.new()
		z.mode = "zombie"
		z.runner = randf() < 0.35
		add_child(z)
		z.global_position = _zombie_spawn + Vector3(randf_range(-6, 6), 0.1, randf_range(-6, 6))
		z.target = player
	await get_tree().process_frame
	for z in get_tree().get_nodes_in_group("enemies"):
		if z.mode == "zombie":
			z.target = player

func _lineup(o: Vector3) -> void:
	label(o + Vector3(0, 4.5, 0), "CHARACTERS")
	for i in CHARACTERS.size():
		var h := Humanoid.new()
		add_child(h)
		h.setup(CHARACTERS[i], "01_A", Color.WHITE, ["unarmed"])
		h.tree.active = false
		var ap := AnimationPlayer.new()
		AnimDB.add_all_to(ap)
		h.model.add_child(ap)
		var anim: String = LINEUP_ANIMS[i % LINEUP_ANIMS.size()]
		ap.play(anim)
		ap.get_animation(anim).loop_mode = Animation.LOOP_LINEAR if not anim.contains("taunt") and not anim.contains("scream") else Animation.LOOP_NONE
		ap.animation_finished.connect(func(_n): ap.play(anim))
		ap.seek(randf() * 2.0)
		var row := int(i / 12.0)
		var col := i % 12
		h.position = o + Vector3(-11 + col * 2.0, 0, row * 2.6)
		var l := Label3D.new()
		l.text = CHARACTERS[i].replace("_", " ")
		l.font_size = 36
		l.outline_size = 8
		l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		h.add_child(l)
		l.position = Vector3(0, 2.05, 0)

func _viewer(o: Vector3) -> void:
	viewer = Node3D.new()
	add_child(viewer)
	viewer.position = o
	static_box(o + Vector3(0, 0.1, 0), Vector3(3, 0.2, 3), mat(Color(0.2, 0.2, 0.22)))
	viewer_body = Humanoid.new()
	viewer.add_child(viewer_body)
	viewer_body.position = Vector3(0, 0.2, 0)
	viewer_body.setup("BusinessMan_Shirt", "01_A", Color.WHITE, ["unarmed"])
	viewer_body.tree.active = false
	viewer_player = AnimationPlayer.new()
	AnimDB.add_all_to(viewer_player)
	viewer_body.model.add_child(viewer_player)
	viewer_cam = Camera3D.new()
	viewer.add_child(viewer_cam)
	viewer_cam.look_at_from_position(o + Vector3(0, 1.6, -4.2), o + Vector3(0, 1.0, 0))

func set_viewer_character(n: String) -> void:
	var cur := viewer_player.current_animation
	var pos := viewer_player.current_animation_position
	viewer_body.setup(n, "01_A", Color.WHITE, ["unarmed"])
	viewer_body.tree.active = false
	viewer_player = AnimationPlayer.new()
	AnimDB.add_all_to(viewer_player)
	viewer_body.model.add_child(viewer_player)
	if cur != "":
		viewer_player.play(cur)
		viewer_player.seek(pos)

func _weapon_table(o: Vector3) -> void:
	var wood := mat(Color(0.5, 0.36, 0.22))
	static_box(o + Vector3(0, 0.45, 0), Vector3(1.0, 0.9, 4.2), wood, Vector3.ZERO, "wood")
	var i := 0
	for id in WeaponData.ORDER:
		if id == "unarmed":
			continue
		var w := WeaponData.make_mesh(id)
		add_child(w)
		w.position = o + Vector3(0, 0.95, -1.75 + i * 0.5)
		w.rotation = Vector3(-PI / 2, 0, 0) if WeaponData.W[id].kind == "melee" else Vector3(PI / 2, PI / 2, 0)
		if WeaponData.W[id].kind == "melee":
			w.rotation = Vector3(PI / 2, 0, PI / 2)
		i += 1
	label(o + Vector3(0, 1.8, 0), "WEAPONS (switch on the HUD)", 40)
