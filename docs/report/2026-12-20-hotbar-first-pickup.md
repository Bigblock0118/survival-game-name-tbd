# Hotbar first on pick-up (2026-12-20)

Asked for by Kyle: "make the new items you pick appear in the hot bar first till it is filled".

- `Inventory._auto_order` now gives every item the same empty-slot order: the hotbar, then the back container, then belt pouches.
  Before, only tools went to the hotbar first; materials went to the basket first and the hotbar last.
- A back container still goes on the back first, and matching stacks are still topped up before any empty slot is used (hotbar first).
- Everything that adds to the inventory goes through `Inventory.add`, so picking up, gathering, crafting, taking from placed storage by hold E and respawn pick-ups all follow it.
- The carrying page of the field guide says so.
- Smoke checks: the inventory step now checks loose dirt and full blocks fill the hotbar before the basket, and the basket takes what doesn't fit.
- Older checks that gave something and expected it in the basket now shift-click it there first (`_into_basket` in `tests/smoke_test.gd`: dropping a full basket, setting the grass basket down full), and the belt pouch check fills the hotbar before checking that a pouch takes small things.
- Full smoke test, all 4 shards: 0 failed.
