# Cheese Monger on phones (Godot): design

Date: 2026-12-27. Status: mechanics and levels approved by Tomas 2026-12-27. Items marked **[Call]** are the builder's, open to change after playing.

## Intent

Turn the jam game into an Android phone game, built in Godot the same way as Tomas's other mobile game. The fun is learning to judge weight by eye. You clear levels one after another: first one cheese, then two, then three, and then the game is finished.

## Goals

- **Phone held upright, one thumb.** The rat and its order are at the top, the scale is in the middle, the cheese is at the bottom.
- **Drag to aim, lift to cut.** The ghost knife follows the thumb around the wheel and snaps to the 32 slice lines. A see-through wedge shows the cut. Sliding off the wheel cancels.
- **Same core rules as the Unity game:** one piece at a time, serve or bin, the scale's tilt is the only feedback before serving, the same ratings and star effects, patience, stars.
- **Nine levels, cleared in order.** Three with one cheese, three with two, three with three.
- **Each cheese has its own weight [Call]:** the same order needs a different wedge from each cheese, so a new cheese is a new thing to learn.
- **The team's 3D models,** shrunk for phones.

## Non-goals

Ads, purchases, coins, iPhone, endless mode, and changes to the Unity game.

## Anti-goals

- Any number or slice count that shows a piece's size **before** it is served.
- A free redo. If binning costs nothing, everyone recuts until the scale is level.
- A thumb that hides the cut.

## Approaches

- **A. Live 3D with the team's models.** Chosen. The wheel, wedge and scale all have to move, and the models are only a few hundred polygons each.
- **B. Pre-made pictures of the 3D models.** Smooth on any phone, but every wedge size at every angle would need its own picture.
- **C. Flat 2D drawings.** Simplest, but throws away the team's art.

## Rules

### Cheeses

| Cheese | Rats call it | One slice | Whole wheel |
|---|---|---|---|
| Gouda | soft | 10 g | 320 g |
| Cheddar | mild | 15 g | 480 g |
| Parmesan | crumbly | 20 g | 640 g |

The card that introduces a cheese gives the weight of a whole wheel, so you can reason "a quarter is 80 g". Orders give the flavour and grams, never slices.

### Levels [Call: numbers]

| Level | Cheeses | Rats | Patience | Order size in slices |
|---|---|---|---|---|
| 1 | Gouda | 4 | 40 s | 4-8 |
| 2 | Gouda | 5 | 30 s | 3-12 |
| 3 | Gouda | 6 | 22 s | 3-14 |
| 4 | + Cheddar | 5 | 40 s | 4-8 |
| 5 | both | 6 | 30 s | 3-12 |
| 6 | both | 7 | 22 s | 3-14 |
| 7 | + Parmesan | 6 | 40 s | 4-8 |
| 8 | all | 7 | 30 s | 3-12 |
| 9 | all | 8 | 22 s | 3-14 |

- When a cheese is new, the first two rats ask for it. Every cheese in a level is asked for at least once.
- You start each level with 3 stars of 5. Finish with **at least 3** to clear it. Hitting 0 ends the level at once.
- Clearing earns cheese wedges: one for 3 stars, two for 4, three for 4.5. The best result is saved, and levels can be replayed.
- Clearing level 9 finishes the game: a closing screen with the wedge total and the team's credits.

### Serving

- Points off = slices away from the order, plus 2 for the wrong cheese, at most 4.
- **Changed from the Unity game [Call]:** there, weight was only 60% of the score, so with the right cheese even a hopeless cut rated "OK" and cost nothing. Levels with one cheese couldn't be lost by cutting badly. A perfect weight of the wrong cheese is still "OK", as before.
- 0 to 4 points off: Perfect +0.5, Good +0.25, OK 0, Bad −0.25, Terrible −0.5 stars.
- **After** serving, the game shows what was cut and what was asked for, in grams [Call]. That is how the player learns.
- A rat that runs out of patience costs 1 star. A piece on the scale stays for the next rat.

### Binning

- The slices are counted as wasted and it costs a quarter star [Call]. In the Unity game the cost was the round's limited stock.
- **Fresh wheels [Call]:** when a rat arrives or a piece is binned, a wheel with less than the order plus 4 slices is replaced. An exact leftover would give the answer away. Without this, one cheese can't serve six rats.

### The scale

Tilt = (piece − order) ÷ order, held to ±1, easing into place. Level is spot on. Cheese side up when too light or empty.

## Screens

Title and level map, a card before each level, the shop, pause, level result, how to play (first launch, and from Settings), settings (sound, music, vibration), and a tuning page in test builds only.

## Edge cases

- Lifting off the wheel, a second finger, or the app losing focus cancels the aim and never cuts.
- The phone's back button pauses, and closes a card that is open.
- Leaving the app pauses the level.
- A damaged save starts fresh instead of crashing.

## Where it lives

`godot/` in this repo. The Unity project is untouched.

## Needs the team

Grady, Giuls and Franco made the art. They should agree before this is published or charged for.
