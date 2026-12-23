# Fen and bog: design draft (started by Kyle, 2026-12-23)

Part of the plan in `ROADMAP.md`; number 2 on Block's ranked list in `docs/roadmap/biomes.md`.
Kyle asked to start it on 2026-12-23 ("start the bog"); Block decided that Kyle builds the biomes.
Its open choices are questions 3100 to 3109 (`docs/questions/q3100-fen-and-bog.md`).

## Status

- Partly built on branch `claude/project-thread-0al905` (draft pull request 556); nothing is generated yet, so no bog appears in the world.
- **Who makes the art (decided by Kyle, 2026-12-23):** ChatGPT makes every visual asset of this biome (the cranberry, bog myrtle, bogbean, tussock sedge and dead bog pine voxel models, their growth stages and far sprites).
  Kyle approves ChatGPT's previews and hands over the finished assets before they go in; Claude sessions don't make, redesign, replace or overwrite them, and work only on game rules, generation and wiring that doesn't clash with the art.
  The five plants' models and far sprites on this branch are ChatGPT's (Codex's draft pull request 577 into this branch; Kyle said to fit them in, 2026-12-23): 36 models and 36 sprites, made by `tools/plants/bog_models.py`, which `tools/plants/plants_voxel.py` calls, with the approved files and preview sheets in `docs/previews/codex-fen-bog/`.
  The far sprites are ChatGPT's own files, not drawn again by `tools/plants/far_sprites.py`: don't run it for these five plants.
  The bog moss ground textures a Claude session drew before that are still placeholders.
- First draft on the branch: the soft ground rules of question 2504 (`SoftGround`, `docs/design/soft-ground.md`): slowing, tiring and refusing buildings. The trackway is not built (question 3108).
- The branch carries the moor's first art commit (peat, cotton grass) from the branch of pull request 535, which has changed since; it is rebuilt on the moor once that merges.
  The moor's heath blocks, its peat half block and its five plant entries are left out of this branch's data so its checks pass; they come back with the moor's own pull request.
- The bog's five plant entries are out of `data/plants.json` for now, because every plant must give something and what they give is question 3104 (their items need ChatGPT's icons); the entries are in this branch's history (commit faf3075c) and go back in with the items.
- `bog_moss` has no half block on the branch (the first of question 3109's options, not decided).
- Not done: Kyle's yes on the look, generation, what the plants give (items and icons), the trackway, the field guide page.
  The full smoke, boot and walk tests have not been run; `--only=smoke_soft_ground` passes its own checks.
- Block had no branch or pull request for this biome (checked 2026-12-23, again after main at pull request 536).
- Cloudberry for northern bogs is a proposal for later, with the northern forests.

## Decided

- Soft bog ground slows and tires you, refuses buildings and takes a trackway of hurdles or planks; no sinking (decided by Block, 2026-12-23, question 2504 (a)).
- The biome brings only the animals it needs (decided by Block, question 2507 (a)); ducks, geese and beavers already live on such ground.
- Its edges blend into the land round it over tens of metres (decided by Block, question 2508 (a)).
- None in the first 1024 m map (decided by Block, question 2502 (a)).
- Fens and bogs form on flat low ground round lakes and on basin floors beyond the first map: small ones are all fen, the larger ones have a raised bog in the middle (decided by Kyle, 2026-12-23, question 3101 (a)).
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
