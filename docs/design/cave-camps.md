# Cave camps and cave paintings (current design)

Asked for by Kyle (2026-12-23: "can we add little camps in the caves? with cave paintings", "make them rare").
First draft on main (pull request 534); open questions 2520 to 2523 (`docs/questions/q2520-cave-camps.md`).

- `CaveCamps` (`scripts/world/cave_camps.gd`, numbers, loot and motifs in `data/discovery.json` "cave_camps") makes a few rare camps where people once lived under the rock.
- Where (question 2520, built as "both, mostly under shelters" until Kyle answers): a region whose roll (`CaveCamps.wants_shelter`, from the seed) comes under `shelter_chance` cuts its first rock shelter bigger (`shelter_grow`: wider, taller and deeper) in `Caves._shelters`; a chamber at least `deep_steps` steps along a karst system's main passage (`Caves._walk`) can hold one too, by `deep_chance` per region.
  `Caves.layout` lists these places in `rooms`, kept in the carving state and in the region's job (`_job["cave_rooms"]`).
- How rare (question 2521): about one camp per four 512 m regions over six test seeds; the test world's first 1024 m has one, under a shelter.
- `CaveCamps.place_region` runs once the region's entities are placed (`WorldGenerator.step_job`, in a frame of its own when the region has rooms, a few ms; or in `_finish_job` for a region made at once) and finds, from the column data and the generator's blocks only (no chunk is filled):
  - the floor cells under rock: the bottom of a cave span at least two blocks tall within `reach`, not water or a formation (`_floor_y`, read from the cave spans: reading every block from the generator cost about 15 ms a camp);
  - the hearth: the floor cell with room round it nearest `hearth_in_m` in from a shelter's mouth, or the middle of a chamber;
  - the bed: two floor cells end to end 2 to 4.5 m from the hearth, as deep in as it can be (`bed`, a leaf-litter bed laid by `CaveCamps.stamp` as its chunk column fills, through `Shapes.stamp_generated`);
  - up to `paintings_shelter` or `paintings_deep` painted faces: 2 by 2 rock blocks looking into the room with open air in front, a shelter's deepest first (its back wall) or a chamber's nearest the hearth.
- Its entities go with the region's other generated entities, after the abandoned camps': a cold hearth (`Fires.make_fire`, `ash`, and `char` kg of charcoal in it for paint, `Paint.take_charcoal`) and the `loot` (plus `loot_deep` in a chamber: a fat lamp, a bone needle, an antler tine) on free floor cells round it, nearest first; an entry with `chance` lies there only sometimes, rolled from the seed.
- The paintings are rock carving sites (`Carvings`, style "cave"): `WorldClues` draws them as decals (`assets/textures/carvings/carving_<id>_cave.png`), and standing in front of one copies its sketch (`assets/guide/carving_<id>.png`) into the journal with a link to the guide page it hints at (question 2522: eight motifs):
  - `cave_hands` — Hands on the rock (`entry:painting`)
  - `cave_deer` — The red deer herd (`entry:animals`)
  - `cave_boar` — The wounded boar (`entry:hunting`)
  - `cave_bear` — The great bear (`entry:hive_raiders`)
  - `cave_torch` — Light into the dark (`entry:lighting`)
  - `cave_waterbirds` — Waterbirds and fish (`entry:fishing`)
  - `cave_wolves_deer` — Wolves round a deer (`entry:hunting`)
  - `cave_family_fire` — A family round a fire (`entry:fire`)
  Their motifs are their own list (`CaveCamps.cfg()["motifs"]`, through `Carvings.all_motifs`), so outcrop carvings never pick one.
  A painting keeps the rock its blocks were generated as (`rock`), and is gone once any of them changes (`Carvings.intact`).
- Walking within `find_m` of a camp's hearth notes "Came upon an old camp in a cave" in the journal (`CaveCamps.step` from `Journal.step`).
- Sites are in the world's meta (`CaveCamps.sites_of`), not saved: the same seed finds them again.
- Art: `tools/caves/cave_paintings.py` draws the decals and sketches (red ochre filled with charcoal outlines, worn by the rock).
- Smoke checks: `tests/smoke_cave_camps.gd`.
