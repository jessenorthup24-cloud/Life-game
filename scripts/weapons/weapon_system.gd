class_name WeaponSystem
extends Node
## Guns (hitscan, recoil, spread bloom, shells, tracers) and melee
## (cropped attack clips, measured impact frames, combos, hit-stop,
## aim assist cone) for the player.

signal ammo_changed(text: String)
signal hit_confirmed(kill: bool)

var player: Player
var current := "unarmed"
var ammo := {}
var attack_yaw := 0.0

var _mount: BoneAttachment3D
var _weapon_node: Node3D
var _muzzle: Node3D
var _cooldown := 0.0
var _reloading := 0.0
var _bloom := 0.0
var _fire_held_prev := false
var _kick := 0.0
var _kick_vel := 0.0
var _gun_local := Transform3D()
var _pivot: Node3D
var _grip := {}
var _reload_total := 1.0
var _cycle_t := -1.0       # pump / bolt cycle after a shot
var _cycle_delay := 0.0
var _prop: Node3D
# melee
var _attack_t := -1.0
var _attack := {}
var _attack_dur := 0.0
var _hits_pending := []
var _combo := 0
var _queued := false
var _hit_bodies := {}
var _rng := RandomNumberGenerator.new()

func setup(p: Player) -> void:
	player = p
	for id in WeaponData.ORDER:
		var d: Dictionary = WeaponData.W[id]
		if d.kind == "gun":
			ammo[id] = d.mag
	equip("unarmed")

func data() -> Dictionary:
	return WeaponData.W[current]

func is_gun() -> bool:
	return data().kind == "gun"

func stance() -> String:
	return data().stance

func arm_pose() -> String:
	return data().get("arm_pose", "")

func zoom() -> float:
	return float(data().get("zoom", 1.0))

func attacking() -> bool:
	return _attack_t >= 0.0

func melee_locked() -> bool:
	return attacking()

func can_sprint() -> bool:
	return not attacking() and _reloading <= 0.0

func move_multiplier() -> float:
	if attacking():
		return 0.55 if player.body.is_action_playing("upper") else 0.18
	if _reloading > 0.0:
		return 0.7
	return 1.0

func equip(id: String) -> void:
	if not WeaponData.W.has(id):
		return
	current = id
	_attack_t = -1.0
	_reloading = 0.0
	_cycle_t = -1.0
	_cycle_delay = 0.0
	reattach()
	player.weapon_changed.emit(id)
	_emit_ammo()
	if id != "unarmed":
		var d := data()
		var anim := "pro_melee_axe/unarmed_equip_over_shoulder" if d.kind == "melee" else ""
		if anim != "":
			player.body.play_action(anim, "upper", 0.55, 1.4, 1.6, 0.1, 0.2)
		Sfx.play(player, Sfx.click(0.6), player.global_position + Vector3.UP, -6.0)

func reattach() -> void:
	if _mount and is_instance_valid(_mount):
		_mount.queue_free()
	_set_prop(false)
	_mount = null
	_pivot = null
	_weapon_node = null
	_muzzle = null
	var d := data()
	if d.get("mesh", "") == "" and current != "crowbar":
		return
	_weapon_node = WeaponData.make_mesh(current)
	var loc: Transform3D
	if d.kind == "gun":
		loc = WeaponMount.gun_local(player.body.skeleton, d.aim_anim, current)
		_muzzle = Node3D.new()
		_muzzle.position = WeaponData.muzzle_local(current)
		_weapon_node.add_child(_muzzle)
	else:
		loc = WeaponMount.melee_local()
	_gun_local = loc
	_grip = WeaponMount.support_grip(player.body.skeleton, d.aim_anim, current) if d.has("fore") else {}
	# pivot carries the hand offset; the weapon node itself is free for recoil
	var pivot := Node3D.new()
	pivot.add_child(_weapon_node)
	_pivot = pivot
	_mount = player.body.attach("RightHand", pivot, loc)

