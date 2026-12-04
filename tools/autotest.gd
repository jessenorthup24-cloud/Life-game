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
				var bb = p.body.global_transform.basis
				var view_off = Vector3(0.05, 2.3, -0.35) if int(t * 2.0) % 2 == 0 else Vector3(0.15, 0.7, -1.2)
				c2.look_at_from_position(p.global_position + bb * view_off, p.global_position + bb * Vector3(0.05, 1.3, -0.4), bb * Vector3(0, 0, -1) if view_off.y > 2.0 else Vector3.UP)
				c2.current = true
				if fmod(t, 2.0) > 1.7 and fmod(t, 2.0) < 1.85: shot("hand_%s" % seq[i])
				if fmod(t, 2.0) > 1.92: shot("handb_%s" % seq[i])
			if fmod(t, 2.0) > 0.9 and fmod(t, 2.0) < 1.1:
				var fr = p.weapons.aim_frame()
				if not fr.is_empty():
					var want = (p.aim_point - fr[1]).normalized()
					var sk = p.body.skeleton
					var lh = p.body.bone_global("LeftHand")
					var palm = lh * Vector3(0, 0.075, 0)
					var wd = WeaponData.W[seq[i]]
					var fore_w = fr[0] * ((wd.fore - wd.grip) * float(wd.scale))
					var ls = p.body.bone_global("LeftArm").origin
					var la = p.body.bone_global("LeftForeArm").origin
					print("HAND ", seq[i], " palm->fore=", palm.distance_to(fore_w), " local_off=", fr[0].basis.inverse() * (palm - fore_w), " shoulder->fore=", ls.distance_to(fore_w), " arm=", ls.distance_to(la) + la.distance_to(lh.origin), " ikw=", p.body.pose.ik_weight)
					print("ALIGN ", seq[i], " err_deg=", rad_to_deg(fr[0].basis.x.normalized().angle_to(want)), " yaw_off=", rad_to_deg(p._aim_yaw_off), " pitch_off=", rad_to_deg(p._aim_pitch_off))
			if fmod(t, 2.0) > 1.0 and fmod(t, 2.0) <= 1.55:
				p.rig.cam.current = true
				if fmod(t, 2.0) > 1.35: shot("back_%s" % seq[i])
		"reload":
			var seq2 = ["rifle", "shotgun", "pistol", "sniper"]
			var j = int(t / 3.0)
			if j >= seq2.size(): quit_now(); return
			var lt = fmod(t, 3.0)
			if not shots.has("rw%d" % j):
				shots["rw%d" % j] = true
				GameInput.weapon_select = seq2[j]
			if lt > 0.6 and not shots.has("rr%d" % j):
				shots["rr%d" % j] = true
				p.weapons.ammo[seq2[j]] = 0 if seq2[j] != "shotgun" else 4
				GameInput.reload_pressed = true
			if not has_node("SideCam"):
				var c = Camera3D.new(); c.name = "SideCam"; add_child(c); c.fov = 40
			var c3: Camera3D = get_node("SideCam")
			var hand2 = p.body.bone_global("RightHand").origin
			c3.look_at_from_position(hand2 + p.body.global_transform.basis * Vector3(-0.9, 0.35, -0.6), hand2 + Vector3(0, -0.1, 0))
			c3.current = true
			var wsys = p.weapons
			var fr2 = wsys.aim_frame()
			if not fr2.is_empty() and int(t * 4) % 2 == 0:
				print("DBG ", seq2[j], " rel=", snappedf(wsys._reloading, 0.01), " barrel=", fr2[0].basis.x.normalized().snappedf(0.01), " roll=", snappedf(p.body.pose.gun_roll, 0.01), " pitch=", snappedf(p.body.pose.gun_pitch, 0.01), " ikw=", snappedf(p.body.pose.ik_weight, 0.01), " full=", p.body.is_action_playing("full"), " upper=", p.body.is_action_playing("upper"), " stance=", p.body.stance)
			if wsys._reloading > 0.0:
				var pr = 1.0 - wsys._reloading / wsys._reload_total
				for mark in [0.2, 0.45, 0.75]:
					if pr > mark and not shots.has("reload_%s_%s" % [seq2[j], mark]):
						shot("reload_%s_%s" % [seq2[j], mark])
		"jumps":
			if not shots.has("ws"):
				shots["ws"] = true
				GameInput.weapon_select = "rifle"
			GameInput.move = Vector2(0, 1) if t > 0.5 and t < 2.5 else Vector2.ZERO
			if t > 1.2 and t < 1.3: GameInput.jump_pressed = true
			if t > 1.45: shot("rifle_jump")
			if t > 2.4 and not shots.has("ws2"):
				shots["ws2"] = true
				GameInput.weapon_select = "unarmed"
			GameInput.sprint = t > 3.0 and t < 4.6
			if t > 3.0 and t < 4.6: GameInput.move = Vector2(0, 1)
			if t > 4.75: shot("stop1")
			if t > 5.05: shot("stop2")
			if t > 4.6 and t < 5.6: print("STOP v=", snappedf(Vector3(p.velocity.x, 0, p.velocity.z).length(), 0.01), " root=", p._root_anim)
			if t > 6.0: quit_now()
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
