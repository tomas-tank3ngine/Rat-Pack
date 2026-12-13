# Knife Cutting Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the slice slider with a mouse-aimed knife. The cut piece sits on the scale until it is served or binned, and the scale's tilt is the only feedback on how close the cut is.

**Architecture:**
- **Pure maths in `CutMath`:** angle to slices, and scale balance.
- **`CheeseWheel`:** learns its own geometry (centre, radius, current cut edge) from Giuls' models and spawns a piece object rotated into the gap.
- **`CheeseController`:** owns the single `CheesePiece` (cut, serve, bin).
- **`KnifeAimer`:** reads the mouse and drives the ghost knife and preview.
- **`ScaleDisplay`:** tilts the scale arm in code from the balance.
- **Scene wiring:** a one-off editor script does it, run headless, so no hand-editing of scene YAML is needed.

**Tech Stack:** Unity 6000.4.5f1 (URP), C#, Input System (`Mouse.current`), uGUI and TMPro, Unity Test Framework 1.6 (EditMode tests that enter play mode).

**Spec:** `docs/superpowers/specs/2026-12-13-knife-cutting-design.md`

## Global Constraints

- **Branch.** Work on a new branch `feature/knife-cutting` cut from `feature/gameplay-loop-phase-1`. Never commit to main or develop-fresh.
- **Input.** The project uses the Input System only. Never use `UnityEngine.Input`; read `Mouse.current`.
- **Slice geometry.** 32 slices per wheel, 11.25° each (`CutMath.DegreesPerSlice`). Model index `i` is the wheel with `i` slices removed, and index 32 is crumbs.
- **Cut direction.** Slices are removed in increasing `Vector3.SignedAngle(..., Vector3.up)` direction, starting from a fixed edge that is the same on all three wheels.
- **No readout.** Never show the piece's size as a number or a slice count, before or after cutting.
- **One piece at a time.** Only one piece can exist. Cutting is refused while it does.
- **Scoring is unchanged.** Keep `SatisfactionSystem.Evaluate(order, slices, weightPerSlice, flavour, weightShare)` as is.
- **Feedback copy:**
  - "Cut some cheese first!" (Serve with no piece)
  - "Wait for a customer at the counter" (Serve with no rat)
  - "Out of " + cheeseName + "!" (aiming at or cutting an empty wheel)
- **Round summary line:** `"Cheese wasted: " + N + " slices"`.
- **Play-mode test bodies** run in a separate `static IEnumerator` after `yield return new EnterPlayMode();`. Lambdas that capture locals before the play-mode domain reload come back null; this is what broke the lose-path test.
- **Running tests.** Unity must not be open on the project. Run headless:
  `"/c/Program Files/Unity/Hub/Editor/6000.4.5f1/Editor/Unity.exe" -batchmode -projectPath "<repo>" -runTests -testPlatform EditMode [-testFilter <Class.Method>] -testResults "<scratch>/results.xml" -logFile "<scratch>/unity.log"`. Exit code 0 means all passed. On failure, read `<failure>` in the results XML.

## Review Focus

1. **Clicking Serve, Bin or a view button while in a cheese view must not also cut.** Covered by `KnifeAimer.ShouldCut` tests (Task 5).
2. **A piece serves as its own cheese even after switching to another wheel.** Covered by `Serve_UsesPiecesCheese_AfterSwitchingWheels` (Task 3).
3. **When a rat gives up with a piece on the scale, the piece stays and the scale rebalances against the next rat.** Covered by `RatGivesUp_PieceStays` (Task 4).
4. **An empty wheel can't be cut and shows "Out of …!".** Covered by `CutMathTests.SlicesForAngle_EmptyWheel_IsZero` (Task 1) and `Cut_EmptyWheel_Refused` (Task 3).
5. **A piece left on the scale at round end is binned and counted.** Covered by `EndRound_BinsPieceAsWaste` (Task 3).

---

### Task 1: CutMath

**Files:**
- Create: `Assets/_Scripts/Cutting/CutMath.cs`
- Test: `Assets/Editor/CutMathTests.cs`

**Interfaces:**
- Produces:
  - `public static class CutMath`
  - `public const float DegreesPerSlice = 11.25f;`
  - `public static int SlicesForAngle(float angleFromEdge, int remaining)`
  - `public static float Balance(float pieceWeight, float requestedWeight)`

