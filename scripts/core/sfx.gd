class_name Sfx
## Procedurally synthesised sound effects (no audio assets in the packs).
## Every sound is generated once into an AudioStreamWAV and cached.

const RATE := 22050
static var _cache := {}
static var _rng := RandomNumberGenerator.new()

static func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w

## Gunshot: sharp crack + low body thump + noisy tail.
static func gunshot(pitch := 1.0, body := 0.7, length := 0.45) -> AudioStreamWAV:
	var key := "gun%.2f_%.2f_%.2f" % [pitch, body, length]
	if _cache.has(key):
		return _cache[key]
	_rng.seed = hash(key)
	var n := int(RATE * length)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := _rng.randf_range(-1, 1)
		lp += (noise - lp) * clampf(0.55 * pitch, 0.05, 0.95)
		lp2 += (noise - lp2) * 0.05
		var crack := noise * exp(-t * 90.0 * pitch) * 1.2
		var thump := sin(TAU * (75.0 * pitch) * t * (1.0 - t * 2.0)) * exp(-t * 18.0) * body * 1.4
		var tail := (lp * 0.7 + lp2 * 1.5) * exp(-t * (7.0 / length)) * 0.6
		s[i] = tanh((crack + thump + tail) * 1.6)
	_cache[key] = _wav(s)
	return _cache[key]

static func whoosh(pitch := 1.0) -> AudioStreamWAV:
	var key := "whoosh%.2f" % pitch
	if _cache.has(key):
		return _cache[key]
	var n := int(RATE * 0.32)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / n
		var env := sin(PI * pow(t, 0.7))
		lp += (_rng.randf_range(-1, 1) - lp) * (0.08 + 0.25 * env * pitch)
		s[i] = lp * env * 1.8
	_cache[key] = _wav(s)
	return _cache[key]

## Impact: kind = "flesh", "wood", "metal", "concrete"
static func impact(kind: String) -> AudioStreamWAV:
	var key := "imp_" + kind
	if _cache.has(key):
		return _cache[key]
	var n := int(RATE * 0.35)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	var f: float = {"flesh": 90.0, "wood": 220.0, "metal": 1300.0, "concrete": 160.0}.get(kind, 150.0)
	var decay: float = {"flesh": 26.0, "wood": 30.0, "metal": 9.0, "concrete": 40.0}.get(kind, 30.0)
	var nmix: float = {"flesh": 0.9, "wood": 0.5, "metal": 0.25, "concrete": 0.8}.get(kind, 0.5)
	for i in n:
		var t := float(i) / RATE
		lp += (_rng.randf_range(-1, 1) - lp) * (0.15 if kind == "flesh" else 0.5)
		var tone := sin(TAU * f * t) + (0.5 * sin(TAU * f * 2.71 * t) if kind == "metal" else 0.0)
		s[i] = tanh((lp * nmix + tone * (1.0 - nmix)) * exp(-t * decay) * 2.0)
	_cache[key] = _wav(s)
	return _cache[key]

static func click(pitch := 1.0) -> AudioStreamWAV:
	var key := "click%.2f" % pitch
	if _cache.has(key):
		return _cache[key]
	var n := int(RATE * 0.08)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		s[i] = (sin(TAU * 2400.0 * pitch * t) * 0.6 + _rng.randf_range(-1, 1) * 0.4) * exp(-t * 80.0)
	_cache[key] = _wav(s)
	return _cache[key]

static func footstep() -> AudioStreamWAV:
	if _cache.has("step"):
		return _cache["step"]
	var n := int(RATE * 0.12)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += (_rng.randf_range(-1, 1) - lp) * 0.2
		s[i] = lp * exp(-t * 45.0) * 1.2
	_cache["step"] = _wav(s)
	return _cache["step"]

static func groan() -> AudioStreamWAV:
	if _cache.has("groan"):
		return _cache["groan"]
	var n := int(RATE * 1.1)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / n
		var f := 85.0 + 25.0 * sin(t * 7.0) - 20.0 * t
		ph += TAU * f / RATE
		lp += (_rng.randf_range(-1, 1) - lp) * 0.1
		var saw := fmod(ph / TAU, 1.0) * 2.0 - 1.0
		s[i] = tanh((saw * 0.6 + lp * 0.8) * sin(PI * t) * 1.5) * 0.7
	_cache["groan"] = _wav(s)
	return _cache["groan"]

## Plays a sound at a world position (or 2D if pos is null).
static func play(parent: Node, stream: AudioStream, pos = null, volume_db := 0.0, pitch_var := 0.06) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var p: Node
	if pos == null:
		var a := AudioStreamPlayer.new()
		a.stream = stream
		a.volume_db = volume_db
		a.pitch_scale = 1.0 + _rng.randf_range(-pitch_var, pitch_var)
		p = a
		parent.get_tree().current_scene.add_child(a)
		a.play()
		a.finished.connect(a.queue_free)
	else:
		var a3 := AudioStreamPlayer3D.new()
		a3.stream = stream
		a3.volume_db = volume_db
		a3.unit_size = 6.0
		a3.max_distance = 120.0
		a3.pitch_scale = 1.0 + _rng.randf_range(-pitch_var, pitch_var)
		parent.get_tree().current_scene.add_child(a3)
		a3.global_position = pos
		a3.play()
		a3.finished.connect(a3.queue_free)
