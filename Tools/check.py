"""Run automated tests and optionally export and start the Windows build."""

import argparse
import json
import os
import shutil
from pathlib import Path
import subprocess
import sys
from xml.sax.saxutils import quoteattr

from rack import environment, GAME, ROOT, FLAGS, add_args, host, read_log, sandbox, write
from release import PROGRAM, RUNTIME, WIN, stage


def run(args, env, expected="", timeout=900, cwd=ROOT):
    proc = subprocess.run(
        list(map(str, args)),
        cwd=cwd,
        env=env,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        encoding="utf8",
        errors="replace",
        timeout=timeout,
        creationflags=FLAGS,
    )
    output = proc.stdout
    if proc.returncode or "ERROR:" in output or "FAILED " in output or expected not in output:
        start = max(output.find("ERROR:") - 30, 0)
        raise RuntimeError(
            f"{args[0]} exited {proc.returncode}, expected {expected}\n"
            + output[start : start + 700]
            + "\n"
            + output[-680:]
        )
    print(
        "\n".join(
            line
            for line in output.splitlines()
            if line.startswith(("PASS", "EDGES", "ARENA", "Encore ", "PERFORMANCE"))
        ),
        flush=True,
    )
    return output


def inventory():
    def table(name):
        return json.loads(read_log(GAME / "data" / f"{name}.json"))

    names = [d["art"] for d in table("cards").values()]
    names.extend(lead["portrait"] for lead in table("show")["leads"].values())
    names += [
        "stage",
        "rooftops",
        "headliner",
        "recordshop",
        "airwave",
        "backstage",
        "crash",
        "paint",
        "streak",
        "tear",
        "swipe",
        "type_training",
        "type_online",
        "type_collection",
        "type_store",
        "type_win",
        "type_loss",
        "type_loud",
        "type_final",
    ]
    for font in ("ZCOOLKuaiLe-Regular.ttf", "Bangers-Regular.ttf", "NotoSansSC.ttf"):
        if not (GAME / "assets/fonts" / font).is_file():
            raise FileNotFoundError(font)
    names.extend(lead["portrait"] + "_live" for lead in table("show")["leads"].values())
    for bundle in table("shop")["packs"].values():
        names.extend(bundle["art"].values())
        if bundle["type"] == "outfit":
            names.extend(name + "_live" for name in bundle["art"].values())
    for key in names:
        if not (GAME / "assets/art" / f"{key}.webp").is_file():
            raise FileNotFoundError(key)
    for key in table("mix")["clips"]:
        if not (GAME / "assets/sound" / f"{key}.ogg").is_file():
            raise FileNotFoundError(key)
    if table("en").keys() != table("zh_CN").keys():
        raise ValueError("Translation keys do not match")
    print("PASS inventory", len(set(names)), "images", len(table("mix")["clips"]), "audio clips")


def build(opts, folder, env):
    # Resolve the editor's SDK even on a machine that has never restored a Godot project.
    engine = Path(shutil.which(opts.engine) or opts.engine).resolve()
    packages = engine.parent / "GodotSharp/Tools/nupkgs"
    if packages.is_dir():
        home = folder / "profile"
        config = home / ("NuGet" if os.name == "nt" else ".nuget/NuGet")
        config.mkdir(exist_ok=True, parents=True)
        (config / "NuGet.Config").write_text(
            "<configuration><packageSources><clear/>"
            f'<add key="godot" value={quoteattr(str(packages))}/>'
            "</packageSources></configuration>\n",
            encoding="utf8",
        )
    projects = ["Game/Encore.csproj"]
    if not opts.build_only:
        projects.insert(0, "Tests/Encore.Tests.csproj")
    for project in projects:
        run(["dotnet", "build", project, "--disable-build-servers", "-m:1", "-v", "minimal"], env)
    if opts.build_only:
        return
    run(["dotnet", ROOT / "Tests/bin/Debug/net10.0/Encore.Tests.dll"], env, "PASS server")
    if not opts.server and not opts.remote:
        opts.server = ROOT / "Server/bin/Debug/net10.0/EncoreServer.dll"


