class_name Humanoid
extends Node3D
## Visual body for any character: loads a BlendPoly mesh, drives it with a
## layered AnimationTree (stance blend spaces -> arm pose layer -> air ->
## upper-body actions -> full-body actions), adds procedural pose layers
## and can turn into a ragdoll.

signal action_finished(layer: String)

const ANIM_REST_HIPS_Y := 0.909124
const ARM_BONES := ["LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand",
	"RightShoulder", "RightArm", "RightForeArm", "RightHand"]
const UPPER_BONES := ["Spine1", "Spine2", "Neck", "Head", "HeadTop_End"]
const LEG_BONES := ["LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase", "RightUpLeg", "RightLeg", "RightFoot", "RightToeBase"]

## stance -> {anims: [full names], idle: name, extra: [[name, Vector2]]}
const STANCES := {
	"unarmed": {"idle": "locomotion/idle", "moves": ["locomotion/walking", "locomotion/running",
		"locomotion/left_strafe_walking", "locomotion/right_strafe_walking",
		"locomotion/left_strafe", "locomotion/right_strafe",
		"pro_melee_axe/unarmed_walk_back", "pro_melee_axe/unarmed_run_back"]},
	"pistol": {"idle": "pistol/pistol_idle", "moves": ["pistol/pistol_walk", "pistol/pistol_run",
		"pistol/pistol_walk_backward", "pistol/pistol_run_backward", "pistol/pistol_strafe",
		"pistol/pistol_strafe_2"]},
	"rifle": {"idle": "rifle_8_way/idle_aiming", "moves": ["rifle_8_way/walk_forward",
		"rifle_8_way/walk_forward_left", "rifle_8_way/walk_forward_right", "rifle_8_way/walk_left",
		"rifle_8_way/walk_right", "rifle_8_way/walk_backward", "rifle_8_way/walk_backward_left",
		"rifle_8_way/walk_backward_right", "rifle_8_way/run_forward", "rifle_8_way/run_forward_left",
		"rifle_8_way/run_forward_right", "rifle_8_way/run_left", "rifle_8_way/run_right",
		"rifle_8_way/run_backward", "rifle_8_way/run_backward_left", "rifle_8_way/run_backward_right",
		"rifle_8_way/sprint_forward", "rifle_8_way/sprint_forward_left", "rifle_8_way/sprint_forward_right",
		"rifle_8_way/sprint_left", "rifle_8_way/sprint_right"]},
	"crouch": {"idle": "rifle_8_way/idle_crouching_aiming", "moves": ["rifle_8_way/walk_crouching_forward",
		"rifle_8_way/walk_crouching_forward_left", "rifle_8_way/walk_crouching_forward_right",
		"rifle_8_way/walk_crouching_left", "rifle_8_way/walk_crouching_right",
		"rifle_8_way/walk_crouching_backward", "rifle_8_way/walk_crouching_backward_left",
		"rifle_8_way/walk_crouching_backward_right"]},
	"melee": {"idle": "pro_melee_axe/standing_idle", "moves": ["pro_melee_axe/standing_walk_forward",
		"pro_melee_axe/standing_walk_back", "pro_melee_axe/standing_walk_left",
		"pro_melee_axe/standing_walk_right", "pro_melee_axe/standing_run_forward",
		"pro_melee_axe/standing_run_back", "locomotion/running", "locomotion/left_strafe",
		"locomotion/right_strafe"]},
	"injured": {"idle": "male_injured/injured_idle", "moves": ["male_injured/injured_walk",
		"male_injured/injured_run", "male_injured/injured_walk_backwards",
		"male_injured/injured_run_backwards"]},
	"zombie": {"idle": "scary_zombie/zombie_idle", "moves": ["scary_zombie/zombie_walk",
		"scary_zombie/zombie_run"]},
}

static var _mat_cache := {}

