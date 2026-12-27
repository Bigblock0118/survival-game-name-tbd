# Chalk with flint bands (pull request 986)

Asked for by Block (2026-12-27), item 4 of the missing blocks and terrain features short list; questions 98601 to 98603 answered by Block on cards the same day.

## What was built

- **Chalk downs.**
  `Geology.chalk` gives a belt strength (0 outside, 1 along the middle) for each column: belts 220 to 350 m wide, one every 1000 m, running in a direction picked by the seed, wandering and ragged-edged, none over a volcanic field or a granite moor.
  Where a belt crosses the ground, the upper limestone beds (from 13 blocks above the base of the beds) are chalk, down through the whole of them.
  The first map always holds a belt (the direction is kept so a 1024 m map is longer than one period along it).
- **Flint bands.**
  `Geology.chalk_rock` lays a `flint_band` block in one slot of every 6 blocks of chalk (a height the seed picks, so the band follows the beds as they fold), in 4 m patches, 65% of them filled.
- **Thin soil.**
  `WorldGenerator._column_data` thins the soil to two blocks over a belt (from strength 0.3) and leaves ragged bare chalk in about one column in ten along its middle.
  (A first try with one block and a quarter bare pushed the taiga's cloudberry count under its check, so the soil is thinned less.)
  Kyle's sea cliffs need nothing from this branch: where a belt meets the coast the cliff face is simply chalk.
- **Blocks:** `chalk`, `flint_band`, `chalk_rubble`, `chalk_half`, `flint_band_half`.
- **Items:** `chalk_rubble` (burns to quicklime in the kiln: `Kiln.is_lime` accepts an item with `burns_to_lime`; grinds in the mortar), `chalk_powder`, `white_paint` (recipe `white_paint`, fat paint), `white_water_paint`; the `limewash_chalk` recipe makes 6 limewash from one lime putty and one chalk powder.
- **Flint:** the flint nodule's `quarried` list gets `flint_band` at 55% and `chalk` at 12% (limestone stays at 3%).
- **Guide:** a "Chalk and flint" page in Mechanics, the block pages, sources, and a line in the flint paragraph of "Knapping stones".
- **Caves and old sites:** `Caves.is_rock` counts chalk and the flint band as rock, so caves and the fire-set adits can be cut in a chalk hill like a limestone one.
- **Not built:** dry stone walls of chalk (too soft, on purpose), the chalk grassland plants and animals.

## Numbers that are mine, not Block's

Belt width and spacing, the flint band spacing (every 6 blocks), 65% patch fill, 55% and 12% flint chances, chalk toughness 2.5, soil thinning from strength 0.3 to two blocks.
They are first-draft values to tune at a playtest.

## Tests

The ground models of the four items are the existing limestone, ochre and paint models recoloured (`tools/items/chalk_items_voxel.py`, `assets/models/voxel_items_chalk.json`).

`tests/smoke_chalk.gd`: the blocks and their halves, the belts' share of the first map, chalk only in the upper beds, bands one block thick, flint chances, kiln, mortar, paint and recipes.
