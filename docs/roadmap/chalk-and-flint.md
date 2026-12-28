# Chalk with flint bands

Asked for by Block (2026-12-27), item 4 of the short list from the missing blocks research ("these are good additions we can start on now as well"; "we are building them now, Kyle is waiting on a credit reset to go back to working on this project").
Chalk cliffs were listed under the shore biomes in `docs/roadmap/biomes.md` ("Shores along Kyle's coast"), which Kyle planned; Block asked for chalk to be built now while Kyle is away, so Kyle can carry on from it.
Started 2026-12-27 on branch `claude/chalk-flint-bands` (draft pull request 986): questions 98601 to 98603 answered by Block the same day. First draft built on the branch: belts, flint bands, blocks, items, recipes, guide page and tests (report: `docs/report/2026-12-27-chalk-and-flint.md`); Block OK'd the chalk and flint art from the preview ("Those look good", 2026-12-27, previews/chalk/chalk_flint_v2.png). Chalk cobble looks (`chalk_cobble`, with `flint_band` marked as chalk) and the marker stone are in, and the branch took save version 100 with the generation golden written again.

## What is there today

- `Geology` lays granite, then sandstone, shale and, from 13 blocks above the base of the beds, limestone with 3.5% chert; breaking limestone frees a flint nodule 3% of the time (`data/items.json`, flint `quarried`).
- Limestone outcrops show at the surface as bare rock hills (`WorldGenerator.outcrop_r`); the beds fold, so limestone also shows on hillsides and in cuts.
- Flint is black glass in a white rind (`docs/design/rock-and-soil.md`), the best knapping stone, and today it is rare: 3% of broken limestone.

## Scope

- Chalk as a rock: soft, pure white, fine-grained limestone that forms the top of the limestone beds in some places, with flint laid in it as bands, which is how flint lies in real chalk (rows of nodules along the bedding every metre or so, a black line across a white cliff face).
- Flint bands: a block (`flint_band`, chalk full of black nodules) laid in a thin bed at set heights in the chalk, so a chalk face shows black stripes.
  Breaking one frees flint nodules far more often than limestone does.
- Chalk rubble as the broken form, for the kiln (burns to lime like limestone, softer and purer), and ground in the mortar to a white chalk powder that thins limewash and works as a white pigment (Block, question 98603).
- Not here: sea cliffs and shore biomes themselves (Kyle's, `ocean-and-coasts.md`; chalk only has to look right where a chalk bed meets the sea), seabird eggs and rope-ladder ledges, the chalk grassland plants and animals (a later biome pass, if Block wants one), marble and other metamorphic rock.

## Draft design (a proposal until Block or Kyle answer its questions)

- **Where chalk lies:** in belts of the upper limestone beds where chalk replaces limestone, with the ragged edge the volcanic fields and slate belts use, so they read as "chalk downs".
  The ground over chalk gets a thin, pale, lime-rich soil (two blocks at most, with bare chalk patches along the middle of a belt) so hillsides show white where the soil is cut.
  Where a belt meets the sea (Kyle's coast, `Sea.shore_dist`), the terrain already makes a face, and the face is white.
- **Flint bands in the chalk:** one block thick every 5 to 8 blocks of chalk, patchy rather than unbroken (about 60% of columns along a band); plain chalk also frees a flint nodule fairly often when broken (about 12%; Block, question 98602, bands plus nodules).
  A band reads as a black stripe in any cut face, so players can find flint by reading a cliff.
- **Blocks:** `chalk`, `chalk_rubble`, `chalk_half`, `flint_band`, `flint_band_half` (the half blocks are the half-metre steps all rock has): 5 generated states.
  Chalk is toughness 2.5 (a bone or wooden tool does little, stone digs it), weaker than limestone (4.0); its rubble is `chalk_rubble`.
  Chalk gets no dry stone walls: it crumbles in frost and weathers away, which is why real chalk country built in flint and timber (decided by the design, open to Block).
- **Items:** `chalk_rubble` (bulk, burns to lime in the kiln) and `chalk_powder` (ground from rubble in the mortar).
  `flint_band` breaks to `chalk_rubble` and frees a flint nodule 55% of the time (`quarried` entry on the flint item, as limestone does at 3%).
- **Art:** chalk texture (white with fine grey flecks and faint bedding), flint band texture (a wandering seam of lumpy flint pieces in the chalk, four looks for the side and two for the top, chosen per block), rubble and half variants and the `chalk_rubble` icon, in the game's 64 x 64 stylised style; a preview goes to Block before any of it goes in.
- **Field guide:** a chalk page and the flint page updated: where flint lies, how to read a chalk face.
- **How it fits the other rock branches:** pull request 982 puts slate belts into the shale beds and iron ore into an ironstone bed in the shale or slate; this branch only touches `Geology.rock`'s limestone branch (`s >= LIMESTONE_FROM`), so the two don't overlap, and hot springs (983) and boulders (984) read the rock below without changing it.
- **Flint looked like a domino (Block, 2026-12-28, playing test build 6):** each flint block was a white square with three rows of identical black ovals, laid in dead-level rows of 4 m patches.
  Redrawn as one wandering seam of lumpy pieces with a pale rind, in four side looks and two top looks (`tools/ground/chalk_textures.py`), and `Geology.chalk_rock` now lets a band rise and fall up to `CHALK_FLINT_WAVE` (1.6) blocks along a face and roughens the patch edges with a 2 m hash.
  Block looked at a before and after picture (`previews/chalk/chalk_flint_natural_v1.png`): "that looks alot better" (2026-12-28).
  The layout changes what the seed makes, so this branch took a save version of its own.
- **Save version and generation golden:** this changes what the seed makes, so the branch takes main's next save version and writes `tests/golden/generation.txt` again only just before it is marked ready (Block, question 4600).

## Open questions

None open. Questions 98601 to 98603 in `docs/questions/q98600-chalk-and-flint.md` are answered by Block (2026-12-27): chalk downs plus white sea cliffs, flint bands plus loose nodules, lime and white powder.
