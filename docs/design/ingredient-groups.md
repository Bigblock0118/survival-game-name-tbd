# Ingredient groups

Recipe steps that offer the same choices name one group, so a new glue or binding is added in one place (Block, 2026-12-30; the audit's "semantic ingredient tags").

- `data/ingredient_groups.json` lists each group: its choices in order, and what comes with each (`flag`, `glue`, `bonus`).
  The first choice is the plain one and carries nothing.
- A recipe step writes `"any_of": {"glue": 1}` (the group and how many) instead of `"uses"` and `"alt"`.
- `IngredientGroups.expand` turns that into `"uses"` and `"alt"` as `GameData` loads, mods included, so nothing else in the game knows about groups.
- `tools/progression/progression_check.py` expands them the same way.

| Group | Choices |
| --- | --- |
| stuffing | cut grass, down, raw wool |
| binding | cordage, copper wire |
| glue | spruce pitch, birch tar, ochre pitch, hide glue |
| fat | animal fat, tallow |
| sweetener | honeycomb, honey, birch syrup |

A step whose amounts or words differ from its group (3 animal fat or 2 tallow; "Lashed with copper wire") stays written out.