var character_name := ""
var model: Node3D
var skeleton: Skeleton3D
var tree: AnimationTree
var pose: ProceduralPose
var stance := "unarmed"
var top_speed := {}        # stance -> fastest blend point speed
var ragdolled := false
var sim: PhysicalBoneSimulator3D
var _blend := BlendTreeRef.new()
var _action_end := {"upper": -1.0, "full": -1.0}

class BlendTreeRef:
	var root: AnimationNodeBlendTree

func setup(char_name: String, variant := "01_A", tint := Color.WHITE, stances: Array = []) -> void:
	character_name = char_name
	if model:
		model.queue_free()
	var ps: PackedScene = load("res://assets/characters/SM_Character_%s.fbx" % char_name)
	model = ps.instantiate()
	model.rotation.y = PI  # Mixamo faces +Z, Godot forward is -Z
	add_child(model)
	for ap in model.find_children("*", "AnimationPlayer", true, false):
		ap.queue_free()
	skeleton = model.get_node("Skeleton3D")
	skeleton.motion_scale = skeleton.get_bone_rest(skeleton.find_bone("Hips")).origin.y / ANIM_REST_HIPS_Y
	var mat := material_for(variant, tint)
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	pose = ProceduralPose.new()
	skeleton.add_child(pose)
	var st: Array = stances.duplicate() if not stances.is_empty() else STANCES.keys()
	if st.size() == 1:
		st.append("unarmed" if st[0] != "unarmed" else "melee")  # Transition needs 2+ inputs
	_build_tree(st)

static func material_for(variant: String, tint := Color.WHITE) -> StandardMaterial3D:
	var key := variant + str(tint)
	if not _mat_cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://assets/textures/BlendPoly_City_Texture_%s.png" % variant)
		m.albedo_color = tint
		m.roughness = 0.85
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_mat_cache[key] = m
	return _mat_cache[key]

# ---------------------------------------------------------------- tree
func _anim_node(full: String) -> AnimationNodeAnimation:
	var n := AnimationNodeAnimation.new()
	n.animation = full
	return n

func _make_filter(node: AnimationNode, bones: Array) -> void:
	node.filter_enabled = true
	for b in bones:
		node.set_filter_path(NodePath("Skeleton3D:" + b), true)
	# fingers ride along with the hands
	for side in ["Left", "Right"]:
		if bones.has(side + "Hand"):
			for f in ["Thumb", "Index", "Middle"]:
				for i in range(1, 5):
					node.set_filter_path(NodePath("Skeleton3D:%sHand%s%d" % [side, f, i]), true)

