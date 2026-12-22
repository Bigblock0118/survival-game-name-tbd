# Clay oven and sourdough bread

Decided by Block (question 2213, 2026-12-22, from the Vintage Story comparison): a domed clay oven, heated by burning wood inside it, then baking on its hot floor, and sourdough bread that keeps longer than flatbread; the oven and bread first.
Butter, vegetables soured in brine and sausages wait until later.
The choices made while building are questions 2250 to 2252 (on cards), and the rest are open questions 2253 to 2257 (`docs/questions/q2250-clay-oven-bread.md`).
Built from public knowledge of Neolithic and later clay bread ovens and sourdough only.

## The oven (`Oven`, `OvenModels`)

- Built on a cold fire pit, like the updraft kiln, from 12 cob (recommended in question 2250, pending Block's answer): the thick floor rim (4), the walls round a low door (8) and the dome (12).
  Not round a burning pit, nor with a kiln, furnace, pot, stones, pots or food in it, nor with solid ground or blocks crowding it.
- State on the fire entity: `e["oven"] = {"cob", "dry", "heat", "loaves", "fired_n", "sooted"}`.
  The pit stays the oven's floor and hearth: wood is laid, lit and fed through the door as in any fire, so lighting, fuel and ash use the fire code.
  An oven fire burns 0.85 times as fast as an open pit (`burn_mult`: the small door draws less air).
- Fresh cob walls are damp: they dry over 24 game hours, 4 times faster with a fire burning in it, and until then they hold no heat.
- A fire with flames in a dry oven heats it from cold to full in 1.5 game hours; damp wood can't take it as hot (capped at the fire's heat level, `Pottery.heat_level`).
  Full heat is 320 °C on the floor (`full_c`); inspect reads the temperature through `Units`.
  Without flames it cools from full to cold in 6 hours, and 0.3 times as fast on embers.
- Risen dough right-clicked onto the oven once the flames are down goes on its floor, up to 6 loaves, and bakes in 45 game minutes while the oven is at least 0.6 hot (about 196 °C).
  A loaf in the oven while flames burn chars, by the fire's own charring numbers (question 1292).
  E takes the last loaf out, baked or not; a loaf taken out half-baked starts again.
- Its walls are solid (`EntityManager.colliders_near`) and its box rises with the stage (`Oven.aabb`, up to 0.85 m).
- Hold E on a cold, empty oven knocks it down: cob not yet dried comes back, dried walls crumble.
- Look: `OvenModels` builds a beehive dome of cob from 5 cm cells (`VoxelShapes.cached_node`), one shared mesh per stage, damp or dry, and sooted (the inside and streaks up from the door, once it has been hot); loaves on its floor are pale dough, brown crust or black.
- Numbers in `data/fire.json` "oven".

## Sourdough (`Spoilage` ripening, `Paint.mix`)

- A stack whose item has `spoil.ripens_into` turns into that item, fresh, when its `keeps_h` is up (`Spoilage.ripen`), instead of spoiling, so souring and rising go by warmth the way spoiling does (twice as fast for every 10 °C over 10 °C, in the pack, on the ground, in storage).
  Its line reads "ready in" and "Becomes ..." instead of "fresh".
- **Flour and water** (`starter_mix`): grain flour right-clicked at open water, or anywhere while carrying 0.1 l of water (its `water_paint`, `Paint.mix`).
  It sours into a **sourdough starter** in 72 hours at 10 °C (recommended in question 2251, pending Block's answer).
- **Feeding:** a starter right-clicked with 0.1 l of water carried and a grain flour in the pack doubles and is fresh again (`water_paint` with `uses`).
  Unfed, a starter keeps 5 days at 10 °C and then goes off into rotten food.
- **Sourdough** (`bread_dough`, recipe `sourdough_dough`): a starter kneaded with 2 grain flour.
  Only grain flour makes raised bread; acorn and cattail flour stay flatbread (recommended in question 2252, pending Block's answer).
  It rises in 8 hours at 10 °C (about 4 in a warm room) into **risen dough**, which bakes in the oven (`bakes_into`) and sours and slumps (spoils) if left 6 hours more.
- **Sourdough loaf** (`sourdough_loaf`): 250 kcal, keeps 14 days at 10 °C against flatbread's 4.

## Art

- Icons and ground models of the five items from `tools/items/bread_art.py` (wooden bowl of paste, bubbling starter, dough on a board, risen dough, scored loaf); preview `previews/bread/bread_icons_v1.png` in the project files.
- The oven is drawn in code (`OvenModels`); preview `previews/clay-oven/oven_row.png` and `oven_close.png` (shot script `_shot_oven.gd` beside them; rendered with OpenGL here, so colours read lighter than in the game).
