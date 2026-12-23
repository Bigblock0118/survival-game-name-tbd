# Clay oven and sourdough bread

Decided by Block (question 2213, 2026-12-22, from the Vintage Story comparison): a domed clay oven, heated by burning wood inside it, then baking on its hot floor, and sourdough bread that keeps longer than flatbread; the oven and bread first.
Butter, vegetables soured in brine and sausages wait until later.
Block answered questions 2250 to 2252 on 2026-12-23 (cob on a fire pit; dough rises on its own, with no starter; every flour makes bread) and put pies off until after a bread playtest (question 2258).
He also answered questions 2253 (the dome keeps rain off its fire), 2254 (bread at full heat bakes as built), 2255 (roasts and flatbread too) and 2256 (hot walls warm the air while they cool) on 2026-12-23; the first, third and fourth are first draft on main (pull request 653), and question 2257 keeps the first-draft numbers until a playtest (`docs/questions/q2250-clay-oven-bread.md`).
Built from public knowledge of Neolithic and later clay bread ovens and sourdough only.

## The oven (`Oven`, `OvenModels`)

- Built on a cold fire pit, like the updraft kiln, from 12 cob (Block, question 2250): the thick floor rim (4), the walls round a low door (8) and the dome (12).
  Not round a burning pit, nor with a kiln, furnace, pot, stones, pots or food in it, nor with solid ground or blocks crowding it.
- State on the fire entity: `e["oven"] = {"cob", "dry", "heat", "loaves", "fired_n", "sooted"}`, each portion in `loaves` carrying its `kind` (`loaf`, `roast` or `flatbread`).
  The pit stays the oven's floor and hearth: wood is laid, lit and fed through the door as in any fire, so lighting, fuel and ash use the fire code.
  An oven fire burns 0.85 times as fast as an open pit (`burn_mult`: the small door draws less air).
- Fresh cob walls are damp: they dry over 24 game hours, 4 times faster with a fire burning in it, and until then they hold no heat.
- A fire with flames in a dry oven heats it from cold to full in 1.5 game hours; damp wood can't take it as hot (capped at the fire's heat level, `Pottery.heat_level`).
  Full heat is 320 °C on the floor (`full_c`); inspect reads the temperature through `Units`.
  Without flames it cools from full to cold in 6 hours, and 0.3 times as fast on embers.
- Risen dough right-clicked onto the oven once the flames are down goes on its floor, up to 6 portions, and bakes in 45 game minutes while the oven is at least 0.6 hot (about 196 °C).
  Meat and fish (`roast_items` in `data/fire.json`) roast on the floor in the same time, and flour or meal (a `cooks_into` ending in flatbread, bowl still needed) makes flatbread there in 15 game minutes (Block, question 2255).
  A portion in the oven while flames burn chars, by the fire's own charring numbers (question 1292).
  E takes the last portion out, done or not; a portion taken out half-done starts again.
  Roasting keeps freshness as cooking on a fire does: spoiled meat stays spoiled.
- The dome of a complete oven keeps rain off the fire inside it, so an oven can be fired in the rain (Block, question 2253; `Weather.rain_on_fire` stands down for it).
- A hot oven's walls warm the air round them while they cool, after the fire is out: `Oven.warmth_at` gives `warmth_c` at full heat, full within `warmth_full_m` and falling to 0 at `warmth_radius_m`, scaled by the oven's heat, and `Fires.warmth_at` counts whichever is warmer, flames or walls (Block, question 2256).
- Its walls are solid (`EntityManager.colliders_near`) and its box rises with the stage (`Oven.aabb`, up to 0.85 m).
- Hold E on a cold, empty oven knocks it down: cob not yet dried comes back, dried walls crumble.
- Look: `OvenModels` builds a beehive dome of cob from 5 cm cells (`VoxelShapes.cached_node`), one shared mesh per stage, damp or dry, and sooted (the inside and streaks up from the door, once it has been hot); portions on its floor are pale dough, brown crust or black for loaves, raw red or roasted brown for roasts, and a pale or golden disc for flatbreads.
- Numbers in `data/fire.json` "oven".

## Dough and bread (`Spoilage` ripening, `Paint.mix`)

- A stack whose item has `spoil.ripens_into` turns into that item, fresh, when its `keeps_h` is up (`Spoilage.ripen`), instead of spoiling, so rising goes by warmth the way spoiling does (twice as fast for every 10 °C over 10 °C, in the pack, on the ground, in storage).
  Its line reads "ready in" and "Becomes ..." instead of "fresh".
- **Dough** (`bread_dough`, `acorn_bread_dough`, `cattail_bread_dough`): 2 grain flour, acorn meal or cattail flour right-clicked at open water, or anywhere while carrying 0.2 l of water, with a bowl carried (the flour's `water_paint` with `uses` for the second flour and `bowl`; `Paint.missing` says what is lacking).
  No starter: the dough rises by itself, as wild-yeast sourdough (Block, question 2251), in 48 hours at 10 °C, about a day in a warm room, into **risen dough**, which bakes in the oven (`bakes_into`) and sours and slumps (spoils) if left 24 hours more at 10 °C.
- **Every flour makes bread** (Block, question 2252).
  Acorn and cattail have no gluten to hold the rise, so their loaves are lower and denser and keep less long.
- **Loaves:** grain `sourdough_loaf` 250 kcal, keeps 14 days at 10 °C; `acorn_loaf` 300 kcal with fat, keeps 8 days; `cattail_loaf` 230 kcal, keeps 7 days; flatbread keeps 4 to 5.
- Pies wait until after a bread playtest (Block, question 2258).

## Art

- Icons and ground models of the nine items from `tools/items/bread_art.py` (dough on a board, risen dough and a scored loaf, each in grain, darker acorn and paler cattail; the gluten-free loaves lower); preview `previews/bread/bread_icons_v2.png` in the project files, approved by Block (2026-12-23).
- The oven is drawn in code (`OvenModels`); preview `previews/clay-oven/oven_row.png` and `oven_close.png` (shot script `_shot_oven.gd` beside them; rendered with OpenGL here, so colours read lighter than in the game).
