class_name WeaponData
## Weapon definitions for the testing ground.
## Gun meshes point their barrel along +X with +Y up. Melee meshes run the
## handle along +Y with the head at the top.

const ORDER := ["unarmed", "pistol", "rifle", "shotgun", "sniper", "axe", "crowbar", "bat", "knife"]

const W := {
	"unarmed": {
		"kind": "melee", "stance": "unarmed", "label": "Fists",
		"attacks": [
			{"anim": "pro_melee_axe/standing_melee_attack_kick_ver_2", "speed": 1.25, "damage": 20, "range": 1.5, "force": 260.0},
			{"anim": "pro_melee_axe/standing_melee_attack_kick_ver_1", "speed": 1.2, "damage": 28, "range": 1.6, "force": 380.0},
		],
	},
	"pistol": {
		"kind": "gun", "stance": "pistol", "label": "Revolver", "scale": 0.55, "mesh": "pistol_001",
		"aim_anim": "pistol/pistol_idle", "grip": Vector3(0.02, -0.07, 0.0), "muzzle": Vector3(0.5, 0.05, 0.0),
		"damage": 45, "rpm": 240, "auto": false, "mag": 6, "reload": 1.8, "spread": 0.6, "pellets": 1,
		"recoil": 3.6, "kick": 0.09, "force": 9.0, "range": 120.0, "zoom": 1.2,
		"reload_style": "revolver", "fore": Vector3(0.03, -0.12, 0.0), "support_ik": false,
		"sound": {"pitch": 1.0, "body": 0.7, "length": 0.45},
	},
	"rifle": {
		"kind": "gun", "stance": "rifle", "label": "Assault Rifle", "scale": 0.5, "mesh": "rifle_001",
		"aim_anim": "rifle_8_way/idle_aiming", "grip": Vector3(0.05, 0.03, 0.0), "fore": Vector3(0.74, 0.06, 0.0), "muzzle": Vector3(1.18, 0.11, 0.0),
		"damage": 30, "rpm": 640, "auto": true, "mag": 30, "reload": 2.2, "spread": 0.9, "pellets": 1,
		"recoil": 1.5, "kick": 0.05, "force": 6.0, "range": 200.0, "zoom": 1.35,
		"reload_style": "mag",
		"sound": {"pitch": 1.25, "body": 0.55, "length": 0.32},
	},
	"shotgun": {
		"kind": "gun", "stance": "rifle", "label": "Pump Shotgun", "scale": 0.58, "mesh": "shotgun_001",
		"aim_anim": "rifle_8_way/idle_aiming", "grip": Vector3(0.08, 0.04, 0.0), "fore": Vector3(0.62, 0.05, 0.0), "muzzle": Vector3(1.27, 0.12, 0.0),
		"damage": 16, "rpm": 70, "auto": false, "mag": 6, "reload": 2.8, "spread": 4.5, "pellets": 9,
		"recoil": 7.0, "kick": 0.16, "force": 5.0, "range": 60.0, "zoom": 1.2,
		"reload_style": "shell", "per_shell": 0.5, "cycle": "pump", "cycle_time": 0.45,
		"sound": {"pitch": 0.7, "body": 1.0, "length": 0.7},
	},
	"sniper": {
		"kind": "gun", "stance": "rifle", "label": "Sniper Rifle", "scale": 0.64, "mesh": "sniper_rifle_001",
		"aim_anim": "rifle_8_way/idle_aiming", "grip": Vector3(0.06, 0.05, 0.0), "fore": Vector3(0.5, 0.06, 0.0), "muzzle": Vector3(1.27, 0.06, 0.0),
		"damage": 160, "rpm": 45, "auto": false, "mag": 5, "reload": 3.0, "spread": 0.05, "pellets": 1,
		"recoil": 9.0, "kick": 0.18, "force": 28.0, "range": 400.0, "zoom": 3.5,
		"reload_style": "mag", "cycle": "bolt", "cycle_time": 0.9,
		"sound": {"pitch": 0.85, "body": 1.0, "length": 0.9},
	},
	"axe": {
		"kind": "melee", "stance": "melee", "label": "Fire Axe", "scale": 0.85, "mesh": "axe_001",
		"grip": Vector3(0, 0.02, 0), "arm_pose": "pro_melee_axe/standing_idle",
		"attacks": [
			{"anim": "pro_melee_axe/standing_melee_attack_horizontal", "speed": 1.35, "damage": 55, "range": 1.9, "force": 520.0},
			{"anim": "pro_melee_axe/standing_melee_attack_backhand", "speed": 1.4, "damage": 55, "range": 1.9, "force": 520.0},
			{"anim": "pro_melee_axe/standing_melee_attack_downward", "speed": 1.3, "damage": 80, "range": 1.8, "force": 700.0},
		],
		"heavy": {"anim": "pro_melee_axe/standing_melee_attack_360_high", "speed": 1.3, "damage": 110, "range": 2.1, "force": 950.0},
		"run_attack": {"anim": "pro_melee_axe/standing_melee_run_jump_attack", "speed": 1.35, "damage": 120, "range": 2.2, "force": 1000.0},
	},
	"crowbar": {
		"kind": "melee", "stance": "melee", "label": "Crowbar", "mesh": "", "grip": Vector3(0, 0.03, 0),
		"arm_pose": "pro_melee_axe/standing_idle",
		"attacks": [
			{"anim": "pro_melee_axe/standing_melee_attack_horizontal", "speed": 1.75, "damage": 32, "range": 1.7, "force": 380.0},
			{"anim": "pro_melee_axe/standing_melee_attack_backhand", "speed": 1.8, "damage": 32, "range": 1.7, "force": 380.0},
			{"anim": "pro_melee_axe/standing_melee_attack_downward", "speed": 1.7, "damage": 45, "range": 1.6, "force": 450.0},
		],
		"heavy": {"anim": "pro_melee_axe/standing_melee_attack_360_low", "speed": 1.6, "damage": 60, "range": 1.9, "force": 600.0},
		"run_attack": {"anim": "pro_melee_axe/standing_melee_run_jump_attack", "speed": 1.5, "damage": 70, "range": 2.0, "force": 700.0},
	},
	"bat": {
		"kind": "melee", "stance": "melee", "label": "Baseball Bat", "scale": 0.82, "mesh": "baseball_bat_001",
		"grip": Vector3(0, -0.18, 0), "arm_pose": "pro_melee_axe/standing_idle",
		"attacks": [
			{"anim": "pro_melee_axe/standing_melee_attack_horizontal", "speed": 1.5, "damage": 38, "range": 1.8, "force": 800.0},
			{"anim": "pro_melee_axe/standing_melee_attack_backhand", "speed": 1.5, "damage": 38, "range": 1.8, "force": 800.0},
		],
		"heavy": {"anim": "pro_melee_axe/standing_melee_attack_360_high", "speed": 1.35, "damage": 70, "range": 2.0, "force": 1300.0},
		"run_attack": {"anim": "pro_melee_axe/standing_melee_run_jump_attack", "speed": 1.4, "damage": 75, "range": 2.1, "force": 1200.0},
	},
	"knife": {
		"kind": "melee", "stance": "melee", "label": "Knife", "scale": 0.6, "mesh": "knife_001",
		"grip": Vector3(0, -0.04, 0), "arm_pose": "pro_melee_axe/standing_idle",
		"attacks": [
			{"anim": "pro_melee_axe/standing_melee_attack_horizontal", "speed": 2.1, "damage": 30, "range": 1.4, "force": 150.0},
			{"anim": "pro_melee_axe/standing_melee_attack_backhand", "speed": 2.1, "damage": 30, "range": 1.4, "force": 150.0},
			{"anim": "pro_melee_axe/standing_melee_attack_downward", "speed": 2.0, "damage": 45, "range": 1.3, "force": 200.0},
		],
		"heavy": {"anim": "pro_melee_axe/standing_melee_combo_attack_ver_3", "speed": 1.8, "damage": 60, "range": 1.5, "force": 250.0},
		"run_attack": {"anim": "pro_melee_axe/standing_melee_run_jump_attack", "speed": 1.6, "damage": 60, "range": 1.8, "force": 300.0},
	},
}

