extends SceneTree
func _init():
	for p in OS.get_cmdline_user_args():
		var s = load(p).instantiate()
		print("== ", p)
		_d(s, 0)
		for ap in s.find_children("*", "AnimationPlayer", true, false):
			for a in ap.get_animation_list():
				var an = ap.get_animation(a)
				print("  anim ", a, " len=", an.length, " tracks=", an.get_track_count(), " t0=", an.track_get_path(0), " type0=", an.track_get_type(0))
		for sk in s.find_children("*", "Skeleton3D", true, false):
			print("  skel bones=", sk.get_bone_count(), " hips rest=", sk.get_bone_rest(0).origin, " scale ", sk.global_transform.basis.get_scale())
	quit()
func _d(n, l):
	if l > 3: return
	print("  ".repeat(l), n.name, " [", n.get_class(), "]")
	for c in n.get_children(): _d(c, l + 1)
