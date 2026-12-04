class_name Enemy
extends CharacterBody3D
## Zombies (chase + bite) and training dummies (stand, react, ragdoll,
## respawn). Both react to hits with directional flinches, stagger
## clips and knockback; death hands the body to the ragdoll.

const CHARACTERS := ["Male_Casual1", "Male_Casual2", "Male_Hoodie", "Male_Jacket", "Male_Prisoner",
	"Male_T_shirt", "FactoryMan", "Male_Constructor", "Male_Doctor", "Women_Casual2", "Woman_Casual1",
	"Women_Coat", "Women_Prisoner", "Male_Police", "Male_FireMan", "Male_Waiter1"]

var mode := "zombie"          # "zombie" or "dummy"
var runner := false
var hp := 100.0
var max_hp := 100.0
var body: Humanoid
var target: Node3D
var home := Vector3.ZERO

var _dead := false
var _stagger := 0.0
var _attack_cd := 0.0
var _attack_t := -1.0
var _attack_hit_at := 0.0
var _attack_end := 0.0
var _attack_done := false
var _groan_t := 0.0
var _yaw := 0.0
var _speed := 0.0
var _shape: CollisionShape3D
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	add_to_group("enemies")
	collision_layer = 16
	collision_mask = 1 | 2 | 8 | 16
	_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.8
	_shape.shape = cap
	_shape.position.y = 0.9
	add_child(_shape)
	body = Humanoid.new()
	add_child(body)
	_build_body()
	_yaw = rotation.y
	_groan_t = _rng.randf_range(2.0, 8.0)

func _build_body() -> void:
	var ch: String = CHARACTERS[_rng.randi() % CHARACTERS.size()]
	if mode == "zombie":
		var tints := [Color(0.72, 0.86, 0.66), Color(0.8, 0.8, 0.7), Color(0.66, 0.78, 0.7)]
		body.setup(ch, ["01_B", "01_C", "01_A"][_rng.randi() % 3], tints[_rng.randi() % 3], ["zombie"])
		max_hp = 100.0
	else:
		body.setup(ch, "01_A", Color.WHITE, ["melee", "unarmed"])
		max_hp = 260.0
	hp = max_hp

func is_dead() -> bool:
	return _dead

func is_headshot(p: Vector3) -> bool:
	return p.y - global_position.y > 1.5

var _homed := false
func _physics_process(delta: float) -> void:
	if not _homed:
		_homed = true
		home = global_position
	if _dead:
		return
	_stagger = maxf(_stagger - delta, 0.0)
	_attack_cd = maxf(_attack_cd - delta, 0.0)
	var on_floor := is_on_floor()
	if not on_floor:
		velocity.y -= 17.5 * delta
	var desired := Vector3.ZERO
	var face_to := Vector3.ZERO
	if mode == "zombie" and target and is_instance_valid(target) and _stagger <= 0.0:
		var to := target.global_position - global_position
		to.y = 0
		var dist := to.length()
		var target_dead: bool = target.get("dead") == true
		if _attack_t >= 0.0:
			_attack_t += delta
			face_to = to
			if not _attack_done and _attack_t >= _attack_hit_at:
				_attack_done = true
				if dist < 1.7 and not target_dead and target.has_method("take_hit"):
					target.take_hit({"damage": 18.0, "dir": to.normalized(), "point": global_position + Vector3.UP * 1.3, "force": 260.0})
					Sfx.play(self, Sfx.impact("flesh"), target.global_position + Vector3.UP, 0.0)
			if _attack_t >= _attack_end:
				_attack_t = -1.0
				_attack_cd = 0.6
		elif dist < 1.35 and _attack_cd <= 0.0 and not target_dead:
			_start_attack()
		elif dist < 25.0 and not target_dead:
			var spd := (AnimDB.speed_of("scary_zombie/zombie_run") if runner else 0.55)
			desired = to / maxf(dist, 0.01) * spd
			face_to = to
	elif mode == "dummy":
		var back := home - global_position
		back.y = 0
		if back.length() > 0.2 and _stagger <= 0.0:
			desired = back.normalized() * 0.8
	var hv := Vector3(velocity.x, 0, velocity.z)
	hv = hv.move_toward(desired, (6.0 if _stagger <= 0.0 else 3.0) * delta)
	velocity.x = hv.x
	velocity.z = hv.z
	move_and_slide()
	if face_to.length() > 0.1:
		var ty := atan2(-face_to.x, -face_to.z)
		_yaw = lerp_angle(_yaw, ty, 1.0 - exp(-delta * 5.0))
		rotation.y = _yaw
	var local := global_transform.basis.inverse() * hv
	if mode == "zombie":
		# shamblers play the slow walk sped up, runners use the run clip
		var v := Vector2(local.x, -local.z)
		if not runner and v.length() > 0.05:
			body.set_move(v.normalized() * AnimDB.speed_of("scary_zombie/zombie_walk") * clampf(v.length() / 0.55, 0, 1))
			body.tree.set("parameters/speed_ts/scale", clampf(v.length() / AnimDB.speed_of("scary_zombie/zombie_walk"), 0.5, 3.2))
		else:
			body.set_move(v)
		_groan_t -= delta
		if _groan_t <= 0.0 and target:
			_groan_t = _rng.randf_range(4.0, 10.0)
			Sfx.play(self, Sfx.groan(), global_position + Vector3.UP * 1.6, -8.0, 0.2)
	else:
		body.set_move(Vector2(local.x, -local.z))
	body.pose.flinch = body.pose.flinch.lerp(Vector3.ZERO, 1.0 - exp(-delta * 7.0))

