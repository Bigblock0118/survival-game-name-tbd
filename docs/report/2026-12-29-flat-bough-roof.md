# Boughs on a sod hut, and a flat bough roof (2026-12-29)

Block built a sod hut and the boughs would not roof it, then asked for a flat bough roof over it.
Pull request 1291.

## What was wrong
`Roofs.is_wall_top` only counted blocks that carry, and laid sod and dirt blocks do not, so a right-click with boughs on a sod wall top did nothing as a roof and the boughs went down as a brush pile (`That can't take a bough covering` in the plan).

## What changed
- Laid sod and dirt blocks are wall tops: boughs, thatch and bark lie on them like on any wall.
- Boughs also lie flat: the covering names its level block (`roof_cover` `flat`: `bough_flat`), C cycles the pitch to "flat" for it, and a right-click on a wall top lays a level piece in the block above.
  The next piece beside a flat one lies level and hangs one block past a wall (`hang_reach`), so a one-block ring closes with no beam.
- A flat piece is a roof state (name ending `_flat`): it seals, covers, burns and takes down like the sloped coverings, gives its three boughs back and falls as boughs when its wall goes.

## Checks
`tests/smoke_flat_bough_roof.gd` (44 checks) and 16 related steps (531).

## Not done
Thatch and bark flat, sod over a flat bough roof (questions 129101 and 129102), and the wider "building mechanics need to mesh better" (Block was asked what did not mesh).
