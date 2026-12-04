extends SceneTree
## Measures each attack animation: when the striking limb starts moving,
## when it is fastest (the impact), and when it settles. Writes
## res://assets/anims/melee_timing.json, used to crop swings and time hits.

const ATTACKS := {
	"pro_melee_axe/standing_melee_attack_horizontal": "RightHand",
	"pro_melee_axe/standing_melee_attack_downward": "RightHand",
	"pro_melee_axe/standing_melee_attack_backhand": "RightHand",
	"pro_melee_axe/standing_melee_attack_360_high": "RightHand",
	"pro_melee_axe/standing_melee_attack_360_low": "RightHand",
	"pro_melee_axe/standing_melee_combo_attack_ver_1": "RightHand",
	"pro_melee_axe/standing_melee_combo_attack_ver_2": "RightHand",
	"pro_melee_axe/standing_melee_combo_attack_ver_3": "RightHand",
	"pro_melee_axe/standing_melee_run_jump_attack": "RightHand",
	"pro_melee_axe/standing_melee_attack_kick_ver_1": "RightFoot",
	"pro_melee_axe/standing_melee_attack_kick_ver_2": "RightFoot",
	"scary_zombie/zombie_attack": "RightHand",
	"scary_zombie/zombie_neck_bite": "Head",
}

var sk: Skeleton3D

func _init() -> void:
	var c: Node = load("res://assets/characters/SM_Character_BusinessMan_Shirt.fbx").instantiate()
	sk = c.get_node("Skeleton3D")
	var out := {}
	for full in ATTACKS:
		var parts: PackedStringArray = full.split("/")
		var lib: AnimationLibrary = load("res://assets/anims/%s.res" % parts[0])
		var a: Animation = lib.get_animation(parts[1])
		out[full] = _measure(a, ATTACKS[full])
		print(full, " ", out[full])
	var f := FileAccess.open("res://assets/anims/melee_timing.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "\t", true))
	quit()

func _measure(a: Animation, bone: String) -> Dictionary:
	var dt := 1.0 / 60.0
	var n := int(a.length / dt)
	var prev := Vector3.ZERO
	var speeds := []
	for i in n + 1:
		var t := i * dt
		var p := _bone_pos(a, bone, t)
		speeds.append(0.0 if i == 0 else (p - prev).length() / dt)
		prev = p
	# local maxima above 70% of the peak are separate hits (combos)
	var peak := 0.0
	for s in speeds:
		peak = max(peak, s)
	var hits := []
	for i in range(2, speeds.size() - 2):
		var s: float = speeds[i]
		if s > peak * 0.7 and s >= speeds[i - 1] and s >= speeds[i + 1] and s >= speeds[i - 2] and s >= speeds[i + 2]:
			if hits.is_empty() or i * dt - hits[-1] > 0.35:
				hits.append(snappedf(i * dt, 0.01))
	var first: float = hits[0] if hits.size() else a.length * 0.5
	var last: float = hits[-1] if hits.size() else first
	# wind-up start: walk back from first hit until the limb is nearly still
	var si := int(first / dt)
	while si > 0 and speeds[si] > peak * 0.12:
		si -= 1
	var ei := int(last / dt)
	while ei < speeds.size() - 1 and speeds[ei] > peak * 0.15:
		ei += 1
	return {"start": snappedf(max(0.0, si * dt - 0.05), 0.01), "hits": hits,
		"end": snappedf(min(a.length, ei * dt + 0.25), 0.01), "peak": snappedf(peak, 0.1), "length": a.length}

func _bone_pos(a: Animation, bone: String, t: float) -> Vector3:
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
			pos = a.position_track_interpolate(pt, t)
		g = g * Transform3D(Basis(rot), pos)
	return g.origin
