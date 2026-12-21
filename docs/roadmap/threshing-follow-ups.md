# Threshing and grain follow-ups

Block answered the open questions of `docs/questions/q1480-threshing-and-crushing.md` on cards (2026-12-21).
Five of the answers need building.
Each is built on its own commit, with its smoke checks, its field guide text and its design file updated.

## Indoors is still air (question 1484, answered by Block: (a))

- Built: a threshing floor inside a closed room winnows in still air (`Pounding.indoors`, `Pounding.wind_ms`).
  The crosshair box says "still air indoors" when a basket is held there.
- Design: `docs/design/pounding.md`.

## Granite and basalt crushing stones (question 1486, answered by Block: (a))

- Built: `granite_slab` and `basalt_slab` items and slab blocks (quarried from granite and basalt, 6% and 5% of breaks), recipes `crushing_stone_granite` and `crushing_stone_basalt`, and wear on the crushing stone: sandstone wears fastest, basalt slowest, and a worn-out stone crumbles to rubble (this also means a sandstone stone now wears out, which it did not before).
- Art (icons, ground models, the stones' colours in `PoundingVoxels`) from `tools/items/grain_art.py`; preview `/mnt/project-files/previews/grain/grain_slabs_v1.png`, waiting on Block's look.
