# More knappable stones, larger stones, volcanic fields (2026-12-20)

Asked for by Block (2026-12-20): "more stones should be nappable beyond chert" and "nappable stones should be larger".
On a card he chose flint, quartzite and vein quartz plus volcanic rock (basalt and obsidian, with volcanic areas in world generation).
Branch `claude/project-thread-o48p7s`.
Previews: `previews/knapping-stones/` in the project files (`stones_v1`, `tools_by_stone_v1`, `rock_textures_v1`, `volcanic_field_map_v1`, `guide_knapping_stones_v1`), shown to Block before the art went in.
Open questions 1040 to 1044 (`docs/questions/q1040-knapping-stones.md`).

## What the player sees

- **Six knapping stones.** Chert stone, flint nodule, quartzite cobble, quartz lump, basalt cobble and obsidian lump, each with its own model and icon, and its own core once flakes are struck off.
  Every knapping recipe takes any of them; the flake, scraper, hand axe, axe and adze heads, knife blade and points made from one are that stone, drawn in its colour.
- **Larger.** A knapping stone is about 20 cm and 2 kg (was 13 cm and 1.2 kg); a core about 0.8 kg.
- **How they differ** (from their traits in `data/materials.json`): flint knaps best and holds its edge; chert and quartzite are good; vein quartz is hard to work; basalt is tough with a dull edge; obsidian has the sharpest edge but dulls quickly.
  Chert, flint and quartzite heat-treat; quartz, basalt and obsidian are refused at the fire pit with a reason.
- **Where they are found.** Chert as before on the limestone hills, a third of the stones on the outcrops are flint; river and stream banks and ford bars mix chert, flint, quartzite and quartz; caves turn up flint as well as chert.
  Breaking rock sometimes frees one: chert from chert, flint from limestone, quartz from granite, quartzite from sandstone, basalt and obsidian from their own rock.
- **Volcanic fields.** One in the first map (never in the start's own region) and in about three regions in ten beyond it: a low rise 70 to 120 m across with thin soil over basalt, bare basalt in tongues round the vent, obsidian in the ground near the vent, basalt cobbles and obsidian lumps lying about.
  New blocks: basalt and obsidian (with half blocks) and their rubble.
- **Field guide.** A new page, "Knapping stones", with a picture of the six stones, where each is found and which heat-treat; the volcanic country gets a paragraph on its page.

## How it works

- One item, the stone in its part material: `chert_nodule` and `chert_core` keep their ids (shown as "Knapping stone" and "Stone core"), with a `by_material` table (name, look, ground colour per stone) read by `ItemDefs.stack_name`, `stone_of` and `look_id`.
  Inventory slots, inspect text, workpieces and messages name a stack by its stone.
- `StoneLooks` (new) gives a knapped tool of another stone the look key `"<item>~<stone>"` and recolours the chert cells of its voxel model, held model and icon to the stone's colour; it recognises both neutral grey and the warm grey chert of question 962.
- `Salvage.quarry` reads a list of `quarried` entries, each with its rock and the stone it frees.
- World generation: `Geology.vent_of` and `volcanic` (static, worker-safe), basalt and obsidian in `Geology.rock` (now given the ground height), the rise and thin soil in `WorldGenerator._column_data`, and `GenPlacement.bank_stone` and `_volcanic_stones` (placed last in a column, so the ids of everything else keep their order).
- Save version 40: generated terrain, rock and stones change, and six new block states shift the later states (saves keep palettes by name).
- Art: `knap_stones_voxel.py` and `volcanic.py` in the art generator folder (project files); `export_voxel_items.py` includes the stones; the guide picture is `tools/guide/guide_art8.py`.

## Tests

- `tests/smoke_knap_stones.gd` (step `smoke_knap_stones`): materials and names per stone, size and weight, quarried stones, flakes keep their stone and flint beats quartz, the obsidian knife's look key and recolour (blade only), heat-treat refuses quartz and takes flint, the volcanic field (never at the start, exactly one in the first map, basalt with obsidian near the vent and none at the edge), the bank stone mix, and the new blocks in the generator's palette.
- `_test_answered_crafting`: breaking limestone may now free a flint nodule, never a chert one.