## Procedural reloads: [time 0..1, palm position in weapon space (m from grip)].
## "F" = the support grip point. prop = [show_from, show_to] for the mag/shell in hand.
const RELOADS := {
	"mag": {"keys": [[0.0, "F"], [0.14, Vector3(0.14, -0.13, -0.03)], [0.3, Vector3(0.1, -0.3, -0.12)],
		[0.45, Vector3(-0.05, -0.42, -0.22)], [0.6, Vector3(0.1, -0.28, -0.1)], [0.72, Vector3(0.14, -0.13, -0.03)],
		[0.76, Vector3(0.14, -0.09, -0.03)], [0.88, Vector3(0.12, 0.03, 0.08)], [0.94, Vector3(0.02, 0.03, 0.08)], [1.0, "F"]],
		"prop": [0.3, 0.73], "roll": -0.45, "pitch": -0.15, "prop_size": Vector3(0.035, 0.17, 0.07)},
	"revolver": {"keys": [[0.0, "F"], [0.15, Vector3(0.05, 0.0, -0.05)], [0.3, Vector3(0.06, 0.03, -0.04)],
		[0.48, Vector3(-0.08, -0.35, -0.18)], [0.68, Vector3(0.05, -0.01, -0.06)], [0.82, Vector3(0.05, 0.0, -0.03)], [1.0, "F"]],
		"prop": [0.48, 0.72], "roll": -0.6, "pitch": 0.25, "prop_size": Vector3(0.04, 0.03, 0.04)},
	"shell": {"keys": [[0.0, Vector3(0.1, -0.07, 0.0)], [0.45, Vector3(-0.02, -0.38, -0.2)], [1.0, Vector3(0.1, -0.07, 0.0)]],
		"prop": [0.4, 0.95], "roll": -0.55, "pitch": -0.1, "prop_size": Vector3(0.022, 0.06, 0.022)},
	"pump": {"keys": [[0.0, "F"], [0.45, "F-"], [1.0, "F"]], "roll": 0.0, "pitch": 0.08},
	"bolt": {"keys": [[0.0, "F"], [0.25, Vector3(0.0, 0.035, 0.07)], [0.5, Vector3(-0.09, 0.035, 0.07)],
		[0.7, Vector3(0.0, 0.035, 0.07)], [1.0, "F"]], "roll": 0.15, "pitch": 0.05},
}

