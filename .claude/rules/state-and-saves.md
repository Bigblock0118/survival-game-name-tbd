---
paths:
  - "scripts/gameplay/**/*.gd"
  - "scripts/save/**/*.gd"
  - "scripts/net/**/*.gd"
---

# Item stacks, saving and co-op

Asked for by Block (2026-12-28): two short checklists for the things that have to be wired in several places at once.
It adds no new rule: "Architecture" in `CLAUDE.md` and the design files linked below say how these work.
Claude Code loads this file by itself when a session reads or edits a matching file; other agents read it before changing those folders.

## A new key on an item stack

- Read `docs/design/stack-state.md` where it exists (pull request 1141).
  With `StackState` there, a new key keeps differing stacks apart with no line added; add it to `PROGRESS` only if it can be averaged and to `HOLDS` if it is an amount inside one thing.
- Without `StackState` on the branch, compare the key in `Inventory.same_kind` and carry or average it in `Inventory._merge`.
- A key that changes with time while carried goes through `CarriedStacks` where it exists, not `Inventory.stacks`.
- Follow the key through every place that moves or copies a stack, and test each one it can reach: piles on the ground (`GroundSpots`), storage and spoiling (`Storage`, `Spoilage`), chutes, mills and machines, and trade (`Settlements`).

## New state the authority or a player keeps

- Say whether it is saved.
  A saved one is written in `to_save` (or the entity) and read in `from_save` with a default, and a change to the save format bumps `SaveSystem.VERSION` (skill `bump-save-version`).
- An unsaved `set_meta` about players, things or hours is cleared on load: add it to `LoadReset.keys` in `scripts/save/load_reset.gd` where that file exists, or clear it in `GameAuthority.from_save`, unless its own `from_save` drops it.
  A cache keyed by `VoxelWorld.edit_count` needs nothing.
- A cooldown kept in real time in the player's dictionary is reset in `GameAuthority.from_save` for the players and in `NetSync.join_player` for someone coming back from `away`.
- State a client must see lives in entities, chunks, the player's dictionary or `NetSync.shared_state()` (`docs/design/coop.md`, "Checklist for a new system").

## A new `request_*`

- Add the override in `ReplicaAuthority` and its entry, with the argument types after the player id, in `ReplicaAuthority.FORWARDED`.
- Check what the host is sent: floats are finite, and ids, cells and targets are ones the player could have named.
  Where `scripts/net/request_check.gd` exists, a last argument that is what the player aims at puts the request's name in `RequestCheck.AIMED` (in `CELLS` if it names half blocks), and a new key in a target gets its type in `RequestCheck.TARGET`.

## A new view on a client

- `WorldStart.surroundings` runs before a joined player has their own id, so a view that keeps a player id is given the new one in `main._on_net_joined`.
- A panel reads `main.local_pid` or its own `pid`, never `1`.

## Before the pull request

- Add smoke checks for the new key, save round trip and forwarded call: nothing fails by itself when one of the lines above is forgotten.
