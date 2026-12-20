"""Windows-only 4.7 -> 4.8 test, using a local standard editor ZIP and no external network."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

ROOT = Path(__file__).resolve().parents[1]
NAME = "Godot_v4.8-stable_win64.exe.zip"
DIGEST = "a7e86c1dcbf8a1846f5f26c3d35a2bdd222459b5fc74c52f13f4422941e38001"
PUBLIC = "https://github.com/godotengine/godot-builds/releases/download/4.8-stable/" + NAME

DRIVER = '''
func _fixture():
	await get_tree().create_timer(3).timeout
	if Engine.get_version_info().minor == 8:
		FileAccess.open("res://success.txt", FileAccess.WRITE).store_string(OS.get_executable_path())
		await get_tree().create_timer(4).timeout
		get_tree().quit()
		return
	assert(toolbar.text == ("Mises à jour" if french else "Updates"))
	assert(toolbar.icon != null)
	print("LANG ", french)
	_check(true)
	while state == State.CHECK:
		await get_tree().process_frame
	assert(state == State.AVAILABLE and toast.visible and release.kind == "minor")
	_defer(3600)
	assert(not toast.visible and int(_setting("next", 0)) > _now() + 3500)
	_defer(604800)
	assert(int(_setting("next", 0)) > _now() + 604700)
	_defer(-1)
	assert(_setting("ignore", "") == "4.8-stable")
	release.url = "SERVER/archive"
	var correct: String = release.sha256
	release.sha256 = "0".repeat(64)
	_act()
	while state in [State.DOWNLOAD, State.VERIFY]:
		await get_tree().process_frame
	assert(state == State.AVAILABLE and not FileAccess.file_exists(archive))
	assert(message.text.contains("Empreinte incorrecte" if french else "Checksum mismatch"))
	release.sha256 = correct
	_act()
	_act()
	assert(state == State.AVAILABLE and not FileAccess.file_exists(archive))
	await get_tree().create_timer(0.5).timeout
	_accept_toast()
	while state in [State.DOWNLOAD, State.VERIFY]:
		await get_tree().process_frame
	assert(state == State.READY)
	_act()
	assert(confirm.get_ok_button().disabled)
	_install()
	assert(state == State.READY)
	backup.button_pressed = true
	confirm.hide()
	_install()
	assert(state == State.INSTALL)
	print("FIXTURE PASSED")
'''

def run(editor, archive, base):
    assert hashlib.sha256(archive.read_bytes()).hexdigest() == DIGEST, "wrong local ZIP"
    project = base / "Projet démo"
    project.mkdir()
    source = ROOT / "addons" / "godot_update"
    target = project / "addons" / "godot_update"
    shutil.copytree(source, target)
    (project / "project.godot").write_text(
        'config_version=5\n[application]\nconfig/name="Update test"\n'
        '[editor_plugins]\nenabled=PackedStringArray("res://addons/godot_update/plugin.cfg")\n'
        '[rendering]\nrenderer/rendering_method="gl_compatibility"\n', encoding="utf-8")
    payload = json.dumps([{"tag_name": "4.8-stable", "assets": [{
        "name": NAME, "browser_download_url": PUBLIC, "size": archive.stat().st_size,
        "digest": "sha256:" + DIGEST, "state": "uploaded"}]}]).encode()

    class Handler(BaseHTTPRequestHandler):
        def do_GET(self):
            if self.path == "/archive":
                self.send_response(302)
                self.send_header("Location", origin + "/file")
                self.end_headers()
                return
            data = payload if self.path == "/catalog" else archive.read_bytes()
            self.send_response(200)
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            try:
                self.wfile.write(data)
            except ConnectionError:
                pass  # Deliberate cancellation.

    server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    origin = "http://127.0.0.1:" + str(server.server_port)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    script = target / "plugin.gd"
    code = script.read_text(encoding="utf-8")
    code = code.replace('return settings.get_setting("network/connection/network_mode") == 1', 'return true')
    code = code.replace('call_deferred("_check", true)', 'call_deferred("_fixture")')
    code = code.replace('elif _setting("auto", true) and _now() >= int(_setting("next", 0)):', 'else:')
    code = code.replace('request.request(API,', 'request.request("' + origin + '/catalog",')
    code = code.replace('settings.get_setting("interface/editor/editor_language")', repr(args.language))
    script.write_text(code + DRIVER.replace("SERVER", origin), encoding="utf-8")
    env = dict(os.environ, APPDATA=str(base), LOCALAPPDATA=str(base))
    try:
        log = base / "editor.log"
        with log.open("wb") as stream:
            result = subprocess.run([editor, "--editor", "--path", project], cwd=project, env=env,
                                    stdout=stream, stderr=subprocess.STDOUT, timeout=100)
        output = log.read_text(encoding="utf-8", errors="replace")
        print(output[-1500:])
        assert result.returncode == 0 and "FIXTURE PASSED" in output and "SCRIPT ERROR" not in output
        success = project / "success.txt"
        for _ in range(60):
            if success.exists() and success.stat().st_size:
                break
            time.sleep(1)
        for path in base.rglob("*.zip*.log"):
            print(path.read_text(encoding="utf-8"))
        assert success.exists() and Path(success.read_text()).is_relative_to(base / "GodotUpdate")
        time.sleep(7)
        print("PASS 4.7 -> 4.8, original project reopened")
    finally:
        server.shutdown()
        server.server_close()


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("editor_47", type=Path)
    parser.add_argument("zip_48", type=Path)
    parser.add_argument("--language", choices=["fr", "en"], default="en")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix="GodotUpdateQA-", ignore_cleanup_errors=True) as temp:
        run(args.editor_47.resolve(), args.zip_48.resolve(), Path(temp))
