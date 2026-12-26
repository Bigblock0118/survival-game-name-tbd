# Crab apple and wild cherry uses (2026-12-24)

Block answered question 3441 (b): crab apples and wild cherries dry on the rack, stew in a pot and go through the berry press into juice, then wine.

- Eight new items: dried crab apple rings, dried cherries, stewed crab apples, stewed cherries, crab apple mash, cherry mash, apple pomace, and cherry skins and stones.
- Four new liquids: crab apple juice fermenting into crab apple wine, and cherry juice (a red dye) fermenting into cherry wine; both wines sour into vinegar.
- No new code paths: drying, boiling, stews, the mortar, straining and the press all read the new data.
  The one code change is the fermenting message, which now names what the juice became.
- Art from `tools/items/fruit_uses_art.py` (icons and ground models), shown to Block as `previews/fruit/fruit_uses_v1.png` and approved by him (2026-12-24).
- Tests: new step `smoke_fruit_uses`.
- Open: questions 4100 to 4102 (numbers, honey and jam, the leftovers).
