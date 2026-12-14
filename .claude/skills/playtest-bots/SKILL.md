---
name: playtest-bots
description: Use when checking balance or difficulty in Cheese Monger - after changing a RoundConfigSO, patience, order sizes, star penalties or rat counts, when asked to simulate playtests or run the autoplay bots, when asked whether the game is too easy or hard or which round is hard, or when reading playtest_*.jsonl or autoplay_*.jsonl logs.
---

# Simulated playtests for Cheese Monger

## Overview
Two things answer "is this tuning right": the **autoplay bot** (the real Windows build, headless, sped up, at four
skill levels) and the **event logs** that bots and real testers both write.
Core principle: **a bot number is a finding about the bot until you've ruled the bot out.** The bot doesn't aim
the knife (it calls `CutSlices(n)`), and its skill profiles are guesses, not measurements.

Commands run from the project root in PowerShell. Log folder:
`%USERPROFILE%\AppData\LocalLow\Rat Pack\CheeseMonger\playtests\`. Events and fields: [events.md](events.md).

## Workflow

1. **Build** (a minute or two): `.\Tools\build_win.ps1`. It refuses while the Unity editor has the project open:
   ask the user to close Unity. Never close it yourself. Rebuild after every tuning or code change.
2. **Run bots** (~20 s for 12 runs at speed 10): `.\Tools\run_bots.ps1` (perfect, good, average, sloppy; 3 each).
   Options: `-Profiles average -Count 5`, `-Speed 20`, `-Games 2`, `-Minutes 30`. It prints `bot_report.py`'s
   per-run table and per-profile summary (win rate, stars after each round, gave up, wasted slices, |error|).
3. **Check the bot before the game:**
   - Any `fails` > 0: read those lines (`autoplay_fail what=...`). `stuck` or `cut_refused` = fix CMAutoPlay
     first; don't report those runs. `no_wheel` = every wheel ran dry, which is a game finding.
   - `perfect` must win every run with nothing given up. A non-Perfect serve from it means a wheel ran short
     (look for short `grams` with `flavour_match:true`, or `fallback:true` decisions): that's the game, not the bot.
4. **Find where a run went wrong:** `python Tools\run_timeline.py <log>` (or `--newest`): one line per customer
   (round, rat, wanted / served grams, error, rating, stars after, patience left, binned slices).
5. **Compare with real testers:** `python Tools\bot_report.py <folder or playtest_*.jsonl files>` (profile
   `human`). If testers give up far more or less than `average`, the profiles need retuning before the bot
   numbers mean anything (CMBotProfile.cs).
6. **Clean up:** delete only autoplay_*.jsonl logs you made for debugging. **Never delete `playtest_*` logs**
   (real testers) unless the user says so.

## Bot trouble vs game trouble
| Sign | Usually |
|---|---|
| `autoplay_fail stuck` / `cut_refused` | the bot |
| perfect loses or gives up | the bot (or a broken build): check the timeline |
| short serves from the right cheese late in a round | the game: one 32-slice wheel per flavour ran low |
| every profile wins easily | the game is easy for these profiles; say so, and say profiles are guesses |
| sloppy and average look the same | profiles too close, or patience too generous to separate them |

## Reporting
Give the per-profile table, which round is hard (stars after each round, who gives up where) and the evidence
(timeline lines). Then the caveats, every time: profiles are starting guesses, the bot doesn't aim the knife or
read the scale's tilt, and it can't judge fun, clarity or knife feel. Propose tuning changes; never change
RoundConfigSO / patience / penalties without the user agreeing.

## Tests
`CMLogTests`, `CMLogGameTests`, `CMAutoPlayTests`, `CMAutoPlayGameTests` (Unity, see CLAUDE.md) and
`python Tools\test_tools.py` (the Python tools, on `Tools/testdata/sample_autoplay.jsonl`).
