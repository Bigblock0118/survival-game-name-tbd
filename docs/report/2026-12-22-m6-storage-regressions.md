# M6 storage regression fixes (Codex, 2026-12-22 local)

Block asked for another repository review and to begin fixing bugs after the M6 audit (draft PR 533).
This is a focused correction pass, not a redesign of storage or survival.
The reviewed main was 7e6b0da; while work was underway, PR 468 (joiner's ghost terrain), 532 and 465 merged.
The branch rebased onto 28c6b0d, including those fixes without altering their work.

## Corrections

- Mixed woodpile withdrawals use `Inventory.piece_of` and `Inventory.drop_front` rather than independently reducing the stack count.
- If the accepted prefix spans several inventory slots, `Inventory.add` now preserves that prefix's order on its temporary bundle, so partial uptake cannot substitute one tree for another; the remaining pile preserves exactly the untaken wood and quality.
- The woodpile list sends a SHA-256 key of the selected stack snapshot instead of its item ID; the authority checks the row and key, refuses stale requests and leaves the pile and inventory unchanged.
  A normal change of seasoning progress does not invalidate the row until its condition changes, and the list refreshes when the actual pile order or contents change.
- `Woodpiles.add` refuses covered or lit charcoal clamps, including the nearby-ground route that used to bypass the direct-target refusal.
- Waking up cold recommends a sheltered spot by a fire and drying wet clothing instead of obsolete F6 prototype instructions.
- No change to capacities, recipes, tuning, controls or the save format.
  The co-op protocol increases to 3 because the existing woodpile request's string now identifies an exact row; both host and guests must use the same updated protocol.

## Tests

- The first local targeted Godot 4.8 stable run on the reviewed base passed 296 checks, 0 failed, including new real authority regressions for mixed material/quality, partial multi-slot transfer, full inventory, stale row, ordinary seasoning progress, hold E and both charcoal placement paths.
- Added a real loopback ENet regression to the existing co-op test, covering the guest's stale row and successful refreshed withdrawal on both peers.
- The rebased targeted run passed 356 checks, 0 failed, exit 0, including the real ENet guest stale-row regression.
- GitHub CI on code commit `cb978b9` passed all four smoke shards, both walk tests, GDScript lint and Windows export.
- Claude reviewed the changes against main and the open PRs and reported clean merges; Block merged PR 537 on 2026-12-23.
- Real internet playtesting and a fresh camp's M6 progression remain to be done.

See the storage roadmap and current inventory design for the updated, unchanged storage rules.
