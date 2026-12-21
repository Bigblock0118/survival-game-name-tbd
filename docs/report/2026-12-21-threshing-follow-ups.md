# 2026-12-21: threshing and grain follow-ups

Block answered the open questions about threshing and crushing on cards; five answers needed building (questions 1483, 1484, 1486, 1487, 1488).
Plan and per-question notes: `docs/roadmap/threshing-follow-ups.md`; design: `docs/design/pounding.md`.

## Built

- Winnowing indoors is in still air (`Pounding.indoors`, `Pounding.wind_ms`; question 1484).
- A flail, two sticks and a cordage, that beats ears twice as fast as a club (question 1483).
- Granite and basalt slabs (quarried, set down as slab blocks) that peck into crushing stones, plus wear on the crushing stone: sandstone wears fastest, basalt slowest, a worn-out stone crumbles into rubble (question 1486).
  This changes the sandstone crushing stone too: it now wears out after about 400 swings at quality 50.
- Straw as bedding (`straw_bedding`, a two-block `straw_bed`), thatch (`thatch_bundle_straw`), daub (`daub_straw`) and a poor fodder for kept goats and sheep (question 1487).
- A saddle quern (a third `Pounding` kind) and a rubbing stone: grain, dried cattail root and acorns grind faster than in the mortar, 8 at a time (question 1488).

## New items and art

- Items: `flail`, `granite_slab`, `basalt_slab`, `straw_bedding`, `saddle_quern`, `rubbing_stone`; block types `granite_slab`, `basalt_slab`, `straw_bed` (the thatch texture).
- Icons and ground models from `tools/items/grain_art.py` (`assets/models/voxel_items_grain.json`); the placed quern and the stones' colours are drawn by `PoundingVoxels`; the flail has a held model.
- Preview for Block's look before it is final: `/mnt/project-files/previews/grain/grain_v4.png`.

## Tests

- `tests/smoke_pounding.gd` (step `smoke_pounding`): indoors, flail, slabs and stone wear, straw uses and fodder, saddle quern.
