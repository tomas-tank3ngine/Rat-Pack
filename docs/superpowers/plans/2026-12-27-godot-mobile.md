# Cheese Monger in Godot: Implementation Plan

> Executed inline with superpowers:executing-plans.

**Goal:** A finished nine-level Cheese Monger for Android, in Godot.

**Architecture:** The rules are plain scripts with no drawing or input (`Shift` and its data), so tests can play them. The 3D shop and the screens only show what the rules say and pass touches in. Models, sounds and icons are made by scripts in `tools/` from the team's files.

**Tech Stack:** Godot 4.8 (GDScript, Compatibility renderer), Python with bpy, Pillow, NumPy for the tools.

**Spec:** `docs/superpowers/specs/2026-12-27-godot-mobile-design.md`

## Global Constraints

- Everything is under `godot/`. Nothing in `Assets/` changes.
- 32 slices of 11.25°. No size readout before serving.
- 1080 wide, upright, `canvas_items` / `expand`. Text at least 36 px.
- Tests: `godot --headless --path godot -s tests/run_tests.gd`, exit code 0.

## Review Focus

1. Tapping a button over the shop must not cut. (Task 5, screen test)
2. Lifting off the wheel, a second finger, or losing focus must not cut. (Task 5)
3. A piece left when a rat gives up is judged against the next rat. (Task 1)
4. Every order can be cut exactly from the wheel on the board. (Task 1)
5. A damaged save, or one naming levels that don't exist, loads as fresh. (Task 2)

### Task 1: Rules

**Files:** `scripts/cheeses.gd`, `scripts/levels.gd`, `scripts/cut_math.gd`, `scripts/scoring.gd`, `scripts/shift.gd`, `tests/run_tests.gd`

**Interfaces:**
- `CutMath.slices_for_angle(degrees: float, remaining: int) -> int`, `CutMath.balance(grams: float, asked: float) -> float`
- `Scoring.judge(order: Dictionary, cheese: String, slices: int) -> Dictionary` (`points`, `stars`, `rating`, `right_cheese`, `cut_grams`, `asked_grams`)
- `Shift.new(level: int, tuning: Tuning, seed := 0)`, `step(dt)`, `cut(slices) -> bool`, `serve() -> bool`, `bin() -> bool`, `choose(cheese) -> bool`; signals `rat_came`, `served(result)`, `gave_up`, `binned(slices)`, `fresh_wheel(cheese)`, `finished(cleared)`

- [x] Tests: angle rounding, minimum 1, stock limit, empty wheel; balance at −1, 0, +1; every row of the scoring table; second cut refused; bin counts waste and costs 0.25; give-up costs 1 and keeps the piece; every order fits the wheel over 200 seeds of each level; new cheese first; perfect play clears with 5 stars; bad play fails
- [x] Implement until they pass

### Task 2: Saved progress and tuning

**Files:** `scripts/profile.gd`, `scripts/tuning.gd`

**Interfaces:** `Profile.best(level) -> int`, `record(level, wedges)`, `unlocked(level) -> bool`, `total() -> int`, `finished() -> bool`, `save()`, `load_saved()`

- [x] Tests: unlocking in order, keeping the best, saving and loading, damaged files
- [x] Implement

### Task 3: Art and sound tools

**Files:** `tools/make_models.py`, `tools/make_audio.py`, `tools/make_pictures.py`, output in `models/`, `textures/`, `sounds/`, `music/`, `art/`

- [x] Wheels turned so the cut edge is at 0°, material by face (rind outside, cheese on the cuts)
- [x] Scale split into stand, arm and two pans, each with its own pivot
- [x] Check in a rendered picture

### Task 4: The shop in 3D

**Files:** `scripts/shop.gd`, `scripts/wheel_view.gd`, `scripts/scale_view.gd`, `scripts/rat_view.gd`

**Interfaces:** `WheelView.angle_at(camera, screen) -> float` (−1 when off the wheel), `aim(slices)`, `clear_aim()`; `ScaleView.set_balance(b)`; `RatView.come()`, `react(rating)`, `leave()`

- [x] Test: for every wheel size and wedge, the piece fills exactly the gap it leaves
- [x] Build it and check pictures at 1080×2340 and 1080×1920

### Task 5: Screens and touch

**Files:** `scenes/main.tscn`, `scripts/game.gd`, `hud.gd`, `level_map.gd`, `card.gd`, `tuning_card.gd`, `look.gd`, `sounds.gd`, `tests/screen_test.gd`

- [x] Screen test plays the real app by touch: how-to, level 1 from start to cleared, a cancelled aim, a second finger, bin, a failed level, pause, back, and the ending
- [x] Implement, then look at every picture

### Task 6: Android build and docs

**Files:** `export_presets.cfg`, `README.md`, root `CLAUDE.md`

- [x] Export a signed test APK, check its signature, permissions and size
- [x] Update CLAUDE.md, commit, push