func _start_attack() -> void:
	var info := AnimDB.melee_info("scary_zombie/zombie_attack")
	var s: float = info.get("start", 0.5)
	var e: float = info.get("end", 1.6)
	var hit: float = info.get("hits", [0.9])[0]
	var spd := 1.25
	body.play_action("scary_zombie/zombie_attack", "full", maxf(0.0, s - 0.2), e, spd, 0.12, 0.25)
	_attack_t = 0.0
	_attack_hit_at = (hit - maxf(0.0, s - 0.2)) / spd
	_attack_end = (e - maxf(0.0, s - 0.2)) / spd
	_attack_done = false

## Returns true when this hit killed.
func take_hit(info: Dictionary) -> bool:
	if _dead:
		return false
	var dmg: float = info.get("damage", 10.0)
	if OS.has_environment("WDEBUG"): print("TAKEHIT ", mode, " dmg=", dmg, " hp=", hp)
	var dir: Vector3 = info.get("dir", Vector3.FORWARD)
	var point: Vector3 = info.get("point", global_position + Vector3.UP)
	var force: float = info.get("force", 100.0)
	hp -= dmg
	var local := global_transform.basis.inverse() * dir
	# directional flinch on the spine, scaled by how hard the hit was
	var k := clampf(force / 600.0, 0.2, 1.0)
	body.pose.flinch += Vector3(-0.45 * k * signf(-local.z + 0.01), 0, clampf(local.x, -1, 1) * 0.5 * k)
	velocity += Vector3(dir.x, 0, dir.z).normalized() * clampf(force / 220.0, 0.3, 3.5)
	_attack_t = -1.0
	if hp <= 0.0 or (mode == "dummy" and bool(info.get("heavy", false)) and hp < max_hp * 0.5):
		_die(dir * force * 0.35 + Vector3.UP * force * 0.05, point)
		return true
	var heavy: bool = info.get("melee", false) or force > 500.0
	if heavy and _stagger <= 0.0:
		var clip := "pro_melee_axe/standing_react_large_gut"
		if local.x > 0.4:
			clip = "pro_melee_axe/standing_react_large_from_left"
		elif local.x < -0.4:
			clip = "pro_melee_axe/standing_react_large_from_right"
		var len := AnimDB.get_anim(clip).length
		_stagger = body.play_action(clip, "full", 0.0, minf(len, 1.1), 1.35, 0.06, 0.3) * 0.8
	return false

func _die(impulse: Vector3, at: Vector3) -> void:
	_dead = true
	remove_from_group("enemies")
	_shape.disabled = true
	collision_layer = 0
	body.ragdoll(impulse, at, velocity)
	var t := get_tree().create_timer(4.0 if mode == "dummy" else 15.0)
	if mode == "dummy":
		t.timeout.connect(_respawn_dummy)
	else:
		t.timeout.connect(queue_free)

func _respawn_dummy() -> void:
	_dead = false
	add_to_group("enemies")
	_shape.disabled = false
	collision_layer = 16
	global_position = home
	velocity = Vector3.ZERO
	body.ragdolled = false
	_build_body()
