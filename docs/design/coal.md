# Coal and coke

First draft on main (pull request 1006), asked for by Block (2026-12-28), questions 100601 to 100603 (`docs/questions/q100600-coal-seams.md`); plan in `docs/roadmap/coal-seams.md`.

## Coal basins in the rock (`Geology`)

- One basin in each square of `Geology.COAL_CELL` (2800 m; the squares start at `COAL_OFF`, so the first map lies inside square (0, 0)), radius 300 to 450 m with a ragged edge (Block, question 100601 (a): basins 600 to 900 m across).
- Square (0, 0)'s basin lies 520 to 680 m from `Mountains.START` with its middle at least 250 m inside the map, radius 300 to 340 m, so every world has one reaching into the first map and none at the start; every other basin lies `COAL_MARGIN` inside its square, so a column needs only its own square's basin (`Geology.coal_basin_of`, `Geology.coal`).
- `Geology.column` packs how deep into a basin a column lies into its bed bits (`w`, 8 x the depth in fifteenths, read with `Geology.coal_in`); never over a volcanic field or a granite dome.
- In a basin the beds over the limestone are the coal measures (`Geology.coal_rock`), which is where coal lies in real coalfields: from `COAL_BASE` (12) blocks above the bottom of the limestone at the edge down to its bottom from depth `COAL_FULL` (0.6) in, so the basin's measures thicken toward its middle.
  In the measures, coal seams at 3, 9 and 15 blocks over the limestone's bottom (`COAL_SEAMS`), two blocks thick from depth `COAL_THICK` (0.45) in, else one; shale over each seam and sandstone between.
  So the middle of a basin holds three seams and its edge one or two, and they show as black stripes where a slope, stream or cliff cuts them; the ground is generally 0 to 24 blocks over the limestone's bottom in the first map, so the lowest seam shows in valleys and the top one under hills.
- A chalk belt over a basin wins: the chalk lies there, as the younger rock would.
- `fill_column`'s quick limestone run is skipped in a basin column, which goes block by block through `Geology.rock`.

## Blocks and items

- `coal` (toughness 1.8, softer than limestone: a hammerstone breaks it), `coal_rubble` ("Broken coal", yields the `coal` item), `coal_half`.
- `coal` (0.2 kg a lump, stack 64) and `coke` (0.12 kg), both bulk, with their own fuel materials (`data/materials.json`).

## Finding coal (Block, question 100602 (a))

- Coal is an ore to `MarkerStones` (`data/discovery.json` markers.ores): a lump lies on open ground over a seam within `ore_depth` blocks under the soil, like the copper and iron ore lumps.
- `CoalFuel.bank_lump`: inside a basin, `coal_fuel.bank_coal` (35%) of the stream-bank and gravel-bar cobbles (`GenPlacement`'s bank, ford and drainage-basin cobbles) are washed-down coal lumps instead; only the stone changes, never how many cobbles lie.

## Burning (Block, question 100603: "heat, smelting, forging, and coke"; `CoalFuel`)

- Coal and coke are fire pieces of kind fuel with a `fuel_material`, so they count in a fire's coal share (`e["coal"]`) like charcoal: charcoal's heat for a crucible, furnace or bloomery, the reducing bed for ore, the forge's heat.
  A right-click puts on the item's `handful` (coal 2, coke 3; charcoal keeps `charcoal_handful`).
- How raw coal and coke differ is Claude's reading of Block's answer (the choice was passed on to the thread), open to Block or Kyle:
  - Raw coal (`sulphurous` on the item) is as hot as charcoal and slower to burn, but keeps its smoke (`Fires.smoke_thickness` cuts only for the clean share, `CoalFuel.clean_share`), and smelting on it costs the metal `coal_fuel.sulphur_q_loss` (0.25) of its quality times the fire's raw coal share (`e["raw_coal"]`, `CoalFuel.sulphur_mult`: the crucible's pool, the shaft furnace's cakes, the bloomery's bloom).
  - Coke adds `coal_fuel.coke_c` (60 C) times the fire's coke share (`e["coke"]`) to the heat it drives a crucible, furnace or bloomery toward (`CoalFuel.fuel_c`), smokes little and smelts clean.
- The shares are kept by burning time beside the coal share (`CoalFuel.note_burn` from `Fires._burn`) and dropped when the fire goes out.

## Coke in the kiln

- Coal (`kiln_bakes_to` on the item) right-clicked onto a cold, finished kiln goes in its chamber like limestone; on a lit kiln it feeds the fire instead (`Kiln.wants`).
- Held at heat level `coal_fuel.coke_level` (1.0, the lime level) or more for `coke_hours` (8 game hours) it bakes; once the kiln has cooled, E takes out `coke_per_coal` coke a lump.

## Art

`tools/ground/coal_textures.py` (coal top and side, broken coal) and `tools/items/coal_art.py` (coal and coke icons and ground models, `assets/models/voxel_items_coal.json`); Block OK'd the preview (`previews/coal/coal_coke_v1.png`, 2026-12-28: "art is good").

All numbers are first drafts, as built until a playtest.
