class_name Player
extends CharacterBody3D
## Third-person player with weighty, momentum-based movement.
## Free mode: body turns into its velocity, carves arcs at speed.
## Combat mode (aiming / just fired / melee lock): body faces the camera
## and strafes with 8-way blend spaces.

signal health_changed(hp: float)
signal weapon_changed(id: String)

const WALK := 1.55
const RUN := 4.0
const SPRINT := 6.3
const CROUCH_SPEED := 1.8
const AIM_SPEED := 2.4
const GRAVITY := 17.5
const JUMP_VELOCITY := 5.4
const COYOTE := 0.12
const JUMP_BUFFER := 0.15

var body: Humanoid
var rig: CameraRig
var weapons: WeaponSystem
var hp := 100.0
var dead := false
var character_name := "BusinessMan_Shirt"
var spawn_point := Vector3.ZERO

var _shape: CollisionShape3D
var _capsule: CapsuleShape3D
var _yaw := 0.0
var _yaw_vel := 0.0
var _air_time := 0.0
var _jump_buffer := 0.0
var _fall_speed := 0.0
var _lock_move := 0.0        # seconds of movement lock (hard landing)
var _combat_timer := 0.0     # stays in combat facing after shooting
var _lean := 0.0
var _lean_fwd := 0.0
var _prev_speed := 0.0
var _drop := 0.0
var _drop_vel := 0.0
var _crouching := false
var _step_t := 0.0
var _regen_wait := 0.0
var _was_moving_fast := 0.0
var _aim_yaw_off := 0.0
var _aim_pitch_off := 0.0
var aim_point := Vector3.ZERO
var _root_anim := ""
var _root_t := 0.0
var _root_dur := 0.0
var _root_speed := 1.0
var _root_from := 0.0

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 8
	floor_max_angle = deg_to_rad(46)
	floor_snap_length = 0.35
	_capsule = CapsuleShape3D.new()
	_capsule.radius = 0.3
	_capsule.height = 1.8
	_shape = CollisionShape3D.new()
	_shape.shape = _capsule
	_shape.position.y = 0.9
	add_child(_shape)
	body = Humanoid.new()
	body.name = "Body"
	add_child(body)
	body.setup(character_name)
	rig = CameraRig.new()
	rig.target = self
	add_child(rig)
	weapons = WeaponSystem.new()
	weapons.name = "Weapons"
	add_child(weapons)
	weapons.setup(self)
	spawn_point = global_position
	_yaw = rotation.y
	rig.yaw = _yaw

func set_character(n: String) -> void:
	character_name = n
	body.setup(n)
	weapons.reattach()

func is_combat() -> bool:
	return (GameInput.aim or _combat_timer > 0.0 or weapons.melee_locked()) and not dead

func enter_combat(t := 1.2) -> void:
	_combat_timer = maxf(_combat_timer, t)

