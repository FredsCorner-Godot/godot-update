"""Create deterministic plug-in and source archives from explicit lists."""
from configparser import ConfigParser
from hashlib import sha256
from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "dist"
ADDON = "addons/godot_update/"
config = ConfigParser()
config.read(ROOT / ADDON / "plugin.cfg", encoding="utf-8-sig")
version = config["plugin"]["version"].strip('"')
plugin = [ADDON + name for name in ("plugin.cfg", "plugin.gd", "catalog.gd", "install.ps1", "icon.svg", "LICENSE")]
sources = plugin + [
    "LICENSE", "docs/demo.gif", "tests/live.gd", ".github/workflows/live.yml", "docs/v0.2.0.md",
    "README.md", ".gitignore", ".gitattributes", ".editorconfig", "project.godot", "icon.svg",
    "docs/panel.png", "docs/card.png", "docs/audit.png", "docs/confirm.png",
    "tools/package.py", "tools/.gdignore", "tests/catalog_test.gd", "tests/installer_test.py",
    "tests/integration.py", ".github/workflows/package.yml",
]


def build(name, files):
    output = OUT / f"{name}-{version}.zip"
    with ZipFile(output, "w") as archive:
        for path in sorted(files):
            item = ZipInfo(path)
            item.external_attr = 0o100644 << 16
            archive.writestr(item, (ROOT / path).read_bytes(), compress_type=ZIP_DEFLATED)
    with ZipFile(output) as archive:
        assert archive.testzip() is None
        assert sorted(archive.namelist()) == sorted(files)
    digest = sha256(output.read_bytes()).hexdigest()
    print(output.name, digest)
    return digest + "  " + output.name + "\n"


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    (OUT / ".gdignore").touch()
    checksums = build("GodotUpdate", plugin) + build("GodotUpdate-source", sources)
    (OUT / "SHA256SUMS.txt").write_text(checksums, encoding="ascii")
