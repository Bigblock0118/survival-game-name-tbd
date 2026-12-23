# M6 inventory move conservation (Block)

First draft on branch `codex/storage-move-guard` (pull request 611), separate from the contextual interactions and animation branches.
Dragging a worn cord belt into an empty slot of its own bark pouch reproduced an out-of-bounds slot write after the belt had already been removed, losing the belt, pouch and carried tools.
`Inventory.move` now refuses moves or swaps in either direction between the worn belt and its own loops or pouches, before changing a stack.
The same check covers leather belts, while taking a belt off into an ordinary inventory slot and putting it back on still preserves all nested stacks and tool condition.
Slot addresses must be canonical, and move quantities must be positive or the existing whole-stack sentinel (-1), so a malformed alias cannot bypass the guard and a zero-count move cannot leave a phantom stack.
The guard runs in the existing host authority path without a new request or any save-format change.
The field guide explains how to take off a belt without emptying its pouches.
Tests: 48 new authority-level checks exercise two belt types, moves to and from their attached slots, exact nested tool metadata, invalid addresses and quantities, normal splitting and merging, and ordinary removal and re-equipping.
Godot 4.8 focused smoke steps `test_guide,test_inventory,test_storage,smoke_bundles,test_answered_pouch,smoke_coop_workpieces`: 233 passed, 0 failed, exit 0.
Data-key and question-number checks pass; full smoke shards, walk, export and lint remain the CI gate.
Next: independent review, then playtest equipment moves and the separately reproduced stale placed-storage selection under co-op latency; no manual playtest was performed.
