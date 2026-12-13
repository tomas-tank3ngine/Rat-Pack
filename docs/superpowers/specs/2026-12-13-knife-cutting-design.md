# Knife cutting: design

Date: 2026-12-13. Status: approved 2026-12-13.

## Intent

The slice slider goes away. In the cheese close-up the player aims a knife at the wheel with the mouse and clicks to cut. Getting the weight right becomes a skill you practise by eye rather than a number you dial in. The team originally wanted freehand cutting; this step keeps Giuls' slice models and makes the cut feel physical. Free-angle cuts are an experiment for later.

## Goals

- **Ghost knife.** In a wheel's close-up, a see-through knife follows the mouse around the wheel. It always points from the centre, and it snaps to the nearest of the wheel's 32 slice lines.
- **Preview.** The wedge the knife would cut is shown as a see-through piece. It always starts at the wheel's current cut edge; you choose how far round to go.
- **No weight readout,** not while aiming and not after cutting. You see the result only on the scale.
- **Click to cut.** The wheel loses those slices, and the piece moves onto the scale.
- **The scale shows how close you are.** The arm tilts according to how far the piece is from the order: level means spot on, a little off tilts a little, a lot off tilts a lot.
- **One piece per order.** While a piece is on the scale you can't cut again. You either serve it or bin it.
- **Bin (take-back).** The piece drops into a scrap bowl with Giuls' crumbs effect. Its slices are gone for the round.
- **The cost of binning** comes from things that already exist: the rat's patience keeps running, and the wheel's stock is lower. The round summary shows "Wasted: N slices". Once money exists (Phase 2), the slices' price comes off that serve's pay, with a "−$N wasted" pop-up as the piece is binned.
- **Serving works as it does now:** same scoring (slices off plus flavour, 60/40), stars, and rat leaving.

## Non-goals

- Free-angle or arbitrary-shape cuts. That's approach B, a later experiment.
- The money system itself (Phase 2). Waste is counted now and priced once money exists.
- Rat modifiers. "One-cut Carlos", a rat who allows no take-backs, is a future idea that uses this feature; it isn't built here. Team note: a rat giving up and destroying the piece might be a way to get an extra bin with Carlos.
- The three-axis flavour system (Phase 2).

## Anti-goals (a failure even if it works)

- Any number that shows the piece's size before serving: a counter, grams, or a slice count.
- Binning that costs nothing, or that the player can't see happen. Then players just recut until it's perfect.
- Being able to add a second piece to the scale. That brings back the slider: cut one slice at a time until it balances.

## Constraints and findings

