"""Create the private tarball or deploy the same minimal Linux server straight from Git."""

import shutil
import argparse
import hashlib
import io
import json
import os
from pathlib import Path
import platform
import subprocess
import tarfile
import tempfile
import urllib.error
import urllib.request
import zipfile

ROOT = Path(__file__).resolve().parents[1]
SERVER = ROOT / "Server"
GAME = ROOT / "Game"
BUILD = "4.8-stable"
RUNTIME = f"Godot_v{BUILD}_linux.x86_64"
RUNTIME_SHA = "df6cc1aa1dab73ae61bfe9607a4cbcd8e9d8312f1c2792bc7234c2c3bb3b8893"
ENGINE_SHA = "282e94c68452b889e85f8ce42bc08ddc3bab8fce0633c567ddd4856c02e1942a"
INSTALLED = Path("/opt/encore/godot")
PROJECT = b"""config_version=5
[application]
config/name="EncoreServer"
config/use_custom_user_dir=true
config/custom_user_dir_name="EncoreServer"
"""


def sources():
    for folder in ("core", "net", "content", "server"):
        for f in sorted((GAME / folder).glob("*.gd")):
            if f.name not in ("web_socket.gd", "gateway.gd", "media.gd"):
                yield "game/" + f.relative_to(GAME).as_posix(), f
    for key in ("cards", "sets", "show", "tempo", "mix", "shop", "zh_CN", "en"):
        yield f"game/data/{key}.json", GAME / "data" / (key + ".json")
    for f in ("start.sh", "install.sh", "encore.service", "server.json"):
        yield f, SERVER / f
    for f in sorted((ROOT / "Legal").glob("*.txt")):
        yield "Legal/" + f.name, f


def certificate():
    trust = json.loads((GAME / "data/online.json").read_text(encoding="utf-8"))["trust"]
    return (GAME / "data" / trust).read_bytes()


def digest(path):
    with path.open("rb") as src:
        return hashlib.file_digest(src, "sha256").hexdigest()


def fetch_runtime(dest):
    urls = [
        f"https://github.com/godotengine/godot-builds/releases/download/{BUILD}/{RUNTIME}.zip",
        f"https://github.com/godotengine/godot/releases/download/{BUILD}/{RUNTIME}.zip",
    ]
    for url in urls:
        print(f"Downloading {url}", flush=True)
        try:
            with urllib.request.urlopen(url, timeout=90) as src, dest.open("wb") as out:
                shutil.copyfileobj(src, out)
            if digest(dest) == RUNTIME_SHA:
                return dest
            print("The download did not match the expected digest.")
        except (urllib.error.URLError, TimeoutError) as exc:
            print(exc)
    raise SystemExit(f"Provide a local copy with python3 Tools/dedicated.py --install /path/to/{RUNTIME}.zip")


def extract_engine(runtime):
    if digest(runtime) != RUNTIME_SHA:
        raise ValueError(f"Expected the official {RUNTIME}.zip")
    with zipfile.ZipFile(runtime) as archive:
        return archive.read(RUNTIME)


def files(engine, identity=None):
    if hashlib.sha256(engine).hexdigest() != ENGINE_SHA:
        raise ValueError("Unexpected Linux executable")
    hashes = []
    for name, data, mode in content(engine, identity):
        hashes.append(hashlib.sha256(data).hexdigest() + "  " + name)
        yield name, data, mode
    yield "SHA256SUMS", ("\n".join(hashes) + "\n").encode(), 0o644


def content(engine, identity):
    yield "godot", engine, 0o755
    yield "game/project.godot", PROJECT, 0o644
    for name, src in sources():
        data = src.read_bytes()
        if src.suffix in (".sh", ".service", ".json", ".gd"):
            data = data.replace(b"\r\n", b"\n")
        yield name, data, 0o755 if name.endswith(".sh") else 0o644
    cert = certificate()
    if identity is not None:
        if cert != (identity / "server.crt").read_bytes():
            raise ValueError("Rebuild the client with the matching certificate")
        yield "private.key", (identity / "private.key").read_bytes(), 0o600
    yield "server.crt", cert, 0o644


