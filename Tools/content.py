"""Validate a data revision, then make it visible to new rooms or idle clients."""

import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

from dedicated import CONTENT, TABLES, FLAGS

GAME = CONTENT.parent / "Game"

CLIENT = ("display", "tempo", "mix", "soundcheck", "practice", "collection")
ASSETS = {"art": {".png", ".webp"}, "sound": {".ogg"}}


def files(source, client):
    for name in TABLES:
        yield Path("shared", name + ".json")
    if client:
        display = json.loads((source / "client/display.json").read_text(encoding="utf8"))
        for name in (*CLIENT, *display["languages"]):
            if not name.isidentifier():
                raise ValueError("Invalid client table name")
            yield Path("client", name + ".json")
        for group, extensions in ASSETS.items():
            for item in sorted((source / group).glob("*")):
                if item.is_file() and item.suffix in extensions and not item.name.startswith("."):
                    yield item.relative_to(source)


def stage(source, target, client):
    for item in files(source, client):
        (target / item.parent).mkdir(exist_ok=True)
        shutil.copyfile(source / item, target / item)
    for path in (target, *target.rglob("*")):
        path.chmod(0o755 if path.is_dir() else 0o644)


def validate(path, server, engine):
    if server:
        cmd = ["dotnet", server, "--check-content", path]
    else:
        cmd = [engine, "--headless", "--path", GAME, "--script", "res://test/check_release.gd", "--", path]
    result = subprocess.run(
        cmd,
        text=True,
        encoding="utf8",
        errors="replace",
        timeout=90,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        creationflags=FLAGS,
    )
    if result.returncode or "CONTENT rules=" not in result.stdout or "ERROR:" in result.stdout:
        raise ValueError(result.stdout.strip() or "Validation failed")
    print(result.stdout.strip())


def activate(root, revision):
    with tempfile.TemporaryDirectory(dir=root) as work:
        marker = Path(work) / "active.json"
        marker.write_text(json.dumps({"revision": revision}) + "\n", encoding="utf8")
        marker.chmod(0o644)
        os.replace(marker, root / marker.name)


def publish(root, revision, source=None, server=None, engine=None):
    if not re.fullmatch(r"[a-zA-Z0-9][a-zA-Z0-9_.-]{0,63}", revision):
        raise ValueError("Invalid revision name")
    root = root.resolve()
    releases = root / "releases"
    releases.mkdir(parents=True, exist_ok=True)
    dest = releases / revision
    if source is not None:
        if dest.exists() or revision == "base":
            raise ValueError("Choose a new revision, or use --activate to restore an existing one")
        with tempfile.TemporaryDirectory(dir=releases) as tmp:
            path = Path(tmp) / "candidate"
            path.mkdir()
            stage(source, path, not server)
            validate(path, server, engine)
            path.rename(dest)
    elif revision != "base":
        if not dest.is_dir():
            raise ValueError(f"No such revision: {revision}")
        validate(dest, server, engine)
    activate(root, revision)
    print(f"Activated {revision} at {root}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("revision", help="Unique revision, or base with --activate")
    parser.add_argument("--root", type=Path, required=True, help="Client data folder or server content root")
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument(
        "--server",
        type=Path,
        nargs="?",
        const=Path("/opt/encore/app/EncoreServer.dll"),
        help="Validate with the installed server or specify EncoreServer.dll",
    )
    mode.add_argument("--engine", type=Path, help="Validate with the client project's Godot .NET editor")
    source = parser.add_mutually_exclusive_group()
    source.add_argument("--source", default=CONTENT, type=Path, help="Directory of new content tables")
    source.add_argument("--activate", action="store_true", help="Switch to a previously published revision")
    args = parser.parse_args()
    try:
        publish(args.root, args.revision, None if args.activate else args.source, args.server, args.engine)
    except (ValueError, OSError, subprocess.SubprocessError) as exc:
        parser.exit(1, f"{exc}\n")
