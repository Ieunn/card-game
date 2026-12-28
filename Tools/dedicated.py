"""Create the private tarball or deploy the same minimal Linux server straight from Git."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import tarfile
import tempfile
from xml.sax.saxutils import quoteattr

import server_runtime

ROOT = Path(__file__).resolve().parents[1]
SERVER = ROOT / "Server"
GAME = ROOT / "Game"
PROJECT = b"""config_version=5
[application]
config/name="EncoreServer"
config/use_custom_user_dir=true
config/custom_user_dir_name="EncoreServer"
"""
MANAGED_SETTINGS = b"""config/features=PackedStringArray("4.8", "C#")
[dotnet]
project/assembly_name="EncoreServer"
"""


def sources():
    for folder in ("core", "net", "content", "server"):
        for f in sorted((GAME / folder).rglob("*")):
            parts = f.relative_to(GAME).parts
            if f.suffix not in (".gd", ".cs") or set(parts) & {"bin", "obj", ".godot"}:
                continue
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


def build_managed(root):
    """Build only server sources. The verified editor ships all four Godot NuGet packages."""
    sdk = shutil.which("dotnet")
    versions = subprocess.check_output([sdk, "--list-sdks"], text=True).splitlines() if sdk else []
    majors = [line.partition(".")[0] for line in versions]
    if not any(v.isdecimal() and int(v) >= 10 for v in majors):
        raise ValueError("Building server C# requires the .NET 10 SDK. On Ubuntu: sudo apt install dotnet-sdk-10.0")
    workspace = root.parent / "build"
    shutil.copytree(root / "game", workspace)
    project = "EncoreServer.csproj"
    shutil.copyfile(SERVER / project, workspace / project)
    packages = root / "GodotSharp/Tools/nupkgs"
    (workspace / "NuGet.Config").write_text(
        "<configuration><packageSources><clear/>"
        f'<add key="godot" value={quoteattr(str(packages))}/>'
        "</packageSources></configuration>\n",
        encoding="utf8",
    )
    env = dict(
        os.environ,
        DOTNET_ADD_GLOBAL_TOOLS_TO_PATH="false",
        DOTNET_CLI_HOME=str(root.parent / "cli"),
        DOTNET_CLI_TELEMETRY_OPTOUT="1",
        DOTNET_GENERATE_ASPNET_CERTIFICATE="false",
        DOTNET_NOLOGO="1",
        DOTNET_CLI_WORKLOAD_UPDATE_NOTIFY_DISABLE="true",
        NUGET_PACKAGES=str(root.parent / "packages"),
    )
    # --headless --script uses Godot's editor layout, including the Debug assembly path.
    output = root / "game/.godot/mono/temp/bin/Debug"
    subprocess.run(
        [sdk, "build", project, "--disable-build-servers", "-c", "Debug", "-o", str(output)],
        cwd=workspace,
        env=env,
        check=True,
    )
    if not (output / "EncoreServer.dll").is_file():
        raise ValueError("Missing managed server assembly.")


def stage(root, runtime, engine="auto", identity=None, installed=None):
    files = list(sources())
    managed = any(src.suffix == ".cs" for _, src in files)
    root.mkdir()
    server_runtime.stage(root, runtime, engine, managed, installed)
    for name, src in files:
        data = src.read_bytes()
        if src.suffix in (".sh", ".service", ".json", ".gd", ".cs"):
            data = data.replace(b"\r\n", b"\n")
        target = root / name
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)
    (root / "game/project.godot").write_bytes(PROJECT + (MANAGED_SETTINGS if managed else b""))
    if managed:
        build_managed(root)
    cert = certificate()
    if identity is not None:
        if cert != (identity / "server.crt").read_bytes():
            raise ValueError("Rebuild the client with the matching certificate")
        (root / "private.key").write_bytes((identity / "private.key").read_bytes())
        (root / "private.key").chmod(0o600)
    (root / "server.crt").write_bytes(cert)
    hashes = [
        server_runtime.digest(path) + "  " + path.relative_to(root).as_posix()
        for path in sorted(root.rglob("*"))
        if path.is_file()
    ]
    (root / "SHA256SUMS").write_text("\n".join(hashes) + "\n", encoding="utf8", newline="\n")


def package(identity, runtime, out, engine="auto"):
    out = out.resolve()
    out.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=out.parent) as temp:
        root = Path(temp) / "encore"
        stage(root, runtime, engine, identity=identity)
        tmp = Path(temp) / "package.tar.gz"
        with tarfile.open(tmp, "w:gz", compresslevel=5) as pack:
            for path in sorted(root.rglob("*")):
                if not path.is_file():
                    continue
                name = path.relative_to(root).as_posix()
                entry = tarfile.TarInfo("encore/" + name)
                entry.size = path.stat().st_size
                entry.mode = 0o755 if name in ("godot", "install.sh", "start.sh") else 0o644
                if name == "private.key":
                    entry.mode = 0o600
                with path.open("rb") as stream:
                    pack.addfile(entry, stream)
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
                with check.extractfile(entry) as stream:
                    sha = hashlib.file_digest(stream, "sha256").hexdigest()
                if sha + "  " + name not in manifest:
                    raise ValueError(name)
        tmp.replace(out)
    print(out, out.stat().st_size, "bytes", len(manifest), "files")


def deploy(runtime, key, generate, engine="auto"):
    if platform.system() != "Linux" or platform.machine() != "x86_64":
        raise SystemExit("Run --install on the Linux x86_64 server.")
    if key is not None and not key.is_file():
        raise SystemExit("No such key file.")
    if not key and not generate and not Path("/etc/encore/server.crt").is_file():
        raise SystemExit(
            "First install needs --key /path/to/private.key or --new-identity. See Server/部署.md."
        )
    with tempfile.TemporaryDirectory(prefix="encore-") as temp:
        root = Path(temp) / "encore"
        stage(root, runtime, engine, installed=server_runtime.INSTALLED)
        cmd = ["sh", str(root / "install.sh"), "--git"]
        if key:
            cmd += ["--key", str(key.resolve())]
        if generate:
            cmd.append("--new-identity")
        if os.geteuid() != 0:
            cmd.insert(0, "sudo")
        subprocess.run(cmd, cwd=root, check=True)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("runtime", nargs="?", type=Path, help="Official Godot 4.8 Linux x86_64 standard or .NET ZIP")
    cli.add_argument("--install", action="store_true", help="Install or upgrade this checkout on Ubuntu")
    cli.add_argument(
        "--engine",
        choices=("auto", *server_runtime.ENGINES),
        default="auto",
        help="Auto detects the ZIP, requires .NET for C# and otherwise keeps the installed edition",
    )
    tls = cli.add_mutually_exclusive_group()
    tls.add_argument("--key", type=Path, help="First install, private key matching Game/data/tour.crt")
    tls.add_argument(
        "--new-identity", action="store_true", help="First install, issue a fresh certificate for clients"
    )
    cli.add_argument("--identity", type=Path, default=ROOT / "Private" / "identity")
    cli.add_argument("--output", type=Path, default=ROOT / "Private" / "encore-ubuntu-x86_64.tar.gz")
    args = cli.parse_args()
    try:
        if args.install:
            deploy(args.runtime, args.key, args.new_identity, args.engine)
        else:
            if args.key or args.new_identity or not args.runtime:
                cli.error("Supply the runtime ZIP for a private bundle, or use --install to deploy.")
            package(args.identity, args.runtime, args.output, args.engine)
    except subprocess.CalledProcessError as exc:
        cli.exit(exc.returncode, f"Failed to run {exc.cmd[0]}. See output above.\n")
    except (OSError, ValueError) as exc:
        cli.exit(1, f"{exc}\n")
