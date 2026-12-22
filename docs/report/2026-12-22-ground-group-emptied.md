# Script error when going back to a place seen before (2026-12-22)

Found by Kyle's grass distance thread while measuring on main: teleporting back to a spot visited earlier printed `Invalid access to property or key '(x, z)' on a base object of type 'Dictionary'` from `ChunkRenderer._step_groups` every frame.
Branch `claude/project-thread-c1s4t9`.

## Cause

A ground group (`GroundGroups`) that is wanted for joining is marked to join again whenever one of its chunks changes (`set_chunk`, `changed`).
When the change took away the group's last chunk (the chunk was let go, or meshed again with no ground), `set_chunk` dropped the group from `_chunks` but still marked it.
`to_build` then listed it, and `_step_groups` read `groups._chunks[g]`, which no longer existed: a script error that stopped the rest of that frame's group work (no joins or swaps for any group), and again on every frame after, since nothing cleared the mark.

## Fix

`GroundGroups.to_build` drops the marks of groups with no chunks left before listing what to join; a chunk coming back marks the group again, and a group still drawn is split by the next `check` as before.

## Tests

- New smoke check in `smoke_ground_groups`: a wanted group that loses its last chunk isn't listed to join and a renderer step gives no script error (it failed before the fix with the same error).
- Full smoke test: see the pull request.
