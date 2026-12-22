# Placed pieces give back one (2026-12-22)

Block's co-op game: "Panels duplicated when breaking and picking them up", not sure whether it happened alone too.

- **Cause:** `Shapes.place` kept a copy of the inventory stack in the placed block and meant to set its count to one, but set a stray key `n` instead of `count`.
  A wall panel placed from a stack of three remembered "three", and taking it down gave three back, so each place and take-down added the rest of the stack again (three panels became eleven in three rounds).
  World generation's pieces (`Shapes.stamp_generated`, camps' lean-tos) set the same stray key, but their stack was already one.
- **Alone too:** yes. The bug was in the authority's rules, which run the same alone and on a co-op host; the co-op sync (`NetSync`, `ReplicaAuthority`) sent the host's numbers faithfully. A client's break and take-back on loopback matched the host exactly.
  It showed in co-op because the playtest carried stacks of panels.
- **Fix:** the placed copy's `count` is set to one, and `Shapes._stack_of` (what every take-down, fall and fire reads) always gives one and drops the stray key, so pieces already standing in a save come down as one.
  Panels already multiplied in a save stay where they are.
- **Checks:** `tests/smoke_piece_stacks.gd` (step `smoke_piece_stacks`): three rounds of placing and taking down a panel from a stack of three stay at three (eleven before the fix), a door gives back one, a piece from an older save that kept five gives back one, a generated piece keeps one; and from `test_coop`, a client on loopback places a panel from a stack of three and takes it down, and both the host and the client count three.
  Without the fix three of the new checks fail.
- No save format change.
