"""Build Tour. --verify includes local WSS and integration tests. --release runs desktop tests and packages."""

import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory
from xml.sax.saxutils import quoteattr

from dedicated import package, trust_path
from rack import environment, GAME, ROOT, FLAGS, sandbox
from release import DIST, PROGRAM, WIN, pack, source, stage, windows

SERVER = ROOT / "Server/Host/bin/Release/net10.0/EncoreServer.dll"
TESTS = ROOT / "Tests/bin/Release/net10.0/Encore.Tests.dll"


def run(args, env, marker=None, desktop=False):
    print(*args, flush=True)
    startup = None
    if desktop and FLAGS:
        startup = subprocess.STARTUPINFO()
        startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
        startup.wShowWindow = subprocess.SW_HIDE
    result = subprocess.run(
        args, cwd=ROOT, env=env, creationflags=FLAGS, startupinfo=startup, timeout=420,
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, encoding="utf8", errors="replace",
    )
    output = result.stdout
    if result.returncode or "ERROR:" in output or "instances were leaked" in output or (marker and marker not in output):
        raise SystemExit(output or f"Exit code {result.returncode}, expected {marker}")
    for line in output.splitlines():
        if line.startswith(("PASS ", "BENCH ", "Ran ", "OK")):
            print(line, flush=True)


def prepare(engine, folder):
    env = environment(folder / "profile")
    packages = engine.parent / "GodotSharp/Tools/nupkgs"
    if packages.is_dir():
        config = folder / "profile" / ("NuGet" if os.name == "nt" else ".nuget/NuGet")
        config.mkdir(exist_ok=True, parents=True)
        (config / "NuGet.Config").write_text(
            "<configuration><packageSources><clear/>"
            f'<add key="godot" value={quoteattr(str(packages))}/>'
            "</packageSources></configuration>\n", encoding="utf8",
        )
    for project, mode in [("Tour.slnx", "Release"), ("Game/Encore.csproj", "Debug")]:
        run(["dotnet", "build", project, "-c", mode, "--disable-build-servers", "-m:1", "-warnaserror", "-v:q"], env)
    run([engine, "--headless", "--path", GAME, "--import"], env)
    return env


def verify(engine, env, folder, desktop):
    run(["dotnet", TESTS], env, "PASS client")
    run([sys.executable, ROOT / "Tools/test_dedicated.py"], env)
    env["ENCORE_SHOTS"] = str(folder / "shots")

    def play(name, *args, graphics=False):
        screen = ["--resolution", "1600x900", "--disable-vsync"] if graphics else ["--headless"]
        timing = "--max-fps" if name == "mixer" else "--fixed-fps"
        run([engine, "--path", GAME, *screen, timing, "60", "--audio-driver", "Dummy",
             "--quit-after", "20000", "--script", f"res://test/{name}.gd", "--", *args],
            env, "PASS ", desktop=graphics)

    for name in ("check_release", "lettering", "mixer", "offline", "reload"):
        play(name)
    for language in ([], ["en"]):
        play("design", *language, "still", graphics=desktop)
        play("roundtrip", *language, graphics=desktop)
    play("visual", graphics=desktop)
    play("render", graphics=desktop)
    tls = folder / "identity"
    run(["dotnet", SERVER, "--config", ROOT / "Server/server.json", "--new-identity", trust_path(), tls], env)
    args = [engine, "--server", SERVER, "--tls", tls]
    run([sys.executable, ROOT / "Tools/network.py", *args], env, "PASS network")
    if desktop:
        for label, options in (("score", []), ("resign", ["--resign"])):
            run([sys.executable, ROOT / "Tools/pair.py", *args, "--out", folder / label, *options],
                env, "PASS desktop")


def export(engine, runtime, env, folder, target):
    # The editor's regular user profile owns the platform templates.
    target.mkdir()
    export_env = dict(os.environ, MSBUILDDISABLENODEREUSE="1", UseSharedCompilation="false", BuildInParallel="false")
    if runtime:
        export_env["RuntimeFrameworkVersion"] = runtime
    run([engine, "--headless", "--path", GAME, "--export-release", "Windows Desktop", target / PROGRAM], export_env)
    stage(target)
    if os.name == "nt":
        log = folder / "export.log"
        run([target / PROGRAM, "--verbose", "--headless", "--audio-driver", "Dummy", "--log-file", log,
             "--fixed-fps", "60", "--quit-after", "20000", "--", "--demo"], env)
        output = log.read_text(encoding="utf8")
        if "ERROR:" in output or "Encore demo complete" not in output:
            raise SystemExit(output[-2400:] or "Player smoke test did not finish")
        print("PASS Windows player demo")


def build(opts):
    engine = Path(shutil.which(opts.engine) or opts.engine).resolve()
    with sandbox() as folder:
        env = prepare(engine, folder)
        if opts.verify or opts.desktop or opts.export or opts.release:
            verify(engine, env, folder, opts.desktop or opts.release)
        if opts.export or opts.release:
            # Build in an empty directory. A failed export leaves the last playable build intact.
            DIST.mkdir(exist_ok=True)
            with TemporaryDirectory(dir=DIST) as scratch:
                fresh = Path(scratch) / "Windows"
                export(engine, opts.export_runtime, env, folder, fresh)
                if WIN.exists():
                    WIN.rename(Path(scratch) / "previous")
                fresh.rename(WIN)
        if opts.release:
            pack("Windows", windows())
            package(DIST / "再来一首-Ubuntu.tar.gz")
            pack("Godot源码", source())
    print("PASS build")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("engine", help="Godot 4.8 .NET console binary")
    parser.add_argument("--verify", action="store_true", help="Run the headless regression suite")
    parser.add_argument("--desktop", action="store_true", help="Use the GPU, including two real clients")
    parser.add_argument("--export", action="store_true", help="Verify, export and smoke-test the Windows player")
    parser.add_argument("--release", action="store_true", help="Run desktop verification and produce all archives")
    parser.add_argument("--export-runtime", help="Optional version of the .NET Windows runtime pack")
    build(parser.parse_args())