func drop_visual() -> void:
	if _weapon_node == null:
		return
	# the weapon falls as a physics prop when the player dies
	var rb := RigidBody3D.new()
	rb.mass = 3.0
	rb.collision_layer = 8
	rb.collision_mask = 1 | 8
	var t := _weapon_node.global_transform
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.5, 0.12, 0.08) if is_gun() else Vector3(0.08, 0.8, 0.08)
	cs.shape = bs
	cs.position = Vector3(0.2, 0, 0) if is_gun() else Vector3(0, 0.35, 0)
	rb.add_child(cs)
	_weapon_node.get_parent().remove_child(_weapon_node)
	rb.add_child(_weapon_node)
	_weapon_node.transform = Transform3D()
	player.get_tree().current_scene.add_child(rb)
	rb.global_transform = t
	rb.linear_velocity = player.velocity
	rb.get_tree().create_timer(6.0).timeout.connect(rb.queue_free)
	_weapon_node = null

func _emit_ammo() -> void:
	if is_gun():
		ammo_changed.emit("%d / %d" % [ammo[current], data().mag] + ("  RELOADING" if _reloading > 0.0 else ""))
	else:
		ammo_changed.emit(data().label)

func _physics_process(delta: float) -> void:
	if player == null or player.dead:
		GameInput.consume_frame()
		return
	_cooldown = maxf(_cooldown - delta, 0.0)
	_bloom = maxf(_bloom - delta * 3.0, 0.0)
	# weapon cycling
	if GameInput.weapon_select != "":
		equip(GameInput.weapon_select)
	elif GameInput.weapon_step != 0:
		var i := WeaponData.ORDER.find(current)
		equip(WeaponData.ORDER[wrapi(i + GameInput.weapon_step, 0, WeaponData.ORDER.size())])
	if _reloading > 0.0:
		_reloading -= delta
		if _reloading <= 0.0:
			var dd := data()
			if dd.has("per_shell"):
				ammo[current] = mini(ammo[current] + 1, dd.mag)
				Sfx.play(player, Sfx.click(1.8), player.global_position + Vector3.UP, -6.0)
				if ammo[current] < dd.mag and not GameInput.fire:
					_reloading = dd.per_shell
					_reload_total = dd.per_shell
				else:
					_start_cycle(0.0)
			else:
				ammo[current] = dd.mag
				Sfx.play(player, Sfx.click(1.4), player.global_position + Vector3.UP, -4.0)
			_emit_ammo()
	if _cycle_t >= 0.0 or _cycle_delay > 0.0:
		if _cycle_delay > 0.0:
			_cycle_delay -= delta
			if _cycle_delay <= 0.0:
				_cycle_t = 0.0
				Sfx.play(player, Sfx.click(0.7), player.global_position + Vector3.UP, -5.0)
		else:
			_cycle_t += delta
			if _cycle_t >= float(data().get("cycle_time", 0.5)):
				_cycle_t = -1.0
	if is_gun():
		_gun_update(delta)
	else:
		_melee_update(delta)
	_fire_held_prev = GameInput.fire
	GameInput.consume_frame()
	# procedural weapon kick (slides back along the barrel, muzzle rises)
	_kick_vel += (-_kick * 260.0 - _kick_vel * 22.0) * delta
	_kick += _kick_vel * delta
	if _weapon_node and is_gun():
		_weapon_node.transform = Transform3D(Basis(Vector3(0, 0, 1), _kick * 2.2), Vector3(-_kick * 0.6, 0, 0))
	_update_support_ik(delta)

