"""Summarises Cheese Monger runs: one row per log, then one row per skill profile.

Usage:  python Tools/bot_report.py                 # the 4 newest bot logs
        python Tools/bot_report.py --last 12
        python Tools/bot_report.py <log files or folders ...>   # tester logs too (profile "human")
Times are game seconds for bots, real seconds for testers. A run with fails > 0 is a bot problem until shown otherwise.
"""
import os
import sys

import cmlogs


def fmt(v, digits=1):
    if v is None:
        return "-"
    if isinstance(v, float):
        return f"{v:.{digits}f}".rstrip("0").rstrip(".") if digits else f"{v:.0f}"
    return str(v)


def table(rows, headers):
    widths = [max(len(h), *(len(r[i]) for r in rows)) if rows else len(h) for i, h in enumerate(headers)]
    lines = ["  ".join(h.ljust(w) for h, w in zip(headers, widths)),
             "  ".join("-" * w for w in widths)]
    lines += ["  ".join(c.ljust(w) for c, w in zip(r, widths)) for r in rows]
    return "\n".join(lines)


def main(args):
    last = 4
    if "--last" in args:
        i = args.index("--last")
        last = int(args[i + 1])
        args = args[:i] + args[i + 2:]
    files = cmlogs.expand(args) if args else cmlogs.newest(last)
    if not files:
        print("No logs found in " + cmlogs.LOG_DIR)
        return 1

    runs = []
    for path in files:
        s = cmlogs.summary(cmlogs.read(path))
        s["file"] = os.path.basename(path)
        runs.append(s)

    rows = []
    for s in runs:
        stars = [fmt(x, 2) for x in s["stars_after"]] + ["-"] * (3 - len(s["stars_after"]))
        rows.append([s["file"], s["profile"], fmt(s["seed"]), s["result"], str(s["rounds"])] + stars[:3] +
                    [f"{s['served']}/{s['perfect']}/{s['timed_out']}", str(s["wasted"]),
                     fmt(s["mean_abs_error_pct"]), fmt(float(s["play_time"] or 0), 0), str(s["fails"])])
    print(table(rows, ["log", "profile", "seed", "result", "rounds", "stars r1", "r2", "r3",
                       "served/perfect/gave up", "wasted", "|err| %", "time s", "fails"]))

    print()
    by_profile = {}
    for s in runs:
        by_profile.setdefault(s["profile"], []).append(s)
    order = ["perfect", "good", "average", "sloppy"]
    rows = []
    for name in sorted(by_profile, key=lambda p: order.index(p) if p in order else 99):
        group = by_profile[name]
        wins = sum(1 for s in group if s["result"] == "won")
        cells = [name, str(len(group)), f"{100 * wins / len(group):.0f}%"]
        for r in range(3):
            vals = [s["stars_after"][r] for s in group if len(s["stars_after"]) > r]
            cells.append(fmt(sum(vals) / len(vals), 2) if vals else "-")
        errs = [s["mean_abs_error_pct"] for s in group if s["mean_abs_error_pct"] is not None]
        cells += [fmt(sum(s["timed_out"] for s in group) / len(group)),
                  fmt(sum(s["wasted"] for s in group) / len(group)),
                  fmt(sum(errs) / len(errs)) if errs else "-",
                  str(sum(s["fails"] for s in group))]
        rows.append(cells)
    print(table(rows, ["profile", "runs", "win rate", "stars r1", "r2", "r3", "gave up/run", "wasted/run",
                       "|err| %", "fails"]))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