func _physics_process(delta: float) -> void:
	if dead:
		velocity.y -= GRAVITY * delta
		velocity.x = move_toward(velocity.x, 0, 8 * delta)
		velocity.z = move_toward(velocity.z, 0, 8 * delta)
		move_and_slide()
		return
	_combat_timer = maxf(_combat_timer - delta, 0.0)
	_lock_move = maxf(_lock_move - delta, 0.0)
	var on_floor := is_on_floor()
	_air_time = 0.0 if on_floor else _air_time + delta
	_jump_buffer = maxf(_jump_buffer - delta, 0.0)
	if GameInput.jump_pressed:
		_jump_buffer = JUMP_BUFFER
	if GameInput.crouch != _crouching:
		_set_crouch(GameInput.crouch)

	# ---- desired velocity in world space from camera-relative input
	var cam_basis := Basis(Vector3.UP, rig.yaw)
	var inp := GameInput.move
	if _lock_move > 0.0:
		inp = Vector2.ZERO
	var wish := cam_basis * Vector3(inp.x, 0, -inp.y)
	var mag := clampf(inp.length(), 0.0, 1.0)
	var combat := is_combat()
	var target_speed := 0.0
	if mag > 0.05:
		if _crouching:
			target_speed = CROUCH_SPEED * mag
		elif combat:
			target_speed = AIM_SPEED * mag if GameInput.aim else lerpf(WALK, RUN, mag)
		elif GameInput.sprint and mag > 0.6 and weapons.can_sprint():
			target_speed = SPRINT
		else:
			# walk on a light push, run past ~60% stick
			target_speed = WALK * mag / 0.55 if mag < 0.55 else lerpf(WALK, RUN, (mag - 0.55) / 0.45)
		target_speed *= weapons.move_multiplier()
		if hp < 35.0:
			target_speed = minf(target_speed, 2.3)
	var hv := Vector3(velocity.x, 0, velocity.z)
	var speed := hv.length()
	var desired := wish.normalized() * target_speed if mag > 0.05 else Vector3.ZERO

	if on_floor:
		if desired.length() > 0.1 and speed > 0.6:
			var ang := hv.signed_angle_to(desired, Vector3.UP)
			if absf(ang) < deg_to_rad(110) or combat:
				# carve: rotate velocity toward the wish, slower the faster we go
				var turn_rate := lerpf(10.0, 3.2, clampf(speed / SPRINT, 0, 1)) if not combat else 14.0
				var step := clampf(ang, -turn_rate * delta, turn_rate * delta)
				hv = hv.rotated(Vector3.UP, step)
				var accel := 7.5 if target_speed > speed else 11.0
				var new_speed := move_toward(speed, target_speed, accel * delta)
				hv = hv.normalized() * new_speed
			else:
				# hard reversal: plant and brake before turning around
				hv = hv.move_toward(Vector3.ZERO, 16.0 * delta)
		else:
			var a := 9.0 if desired.length() > 0.1 else 10.5
			if weapons.attacking():
				a = 6.0
			hv = hv.move_toward(desired, a * delta)
	else:
		# a little air control, momentum mostly kept
		hv = hv.move_toward(desired.normalized() * maxf(speed, target_speed * 0.6) if desired.length() > 0.1 else hv, 2.0 * delta)
	if _root_anim != "":
		_root_t += delta
		if _root_t >= _root_dur or GameInput.move.length() > 0.3 or not on_floor:
			_root_anim = ""
		else:
			# capsule follows the clip's own travel, so feet stay planted
			var t0 := _root_from + (_root_t - delta) * _root_speed
			var t1 := _root_from + _root_t * _root_speed
			var d := Humanoid.root_at(_root_anim, t1) - Humanoid.root_at(_root_anim, t0)
			var fwd := -global_transform.basis.z
			var v := fwd * (d.y / delta) * body.skeleton.motion_scale
			hv = v
	velocity.x = hv.x
	velocity.z = hv.z

	# ---- jump / gravity
	if _jump_buffer > 0.0 and _air_time < COYOTE and _lock_move <= 0.0 and not _crouching:
		_jump_buffer = 0.0
		_air_time = COYOTE
		velocity.y = JUMP_VELOCITY
		_root_anim = ""
		match _jump_set():
			"rifle":
				body.play_action("rifle_8_way/jump_up", "full", 0.12, 0.5, 1.3, 0.06, 0.15)
			"unarmed":
				body.play_action("action_adventure/jumping_up", "full", 0.0, -1.0, 1.0, 0.06, 0.12)
		_drop_vel -= 0.6
	if not on_floor:
		velocity.y -= GRAVITY * delta
		_fall_speed = minf(_fall_speed, velocity.y)
	var was_air := _air_time > 0.15
	move_and_slide()
	if is_on_floor() and was_air:
		_land(-_fall_speed, hv.length())
		_fall_speed = 0.0
	elif is_on_floor():
		_fall_speed = 0.0

	_update_facing(delta, hv, desired, combat)
	_update_animation(delta, combat)
	_footsteps(delta, hv.length())

	if _regen_wait > 0.0:
		_regen_wait -= delta
	elif hp < 100.0:
		hp = minf(100.0, hp + 12.0 * delta)
		health_changed.emit(hp)
	if global_position.y < -30.0:
		respawn()

