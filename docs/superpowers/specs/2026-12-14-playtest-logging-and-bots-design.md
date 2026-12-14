# Playtest logging and autoplay bots: design

Status: approved 2026-12-14 (short design approved in conversation, then this written doc reviewed and approved).
Prior art: ClownTown's setup (CTLog, CTAutoPlay, Tools/run_bots.ps1, bot_report.py, the playtest-bots skill).
This copies its shape and its rules, not its code.

## Why

Cheese Monger now has a full loop (three rounds, stars, patience, knife cutting, waste) and balancing it by
hand-playing is slow and anecdotal. We want two things:

1. **A record of what happened in a run**, for real testers and for us: every rat, cut, serve, bin and
   timeout, so "round 2 felt hard" becomes "round 2 had 3 timeouts and the average weight error doubled".
2. **Bots that play the real game fast**, at a few skill levels, so a tuning change (patience, order sizes,
   star penalties, number of rats) can be checked in minutes: does a good player win, does a sloppy player
   lose, and in which round.

Success: after changing a RoundConfigSO, one command runs a batch of bots and prints a table of win rate,
stars after each round, timeouts, waste and weight error per skill profile.

## Goals

- One JSON Lines log file per run, written by the real game, for testers and bots alike.
- A headless autoplay bot with skill profiles, driving the game through its own methods.
- A runner script and a report script.
- A project skill (`.claude/skills/playtest-bots/`) so later sessions use all this correctly.

## Non-goals

- **No aiming bot.** The bot calls `CutSlices(n)` instead of moving a mouse over the wheel; it tests the rules
  and pacing, not the knife UI. Knife feel is for humans.
- **No web-build log download (for now).** In a WebGL build `Application.persistentDataPath` is the
  browser's storage, so testers can't hand us the file. The logger still runs there (and never breaks the
  game); a "download log" button is a separate follow-up. Testers who want to send logs play a Windows build.
- No economy model script (ClownTown's `econ_model.py`): Cheese Monger's maths is per-serve and small; bots
  are cheap enough. Revisit if bot batches get slow.
- No tuning changes. Bots produce evidence; numbers change only after the user agrees.

## Anti-goals

- Logging that can break or slow the game (file errors are caught and logging turns off).
- Bot runs mixing with tester logs (separate file prefixes).
- Gameplay code bent around the bot: the bot uses the same public methods the UI buttons call. If it needs a
  hook the game lacks, add a small public method the UI could use too.

## Approaches considered

| | Approach | Trade-off |
|---|---|---|
| A (chosen) | Port ClownTown's design: static logger with one-line calls at the source, bot as a MonoBehaviour enabled by command-line flags, headless Windows build, PowerShell runner, Python report. | Proven in the sibling project; the user already reads its reports. Needs a Windows build per tuning change (a minute or two). |
| B | Bots as Unity play-mode tests in the editor (like the existing smoke tests), at high time scale. | No build step, but one run at a time, Unity must be closed for batch runs, and the test runner's domain reloads make long runs fragile. Kept only as the bot's own smoke test. |
| C | Analytics package (Unity Analytics or similar). | Network, accounts, privacy prompts; overkill for a jam game. |

## Design

### 1. Event log: `CMLog` (Assets/_Scripts/Playtest/CMLog.cs)

- Static class. `CMLog.Event(string name, params object[] fieldsAndValues)` writes one line:
  `{"t":12.3,"e":"serve","rat":"Jerry","grams":110,"want":100,...}`. Values are strings, numbers or bools;
  hand-written JSON with InvariantCulture (no JSON library). Strings are escaped (quotes, backslashes).
- `t` = real seconds since the run started for testers; game seconds (`Time.timeAsDouble`) when the bot runs,
  because the bot speeds time up.
- File: `<persistentDataPath>/playtests/playtest_<ID>.jsonl` for humans, `autoplay_<ID>.jsonl` for bots.
  ID is 6 characters from an unambiguous alphabet (no 0/O/1/I/L). AutoFlush on, so a crash keeps the end.
- First line `header`: build version (Application.version), session ID, date, OS, screen, unity version,
  platform, autoplay (bool) and the bot's settings when it is one.
- A `snapshot` line every 10 seconds of run time: round, stars, rats left in the queue, current rat's patience,
  current view.
- `Init()` runs once when CheeseShop's RoundManager starts a game (each Play / each "Play again" is a new
  session); `Close()` on game end and on application quit. Every call is wrapped so a failure logs one
  warning and disables the logger.
- A static `Logged` event fires for every line (cheap; lets the bot and future tutorial code listen).

Events (each a one-line call where the thing already happens):

| Event | Fields | Where |
|---|---|---|
| header | see above | CMLog.Init |
| round_start | round, rats, patience, stars | RoundManager.LoadRoundSettings / StartNextRound |
| rat_arrive | rat, flavour, want_grams, want_slices, patience | when a rat reaches the counter (RatIntro) |
| view | to (counter / cheese1 / cheese2 / cheese3) | RoundManager.ChangeCameraView |
| cut | cheese, flavour, slices, grams, want_grams, left_in_wheel | CheeseController.CutSlices (success) |
| cut_refused | reason (no_customer / piece_on_scale / empty_wheel) | CheeseController.CutSlices (refusal) |
| bin | cheese, slices | CheeseController.BinPiece |
| serve | rat, cheese, flavour_match, grams, want_grams, error_pct, rating, star_delta, stars, patience_left, tip | RoundManager.CompleteServe |
| timeout | rat, want_grams, stars | RoundManager.CheckCurrentRatPatience |
| round_end | round, served, perfect, timed_out, wasted, stars | RoundManager.EndRound |
| game_end | won, rounds_played, served, perfect, timed_out, wasted, stars, play_time | RoundManager.EndGame |
| quit | round, stars, play_time | Application quit mid-game |

