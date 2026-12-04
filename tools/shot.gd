extends Node3D
## Visual check harness: poses characters with weapons and saves PNGs.
## Usage: godot --path . res://tools/shot.tscn -- <case>
var frames := 0
var cam: Camera3D
var cases := []
var hs := []
func _ready():
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.5,0.6,0.7)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.6,0.6,0.65)
	env.environment = e; add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, 30, 0); add_child(sun)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(20,20); g.mesh = pm; add_child(g)
	var poses = OS.get_cmdline_user_args()
	var x := 0.0
	for p in poses:
		var parts = p.split(",")   # weapon,anim,time
		var h := Humanoid.new(); add_child(h)
		h.setup("BusinessMan_Shirt")
		h.position = Vector3(x, 0, 0); x += 1.6
		h.tree.active = false
		var ap := AnimationPlayer.new(); AnimDB.add_all_to(ap); h.model.add_child(ap)
		ap.play(parts[1]); ap.seek(float(parts[2]), true); ap.pause()
		var wid = parts[0]
		if wid != "none":
			var d = WeaponData.W[wid]
			var loc = WeaponMount.gun_local(h.skeleton, d.aim_anim) if d.kind == "gun" else WeaponMount.melee_local()
			h.attach("RightHand", WeaponData.make_mesh(wid), loc)
	cam = Camera3D.new(); add_child(cam)
	var view = OS.get_environment("VIEW")
	var cx = (x - 1.6) * 0.5
	if view == "side": cam.position = Vector3(cx - 0.0, 1.3, 0); cam.look_at_from_position(Vector3(cx + 2.2, 1.4, 0.4), Vector3(cx,1.15,0))
	elif view == "back": cam.look_at_from_position(Vector3(cx+0.4, 1.6, 2.0 + x*0.4), Vector3(cx,1.1,0))
	else: cam.look_at_from_position(Vector3(cx, 1.5, -2.0 - x*0.4), Vector3(cx,1.1,0))
func _process(_d):
	frames += 1
	if frames == 8:
		get_viewport().get_texture().get_image().save_png("/tmp/shot_%s.png" % OS.get_environment("VIEW"))
		get_tree().quit()