## Drives the support hand: pinned to the handguard on two-handed guns,
## and along a keyframed path during reloads, pumps and bolt cycles.
func _update_support_ik(delta: float) -> void:
	var pose := player.body.pose
	var d := data()
	var style := ""
	var p := 0.0
	if is_gun() and _reloading > 0.0:
		style = d.get("reload_style", "")
		p = 1.0 - _reloading / maxf(_reload_total, 0.01)
	elif is_gun() and _cycle_t >= 0.0:
		style = d.get("cycle", "")
		p = _cycle_t / float(d.get("cycle_time", 0.5))
	var want := 0.0
	var full_anim := String((player.body._blend.root.get_node("full_anim") as AnimationNodeAnimation).animation)
	var full_ok := not player.body.is_action_playing("full") or full_anim.begins_with("rifle_8_way")
	if d.has("fore") and _weapon_node and full_ok and (d.get("support_ik", true) or style != ""):
		want = 1.0
		var sc: float = d.get("scale", 1.0)
		var fore: Vector3 = (d.fore - d.grip) * sc
		pose.ik_hand_to_weapon = _gun_local * _weapon_node.transform
		# long guns use the explicit wrap grip; the revolver keeps its anim cup grip
		if d.get("support_ik", true) or _grip.is_empty():
			pose.ik_basis_w = ProceduralPose.SUPPORT_BASIS
		else:
			pose.ik_basis_w = _grip.basis_w
		var env := 0.0
		if style != "":
			var r: Dictionary = WeaponData.RELOADS[style]
			pose.ik_fore = _path_point(r.keys, p, fore)
			env = smoothstep(0.0, 0.12, p) * (1.0 - smoothstep(0.86, 1.0, p))
			if style == "shell":
				env = 1.0  # stays tilted between shells
			pose.gun_roll = lerpf(pose.gun_roll, float(r.get("roll", 0.0)) * env, 1.0 - exp(-delta * 14.0))
			pose.gun_pitch = lerpf(pose.gun_pitch, float(r.get("pitch", 0.0)) * env, 1.0 - exp(-delta * 14.0))
			var pr: Array = r.get("prop", [])
			_set_prop(pr.size() == 2 and p >= pr[0] and p <= pr[1], r.get("prop_size", Vector3.ONE * 0.04))
		else:
			pose.ik_fore = pose.ik_fore.lerp(fore, 1.0 - exp(-delta * 18.0))
			pose.gun_roll = lerpf(pose.gun_roll, 0.0, 1.0 - exp(-delta * 10.0))
			pose.gun_pitch = lerpf(pose.gun_pitch, 0.0, 1.0 - exp(-delta * 10.0))
			_set_prop(false)
		pose.head_down = lerpf(pose.head_down, 0.28 * env if style in ["mag", "revolver", "shell"] else 0.0, 1.0 - exp(-delta * 8.0))
	else:
		pose.gun_roll = lerpf(pose.gun_roll, 0.0, 1.0 - exp(-delta * 10.0))
		pose.gun_pitch = lerpf(pose.gun_pitch, 0.0, 1.0 - exp(-delta * 10.0))
		pose.head_down = lerpf(pose.head_down, 0.0, 1.0 - exp(-delta * 8.0))
		_set_prop(false)
	pose.ik_weight = move_toward(pose.ik_weight, want, delta * 7.0)
	# fingers wrap the handguard when holding it, loosen while grabbing mags
	var curl := 1.0 if style == "" else 0.55
	pose.finger_curl = move_toward(pose.finger_curl, curl * pose.ik_weight, delta * 6.0)

func _path_point(keys: Array, p: float, fore: Vector3) -> Vector3:
	var pts := []
	for k in keys:
		var v = k[1]
		if v is String:
			v = fore if v == "F" else fore - Vector3(0.12, 0, 0)
		pts.append([float(k[0]), v])
	for i in range(pts.size() - 1):
		if p <= pts[i + 1][0]:
			var a: float = pts[i][0]
			var b: float = pts[i + 1][0]
			var t := smoothstep(0.0, 1.0, (p - a) / maxf(b - a, 0.0001))
			return (pts[i][1] as Vector3).lerp(pts[i + 1][1], t)
	return pts[-1][1]

## Magazine / shell / speedloader in the support hand during reloads.
func _set_prop(on: bool, size := Vector3(0.03, 0.15, 0.06)) -> void:
	if on and _prop == null:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.12, 0.12, 0.13) if current != "shotgun" else Color(0.75, 0.12, 0.08)
		m.metallic = 0.6
		m.roughness = 0.4
		mi.material_override = m
		_prop = player.body.attach("LeftHand", mi, Transform3D(Basis(), Vector3(0, 0.08, 0.05)))
	elif not on and _prop != null:
		if is_instance_valid(_prop):
			_prop.queue_free()
		_prop = null

