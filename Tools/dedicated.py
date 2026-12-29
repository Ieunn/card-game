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
CONTENT = ROOT / "Content"
ASSEMBLY = "EncoreServer.dll"
TABLES = ("cards", "sets", "show", "shop")
FILES = (
    ASSEMBLY, "Encore.Matches.dll", "Encore.Shared.dll", "Encore.Rules.dll",
    "EncoreServer.deps.json", "EncoreServer.runtimeconfig.json",
)
FLAGS = getattr(subprocess, "CREATE_NO_WINDOW", 0)


def trust_path():
    trust = json.loads((CONTENT / "online.json").read_text(encoding="utf-8"))["trust"]
    return CONTENT / trust


def digest(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def publish(target):
    sdk = "dotnet"
    # No editor, game assets or remote NuGet feed required.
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
                SERVER / "Host/EncoreServer.csproj",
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
        (target / "data/shared").mkdir(parents=True)
        for name in (*FILES, *(f"data/shared/{key}.json" for key in TABLES)):
            shutil.copyfile(out / name, target / name)


def stage(root):
    root.mkdir()
    publish(root / "app")
    for name in ("start.sh", "install.sh", "encore.service", "server.json"):
        (root / name).write_bytes((SERVER / name).read_bytes().replace(b"\r\n", b"\n"))
    shutil.copyfile(trust_path(), root / "server.crt")
    hashes = [
        digest(path) + "  " + path.relative_to(root).as_posix()
        for path in sorted(root.rglob("*"))
        if path.is_file()
    ]
    (root / "SHA256SUMS").write_text("\n".join(hashes) + "\n", encoding="utf8", newline="\n")


def package(out):
    out = out.resolve()
    out.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=out.parent) as temp:
        root = Path(temp) / "encore"
        stage(root)
        tmp = Path(temp) / "package.tar.gz"
        with tarfile.open(tmp, "w:gz", compresslevel=5) as pack:
            for path in sorted(root.rglob("*")):
                if not path.is_file():
                    continue
                name = path.relative_to(root).as_posix()
                entry = tarfile.TarInfo("encore/" + name)
                entry.size = path.stat().st_size
                entry.mode = 0o755 if name in ("install.sh", "start.sh") else 0o644
                with path.open("rb") as stream:
                    pack.addfile(entry, stream)
        tmp.replace(out)
    print(out.name, out.stat().st_size, "bytes", digest(out))


def deploy(key, generate):
    if platform.system() != "Linux":
        raise SystemExit("Run --install on the Linux server.")
    with tempfile.TemporaryDirectory(prefix="encore-") as temp:
        root = Path(temp) / "encore"
        stage(root)
        cmd = ["sh", str(root / "install.sh")]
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
    tls.add_argument("--key", type=Path, help="First install, private key matching Content/tour.crt")
    tls.add_argument("--new-identity", action="store_true", help="First install, issue a fresh certificate")
    cli.add_argument("--output", type=Path, help="Destination of the key-free Ubuntu archive")
    args = cli.parse_args()
    try:
        if args.install:
            if args.output:
                cli.error("--output applies only to archives.")
            deploy(args.key, args.new_identity)
        else:
            if args.key or args.new_identity:
                cli.error("Use --install with --key or --new-identity.")
            package(args.output or ROOT / "dist/再来一首-Ubuntu.tar.gz")
    except subprocess.CalledProcessError as exc:
        cli.exit(exc.returncode, f"Failed to run {exc.cmd[0]}. See output above.\n")
    except (OSError, ValueError) as exc:
        cli.exit(1, f"{exc}\n")
