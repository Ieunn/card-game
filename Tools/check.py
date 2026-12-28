"""Run automated tests and optionally export and start the Windows build."""

import argparse
from contextlib import redirect_stdout
import hashlib
import io
import json
import os
import shutil
from pathlib import Path
import subprocess
import sys
from unittest.mock import patch

import dedicated
from rack import GAME, ROOT, FLAGS, add_args, host, read_log, sandbox, write
from release import PROGRAM, WIN, stage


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
    )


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


def check_runtime_download(folder):
    # Exercise the first-install path, even when CI already has a cached engine.
    payload = b"test runtime"
    target = folder / "engine.zip"
    replies = [io.BytesIO(b"damaged archive"), io.BytesIO(payload)]
    with (
        patch.object(dedicated, "RUNTIME_SHA", hashlib.sha256(payload).hexdigest()),
        patch.object(dedicated.urllib.request, "urlopen", side_effect=replies) as fetch,
        redirect_stdout(io.StringIO()),
    ):
        dest = dedicated.fetch_runtime(target)
    if dest != target or fetch.call_count != 2 or target.read_bytes() != payload:
        raise RuntimeError("Failed to replace the corrupt download with the verified archive")
    print("PASS fresh server download and fallback")


def project(opts):
    inventory()
    cmd = [opts.engine, "--headless", "--path", GAME]
    with sandbox() as folder:
        check_runtime_download(folder)
        env = environment(folder / "profile")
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
                    cmd + ["--script", "res://test/arena.gd", "--", n, 14976, "groove", "groove", mode, output],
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
        run(network, env, "PASS network")
    if opts.export:
        WIN.mkdir(exist_ok=True)
        target = WIN / PROGRAM
        log = run(cmd + ["--export-release", "Windows Desktop", target], os.environ.copy())
        if any(p in log for p in ("res://test/", "res://server/")):
            raise ValueError("Test or server code was exported")
        if not target.exists() or target.stat().st_size < 1_000_000:
            raise RuntimeError("Missing Windows executable")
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
    parser.add_argument("--export", action="store_true")
    parser.add_argument("--package-only", action="store_true")
    args = parser.parse_args()
    if not args.package_only:
        project(args)
    if args.package_only or args.export and sys.platform == "win32":
        packaged(args)
