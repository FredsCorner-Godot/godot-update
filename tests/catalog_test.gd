extends SceneTree

const Catalog = preload("res://addons/godot_update/catalog.gd")
const CURRENT := {"major": 4, "minor": 8, "patch": 0, "status": "stable"}
var failures := 0


func _initialize() -> void:
	var patch := release("4.8.1-stable")
	var minor := release("4.10-stable")
	var major := release("5.0-stable")
	var mono := release("4.9-stable", true)
	check(Catalog.select_release([major, minor, patch], CURRENT, false).kind == "major", "major")
	check(Catalog.select_release([major, minor, patch], CURRENT, false, Catalog.Scope.SAME_MAJOR).kind == "minor", "same major")
	check(Catalog.select_release([major, minor, patch], CURRENT, false, Catalog.Scope.SAME_MINOR).kind == "patch", "same minor")
	check(Catalog.select_release([major, minor], CURRENT, false, Catalog.Scope.SAME_MINOR).is_empty(), "no patch")
	for size in [-1, 0, "20", 33.25, 2147483648]:
		var broken := release("4.8.2-stable")
		broken.assets[0].size = size
		check(Catalog.select_release([broken], CURRENT, false).is_empty(), "invalid archive size")
	var update := Catalog.select_release([minor, release("4.9-stable"), mono], CURRENT, false)
	check(update.kind == "minor" and update.version == "4.10-stable", "numeric ordering")
	check(update.sha256 == "a".repeat(64) and update.size == 123, "digest and JSON number")
	check(Catalog.select_release([patch, mono], CURRENT, false).kind == "patch", "patch")
	check(Catalog.select_release([major, mono], CURRENT, true).url.ends_with("_mono_win64.zip"), ".NET")
	check(Catalog.select_release([mono], CURRENT, false).is_empty(), "wrong edition")
	var same := release("4.8-stable")
	var preview := CURRENT.duplicate()
	preview.status = "rc1"
	check(Catalog.select_release([same], preview, false).kind == "patch", "RC to stable")
	major.draft = true
	minor.prerelease = true
	var invalid := [null, {}, false, same, major, minor, release("4.7.9-stable"), release("5.1-rc1"), release("5.1-stable/..")]
	check(Catalog.select_release(invalid, CURRENT, false).is_empty(), "invalid and ineligible")
	for digest in [null, "sha256:abcd", "sha256:" + "z".repeat(64)]:
		patch.assets[0].digest = digest
		check(Catalog.select_release([patch], CURRENT, false).sha256 == "", "unverified digest")
	patch.assets[0].browser_download_url += "?redirect"
	check(Catalog.select_release([patch], CURRENT, false).is_empty(), "unexpected URL")
	print("Catalog failures: ", failures)
	quit(1 if failures else 0)


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func release(tag: String, mono := false) -> Dictionary:
	var filename := "Godot_v" + tag + ("_mono_win64.zip" if mono else "_win64.exe.zip")
	return {"tag_name": tag, "assets": [{
		"name": filename,
		"browser_download_url": "https://github.com/godotengine/godot-builds/releases/download/" + tag + "/" + filename,
		"size": 123.0,
		"digest": "sha256:" + "A".repeat(64),
	}]}
