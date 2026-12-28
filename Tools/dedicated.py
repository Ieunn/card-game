"""Publish the standalone .NET host, deploy on Linux or create a portable archive."""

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

ROOT = Path(__file__).resolve().parents[1]
SERVER = ROOT / "Server"
GAME = ROOT / "Game"
ASSEMBLY = "EncoreServer.dll"
TABLES = ("cards", "sets", "show", "shop")
FILES = (ASSEMBLY, "Encore.Rules.dll", "EncoreServer.deps.json", "EncoreServer.runtimeconfig.json")
FLAGS = getattr(subprocess, "CREATE_NO_WINDOW", 0)


def certificate():
    trust = json.loads((GAME / "data/online.json").read_text(encoding="utf-8"))["trust"]
    return (GAME / "data" / trust).read_bytes()


def digest(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def publish(target):
    if not (ROOT / "Rules/Encore.Rules.csproj").is_file() or not (ROOT / "Directory.Build.props").is_file():
        raise ValueError(
            "Missing shared rules. For an older sparse checkout run: git sparse-checkout add Rules"
        )
    sdk = shutil.which("dotnet")
    if not sdk or not any(
        line.startswith("10.")
        for line in subprocess.check_output([sdk, "--list-sdks"], text=True, creationflags=FLAGS).splitlines()
    ):
        raise ValueError(
            "Building the server requires .NET 10 SDK. On Ubuntu: sudo apt install dotnet-sdk-10.0"
        )
    # Both projects use the SDK's reference packs. No editor, client or NuGet feed is required.
    with tempfile.TemporaryDirectory(prefix="build-", dir=target.parent) as tmp:
        work = Path(tmp).resolve()
        out = work / "published"
        local = work / "offline"
        local.mkdir()
        env = dict(
            os.environ,
            DOTNET_ADD_GLOBAL_TOOLS_TO_PATH="false",
            DOTNET_CLI_HOME=str(work / "cli"),
            DOTNET_CLI_TELEMETRY_OPTOUT="1",
            DOTNET_GENERATE_ASPNET_CERTIFICATE="false",
            DOTNET_NOLOGO="1",
            DOTNET_CLI_WORKLOAD_UPDATE_NOTIFY_DISABLE="true",
            NUGET_PACKAGES=str(work / "packages"),
        )
        subprocess.run(
            [
                sdk,
                "publish",
                SERVER / "EncoreServer.csproj",
                "--disable-build-servers",
                "-m:1",
                "-c",
                "Release",
                "--no-self-contained",
                "--source",
                local,
                "--artifacts-path",
                work / "build",
                "-o",
                out,
                "-p:DebugType=None",
                "-p:NuGetAudit=false",
            ],
            cwd=ROOT,
            env=env,
            check=True,
            creationflags=FLAGS,
        )
        subprocess.run(
            [sdk, out / ASSEMBLY, "--check-content", out / "data"], check=True, env=env, creationflags=FLAGS
        )
        (target / "data").mkdir(parents=True)
        for name in (*FILES, *(f"data/{key}.json" for key in TABLES)):
            shutil.copyfile(out / name, target / name)


def stage(root, identity=None):
    root.mkdir()
    publish(root / "app")
    for name in ("start.sh", "install.sh", "encore.service", "server.json"):
        (root / name).write_bytes((SERVER / name).read_bytes().replace(b"\r\n", b"\n"))
    cert = certificate()
    if identity is not None:
        if cert != (identity / "server.crt").read_bytes():
            raise ValueError("Rebuild the client with the matching certificate")
        (root / "private.key").write_bytes((identity / "private.key").read_bytes())
        (root / "private.key").chmod(0o600)
    (root / "server.crt").write_bytes(cert)
    hashes = [
        digest(path) + "  " + path.relative_to(root).as_posix()
        for path in sorted(root.rglob("*"))
        if path.is_file()
    ]
    (root / "SHA256SUMS").write_text("\n".join(hashes) + "\n", encoding="utf8", newline="\n")


def package(out, identity=None):
    out = out.resolve()
    out.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=out.parent) as temp:
        root = Path(temp) / "encore"
        stage(root, identity)
        tmp = Path(temp) / "package.tar.gz"
        with tarfile.open(tmp, "w:gz", compresslevel=5) as pack:
            for path in sorted(root.rglob("*")):
                if not path.is_file():
                    continue
                name = path.relative_to(root).as_posix()
                entry = tarfile.TarInfo("encore/" + name)
                entry.size = path.stat().st_size
                entry.mode = 0o755 if name in ("install.sh", "start.sh") else 0o644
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


def deploy(key, generate):
    if platform.system() != "Linux":
        raise SystemExit("Run --install on the Linux server.")
    if key is not None and not key.is_file():
        raise SystemExit("No such key file.")
    if not key and not generate and not Path("/etc/encore/server.crt").is_file():
        raise SystemExit(
            "First install needs --key /path/to/private.key or --new-identity. See Server/部署.md."
        )
    with tempfile.TemporaryDirectory(prefix="encore-") as temp:
        root = Path(temp) / "encore"
        stage(root)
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
    cli.add_argument("--install", action="store_true", help="Install or upgrade this checkout on Ubuntu")
    tls = cli.add_mutually_exclusive_group()
    tls.add_argument("--key", type=Path, help="First install, private key matching Game/data/tour.crt")
    tls.add_argument("--new-identity", action="store_true", help="First install, issue a fresh certificate")
    tls.add_argument("--identity", type=Path, help="Include the matching private key in a private archive")
    cli.add_argument(
        "--output", type=Path, help="Archive destination (default: Private/encore-ubuntu.tar.gz)"
    )
    args = cli.parse_args()
    try:
        if args.install:
            if args.identity or args.output:
                cli.error("--identity and --output are archive options.")
            deploy(args.key, args.new_identity)
        else:
            if args.key or args.new_identity:
                cli.error("Use --install with --key or --new-identity.")
            package(args.output or ROOT / "Private" / "encore-ubuntu.tar.gz", args.identity)
    except subprocess.CalledProcessError as exc:
        cli.exit(exc.returncode, f"Failed to run {exc.cmd[0]}. See output above.\n")
    except (OSError, ValueError) as exc:
        cli.exit(1, f"{exc}\n")
