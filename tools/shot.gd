extends Node3D
## Close-up weapon fit check. args: weapon,anim,time  VIEW=side|front|top  DIST=m
var frames := 0
func _ready():
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.55,0.62,0.7)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.7,0.7,0.72)
	env.environment = e; add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, 30, 0); add_child(sun)
	var parts = OS.get_cmdline_user_args()[0].split(",")
	var h := Humanoid.new(); add_child(h)
	h.setup("BusinessMan_Shirt")
	h.tree.active = false
	var ap := AnimationPlayer.new(); AnimDB.add_all_to(ap); h.model.add_child(ap)
	ap.play(parts[1]); ap.seek(float(parts[2]), true); ap.speed_scale = 0.0
	var wid = parts[0]
	var d = WeaponData.W[wid]
	var loc = WeaponMount.gun_local(h.skeleton, d.aim_anim, wid) if d.kind == "gun" else WeaponMount.melee_local()
	h.attach("RightHand", WeaponData.make_mesh(wid), loc)
	if d.has("fore") and d.get("support_ik", true) and not OS.has_environment("NOIK"):
		var g = WeaponMount.support_grip(h.skeleton, d.aim_anim, wid)
		h.pose.ik_hand_to_weapon = loc
		h.pose.ik_basis_w = ProceduralPose.SUPPORT_BASIS
		h.pose.ik_palm_n = g.palm_n
		h.pose.ik_fore = (d.fore - d.grip) * float(d.get("scale", 1.0))
		h.pose.ik_weight = 1.0
		h.pose.finger_curl = 1.0
	await get_tree().process_frame
	var hand := h.bone_global("RightHand").origin
	var cam := Camera3D.new(); add_child(cam); cam.fov = 40
	var dist := float(OS.get_environment("DIST")) if OS.has_environment("DIST") else 1.6
	var view := OS.get_environment("VIEW")
	var off := Vector3(dist, 0.15, 0.25) if view == "side" else (Vector3(-dist, 0.2, 0.3) if view == "left" else (Vector3(0.3, 0.25, -dist) if view == "front" else (Vector3(0.3, -0.5, dist * 0.8) if view == "back" else Vector3(0.05, dist, -0.25))))
	var target = hand + Vector3(0.12, -0.05, -0.25)
	if view == "top": cam.look_at_from_position(hand + off, target, Vector3(0, 0, -1))
	else: cam.look_at_from_position(hand + off, target)
func _process(_d):
	frames += 1
	if frames == 8:
		get_viewport().get_texture().get_image().save_png("/tmp/shot_%s.png" % OS.get_environment("VIEW"))
		get_tree().quit()
