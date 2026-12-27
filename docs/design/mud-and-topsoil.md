# Subsoil and mud (current design)

First draft on branch `claude/project-thread-uiwbl5` (pull request 988); this is how it works now and it may change.
Plan: `docs/roadmap/mud-and-topsoil.md`; questions 98801 to 98807 (`docs/questions/q98800-mud-and-topsoil.md`).
Item 5 of the six terrain additions Block approved on 2026-12-27, built while Kyle is away.

## The soil profile

- A column of turf (grass, heath, leaf litter) is turf on topsoil on subsoil on rock.
  `dirt` is the topsoil; the new `subsoil` block is the lowest block of any soil `WorldGenerator.SUBSOIL_FROM` (3) or more blocks deep.
  A typical flat column (soil 3 or 4) is turf, one or two dirt, then one subsoil; thin hill soil (1 or 2 blocks) has none.
- A floodplain's deep silt (`FLOOD_SOIL`, 6) stays topsoil all the way down, so the deepest, richest ground still reads as the richest.
  Question 3431 (a silt block) is Kyle's and untouched.
- The two places that work out a column's blocks agree: `fill_column` (and its quick limestone run through `_fill_block`) and `gen_block` (placement and the generator's own readers).
- Subsoil is compact like dirt: loosen it, then scoop it up as the `subsoil` item (`loose_subsoil`, repose like loose dirt).
  Setting the item back puts a loose cell.
- Farming: `data/soil.json` "grounds" has `subsoil` (nutrients 0.2, hardness 0.7, drainage 0.35, question 98807) and `tills` includes it.
  Tilling bare subsoil (`Farming.till`) starts the plot from `Soil.traits(world, x, z, "subsoil")`, so digging the topsoil off and tilling what is left gives a poor plot (question 98804).
  A plot's moisture still reads the column's own soil moisture.

## Mud

- Blocks `mud`, `loose_mud`, and the half blocks `mud_half` (a dry top at half height) and `mud_bed_half` (a bed with water in its upper half).
  Mud is compact (`soil` class), loosens to `loose_mud` and gives the `mud` item.
- Generated (question 98803 (a), decided by Block, 2026-12-27):
  - On the floors of ponds and lakes (`ch_kind` 3) where the bed would be sand, outside the shallow ring: clay beds stay clay.
  - On a pond or lake's low shore within `MUD_SHORE_M` (3 m, ragged) of the water's edge, over grass; fens keep their peat and bog moss.
  - On estuary flats: sea shallows no deeper than `MUD_FLAT_DEPTH` (1.5 m) at high water, and the beach strip, within `MUD_ESTUARY_M` (60 m) of a river or stream, thinning to nothing at the edge and patchy by noise (`estuary` in `WorldGenerator._column_data`).
- Mud is soft ground like the bog (question 98802 (a)): `data/survival.json` "soft_ground" lists it, so it slows and tires you and refuses buildings ("The ground is too soft to build on (bog or mud).").
- Mud takes deep footprints (`mud_on`), and fish beds ask for "mud".
- Mud is not tillable.

## Using subsoil and mud (question 98801 (a))

Both stand in for clay, in larger amounts, in the earth recipes: `cob_subsoil` (3 subsoil), `daub_subsoil` and `daub_mud` (3 each), `wet_mud_brick_subsoil` and `wet_mud_brick_mud` (3 each plus sand).
Clay stays the best earth: it takes 2.

## Art

`tools/ground/mud_subsoil_textures.py` draws the block faces and the two item icons from the game's own dirt textures; provenance in `docs/release/provenance/2026-12-27-mud-and-subsoil.md`.

## Not built

Salt marsh plants and mud-dwelling shellfish (Kyle's shores), drying mud into cracked earth, sinking, erosion of topsoil, a silt block, subsoil as a source of clay.
Checks: `tests/smoke_mud_topsoil.gd`.
