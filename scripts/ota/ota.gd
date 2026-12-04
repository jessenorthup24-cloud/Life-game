extends Node
## Over-the-air updates.
## CI publishes game.pck + version.json to the latest GitHub Release on every
## push to main. At launch this loads the newest downloaded pack before any
## game scene exists, then the boot screen checks for a newer build.

signal status(msg: String)
signal progress(ratio: float)
signal finished(updated: bool)

const REPO := "jessenorthup24-cloud/Life-game"
const MANIFEST_URL := "https://github.com/" + REPO + "/releases/latest/download/version.json"
const OTA_DIR := "user://ota"
const PCK_PATH := "user://ota/game.pck"
const STATE_PATH := "user://ota/state.json"

var build := 0          # build of the content that is running now
var apk_build := 0      # build baked into the installed APK
var last_status := ""
var _busy := false

func _enter_tree() -> void:
	apk_build = _read_build_info()
	build = apk_build
	var st := _read_state()
	var pack_build := int(st.get("build", 0))
	if pack_build > apk_build and FileAccess.file_exists(PCK_PATH):
		if ProjectSettings.load_resource_pack(PCK_PATH, true):
			build = pack_build
			_set_status("Running update build %d" % build)
		else:
			_set_status("Saved update was unreadable; using built-in build %d" % apk_build)
	else:
		_set_status("Build %d" % build)

func _read_build_info() -> int:
	var f := FileAccess.open("res://build_info.json", FileAccess.READ)
	if f == null:
		return 0
	var d = JSON.parse_string(f.get_as_text())
	return int(d.get("build", 0)) if d is Dictionary else 0

func _read_state() -> Dictionary:
	var f := FileAccess.open(STATE_PATH, FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}

func _set_status(msg: String) -> void:
	last_status = msg
	print("[OTA] ", msg)
	status.emit(msg)

func check_now() -> void:
	if _busy:
		return
	_busy = true
	_set_status("Checking for updates...")
	var manifest = await _get_json(MANIFEST_URL + "?t=%d" % Time.get_unix_time_from_system())
	if not (manifest is Dictionary):
		_busy = false
		_set_status("Offline or no release yet (build %d)" % build)
		finished.emit(false)
		return
	var remote := int(manifest.get("build", 0))
	if int(manifest.get("min_apk", 0)) > apk_build:
		_busy = false
		_set_status("Build %d needs a new APK install from GitHub Releases" % remote)
		finished.emit(false)
		return
	if remote <= build:
		_busy = false
		_set_status("Up to date (build %d)" % build)
		finished.emit(false)
		return
	_set_status("Downloading build %d..." % remote)
	var ok := await _download(String(manifest.get("pck_url", "https://github.com/%s/releases/download/v%d/game.pck" % [REPO, remote])),
		String(manifest.get("sha256", "")))
	_busy = false
	if not ok:
		_set_status("Download failed; staying on build %d" % build)
		finished.emit(false)
		return
	var f := FileAccess.open(STATE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"build": remote}))
	f.close()
	if ProjectSettings.load_resource_pack(PCK_PATH, true):
		build = remote
		_set_status("Updated to build %d" % remote)
		finished.emit(true)
	else:
		_set_status("Update saved; it applies on next launch")
		finished.emit(false)

func _get_json(url: String):
	var req := HTTPRequest.new()
	req.max_redirects = 10
	req.timeout = 8.0
	add_child(req)
	if req.request(url) != OK:
		req.queue_free()
		return null
	var r = await req.request_completed
	req.queue_free()
	if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] != 200:
		return null
	return JSON.parse_string((r[3] as PackedByteArray).get_string_from_utf8())

func _download(url: String, sha: String) -> bool:
	DirAccess.make_dir_recursive_absolute(OTA_DIR)
	var tmp := OTA_DIR + "/download.tmp"
	var req := HTTPRequest.new()
	req.max_redirects = 10
	req.timeout = 300.0
	req.download_file = tmp
	req.download_chunk_size = 262144
	add_child(req)
	if req.request(url) != OK:
		req.queue_free()
		return false
	var done := [false, null]
	req.request_completed.connect(func(a, b, c, d): done[0] = true; done[1] = [a, b])
	while not done[0]:
		var total := req.get_body_size()
		if total > 0:
			progress.emit(float(req.get_downloaded_bytes()) / float(total))
		await get_tree().process_frame
	req.queue_free()
	if done[1][0] != HTTPRequest.RESULT_SUCCESS or done[1][1] != 200:
		return false
	if sha != "" and FileAccess.get_sha256(tmp) != sha:
		DirAccess.remove_absolute(tmp)
		return false
	if FileAccess.file_exists(PCK_PATH):
		DirAccess.remove_absolute(PCK_PATH)
	return DirAccess.rename_absolute(tmp, PCK_PATH) == OK
