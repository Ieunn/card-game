"""Build the client and server. Pass --export to produce the Windows client."""

import argparse
import os
from pathlib import Path
import shutil
import subprocess
from xml.sax.saxutils import quoteattr

from rack import environment, GAME, ROOT, FLAGS, sandbox
from release import PROGRAM, WIN, stage


def run(args, env):
    print(*args, flush=True)
    result = subprocess.run(
        args, cwd=ROOT, env=env, creationflags=FLAGS,
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, encoding="utf8", errors="replace",
    )
    if result.returncode or "ERROR:" in result.stdout:
        raise SystemExit(result.stdout or f"Exit code {result.returncode}")


def build(opts):
    with sandbox() as folder:
        env = environment(folder / "profile")
        # Resolve the editor's SDK even on a machine that has never restored a Godot project.
        engine = Path(shutil.which(opts.engine) or opts.engine).resolve()
        packages = engine.parent / "GodotSharp/Tools/nupkgs"
        if packages.is_dir():
            config = folder / "profile" / ("NuGet" if os.name == "nt" else ".nuget/NuGet")
            config.mkdir(exist_ok=True, parents=True)
            (config / "NuGet.Config").write_text(
                "<configuration><packageSources><clear/>"
                f'<add key="godot" value={quoteattr(str(packages))}/>'
                "</packageSources></configuration>\n",
                encoding="utf8",
            )
        for project in ["Server/EncoreServer.csproj", "Game/Encore.csproj"]:
            run(["dotnet", "build", project, "--disable-build-servers", "-m:1", "-v", "minimal"], env)
        run([opts.engine, "--headless", "--path", GAME, "--import"], env)
    if opts.export:
        WIN.mkdir(exist_ok=True)
        export_env = os.environ.copy()
        if opts.export_runtime:
            export_env["RuntimeFrameworkVersion"] = opts.export_runtime
        run(
            [opts.engine, "--headless", "--path", GAME, "--export-release", "Windows Desktop", WIN / PROGRAM],
            export_env,
        )
        stage(WIN)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("engine", help="Godot 4.8 .NET console binary")
    parser.add_argument("--export", action="store_true")
    parser.add_argument("--export-runtime", help="Optional runtime pack version for the Windows export only")
    build(parser.parse_args())
