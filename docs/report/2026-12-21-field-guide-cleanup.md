# Field guide cleanup (asked for by Block, 2026-12-21)

Block asked whether the field guide holds anything that isn't crafting or gameplay the player needs, then asked for the four problems found to be fixed and for clear redundancy to go.
Branch: `claude/project-thread-r4xiqh`.

## What changed in the player's guide

- "Where to find things" no longer says the land is "about 512 m across"; it now starts "Around where you start", and "The wider land" says how far it runs (about 8 km each way).
- "Day, night and time" no longer ends with the F6 debug line about skipping time.
- The rotten food page links to "Compost and manure" instead of saying composting "comes later".
- "Reading the screen" no longer lists every Options setting.
  It says F1 lists every control and where each option is.
  The Options line (graphics, sound, HUD size, text size, HUD width, the HUD growing on big screens) moved into the F1 help in `hud.gd`.
- "Where to find things" no longer repeats the "Small signs" sentence; "Reading the world" already has it.

## Checked and kept

- Every other page is crafting, survival or world mechanics, or how to use the screen and controls (first day, reading the screen, hands and belt, co-op, emotes, maps).
- "Raiders" is a short page, but other pages and `tests/smoke_guide.gd` link to it, so it stays.

## Tested

- `test_guide`, `smoke_guide`, `test_hud` and `test_review_fixes` pass.
- `test_m2_gathering` run alone (`--only`) fails one check ("felled trees dropped green sticks"), on main too without this change; the full run in CI covers it.
