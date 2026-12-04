extends SceneTree
## Bakes every Mixamo FBX in res://assets/anims_src/<pack>/ into
## res://assets/anims/<pack>.res (one AnimationLibrary per pack).
## - keeps Hips position + rotations only (retarget-safe across body sizes)
## - strips forward drift from looping locomotion and stores real speed in meta
## Run: godot --headless --path . -s tools/bake_anims.gd

const SRC := "res://assets/anims_src"
const DST := "res://assets/anims"
const ANIM_REST_HIPS_Y := 0.909124

const LOOP_WORDS := ["idle", "walk", "run", "sprint", "strafe", "crawl", "sneak", "falling_idle"]
## One-shots whose forward travel should drive the capsule instead of
## sliding the mesh away from it (root motion is stored as a curve).
const STRIP_ROOT := ["run_to_stop", "jumping_up", "hard_landing", "falling_to_roll", "jump_up",
	"jump_down", "pistol_jump", "pistol_jump_2", "unarmed_jump", "unarmed_jump_running", "standing_jump"]
const ONESHOT_WORDS := ["turn", "_to_", "jump", "attack", "death", "dying", "react", "landing",
	"roll", "stop", "equip", "disarm", "taunt", "bite", "biting", "scream", "combo", "stand_to", "cover_to"]

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(DST)
	var report := {}
	for pack in DirAccess.get_directories_at(SRC):
		var lib := AnimationLibrary.new()
		for f in DirAccess.get_files_at(SRC + "/" + pack):
			if not f.ends_with(".fbx"):
				continue
			var a := _bake(SRC + "/" + pack + "/" + f)
			if a:
				var n := f.get_basename()
				lib.add_animation(n, a)
				report[pack + "/" + n] = [snappedf(a.length, 0.01), a.loop_mode, snappedf(a.get_meta("speed", 0.0), 0.01)]
		var err := ResourceSaver.save(lib, DST + "/" + pack + ".res", ResourceSaver.FLAG_COMPRESS)
		print("saved ", pack, " (", lib.get_animation_list().size(), " anims) err=", err)
	var fa := FileAccess.open(DST + "/report.json", FileAccess.WRITE)
	fa.store_string(JSON.stringify(report, "\t", true))
	quit()

func _is_loop(n: String) -> bool:
	for w in ONESHOT_WORDS:
		if n.contains(w) and not (w == "turn" and n.contains("arc")):
			# "falling idle" and sneaks loop even though they contain other words
			if n == "falling_idle" or n.contains("sneak") or n == "jump_loop":
				return true
			return false
	for w in LOOP_WORDS:
		if n.contains(w):
			return true
	return false

func _bake(path: String) -> Animation:
	var scene: Node = load(path).instantiate()
	var ap: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
	var src: Animation = null
	for an in ap.get_animation_list():
		var cand: Animation = ap.get_animation(an)
		if src == null or String(an) == "mixamo_com" or cand.length > src.length:
			src = cand
			if String(an) == "mixamo_com":
				break
	var n := path.get_file().get_basename()
	var out := Animation.new()
	out.length = src.length
	var hips_track := -1
	for i in src.get_track_count():
		var p := String(src.track_get_path(i))
		if not p.begins_with("Skeleton3D:"):
			continue
		var bone := p.get_slice(":", 1)
		var t := src.track_get_type(i)
		if t == Animation.TYPE_SCALE_3D:
			continue
		if t == Animation.TYPE_POSITION_3D and bone != "Hips":
			continue
		var j := out.add_track(t)
		out.track_set_path(j, NodePath("Skeleton3D:" + bone))
		out.track_set_interpolation_type(j, Animation.INTERPOLATION_LINEAR)
		for k in src.track_get_key_count(i):
			out.track_insert_key(j, src.track_get_key_time(i, k), src.track_get_key_value(i, k))
		if t == Animation.TYPE_POSITION_3D:
			hips_track = j
	var loop := _is_loop(n)
	out.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var speed := 0.0
	var dir := Vector3.ZERO
	if hips_track >= 0:
		var kc := out.track_get_key_count(hips_track)
		var p0: Vector3 = out.track_get_key_value(hips_track, 0)
		var p1: Vector3 = out.track_get_key_value(hips_track, kc - 1)
		var d := p1 - p0
		d.y = 0
		var travel := d.length()
		if loop and travel > 0.05:
			speed = travel / out.length
			dir = d.normalized()
			for k in kc:
				var tk := out.track_get_key_time(hips_track, k)
				var v: Vector3 = out.track_get_key_value(hips_track, k)
				v -= d * (tk / out.length)
				v.x -= p0.x
				v.z -= p0.z
				out.track_set_key_value(hips_track, k, v)
		elif loop:
			for k in kc:
				var v: Vector3 = out.track_get_key_value(hips_track, k)
				v.x -= p0.x
				v.z -= p0.z
				out.track_set_key_value(hips_track, k, v)
		out.set_meta("travel", travel)
		if not loop and STRIP_ROOT.has(n):
			# sample model-space XZ displacement at 30 Hz, then pin the hips in place
			var curve := PackedVector2Array()
			var steps := int(out.length * 30.0) + 1
			for i in steps:
				var v: Vector3 = out.position_track_interpolate(hips_track, minf(i / 30.0, out.length)) - p0
				curve.append(Vector2(v.x, v.z))
			out.set_meta("root", curve)
			for k in kc:
				var v2: Vector3 = out.track_get_key_value(hips_track, k)
				v2.x = 0.0
				v2.z = 0.0
				out.track_set_key_value(hips_track, k, v2)
	out.set_meta("speed", speed)
	out.set_meta("dir", dir)
	out.optimize(0.01, 0.01, 3)
	scene.free()
	return out
