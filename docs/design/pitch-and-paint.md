# Pitch, paint, bark vessels and glued shafts: worked by hand

First draft on main (pull request 1173), part of [hands-on crafting](../roadmap/hands-on-crafting.md).
The plan was approved by Block on a card ("Build it as planned", 2026-12-28).
This is an early draft that may change; a branch that changes it updates this file.
It covers 18 crafts, listed in `data/hand_moves/pitch.json`.

## On a flat stone: pitch, salve, tar and paint

These work as [clay](clay-forming.md) does: one gold place at a time, and `ClayForm` runs the clicks.
A craft with `"clay": "slab"` starts as things on a flat stone, and `SlabMoveModels` draws them.

| Step | A place is | What the player sees |
|---|---|---|
| Melt resin | one lump, pushed to the warm side | it goes from dull to shining |
| Fold in ash, ochre, wax or fat | half the heap, folded over and then pressed down with right click | the colours become one (`tone`) |
| Roll up bark | one roll | a flat sheet becomes a roll |
| Scrape tar | one strip, out to both gold ends | black tar gathers, the stone is clean behind it |
| Grind paint | one round on the gold ring, each wider than the last | pale streaks go as the colour spreads |

- **The warm side** is the side the nearest working fire is on (`ClayForm.face_fire`, kept in the workpiece as `warm`, in quarter turns).
  Melting, folding in and scraping tar are refused with no fire beside the stone, as the recipes asked before.
- **Scorching:** aim at a lump that shines and the box under the crosshair warns; the first click on it only warns too, and the next scorches it, once a lump.
  Nothing is timed.
- **Off the gold** a click still does the place, but it is uneven there.
  Folding is the only step here with a right click.

### A poor batch

Pitch, tar, salve and paint carry no quality, so there was nothing for bad work to lower.
A batch with scorched, uneven or streaky places is a **poor batch** instead (`PoorBatch`, stack key `poor`, the share it lost).
This way was picked by the project's coordinator (a Claude session) on 2026-12-28 from Block's rule that bad work only lowers quality (question 109103); Block saw it described with the video and test build ("that looks good", 2026-12-28) and can change it.

- **As glue** it gives less of the glue's bonus, and the worst gives none; it is never worse than leaving the glue out.
- **As salve** it heals less.
- **As paint** its mark is fainter, but lasts as long: the face keeps `[mark, colour, -1, strength]`.
- Cob, mortar, plaster and limewash go on slower ([soft things](soft-things.md)).
- It seals bark, burns in a torch, tints and marks maps as a good batch does.
- Its name says "[poor batch]", and it stays in a stack of its own.

## Bark boxes, tubs, buckets and the log pail

Worked like [hand moves](hand-moves.md): hold left click and go from mark to mark.
`"vessel"` gives the size in 2 cm columns, and `VesselMoveModels` draws it: the sides fold up, holes are pierced round the rim and stitched one to the next, and pitch runs down each corner in a dark line.
The log pail is hewn and hollowed, its rim bored for the handle, and its end grain sealed.
Stitches and seams go in order; one skipped sits loose.
Without pitch at hand the optional seal is left out, as before.

## Arrow, dart, sickle and tooth chisel

The point is seated, warm pitch dabbed on the joint and the binding wound over it; the arrow and dart get their feathers, the sickle its groove, pitch and flakes (`HaftMoveModels`).
The arrow's and dart's glue is a single dab, so it can't be left with a bare spot; the sickle's groove and the chisel's joint can.

## Adding one

A line in `data/hand_moves/pitch.json`: `recipes`, the shape it starts as, and a look for each stage.
Give it `"batch": true` when what it makes has no quality of its own.
`HandMoves.validate` refuses an entry that doesn't fit its recipe at startup.
Tests: `tests/smoke_pitch_moves.gd` for the rules, `tests/smoke_hand_moves.gd` for aiming at every place.
