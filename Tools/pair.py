"""Exercise two independent desktop clients through real Controls and pointer events."""

import argparse
from pathlib import Path
import re
import subprocess
import time

from rack import add_args, environment, GAME, host, read_log, ROOT, sandbox, FLAGS


def play(cli, folder):
    out = cli.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    (out / "enlisted").unlink(missing_ok=True)
    startup = None
    if FLAGS:
        startup = subprocess.STARTUPINFO()
        startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
        startup.wShowWindow = subprocess.SW_HIDE
    with host(cli, folder) as config:
        peers = []
        try:
            for side in range(2):
                log = out / f"client{side}.log"
                args = [
                    cli.engine,
                    "--path",
                    str(GAME),
                    "--disable-vsync",
                    "--max-fps",
                    "100",
                    "--resolution",
                    "1600x900",
                    "--audio-driver",
                    "Dummy",
                    "--fixed-fps",
                    "30",
                    "--script",
                    "res://test/pair.gd",
                    "--log-file",
                    str(out / f"godot{side}.log"),
                    "--",
                    str(config),
                    str(side),
                    str(folder / f"profile{side}.json"),
                    str(out),
                ]
                if cli.film:
                    args.append("film")
                    if side == 0:
                        args[1:1] = ["--write-movie", str(out / "match.avi")]
                if cli.resign:
                    args.append("resign")
                with log.open("w", encoding="utf8") as stream:
                    peers.append(
                        subprocess.Popen(
                            args,
                            env=environment(folder / f"user{side}"),
                            stdout=stream,
                            stderr=subprocess.STDOUT,
                            creationflags=FLAGS,
                            startupinfo=startup,
                        )
                    )
            deadline = time.monotonic() + 185
            while time.monotonic() < deadline:
                status = [p.poll() for p in peers]
                if any(status) or all(n is not None for n in status):
                    break
                if any("ERROR:" in read_log(out / f"client{i}.log") for i in range(2)):
                    break
                time.sleep(0.5)
        finally:
            for p in peers:
                if p.poll() is None:
                    p.terminate()
                p.wait(12)
        finals = []
        for i, peer in enumerate(peers):
            log = read_log(out / f"client{i}.log")
            print(log[-950:])
            result = re.search(r"PAIR FINISH \d+ (\d+) (\d+) (\d+)", log)
            if result and not peer.returncode and "ERROR:" not in log:
                finals.append(tuple(map(int, result.groups())))
        if len(finals) != 2 or finals[0] != (finals[1][1], finals[1][0], 1 - finals[1][2]):
            raise RuntimeError("The two match results did not agree")
        if not cli.resign and "RETURNED" not in read_log(out / "client0.log"):
            raise RuntimeError("Reconnect was not exercised")
        print("PASS desktop", finals)


if __name__ == "__main__":
    cli = argparse.ArgumentParser()
    add_args(cli)
    cli.add_argument("--out", type=Path, default=ROOT / ".runs/match")
    cli.add_argument("--resign", action="store_true")
    cli.add_argument("--film", action="store_true", help="Record player 1 to match.avi")
    with sandbox() as tmp:
        play(cli.parse_args(), tmp)
