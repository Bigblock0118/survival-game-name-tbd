# What copper bar and sheet make (2026-12-22)

Asked for by Block (question 1904, on a card: bar into drawn pieces, sheet into riveted vessels and fittings).

- From a `copper_bar`, worked by hand with a hammer on a stone: `copper_nails` (40), `copper_rivets` (100), `copper_wire` (a coil), 12 `copper_awl` (`copper_awls_from_bar`) or 24 `copper_fishhook` (`copper_fishhooks_from_bar`).
- From a `copper_sheet`: `copper_hinge_straps` (a pair), and the `copper_pot`, riveted from two sheets with 30 rivets and a wire bail.
- The copper pot is a cooking pot (`fireproof`, 4 litres, `leak_l_per_hour` 0, `flame_life_h` 0 so `FirePots` never cracks it).
- Art: icons and ground models from `tools/items/power_art.py`; preview `previews/power/copper_from_stock_v1.png`.
- Field guide: the trip hammer paragraph and item notes.
- Open: question 1905, what nails, wire and strap hinges do.
- Tests: new step `smoke_copper_stock` (`tests/smoke_copper_stock.gd`): every recipe worked through by hand, and the pot.