func _build_tree(stances: Array) -> void:
	tree = AnimationTree.new()
	tree.name = "AnimationTree"
	AnimDB.add_all_to(tree)
	var bt := AnimationNodeBlendTree.new()
	_blend.root = bt
	var trans := AnimationNodeTransition.new()
	trans.xfade_time = 0.3
	var y := 0
	for s in stances:
		var cfg: Dictionary = STANCES[s]
		var bs := AnimationNodeBlendSpace2D.new()
		bs.min_space = Vector2(-8, -8)
		bs.max_space = Vector2(8, 8)
		bs.add_blend_point(_anim_node(cfg.idle), Vector2.ZERO)
		var top := 0.1
		for full in cfg.moves:
			var a := AnimDB.get_anim(full)
			var sp: float = a.get_meta("speed", 0.0)
			var d: Vector3 = a.get_meta("dir", Vector3.FORWARD)
			var p := Vector2(-d.x, d.z) * sp
			bs.add_blend_point(_anim_node(full), p)
			top = maxf(top, sp)
		top_speed[s] = top
		# a 2D blend space needs triangles: pad forward-only sets with side/back points
		var spread := false
		for i in bs.get_blend_point_count():
			if absf(bs.get_blend_point_position(i).x) > 0.2 or bs.get_blend_point_position(i).y < -0.2:
				spread = true
		if not spread:
			var fwd_anim: String = cfg.moves[0]
			bs.add_blend_point(_anim_node(fwd_anim), Vector2(-1.0, 0.4))
			bs.add_blend_point(_anim_node(fwd_anim), Vector2(1.0, 0.4))
			bs.add_blend_point(_anim_node(cfg.idle), Vector2(0, -1.0))
		bt.add_node("bs_" + s, bs, Vector2(0, y * 120))
		trans.add_input(s)
		y += 1
	bt.add_node("stance", trans, Vector2(300, 0))
	for i in trans.get_input_count():
		bt.connect_node("stance", i, "bs_" + trans.get_input_name(i))
	var ts := AnimationNodeTimeScale.new()
	bt.add_node("speed_ts", ts, Vector2(500, 0))
	bt.connect_node("speed_ts", 0, "stance")
	# arm pose layer: holds a weapon pose over any locomotion
	var arm := AnimationNodeBlend2.new()
	_make_filter(arm, ARM_BONES)
	bt.add_node("arm_pose", arm, Vector2(700, 0))
	bt.add_node("arm_pose_anim", _anim_node("pro_melee_axe/standing_idle"), Vector2(500, 200))
	bt.connect_node("arm_pose", 0, "speed_ts")
	bt.connect_node("arm_pose", 1, "arm_pose_anim")
	# air
	var air := AnimationNodeTransition.new()
	air.xfade_time = 0.18
	air.add_input("ground")
	air.add_input("fall")
	bt.add_node("air", air, Vector2(900, 0))
	bt.add_node("fall_anim", _anim_node("action_adventure/falling_idle"), Vector2(700, 200))
	# legs-only air pose in series (a node output can only feed one input):
	# arms and torso keep holding the weapon while the legs tuck
	var legs := AnimationNodeBlend2.new()
	_make_filter(legs, LEG_BONES)
	bt.add_node("fall_legs", legs, Vector2(800, 300))
	bt.add_node("fall_legs_anim", _anim_node("rifle_8_way/jump_loop"), Vector2(700, 400))
	bt.connect_node("fall_legs", 0, "arm_pose")
	bt.connect_node("fall_legs", 1, "fall_legs_anim")
	bt.connect_node("air", 0, "fall_legs")
	bt.connect_node("air", 1, "fall_anim")
	# upper-body one shot (attacks while moving)
	var upper := AnimationNodeOneShot.new()
	upper.fadein_time = 0.12
	upper.fadeout_time = 0.25
	_make_filter(upper, ARM_BONES + UPPER_BONES)
	bt.add_node("upper", upper, Vector2(1100, 0))
	bt.add_node("upper_anim", _anim_node("pro_melee_axe/standing_melee_attack_horizontal"), Vector2(900, 250))
	bt.add_node("upper_ts", AnimationNodeTimeScale.new(), Vector2(1000, 250))
	bt.connect_node("upper_ts", 0, "upper_anim")
	bt.connect_node("upper", 0, "air")
	bt.connect_node("upper", 1, "upper_ts")
	# full-body one shot
	var full := AnimationNodeOneShot.new()
	full.fadein_time = 0.12
	full.fadeout_time = 0.25
	bt.add_node("full", full, Vector2(1300, 0))
	bt.add_node("full_anim", _anim_node("action_adventure/hard_landing"), Vector2(1100, 250))
	bt.add_node("full_ts", AnimationNodeTimeScale.new(), Vector2(1200, 250))
	bt.connect_node("full_ts", 0, "full_anim")
	bt.connect_node("full", 0, "upper")
	bt.connect_node("full", 1, "full_ts")
	bt.connect_node("output", 0, "full")
	tree.tree_root = bt
	model.add_child(tree)
	tree.root_node = NodePath("..")
	tree.active = true
	tree.set("parameters/arm_pose/blend_amount", 0.0)
	tree.set("parameters/fall_legs/blend_amount", 0.0)
	tree.set("parameters/speed_ts/scale", 1.0)
	tree.set("parameters/upper_ts/scale", 1.0)
	tree.set("parameters/full_ts/scale", 1.0)
	set_stance(stances[0], true)
	tree.set("parameters/air/transition_request", "ground")

