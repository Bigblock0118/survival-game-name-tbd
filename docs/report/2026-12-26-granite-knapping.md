# Granite cobbles knap into flakes and a hand axe

Block's playtest of 2026-12-26: "i cant make a granite axe or flake so it's still the seperate item".
Block chose "Granite too, poorer" on a card (2026-12-26).

- The five knapping recipes (`sharp_flakes`, `hand_axe`, `axe_head`, `adze_head`, `scraper`) now take granite as well as the stones that flake well.
- Limestone is still refused, as too soft to take an edge, with a new refuse text saying so.
- Granite already ranks poorly by its own traits (fracture 10, workability 15): it comes fifth of seven for an axe head and last of seven for a knife blade, so no new number was added.
- The refusal of granite in the knapping recipes was an extension in PR 870 that Block had not asked for; this undoes it.
- A hammerstone is still struck from granite, quartzite or basalt only.
- `tests/smoke_bank_cobbles.gd` and `tests/smoke_material_advice.gd` were changed on purpose to match.
- Guide text for the knapping stone, `docs/roadmap/m6-early-game-easing.md` and `docs/design/crafting.md` say the same.
- No save version change.
