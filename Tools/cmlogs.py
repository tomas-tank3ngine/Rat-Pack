"""Reads Cheese Monger playtest logs (JSON Lines, one event per line). Shared by bot_report.py and run_timeline.py.

Logs live in %USERPROFILE%\\AppData\\LocalLow\\Rat Pack\\CheeseMonger\\playtests:
playtest_<ID>.jsonl from real players, autoplay_<ID>.jsonl from bots. Event list: .claude/skills/playtest-bots/events.md
"""
import glob
import json
import os

LOG_DIR = os.path.join(os.path.expanduser("~"), "AppData", "LocalLow", "Rat Pack", "CheeseMonger", "playtests")


def read(path):
    """All events in a log, in order. Skips lines that don't parse (a killed run can leave half a line)."""
    events = []
    with open(path, encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if not line:
                continue
            try:
                events.append(json.loads(line))
            except json.JSONDecodeError:
                pass
    return events


def newest(n, prefix="autoplay_", folder=LOG_DIR):
    """The n most recently written logs with this prefix, oldest first."""
    files = glob.glob(os.path.join(folder, prefix + "*.jsonl"))
    files.sort(key=os.path.getmtime)
    return files[-n:] if n > 0 else []


def expand(args):
    """Files as given; folders become every log inside them."""
    files = []
    for a in args:
        if os.path.isdir(a):
            found = glob.glob(os.path.join(a, "autoplay_*.jsonl")) + glob.glob(os.path.join(a, "playtest_*.jsonl"))
            files += sorted(found, key=os.path.getmtime)
        else:
            files.append(a)
    return files


def customers(events):
    """One row per rat that reached the counter: what it wanted and what happened."""
    rows = []
    rnd = 0
    cur = None
    for e in events:
        n = e.get("e")
        if n == "round_start":
            rnd = e.get("round", rnd)
        elif n == "rat_arrive":
            cur = {"t": e.get("t"), "round": rnd, "rat": e.get("rat"), "flavour": e.get("flavour"),
                   "want": e.get("want_grams"), "grams": None, "error_pct": None, "rating": None,
                   "stars": None, "patience_left": None, "binned": 0, "outcome": "unfinished"}
            rows.append(cur)
        elif cur is None:
            continue
        elif n == "bin":
            cur["binned"] += e.get("slices", 0)
        elif n == "serve":
            cur.update(grams=e.get("grams"), error_pct=e.get("error_pct"), rating=e.get("rating"),
                       stars=e.get("stars"), patience_left=e.get("patience_left"), outcome="served",
                       flavour_match=e.get("flavour_match"))
            cur = None
        elif n == "timeout":
            cur.update(stars=e.get("stars"), outcome="timeout", patience_left=0)
            cur = None
    return rows


def summary(events):
    """One run's numbers for the report."""
    header = next((e for e in events if e.get("e") == "header"), {})
    start = next((e for e in events if e.get("e") == "autoplay_start"), None)
    if header.get("autoplay") or start:
        profile = header.get("bot_profile") or (start or {}).get("profile") or "?"
    else:
        profile = "human"

    serves = [e for e in events if e.get("e") == "serve"]
    errors = [abs(e["error_pct"]) for e in serves if isinstance(e.get("error_pct"), (int, float))]
    game_end = next((e for e in events if e.get("e") == "game_end"), None)
    result_ev = next((e for e in events if e.get("e") == "autoplay_result"), None)
    if result_ev:
        result = result_ev.get("reason")
    elif game_end:
        result = "won" if game_end.get("won") else "lost"
    elif any(e.get("e") == "quit" for e in events):
        result = "quit"
    else:
        result = "unfinished"

    rounds = [e.get("round", 0) for e in events if e.get("e") == "round_start"]
    return {
        "profile": profile,
        "seed": header.get("bot_seed", (start or {}).get("seed")),
        "result": result,
        "rounds": max(rounds) if rounds else 0,
        "stars_after": [e.get("stars") for e in events if e.get("e") == "round_end"],
        "served": len(serves),
        "perfect": sum(1 for e in serves if e.get("rating") == "Perfect"),
        "timed_out": sum(1 for e in events if e.get("e") == "timeout"),
        "wasted": sum(e.get("slices", 0) for e in events if e.get("e") == "bin"),
        "mean_abs_error_pct": round(sum(errors) / len(errors), 1) if errors else None,
        "play_time": game_end.get("play_time") if game_end else (events[-1].get("t") if events else 0),
        "fails": sum(1 for e in events if e.get("e") == "autoplay_fail"),
    }
