extends Node
# GitHub-dakı son release-i yoxlayır və yalnız kiçik pck faylını yükləyir. boot.gd onu növbəti açılışda qoşur.

signal available(version: String)
signal status(text: String)

const Version := preload("res://scripts/version.gd")
const LATEST := "https://api.github.com/repos/natig777/ressam-oyunu/releases/latest"
const ASSET := "ressam-oyunu.pck"

var _version := ""
var _asset := {}
var _busy := false


func check() -> void:
	var http := HTTPRequest.new()
	http.timeout = 15
	add_child(http)
	if http.request(LATEST) != OK:
		http.queue_free()
		status.emit("Güncəlləmə yoxlanmadı.")
		return
	var r: Array = await http.request_completed
	http.queue_free()
	var data = JSON.parse_string(r[3].get_string_from_utf8()) if r[1] == 200 else null
	if not data is Dictionary:
		status.emit("Güncəlləmə yoxlanmadı (kod %d)." % r[1])
		get_tree().create_timer(120).timeout.connect(check)
		return
	var v := str(data.get("tag_name", "")).trim_prefix("v")
	for a in data.get("assets", []):
		if a.name == ASSET and v.is_valid_filename() and Version.newer(v, Version.current()):
			_version = v
			_asset = a
			available.emit(v)
			return
	status.emit("Ən son versiyadasan.")


func install() -> void:
	if _busy or _asset.is_empty():
		return
	if OS.has_feature("editor"):
		status.emit("Redaktorda güncəlləmə işləmir, git pull et.")
		return
	_busy = true
	var tmp := "user://update.tmp"
	var http := HTTPRequest.new()
	http.download_file = tmp
	add_child(http)
	status.emit("Yüklənir...")
	var ok := http.request(_asset.browser_download_url) == OK
	if ok:
		var r: Array = await http.request_completed
		ok = r[0] == HTTPRequest.RESULT_SUCCESS and r[1] == 200
	http.queue_free()
	_busy = false
	# GitHub hər fayl üçün "sha256:..." verir. Yarımçıq və ya dəyişdirilmiş fayl quraşdırılmır.
	if not ok or "sha256:" + FileAccess.get_sha256(tmp) != str(_asset.get("digest", "")):
		DirAccess.remove_absolute(tmp)
		status.emit("Yükləmə alınmadı, yenidən cəhd et.")
		return
	if DirAccess.rename_absolute(tmp, "user://ressam-%s.pck" % _version) != OK:
		status.emit("Fayl yazılmadı, yenidən cəhd et.")
		return
	OS.create_process(OS.get_executable_path(), [])
	get_tree().quit()