static var _tex: Texture2D

static func muzzle_local(id: String) -> Vector3:
	var d: Dictionary = W[id]
	return (d.get("muzzle", Vector3.ZERO) - d.get("grip", Vector3.ZERO)) * float(d.get("scale", 1.0))

static func make_mesh(id: String) -> Node3D:
	var d: Dictionary = W[id]
	var root := Node3D.new()
	root.name = "W_" + id
	if id == "crowbar":
		root.add_child(_crowbar())
		return root
	var mesh_name: String = d.get("mesh", "")
	if mesh_name == "":
		return root
	var inst: Node3D = load("res://assets/weapons/%s.fbx" % mesh_name).instantiate()
	if _tex == null:
		_tex = load("res://assets/weapons/Texture_1.png")
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _tex
	mat.roughness = 0.55
	mat.metallic = 0.35
	for m: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
		m.material_override = mat
	# shift so the grip sits at the origin of the weapon node
	var sc: float = d.get("scale", 1.0)
	inst.scale = Vector3.ONE * sc
	inst.position = -d.get("grip", Vector3.ZERO) * sc
	root.add_child(inst)
	return root

static func _crowbar() -> Node3D:
	# a crowbar built from three bent steel segments (no crowbar mesh in the packs)
	var n := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.08, 0.06)
	mat.metallic = 0.85
	mat.roughness = 0.35
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.6, 0.6, 0.62)
	steel.metallic = 0.95
	steel.roughness = 0.25
	var segs := [
		[Vector3(0, 0.33, 0), Vector3.ZERO, 0.78, mat],
		[Vector3(0, 0.75, 0.035), Vector3(deg_to_rad(-25), 0, 0), 0.12, mat],
		[Vector3(0, 0.8, 0.11), Vector3(deg_to_rad(-120), 0, 0), 0.12, steel],
		[Vector3(0, -0.07, -0.025), Vector3(deg_to_rad(20), 0, 0), 0.08, steel],
	]
	for s in segs:
		var mi := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.016
		c.bottom_radius = 0.016
		c.height = s[2]
		c.radial_segments = 8
		mi.mesh = c
		mi.material_override = s[3]
		mi.position = s[0]
		mi.rotation = s[1]
		n.add_child(mi)
	return n
