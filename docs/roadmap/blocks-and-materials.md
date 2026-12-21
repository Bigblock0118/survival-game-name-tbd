# Blocks and materials

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

**Room for many block types (decided by Block):** the game's planning leaves room for many block types to be added, each with multiple variants and properties.
The block storage has to grow for this (see "Block data" under "Open questions").

**Scale (estimated by Block):** about 200 block types in early development and over 800 by the Iron Age; the full game may need more.

The list below is Block's planned blocks to add or improve, from the Stone Age to early copper (decided by Block).
They are planned, not yet placed in a milestone, like the "Stone Age slice features not yet placed in a milestone" list.
A good portion of these come with M5 building, and which ones is decided while working on M4 and M5 (both decided by Block).
The notes in brackets say what is already built, or where a matching decision already sits.

- **Approach:**
  - Keep the 1 m block / 0.5 m cell structure. Most placed building pieces are processed or loose forms. Trees, raw logs, fires and workpieces stay entities.
  - Carry species, condition, moisture and processing as data on the item or block, rather than as dozens of separate block types, where possible (see "Block data" under "Open questions").
  - Furnaces, bloomeries and charcoal pits work better as structures (player-built assemblies with their own state) than as single block types.
- **Natural ground and rock** (built: grass and sod, dirt, sand, gravel, clay, granite, limestone, chert and water):
  - Topsoil, separate from the dirt beneath it, with more organic matter.
  - Packed earth or trampled dirt, from foot traffic or deliberate tamping (M5 places packed earth).
    [Packed earth from foot traffic is built: see "Trails from packed ground" under M4.
    Tamping it on purpose is still to come.]
  - Mud (wet clay and dirt).
  - Peat or leaf-mould soil, in limited areas.
  - More rock for variety and later prospecting: sandstone, basalt or another volcanic rock, and a second knappable stone (flint or obsidian).
    [Built (branch `claude/project-thread-o48p7s`): Block chose (2026-12-20) flint, quartzite and vein quartz plus volcanic fields with basalt and obsidian, all knappable, and knapping stones made larger (about 20 cm); sandstone came with world generation phase 2.
    Open questions 1040 to 1044.
    Block answered on 2026-12-21 and it is built on branch `claude/project-thread-ei7t0d`: obsidian edges also cut faster (question 1040), only flint, chert, quartzite and quartz strike pyrite sparks (1041), basalt and quartzite cobbles also serve as hammerstones (1042); volcanic field frequency and ground size stay as built (1043, 1044).
    Numbers: questions 1400 and 1401.]
  - Ore-bearing rock later (copper-stained limestone or granite, native copper pockets), starting as visual variants of the existing rock (M8 prospecting).
  - Loose forms: loose dirt, sand, gravel and clay are built; topsoil piles are new.
- **Wood products** (trees and raw logs stay entities; these are crafted and placed):
  - Debarked log sections (full or half), split logs or half-rounds, and cut timber and beams of rectangular section (M5 places logs, cut timber and beams; beams are grid shapes, decided by Block: see "Beams and roofs on the grid" under M5).
  - Planks, rough split or sawn.
  - Wood chips and kindling piles, loose (M4 has firewood scraps and kindling).
  - Bark sheets, as a thin covering or stacked.
  - Charcoal, loose or as a block (M8 charcoal pit).
  - Ash piles (ash is a decided Stone Age fertilizer; M4's fire pits build up ash that the wooden spade clears).
  - Species and condition travel with the piece, so the same plank block can burn, bear load and rot differently.
- **Stone products:**
  - Rubble (built for granite, limestone and chert; extend it to new rocks).
  - Fieldstone or rough building stone, picked and lightly shaped (M5 places rough stone).
  - Cut stone blocks, once better tools exist.
  - Slabs and stairs from rough or cut stone (M5 has oriented slabs and stairs).
  - Cobbles or rounded river stones (hammerstones from the stream are items now).
  - Crushed stone or gravel, processed.
  - Blades and cores stay items; larger worked stone (querns, anvils) may be entities or special blocks.
- **Clay, ceramics and earth building:**
  - Raw clay (built) and prepared (wedged) clay.
  - Mudbrick or cob (clay with fibre or sand, dried).
  - Fired clay and pottery fragments, loose (M8 grog).
  - Fireclay, as blocks or special forms (M8).
  - Simple fired brick: an optional early-copper stretch goal.
  - Packed or rammed earth walls, made from dirt and effort (M5 places packed earth).
  - Sod blocks and cut sod (built).
  - Wattle (stake and withy panels, as thin `panel` shapes on the grid, decided by Block) and daub (clay and fibre over the wattle). Withies come in M4.1.
- **Early metal, for the copper bridge (M8) and just after:**
  - Copper ore in rock or as concentrated pieces, crushed ore or concentrates, and native copper chunks.
  - Copper ingots or cast blanks: items first; large pieces could be blocks.
  - Slag.
  - Fireclay crucibles and tuyeres (often entities or special blocks), and the charcoal pit's contents (a structure, with temporary blocks while it burns).
- **Farming and utility:**
  - Tilled or loosened soil that carries moisture and fertility (farming has these soil traits).
  - Fertilized or amended soil, enriched with ash or compost (fertilizer is decided).
  - Path or packed-trail blocks. [Packed earth trails worn by walking are built: see "Trails from packed ground" under M4.]
  - Simple stake or withy fence segments, as `fence` shapes on the grid (decided by Block) (farming has pens of stakes and withies).
  - Bedding or leaf litter as thin ground cover (bedding comes in M5).
