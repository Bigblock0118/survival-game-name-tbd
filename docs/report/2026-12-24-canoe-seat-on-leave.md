# Canoe seat freed when a rider leaves (2026-12-24)

Codex's post-merge review of pull request 658 (dugout canoes) found that a co-op player who left the game while sitting in a canoe kept its seat.
`NetSync.leave_player` parked the player without clearing the canoe's "rider", so its target line still said someone sat in it, and the seat was freed only when another player next tried to get in, without telling clients.

- `NetSync.leave_player` now calls `Canoes.get_out` before parking the player: the canoe is left empty and afloat, and the change goes to every client.
- `Canoes.taken`, which frees a seat held by a player not in the game (an older save), now tells clients too.
- No design change, no save version change.

## Tests

- `tests/smoke_canoes.gd` gains `_rider_leaves`: a second player gets in, leaves the game, the canoe is empty and its target line no longer says someone sits in it, another player gets in, the leaver comes back out of the canoe, and a seat held by a player not in the game is free to take.
  Without the fix two of those checks fail.
