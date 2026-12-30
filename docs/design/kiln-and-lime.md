# Updraft kiln and lime

Asked for by Block (2026-12-22), picked from the Vintage Story and TerraFirmaCraft comparison (ROADMAP M8 "Updraft kiln" and "Lime", question 331).
Block's answers: questions 2030 to 2037 (`docs/questions/q2030-kiln-and-lime.md`).
Built from public knowledge of early kilns and lime burning only.

## The kiln (`Kiln`, `KilnModels`)

- Built brick by brick round a cold fire pit (Block, question 2030): fired fireclay bricks right-clicked onto the pit raise the firebox walls with a stoke hole (4 bricks), the pierced floor (6), the chamber walls with a loading hole (10) and the dome with its flue (12).
  Then 2 lumps of fireclay daubed into the joints seal it.
- Not round a burning pit, nor round another station or a pit with anything in it (`FireStations`, [fire](fire.md)), nor with solid ground or blocks crowding it.
- State on the fire entity, like the furnaces: `e["kiln"] = {"bricks", "seal", "chamber", "fired_n"}`.
  The pit stays the firebox: wood is laid, lit and fed through the stoke hole as in any fire, so lighting, fuel, wind and heat use the fire code.
  A kiln fire burns 1.25 times faster (`burn_mult`).
- Lighting it: right-click a tinder bundle onto the kiln (it goes into the firebox), then sticks and wood, then hold left mouse with a fire drill, bow drill or pyrite, as at any fire pit.
  Holding a fire starter at a cold kiln with nothing laid, the target box says so ("lay tinder in the firebox first").
- Once sealed, its dome keeps rain off the fire in its firebox, as a complete clay oven's does (`Weather.covers_fire`; decided by Block, question 4310).
  Before that, rain put a kiln fire out after about 12 game minutes on tinder and kindling, before its wood caught, so a kiln couldn't be lit in the rain.
- Its walls are solid (`EntityManager.colliders_near`) and its box rises with the stage (`Kiln.aabb`, up to 1.5 m).
- The chamber holds 10 pieces (`chamber_max`): dry greenware, or limestone rubble.
  Loaded only cold, and not while fired pieces from the last firing are still in.
- Pots fire after 3 game hours of steady fire (embers count half), at the pit's heat level plus 0.35, and crack 0.35 times as often as in a pit; damp wood fires them soft in a pit but not in the kiln.
- Limestone burns into quicklime only when the fire is hot (level 1.0, good dry wood or charcoal) for 6 hours.
  A cooler fire says so on inspect ("too cool").
- After 3 hours cooling, E takes pieces out one at a time (pots as pit firing makes them, limestone as quicklime).
- Hold E takes a cold, empty kiln down: every brick comes back.
- Look: `KilnModels` builds the kiln from 5 cm cells (`VoxelShapes.cached_node`), one shared mesh per stage, sealed or not, and soot after firings.
  Bricks in running bond, open joints until sealed; pots and limestone show through the loading hole.
- Numbers in `data/fire.json` "kiln".

## Lime

- **Quicklime** (`quicklime`) comes out of the kiln.
  Right-clicked with water carried (or at open water), it slakes into **lime putty** (`lime_putty`; one quicklime and 0.3 l of water), by the water-paint rule (`Paint.mix`, item key `water_paint`, with its own line in "says").
- Lime putty stirred into more water (0.4 l) thins to 4 brushfuls of **limewash** (`limewash`).
- **Lime mortar** (recipe: 1 putty, 2 sand, makes 2) and **lime plaster** (recipe: 1 putty, 2 cut grass chopped with a blade, 1 sand, makes 2).
- Open (question 2034): quicklime is safe to carry and keeps in the rain for now.

## Plaster and limewash (`WallFinishes`, `LimeWash`)

- Plaster seals, limewash cleans (Block, question 2032).
- Lime plaster goes onto daubed wattle (2 a panel, `plastered_wall`) or a clay-packed log wall (1, `plastered_log_wall`); both keep a little more heat in.
- Limewash goes onto those plastered walls (`limewashed_wall`, `limewashed_log_wall`) and onto a cell of brick wall (`limewashed_brick_wall`), one brushful each.
  Block, question 2036: cob and all six clay-packed dry stone types also take one brushful per 0.5 m cell; they keep their original strength, insulation, support and material recovery.
  The new named states reuse the existing approved limewash texture, with no new images or generation changes.
  `WallFinishes` checks reach and material, then consumes the brushful only if the cell actually changes.
- `Shelters.room_at` counts the share of a room's walls and roof that are limewashed (`washed`, by the block name beginning `limewashed_`).
  For a wall made of mixed cells, `LimeWash.face_share` counts the four visible half-metre squares from the room side; a washed square hidden behind an unwashed one does not count.
  A closed room is clean from a quarter (`min_share`) and fully at 70% (`full_share`).
- In a clean room, food in storage spoils up to 15% slower (`Storage` spoil step, `LimeWash.spoil_mult`) and raiders come 0.4 times as often (`Raiders.hour_chance`, `LimeWash.raid_mult`).
  The Surroundings panel names it.
  `LimeWash.clean_at` is cached per block until a block changes (like `Cellars.share_at`).
- Numbers in `data/survival.json` "shelter" "limewash".

## Brick walls (`DryStone`)

- Brick walls in lime mortar (Block, question 2031, settling question 671).
- With C (fitted), a fireclay brick is laid as a 0.5 m cell of brick wall (`brick_wall`), using one lime mortar carried (item keys `dry_stone` and `fit_with`).
  Not fitted, a brick still lays a brick hearth square.
- A brick wall cell stands like dry stone, keeps heat in a little better (insulation 0.55) and has to be broken like stone; broken, it is loose bricks (`loose_bricks`) that slump and give the bricks back when collected (the mortar is lost).

## Dehairing hides (`Liming`)

- Both ways (Block, question 2033).
- **Limewater:** lime putty stirred into a set-down tub, trough or soaking jar of water (0.1 putty a litre, at least 1) makes limewater (liquid `limewater`, not to drink).
  A scraped hide right-clicked into it soaks there (5 l a hide).
  After 48 game hours, E lifts it out dehaired, its grain better than scraping (quality × 1.08), taking 1 l of limewater with it.
  Lifted out sooner it keeps its hours (`lime_h`) and can go back in.
  Hold E on the tub takes the hides out before the tub.
- **Lime paste:** lime putty right-clicked onto a scraped hide lying on the ground rolls it up (`lime_paste_h` on the item); after 24 game hours lying there it is dehaired.
- The dehaired hide is the one its `dehair_*` recipe makes, so leather, rawhide and the rest go on as before.
- Numbers in `data/survival.json` "liming".

## Art

- Item icons: `lime_icons_voxel.py`; block faces: `lime_walls_tex.py` (both in the project files' texture generators).
- Previews in `previews/kiln-lime/` (project files): `kiln_row.png`, `kiln_lit.png`, `lime_icons_v1.png`, `lime_walls_v1.png`.

## Tests

- `tests/smoke_kiln.gd` (step `smoke_kiln`): building, firing pots, burning limestone, taking it down, the model.
- `tests/smoke_lime.gd` (step `smoke_lime`): slaking, plaster and limewash, brick walls, a limewashed room, both ways of dehairing.
