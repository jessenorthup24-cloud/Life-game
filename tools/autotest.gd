extends Node
## Drives the testing ground with scripted input and saves screenshots.
## godot --path . res://tools/autotest.tscn -- <scenario>
var world
var t := 0.0
var shots := {}
var scenario := "move"
func _ready():
	var a = OS.get_cmdline_user_args()
	if a.size() > 0: scenario = a[0]
	world = load("res://scenes/testing_ground.tscn").instantiate()
	add_child(world)
func shot(name):
	if shots.has(name): return
	shots[name] = true
	get_viewport().get_texture().get_image().save_png("/tmp/at_%s.png" % name)
	print("SHOT ", name, " pos=", world.player.global_position, " vel=", world.player.velocity, " stance=", world.player.body.stance, " hp=", world.player.hp, " fps=", Engine.get_frames_per_second())
func _process(d):
	t += d
	var p = world.player
	match scenario:
		"move":
			GameInput.move = Vector2(0, 1) if t > 1.0 and t < 4.0 else Vector2.ZERO
			GameInput.sprint = t > 2.5
			if t > 0.8: shot("idle")
			if t > 2.2: shot("run")
			if t > 3.6: shot("sprint")
			if t > 4.15: shot("stop")
			if t > 4.5 and t < 4.6: GameInput.jump_pressed = true
			if t > 4.8: shot("jump")
			if t > 6.0: quit_now()
		"hands":
			var seq = ["rifle", "shotgun", "sniper"]
			var i = int(t / 2.0)
			Engine.max_fps = 0
			if i >= seq.size(): quit_now(); return
			if not shots.has("ws%d" % i):
				shots["ws%d" % i] = true
				GameInput.weapon_select = seq[i]
			GameInput.aim = true
			if not shots.has("tp"):
				shots["tp"] = true
				p.global_position = Vector3(30, 0, -2)
			p.rig.yaw = -PI / 2
			p.rig.pitch = -0.02
			GameInput.fire = fmod(t, 2.0) > 1.1 and fmod(t, 2.0) < 1.4 and (not GameInput.fire)
			if fmod(t, 2.0) > 1.55:
				if not has_node("SideCam"):
					var c = Camera3D.new(); c.name = "SideCam"; add_child(c)
				var c2: Camera3D = get_node("SideCam")
				var hand = p.body.bone_global("LeftHand").origin
				c2.fov = 35
				c2.look_at_from_position(hand + p.global_transform.basis * Vector3(-1.1, 0.25, -0.4), hand + Vector3(0, 0.0, 0))
				c2.current = true
				if fmod(t, 2.0) > 1.85: shot("hand_%s" % seq[i])
			if fmod(t, 2.0) > 0.9 and fmod(t, 2.0) < 1.1:
				var fr = p.weapons.aim_frame()
				if not fr.is_empty():
					var want = (p.aim_point - fr[1]).normalized()
					print("ALIGN ", seq[i], " err_deg=", rad_to_deg(fr[0].basis.x.normalized().angle_to(want)), " yaw_off=", rad_to_deg(p._aim_yaw_off), " pitch_off=", rad_to_deg(p._aim_pitch_off))
			elif fmod(t, 2.0) > 1.0:
				p.rig.cam.current = true
				if fmod(t, 2.0) > 1.35: shot("back_%s" % seq[i])
		"gun":
			if t > 0.5 and t < 0.6: GameInput.weapon_select = "rifle"
			GameInput.aim = t > 1.0
			GameInput.fire = t > 2.0 and t < 2.6
			if t > 1.8: shot("aim")
			if t > 2.3: shot("fire")
			if t > 3.0 and t < 3.1: GameInput.weapon_select = "pistol"
			if t > 4.0: shot("pistol")
			if t > 5.0: quit_now()
		"melee":
			if not shots.has("ws"):
				shots["ws"] = true
				GameInput.weapon_select = "axe"
			p.rig.yaw = PI   # face the melee yard (+Z)
			if not shots.has("tp"):
				shots["tp"] = true
				p.global_position = Vector3(-2, 0, 22)
			GameInput.move = Vector2(0, 1) if t > 0.5 and t < 1.6 else Vector2.ZERO
			GameInput.fire = (t > 3.2 and t < 3.3) or (t > 3.9 and t < 4.0) or (t > 4.6 and t < 4.7)
			if t > 2.0: shot("melee_run")
			if t > 3.6: shot("swing")
			if t > 4.4: shot("swing2")
			if t > 5.2: shot("swing3")
			if t > 6.5: shot("after")
			if t > 7.0: quit_now()
		"zombie":
			if not shots.has("tp"):
				shots["tp"] = true
				p.global_position = Vector3(34, 0, 27)
				var zs = get_tree().get_nodes_in_group("enemies").filter(func(z): return z.mode == "zombie")
				for i in zs.size():
					zs[i].global_position = Vector3(32.5 + i * 1.5, 0, 33 + i)
					zs[i].target = null
			if not shots.has("ws"):
				shots["ws"] = true
				GameInput.weapon_select = "shotgun"
			GameInput.aim = t > 1.0
			var best = null
			for z in get_tree().get_nodes_in_group("enemies"):
				if z.mode == "zombie" and (best == null or z.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position)): best = z
			if best:
				var to = best.global_position + Vector3(0, 1.2, 0) - p.rig.cam.global_position
				p.rig.yaw = lerp_angle(p.rig.yaw, atan2(-to.x, -to.z), 0.5)
				p.rig.pitch = -0.02
			GameInput.fire = (not GameInput.fire) and t > 2.0
			if t > 3.0: shot("zombie")
			if t > 6.0: shot("zombie2")
			if t > 7.0: quit_now()
func quit_now():
	for e in get_tree().get_nodes_in_group("enemies"): print("ENEMY ", e.mode, " hp=", e.hp, " pos=", e.global_position)
	for e in world.get_children():
		if e is Enemy and e.is_dead(): print("DEAD ", e.mode, " ragdoll bones=", e.body.ragdoll_bodies().size(), " hips=", e.body.ragdoll_bodies()[0].global_position if e.body.ragdoll_bodies().size() else null)
	print("ERRCHECK done t=", t)
	get_tree().quit()
