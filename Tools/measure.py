"""Validate paired game logs and build the offline playtest report."""

import argparse
from collections import Counter
import json
from math import sqrt
from pathlib import Path
from statistics import mean, variance

from rack import ROOT, GAME, read_log
from tournament import summarize


def table(name):
    return json.loads(read_log(GAME / "data" / f"{name}.json"))


def validated(raw, decks, signature, start, level, mode):
    games = [json.loads(line) for line in read_log(raw).splitlines()]
    if not games or len(games) % (len(decks) ** 2 * 2):
        raise ValueError("Expected a full number of rounds of paired matchups")
    for i, g in enumerate(games):
        j = i // 2 + start
        expected = {
            "build": signature,
            "mode": mode,
            "modified": False,
            "levels": [level, level],
            "seed": j * 17 + 961,
            "first": i % 2,
            "limit": 0,
            "l": decks[j % len(decks)],
            "r": decks[(j // len(decks)) % len(decks)],
        }
        if g["w"] not in (0, 1) or any(g.get(k) != value for k, value in expected.items()):
            raise ValueError(f"Invalid {mode} pair at line {i+1}")
    return games


def comparison(left, alternate, decks):
    # One sample is a seed played in both orders. Keep the matchup mix fixed.
    pairs = {l: {r: [] for r in decks} for l in decks}
    if len(left) != len(alternate):
        raise ValueError("Both logs must have the same number of games")
    for i in range(0, len(left), 2):
        a, b = left[i], alternate[i]
        if a["leads"] != b["leads"]:
            raise ValueError("Replacement changed the lead singer")
        wins = tuple(sum(game["w"] == 0 for game in group[i : i + 2]) for group in [left, alternate])
        pairs[a["l"]][a["r"]].append(wins)

    def summarize_groups(groups):
        base = sum(x for group in groups for x, _ in group)
        changed = sum(y for group in groups for _, y in group)
        count = 2 * sum(map(len, groups))
        row = {
            "games": count,
            "original": base / count,
            "replaced": changed / count,
            "difference": (base - changed) / count,
        }
        if all(len(group) >= 2 for group in groups):
            error = sum(variance((x - y) / 2 for x, y in group) / len(group) for group in groups)
            row["paired_se"] = sqrt(error) / len(groups)
        return row

    total = summarize_groups([pair for row in pairs.values() for pair in row.values()])
    total["decks"] = {name: summarize_groups(list(row.values())) for name, row in pairs.items()}
    return total


def collect(raw, start, level, curve=None):
    decks = list(table("sets"))
    signature = next(iter(table("feature").values()))["signature"]
    games = validated(raw, decks, signature, start, level, "base")
    results = summarize(games)
    results["start"] = start
    results["level"] = level
    results["decks"] = {key: results["decks"][key] for key in decks}
    results["cards"] = len(table("cards"))
    results["signature"] = signature
    results["rounds"] = sorted(Counter(g["turns"] for g in games).items())
    results["placement_games"] = mean(sum(g["placed"]) > 0 for g in games)
    results["mean_expensive"] = mean(sum(g["expensive"]) for g in games) / 2
    results["games_with_randomness"] = mean(sum(g["lucky"]) > 0 for g in games)
    results["stalls"] = sum(sum(g["stale"]) for g in games)
    if curve:
        alt = validated(curve, decks, signature, start, level, "curve")
        results["control"] = comparison(games, alt, decks)
    return results


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("raw", type=Path, help="JSONL produced with tournament.py --mode base")
    parser.add_argument("--curve", type=Path, help="Same seed range from --mode curve")
    parser.add_argument("--out", type=Path, default=ROOT / "Report/evidence.json")
    parser.add_argument("--start", type=int, required=True)
    parser.add_argument("--level", default="groove")
    args = parser.parse_args()
    data = collect(args.raw, args.start, args.level, args.curve)
    args.out.write_text(json.dumps(data, indent=2) + "\n", encoding="utf8")
    print("Validated", data["games"], "games", data["signature"])
    if "control" in data:
        print("Matched comparison", data["control"])
