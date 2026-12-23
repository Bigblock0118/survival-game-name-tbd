# Fen and bog: design draft (started by Kyle, 2026-12-23)

Part of the plan in `ROADMAP.md`; number 2 on Block's ranked list in `docs/roadmap/biomes.md`.
Kyle asked to start it on 2026-12-23 ("start the bog"); Block decided that Kyle builds the biomes.
Its open choices are questions 3100 to 3109 (`docs/questions/q3100-fen-and-bog.md`).

## Status

- First art draft on branch `claude/project-thread-0al905`, not generated yet: the plants and the ground exist as art and data, and nothing places them in the world.
- Previews are with Kyle first (plants in each stage, the ground, a wide view in summer, autumn and winter); next step after his yes: a draft pull request, then generation.
- The branch carries the moor's art commit (branch `claude/project-thread-s7iess`: peat, peat half blocks, cotton grass) and reuses them; it merges after the moor's branch.
- Block had no branch or pull request for this biome when it was started (checked 2026-12-23).
- Not done on the branch: the in-game previews (one rough early summer view only; autumn, winter and the close views were not rendered), Kyle's yes on the look, generation, items and icons for what the plants give, the bog ground's slowing, the trackway, the field guide page, smoke checks.
  The smoke, boot and walk tests have not been run on it.
- The branch must be rebuilt on the moor's pull request 535 before it can merge: it carries the moor's first art commit, where heath and peat sit at the end of `data/blocks.json`, and `bog_moss_half` there breaks the first-64 rule (question 3109); the game starts with a warning about it.
- Known look problems from the rough view: the bog moss texture is too red and noisy, a pool close to the camera drew with a white rim, and the dark pool water is set by hand in the preview script (question 3103).
- Cloudberry for northern bogs is a proposal for later, with the northern forests.

## Decided

- Soft bog ground slows and tires you, refuses buildings and takes a trackway of hurdles or planks; no sinking (decided by Block, 2026-12-23, question 2504 (a)).
- The biome brings only the animals it needs (decided by Block, question 2507 (a)); ducks, geese and beavers already live on such ground.
- Its edges blend into the land round it over tens of metres (decided by Block, question 2508 (a)).
- None in the first 1024 m map (decided by Block, question 2502 (a)).
- Peat is the moor's peat: cut with the spade, dried in a peat stack (decided by Block, questions 2514 (b) and 2517 (a)); it is built with the moor, not twice.

## The draft (open until questions 3100 to 3109 are answered)

- **Where:** flat low ground on basin floors and lake margins beyond the first map, a local biome inside any cool or temperate climate (question 2501 (a)), more common going north.
- **Zones, from the dry edge in:** willow at the edge; sedge fen (tussock sedge, bog myrtle, reeds, rushes, cattails at the pools); then, in the larger ones, raised bog (a bog moss carpet over deep peat, dark pools, cotton grass, cranberry, bogbean at the pools' edges, a few dead pines).
- **Ground:** a bog moss block (the living moss skin over peat, `bog_moss` and its half block) on the raised bog, the moor's peat under it and round the pools, grass over peat in the fen.
- **Water:** shallow pools with dark, peat-stained water, unsafe to drink like pond water; frozen hard in winter like other still water.
- **Plants (art drafted):**
  - Cranberry: creeping on the moss; pink flowers in early summer, red berries from autumn that stay on through winter.
  - Bog myrtle: a waist-high bush of the fen; orange catkins on bare twigs in spring, scented grey-green leaves.
  - Bogbean: three broad leaflets standing out of the pools' edges; white frilled flower spikes in early summer.
  - Tussock sedge: the fen's main plant, a fountain of leaves on a dark stool; straw in winter.
  - Dead bog pine: thin, leaning, silver-grey snags on the raised bog.
  - Shared: cotton grass (the moor's), bog moss cushions, reeds, rushes, cattails and willow (already in the game).
- **Animals:** none new in a first draft.
- **Resources:** peat (with the moor); cranberries; bog myrtle; sedge; bog iron ore and bog oak are questions 3105 and 3106.
- **Cost:** generation would read the basin floor once per column on the workers, so playing costs nothing new; it changes generation, so it bumps `SaveSystem.VERSION` and rewrites the generation golden file, lined up with the sea (pull request 519), the moor and the wildwood.

## Art and tools

- Plant models and far sprites: `tools/plants/plants_voxel.py` (cranberry, bog_myrtle, bogbean, sedge, bog_pine_snag) and `tools/plants/far_sprites.py`.
- Ground textures: `tools/ground/bog_textures.py` (bog_moss_top_1, bog_moss_top_2, bog_moss_side), built on the moor's peat_side.
- Plant places `bog`, `bog_pool` and `fen` in `data/plants.json` are not used by generation yet, so these plants appear nowhere.