- **Input.** The project uses the new Input System only, so the old `Input` class throws. Read the mouse through `Mouse.current`.
- **Giuls' models (audited 2026-12-13).**
  - Each wheel has 33 models in `CheeseWheel.cheeseModels`. Index `i` is the wheel with `i` slices removed, and index 32 is crumbs.
  - All models share the full wheel's centre and its vertical axis.
  - The gap always starts at the same edge and grows by 11.25° per slice in the same direction (increasing angle around world up, measured in the audit from the full mesh's local X axis). This is identical on all three wheels.
  - So a piece of `k` slices has the same shape as model `32 − k` (the wheel with `k` slices left), rotated around the centre to sit in the gap it came from.
- **Scale prefab.** It has a `CheeseHolder` for the piece and an animator. Grady's clips only reach three fixed poses (`$1`, `$5` and `$10`), plus tilt-up and tilt-down. The design team's scale starts money-side down.
- **Serve flow.** The existing serve flow (`CheeseController.ConfirmCut` → `RoundManager.ServeCurrentRat` → serving state → `CompleteServe`) stays as is. Only where the slice count comes from changes.

## Approaches

- **A. Reuse Giuls' models for the wheel and the piece.** Chosen. It keeps his art exactly as made, needs no new meshes, and the audit shows the models line up.
- **B. Build the wedges in code.** The game makes the wheel and piece shapes itself, using Giuls' material. This is the route to freehand cutting later, but for now it would replace his models. Kept for the freehand experiment.
- **C. Keep the slider and only add the knife on top.** Dropped: with no actual piece there's nothing to bin, so the take-back decision has nothing to act on.

## Design

### Aiming

1. **Where:** only in a wheel's close-up view (the existing camera views per wheel), and only while a rat can be served and no piece is on the scale.
2. **Finding the angle:** each frame, cast a ray from the mouse onto the wheel's top surface, a plane through its centre. Measure the angle from the wheel's current cut edge, going the same way the models remove slices.
3. **Picking the slice count:** `k = clamp(round(angle / 11.25°), 1, remainingSlices)`. If the mouse isn't over the wheel, hide the knife and the preview.
4. **Knife:** place the existing knife model (`EdgedKnife` or `FlatKnife`, the builder's pick) along that slice line, see-through.
5. **Preview:** show model `32 − k` in a see-through material, rotated to sit in the gap. One preview object per wheel; swap its mesh when `k` changes.

### Cutting

- **On click:**
  1. `remainingSlices -= k`, and the wheel shows model `32 − remainingSlices`.
  2. Create the piece (model `32 − k`, normal material) at the gap, then move it onto the scale's `CheeseHolder`. A short lerp is enough.
  3. Lock cutting until the piece is served or binned.
- **The piece remembers** its cheese profile and its slice count. The slice count is never shown.
- **Buttons:**
  - The slider and its UI are removed.
  - The confirm button becomes **Serve**, which serves the piece on the scale.
  - A new **Bin** button throws the piece away.
  - Both are greyed out while the scale is empty.
- **Empty wheel:** if a wheel has 0 slices left, it can't be aimed at, and the existing "Out of cheese" hint shows.

### Serving

- `ServeCurrentCut` reads the piece's cheese and slice count instead of the slider's.
- Scoring is unchanged.
- The piece goes to the rat (it can simply be removed for now), and the scale returns to its empty pose.

### Binning

- The piece drops into a scrap bowl next to the cutting board, with the crumbs effect playing.
- Add `RoundStats.wastedSlices` and show it in the round summary.
- Once money exists: a "−$N wasted" pop-up, and the amount comes off that serve's pay. Not part of this build.

### The scale

- **Tilt:** driven by the error `e = (pieceSlices − requestedSlices) / requestedSlices`, clamped to ±1. At `e = 0` the arm is level. Under means money-side down, over means cheese-side down, and the further off, the steeper the tilt.
- **Pose when empty:** money-side down, as the design team planned.
- **How the tilt is driven:** the builder's call. Either a 1D blend between the tilt-up and tilt-down poses driven by `e`, or rotate the `scale/Arm` transform in code. Whichever is used, Grady's three fixed `$1`, `$5` and `$10` poses no longer drive gameplay.
- **Easing:** the arm eases into place over a fraction of a second. Snapping looks like a readout.

### Edge cases

These are my calls.

- **The rat gives up while a piece is on the scale:** for now the piece stays, and the player can serve it to the next rat or bin it. Later this might destroy the piece instead (decided by the team, not settled).
- **The round ends with a piece on the scale:** it's binned automatically and counted as waste, since wheels restock.
- **Switching wheels while a piece is on the scale:** allowed, so you can look around. Cutting stays locked.
- **The piece's cheese isn't what the next rat wants:** it's served as is and scored as a flavour mismatch. Binning is the player's choice.

## Testing

- Aiming and cutting go through one code path, `CutSlices(k)`, which the mouse calls. Tests call it directly with no mouse.
- **Update the smoke tests:**
  - the win path cuts the requested number of slices and serves it
  - the lose path cuts the wrong amount
- **New test:** cut, bin, check that the slices are gone and `wastedSlices` went up, then recut and serve.
- **New test:** a second cut is refused while a piece is on the scale.
- **Unit test:** the angle-to-slices mapping, covering rounding, a minimum of 1, and the stock limit.
- **Checked by hand in the editor:** how the knife and preview feel, the scale tilt, and the scrap bowl.

## Left to the builder

- The see-through ghost material.
- Which knife model.
- The scrap bowl's model and placement. Any simple bowl will do.
- The lerp and drop timings.
- The exact maximum tilt angle.