func _set_crouch(on: bool) -> void:
	if not on:
		# don't stand up into a ceiling
		var q := PhysicsShapeQueryParameters3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.28
		cap.height = 1.75
		q.shape = cap
		q.transform = Transform3D(Basis(), global_position + Vector3(0, 0.95, 0))
		q.collision_mask = 1
		if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			return
	_crouching = on
	_capsule.height = 1.2 if on else 1.8
	_shape.position.y = _capsule.height * 0.5

func _land(impact: float, hspeed: float) -> void:
	if impact > 12.5:
		if hspeed > 3.0:
			body.play_action("action_adventure/falling_to_roll", "full", 0.55, 1.75, 1.15, 0.05, 0.3)
			_lock_move = 0.25
		else:
			body.play_action("action_adventure/hard_landing", "full", 0.1, 1.6, 1.1, 0.05, 0.35)
			_lock_move = 0.85
			velocity.x *= 0.2
			velocity.z *= 0.2
		rig.add_trauma(0.45)
		if impact > 18.0:
			take_hit({"damage": (impact - 18.0) * 6.0, "dir": Vector3.DOWN, "point": global_position, "force": 0.0})
	else:
		if _jump_set() == "rifle" and impact > 4.0:
			body.play_action("rifle_8_way/jump_down", "full", 0.0, 0.55, 1.25, 0.05, 0.2)
		_drop_vel += clampf(impact * 0.11, 0.0, 1.0)
		rig.add_trauma(clampf(impact * 0.02, 0, 0.2))
	Sfx.play(self, Sfx.footstep(), global_position, -2.0 + clampf(impact, 0, 10) * 0.6)

func _update_facing(delta: float, hv: Vector3, desired: Vector3, combat: bool) -> void:
	var prev_yaw := _yaw
	var target := _yaw
	if combat or weapons.attacking():
		target = weapons.attack_yaw if weapons.attacking() else rig.yaw
	elif hv.length() > 0.4:
		target = atan2(-hv.x, -hv.z)
	elif desired.length() > 0.1:
		target = atan2(-desired.x, -desired.z)
	var rate := 16.0 if combat else lerpf(11.0, 5.0, clampf(hv.length() / SPRINT, 0, 1))
	if weapons.attacking():
		rate = 18.0
	var diff := wrapf(target - _yaw, -PI, PI)
	# critically damped turn: eases in and out instead of snapping
	_yaw_vel = lerpf(_yaw_vel, diff * rate, 1.0 - exp(-delta * 18.0))
	_yaw += _yaw_vel * delta
	rotation.y = _yaw
	var turn_speed := wrapf(_yaw - prev_yaw, -PI, PI) / maxf(delta, 0.0001)
	# lean into turns proportional to centripetal force, and into acceleration
	var speed := hv.length()
	var lean_target := clampf(-turn_speed * speed * 0.035, -0.32, 0.32)
	_lean = lerpf(_lean, lean_target, 1.0 - exp(-delta * 7.0))
	var accel := (speed - _prev_speed) / maxf(delta, 0.0001)
	_prev_speed = speed
	_lean_fwd = lerpf(_lean_fwd, clampf(accel * 0.018, -0.12, 0.12), 1.0 - exp(-delta * 5.0))
	# landing compression spring
	_drop_vel += (-_drop * 120.0 - _drop_vel * 14.0) * delta
	_drop += _drop_vel * delta
	_drop = clampf(_drop, -0.05, 0.25)

