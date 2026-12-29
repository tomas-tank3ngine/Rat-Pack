# Cheese Monger (Rat-Pack): Claude Code guide

## Project
Cheese Monger, a TOJAM 2026 jam game by the Rat Pack team, now being finished after the jam. You run a cheese
shop: rats come to the counter one at a time and ask for a cheese by flavour and weight. You switch to that
cheese's close-up, cut a wedge with the knife, check it on the scale and serve it (or bin it and recut).
Serves score stars (weight 60%, flavour 40%); rats who run out of patience cost stars; three rounds, and the
game is lost at zero stars.
- Team chat: the "Rat Race" Discord group DM. Read-only for Claude: never send messages there.
- Giuls (he/him) made the 3D models, including the 33 cheese wheel models the knife relies on.
- Design docs live in docs/superpowers/specs/, implementation plans in docs/superpowers/plans/. Read the
  relevant spec before changing a feature it covers.

## Tech
- Unity 6000.4.5f1 (ProjectSettings/ProjectVersion.txt), URP. Build targets: Web (WebGL, the main one) and
  Windows (support installed; used for bot runs).
- Input: new Input System only (`Mouse.current` etc.). Never use the legacy `Input` class.
- UI: uGUI + TextMeshPro. LiberationSans SDF has no ★ glyph: write stars as text (`GameHud.FormatStars`).
- Tests: Unity Test Framework, all in Assets/Editor/ (EditMode tests; the gameplay ones enter play mode).
- Repo: github.com/tomas-tank3ngine/Rat-Pack. Integration branch: `develop-fresh` (PRs go there). Never
  commit to main. Branches: `type/scope-short-description`, e.g. `feature/knife-cutting`.

## Folder layout
- Assets/CheeseShop.unity: the game scene. Assets/Scenes/MainMenu.unity: the menu (build index 0).
- Assets/_Scripts/: game code. RoundManager (round state machine: Load, Start, RatIntro, Cutting, Serving,
  End, GameEnd; states in "Game States/"), CheeseController (cut / serve / bin), CheeseWheel, RatController,
  SatisfactionSystem (scoring), StarRatingSystem, CameraManager, UI Scripts/ (GameHud), Cutting/ (CutMath,
  KnifeAimer, ScaleDisplay, CheesePiece), ScriptableObjects/ and "SO Profiles/" (CheeseProfileSO,
  RatProfileSO, RoundConfigSO and their assets).
- Assets/3D/: Giuls' models, materials (Ghost.mat is the knife preview material) and prefabs.

- godot/: the phone and browser (itch.io) version, a separate Godot 4.8 game with nine levels (see godot/README.md). It shares the
  team's models but none of the Unity code. Nothing in it is imported by Unity.

## Things that will bite you
- `Camera.main` is null in CheeseShop: the MainCamera-tagged camera is disabled. The rendering camera is
  `CameraManager.Camera` (see `KnifeAimer.ActiveCamera`).
- Cheese wheels: model index i = the wheel with i slices removed (32 slices of 11.25°, index 32 = crumbs).
  All share one centre; CheeseWheel measures that from the mesh vertices at Awake, so the cheese-wheel models
  must keep Read/Write enabled (CheeseModelImportTests checks it). Without it the geometry is wrong once a
  mesh has rendered, and always in a web build.
- Play-mode tests: put each test body in a static IEnumerator run after `yield return new EnterPlayMode()`.
  Lambdas or locals captured before the domain reload come back null.
- Headless test and build runs fail while the Unity editor has the project open. Ask the user to close it;
  never close it yourself.

## Running the tests (editor closed)
In Git Bash from anywhere:
```
"/c/Program Files/Unity/Hub/Editor/6000.4.5f1/Editor/Unity.exe" -batchmode -projectPath "C:/Users/empea/Personal Files/Unity Projects/TOJAM2026/Rat-Pack" -runTests -testPlatform EditMode -testResults "<scratch>/results.xml" -logFile "<scratch>/test.log"
```
Add `-testFilter <TestName>` for one test. Exit code 0 = all passed; failures are in results.xml
(`result="Failed"` test cases with their messages); compile errors show as `error CS` lines in test.log.
Takes about 2-4 minutes.

## Godot phone version
- Tests: `godot/tests/run_all.sh <godot> <folder for pictures>` (Linux, about 20 seconds). Look at the pictures after a
  visual change: tests can pass while something looks wrong.
- Rules live in scripts with no visuals (`shift.gd`, `scoring.gd`, `levels.gd`, `cheeses.gd`). Keep them that way.
- Files in godot/models, textures, sounds, music and art are made by godot/tools. Change the tool, not the file.
- The Unity rules on scenes and .meta files don't apply there. Commit Godot's `.import` and `.uid` files.

## Workflow rules
- Work test-first: a failing test, then the fix. Run the whole suite before calling something done.
- Commit or push only when the user asks. Never send messages in Discord.
- Don't edit Library/, Temp/ or Logs/. Edit a .meta only for an import setting, and say so.
- Scene edits made outside Unity: keep them small, and tell the user that Unity will ask to reload the scene.
- Things only a human can judge (knife feel, camera framing, UI placement) go in the PR as a hand-check list.
- If a change adds scripts or folders or changes a rule here, update this file in the same commit.
