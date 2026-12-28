"""Create portable Windows and editable source ZIPs. Server identities have their own release path."""

import argparse
import hashlib
from pathlib import Path
import shutil
import subprocess
import sys
from zipfile import ZIP_DEFLATED, ZipFile

from content import CLIENT

ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / "Game"
WIN = ROOT / "Win"
NAME = "再来一首"
PROGRAM = NAME + "！.exe"
RUNTIME = "data_Encore_windows_x86_64"
CLIENT_TABLES = (*(name + ".json" for name in CLIENT), "online.json", "tour.crt")
PRIVATE = {".key", ".pem", ".pfx", ".p12", ".dat", ".gz", ".bak", ".tmp"}


def common():
    yield ROOT / "开始前.txt", Path("开始前.txt")
    for path in sorted((ROOT / "Legal").glob("*.txt")):
        yield path, path.relative_to(ROOT)


def verify_host(path):
    if sys.platform != "win32":
        return
    version = subprocess.check_output(
        [path.resolve(), "--version"], text=True, timeout=15, creationflags=subprocess.CREATE_NO_WINDOW
    ).strip()
    if not version.startswith("4.8.") or ".mono." not in version:
        raise ValueError(f"Expected Godot 4.8 .NET, found {version!r} in {path}. Check the export template.")


def windows():
    yield WIN / PROGRAM, Path(PROGRAM)
    runtime = WIN / RUNTIME
    for required in (
        "Encore.dll",
        "Encore.Rules.dll",
        "Encore.runtimeconfig.json",
        "GodotSharp.dll",
        "coreclr.dll",
    ):
        if not (runtime / required).is_file():
            raise FileNotFoundError(runtime / required)
    for path in sorted(runtime.rglob("*")):
        if path.is_file() and path.suffix != ".pdb":
            if path.name == "EncoreServer.dll" or path.name == "GodotSharpEditor.dll":
                raise ValueError(f"Unexpected assembly: {path}")
            yield path, path.relative_to(WIN)
    for name in CLIENT_TABLES:
        yield GAME / "data" / name, Path("data") / name
    yield from common()


def source():
    yield from common()
    for name in [
        "Directory.Build.props",
        "改牌.md",
        "README.md",
        "试玩复盘.html",
        ".gitattributes",
        ".gitignore",
    ]:
        yield ROOT / name, Path(name)
    for directory in ["Game", "Tools", "Art", "Report", "Server", "Rules", "Tests"]:
        for path in sorted((ROOT / directory).rglob("*")):
            target = path.relative_to(ROOT)
            if not path.is_file() or set(target.parts) & {
                ".godot",
                "__pycache__",
                "bin",
                "obj",
                "node_modules",
            }:
                continue
            if (
                path.name == "sound.py"
                or path.name.startswith("pilot.")
                or path.suffix in {".pyc", ".tmp", ".bak"}
            ):
                continue
            yield path, target


def protect(path, rel):
    if not path.is_file() or path.is_symlink() or not path.resolve().is_relative_to(ROOT):
        raise ValueError(f"Missing or invalid input {rel}")
    if rel.suffix.lower() in PRIVATE or "Private" in rel.parts or "session.json" in rel.parts:
        raise ValueError(f"Private material is not publishable: {rel}")
    if path.stat().st_size <= 3_000_000:
        raw = path.read_bytes()
        if b"-----BEGIN " in raw and b"PRIVATE KEY-----" in raw and rel.suffix != ".py":
            raise ValueError(f"Private key in {rel}")


def pack(label, entries):
    dest = ROOT / f"{NAME}-{label}.zip"
    with ZipFile(dest, "w", compression=ZIP_DEFLATED, compresslevel=6) as z:
        for src, target in entries:
            protect(src, target)
            z.write(src, NAME + "/" + target.as_posix())
    with ZipFile(dest) as z:
        damaged = z.testzip()
        if damaged is not None or len(z.namelist()) != len(set(z.namelist())):
            raise ValueError(f"Broken ZIP {damaged}")
        if label == "Windows":
            assert len(z.namelist()) == len(list(windows()))
            assert all("/server/" not in p.lower() and "/test/" not in p.lower() for p in z.namelist())
        print(dest.name, len(z.namelist()), "files", dest.stat().st_size, "bytes")
    with dest.open("rb") as stream:
        print(hashlib.file_digest(stream, "sha256").hexdigest())


def stage(folder, refresh=False):
    verify_host(WIN / PROGRAM)
    for src, target in windows():
        protect(src, target)
        dest = folder / target
        if src.resolve() == dest.resolve():
            continue
        dest.parent.mkdir(parents=True, exist_ok=True)
        if not refresh and target.parts[0] == "data" and dest.exists():
            if dest.read_bytes() != src.read_bytes():
                print("Preserved existing configuration", dest)
            continue
        shutil.copyfile(src, dest)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("target", choices=["source", "windows", "all", "stage"], default="all", nargs="?")
    parser.add_argument(
        "--refresh-data", action="store_true", help="Refresh the local Win/data tables to match the build"
    )
    options = parser.parse_args()
    if options.target in ("all", "windows", "stage"):
        stage(WIN, options.refresh_data)
    if options.target in ("all", "windows"):
        pack("Windows", windows())
    if options.target in ("all", "source"):
        pack("Godot源码", source())
