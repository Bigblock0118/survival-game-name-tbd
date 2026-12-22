# Copper bar and sheet from the trip hammer (2026-12-22)

Asked for by Block (question 1901 (b): the trip hammer draws ingots into sheet and bar; on a card: an ingot goes in as a bar, a bar goes back in as sheet).

- New items `copper_bar` (a square bar about 22 cm long) and `copper_sheet` (about 22 cm square), each 0.5 kg like the ingot.
- `copper_cake` and `copper_bar` carry `draws_into`; the trip hammer takes them (`Machines.entry`) for `draw_kj` (40 kJ) apiece and hands back the drawn piece at the same quality, its copper work-hardened (`Machines.drawn`).
- Both melt down again in a crucible or shaft furnace like an ingot (`metal.json` smelting charge), and the "Leads to" lines name the trip hammer (`WorldUses`).
- Art (`tools/items/power_art.py`): icons and ground models in finer cells; preview `previews/power/copper_bar_sheet_v1.png`, approved by Block.
- Field guide: the trip hammer paragraph and item notes.
- Question 1904, what bar and sheet are used for, answered by Block (drawn pieces and riveted vessels); those recipes come next, each with an art preview.
- Tests: `tests/smoke_power.gd` `_draws` (what the hammer takes, the work, bars from ingots at the same quality, work-hardened, sheet from bars, remelting).