- [ ] **Step 1: Create the branch**

Run: `git switch -c feature/knife-cutting feature/gameplay-loop-phase-1`

- [ ] **Step 2: Write the failing tests**

```csharp
public class CutMathTests
{
    [Test] public void SlicesForAngle_RoundsToNearestLine()
    {
        Assert.AreEqual(1, CutMath.SlicesForAngle(0.1f, 32));    // minimum 1
        Assert.AreEqual(3, CutMath.SlicesForAngle(38.7f, 32));   // 3.44 slices
        Assert.AreEqual(4, CutMath.SlicesForAngle(39.8f, 32));   // 3.54 slices
        Assert.AreEqual(4, CutMath.SlicesForAngle(39.8f + 360f, 32)); // wraps
    }
    [Test] public void SlicesForAngle_ClampsToStock() =>
        Assert.AreEqual(5, CutMath.SlicesForAngle(200f, 5));
    [Test] public void SlicesForAngle_EmptyWheel_IsZero() =>
        Assert.AreEqual(0, CutMath.SlicesForAngle(50f, 0));
    [Test] public void Balance_LevelWhenExact_SignedByError_Clamped()
    {
        Assert.AreEqual(0f, CutMath.Balance(60f, 60f));
        Assert.AreEqual(-0.5f, CutMath.Balance(30f, 60f));
        Assert.AreEqual(1f, CutMath.Balance(180f, 60f));
        Assert.AreEqual(-1f, CutMath.Balance(0f, 60f));   // empty scale: money-side down
        Assert.AreEqual(0f, CutMath.Balance(40f, 0f));    // no order: level
    }
}
```

- [ ] **Step 3: Run the tests to make sure they fail**

Run: headless with `-testFilter CutMathTests`.
Expected: compile error, because `CutMath` doesn't exist.

- [ ] **Step 4: Implement `CutMath` in `Assets/_Scripts/Cutting/CutMath.cs`**

- **`SlicesForAngle`:** normalise the angle to `[0, 360)`, then `round(angle / DegreesPerSlice)`, clamped to `[1, remaining]`. If `remaining <= 0`, return 0.
- **`Balance`:** if `pieceWeight <= 0`, return −1. If `requestedWeight <= 0`, return 0. Otherwise return `clamp((piece − requested) / requested, −1, 1)`.

- [ ] **Step 5: Run the tests to make sure they pass**

Expected: exit 0, 4 passed.

- [ ] **Step 6: Commit**

```bash
git add Assets/_Scripts/Cutting Assets/_Scripts/Cutting.meta Assets/Editor/CutMathTests.cs Assets/Editor/CutMathTests.cs.meta
git commit -m "Add cut maths for knife cutting"
```

---

### Task 2: Wheel geometry and piece spawning

**Files:**
- Modify: `Assets/_Scripts/CheeseWheel.cs`
- Create: `Assets/_Scripts/Cutting/CheesePiece.cs`
- Test: `Assets/Editor/KnifeCuttingTests.cs` (new; play-mode pattern as in `Phase1SmokeTests`)

**Interfaces:**
- Consumes: `CutMath.DegreesPerSlice`
- Produces:
  - **`CheeseWheel`:**
    - `public int MaxSlices`
    - `public Vector3 Center`, the world centre of the full wheel's renderer bounds
    - `public float Radius`, the horizontal extent of those bounds
    - `public float TopY`
    - `public Vector3 CutEdgeDirection`, the current cut edge as a world direction flat on the XZ plane
    - `public float AngleFromCutEdge(Vector3 worldPoint)`, in degrees `[0, 360)`
    - `public GameObject CreatePieceVisual(int slices, int removedAfterCut)`, an inactive copy of model `MaxSlices − slices` rotated into the gap that ends after `removedAfterCut` slices
  - **`CheesePiece : MonoBehaviour`:**
    - `public CheeseProfileSO Profile`
    - `public int Slices`
    - `public float Weight => Slices * Profile.weightPerSlice`
    - `public void Init(CheeseProfileSO profile, int slices)`

