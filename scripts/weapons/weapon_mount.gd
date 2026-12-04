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

static func gun_local(sk: Skeleton3D, aim_anim: String, weapon_id := "") -> Transform3D:
	var a := AnimDB.get_anim(aim_anim)
	var h := bone_pose_model(sk, a, "RightHand", 0.0)
	var origin := h * PALM
	var d := Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0))  # barrel forward, up up
	var w: Dictionary = WeaponData.W.get(weapon_id, {})
	if w.has("fore"):
		# two-handed: lay the gun along the line from the trigger hand to the
		# support hand so the stock meets the shoulder and the front hand sits
		# on the handguard
		var lh := bone_pose_model(sk, a, "LeftHand", 0.0)
		var lp := lh * PALM
		var sc: float = w.get("scale", 1.0)
		var u: Vector3 = ((w.fore - w.grip) * sc).normalized()   # mesh-space grip -> handguard
		var v := (lp - origin).normalized()                      # model-space right palm -> left palm
		# keep the muzzle near level: blend toward straight ahead
		v = v.lerp(Vector3(0, v.y, 1).normalized(), float(w.get("level", 0.35))).normalized()
		var a3 := u.cross(Vector3.UP).normalized()
		var A := Basis(u, a3.cross(u), a3)
		var b3 := v.cross(Vector3.UP).normalized()
		var B := Basis(v, b3.cross(v), b3)
		d = B * A.transposed()
	return h.affine_inverse() * Transform3D(d, origin)

static func melee_local() -> Transform3D:
	# handle (+Y) runs through the fist along the hand's X axis
	var b := Basis(Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1))
	return Transform3D(b, PALM)

## Support-hand grip taken from the stance's aim pose: the hand's orientation
## relative to the gun as the animator posed it, plus the palm normal (the
## direction from the palm toward the barrel). At runtime the IK keeps that
## orientation and slides the palm onto the handguard.
static func support_grip(sk: Skeleton3D, aim_anim: String, weapon_id: String) -> Dictionary:
	var w: Dictionary = WeaponData.W[weapon_id]
	var a := AnimDB.get_anim(aim_anim)
	var wx := bone_pose_model(sk, a, "RightHand", 0.0) * gun_local(sk, aim_anim, weapon_id)
	var hl := bone_pose_model(sk, a, "LeftHand", 0.0)
	var basis_w := (wx.basis.orthonormalized().inverse() * hl.basis.orthonormalized()).orthonormalized()
	var sc: float = w.get("scale", 1.0)
	var fore: Vector3 = wx * ((w.fore - w.grip) * sc)
	var axis := wx.basis.x.normalized()
	var palm := hl * Vector3(0, 0.075, 0)
	var q := fore + axis * (palm - fore).dot(axis)
	var n_model := (q - palm).normalized()
	var n_hand := (hl.basis.orthonormalized().inverse() * n_model).normalized()
	return {"basis_w": basis_w, "palm_n": n_hand}
