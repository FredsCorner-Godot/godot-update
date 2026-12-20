"""Create deterministic plug-in and source archives from explicit lists."""
from configparser import ConfigParser
from hashlib import sha256
from pathlib import Path
import subprocess
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "dist"
ADDON = "addons/godot_update/"
config = ConfigParser()
config.read(ROOT / ADDON / "plugin.cfg", encoding="utf-8-sig")
version = config["plugin"]["version"].strip('"')
plugin = [ADDON + name for name in ("plugin.cfg", "plugin.gd", "catalog.gd", "install.ps1", "icon.svg", "LICENSE")]
sources = plugin + [
    "launcher/Launcher.cs", "launcher/Checks.cs", "launcher/build.ps1", "launcher/Godot.cmd",
    "launcher/README.md", "launcher/.gdignore",
    "LICENSE", "docs/demo.gif", "tests/live.gd", ".github/workflows/live.yml", "docs/v0.2.0.md", "docs/v0.3.0.md",
    "README.md", ".gitignore", ".gitattributes", ".editorconfig", "project.godot", "icon.svg",
    "docs/panel.png", "docs/card.png", "docs/audit.png", "docs/confirm.png",
    "tools/package.py", "tools/.gdignore", "tests/catalog_test.gd", "tests/installer_test.py",
    "tests/integration.py", ".github/workflows/package.yml",
]


def build(name, files, flat=False):
    output = OUT / f"{name}-{version}.zip"
    with ZipFile(output, "w") as archive:
        for path in sorted(files):
            item = ZipInfo(Path(path).name if flat else path)
            item.external_attr = 0o100644 << 16
            archive.writestr(item, (ROOT / path).read_bytes(), compress_type=ZIP_DEFLATED)
    with ZipFile(output) as archive:
        assert archive.testzip() is None
        assert sorted(archive.namelist()) == sorted(Path(f).name if flat else f for f in files)
    digest = sha256(output.read_bytes()).hexdigest()
    print(output.name, digest)
    return digest + "  " + output.name + "\n"


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    (OUT / ".gdignore").touch()
    subprocess.run(["powershell.exe", "-NoProfile", "-ExecutionPolicy", "RemoteSigned",
                    "-File", str(ROOT / "launcher/build.ps1")], check=True)
    checksums = build("GodotUpdate", plugin) + build("GodotUpdate-source", sources)
    checksums += build("GodotUpdate-Launcher", ["dist/GodotUpdate.exe", "launcher/Godot.cmd",
                                                "launcher/README.md", "LICENSE"], flat=True)
    (OUT / "SHA256SUMS.txt").write_text(checksums, encoding="ascii")
