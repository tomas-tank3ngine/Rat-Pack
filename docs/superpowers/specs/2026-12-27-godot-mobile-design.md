# Cheese Monger on phones (Godot): design

Date: 2026-12-27. Status: mechanics and levels approved by Tomas 2026-12-27. Cutting changed the same day, at his request, from turning a knife round 32 slice lines to drawing the cut by hand. Then, also at his request, to as many cuts per rat as you like, with a bonus for getting it on the first. After he played that, chipping off slivers until the scale was level turned out too easy, so every cut after the first now costs patience. Items marked **[Call]** are the builder's, open to change after playing.

## Intent

Turn the jam game into an Android phone game, built in Godot the same way as Tomas's other mobile game. The fun is learning to judge weight by eye. You clear levels one after another: first one cheese, then two, then three, and then the game is finished.

## Goals

- **Phone held upright, one thumb.** The rat and its order are at the top, the scale is in the middle, the cheese is at the bottom.
- **Draw the cut.** The cheese splits along the line your finger draws, whatever its shape, and weighs what it weighs to the gram. See Cutting.
- **Same core rules as the Unity game:** serve or bin, the scale's tilt is the only feedback before serving, the same ratings and star effects, patience, stars.
- **Ten levels, cleared in order.** Three with one cheese, three with two, three with three. Then a tenth, added at Tomas's request, where the scale is broken.
- **Each cheese has its own weight [Call]:** the same order needs a different wedge from each cheese, so a new cheese is a new thing to learn.
- **The team's 3D models,** shrunk for phones.

## Non-goals

Ads, purchases, coins, iPhone, endless mode, and changes to the Unity game.

## Anti-goals

- Any number or slice count that shows a piece's size **before** it is served.
- A free redo. If binning costs nothing, everyone recuts until the scale is level.
- A finger that hides the cut. The line stays drawn behind it, and the part that will come off lights up.

## Approaches

- **A. Live 3D with the team's models.** Chosen. The wheel, wedge and scale all have to move, and the models are only a few hundred polygons each.
- **B. Pre-made pictures of the 3D models.** Smooth on any phone, but every piece would need its own picture.
- **C. Flat 2D drawings.** Simplest, but throws away the team's art.

## Rules

### Cheeses

| Cheese | Rats call it | One slice | Whole wheel |
|---|---|---|---|
| Gouda | soft | 10 g | 320 g |
| Cheddar | mild | 15 g | 480 g |
| Parmesan | crumbly | 20 g | 640 g |

The card that introduces a cheese gives the weight of a whole wheel, so you can reason "a quarter is 80 g". Orders give the flavour and grams, never slices.

### Cutting

- Put a finger on or near the cheese, draw, and lift to cut. The line can be straight, curved, or in to the middle and back out for a wedge.
- It has to get from one edge to another. Lifting before that cuts nothing and costs nothing, which is also how you change your mind. A line that stops just short of an edge is carried on to it [Call].
- **The smaller part goes on the scale [Call].** It lights up while you draw, so you see what you'll get.
- What's left stays on the board in whatever shape it is, and the next cut starts from that.
- A line over a gap takes only the biggest chunk it cuts off [Call]. Loops in a line are ignored, and shaky lines are evened out a little.
- **Every cut adds to the scale, and the turn goes on.** Too little? Cut a bit more. Only serving, or the rat giving up, ends the turn.
- **The first cut is free. Every one after it costs a fifth of the rat's patience [Call: the amount],** whatever its size. It's one free cut per rat: binning doesn't bring it back. That leaves room for one or two top-ups, but not for chipping away. A cut never takes the last 1.5 seconds, so there's always a moment to serve [Call].
- A cut's cost is shown: that piece of the patience bar turns red and drops off, the order shakes, and the rat shudders and huffs.
- **Cheese never runs out.** Once a cheese has less than a third of a wheel left, or less than twice what's still missing plus 2 slices, a whole wheel takes its place [Call: the numbers]. The doubling is because only the smaller part of a cut goes on the scale.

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
| 10, broken scale | all | 6 | 35 s | 4-12 |

- When a cheese is new, the first two rats ask for it. Every cheese in a level is asked for at least once.
- You start each level with 3 stars of 5. Finish with **at least 3** to clear it. Hitting 0 ends the level at once.
- Clearing earns cheese wedges: one for 3 stars, two for 4, three for 4.5. The best result is saved, and levels can be replayed.
- **Level 10 has a broken scale.** It never moves, so weight is judged by eye alone. It's stuck crooked with a "BROKEN" note on it, because stuck level would look like a perfect weight [Call]. The card before the level says so too. The rules and scoring are the same, and serving still shows the grams.
- Clearing level 10 finishes the game: a closing screen with the wedge total and the team's credits.

### Serving

- Everything on the scale is judged together. Points off = slices away from the order to the nearest slice, plus 2 if any piece is the wrong cheese, at most 4.
- **Changed from the Unity game [Call]:** there, weight was only 60% of the score, so with the right cheese even a hopeless cut rated "OK" and cost nothing. Levels with one cheese couldn't be lost by cutting badly. A perfect weight of the wrong cheese is still "OK", as before.
- 0 to 4 points off: Perfect +0.25, Good 0, OK 0, Bad −0.25, Terrible −0.5 stars.
- **First-cut bonus:** +0.25 for a Perfect or Good weight on a rat's very first cut. Topping up or binning loses it. Perfect used to be worth 0.5 by itself. It was halved because topping up makes it much easier, and at 0.5 you'd reach five stars without ever needing the bonus [Call: the numbers].
- The bonus is celebrated: a "First cut!" sign, confetti, its own fanfare, and the rat spins as it jumps.
- **After** serving, the game shows what was cut and what was asked for, in grams [Call]. That is how the player learns.
- A rat that runs out of patience costs 1 star. Whatever was on the scale is binned for no extra stars, and the next rat starts with it empty.

### Binning

- Bin clears everything off the scale and costs a quarter star at once [Call: the amount]. The same rat keeps waiting, with no extra time.
- The grams are counted as wasted. In the Unity game the cost was the round's limited stock.

### The scale

Tilt = (piece − order) ÷ order, held to ±1, easing into place. Level is spot on. Cheese side up when too light or empty.

## Screens

Title and level map, a card before each level, the shop, pause, level result, how to play (opens by itself on the first launch, and is at the top of Settings), settings (sound, music, vibration), and a tuning page in test builds only.

## Browser version (itch.io)

The same game and rules, exported for the web. A mouse draws the cut as a finger does.

- A wide window keeps the phone shape in the middle, with plain bars at the sides. Tall windows are filled.
- No tuning page (it's a release build), and the vibration setting only shows on phones.
- No threads, so it needs no special setting on itch.io.

## Edge cases

- A second finger, or the app losing focus, rubs out the line and never cuts.
- A line that runs over a button carries on, and never presses it.
- However someone scribbles, no cheese appears or disappears.
- The phone's back button pauses, and closes a card that is open.
- Leaving the app pauses the level.
- A damaged save starts fresh instead of crashing.

## Where it lives

`godot/` in this repo. The Unity project is untouched.

## Needs the team

Grady, Giuls and Franco made the art. They should agree before this is published or charged for.