- [ ] **Step 1: Write the failing test `PieceVisual_SitsInTheGapItCameFrom`**

For each wheel, on a fresh scene:
1. Read `edge = wheel.CutEdgeDirection`.
2. Call `CreatePieceVisual(3, 3)` and take its combined renderer bounds centre `c`.
3. Assert that `wheel.AngleFromCutEdge(c)` lies within `(0, 3 × 11.25)`. With nothing removed yet, the gap spans 0 to 33.75° from the edge, and the piece's centre should be near 16.9°, so assert `Mathf.Abs(angle − 16.875f) < 3f`.
4. After `wheel.CutSlices(3)`, assert `Vector3.Angle(wheel.CutEdgeDirection, Quaternion.AngleAxis(33.75f, Vector3.up) * edge) < 1f`.

- [ ] **Step 2: Run it to make sure it fails**

Expected: compile error, because the members don't exist yet.

- [ ] **Step 3: Implement the geometry in `CheeseWheel`**

The edge must be measured from the models, not hard-coded. The audit found 79° in model space, but import axes may differ.

```csharp
// In Awake, cached once:
// full  = cheeseModels[0] renderers' combined bounds -> Center, Radius (max of extents.x, extents.z), TopY (bounds.max.y)
// last  = cheeseModels[MaxSlices - 1] (one slice left) combined bounds centre
// lastDir = flatten(last.center - Center)                 // mid-angle of the final slice
// baseEdge = Quaternion.AngleAxis(+DegreesPerSlice / 2, Vector3.up) * lastDir   // edge with 0 removed
// CutEdgeDirection = Quaternion.AngleAxis(DegreesPerSlice * (MaxSlices - remainingSlices), Vector3.up) * baseEdge
```

- **`AngleFromCutEdge`:** `SignedAngle(CutEdgeDirection, flatten(p − Center), Vector3.up)`, normalised to `[0, 360)`.
- **`CreatePieceVisual`:**
  1. Instantiate model `MaxSlices − slices` under the wheel's parent, at the same pose.
  2. `RotateAround(Center, Vector3.up, DegreesPerSlice * removedAfterCut)`.
  3. Return it inactive.
- **`PreviewCut`:** remove it, along with its call sites in `CheeseController`; Task 3 replaces it.

- [ ] **Step 4: Create `CheesePiece`**

A plain component that holds the profile and slice count. It shows nothing.

- [ ] **Step 5: Run the test to make sure it passes**

Expected: PASS for all three wheels. If the angle is mirrored (about 343° rather than about 17°), the cut direction is the opposite sign. Flip the sign in one place, `RotationSign` (±1) in `CheeseWheel`, and note it in the commit.

- [ ] **Step 6: Commit**: "Teach cheese wheels their geometry and spawn cut pieces"

---

### Task 3: One piece per order (cut, serve, bin, waste)

**Files:**
- Modify:
  - `Assets/_Scripts/CheeseController.cs`
  - `Assets/_Scripts/RoundManager.cs`
  - `Assets/_Scripts/Game States/Round States/RoundServingState.cs`
  - `Assets/_Scripts/UI Scripts/GameHud.cs`
  - `Assets/Editor/Phase1SmokeTests.cs`
- Test: `Assets/Editor/KnifeCuttingTests.cs`

**Interfaces:**
- Consumes: `CheeseWheel.CreatePieceVisual`, `CheeseWheel.CutSlices`, `CheesePiece`
- Produces:
  - **`CheeseController`:**
    - `public CheesePiece CurrentPiece`
    - `public bool CanCut`: there is no piece, `roundManager.CanServe` is true, there is an active wheel, and it has stock
    - `public bool CutSlices(int slices)`: false and nothing changes when `!CanCut`; an empty wheel shows "Out of …!"
    - `public void ConfirmCut()`: the Serve button
    - `public void BinPiece()`
    - `public void DiscardPiece()`: bins and counts the waste; used at round end
    - `public ServeResult? ServeCurrentCut(RatController rat)`: scores `CurrentPiece`, not the active wheel
    - `[SerializeField] Button serveButton, binButton`: `interactable = CurrentPiece != null`, both may be null
    - `[SerializeField] Transform scrapBowl`, `[SerializeField] GameObject crumbsPrefab`: both may be null
  - **`RoundManager`:**
    - `RoundStats.wasted` (int)
    - `public void RecordWaste(int slices)`: adds to `Stats` and `TotalStats`
    - `public bool IsCheeseView => currentView != CameraView.Counter`

