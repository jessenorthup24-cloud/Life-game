class_name AnimDB
## Shared animation libraries baked by tools/bake_anims.gd.
## Every character in the project uses the same Mixamo skeleton, so one
## set of libraries drives everyone.

const LIBS := ["locomotion", "action_adventure", "male_injured", "pistol",
	"rifle_8_way", "pro_melee_axe", "scary_zombie", "misc"]

static var _libs := {}
static var _melee_info := {}

static func lib(name: String) -> AnimationLibrary:
	if not _libs.has(name):
		_libs[name] = load("res://assets/anims/%s.res" % name)
	return _libs[name]

static func add_all_to(mixer: AnimationMixer) -> void:
	for l in LIBS:
		if not mixer.has_animation_library(l):
			mixer.add_animation_library(l, lib(l))

static func get_anim(full: String) -> Animation:
	var parts := full.split("/")
	return lib(parts[0]).get_animation(parts[1])

static func speed_of(full: String) -> float:
	return float(get_anim(full).get_meta("speed", 0.0))

static func all_names() -> PackedStringArray:
	var out := PackedStringArray()
	for l in LIBS:
		for a in lib(l).get_animation_list():
			out.append(l + "/" + a)
	return out

## Timing of melee swings (wind-up, impact, recovery), measured from the
## right hand's speed by tools/bake_anims.gd.
static func melee_info(full: String) -> Dictionary:
	if _melee_info.is_empty():
		var f := FileAccess.open("res://assets/anims/melee_timing.json", FileAccess.READ)
		if f:
			_melee_info = JSON.parse_string(f.get_as_text())
	return _melee_info.get(full, {})