func _update_animation(delta: float, combat: bool) -> void:
	var hv := Vector3(velocity.x, 0, velocity.z)
	var local := global_transform.basis.inverse() * hv
	var stance := weapons.stance()
	if _crouching:
		stance = "crouch"
	elif hp < 35.0 and not combat:
		stance = "injured"
	if body.stance != stance:
		body.set_stance(stance)
	body.set_move(Vector2(local.x, -local.z))
	var js := _jump_set()
	var airborne := _air_time > 0.12 and not is_on_floor()
	match js:
		"rifle":
			body.set_falling(airborne, "rifle_8_way/jump_loop", false)
		"unarmed":
			body.set_falling(airborne, "action_adventure/falling_idle", false)
		_:
			# pistol / melee / injured: legs jump, arms keep holding the weapon
			body.set_falling(airborne, "rifle_8_way/jump_loop", true)
	# hold the weapon pose over fast locomotion
	var arm_anim := weapons.arm_pose()
	var arm_amount := 0.0
	if arm_anim != "":
		arm_amount = clampf((hv.length() - 1.8) / 1.5, 0.0, 0.85) if stance == "melee" else 0.0
		if _crouching and weapons.current == "unarmed":
			arm_anim = "locomotion/idle"
			arm_amount = 1.0
	elif _crouching and weapons.current == "unarmed":
		arm_anim = "locomotion/idle"
		arm_amount = 1.0
	body.set_arm_pose(arm_anim, arm_amount)
	var p := body.pose
	p.lean_roll = _lean
	p.lean_pitch = _lean_fwd
	p.hips_drop = _drop
	var aim_w := 1.0 if (combat and weapons.is_gun()) else 0.0
	p.aim_weight = lerpf(p.aim_weight, aim_w, 1.0 - exp(-delta * 10.0))
	p.recoil = lerpf(p.recoil, 0.0, 1.0 - exp(-delta * 14.0))
	p.flinch = p.flinch.lerp(Vector3.ZERO, 1.0 - exp(-delta * 8.0))
	# camera state
	rig.aim_blend = lerpf(rig.aim_blend, 1.0 if (GameInput.aim and weapons.is_gun()) else 0.0, 1.0 - exp(-delta * 10.0))
	rig.zoom = weapons.zoom()
	rig.crouch_blend = lerpf(rig.crouch_blend, 1.0 if _crouching else 0.0, 1.0 - exp(-delta * 8.0))
	# stopping from a run plants the feet (root-motion stop clip)
	if hv.length() > 3.3:
		_was_moving_fast = 0.35
	else:
		_was_moving_fast = maxf(_was_moving_fast - delta, 0.0)
	if _was_moving_fast > 0.0 and GameInput.move.length() < 0.1 and stance == "unarmed" and is_on_floor() \
			and not body.is_action_playing("full") and _root_anim == "":
		_start_stop(hv.length())
		_was_moving_fast = 0.0

## Finds what the crosshair is on, then turns the body and bends the spine
## until the barrel itself points there (shoulder camera parallax otherwise
## makes shots and tracers leave the gun at an angle).
func _process(delta: float) -> void:
	if dead:
		return
	_update_aim_correction(delta, is_combat() and weapons.is_gun())
	# yaw correction turns the visual body directly (no lag through the
	# capsule's turn smoothing, so the loop can't wobble)
	body.rotation.y = _aim_yaw_off
	if body.pose:
		var chest := global_position + Vector3(0, 1.4, 0)
		var to_aim := aim_point - chest
		body.pose.aim_pitch = atan2(to_aim.y, Vector2(to_aim.x, to_aim.z).length()) + _aim_pitch_off

