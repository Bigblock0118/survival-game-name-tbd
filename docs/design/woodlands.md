# Kinds of forest (current design)

Part of "Current design" in `CLAUDE.md`. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.
Asked for by Kyle, 2026-12-28 ("maybe we should add dif wood forest like oak and the others", "keep it ralistike").

- **What it does:** outside the first 1024 m map the ground picks which kind of forest stands at a place (`Woodlands`, `scripts/world/woodlands.gd`), instead of one oak and birch mix on the lowland and one pine and spruce mix on the hills.
  The first map keeps the trees it had (Block, question 2502); the kinds come in over `FIRST_BLEND` (70 m) past its edge (`Woodlands.share`).
- **The kinds and their ground** (`Woodlands.weights`):
  - Oak wood: ordinary deep soil on the lowland; the commonest.
  - Birch wood: young woods, where storm or fire cleared the old one (the `young` noise), and the last woods under the mountains' tree line.
  - Pine wood: poor sandy ground (the `sand` noise), more so over sandstone beds and on dry hills.
  - Spruce wood: hills, more so where it is damp and going north.
  - Ash and elm wood: rich, damp ground (the `damp` noise) and chalk belts (`Geology.chalk`).
  - Yew grove: small dark groves on the chalk belts, nowhere else.
  - Larch wood: only in the taiga, which has spruce, pine, birch and larch woods by the same ground.
- **How a tree is picked:** each kind gets a score from the ground, the scores become shares (`EDGE` sets how sharply one gives way to the next), one roll picks the wood a tree belongs to and one the species in it (`MIX`, `TAIGA_MIX`: the kind's own tree is 56 to 82% of it).
  Two woods therefore mix along their edge over tens of metres (Block, question 2508).
  The noises are slow (patches about 300 to 1,000 m), and the hills, chalk and rock beds break them up.
- **What still goes on top** (`GenPlacement._place_trees`): elms by the lowland waters, the odd yew, the northern mixed forest's conifers (`_northern`), the wildwood, the floodplain's carr and the fen's small birches.
  Alders line streams, rivers and ponds within `ALDER_M` (17 m), `ALDER_SHARE` (60%) of the broadleaves there.
- **The wildwood** splits into beech woods on dry ground and chalk and linden woods on damp ground (`Woodlands.beech_share`: beech is 14 to 60% of its trees, beech and linden together 70%); its other trees stand in both.
  Its hills keep woods of their own (question 3306).
- **Climate edges:** the edges of the wildwood, the mixed forest and the taiga swing in slow bays up to `WorldGenerator.CLIMATE_BAY_M` (1,200 m) beyond the latitude they begin at, never short of it, so they don't run dead straight.
- **The same number of trees:** how dense the trees stand hasn't changed, only which tree each one is, and no tree model is new.
  A tree's kind costs about 15 microseconds, once, when its land is made.
- **Biome ids are unchanged** (`WorldGenerator.biome_at`), so animals, plants and wind read what they did.
  What grows under a tree follows its species: acorns in oak woods, ceps and fly agarics in birch woods.
- **For the player:** the Surroundings panel has a line "Forest: Oak wood" (`Woodlands.name_at`), and the field guide has the page "Kinds of forest" (`data/guide/woodlands.json`).
- **Tests:** `tests/smoke_woodlands.gd`.
