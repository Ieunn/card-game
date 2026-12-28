"""Paired home/away games, always using the project's actual rules and agents."""

import argparse
import collections
from concurrent.futures import ThreadPoolExecutor
import json
from pathlib import Path
from statistics import mean, median
import subprocess
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]


def summarize(rows):
    result = {}
    for r in rows:
        for i, k in enumerate(["l", "r"]):
            side = r[k]
            v = result.setdefault(side, collections.defaultdict(list))
            v["victory"].append(int(r["w"] == i))
            for prop in (
                "behind",
                "b",
                "best",
                "skill",
                "stale",
                "draw",
                "p",
                "d",
                "s",
                "mature",
                "lucky",
                "school",
                "expensive",
                "placed",
                "borrowed",
            ):
                v[prop].append(r[prop][i])
            if r["talents"][i]:
                v["activated"].append(int(r["mature"][i] > 0))
            other = r["r" if i == 0 else "l"]
            v["vs_" + other].append(int(r["w"] == i))
    out = {
        "games": len(rows),
        "first": mean(int(r["first"] == r["w"]) for r in rows),
        "turns": mean(r["turns"] for r in rows),
        "peak": median(max(r["best"]) for r in rows),
        "gap": median(abs(r["score"][0] - r["score"][1]) for r in rows),
        "behind15": mean(r["behind"][r["w"]] >= 15 for r in rows),
        "limit": sum(r["limit"] for r in rows),
        "talents": dict(collections.Counter(t for r in rows for t in r["talents"])),
        "used": dict(
            collections.Counter(t for r in rows for i, t in enumerate(r["talents"]) if r["mature"][i] > 0)
        ),
        "decks": {k: {key: round(mean(values), 4) for key, values in v.items()} for k, v in result.items()},
    }
    return out


def trial_stats(rows, deck):
    return {
        "games": len(rows),
        "trial": deck,
        "wins": sum(game["w"] == 0 for game in rows),
        "win_rate": mean(game["w"] == 0 for game in rows),
        "borrowed_by_rival": mean(game["borrowed"][1] for game in rows),
        "first": mean(game["w"] == game["first"] for game in rows),
        "matchups": {
            key: mean(g["w"] == 0 for g in rows if g["r"] == key) for key in sorted({g["r"] for g in rows})
        },
    }


def simulate(args):
    count = args.pairs
    assert count >= 1 and args.jobs >= 1
    step = 1
    if args.deck:
        if args.mode != "base" or json.loads(args.override):
            raise ValueError("--deck uses the original rules and opponents")
        decks = json.loads((ROOT / "Game/data/sets.json").read_text(encoding="utf8"))
        cards = list(decks[args.deck]["cards"])
        for swap in args.swap:
            before, after = swap.split("=", 1)
            cards[cards.index(before)] = after
        trial = {"id": args.deck, "cards": cards}
        args.override = json.dumps({"trial": trial})
        args.mode = "trial"
        step = len(decks)
    elif args.swap:
        raise ValueError("Pass --deck to test substitutions")
    with TemporaryDirectory() as tmp:
        workers = min(args.jobs, count)

        def run(i):
            start = i * count // workers
            amount = (i + 1) * count // workers - start
            log = Path(tmp) / f"pair{i}.jsonl"
            cmd = [
                args.engine,
                "--headless",
                "--path",
                str(ROOT / "Game"),
                "--script",
                "res://test/arena.gd",
                "--",
                str(amount),
                str(args.start + start * step),
                args.level,
                args.level,
                args.mode,
                str(log),
                args.override,
            ]
            p = subprocess.run(
                cmd,
                stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT,
                encoding="utf8",
                timeout=3600,
                creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
            )
            if p.returncode != 0 or "ERROR" in p.stdout or "ARENA" not in p.stdout:
                raise RuntimeError(p.stdout[:1000])
            return [json.loads(r) for r in log.read_text(encoding="utf8").splitlines()]

        with ThreadPoolExecutor(workers) as pool:
            rows = [item for batch in pool.map(run, range(workers)) for item in batch]
        assert len(rows) == 2 * count
        if args.raw:
            args.raw.write_text("".join(json.dumps(r) + "\n" for r in rows), encoding="utf8")
        report = trial_stats(rows, trial) if args.deck else summarize(rows)
        out = json.dumps(report, indent=2)
        args.out.write_text(out + "\n", encoding="utf8")
        print({k: v for k, v in report.items() if k != "decks"})
        for key, d in report.get("decks", {}).items():
            print(
                key,
                *(
                    round(d[k], 3)
                    for k in ["victory", "best", "b", "stale", "skill", "vs_rush", "vs_late"]
                    if k in d
                ),
            )


if __name__ == "__main__":
    cli = argparse.ArgumentParser()
    cli.add_argument("engine")
    cli.add_argument("out", type=Path)
    cli.add_argument("--raw", type=Path)
    cli.add_argument("--level", default="groove")
    cli.add_argument("--mode", choices=("base", "mirror", "mix", "curve"), default="base")
    cli.add_argument("--start", type=int, default=82432)
    cli.add_argument("--pairs", type=int, default=1024)
    cli.add_argument("--jobs", type=int, default=6)
    cli.add_argument("--override", default="{}")
    cli.add_argument("--deck", help="Focus on one preset, keeping the opponents and paired seeds unchanged")
    cli.add_argument("--swap", action="append", default=[], help="Replace one copy, e.g. --swap kit=jazz")
    simulate(cli.parse_args())
