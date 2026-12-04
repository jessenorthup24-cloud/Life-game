class_name ProceduralPose
extends SkeletonModifier3D
## Layers procedural motion on top of the AnimationTree result:
## turn lean, acceleration lean, aim pitch, recoil kick and landing dip.
## Values are in model space; the character faces +Z inside its model.

var lean_roll := 0.0      # radians, lean into turns (positive = lean right)
var lean_pitch := 0.0     # radians, positive = lean forward
var aim_pitch := 0.0      # radians, positive = look up
var aim_weight := 0.0     # 0..1 how much aim pitch drives the spine
var recoil := 0.0         # radians of upper-body kick
var hips_drop := 0.0      # meters, landing compression
var flinch := Vector3.ZERO  # hit reaction rotation (x pitch, z roll)

var _b := {}

func _ready() -> void:
	var sk := get_skeleton()
	for n in ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head"]:
		_b[n] = sk.find_bone(n)

func _rotate_bone_model(sk: Skeleton3D, bone: int, axis: Vector3, angle: float) -> void:
	if bone < 0 or absf(angle) < 0.0001:
		return
	var g := sk.get_bone_global_pose(bone).basis.orthonormalized()
	var delta := g.inverse() * Basis(axis, angle) * g
	var q := sk.get_bone_pose_rotation(bone) * delta.get_rotation_quaternion()
	sk.set_bone_pose_rotation(bone, q.normalized())

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or _b.is_empty():
		return
	var fwd := Vector3(0, 0, 1)
	var right := Vector3(-1, 0, 0)
	# whole-body lean from the hips
	_rotate_bone_model(sk, _b.Hips, fwd, lean_roll * 0.45 + flinch.z * 0.3)
	_rotate_bone_model(sk, _b.Spine, fwd, lean_roll * 0.35)
	_rotate_bone_model(sk, _b.Spine, right, -lean_pitch * 0.6 + flinch.x * 0.5)
	# aim pitch + recoil spread over the spine so it bends naturally
	var p := aim_pitch * aim_weight
	_rotate_bone_model(sk, _b.Spine1, right, p * 0.3 + recoil * 0.3 + flinch.x * 0.3)
	_rotate_bone_model(sk, _b.Spine2, right, p * 0.35 + recoil * 0.7)
	_rotate_bone_model(sk, _b.Neck, right, p * 0.15)
	_rotate_bone_model(sk, _b.Head, right, p * 0.2 - recoil * 0.4)
	if absf(hips_drop) > 0.0005:
		sk.set_bone_pose_position(_b.Hips, sk.get_bone_pose_position(_b.Hips) - Vector3(0, hips_drop, 0))