# ---------------------------------------------------------------- control
func set_stance(s: String, instant := false) -> void:
	if not top_speed.has(s):
		return
	stance = s
	tree.set("parameters/stance/transition_request", s)

## local_vel: x = right, y = forward (m/s, character space)
func set_move(local_vel: Vector2) -> void:
	var top: float = top_speed.get(stance, 4.0)
	var spd := local_vel.length()
	var scale := 1.0
	if spd > top:
		scale = lerpf(1.0, spd / top, 0.85)
		local_vel = local_vel / spd * top
	tree.set("parameters/bs_%s/blend_position" % stance, local_vel)
	# re-assert transition states until the tree has actually applied them
	if String(tree.get("parameters/stance/current_state")) != stance:
		tree.set("parameters/stance/transition_request", stance)
	if String(tree.get("parameters/air/current_state")) != _air_state:
		tree.set("parameters/air/transition_request", _air_state)
	tree.set("parameters/speed_ts/scale", scale)

func set_arm_pose(anim: String, amount: float) -> void:
	var node: AnimationNodeAnimation = _blend.root.get_node("arm_pose_anim")
	if anim != "" and node.animation != anim:
		node.animation = anim
	tree.set("parameters/arm_pose/blend_amount", amount)

var _air_state := "ground"
var _legs_target := 0.0
var _legs_amount := 0.0
func set_falling(on: bool, anim := "action_adventure/falling_idle", legs_only := false) -> void:
	var node: AnimationNodeAnimation = _blend.root.get_node("fall_legs_anim" if legs_only else "fall_anim")
	if node.animation != anim:
		node.animation = anim
	_legs_target = 1.0 if on and legs_only else 0.0
	var st := "fall" if on and not legs_only else "ground"
	if st != _air_state:
		_air_state = st
		tree.set("parameters/air/transition_request", st)

func _process(delta: float) -> void:
	if tree == null or ragdolled:
		return
	_legs_amount = move_toward(_legs_amount, _legs_target, delta * 6.0)
	tree.set("parameters/fall_legs/blend_amount", _legs_amount)

## Model-space root travel of a baked one-shot at time t (meters, x right / z forward).
static func root_at(anim: String, t: float) -> Vector2:
	var c: PackedVector2Array = AnimDB.get_anim(anim).get_meta("root", PackedVector2Array())
	if c.is_empty():
		return Vector2.ZERO
	var f := clampf(t * 30.0, 0.0, c.size() - 1.001)
	var i := int(f)
	return c[i].lerp(c[mini(i + 1, c.size() - 1)], f - i)

