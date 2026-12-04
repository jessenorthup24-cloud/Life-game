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
# left-hand IK onto a weapon's handguard
var ik_weight := 0.0
var ik_hand_to_weapon := Transform3D()   # weapon frame in right-hand space
var ik_fore := Vector3.ZERO              # handguard point in weapon space
## Support-hand grip in weapon space (x barrel, y up, z right). Left-hand bone
## axes: y = fingers, z = out of the palm, -x = thumb. Palm faces up and a
## little right under the handguard, fingers reach over the right side,
## thumb runs forward along the left side.
const SUPPORT_BASIS := Basis(Vector3(-1, 0, 0), Vector3(0, -0.34, 0.94), Vector3(0, 0.94, 0.34))
var ik_basis_w := SUPPORT_BASIS
var ik_palm_n := Vector3(0, 0, 1)        # palm -> barrel direction in hand space
var ik_gap := 0.03                       # handguard half-thickness
const LEFT_PALM := Vector3(0.0, 0.07, 0.02)   # wrist -> palm surface, hand space
var finger_curl := 0.0      # 0 open .. 1 wrapped around a handguard
var gun_roll := 0.0         # radians, roll the gun around its barrel (reloads)
var gun_pitch := 0.0        # radians, muzzle up
var head_down := 0.0        # radians, look at the gun
const CURL_SIGN := 1.0
const CURL := {"Index1": 0.95, "Index2": 1.25, "Index3": 0.9, "Middle1": 1.0, "Middle2": 1.3, "Middle3": 0.9,
	"Thumb2": 0.5, "Thumb3": 0.6}

var _b := {}

func _ready() -> void:
	var sk := get_skeleton()
	for n in ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head", "RightHand", "LeftArm", "LeftForeArm", "LeftHand"]:
		_b[n] = sk.find_bone(n)
	for f in CURL:
		_b["L" + f] = sk.find_bone("LeftHand" + f)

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

	_rotate_bone_model(sk, _b.Head, right, -head_down)
	if absf(gun_roll) > 0.001 or absf(gun_pitch) > 0.001:
		_tilt_gun(sk)
	if ik_weight > 0.001:
		_support_hand_ik(sk)
	if finger_curl > 0.001:
		for f in CURL:
			var bi: int = _b["L" + f]
			if bi >= 0:
				var q := sk.get_bone_pose_rotation(bi) * Quaternion(Vector3.RIGHT, CURL[f] * finger_curl * CURL_SIGN)
				sk.set_bone_pose_rotation(bi, q.normalized())

## Rolls/pitches the trigger hand (and so the gun) around the barrel line.
func _tilt_gun(sk: Skeleton3D) -> void:
	var rh := sk.get_bone_global_pose(_b.RightHand)
	var wx := rh * ik_hand_to_weapon
	var barrel := wx.basis.x.normalized()
	var side := wx.basis.z.normalized()
	var r := Basis(barrel, gun_roll) * Basis(side, gun_pitch)
	rh.basis = r * rh.basis
	sk.set_bone_global_pose(_b.RightHand, rh)

func _support_hand_ik(sk: Skeleton3D) -> void:
	var rh := sk.get_bone_global_pose(_b.RightHand)
	var wx := rh * ik_hand_to_weapon
	var hand_basis := (wx.basis.orthonormalized() * ik_basis_w).orthonormalized()
	# palm surface sits under the handguard, slightly to its left
	var palm := wx * (ik_fore + Vector3(0, -ik_gap, -0.03))
	var wrist_target := palm - hand_basis * LEFT_PALM
	_two_bone_ik(sk, _b.LeftArm, _b.LeftForeArm, _b.LeftHand, wrist_target, hand_basis, ik_weight)

func _two_bone_ik(sk: Skeleton3D, upper: int, lower: int, end: int, target: Vector3, end_basis: Basis, w: float) -> void:
	var gu := sk.get_bone_global_pose(upper)
	var gl := sk.get_bone_global_pose(lower)
	var ge := sk.get_bone_global_pose(end)
	var S := gu.origin
	var E := gl.origin
	var W := ge.origin
	var a := S.distance_to(E)
	var b := E.distance_to(W)
	var T := W.lerp(target, w)
	var to := T - S
	var d := clampf(to.length(), 0.01, (a + b) * 0.999)
	var dir := to.normalized()
	# keep the elbow bending the way the animation had it
	var pole := (E - S) - dir * (E - S).dot(dir)
	if pole.length() < 0.0001:
		pole = Vector3.DOWN - dir * Vector3.DOWN.dot(dir)
	pole = pole.normalized()
	var ang := acos(clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0))
	var E2 := S + (dir * cos(ang) + pole * sin(ang)) * a
	var r1 := Quaternion((E - S).normalized(), (E2 - S).normalized())
	gu.basis = Basis(r1) * gu.basis
	sk.set_bone_global_pose(upper, gu)
	gl = sk.get_bone_global_pose(lower)
	var wc := sk.get_bone_global_pose(end).origin
	var r2 := Quaternion((wc - gl.origin).normalized(), (T - gl.origin).normalized())
	gl.basis = Basis(r2) * gl.basis
	sk.set_bone_global_pose(lower, gl)
	ge = sk.get_bone_global_pose(end)
	var sc := ge.basis.get_scale()
	var q := ge.basis.orthonormalized().get_rotation_quaternion().slerp(end_basis.get_rotation_quaternion(), w)
	ge.basis = Basis(q).scaled(sc)
	sk.set_bone_global_pose(end, ge)
