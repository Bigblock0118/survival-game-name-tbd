# Clay formed like a coil pot (pull request 1133)

Asked for by Block (2026-12-28): "Then begin the clay systems."
A first version was swept from mark to mark like the hides; Block, on its picture: "The coil cost system worked well, can we do something similar with other clay forming, it's hard to tell from pictures but this looks a bit confusing."
So this is the second version, worked the way coil pots are.
It carries on [slice 1](2026-12-28-hand-moves.md) and [slice 2](2026-12-28-hide-moves.md); the plan is [`docs/roadmap/hands-on-crafting.md`](../roadmap/hands-on-crafting.md) and the design [`docs/design/clay-forming.md`](../design/clay-forming.md).

## What changed

- 37 crafts are formed piece by piece instead of by holding a button: cob, daub, straw clay, mud bricks, fireclay and its bricks, mortar, plaster and limewash, the clay moulds and cores, the furnace lining, shaft and tuyere, wattle and daub, mud-brick and brick blocks, and the chimney; a fired pot or bowl is broken up at its marks.
- The finished shape stands in gold, left click lays the next piece out to it, right click smooths it in.
- A heap is folded over from each side until it is one colour, a mould is laid in strips and hollowed, a furnace wall goes up in rings, bricks and stones come off a pile beside the work.
- Laid wide of the gold it is uneven, and laid over an unsmoothed piece it leaves a seam: a little less quality, never a lost piece.
- The box under the crosshair no longer jumps up for a frame when what it says changes; that was so for every target.
- One more clay craft is a line in `data/hand_moves/clay.json`.

## Measured

Played in the real game with mouse events, turning no faster than a hand does, against the held button before.

| Craft | By hand | Clicks | Held button before |
|---|---|---|---|
| Axe mould | 6.2 s | 12 | 6.0 s |
| Wattle and daub | 6.4 s | 14 | 5.6 s |
| Mud bricks | 6.9 s | 14 | 6.2 s |
| Chimney | 8.8 s | 18 | 8.4 s |
| Furnace lining | 11.0 s | 22 | 10.4 s |

The other 32 use the same steps and were not timed one by one.

With practice (question 109102: two pieces a click from skill 20) it should be quicker than before, which is not measured.

## Choices that are mine, not Block's

- "Coil cost" is read as the coil pots, and "other clay forming" as all 37 crafts, mixing included.
- Two clicks for each piece at half the time each, and how far off counts as uneven (questions 113301 and 113302, as built until a playtest).
- The daub on a framed wall waits for the carpentry slice, and paint, pitch and glue for the rest of slice 3.

## Tests

`tests/smoke_hand_moves.gd`: every piece of every craft can be laid from four places a player might stand, and each click changes what is seen; mud bricks and a furnace lining are made from start to end, one of them badly; a practised hand lays more.
No save version change: a piece begun before keeps its progress.
