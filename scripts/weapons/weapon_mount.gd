class_name WeaponMount
## Works out where a weapon sits in the right hand.
## Guns: sample the stance's aim pose, then solve the hand-local transform
## that makes the barrel point straight ahead of the body. That keeps every
## gun lined up with the crosshair without hand-tuned numbers.

const PALM := Vector3(0.0, 0.075, 0.025)   # wrist -> palm centre, hand space

static func bone_pose_model(sk: Skeleton3D, a: Animation, bone: String, t: float) -> Transform3D:
	var chain := []
	var b := sk.find_bone(bone)
	while b != -1:
		chain.push_front(b)
		b = sk.get_bone_parent(b)
	var g := Transform3D()
	for bi in chain:
		var rest := sk.get_bone_rest(bi)
		var name := sk.get_bone_name(bi)
		var rot := rest.basis.get_rotation_quaternion()
		var pos := rest.origin
		var rt := a.find_track(NodePath("Skeleton3D:" + name), Animation.TYPE_ROTATION_3D)
		if rt != -1:
			rot = a.rotation_track_interpolate(rt, t)
		var pt := a.find_track(NodePath("Skeleton3D:" + name), Animation.TYPE_POSITION_3D)
		if pt != -1:
			pos = a.position_track_interpolate(pt, t) * sk.motion_scale
		g = g * Transform3D(Basis(rot), pos)
	return g

static func gun_local(sk: Skeleton3D, aim_anim: String) -> Transform3D:
	var a := AnimDB.get_anim(aim_anim)
	var h := bone_pose_model(sk, a, "RightHand", 0.0)
	# barrel (+X) forward (+Z in model space), up stays up
	var d := Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0))
	var origin := h * PALM
	return h.affine_inverse() * Transform3D(d, origin)

static func melee_local() -> Transform3D:
	# handle (+Y) runs through the fist along the hand's X axis
	var b := Basis(Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1))
	return Transform3D(b, PALM)
