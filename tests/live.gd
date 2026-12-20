extends SceneTree

const Catalog = preload("res://addons/godot_update/catalog.gd")
const Plugin = preload("res://addons/godot_update/plugin.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var http := HTTPRequest.new()
	root.add_child(http)
	http.timeout = 180
	http.use_threads = true
	var headers := ["User-Agent: Godot-Update", "Accept: application/vnd.github+json"]
	if http.request(Plugin.API, headers) != OK:
		return quit(1)
	var response: Array = await http.request_completed
	print("GitHub catalog HTTP ", response[1])
	if response[0] != OK or response[1] != 200:
		return quit(1)
	var data = JSON.parse_string(response[3].get_string_from_utf8())
	if not data is Array:
		return quit(1)
	var release := Catalog.select_release(data, {"major":4, "minor":7, "patch":0}, false)
	if release.is_empty() or release.sha256 == "":
		return quit(1)
	print(release.url)
	var path := OS.get_cache_dir().path_join("godot-update-live-%d.zip" % Time.get_ticks_usec())
	http.download_file = path
	if http.request(release.url, ["User-Agent: Godot-Update"]) != OK:
		return quit(1)
	response = await http.request_completed
	var ok: bool = response[0] == OK and response[1] == 200 and FileAccess.file_exists(path)
	if ok:
		var file := FileAccess.open(path, FileAccess.READ)
		ok = file.get_length() == release.size
		file.close()
		ok = ok and FileAccess.get_sha256(path) == release.sha256
	print("Download HTTP ", response[1], " size and SHA-256 verified: ", ok)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	quit(0 if ok else 1)

