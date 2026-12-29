"""Build the source and player archives from selected inputs. Called by check.py after regression."""

import hashlib
from pathlib import Path
import shutil
from zipfile import ZIP_DEFLATED, ZipFile

from content import files
from dedicated import ROOT, CONTENT, trust_path

DIST = ROOT / "dist"
WIN = DIST / "Windows"
NAME = "再来一首"
PROGRAM = NAME + "！.exe"
RUNTIME = "data_Encore_windows_x86_64"

# Source packs also work in a clean extraction, without a Git index.
SOURCE = (
    ".gitattributes", ".gitignore", "Directory.Build.props", "Tour.slnx", "AGENTS.md", "README.md", "改牌.md",
    "Docs/*.md", "Art/*.json", "Art/*.md", "Art/*.png", "Art/preview/*.webp",
    "Tools/*.py", "Tools/*.cjs", "Tools/package*.json",
    "Server/*.md", "Server/*.service", "Server/*.sh", "Server/server.json",
    "Game/.gitignore", "Game/Encore.sln", "Game/export_presets.cfg", "Game/project.godot",
    "Game/icon.svg", "Game/icon.svg.import", "Game/shell/*.tscn", "Game/ui/type/*.tres",
    "Game/assets/art/*.webp", "Game/assets/fonts/*.ttf", "Game/assets/sound/*.ogg",
    "Game/assets/*/*.import", "Game/**/*.gd", "Game/**/*.uid",
)


def data():
    for file in files(CONTENT, True):
        yield CONTENT / file, file
    config = CONTENT / "online.json"
    yield config, Path(config.name)
    trust = trust_path()
    yield trust, trust.relative_to(CONTENT)


def common():
    yield ROOT / "开始前.txt", Path("开始前.txt")
    for path in sorted((ROOT / "Legal").glob("*.txt")):
        yield path, path.relative_to(ROOT)


def source():
    yield from common()
    for path, file in data():
        yield path, Path("Content") / file
    for mask in SOURCE:
        for path in sorted(ROOT.glob(mask)):
            if ".godot" not in path.parts:
                yield path, path.relative_to(ROOT)
    for project in ("Rules", "Shared", "Client", "Server/Matches", "Server/Host", "Tests", "Game"):
        folder = ROOT / project
        for path in (*folder.glob("*.csproj"), *sorted(folder.rglob("*.cs"))):
            if not set(path.parts) & {"bin", "obj", ".godot"}:
                yield path, path.relative_to(ROOT)


def windows():
    yield WIN / PROGRAM, Path(PROGRAM)
    runtime = WIN / RUNTIME
    for name in ["Encore", "Encore.Client", "Encore.Shared", "Encore.Rules", "GodotSharp", "coreclr"]:
        path = runtime / (name + ".dll")
        if not path.is_file():
            raise FileNotFoundError(path)
    for path in sorted(runtime.rglob("*")):
        if path.is_file() and path.suffix != ".pdb":
            if path.name in {"EncoreServer.dll", "Encore.Matches.dll", "Encore.Tests.dll", "GodotSharpEditor.dll"}:
                raise ValueError(f"Unexpected assembly {path}")
            yield path, path.relative_to(WIN)
    for _, file in data():
        yield WIN / "data" / file, Path("data") / file
    yield from common()


def protect(path, rel):
    if not path.is_file() or path.is_symlink() or not path.resolve().is_relative_to(ROOT):
        raise ValueError(f"Missing or invalid input {rel}")
    if (rel.is_absolute() or ".." in rel.parts or "Private" in rel.parts
            or rel.suffix.lower() in {".key", ".pem", ".pfx", ".p12"}):
        raise ValueError(f"Cannot publish {rel}")


def stage(folder):
    for path, target in common():
        (folder / target.parent).mkdir(exist_ok=True)
        shutil.copyfile(path, folder / target)
    for path, file in data():
        protect(path, file)
        dest = folder / "data" / file
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(path, dest)


def pack(label, entries):
    dest = DIST / f"{NAME}-{label}.zip"
    tmp = dest.with_suffix(".zip.tmp")
    with ZipFile(tmp, "w", compression=ZIP_DEFLATED, compresslevel=6) as z:
        for src, target in entries:
            protect(src, target)
            z.write(src, NAME + "/" + target.as_posix())
    with ZipFile(tmp) as z:
        damaged = z.testzip()
        if damaged or len(z.namelist()) != len(set(z.namelist())):
            raise ValueError(f"Broken archive {damaged or 'duplicate entry'}")
    tmp.replace(dest)
    with dest.open("rb") as stream:
        print(dest.name, len(z.namelist()), "files", hashlib.file_digest(stream, "sha256").hexdigest())