- [ ] **Step 1: Write the failing play-mode tests in `KnifeCuttingTests`**

Each test waits for `round.CanServe`, then uses `Phase1SmokeTests`-style `SelectCheese`.
- **`Bin_RemovesSlicesAndCountsWaste`:**
  1. `n = remaining`, then `CutSlices(3)`.
  2. Assert `remaining == n − 3` and `CurrentPiece.Slices == 3`.
  3. `BinPiece()`, then assert `CurrentPiece == null`, `Stats.wasted == 3` and `remaining == n − 3`.
  4. Cut the order's slices and `ConfirmCut()`, then wait until `Stats.served == 1`.
- **`SecondCut_RefusedWhilePieceOnScale`:** `CutSlices(2)` returns true, `CutSlices(2)` returns false, and remaining went down by 2 only.
- **`Serve_UsesPiecesCheese_AfterSwitchingWheels`:**
  1. Cut 2 from the wheel matching the order.
  2. `SelectCheese` a different wheel. `CutSlices(1)` returns false.
  3. Call `ServeCurrentCut(rat)` directly: `result.cheeseName` is the first wheel's, and `flavourMatch` is true.
- **`Cut_EmptyWheel_Refused`:** cut the whole wheel in passes, binning each piece. Then `CutSlices(1)` returns false, and `CurrentPiece` stays null.
- **`EndRound_BinsPieceAsWaste`:** `CutSlices(4)`, then `round.EndRound()`. Assert `CurrentPiece == null` and `Stats.wasted == 4`.

- [ ] **Step 2: Update `Phase1SmokeTests`**

Replace `SetSlices` (the slider reflection) with `Cut(round, slices)`, which calls `round.cheeseController.CutSlices(slices)` and returns `CurrentPiece?.Slices ?? 0`. In the lose path, "ConfirmCut with 0 slices must not serve" becomes "ConfirmCut with no piece must not serve".

- [ ] **Step 3: Run the tests to make sure they fail**

Expected: compile errors (`CutSlices`, `BinPiece`, `wasted`).

- [ ] **Step 4: Implement the changes**

- **Remove the slider** field, its listener and its UI refresh code from `CheeseController`.
- **`CutSlices`:**
  1. Clamp to the stock.
  2. `wheel.CutSlices(k)`.
  3. `CreatePieceVisual(k, removedAfterCut)` and activate it.
  4. Add `CheesePiece`, then `Init`.
  5. Refresh the buttons.
  - Moving the piece onto the scale is Task 4.
- **`ServeCurrentCut`:** evaluate with `CurrentPiece.Profile` and `.Slices`, destroy the piece, then refresh the buttons. It no longer cuts the wheel.
- **`BinPiece`:**
  1. `roundManager.RecordWaste(Slices)`.
  2. If there's a bowl, move the piece to `scrapBowl.position`, spawn `crumbsPrefab` there, and destroy both after 1.5 s. Otherwise destroy the piece now.
  3. Clear `CurrentPiece` straight away.
- **`RoundManager.EndRound`:** call `cheeseController.DiscardPiece()` before the last-round check.
- **`RoundServingState`:** unchanged apart from following the new method.
- **`GameHud.ShowRoundSummary`:** add `"Cheese wasted: " + stats.wasted + " slices"` after "Rats who gave up".

- [ ] **Step 5: Run all the tests to make sure they pass**

Run headless with no filter. Expected: exit 0, every test in `Phase1SmokeTests`, `CutMathTests` and `KnifeCuttingTests` passes.

- [ ] **Step 6: Commit**: "Cut a single piece per order; serve or bin it, and count waste"

---

### Task 4: The scale shows the balance

**Files:**
- Create: `Assets/_Scripts/Cutting/ScaleDisplay.cs`
- Modify: `Assets/_Scripts/CheeseController.cs`
- Test: `Assets/Editor/KnifeCuttingTests.cs`