The list lives in `.claude/skills/playtest-bots/events.md`; the code is the source of truth
(`grep -rho 'CMLog.Event("[a-z_]*"' Assets/_Scripts` lists them).

### 2. Autoplay bot: `CMAutoPlay` (Assets/_Scripts/Playtest/CMAutoPlay.cs)

- Off unless the game is started with `-autoplay`. Flags:
  `-autoplay [perfect|good|average|sloppy]` (default average), `-autoplay-speed <time scale, default 10>`,
  `-autoplay-seed <int>`, `-autoplay-games <n, default 1>` (play again n times in one process, one log per
  game), `-autoplay-minutes <cap, default 30 game minutes>`.
- `CMAutoPlay.Active` (static) is true for the whole process. A bootstrap
  (`[RuntimeInitializeOnLoadMethod]`) reads the flags, creates the bot object (DontDestroyOnLoad), sets
  `Time.timeScale`, and loads CheeseShop directly, skipping the main menu.
- The bot reads game state only through public members (RoundManager, CheeseController, RatController) and
  acts only through methods the UI calls: `ViewCheese1/2/3`, `ViewCounter`, `CutSlices`, `ConfirmCut`,
  `BinPiece`, and the round-summary "Next round" path (`StartNextRound`). If a needed one isn't public, it is
  made public, not reflected into.
- Each customer: wait for `CanServe`, "think" (reaction delay), pick a cheese, look at it, cut, maybe bin and
  recut, serve. Every decision is logged as `autoplay_*` lines so a strange result can be traced.

Skill profiles (my starting guesses, tuned against real tester logs later):

| Profile | Reaction delay (s) | Picks wrong flavour | Slice error | Bins a cut when off by |
|---|---|---|---|---|
| perfect | 1 | never | 0 | never needed |
| good | 2-4 | 5% | normal, sd 1 slice | ≥ 3 slices, if patience > 40% |
| average | 3-6 | 15% | normal, sd 2 slices | ≥ 4 slices, if patience > 50% |
| sloppy | 5-10 | 30% | normal, sd 4 slices | never |

"Slice error" is added to the requested slice count, rounded, and clamped to 1..what's left. Delays are game
seconds, so they eat patience exactly as a human's would.

- Bot-only lines: `autoplay_start` (profile, speed, seed, games), `autoplay_decision` (rat, chose_cheese,
  intended_slices, error), `autoplay_fail` (what: e.g. cut_refused, no_wheel, stuck), `autoplay_result`
  (reason: won / lost / time_cap / stuck).
- Stuck guard: if no serve, timeout or round change happens for 120 game seconds, log `autoplay_fail stuck`
  and end the game. `autoplay_fail` lines mean "fix the bot before trusting the run" (same rule as ClownTown).
- When all games are done (or on the time cap) the bot calls `Application.Quit()`.

### 3. Tools (Tools/)

- `Tools/build_win.ps1`: stops with a message if Unity has the project open (it never closes Unity), else builds
  `Builds/Win64/CheeseMonger.exe` with `Unity.exe -batchmode -quit -buildWindows64Player`. `Builds/` is added
  to .gitignore.
- `Tools/run_bots.ps1 -Profiles perfect,good,average,sloppy -Count 3 -Speed 10`: starts the build headless
  (`-batchmode -nographics`) once per profile x count, in parallel, each with its own seed; waits; runs the
  report on the newest N logs.
- `Tools/bot_report.py [--last N | files...]`: one row per log: profile, result, rounds reached, stars after
  each round, served / perfect / timed out, slices wasted, mean absolute weight error, play time, autoplay_fail
  count. Then a summary per profile: win rate, mean stars per round. Also accepts tester logs (profile
  "human").
- `Tools/run_timeline.py <log>`: one run, one line per customer: round, rat, want, served grams, error,
  rating, stars after, patience left, binned slices. The quick "where did it go wrong" view.

### 4. Project skill (.claude/skills/playtest-bots/)

`SKILL.md`, shaped like ClownTown's: when to use it, the workflow (build, run bots, check the bot before the
game, read the timeline, compare to tester logs), how to tell bot trouble from game trouble, reporting rules
with caveats (profiles are guesses, bots don't judge fun or the knife feel), and "never delete tester logs".
`events.md`: the table above, kept current.

### 5. Tests

- EditMode: `CMLog` line format (escaping, invariant numbers, field order), and that a failing writer
  disables logging without throwing.
- Play mode (existing pattern: static IEnumerator after EnterPlayMode): `perfect` bot at time scale 20 wins
  all three rounds and its log holds round_start x3, a serve per rat, game_end won=true; `sloppy` bot's log
  has at least one timeout or a non-perfect serve. Profiles are seeded so these are deterministic.
- One manual check: a Windows build plus `run_bots.ps1` end to end (not automatable inside the test run).

## Left to the builder

- An order is in grams; the bot's "requested slices" is `want_grams / weightPerSlice` of the cheese whose
  flavour matches (all three are 10 g today). Use the same conversion the HUD uses for "N slices please".
- Whether patience pauses while the player is in a cheese view: the bot follows whatever the game does.

- Exact snapshot cadence and which RatIntro step counts as "arrived".
- How the bot reaches the round summary's "Next round" (call `StartNextRound` the way the button does).
- Seed handling details, ID alphabet, file naming beyond the prefixes.
- Whether `run_timeline.py` and `bot_report.py` share a small loader module.

## Constraints

Unity 6000.4.5f1, Input System only (the bot never touches input), TMPro, C#. Windows build support is
installed. Don't commit or push unless the user asks. Feature branch named `feature/playtest-bots`, cut from
`feature/knife-cutting` once that's settled (the log hooks touch CheeseController's cut/bin code).