def package(identity, runtime, out):
    out = out.resolve()
    out.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=out.parent) as temp:
        tmp = Path(temp) / "package.tar.gz"
        with tarfile.open(tmp, "w:gz", compresslevel=5) as pack:
            for name, data, mode in files(extract_engine(runtime), identity):
                entry = tarfile.TarInfo("encore/" + name)
                entry.size = len(data)
                entry.mode = mode
                pack.addfile(entry, io.BytesIO(data))
        tmp.chmod(0o600)
        with tarfile.open(tmp) as check:
            manifest = check.extractfile("encore/SHA256SUMS").read().decode().splitlines()
            entries = check.getmembers()
            if len(entries) != len(manifest) + 1:
                raise ValueError("Unexpected files in package")
            for entry in entries:
                if not entry.isfile() or not entry.name.startswith("encore/"):
                    raise ValueError(entry.name)
                name = entry.name.removeprefix("encore/")
                if name == "SHA256SUMS":
                    continue
                sha = hashlib.sha256(check.extractfile(entry).read()).hexdigest()
                if sha + "  " + name not in manifest:
                    raise ValueError(name)
        tmp.replace(out)
    print(out, out.stat().st_size, "bytes", len(manifest), "files")


def deploy(runtime, key, generate):
    if platform.system() != "Linux" or platform.machine() != "x86_64":
        raise SystemExit("Run --install on the Linux x86_64 server.")
    if key is not None and not key.is_file():
        raise SystemExit("No such key file.")
    if not key and not generate and not Path("/etc/encore/server.crt").is_file():
        raise SystemExit(
            "First install needs --key /path/to/private.key or --new-identity. See Server/部署.md."
        )
    with tempfile.TemporaryDirectory(prefix="encore-") as temp:
        root = Path(temp)
        if not runtime and INSTALLED.is_file() and digest(INSTALLED) == ENGINE_SHA:
            print("Reusing verified Godot runtime.", flush=True)
            engine = INSTALLED.read_bytes()
        else:
            engine = extract_engine(runtime or fetch_runtime(root / "engine.zip"))
        for name, data, mode in files(engine):
            target = root / name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(data)
            target.chmod(mode)
        cmd = ["sh", str(root / "install.sh"), "--git"]
        if key:
            cmd += ["--key", str(key.resolve())]
        if generate:
            cmd.append("--new-identity")
        if os.geteuid() != 0:
            cmd.insert(0, "sudo")
        finished = subprocess.run(cmd, cwd=root)
        if finished.returncode:
            raise SystemExit(finished.returncode)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("runtime", nargs="?", type=Path, help=RUNTIME + ".zip")
    cli.add_argument("--install", action="store_true", help="Install or upgrade this checkout on Ubuntu")
    tls = cli.add_mutually_exclusive_group()
    tls.add_argument("--key", type=Path, help="First install, private key matching Game/data/tour.crt")
    tls.add_argument(
        "--new-identity", action="store_true", help="First install, issue a fresh certificate for clients"
    )
    cli.add_argument("--identity", type=Path, default=ROOT / "Private" / "identity")
    cli.add_argument("--output", type=Path, default=ROOT / "Private" / "encore-ubuntu-x86_64.tar.gz")
    args = cli.parse_args()
    if args.install:
        try:
            deploy(args.runtime, args.key, args.new_identity)
        except (OSError, ValueError) as exc:
            cli.exit(1, f"{exc}\n")
    else:
        if args.key or args.new_identity or not args.runtime:
            cli.error("Supply the runtime ZIP for a private bundle, or use --install to deploy.")
        package(args.identity, args.runtime, args.output)
