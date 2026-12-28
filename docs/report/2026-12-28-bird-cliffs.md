# Bird cliffs and the lone tree (2026-12-28)

Agent: Claude Code.
Owner: Block.
Pull request 1135.

## What changed

- Nest ledges on sea cliffs (question 4956, Kyle): `TidePools.ledge` cuts part of the higher cliffs 3 m under the top, and `GenPlacement._place_ledge_nests` puts gull nests there.
  They are too high to walk or jump to, and a rope ladder pegged at the top reaches them.
  Sea stacks are unchanged: they already hold nests on top, and a ladder is pegged from above, so a ledge part way up one could not be reached.
- A tree cell with no chance never gets a tree (question 3452, Block): the roll is compared with `>=`.
- Both change what the seed generates, so the save version is 118 (main was at 117); the first map in the golden file is unchanged apart from that line.

## Tests

`tests/smoke_bird_cliffs.gd` is new, and `tests/smoke_seabirds.gd` now allows gull nests on a cliff ledge off the islands.