func _update_aim_correction(delta: float, combat: bool) -> void:
	var cam := rig.cam
	var from := cam.global_position + rig.forward() * (rig.arm.get_hit_length() + 0.4)
	var q := PhysicsRayQueryParameters3D.create(from, from + rig.forward() * 150.0, 1 | 4 | 8 | 16)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var target: Vector3 = hit.position if not hit.is_empty() else from + rig.forward() * 150.0
	# don't converge on things right in front of the muzzle
	if target.distance_to(global_position) < 2.5:
		target = from + rig.forward() * 25.0
	aim_point = target
	var frame := weapons.aim_frame()
	if combat and not frame.is_empty() and not weapons.attacking():
		var t: Transform3D = frame[0]
		var muzzle: Vector3 = frame[1]
		var barrel := t.basis.x.normalized()
		var want := (target - muzzle).normalized()
		var yaw_err := wrapf(atan2(-want.x, -want.z) - atan2(-barrel.x, -barrel.z), -PI, PI)
		var pitch_err := asin(clampf(want.y, -1, 1)) - asin(clampf(barrel.y, -1, 1))
		var k := minf(1.0 - exp(-delta * 12.0), 0.5)
		_aim_yaw_off = clampf(_aim_yaw_off + yaw_err * k, -0.9, 0.9)
		_aim_pitch_off = clampf(_aim_pitch_off + pitch_err * k, -0.7, 0.7)
	else:
		var k2 := 1.0 - exp(-delta * 4.0)
		_aim_yaw_off = lerpf(_aim_yaw_off, 0.0, k2)
		_aim_pitch_off = lerpf(_aim_pitch_off, 0.0, k2)

## Which jump set fits the current weapon: "rifle" (rifle pack clips),
## "unarmed" (free-hand clips) or "legs" (legs only, arms keep the weapon).
func _jump_set() -> String:
	var st := weapons.stance()
	if st == "rifle":
		return "rifle"
	if st == "unarmed" and hp >= 35.0:
		return "unarmed"
	return "legs"

func _start_stop(speed: float) -> void:
	_root_anim = "action_adventure/run_to_stop"
	# the clip enters at ~4 m/s; play it faster when stopping from a sprint
	_root_speed = clampf(speed / 4.0, 0.9, 1.5)
	_root_from = 0.0
	var len := AnimDB.get_anim(_root_anim).length
	_root_dur = (len - 0.05) / _root_speed
	_root_t = 0.0
	body.play_action(_root_anim, "full", 0.0, len - 0.05, _root_speed, 0.15, 0.3)

func _footsteps(delta: float, speed: float) -> void:
	if not is_on_floor() or speed < 0.5:
		_step_t = 0.0
		return
	_step_t += delta * (1.6 + speed * 0.42)
	if _step_t >= 1.0:
		_step_t = 0.0
		Sfx.play(self, Sfx.footstep(), global_position, -14.0 + speed * 1.2, 0.15)

func take_hit(info: Dictionary) -> void:
	if dead:
		return
	hp -= float(info.get("damage", 0.0))
	_regen_wait = 5.0
	health_changed.emit(hp)
	rig.add_trauma(0.35)
	var dir: Vector3 = info.get("dir", Vector3.ZERO)
	var local := global_transform.basis.inverse() * dir
	body.pose.flinch = Vector3(-0.35, 0, clampf(local.x, -1, 1) * 0.4)
	velocity += dir * 2.0
	if hp <= 0.0:
		die(dir * float(info.get("force", 200.0)), info.get("point", global_position + Vector3.UP))

func die(impulse := Vector3.ZERO, at := Vector3.ZERO) -> void:
	if dead:
		return
	dead = true
	hp = 0.0
	health_changed.emit(hp)
	weapons.drop_visual()
	body.ragdoll(impulse, at, velocity)
	_shape.disabled = true
	get_tree().create_timer(3.5).timeout.connect(respawn)

func respawn() -> void:
	dead = false
	hp = 100.0
	health_changed.emit(hp)
	velocity = Vector3.ZERO
	global_position = spawn_point
	_shape.disabled = false
	body.ragdolled = false
	body.setup(character_name)
	weapons.reattach()
