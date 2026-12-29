"""Isolated server process and two test identities. Never queue at the public endpoint."""

from contextlib import contextmanager
import json
import os
from pathlib import Path
from tempfile import TemporaryDirectory
import shutil
import socket
import subprocess
import time
from urllib.parse import urlsplit

ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / "Game"
FLAGS = getattr(subprocess, "CREATE_NO_WINDOW", 0)


@contextmanager
def sandbox():
    tmp = TemporaryDirectory(prefix="encore-check-")
    try:
        yield Path(tmp.name)
    finally:
        # Some Windows runtimes release the redirected log handle shortly after exit.
        for attempt in range(25):
            try:
                tmp.cleanup()
                break
            except PermissionError:
                if attempt == 24:
                    raise
                time.sleep(0.12)


def environment(folder):
    folder.mkdir(exist_ok=True, parents=True)
    target = str(folder)
    return dict(
        os.environ,
        APPDATA=target,
        LOCALAPPDATA=target,
        XDG_DATA_HOME=target,
        XDG_CACHE_HOME=target,
        XDG_CONFIG_HOME=target,
        DOTNET_CLI_HOME=target,
        DOTNET_NOLOGO="1",
        DOTNET_CLI_TELEMETRY_OPTOUT="1",
        DOTNET_GENERATE_ASPNET_CERTIFICATE="false",
        DOTNET_CLI_WORKLOAD_UPDATE_NOTIFY_DISABLE="true",
        DOTNET_ADD_GLOBAL_TOOLS_TO_PATH="false",
        NuGetAudit="false",
    )


def add_args(parser):
    parser.add_argument("engine", help="Godot 4.8 console binary")
    parser.add_argument("--server", type=Path, help="Prebuilt EncoreServer.dll for a local test")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--remote", type=Path, help="Loopback client JSON forwarded to a test VM")
    mode.add_argument("--tls", type=Path, help="TLS identity directory for a local dedicated host")


def write(file, value):
    file.write_text(json.dumps(value), encoding="utf8")
    return str(file)


def build_server():
    project = ROOT / "Server/Host/EncoreServer.csproj"
    subprocess.run(
        ["dotnet", "build", project, "--disable-build-servers", "-m:1", "-v", "quiet"],
        check=True,
        creationflags=FLAGS,
    )
    return project.parent / "bin/Debug/net10.0/EncoreServer.dll"


def command(engine, script, *args):
    return [
        engine,
        "--headless",
        "--path",
        str(GAME),
        "--script",
        "res://" + script + ".gd",
        "--",
        *map(str, args),
    ]


def read_log(path):
    return path.read_text(encoding="utf8", errors="replace")


@contextmanager
def host(cli, folder):
    if cli.remote:
        config = cli.remote.resolve()
        endpoint = urlsplit(json.loads(read_log(config))["endpoint"])
        if endpoint.hostname != "127.0.0.1" or endpoint.username or endpoint.scheme not in ("ws", "wss"):
            raise ValueError("Tests require a loopback server")
        yield config
        return
    assembly = cli.server.resolve() if cli.server else build_server()
    with socket.socket() as listener:
        listener.bind(("127.0.0.1", 0))
        port = listener.getsockname()[1]
    cfg = json.loads(read_log(ROOT / "Server/server.json"))
    cfg.update(bind="127.0.0.1", port=port, tls=bool(cli.tls))
    if cli.tls:
        for filename in [cfg["key"], cfg["certificate"]]:
            shutil.copy(cli.tls / filename, folder / filename)
    peer = json.loads(read_log(ROOT / "Content/online.json"))
    peer.update(
        endpoint=("wss" if cli.tls else "ws") + f"://127.0.0.1:{port}" + cfg["path"],
        retry_seconds=[1, 2],
    )
    if cli.tls:
        peer["trust"] = cfg["certificate"]
    else:
        peer.pop("trust", None)
    config = folder / "client.json"
    write(config, peer)
    cfg_path = write(folder / "server.json", cfg)
    log = folder / "dedicated.log"
    with log.open("w", encoding="utf8") as stream:
        server = subprocess.Popen(
            ["dotnet", str(assembly), "--config", cfg_path],
            stdout=stream,
            stderr=subprocess.STDOUT,
            creationflags=FLAGS,
        )
    try:
        for _ in range(140):
            if server.poll() is not None:
                raise RuntimeError("Dedicated host stopped during startup: " + read_log(log)[:640])
            if "READY" in read_log(log):
                break
            time.sleep(0.1)
        else:
            raise RuntimeError("Dedicated server did not become ready")
        yield config
    finally:
        if server.poll() is None:
            server.terminate()
        server.wait(10)
        server_log = read_log(log)
        print(server_log[:960])
        if "failure:" in server_log or "Connection closed (" in server_log:
            raise RuntimeError("Dedicated server failure")
