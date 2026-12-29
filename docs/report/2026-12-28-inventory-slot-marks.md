# State on the slot, drag lights, Put matching away and the load culprits

Block's list, 2026-12-28 ("Inventory: Show Physical State on the Slot"), built after the screen's new layout.

- Built: the wood, damp, soak and contents marks (`SlotMarks`); slots lighting and dimming while a stack is carried (`DragHints`); right-click to put one down mid-drag; "Put matching away" on open storage (`PutAway`); heaviest stacks when the load is pointed at (`LoadCulprits`); a switch and an item filter for filling a worn basket before the hotbar (`BagRules`).
- How it works is in [`docs/design/inventory.md`](../design/inventory.md).
- Two points differ from the list: a carried crucible is always cold (it can't be lifted hot), so its bar shows set metal; and the marks also show on the HUD's hotbar, which draws the same slot.
- Godot 4.8 cancels a drag on a right press, so the panel takes right clicks in `_input` while dragging.
- Checks: `tests/smoke_inventory_marks.gd`.
- Still to do: a field guide picture of the marks, once their look is settled.