def project(opts):
    if not opts.build_only:
        inventory()
    cmd = [opts.engine, "--headless", "--path", GAME]
    with sandbox() as folder:
        env = environment(folder / "profile")
        build(opts, folder, env)
        if opts.build_only:
            run(cmd + ["--import"], env)
            print("PASS Godot .NET build and import")
            return
        run([sys.executable, ROOT / "Tools/test_dedicated.py"], env, "OK")
        print("PASS dedicated server packaging")
        run(cmd + ["--import"], env)
        for name, phrase, extra in (
            ("suite", "PASS rules", ["release"]),
            ("proofs", "PASS recordings", []),
            ("protocol", "PASS protocol", []),
            ("lettering", "PASS typography", []),
            ("visual", "PASS collection", []),
            ("design", "PASS screens", []),
            ("design", "PASS screens", ["en", "still"]),
            ("roundtrip", "PASS input", []),
            ("roundtrip", "PASS input", ["en"]),
            ("offline", "PASS offline", []),
            ("reload", "PASS release", []),
            ("stills", "PASS placements", []),
        ):
            print("Running", name, *extra, flush=True)
            run(cmd + ["--fixed-fps", "30", "--script", f"res://test/{name}.gd", "--", *extra], env, phrase)
        for index in range(len(json.loads(read_log(GAME / "data/feature.json")))):
            run(
                cmd + ["--fixed-fps", "30", "--script", "res://test/capture.gd", "--", index],
                env,
                "PERFORMANCE",
            )
        if opts.games:
            for mode in ("base", "mix"):
                n = max(1, (opts.games + 3) // 4)
                output = folder / f"{mode}.jsonl"
                run(
                    cmd
                    + ["--script", "res://test/arena.gd", "--", n, 14976, "groove", "groove", mode, output],
                    env,
                    f"ARENA {2*n} games",
                )
                games = [json.loads(row) for row in read_log(output).splitlines()]
                if len(games) != n * 2 or any(
                    g["limit"] or g["w"] not in (0, 1) or g["first"] != i % 2 for i, g in enumerate(games)
                ):
                    raise ValueError("Incomplete pair or effect limit reached")
        network = [sys.executable, ROOT / "Tools/network.py", opts.engine]
        if opts.remote:
            network += ["--remote", opts.remote]
        elif opts.tls:
            network += ["--tls", opts.tls]
        if opts.server:
            network += ["--server", opts.server]
        run(network, env, "PASS network")
    if opts.export:
        WIN.mkdir(exist_ok=True)
        target = WIN / PROGRAM
        export_env = os.environ.copy()
        if opts.export_runtime:
            export_env["RuntimeFrameworkVersion"] = opts.export_runtime
        log = run(cmd + ["--export-release", "Windows Desktop", target], export_env)
        if any(p in log for p in ("res://test/", "res://server/")):
            raise ValueError("Test or server code was exported")
        if not target.exists() or target.stat().st_size < 1_000_000:
            raise RuntimeError("Missing Windows executable")
        if not (WIN / RUNTIME / "Encore.Rules.dll").is_file():
            raise RuntimeError("Missing shared rules in export")
        print("PASS export", target, target.stat().st_size)


def packaged(opts):
    with sandbox() as temp:
        folder = temp / "package"
        env = environment(temp / "profile")
        stage(folder)
        config = folder / "data/online.json"
        with host(opts, temp) as loopback:
            server = json.loads(read_log(loopback))
            write(config, server)
            trust = server.get("trust", "")
            if trust and trust == Path(trust).name and trust.endswith(".crt"):
                pin = loopback.parent / trust
                if pin.is_file():
                    shutil.copyfile(pin, config.parent / trust)
            path = folder / PROGRAM
            base = [path, "--verbose", "--headless"]
            run(
                base + ["--max-fps", "36", "--quit-after", "320"],
                env,
                "Encore gateway ready",
                timeout=90,
                cwd=folder,
            )
            user = temp / "profile" / "OneMoreSongMixtape"
            primary = (user / "tour.json").read_bytes()
            run(
                base + ["--max-fps", "36", "--quit-after", "288", "--", "--profile", "2"],
                env,
                "Encore gateway ready",
                timeout=90,
                cwd=folder,
            )
            if not (user / "tour-2.json").exists() or (user / "tour.json").read_bytes() != primary:
                raise RuntimeError("Two local players must have independent saves")
            print("PASS independent profiles")
            run(
                base + ["--fixed-fps", "15", "--quit-after", "4000", "--", "--demo"],
                env,
                "Encore demo complete",
                timeout=120,
                cwd=folder,
            )
            print("PASS package")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    add_args(parser)
    parser.add_argument("--games", type=int, default=0, help="Opt in to AI match simulations")
    task = parser.add_mutually_exclusive_group()
    task.add_argument("--export", action="store_true")
    task.add_argument("--build-only", action="store_true", help="Compile and import only the Godot client")
    parser.add_argument("--export-runtime", help="Optional runtime pack version for the Windows export only")
    task.add_argument("--package-only", action="store_true")
    args = parser.parse_args()
    if not args.package_only:
        project(args)
    if args.package_only or args.export and sys.platform == "win32":
        packaged(args)