## Un-kicked weapon frame (global) and muzzle point, for aim correction.
func aim_frame() -> Array:
	if _pivot == null or not is_instance_valid(_pivot) or not is_gun():
		return []
	var t := _pivot.global_transform
	return [t, t * WeaponData.muzzle_local(current)]

# ------------------------------------------------------------------ guns
func _gun_update(_delta: float) -> void:
	var d := data()
	if GameInput.reload_pressed and ammo[current] < d.mag and _reloading <= 0.0:
		_start_reload()
	var want: bool = GameInput.fire and (d.auto or not _fire_held_prev)
	if want and d.has("per_shell") and _reloading > 0.0 and ammo[current] > 0:
		_reloading = 0.0  # tap fire to stop loading shells
	if want and _cooldown <= 0.0 and _reloading <= 0.0 and _cycle_t < 0.0 and _cycle_delay <= 0.0:
		if ammo[current] <= 0:
			if not _fire_held_prev:
				Sfx.play(player, Sfx.click(0.8), player.global_position + Vector3.UP, -2.0)
				_start_reload()
			return
		_fire()

func _start_cycle(delay: float) -> void:
	if not data().has("cycle"):
		return
	_cycle_delay = maxf(delay, 0.001)
	_cycle_t = -1.0

func _start_reload() -> void:
	var dr := data()
	_cycle_t = -1.0
	_cycle_delay = 0.0
	_reloading = dr.per_shell if dr.has("per_shell") else dr.reload
	_reload_total = _reloading
	Sfx.play(player, Sfx.click(1.0), player.global_position + Vector3.UP, -6.0)
	_emit_ammo()

func _fire() -> void:
	var d := data()
	player.enter_combat(1.4)
	_cooldown = 60.0 / float(d.rpm)
	ammo[current] -= 1
	var space := player.get_world_3d().direct_space_state
	var cam := player.rig.cam
	var origin := cam.global_position
	var fwd := -cam.global_transform.basis.z
	# start the ray just past the player so the camera can't shoot its own back
	origin += fwd * (player.rig.arm.get_hit_length() + 0.3)
	var aim_spread: float = d.spread * (0.45 if GameInput.aim else 1.0) + _bloom
	var moving := Vector3(player.velocity.x, 0, player.velocity.z).length()
	aim_spread += moving * 0.35 * (0.4 if GameInput.aim else 1.0)
	var muzzle_pos := _muzzle.global_position if _muzzle else origin
	var any_kill := false
	var any_hit := false
	for i in int(d.pellets):
		var dir := _spread_dir(cam.global_transform.basis, deg_to_rad(aim_spread))
		var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * float(d.range), 1 | 4 | 8 | 16)
		q.exclude = [player.get_rid()]
		q.collide_with_areas = true
		var hit := space.intersect_ray(q)
		var end: Vector3 = origin + dir * float(d.range)
		if OS.has_environment("WDEBUG"): print("RAY hit=", hit.get("collider"), " at ", hit.get("position"))
		if not hit.is_empty():
			end = hit.position
			var r := _apply_hit(hit, dir, float(d.damage), float(d.force))
			any_hit = any_hit or r.x > 0.0
			any_kill = any_kill or r.y > 0.0
		if i < 3:
			Fx.tracer(player, muzzle_pos, end)
	if any_hit:
		hit_confirmed.emit(any_kill)
	_bloom = minf(_bloom + d.spread * 0.6 + 0.3, 6.0)
	# recoil: camera, body, weapon
	player.rig.kick(d.recoil * _rng.randf_range(0.8, 1.2), _rng.randf_range(-1.0, 1.0) * d.recoil * 0.35)
	player.rig.add_trauma(clampf(d.recoil * 0.025, 0.02, 0.3))
	player.body.pose.recoil += d.kick
	_kick_vel += d.kick * 9.0
	if _muzzle:
		Fx.muzzle_flash(_muzzle, 1.6 if d.pellets > 1 or current == "sniper" else 1.0)
		var right: Vector3 = _muzzle.global_transform.basis.z
		Fx.shell(player, _muzzle.global_position - _muzzle.global_transform.basis.x * 0.25, (right + Vector3.UP * 0.3).normalized(), current != "pistol")
	var snd: Dictionary = d.sound
	Sfx.play(player, Sfx.gunshot(snd.pitch, snd.body, snd.length), muzzle_pos, 2.0, 0.04)
	_emit_ammo()
	if ammo[current] <= 0:
		_start_reload()
	else:
		_start_cycle(0.12)

