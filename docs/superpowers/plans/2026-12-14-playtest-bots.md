# Playtest Log and Autoplay Bots Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every run of Cheese Monger writes a JSON Lines event log, and a headless autoplay bot at four skill levels plays the real game so a tuning change can be checked from one command's report.

**Architecture:**
- **`CMLog`** (static): formats and writes one JSON line per event; the game calls it with one line where each thing already happens. Line formatting is a pure function, the writer is swappable, so both are EditMode-testable.
- **`CMAutoPlay`** (MonoBehaviour + static bootstrap): reads `-autoplay*` flags, seeds the game, loads CheeseShop and plays it only through public game methods. Its decisions (`CMBotProfile`, slice error, bin rule, flag parsing) are pure static functions, tested in EditMode; whole games are tested in play mode.
- **Tools/**: PowerShell to build and run bots headless in parallel; Python (stdlib only) to report and to print a per-customer timeline, sharing one loader.

**Tech Stack:** Unity 6000.4.5f1 (URP), C#, Unity Test Framework (EditMode tests, play mode entered from them), PowerShell 5.1, Python 3 stdlib.

**Spec:** `docs/superpowers/specs/2026-12-14-playtest-logging-and-bots-design.md` (approved; don't reopen it).

## Global Constraints

- **Branch:** `feature/playtest-bots` (already checked out, cut from `feature/knife-cutting`). Never commit to main or develop-fresh. **Commit only when the user asks**: the commit steps below are where commits *would* go; batch them into one commit on request.
- **Files:** game code in `Assets/_Scripts/Playtest/`, tests in `Assets/Editor/`. New `.cs` files get their `.meta` from Unity on the next import (headless test run does it); commit those metas.
- **Input:** the bot never touches input. No legacy `Input` class anywhere.
- **Camera:** `Camera.main` is null in CheeseShop; nothing here needs a camera.
- **Line format:** `{"t":12.3,"e":"<name>",<key>:<value>,...}`; `t` with one decimal; floats `"0.###"`, InvariantCulture; bools `true/false`; enums as strings; NaN/Infinity as `null`; strings escape `" \ \n \r \t` and other control chars as `\u00XX`. Keys in call order.
- **Clock:** `t` = `Time.realtimeSinceStartupAsDouble` since Init for humans; `Time.timeAsDouble` since Init when `CMAutoPlay.Active`.
- **Files:** `<persistentDataPath>/playtests/playtest_<ID>.jsonl` (humans), `autoplay_<ID>.jsonl` (bots). ID: 6 chars from `ABCDEFGHJKMNPQRSTUVWXYZ23456789`. AutoFlush on. On Windows that is `%USERPROFILE%\AppData\LocalLow\Rat Pack\CheeseMonger\playtests\`.
- **Never breaks the game:** every file operation is in try/catch; on failure one `Debug.LogWarning("CMLog: ...")`, then the logger is off until the next Init. `Logged` still fires when the file is off.
- **Snapshot:** every 10 s of log time.
- **Bot flags:** `-autoplay [perfect|good|average|sloppy]` (default average), `-autoplay-speed <float, 10>`, `-autoplay-seed <int, random>`, `-autoplay-games <int, 1>`, `-autoplay-minutes <float, 30>` (game minutes, whole process).
- **Profiles (verbatim from the spec):**

  | Profile | Reaction (s) | Wrong flavour | Slice error sd | Bins when off by |
  |---|---|---|---|---|
  | perfect | 1-1 | 0 | 0 | never |
  | good | 2-4 | 0.05 | 1 | >= 3 slices, if patience > 40% |
  | average | 3-6 | 0.15 | 2 | >= 4 slices, if patience > 50% |
  | sloppy | 5-10 | 0.30 | 4 | never |

- **Stuck guard:** 120 game seconds with no `serve`, `timeout` or `round_start` → `autoplay_fail what=stuck`, `autoplay_result reason=stuck`.
- **Play-mode tests:** test body in a `static IEnumerator` run after `yield return new EnterPlayMode()`; no lambdas/locals captured before the reload.
- **Tests run headless** with the editor closed (CLAUDE.md command). Exit code 0 = pass.

## Decisions the spec left to the builder

- `rat_arrive` is logged when the rat has finished walking and the order bubble shows (in `RatIntroRoutine`, next to `ShowUiMessage()`).
- `round_start` is logged in `RoundLoadState.EnterState` after `GenerateRatQueue()` (covers first round and `StartNextRound`).
- `quit` is logged from `RoundManager.OnDestroy` when the game isn't over (covers app quit and "Main menu" mid-game); `OnDestroy` also calls `CMLog.Close()`.
- `serve` has no `tip` field: the game has no tips yet (RatController's tipMin/tipMax are unused). events.md says so.
- To get grams, `ServeResult` gains `public float deliveredWeight` (set in `ServeCurrentCut`).
- New public hooks (usable by UI too): `CheeseController.Wheels` (`IReadOnlyList<CheeseWheel>`), `GameHud.ModalOpen` (bool), `GameHud.PressPrimary()` (does what clicking the modal's primary button does: "Next round" or "Play again"). The bot goes to the next round and plays again through `PressPrimary()`, the exact button path.
- The bot picks a wheel by flavour; if the chosen wheel is empty it uses another wheel that has stock and logs `fallback=true` on its decision (a human would do the same). Only when every wheel is empty: `autoplay_fail what=no_wheel` and it waits for the rat to time out.
- Bot randomness: `System.Random(seed + gameIndex)` for decisions; `UnityEngine.Random.InitState(seed + gameIndex)` before each scene load, for the rat queue.
- A bot bins at most once per customer.
- Python: `Tools/cmlogs.py` is the shared loader; `Tools/test_tools.py` (unittest) checks the report and timeline against `Tools/testdata/sample_autoplay.jsonl`.

## Review Focus

1. **Logging when the folder can't be written** (read-only disk, WebGL storage quirks): the game must play on. Pinned by `CMLogTests.FailingWriter_DisablesLoggingWithoutThrowing` (Task 1).
2. **"Play again" and "Main menu → Play"** must start a new log file each time, not append to or reuse a closed writer. Pinned by `CMLogTests.Init_Twice_StartsNewSession` (Task 1) and the bot's `-autoplay-games 2` play-mode test (Task 4).
3. **Strings from data** (rat names, greetings with quotes) must not break the JSON line. Pinned by `CMLogTests.FormatLine_EscapesStrings` (Task 1).
4. **A wheel running out mid-round** (round 3 can ask more of one flavour than a wheel holds): the bot must fall back, not stall. Pinned by `CMAutoPlayTests.ChooseWheel_EmptyWheel_FallsBack` (Task 3).
5. **A killed bot process** leaves a half-written last line: the Python loader skips it. Pinned by `test_tools.py::test_truncated_last_line` (Task 5).

---

### Task 1: CMLog core

**Files:**
- Create: `Assets/_Scripts/Playtest/CMLog.cs`
- Test: `Assets/Editor/CMLogTests.cs`

**Interfaces:**
- Produces:
  - `public static class CMLog`
  - `public static string FormatLine(double t, string name, object[] kv)` (pure)
  - `public static void Init()` / `public static void Close()`
  - `public static void Event(string name, params object[] kv)`
  - `public static event System.Action<string, object[]> Logged`
  - `public static bool Writing { get; }`, `SessionId`, `FilePath`, `Folder`
  - `public static float Elapsed { get; }` (log-time seconds since Init)
  - `public static bool SnapshotDue()` (true at most once per 10 s of log time; advances the next due time)
  - `public static void UseWriter(System.IO.TextWriter writer)` (tests: start a session on any writer, header included)
  - `public static string NewId(System.Random rng)` (6 chars, alphabet above)
  - `public static object Field(object[] kv, string key)`

- [ ] **Step 1: Write the failing tests** in `CMLogTests` (EditMode, `[Test]`):
  - `FormatLine_FieldsInOrder`: `FormatLine(12.34, "serve", new object[]{"rat","Jerry","grams",110,"ok",true,"err",-9.5f})` == `{"t":12.3,"e":"serve","rat":"Jerry","grams":110,"ok":true,"err":-9.5}`.
  - `FormatLine_InvariantNumbers`: with `CultureInfo.CurrentCulture = new CultureInfo("de-DE")` (restored in finally), `FormatLine(2.5, "x", {"f",1.5f,"d",2.25})` == `{"t":2.5,"e":"x","f":1.5,"d":2.25}`.
  - `FormatLine_EscapesStrings`: value `He said "hi"\ \n` → `"He said \"hi\"\\ \n"` escaped exactly; control char `\u0001` → `\u0001`.
  - `FormatLine_NullNaNEnum`: `null` → `null`, `float.NaN` → `null`, `RoundManager.CameraView.Cheese2` → `"Cheese2"`.
  - `UseWriter_WritesHeaderFirst`: `UseWriter(new StringWriter())`; first line parses with `"e":"header"` and has keys `build, session, date, os, screen, unity, platform, autoplay`.
  - `FailingWriter_DisablesLoggingWithoutThrowing`: a `TextWriter` subclass whose `Write(char)`/`WriteLine(string)` throw `IOException`; `UseWriter(it)` and `Event("x")` twice don't throw; `Writing` is false; a counter on `Application.logMessageReceived` sees exactly one warning starting with `CMLog`.
  - `Logged_FiresWhenNotWriting`: after `Close()`, `Event("ping","a",1)` raises `Logged` with name `ping` and `Field(kv,"a") == 1`.
  - `Init_Twice_StartsNewSession`: two `UseWriter` calls give different `SessionId`s; the first writer got no lines after the second call.
  - `NewId_UsesAlphabet`: 200 ids from `new System.Random(1)` are 6 chars, none contain `0 O 1 I L`.

- [ ] **Step 2: Run** `-testFilter CMLogTests`. Expected: compile error (CMLog missing), i.e. FAIL.

- [ ] **Step 3: Implement `CMLog`.** Shape it on ClownTown's CTLog (StringBuilder, InvariantCulture, AppendValue/AppendString); `Init()` opens `Folder/<prefix><id>.jsonl` with `new StreamWriter(path, false, new UTF8Encoding(false)) { AutoFlush = true }` then calls the same private start as `UseWriter`. Header fields: `build`=Application.version, `session`, `date` ("yyyy-MM-dd HH:mm:ss"), `os`=SystemInfo.operatingSystem, `screen`="WxH", `unity`, `platform`=Application.platform, `autoplay`=CMAutoPlay.Active, plus `CMAutoPlay.HeaderFields()` appended when active (Task 3 adds it; until then a private static `object[]` hook defaulting empty is fine). `Event` catches write failures (warning + Close). Writers to `Close()` are disposed in try/catch.

- [ ] **Step 4: Run** `-testFilter CMLogTests`. Expected: all PASS.

- [ ] **Step 5: Commit point** — `Add CMLog: JSON Lines playtest event log`.

---

### Task 2: Log the game's events

**Files:**
- Modify: `Assets/_Scripts/RoundManager.cs`, `CheeseController.cs`, `SatisfactionSystem.cs` (ServeResult.deliveredWeight), `Game States/Round States/RoundLoadState.cs`
- Test: `Assets/Editor/CMLogGameTests.cs`

**Interfaces:**
- Consumes: `CMLog.Init/Close/Event/SnapshotDue/Elapsed/UseWriter/Logged/Field` (Task 1).
- Produces: the events table in the spec with these exact names and fields:
  - `round_start` round, rats, patience, stars
  - `rat_arrive` rat, flavour, want_grams, want_slices, patience
  - `view` to (`counter|cheese1|cheese2|cheese3`)
  - `cut` cheese, flavour, slices, grams, want_grams, left_in_wheel (want_grams 0 when no rat)
  - `cut_refused` reason (`no_customer|piece_on_scale|empty_wheel|no_wheel`)
  - `bin` cheese, slices
  - `serve` rat, cheese, flavour_match, grams, want_grams, error_pct (`(grams-want)/want*100`, 1 dp), rating, star_delta, stars, patience_left
  - `timeout` rat, want_grams, stars
  - `round_end` round, served, perfect, timed_out, wasted, stars
  - `game_end` won, rounds_played, served, perfect, timed_out, wasted, stars, play_time
  - `quit` round, stars, play_time
  - `snapshot` round, stars, queue, patience (current rat's, or -1), view
  - Also `CheeseController.Wheels`, `GameHud.ModalOpen`, `GameHud.PressPrimary()`.

- [ ] **Step 1: Write the failing play-mode test** `CMLogGameTests.PerfectGame_LogsEveryEvent` (smoke-test pattern: open CheeseShop, EnterPlayMode, static body). The body subscribes a `List<string>` collector to `CMLog.Logged` (inside the static body, after the reload), plays one full game perfectly at time scale 6 using `GameHud.PressPrimary()` for summaries and `CheeseController.Wheels` to find the flavour, bins one deliberately wrong cut in round 1, and switches to the counter view once. Asserts on the collected names: `round_start` ×3; `rat_arrive` ×12; `serve` ×12; `bin` ≥1; `view` with `to=counter`; `round_end` ×3 (the last one before `game_end`); exactly one `game_end` with `won=true`; `cut` count = serves + bins; one serve's `grams` equals `slices*10`. Also `CheeseControllerTests`-style EditMode-in-play check `Cut_WithPieceOnScale_LogsRefusal`: cut twice in a row → `cut_refused reason=piece_on_scale`.

- [ ] **Step 2: Run** `-testFilter CMLogGameTests`. Expected: FAIL (no events / missing members).

- [ ] **Step 3: Add the hooks.** One `CMLog.Event` line each, placed where the spec's "Where" column says, using the Decisions above. `RoundManager.Start` calls `CMLog.Init()` first; `EndGame` logs `game_end` after `DiscardPiece()` then calls `CMLog.Close()`; `EndRound` logs `round_end` after `DiscardPiece()`; `Update` does `if (CMLog.SnapshotDue()) CMLog.Event("snapshot", ...)`; `OnDestroy` logs `quit` if `!GameOver`, then `Close()`. Refusal reasons in `CheeseController.CutSlices`, checked in this order: `no_wheel` (activeCheese null), `piece_on_scale`, `no_customer` (!CanServe), `empty_wheel`. `GameHud.PressPrimary()` invokes `primaryButton.onClick` when the modal is open.

- [ ] **Step 4: Run** `-testFilter CMLogGameTests`, then the whole suite. Expected: all PASS (existing smoke and knife tests unchanged).

- [ ] **Step 5: Commit point** — `Log rounds, rats, cuts, serves and timeouts to CMLog`.

---

### Task 3: Bot decisions (pure)

**Files:**
- Create: `Assets/_Scripts/Playtest/CMBotProfile.cs`, `Assets/_Scripts/Playtest/CMAutoPlay.cs` (static parts only in this task)
- Test: `Assets/Editor/CMAutoPlayTests.cs`

**Interfaces:**
- Produces:
  - `public struct CMBotProfile { string name; float reactionMin, reactionMax, wrongFlavour, sliceErrorSd; int binWhenOffBy /*0 = never*/; float binIfPatienceAbove; public static CMBotProfile Get(string name); public static readonly string[] Names; }` — values from the Global Constraints table; unknown name → `average`.
  - `public class CMAutoPlay : MonoBehaviour` with `public static bool Active`, and
  - `public struct Settings { string profile; float speed; int seed; int games; float minutes; }`
  - `public static bool TryParse(string[] args, out Settings s)` (false when no `-autoplay`; a missing/unknown profile value after `-autoplay` → average; seed absent → `Environment.TickCount & 0x7fffffff`)
  - `public static int IntendedSlices(int wanted, int remaining, CMBotProfile p, System.Random rng)` (wanted + round(normal(0, sd)), clamped 1..remaining; Box-Muller from rng)
  - `public static bool ShouldBin(int delivered, int wanted, float patienceFraction, CMBotProfile p)`
  - `public static int ChooseWheel(IReadOnlyList<string> flavours, IReadOnlyList<int> remaining, string wanted, CMBotProfile p, System.Random rng, out bool fallback)` → index, or -1 when all wheels are empty
  - `public static object[] HeaderFields()` (profile, speed, seed, games, minutes when Active)

- [ ] **Step 1: Write the failing tests:**
  - `TryParse_Defaults`: `{"game.exe","-autoplay"}` → profile `average`, speed 10, games 1, minutes 30.
  - `TryParse_AllFlags`: `-autoplay sloppy -autoplay-speed 20 -autoplay-seed 7 -autoplay-games 3 -autoplay-minutes 5` read back exactly.
  - `TryParse_NoFlag_False`; `TryParse_ProfileFollowedByFlag`: `-autoplay -autoplay-seed 4` → average, seed 4.
  - `Profiles_MatchSpec`: `Get("good")` reaction 2..4, wrong 0.05, sd 1, binWhenOffBy 3, above 0.4; `Get("nonsense").name == "average"`.
  - `IntendedSlices_Perfect_IsExact`: 1000 draws with sd 0 all == wanted.
  - `IntendedSlices_Clamped`: sloppy, wanted 2, remaining 3 → always in 1..3.
  - `IntendedSlices_SpreadMatchesSd`: 5000 average draws, wanted 20, remaining 32: mean within 20±0.2, sd within 2±0.2.
  - `ShouldBin_Good`: (8,5,0.5) true; (7,5,0.5) false; (8,5,0.4) false. `ShouldBin_Sloppy_Never`: (20,5,1) false.
  - `ChooseWheel_Perfect_PicksFlavour`: flavours {Soft,Crumbly,Mild}, want Mild → 2, fallback false.
  - `ChooseWheel_EmptyWheel_FallsBack`: remaining {10,0,4}, want Crumbly → 0 or 2, fallback true. All empty → -1.
  - `ChooseWheel_Sloppy_SometimesWrong`: 2000 draws, wrong-flavour rate within 0.30±0.04.

- [ ] **Step 2: Run** `-testFilter CMAutoPlayTests`. Expected: FAIL (compile).

- [ ] **Step 3: Implement** the static members. Wrong-flavour pick: with probability `wrongFlavour`, a uniformly chosen *other* wheel that has stock.

- [ ] **Step 4: Run** `-testFilter CMAutoPlayTests`. Expected: PASS.

- [ ] **Step 5: Commit point** — `Add autoplay bot profiles and decision rules`.

---

### Task 4: The bot plays the game

**Files:**
- Modify: `Assets/_Scripts/Playtest/CMAutoPlay.cs`
- Test: `Assets/Editor/CMAutoPlayGameTests.cs`

**Interfaces:**
- Consumes: Task 2 hooks (`CheeseController.Wheels`, `GameHud.ModalOpen/PressPrimary`, `RoundManager.CanServe/GameOver/GameWon/GetCurrentRat/ViewCheese1..3`, `CheeseController.CutSlices/BinPiece/ConfirmCut/CurrentPiece`), Task 3 statics.
- Produces:
  - `[RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.BeforeSceneLoad)] static void Bootstrap()`: `TryParse(Environment.GetCommandLineArgs())`, then `Begin(settings, quitWhenDone: true)`.
  - `public static CMAutoPlay Begin(Settings s, bool quitWhenDone)`: sets `Active`, creates the DontDestroyOnLoad object, `Time.timeScale = s.speed`, seeds and loads `"CheeseShop"` (so `CMLog.Init` runs with `Active` true).
  - `public bool Finished { get; }`, `public string LastResult { get; }`, `public static void Stop()` (tests: destroy the bot, `Active=false`, timeScale 1).
  - Bot-only lines: `autoplay_start` (profile, speed, seed, games, game), `autoplay_decision` (rat, want_slices, chose_cheese, right_flavour, fallback, intended_slices, error), `autoplay_fail` (what), `autoplay_result` (reason: won/lost/time_cap/stuck, game).

- [ ] **Step 1: Write the failing play-mode tests** (static bodies; each ends with `CMAutoPlay.Stop()` and deletes the autoplay files it created):
  - `PerfectBot_WinsAllRounds`: `Begin({perfect, speed 20, seed 1, games 1, minutes 30}, false)`; wait (unscaled, ≤ 120 s) for `Finished`. Read `CMLog.FilePath` lines: `round_start` ×3, `serve` count == `rat_arrive` count == 12, no `timeout`, `game_end` `won=true`, `autoplay_result reason=won`, no `autoplay_fail`. File name starts with `autoplay_`.
  - `SloppyBot_MakesMistakes`: sloppy, seed 3: at least one `timeout` or a `serve` with `rating != "Perfect"`; ends with `autoplay_result` won or lost; no `autoplay_fail what=stuck`.
  - `TwoGames_TwoLogs`: perfect, games 2, speed 20: two distinct `autoplay_*.jsonl` files each with one `game_end` (collect `CMLog.FilePath` on each `header` via `Logged`).

- [ ] **Step 2: Run** `-testFilter CMAutoPlayGameTests`. Expected: FAIL.

- [ ] **Step 3: Implement the play loop** as a coroutine per game, waits in game seconds (`WaitForSeconds`):
  1. Find `RoundManager`; log `autoplay_start`.
  2. Loop: time cap → result `time_cap`, finish. `GameOver` → result won/lost; next game via `PressPrimary()` (Play again, after reseeding) or finish. `ModalOpen` → `PressPrimary()` (Next round). `CanServe` with a rat not yet handled → serve it (below). Stuck guard from `Logged` (`serve`, `timeout`, `round_start` reset it).
  3. Serve: wait reaction (uniform min..max); if the rat left meanwhile, skip. `ChooseWheel`; `-1` → `autoplay_fail no_wheel`, wait. View that wheel (`ViewCheese1/2/3`), `IntendedSlices`, log `autoplay_decision`, `CutSlices` (false → `autoplay_fail cut_refused`). Wait 0.5 s ("reads the scale"). If not yet binned for this rat and `ShouldBin(...)`: `BinPiece`, wait half a reaction, recut with a fresh `IntendedSlices`. `ConfirmCut`.
  4. Finish: if `quitWhenDone`, `Application.Quit()`; set `Finished`.

- [ ] **Step 4: Run** `-testFilter CMAutoPlayGameTests`, then the whole suite. Expected: all PASS.

- [ ] **Step 5: Commit point** — `Add autoplay bot that plays the shop headless`.

---

### Task 5: Tools

**Files:**
- Create: `Tools/build_win.ps1`, `Tools/run_bots.ps1`, `Tools/cmlogs.py`, `Tools/bot_report.py`, `Tools/run_timeline.py`, `Tools/test_tools.py`, `Tools/testdata/sample_autoplay.jsonl`

**Interfaces:**
- `cmlogs.py`: `LOG_DIR` (LocalLow\Rat Pack\CheeseMonger\playtests), `read(path) -> list[dict]` (skips bad lines), `newest(n, prefix="autoplay_") -> list[str]`, `customers(events) -> list[dict]` (one per `rat_arrive`, joined with its `serve`/`timeout` and the `bin` slices between them), `summary(events) -> dict` (profile or `human`, result, rounds reached, stars after each round, served/perfect/timed out, wasted, mean |error_pct|, play_time, fail count).
- `bot_report.py [--last N | files/folders...]` (default `--last 4`): per-run table, then per-profile win rate and mean stars after rounds 1-3.
- `run_timeline.py <log>`: one line per customer: round, rat, want g, served g, error %, rating, stars after, patience left, binned slices (`timeout` rows show "gave up").
- `build_win.ps1`: if `Temp/UnityLockfile` can't be opened for exclusive write → print "Close the Unity editor first (it has this project open)." and exit 1; else `Unity.exe -batchmode -quit -projectPath <root> -buildWindows64Player Builds/Win64/CheeseMonger.exe -logFile <TEMP>/cm_build.log`, report exit code and the exe path. Unity path from `$env:UNITY_EXE` or the 6000.4.5f1 Hub path.
- `run_bots.ps1 -Profiles perfect,good,average,sloppy -Count 3 -Speed 10 -Minutes 30 -Games 1`: ClownTown's shape (hidden, `-batchmode -nographics`, random seed each, `-logFile $env:TEMP\cm_bot_N.log`), waits, then `python Tools/bot_report.py --last <n*games>`.

- [ ] **Step 1: Write `test_tools.py`** (unittest) and the sample log (a short hand-written average-bot game: header, autoplay_start, round_start, two rats — one served after a bin, one timeout — round_end, game_end lost, autoplay_result lost, plus a truncated last line). Tests: `test_truncated_last_line` (read skips it), `test_customers` (2 rows; second is a timeout; first has binned 3), `test_summary` (profile average, result lost, served 1, timed_out 1, wasted 3), `test_report_runs` / `test_timeline_runs` (scripts exit 0 on the sample, output contains `average` / the rat name).
- [ ] **Step 2: Run** `python Tools/test_tools.py`. Expected: FAIL (modules missing).
- [ ] **Step 3: Write** the five scripts.
- [ ] **Step 4: Run** `python Tools/test_tools.py`. Expected: OK.
- [ ] **Step 5: Commit point** — `Add bot build, run and report tools`.

---

### Task 6: Project skill, docs, end-to-end run

**Files:**
- Create: `.claude/skills/playtest-bots/SKILL.md`, `.claude/skills/playtest-bots/events.md`
- Modify: `CLAUDE.md` (folder layout: `Assets/_Scripts/Playtest/` (CMLog, CMAutoPlay, CMBotProfile), `Tools/`, `.claude/skills/playtest-bots/`; a "Bots" line pointing at the skill), `.gitignore` (`/[Bb]uilds/` is already there: verify, add nothing if so)

- [ ] **Step 1: Write SKILL.md** in ClownTown's shape, for Cheese Monger: when to use (after changing a RoundConfigSO, patience, order sizes, penalties; reading `playtest_*`/`autoplay_*` logs); workflow (build_win.ps1 with the editor closed → run_bots.ps1 → check the bot before the game: any `autoplay_fail`, perfect must win with no timeouts → run_timeline.py on an odd run → compare with tester logs); bot trouble vs game trouble; reporting rules and caveats (profiles are guesses, no aiming, bots don't judge fun or knife feel; propose tuning, never change it unasked); never delete `playtest_*` logs. events.md: the event table from Task 2 plus the bot lines, the `t` clock rule, the no-tip note and the grep that lists events.
- [ ] **Step 2: Run the full suite** headless. Expected: exit 0, every test Passed.
- [ ] **Step 3: Build** `.\Tools\build_win.ps1`. Expected: `Builds/Win64/CheeseMonger.exe` exists.
- [ ] **Step 4: Run** `.\Tools\run_bots.ps1 -Count 3`. Expected: 12 logs, report table printed; perfect wins 3/3 with no `autoplay_fail`. Report the table.
- [ ] **Step 5: Commit point** (only on the user's request) — `Add playtest-bots skill and docs`; PR into `develop-fresh` (or `feature/knife-cutting` if #42 hasn't merged) only when asked.
