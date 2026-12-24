# Fen and bog: design draft (started by Kyle, 2026-12-23)

Part of the plan in `ROADMAP.md`; number 2 on Block's ranked list in `docs/roadmap/biomes.md`.
Kyle asked to start it on 2026-12-23 ("start the bog"); Block decided that Kyle builds the biomes.
Its open choices are questions 3100 to 3109 (`docs/questions/q3100-fen-and-bog.md`).

## Status

- First draft on main (pull request 556), partly built: what is left is listed below.
  Kyle said to send it to Block on 2026-12-24; the newest art had not been seen on his graphics card then.
- First draft of generation (`Fens`, `docs/design/fen-and-bog.md`): some basin lakes beyond the first map lie in a fen, a ring of flat wet grass with bare peat in its hollows, and the wider fens hold a raised bog of bog moss over deep peat on one side.
  Trees stay off the moss and the peat, and the fen keeps only a few small birches.
  How wide and how common they are is a first draft (30 to 110 m out from the shore; about 4 lakes in 10 north of the start and 1 in 4 south), not decided: question 3102.
  Tussock sedge and bog myrtle grow on the fen's grass, cranberry on the bog's moss and bogbean at the fen lake's edge; the dead bog pine is not placed (question 3107).
  Save version 77 on the branch (main is at 74, the wildwood; 75 and 76 are held by other open pull requests).
- **Who makes the art (decided by Kyle, 2026-12-23):** ChatGPT makes every visual asset of this biome (the cranberry, bog myrtle, bogbean, tussock sedge and dead bog pine voxel models, their growth stages and far sprites).
  Kyle approves ChatGPT's previews and hands over the finished assets before they go in; Claude sessions don't make, redesign, replace or overwrite them, and work only on game rules, generation and wiring that doesn't clash with the art.
  The five plants' models and far sprites on this branch are ChatGPT's (Codex's draft pull request 577 into this branch; Kyle said to fit them in, 2026-12-23): 36 models and 36 sprites, made by `tools/plants/bog_models.py`, which `tools/plants/plants_voxel.py` calls, with the approved files and preview sheets in `docs/previews/codex-fen-bog/`.
  The far sprites are ChatGPT's own files, not drawn again by `tools/plants/far_sprites.py`: don't run it for these five plants.
  The bog moss ground textures a Claude session drew before that are still placeholders.
- First draft on the branch: the soft ground rules of question 2504 (`SoftGround`, `docs/design/soft-ground.md`): slowing, tiring and refusing buildings. The trackway is not built (question 3108).
- The branch is built on the moor as merged to `main` (pull request 535, 2026-12-23): its peat, heath and moor plants are the moor's own, and the copies this branch carried before are gone.
- What the plants give is on the branch (Kyle, question 3104 (a)): cranberries, bog myrtle leaves and, from sedge, cut grass; bogbean gives nothing yet (`look_only` in `data/plants.json`).
  The two new items' inventory icons are ChatGPT's (Codex's draft pull request 678 into this branch, handed over by Kyle, 2026-12-23; preview in `docs/previews/codex-bog-item-icons/`).
  Their ground models are ChatGPT's too, from the same cells as the icons (`assets/models/voxel_items_bog.json`, pull request 702 merged into this branch; handed over by Kyle, 2026-12-24).
  The mead flavouring and the fly repellent are not built.
- Not done: Kyle's yes on the look, the two items' ground models, the dead bog pine, dark pool water, the trackway, the field guide page, a look at a generated fen on a real graphics card.
- Block had no branch or pull request for this biome (checked 2026-12-23, again after main at pull request 536).
- Cloudberry for northern bogs is a proposal for later, with the northern forests.

## Decided

- Soft bog ground slows and tires you, refuses buildings and takes a trackway of hurdles or planks; no sinking (decided by Block, 2026-12-23, question 2504 (a)).
- The biome brings only the animals it needs (decided by Block, question 2507 (a)); ducks, geese and beavers already live on such ground.
- Its edges blend into the land round it over tens of metres (decided by Block, question 2508 (a)).
- None in the first 1024 m map (decided by Block, question 2502 (a)).
- Fens and bogs form on flat low ground round lakes and on basin floors beyond the first map: small ones are all fen, the larger ones have a raised bog in the middle (decided by Kyle, 2026-12-23, question 3101 (a)).
- The raised bog's ground is one full bog moss block with no half block: bogs are flat, and their edges step down on peat or grass (decided by Kyle, 2026-12-23, question 3109 (a)).
  It takes the last free state among the generator's first 64 beside the wildwood's two.
- What the plants give (decided by Kyle, 2026-12-23, question 3104 (a)): cranberries are a sour food from autumn that keeps well; bog myrtle leaves are a flavouring for mead and, once biting flies exist, a repellent; sedge gives thatch and bedding like tall grass; bogbean nothing yet.
- Peat is the moor's peat: cut with the spade, dried in a peat stack (decided by Block, questions 2514 (b) and 2517 (a)); it is built with the moor, not twice.

## The draft (open until questions 3100 to 3109 are answered)

- **Where:** flat low ground on basin floors and lake margins beyond the first map, a local biome inside any cool or temperate climate (question 2501 (a)), more common going north.
- **Zones, from the dry edge in:** willow at the edge; sedge fen (tussock sedge, bog myrtle, reeds, rushes, cattails at the pools); then, in the larger ones, raised bog (a bog moss carpet over deep peat, dark pools, cotton grass, cranberry, bogbean at the pools' edges, a few dead pines).
- **Ground:** a bog moss block (the living moss skin over peat, `bog_moss`) on the raised bog, the moor's peat under it and round the pools, grass over peat in the fen.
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
- **Cost:** generation asks each pond of a chunk column once whether it is a fen lake, on the workers, so playing costs nothing new; it changes generation beyond the first map, so it bumps `SaveSystem.VERSION` (the golden file's fingerprint of the first 1024 m is unchanged).

## Art and tools

- Plant models and far sprites: `tools/plants/plants_voxel.py` (cranberry, bog_myrtle, bogbean, sedge, bog_pine_snag) and `tools/plants/far_sprites.py`.
- Ground textures: `tools/ground/bog_textures.py` (bog_moss_top_1, bog_moss_top_2, bog_moss_side), built on the moor's peat_side.
- Plant places `fen` (a fen's wet grass), `bog` (the bog's moss) and `bog_pool` (the fen lake's edge) are read by `GenPlacement` for the four plants placed; winter picking of cranberries (the berries stay on) is not built.