func _spread_dir(b: Basis, cone: float) -> Vector3:
	var r := sqrt(_rng.randf()) * tan(cone)
	var a := _rng.randf() * TAU
	return (-b.z + b.x * cos(a) * r + b.y * sin(a) * r).normalized()

## Returns Vector2(hit_something_alive, killed)
func _apply_hit(hit: Dictionary, dir: Vector3, damage: float, force: float) -> Vector2:
	var col: Object = hit.collider
	var pos: Vector3 = hit.position
	var normal: Vector3 = hit.normal
	var target := _damage_target(col)
	if target:
		var head: bool = target.has_method("is_headshot") and target.is_headshot(pos)
		var killed: bool = target.take_hit({"damage": damage * (2.5 if head else 1.0), "dir": dir, "point": pos,
			"force": force * 60.0, "headshot": head, "attacker": player})
		Fx.impact(player, pos, normal, "flesh")
		Sfx.play(player, Sfx.impact("flesh"), pos, -4.0)
		return Vector2(1.0, 1.0 if killed else 0.0)
	if col is RigidBody3D:
		(col as RigidBody3D).apply_impulse(dir * force, pos - (col as RigidBody3D).global_position)
	if col is PhysicalBone3D:
		(col as PhysicalBone3D).apply_impulse(dir * force * 3.0, pos - (col as PhysicalBone3D).global_position)
		Fx.impact(player, pos, normal, "flesh")
		return Vector2.ZERO
	var kind: String = col.get_meta("surface", "concrete") if col else "concrete"
	Fx.impact(player, pos, normal, kind)
	Sfx.play(player, Sfx.impact(kind), pos, -10.0)
	if col and col.has_method("on_shot"):
		col.on_shot(pos, dir)
	return Vector2.ZERO

func _damage_target(col: Object) -> Object:
	var n := col as Node
	while n:
		if n.has_method("take_hit") and n != player:
			return n
		n = n.get_parent()
	return null

# ------------------------------------------------------------------ melee
func _melee_update(delta: float) -> void:
	var d := data()
	var pressed := (GameInput.fire and not _fire_held_prev) or GameInput.heavy_pressed
	if attacking():
		_attack_t += delta
		var hs: float = _attack.speed
		while not _hits_pending.is_empty() and _attack_t >= _hits_pending[0]:
			_hits_pending.pop_front()
			_do_melee_hit()
		if pressed and _attack_t > _attack_dur * 0.35:
			_queued = true
		# allow chaining once the impact has landed
		if _attack_t >= _attack_dur - 0.12 / hs or (_queued and _hits_pending.is_empty() and _attack_t > _attack_dur * 0.62):
			var chain := _queued
			_attack_t = -1.0
			_queued = false
			if chain:
				_combo += 1
				_start_attack()
			else:
				_combo = 0
		return
	if pressed:
		if GameInput.heavy_pressed and d.has("heavy"):
			_start_attack(d.heavy)
		elif Vector3(player.velocity.x, 0, player.velocity.z).length() > 5.0 and d.has("run_attack"):
			_start_attack(d.run_attack)
		else:
			_combo = 0
			_start_attack()

func _start_attack(override := {}) -> void:
	var d := data()
	var atk: Dictionary = override if not override.is_empty() else d.attacks[_combo % d.attacks.size()]
	_attack = atk
	var info := AnimDB.melee_info(atk.anim)
	var start: float = info.get("start", 0.0)
	var end: float = info.get("end", AnimDB.get_anim(atk.anim).length)
	var hits: Array = info.get("hits", [(start + end) * 0.5])
	var spd: float = atk.speed
	# swing while moving -> upper body only, legs keep their locomotion
	var moving := Vector3(player.velocity.x, 0, player.velocity.z).length() > 1.2
	var layer := "upper" if moving and override.is_empty() else "full"
	_attack_dur = player.body.play_action(atk.anim, layer, start, end, spd, 0.08, 0.3)
	_hits_pending = []
	for h in hits:
		_hits_pending.append((float(h) - start) / spd)
	_attack_t = 0.0
	_hit_bodies.clear()
	attack_yaw = _aim_assist_yaw()
	player.enter_combat(0.6)
	Sfx.play(player, Sfx.whoosh(1.0 + 0.3 * (spd - 1.0)), player.global_position + Vector3.UP, -6.0)

