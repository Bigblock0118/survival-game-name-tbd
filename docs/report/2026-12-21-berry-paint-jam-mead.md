# Berry paint, jam and berry mead (2026-12-21)

Asked for by Block (question 1463 (c): jam and berry mead later, and berry juice as a pigment; question 1497 (c): dye and paint, and juice boiled down with honey into a jam that keeps, answered on cards 2026-12-21).
Branch `claude/berry-paint-jam-mead`, stacked on `claude/stained-cloth-dye` (the dye PR), because both touch the berry juice lines in `data/survival.json`.
Design: `docs/design/juicing.md`.

## What the player sees

- Berry pulp (the leftover of straining) smeared on a block face paints a crimson mark, elderberry pulp a purple one.
  They are water paints: they fade over four game days and rain washes them off.
- Mash laid on a surface beside a fire and worked with honey, a honeycomb or birch syrup makes two jars of berry jam or elderberry jam, which keep for months.
- Liquid honey right-clicked onto a set-down container of berry or elderberry juice stirs in, and the honeyed juice ferments into berry mead after five days in a container that doesn't leak; open to the air it sours into vinegar.
- Jam has an icon and ground model in Block's voxel style (preview posted in the thread), and the field guide's berry page has paragraphs for jam, berry paint and berry mead.

## How it works

- Pulp gets a `paint` block (`Paint` takes it from there); `RightClick.eats` leaves a face-aimed pulp to paint.
- Jam is two `steps` recipes with `fire: true` and honey as an `alt`, like the honey flatbreads.
- `BerryMead` turns juice into the liquid `berry_must` (a juice's `honey_into`), which `Juicing.ferment` already ferments into `berry_mead`.
- No new `request_*`, no save version change.

## Tested

- New step `smoke_berry_preserves`; `smoke_dyes`, `smoke_juicing`, `smoke_guide` and `smoke_liquids_paint` still pass alongside it.

## Left

- Questions 1753 to 1755: jam from juice instead of mash, a better berry pigment, the honey numbers.
