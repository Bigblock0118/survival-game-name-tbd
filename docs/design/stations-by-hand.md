# Work stations by hand

First draft (pull request PRNUM), the second of the systems in [hand work beyond crafting](../roadmap/hand-work.md).
Block asked for it on a card (2026-12-29: "You aim where to pound, grind or beat, and keep a steady rhythm at the spindle.") and picked "Build it as planned" for the short spec the same day.

## What the player does

Hold left click with the right tool and move from mark to mark, as on a [carcass](butchery.md) or a [piece worked by hand](hand-moves.md).
The next mark is gold, others that can be worked are pale, and the one aimed at is white.

| Station | Where to work | What the player sees |
|---|---|---|
| Mortar | the lumps still whole, any order | each breaks down; when all are fine the next lot rolls in |
| Crushing stone | the biggest pieces first, then the bits they split into | a piece splits in two, and the halves are crushed |
| Saddle quern | from one end of the dish to the other, then back | the grain behind the rubbing stone turns to flour |
| Threshing floor | the ears still standing | beaten ears go flat, with their grain beside them |
| Tossing grain | no marks: toss in a gust, or steadily in still air | the husks blow off downwind; the crosshair box says "a gust: toss now" |
| Drop spindle and both wheels | let go of right click for a moment at the mark on the bar, then go on | the spindle sinks as the thread fills |

- **A load takes as many strokes as before.** A round has a handful of places; each adds the work one swing always did, and a new round starts when all are done.
- **Bad work only costs time.** A stroke on a place that is done does nothing: no work, no wear, nothing lost.
- **Resting between tosses heaps the basket**, so waiting for a gust costs nothing. Tossing on without looking comes to about what it did before.
- **An uneven thread is a little weaker** (question 109103: never lost). A thread made with the rest is as good as every thread was before. Plying two threads into twine has no mark.
- **Practice** (question 109102): a stroke covers two places from level 20 of pounding and grinding and three from 55. From spinning 20 the rest may come a turn earlier or later.
- The grain-tossing basket is drawn in both hands and tossed (motion "toss"), and the spindle hangs in view while it turns.
- Mills, trip hammers and powered threshers work as before.

Cooking pots, dough and the foods made by holding the button stay as they are (Block, 2026-12-29).

## How it is built

- `StationWork` (rules): which places are open, what a stroke does, the round kept in the station's `"spots"` (missing on older saves: none done), the skill.
  `Pounding` and `Mortars` call it from their swings.
- `StationMarks` says where the places lie on each model, aims at them (`SpotAim`, as on carcasses), draws the marks and the lumps, ears and flour.
- `WindToss`: gusts and lulls from `Wind.at`, the heaped basket, and which way the husks drift.
  Numbers in the toss step's `wind` block in `data/survival.json`.
- `SpinRhythm`: the mark, the rest and what an uneven thread loses; used by `Spinning` and `SpinningWheels`.
  The half-spun thread keeps `"even"` once its rest was made.
- `SpinCue` draws the mark and the words on the progress bar and sinks the spindle.
- While hands are at work the crosshair box lists only what can be done, so it doesn't hide the work.
- No save format change: the new keys are optional.

## Tests

`tests/smoke_stations.gd` (fast tier): every place of every station is aimed at from over it, strokes per load as before, a done place does nothing, practice, an older save, gusts against lulls and tossing blindly, even and uneven thread.