func _aim_assist_yaw() -> float:
	# snap toward the closest enemy inside a 70 degree cone in front of the camera
	var fwd := player.rig.forward()
	fwd.y = 0
	fwd = fwd.normalized()
	var best: Node3D = null
	var best_score := INF
	for n in player.get_tree().get_nodes_in_group("enemies"):
		var e := n as Node3D
		if e == null or (e.has_method("is_dead") and e.is_dead()):
			continue
		var to := e.global_position - player.global_position
		to.y = 0
		var dist := to.length()
		if dist > 3.5 or dist < 0.01:
			continue
		var ang := fwd.angle_to(to / dist)
		if ang > deg_to_rad(70):
			continue
		var score := dist + ang * 2.0
		if score < best_score:
			best_score = score
			best = e
	var dir := fwd if best == null else (best.global_position - player.global_position)
	return atan2(-dir.x, -dir.z)

func _do_melee_hit() -> void:
	var atk := _attack
	var space := player.get_world_3d().direct_space_state
	var origin := player.global_position + Vector3(0, 1.1, 0)
	var fwd := -player.global_transform.basis.z
	var sph := SphereShape3D.new()
	sph.radius = 0.45
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sph
	q.collision_mask = 1 | 8 | 16
	q.exclude = [player.get_rid()]
	q.collide_with_areas = true
	var hit_any := false
	var killed_any := false
	var heavy: bool = atk.force > 650.0
	for step in 3:
		var p: Vector3 = origin + fwd * (0.45 + float(atk.range) * 0.33 * step)
		q.transform = Transform3D(Basis(), p)
		for r in space.intersect_shape(q, 8):
			var col: Object = r.collider
			var target := _damage_target(col)
			if target == null:
				if _hit_bodies.has(col.get_instance_id()):
					continue
				_hit_bodies[col.get_instance_id()] = true
			var cpos: Vector3 = p
			if col is Node3D:
				cpos = p.lerp((col as Node3D).global_position + Vector3.UP * 0.3, 0.3)
			var dir := (fwd + Vector3.UP * 0.15).normalized()
			if target:
				if _hit_bodies.has(target.get_instance_id()):
					continue
				_hit_bodies[target.get_instance_id()] = true
				var k: bool = target.take_hit({"damage": atk.damage, "dir": dir, "point": cpos,
					"force": atk.force, "headshot": false, "attacker": player, "melee": true, "heavy": heavy})
				Fx.impact(player, cpos, -fwd, "flesh")
				Sfx.play(player, Sfx.impact("flesh"), cpos, 2.0)
				hit_any = true
				killed_any = killed_any or k
			elif col is RigidBody3D:
				(col as RigidBody3D).apply_impulse(dir * float(atk.force) * 0.12, cpos - (col as RigidBody3D).global_position)
				var kind: String = col.get_meta("surface", "wood")
				Fx.impact(player, cpos, -fwd, kind)
				Sfx.play(player, Sfx.impact(kind), cpos, -2.0)
				hit_any = true
			elif col is PhysicalBone3D:
				(col as PhysicalBone3D).apply_central_impulse(dir * float(atk.force) * 0.08)
				hit_any = true
			elif step == 0 and col is StaticBody3D:
				var kind2: String = col.get_meta("surface", "concrete")
				Fx.impact(player, cpos, -fwd, kind2)
				Sfx.play(player, Sfx.impact(kind2), cpos, -4.0)
				hit_any = true
	if hit_any:
		Fx.hitstop(player, 0.09 if heavy else 0.06, 0.06)
		player.rig.add_trauma(0.35 if heavy else 0.22)
		hit_confirmed.emit(killed_any)
