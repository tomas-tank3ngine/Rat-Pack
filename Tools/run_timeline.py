"""One run, one line per customer: the quick "where did it go wrong" view.

Usage:  python Tools/run_timeline.py <log>     (a bot's autoplay_*.jsonl or a tester's playtest_*.jsonl)
        python Tools/run_timeline.py --newest   (the newest bot log)
"""
import os
import sys

import cmlogs


def num(v, digits=0):
    if v is None:
        return "-"
    return f"{v:.{digits}f}"


def main(args):
    if not args:
        print(__doc__)
        return 1
    path = cmlogs.newest(1)[0] if args[0] == "--newest" else args[0]
    events = cmlogs.read(path)
    s = cmlogs.summary(events)
    print(f"{os.path.basename(path)}  profile {s['profile']}  result {s['result']}  fails {s['fails']}")
    print()
    print(f"{'t':>6}  {'rnd':>3}  {'rat':<10} {'flavour':<8} {'want g':>6} {'served g':>8} {'err %':>6}  "
          f"{'rating':<9} {'stars':>5} {'patience':>8} {'binned':>6}")
    for c in cmlogs.customers(events):
        if c["outcome"] == "timeout":
            served, rating = "-", "gave up"
        elif c["outcome"] == "served":
            served = num(c["grams"])
            rating = c["rating"] + ("" if c.get("flavour_match", True) else "*")
        else:
            served, rating = "-", "(open)"
        print(f"{num(c['t'], 1):>6}  {c['round']:>3}  {str(c['rat']):<10} {str(c['flavour']):<8} {num(c['want']):>6} "
              f"{served:>8} {num(c['error_pct'], 1):>6}  {rating:<9} {num(c['stars'], 2):>5} "
              f"{num(c['patience_left'], 1):>8} {c['binned']:>6}")
    print()
    print("* = wrong flavour.  Times are game seconds for bots, real seconds for testers.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
