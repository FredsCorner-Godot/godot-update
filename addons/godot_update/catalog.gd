@tool
extends RefCounted

const RELEASES := "https://github.com/godotengine/godot-builds/releases/"


enum Scope { ALL, SAME_MAJOR, SAME_MINOR }


static func select_release(releases: Array, current: Dictionary, mono: bool, scope := Scope.ALL) -> Dictionary:
	var tag_pattern := RegEx.create_from_string(r"^([1-9][0-9]{0,5})\.(0|[1-9][0-9]{0,5})(?:\.(0|[1-9][0-9]{0,5}))?-stable\z")
	var hash_pattern := RegEx.create_from_string(r"^sha256:([a-fA-F0-9]{64})\z")
	var installed := Vector3i(int(current.major), int(current.minor), int(current.patch))
	var best := installed
	var result := {}
	var suffix := "_mono_win64.zip" if mono else "_win64.exe.zip"
	for release in releases:
		if not release is Dictionary or release.get("draft", false) or release.get("prerelease", false):
			continue
		var tag := str(release.get("tag_name", ""))
		var parts := tag_pattern.search(tag)
		if not parts or not release.get("assets") is Array:
			continue
		var number := Vector3i(parts.get_string(1).to_int(), parts.get_string(2).to_int(), parts.get_string(3).to_int())
		if scope >= Scope.SAME_MAJOR and number.x != installed.x:
			continue
		if scope == Scope.SAME_MINOR and number.y != installed.y:
			continue
		if number < best:
			continue
		if number == best and (not result.is_empty() or current.get("status", "stable") == "stable"):
			continue
		var filename := "Godot_v" + tag + suffix
		var url := RELEASES + "download/" + tag + "/" + filename
		for asset in release.assets:
			if not asset is Dictionary or asset.get("name") != filename:
				continue
			if asset.get("browser_download_url") != url or asset.get("state", "uploaded") != "uploaded":
				continue
			var size: Variant = asset.get("size")
			if not (size is int or size is float) or size <= 0 or size > 2147483647 or int(size) != size:
				continue
			var digest := hash_pattern.search(str(asset.get("digest", "")))
			var kind := "patch"
			if number.x != installed.x:
				kind = "major"
			elif number.y != installed.y:
				kind = "minor"
			result = {
				"version": tag,
				"url": url,
				"sha256": digest.get_string(1).to_lower() if digest else "",
				"kind": kind,
				"notes": RELEASES + "tag/" + tag,
				"size": int(size),
			}
			best = number
			break
	return result
