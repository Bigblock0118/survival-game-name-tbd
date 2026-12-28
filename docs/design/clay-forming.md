# Clay forming: laid piece by piece like a coil pot

First draft on main (pull request 1133), part of [hands-on crafting](../roadmap/hands-on-crafting.md).
Block, 2026-12-28, after a first version swept like the hides: "The coil cost system worked well, can we do something similar with other clay forming, it's hard to tell from pictures but this looks a bit confusing."
"Coil cost" was read as the coil pots ([pottery](pottery.md)), so all other clay forming follows them.
This is an early draft that may change; a branch that changes it updates this file.

## What the player does

- The finished shape stands in thin gold from the start of a step, and the next piece in thick gold.
- **Left click** lays that piece where you aim, out to the gold line: a strip of a mould's block, a ring of a furnace wall, a brick, a scoop out of a hollow, half the heap folded over.
  The outline turns white when a click lays it right and amber when it would come out uneven.
- **Right click** smooths in what was laid (outlined in blue); only that finishes the piece.
  Chopping the grass has nothing to smooth: one click a cut.
- The clay still to use lies beside the work and shrinks; bricks and stones wait in a pile.
- **Laid off the gold** (up to 8 cm) it is uneven, and **laid over an unsmoothed piece** it leaves a seam: each is a loose place of [hand moves](hand-moves.md), a little less quality and never a lost piece (question 109103).
- **Practice** lays two or three pieces with one click, and one right click smooths them all (question 109102).
- Each click takes half a swing, so a craft takes the time it did when the button was held.
- Breaking up a fired pot or bowl is still struck at its marks.

| Step | A piece is | Smoothed in by |
|---|---|---|
| Mixing cob, daub, mortar | half the heap folded over, from each side in turn | pressing it down |
| Blocks, bricks, cores | a strip laid out to both ends | smoothing it into the last |
| Hollows, peg holes | a scoop | smoothing the hollow |
| Furnace lining and shaft | a whole ring | smoothing it into the ring below |
| The hole at a wall's foot | a cut, on the side you stand | smoothing its edge |
| Tuyere | clay round part of the stick, then each end opened | rolling, smoothing |
| Brick blocks, chimney | a brick or stone on its outline | tapping it down |
| Wattle and daub | a strip across the panel | pressing, smoothing |

## Which crafts

The 37 in `data/hand_moves/clay.json`: cob, daub, straw clay, mud bricks, fireclay and its bricks, lime mortar, plaster and chalk limewash, the eleven clay moulds and the clay cores, the furnace lining, shaft and tuyere, wattle and daub, mud-brick and brick blocks, the chimney, and breaking up a fired pot or bowl.

A craft names what it starts as (`clay`: lump, panel, pot, bowl or brick) and a look for each stage.
A look has a `hint` and the words for its two clicks, `lay` and `smooth`.
A stage can name `as` (whose colours the clay takes), `shape` (rows of letters: `#` clay, `o` a hollow, `p` a peg hole), `across` 0 (pieces side by side, not one behind the other), `h` (how thick), `set` (the bricks or stones laid, from `sets`: x, z, width, depth in 2 cm columns, course), `bed`, and `r` and `tall` for a wall in rings.
A stage has one piece for each of its hits.
`HandMoves.validate` refuses an entry that doesn't fit its recipe at startup.

## How it is built

- `ClayForm` (`scripts/gameplay/clay_form.gd`): the rules: which piece is next, what waits to be smoothed, why a click does nothing, what it costs to be off.
- `ClayMoveModels` (`scripts/entities/clay_move_models.gd`): where the pieces lie, how each looks laid and smoothed, the gold lines (`marks`) and the aim (`cell_at`); the parts of a stage that don't change are worked out once and kept.
- A ring counts as aimed at when the look line meets it standing up, as a coil does, or from above, whichever is nearer, so it can be laid from close by.
- A click travels as a coil's does: `request_craft_weave(pid, id, cell, over)`, already passed on in co-op, with the piece and how far off it is in `cell`.
- On the workpiece, for the stage being worked: `lay` (pieces laid and not smoothed), `offs`, `seams`, and `side` (which side of a wall its hole is on).
  They clear when the stage ends, and a piece begun before this keeps its hits, so the save version is unchanged.
- The crosshair box is short and sits above the hotbar while clay is worked (`HandMoveHints`, `HUD.target_bottom`).
