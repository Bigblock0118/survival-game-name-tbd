# Hand moves, slice 3: clay (pull request SLICE3)

Asked for by Block (2026-12-28): "Then begin the clay systems."
Carries on [slice 1](2026-12-28-hand-moves.md) and [slice 2](2026-12-28-hide-moves.md) to Block's answers to questions 109101 to 109103; the plan is [`docs/roadmap/hands-on-crafting.md`](../roadmap/hands-on-crafting.md) and the design [`docs/design/hand-moves.md`](../design/hand-moves.md).

## What changed

- 37 crafts are worked place by place instead of by holding a button: cob, daub, straw clay, mud bricks, fireclay and its bricks, mortar, plaster and limewash, the clay moulds and cores, the furnace lining, shaft and tuyere, wattle and daub, mud-brick and brick blocks, the chimney, and breaking up a fired pot or bowl.
- A heap starts as clay, sand and grass lying side by side, and each patch turns to one colour as it is worked.
- A mould is patted out to a block and its hollow cut in the shape of the tool it casts.
- A furnace wall goes up ring on ring, and the hole at its foot is cut through at the end.
- Bricks and stones are laid one at a time on their mortar.
- One more clay craft is a line in `data/hand_moves/clay.json`.

## Measured

Played in the real game with mouse and key events, turning no faster than a hand does, against the held button before.
The times include turning to the piece at the start.

| Craft | By hand | Held button before |
|---|---|---|
| Mud-brick block | 3.4 s | 3.2 s |
| Tuyere | 3.8 s | 4.0 s |
| Wattle and daub | 5.7 s | 5.6 s |
| Breaking a pot | 6.8 s | 6.0 s |
| Mud bricks | 7.1 s | 6.2 s |
| Cob | 7.2 s | 6.2 s |
| Sickle mould | 7.6 s | 7.0 s |
| Chimney | 8.8 s | 8.4 s |
| Socketed axe mould | 9.6 s | 9.0 s |
| Furnace lining | 11.4 s | 10.4 s |
| Furnace shaft | 15.3 s | 14.4 s |

So most clay crafts take up to a second longer than before for an unpractised player, where the plan aims for no longer than today; practice (question 109102: two places a stroke from skill 20) should bring them under it, which is not measured.

## Choices that are mine, not Block's

- "Clay systems" is read as everything mixed, pressed, cut and built from clay; coil pots were aimed at already.
- Mixing, shaping and cutting go in any order; rings, bricks and laid stones go in turn.
- The daub on a framed wall waits for the carpentry slice, and paint, pitch and glue for the rest of slice 3.

## Tests

`tests/smoke_hand_moves.gd`: every listed craft has its places and changes with each stroke, and mud bricks and a furnace lining are made from start to end.
No save version change: a piece begun before keeps its progress.