**Interfaces:**
- Consumes: `CutMath.Balance`, `CheeseController.CurrentPiece`, `RoundManager.GetCurrentRat()`
- Produces:
  - **`ScaleDisplay : MonoBehaviour`:**
    - `[SerializeField] Transform arm, holder`
    - `[SerializeField] Vector3 tiltAxis = Vector3.forward` (local)
    - `[SerializeField] float maxTilt = 15f`
    - `[SerializeField] float easeSpeed = 6f`
    - `public float Balance { get; }`
    - `public Transform Holder => holder`
  - **`CheeseController`:** `[SerializeField] ScaleDisplay scale`. When it's set, a cut piece lerps onto `scale.Holder` over 0.3 s and is parented to it.

- [ ] **Step 1: Write the failing test `Scale_BalanceFollowsPieceAndOrder`**

1. No piece: `Balance == −1`.
2. Cut exactly the order: `Balance == 0`.
3. Bin it and cut the order plus 4 slices: `Balance > 0`.
4. Bin it and cut 1: `Balance < 0`.

If there's no `ScaleDisplay` in the scene yet, the test adds one to the object named "Scale". Task 6 wires the real one.

- [ ] **Step 2: Write the failing test `RatGivesUp_PieceStays`**

1. Set `Time.timeScale = 10`.
2. Cut 1 slice, then wait for the first rat to be destroyed and `round.CanServe` again.
3. Assert `CurrentPiece != null`, and that `Balance` equals `CutMath.Balance(piece.Weight, newRat.order.requestedWeight)`.

- [ ] **Step 3: Run them to make sure they fail**

Expected: compile error, because `ScaleDisplay` doesn't exist.

- [ ] **Step 4: Implement `ScaleDisplay`**

1. **In `Awake`:** disable any `Animator` on the scale, since Grady's fixed poses no longer drive gameplay, and record the arm's rest `localRotation`.
2. **In `Update`:**
   - `Balance = CutMath.Balance(piece?.Weight ?? 0, rat?.order.requestedWeight ?? 0)`.
   - Target `rest * AngleAxis(Balance * maxTilt, tiltAxis)`.
   - Ease with `Quaternion.Slerp(current, target, 1 − exp(−easeSpeed·dt))`.
   - Find the controller and round once with `FindAnyObjectByType`.

- [ ] **Step 5: Run the tests to make sure they pass**

Run all tests headless. Expected: exit 0.

- [ ] **Step 6: Commit**: "Drive the scale arm from how close the cut is"

---

### Task 5: Mouse aiming (ghost knife and preview)

**Files:**
- Create: `Assets/_Scripts/Cutting/KnifeAimer.cs`
- Test: `Assets/Editor/KnifeCuttingTests.cs`, `Assets/Editor/CutMathTests.cs`

**Interfaces:**
- Consumes:
  - `CheeseController.CanCut`, `.ActiveCheese`, `.CutSlices(int)`
  - `RoundManager.IsCheeseView`
  - `CheeseWheel.Center`, `.Radius`, `.TopY`, `.AngleFromCutEdge`, `.CreatePieceVisual`, `.RemainingSlices`
- Produces:
  - **`KnifeAimer : MonoBehaviour`:**
    - `[SerializeField] GameObject knifePrefab`
    - `[SerializeField] Material ghostMaterial`
    - `public static int SlicesUnderPointer(CheeseWheel wheel, Vector3 worldPointOnTop)`: 0 when the point is outside `Radius × 1.1`
    - `public static bool ShouldCut(bool clickedThisFrame, bool pointerOverUi, bool canCut)`

- [ ] **Step 1: Write the failing tests**

- **In `CutMathTests`, `ShouldCut_OnlyOnClickOffUiWhenAllowed`:** true only for `(true, false, true)`. Check all 8 combinations.
- **In `KnifeCuttingTests`, `SlicesUnderPointer_MatchesAngle`:**
  - A point at `Center + AngleAxis(3.4 × 11.25, up) * CutEdgeDirection * Radius * 0.5`, with y set to `TopY`, gives 3.
  - The same direction at `Radius * 2` gives 0.

- [ ] **Step 2: Run them to make sure they fail**

Expected: compile error.

- [ ] **Step 3: Implement `KnifeAimer`**