func play_action(anim: String, layer := "full", from := 0.0, to := -1.0, speed := 1.0,
		fade_in := 0.12, fade_out := 0.25) -> float:
	var a := AnimDB.get_anim(anim)
	if a == null:
		return 0.0
	if to < 0.0:
		to = a.length
	var node: AnimationNodeAnimation = _blend.root.get_node(layer + "_anim")
	node.animation = anim
	node.use_custom_timeline = true
	node.start_offset = from
	node.timeline_length = maxf(0.05, to - from)
	node.stretch_time_scale = false
	node.loop_mode = Animation.LOOP_NONE
	var os: AnimationNodeOneShot = _blend.root.get_node(layer)
	os.fadein_time = fade_in
	os.fadeout_time = fade_out
	tree.set("parameters/%s_ts/scale" % layer, speed)
	tree.set("parameters/%s/request" % layer, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	var dur := (to - from) / maxf(speed, 0.01)
	_action_end[layer] = Time.get_ticks_msec() / 1000.0 + dur
	return dur

func is_action_playing(layer := "full") -> bool:
	return bool(tree.get("parameters/%s/active" % layer))

func stop_action(layer := "full") -> void:
	tree.set("parameters/%s/request" % layer, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)

func bone_global(name: String) -> Transform3D:
	var i := skeleton.find_bone(name)
	return skeleton.global_transform * skeleton.get_bone_global_pose(i)

func attach(bone: String, node: Node3D, local: Transform3D) -> BoneAttachment3D:
	var ba := BoneAttachment3D.new()
	ba.bone_name = bone
	skeleton.add_child(ba)
	ba.add_child(node)
	node.transform = local
	return ba

# ---------------------------------------------------------------- ragdoll
const RAG := [
	# bone, end bone, radius, mass, swing, twist
	["Hips", "Spine1", 0.13, 12.0, 20.0, 10.0],
	["Spine1", "Neck", 0.14, 14.0, 25.0, 20.0],
	["Head", "HeadTop_End", 0.1, 5.0, 40.0, 40.0],
	["LeftArm", "LeftForeArm", 0.05, 2.5, 70.0, 30.0],
	["LeftForeArm", "LeftHand", 0.045, 1.6, 70.0, 10.0],
	["RightArm", "RightForeArm", 0.05, 2.5, 70.0, 30.0],
	["RightForeArm", "RightHand", 0.045, 1.6, 70.0, 10.0],
	["LeftUpLeg", "LeftLeg", 0.075, 8.0, 50.0, 10.0],
	["LeftLeg", "LeftFoot", 0.06, 4.0, 60.0, 5.0],
	["RightUpLeg", "RightLeg", 0.075, 8.0, 50.0, 10.0],
	["RightLeg", "RightFoot", 0.06, 4.0, 60.0, 5.0],
]

func ragdoll(impulse := Vector3.ZERO, at := Vector3.ZERO, inherit_velocity := Vector3.ZERO) -> void:
	if ragdolled:
		return
	ragdolled = true
	tree.active = false
	pose.active = false
	sim = PhysicalBoneSimulator3D.new()
	skeleton.add_child(sim)
	var bodies := []
	for r in RAG:
		var bi := skeleton.find_bone(r[0])
		var ei := skeleton.find_bone(r[1])
		var bg := skeleton.get_bone_global_rest(bi)
		var eg := skeleton.get_bone_global_rest(ei)
		var dir_local: Vector3 = bg.affine_inverse() * eg.origin
		var length := maxf(dir_local.length(), 0.05)
		var align := Basis(Quaternion(Vector3.UP, dir_local.normalized()))
		var pb := PhysicalBone3D.new()
		pb.name = "PB_" + r[0]
		pb.bone_name = r[0]
		pb.mass = r[3]
		pb.linear_damp = 0.15
		pb.angular_damp = 2.5
		pb.friction = 0.9
		pb.collision_layer = 4
		pb.collision_mask = 1 | 8
		pb.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
		pb.body_offset = Transform3D(align, dir_local * 0.5)
		pb.joint_offset = Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0, -length * 0.5, 0))
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = r[2]
		cap.height = maxf(length + r[2] * 0.6, r[2] * 2.0 + 0.01)
		cs.shape = cap
		pb.add_child(cs)
		sim.add_child(pb)
		pb.set("joint_constraints/swing_span", r[4])
		pb.set("joint_constraints/twist_span", r[5])
		pb.set("joint_constraints/softness", 0.8)
		pb.set("joint_constraints/relaxation", 1.0)
		bodies.append(pb)
	sim.physical_bones_start_simulation()
	await get_tree().physics_frame
	var best: PhysicalBone3D = null
	var bd := INF
	for pb: PhysicalBone3D in bodies:
		pb.linear_velocity = inherit_velocity
		var d := pb.global_position.distance_to(at)
		if d < bd:
			bd = d
			best = pb
	if best and impulse != Vector3.ZERO:
		best.apply_impulse(impulse, at - best.global_position)
		for pb: PhysicalBone3D in bodies:
			pb.apply_central_impulse(impulse * 0.12)

func ragdoll_bodies() -> Array:
	return sim.get_children() if sim else []
