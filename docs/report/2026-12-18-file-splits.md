# Splitting the biggest files (question 531)

Asked for by Block after the code health review (2026-12-18: "co-op fixes, then file splits"), branch `claude/project-thread-170jz1`.
The player sees no change: code moved as it was, in the same order.

## What moved

- `PlaceUses.route` (`scripts/gameplay/place_uses.gd`) is what a right-click with a held item does: the old body of `GameAuthority.request_place`, which now only finds the stack and forwards.
- `Interactions.route` (`scripts/gameplay/interactions.gd`) is what E does: the old body of `GameAuthority.request_interact`.
- `PieceMeshes` (`scripts/entities/piece_meshes.gd`) builds the trap, kept beehive, compost bin, mortar, pit liner, bark bucket, log trough and food store meshes, moved out of `EntityViews`; each takes the `EntityViews` for its shared surface materials (`ev._surf`) and water surfaces.
- `game_authority.gd` went from 1,157 to 954 lines and `entity_views.gd` from 3,205 to 2,552.

## Where new code goes

- A new right-click use is a `wants`/`use` pair in its place in `PlaceUses`; `RightClick` still decides which right-clicks the player sends.
- A new E use goes in `Interactions`.
- A new placed piece's mesh goes in `PieceMeshes` or a helper of its own like it.

## Tested

- Full smoke test, all 4 shards: 3,268 passed, 0 failed; boot test prints "BOOT TEST DONE".
- After merging main (the season look): the co-op, workpiece and season look steps pass (115, 0 failed).
