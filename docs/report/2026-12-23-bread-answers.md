# Bread: Block's answers to questions 2250 to 2252 (2026-12-23)

Block answered the clay oven cards on 2026-12-23: the oven stays cob daubed on a fire pit (2250, as built in PR 496), dough rises on its own with no starter (2251 (b)), and every flour makes bread (2252 (b)).
Block also put pies off until after a bread playtest (2258).

- No starter: the `starter_mix` and `sourdough_starter` items, their icons and ground models and the `sourdough_dough` recipe are gone.
  An old save holding either now carries an item the game no longer knows; they only existed on main for a few hours, so the save version is unchanged.
- Dough: 2 of a flour right-clicked with water carried (or at open water) and a bowl carried kneads into dough (`water_paint` with `uses` and the new `bowl` key; `Paint.missing` names what is lacking, and the target box shows it).
  It rises by itself in 48 hours at 10 °C, about a day in a warm room; risen dough now keeps 24 hours at 10 °C before it sours.
- Every flour: `acorn_bread_dough`, `acorn_risen_dough`, `acorn_loaf`, `cattail_bread_dough`, `cattail_risen_dough`, `cattail_loaf`, with icons and ground models from `tools/items/bread_art.py` (preview `previews/bread/bread_icons_v2.png` in the project files; Block: "those look good", 2026-12-23).
  Acorn and cattail loaves are lower and denser and keep 8 and 7 days at 10 °C against grain bread's 14.
- Field guide page "The clay oven and sourdough bread" rewritten for kneading, rising and the three flours; item lines added.
- Tests: `tests/smoke_oven.gd` checks the bowl, the second flour, rising by warmth, no starter, and the acorn and cattail paths and keeping times.
