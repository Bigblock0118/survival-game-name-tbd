# The clay oven and sourdough bread (2026-12-22)

Decided by Block (question 2213 (a): a domed clay oven and sourdough bread first, from the Vintage Story comparison).
Built on the recommended answers to questions 2250 to 2252 while Block's cards wait.

- New helper `Oven` (`scripts/gameplay/oven.gd`) with its state on the fire entity, like `Kiln`: 12 cob raise a beehive dome over a cold fire pit; it dries for a day, a fire inside heats it, and once the flames are down risen dough bakes on its hot floor while the walls give the heat back.
  Bread in the flames chars; inspect reads the floor's temperature through `Units`; hold E knocks it down.
- New look `OvenModels` (`scripts/entities/oven_models.gd`): the dome in 5 cm cob cells by stage, darker while damp, sooted once hot, and the loaves on its floor.
- `Spoilage` gains `spoil.ripens_into`: a stack turns into the next item, fresh, when its time is up, so a starter sours and dough rises by warmth wherever it is (`GameData` checks it).
- `Paint.mix` (stirring into water) gains `uses`, so a starter is fed with a grain flour and water and doubles.
- Items `starter_mix`, `sourdough_starter`, `bread_dough`, `risen_dough`, `sourdough_loaf` (icons and ground models from `tools/items/bread_art.py`), recipe `sourdough_dough`, journal entry "Built a clay oven", target box lines (`OvenHints`), field guide page "The clay oven and sourdough bread".
- Shared files: one or two lines each in `place_uses.gd`, `interactions.gd`, `take_up.gd`, `fires.gd`, `entity_manager.gd`, `fire_meshes.gd`, `fire_hints.gd`, `liquid_hints.gd` and `kiln.gd` (no kiln round an oven).
  No new `request_*`: it works through `request_place`, `request_interact` and hold E, so co-op clients use it as they do the kiln.
  No save version change: the oven is new keys on a fire entity, and old saves have none.
- Tests: `tests/smoke_oven.gd` (step `smoke_oven`): starter, feeding, rising by warmth, the dough recipe, building, drying, heating, baking, charring, cooling, knocking down, the looks.
- Open questions 2253 to 2257.