1. **When to show anything:** each `Update`, if there's no `Mouse.current`, or `!round.IsCheeseView`, or `!controller.CanCut`, hide the ghosts and return.
2. **Find the pointer on the wheel:** ray from `Camera.main.ScreenPointToRay(Mouse.current.position.ReadValue())` onto the plane `y = wheel.TopY`, then `k = SlicesUnderPointer`.
3. **Ghost knife:** a single instance of `knifePrefab` with every renderer's material swapped for `ghostMaterial`. Place it at `Center + dir * Radius * 0.5` on the line at `k` slices, rotated to lie along that line.
4. **Preview:** `CreatePieceVisual(k, removedNow + k)` with the ghost material. Cache one per `(wheel, k)` and only toggle which one is active.
5. **Cutting:** `ShouldCut(Mouse.current.leftButton.wasPressedThisFrame, EventSystem.current != null && EventSystem.current.IsPointerOverGameObject(), controller.CanCut && k > 0)`, then `controller.CutSlices(k)`.
6. **Pointing at an empty wheel:** when `wheel.RemainingSlices == 0` and the pointer is over it, show "Out of …!" once per hover.

- [ ] **Step 4: Run all the tests to make sure they pass**

Expected: exit 0.

- [ ] **Step 5: Commit**: "Aim the knife with the mouse and preview the wedge"

---

### Task 6: Scene wiring

**Files:**
- Create (temporary): `Assets/Editor/KnifeCuttingSceneSetup.cs`
- Create: `Assets/3D/Materials/Ghost.mat`
- Modify: `Assets/CheeseShop.unity` (through the script)

**Interfaces:**
- Consumes: every serialized field from Tasks 3 to 5.

- [ ] **Step 1: Write `KnifeCuttingSceneSetup.Apply()`**

This is idempotent, so it can be run again. It does the following:

1. **Opens** `Assets/CheeseShop.unity`.
2. **Creates `Ghost.mat`:** URP Unlit, Surface Type Transparent, colour (1, 1, 1, 0.35).
3. **Adds `KnifeAimer`** to the `CheeseController` object, with `knifePrefab = Assets/3D/Prefabs/EdgedKnife.prefab` and `ghostMaterial = Ghost.mat`.
4. **Adds `ScaleDisplay`** to the scene's `Scale` instance:
   - `arm` is the transform at path `scale/Arm` under the Animator's object.
   - `holder` is the child named `CheeseHolder`.
5. **Renames the "Confirm Cut" button** to "Serve Button" and sets its `Text (TMP)` label to "Serve".
6. **Duplicates it as "Bin Button"**, labelled "Bin", placed beside it, with its onClick set to `CheeseController.BinPiece`.
7. **Deactivates `Slider`.**
8. **Creates the scrap bowl:** an empty `ScrapBowl` next to the cutting board, with a flattened cylinder primitive as a placeholder bowl.
9. **Fills in `CheeseController`'s** `serveButton`, `binButton`, `scale`, `scrapBowl`, and `crumbsPrefab = Assets/3D/Prefabs/Crumbs.prefab`.
10. **Saves the scene.**

- [ ] **Step 2: Run it headless**

Run: `Unity.exe -batchmode -quit -projectPath "<repo>" -executeMethod KnifeCuttingSceneSetup.Apply -logFile "<scratch>/setup.log"`
Expected: exit 0 and no `error CS`. `git diff --stat Assets/CheeseShop.unity` shows changes.

- [ ] **Step 3: Run all the tests headless**

Expected: exit 0 with the real scene wiring in place. The Task 4 test now finds the real `ScaleDisplay`.

- [ ] **Step 4: Delete the setup script and its .meta, then commit**

`git add Assets/CheeseShop.unity Assets/3D/Materials/Ghost.mat*`, commit "Wire knife cutting into the shop scene".

- [ ] **Step 5: Hand check (by the user, in the editor)**

Play a round and check:
- the knife and preview follow the mouse and snap
- Serve and Bin behave
- the arm tilts the right way (if it's reversed, flip `tiltAxis`)
- the bowl and crumbs look acceptable
- the camera framing shows the scale

Report what feels off; tuning values are `maxTilt`, `easeSpeed`, the lerp time and the bowl placement.
