extends SceneTree
func _init():
	for f in DirAccess.get_files_at("res://assets/weapons"):
		if not f.ends_with(".fbx"): continue
		var s = load("res://assets/weapons/" + f).instantiate()
		for m in s.find_children("*", "MeshInstance3D", true, false):
			var t = Transform3D()
			var n = m
			while n != s: t = n.transform * t; n = n.get_parent()
			print(f, " ", m.name, " aabb=", t * m.get_aabb(), " surf=", m.mesh.get_surface_count())
		s.free()
	var c = load("res://assets/characters/SM_Character_Women_Doctor.fbx").instantiate()
	var sk: Skeleton3D = c.get_node("Skeleton3D")
	print("woman hips ", sk.get_bone_rest(0).origin, " head ", sk.get_bone_global_rest(sk.find_bone("Head")).origin)
	var c2 = load("res://assets/characters/SM_Character_BusinessMan_Shirt.fbx").instantiate()
	var sk2: Skeleton3D = c2.get_node("Skeleton3D")
	for b in ["Hips","Head","HeadTop_End","RightHand","RightHandMiddle1","RightForeArm","LeftHand","LeftFoot"]:
		var i = sk2.find_bone(b); var g = sk2.get_bone_global_rest(i)
		print(b, " pos=", g.origin, " x=", g.basis.x.normalized(), " y=", g.basis.y.normalized(), " z=", g.basis.z.normalized())
	quit()
