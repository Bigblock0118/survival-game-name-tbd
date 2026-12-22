# Updraft kiln and lime (2026-12-22)

Asked for by Block, picked from the Vintage Story and TerraFirmaCraft comparison (ROADMAP M8 "Updraft kiln" and "Lime").
Branch `claude/project-thread-1kuph0`.
Block answered questions 2030 to 2033 on cards; questions 2034 to 2037 are open (`docs/questions/q2030-kiln-and-lime.md`).
Design in `docs/design/kiln-and-lime.md`.

## What the player sees

- Fireclay bricks right-clicked onto a cold fire pit build an updraft kiln round it in four stages (12 bricks), sealed with 2 fireclay.
  Dry pots and limestone go in the chamber through the loading hole; the fire is laid, lit and fed in the firebox below.
- The kiln fires pots hotter than a pit, with about a third of the cracks, and burns limestone into quicklime in a hot fire.
  Once cool, E takes the pieces out; hold E takes a cold, empty kiln down for its bricks.
- Quicklime slakes in water into lime putty, which makes lime mortar, lime plaster and limewash.
- Plaster seals daubed wattle and daub-packed log walls; limewash whitens them, and a closed room walled mostly in limewash keeps food a little longer and draws fewer raiders.
- With C, fireclay bricks are laid in lime mortar as brick wall cells, which break like stone into loose bricks.
- Scraped hides dehair in a trough of limewater or rolled up in lime paste on the ground, with a slightly better grain than scraping.
- A field guide entry, "The updraft kiln and lime", covers all of it.

## How it works

- `Kiln` keeps its state on the fire entity (`e["kiln"]`), like the furnaces, so fuel, lighting and heat are the fire's own; `Fires.step_all` steps it, `Kiln.burn_mult` speeds the fire, `EntityManager` makes its walls solid.
  `KilnModels` draws it from 5 cm cells with one shared mesh per stage (`VoxelShapes.cached_node`).
- Slaking and thinning use the water paint rule (`Paint.mix`, item key `water_paint` with a "says" line).
- Plaster and limewash are `WallFinishes` entries; `Shelters.room_at` counts limewashed walls, read through `LimeWash` (cached per block until a block changes) by storage spoiling and raiders.
- Brick walls are `DryStone` fitting with a `fit_with` item (lime mortar) used up per cell.
- `Liming` keeps soaking hides on the tub entity (`v["liming"]`), stepped in `HotStones.step_all`; pasted hides carry `lime_paste_h` and are stepped with ground items in `Gathering.cure_entity`.
- No new `request_*`: everything goes through the existing place, interact and take-up requests, so co-op needs no new forwarding.
  The save format is unchanged in shape (new keys on entities), so `SaveSystem.VERSION` stays.

## Art

- Item icons for quicklime, lime putty, lime mortar, lime plaster and limewash (`lime_icons_voxel.py`).
- Block faces for lime plaster, limewash, brick wall (side and top), limewashed brick and loose bricks (`lime_walls_tex.py`).
- Previews sent to Block: `previews/kiln-lime/kiln_row.png`, `kiln_lit.png`, `lime_icons_v1.png`, `lime_walls_v1.png`, `lime_wall_textures_v1.png`.
  Block OK'd the art (2026-12-22: "that's good").

## Tests

- New smoke steps `smoke_kiln` (building, firing, limestone, taking down, model) and `smoke_lime` (slaking, plaster, limewash, brick walls, a limewashed room, both ways of dehairing).

## Left

- Open questions 2034 (quicklime and water), 2035 (numbers), 2036 (more walls for limewash), 2037 (bricks a wall takes).
- A field guide picture of the kiln.
