# Playtest fixes, first batch (Block's M6 playtest notes, 2026-12-17; branch `claude/project-thread-p86vz0`)

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

Block's notes listed bugs and requests from the first co-op playtest.
This batch fixes the priority-1 bugs and two requests.
Every number below is tuning that can change after the next playtest.

- **Inventory icons showed as white squares (fixed):** a slot loaded its icon inside `_draw()` and kept no reference, so Godot freed the texture as soon as the draw returned.
  `BlockTextures.icon` now keeps every icon it loads.
- **Fallen logs were targeted from far off (fixed):** a log was hit through its axis-aligned bounding box, so a log lying diagonally filled a square several metres wide.
  Rays, reach and the aim outline now use the log's own cylinder (`TreeLogic.log_ray_hit`, `log_closest`, `log_corners`).
- **Animals too fast (tuned):** land runners now flee at about a player's sprint (6.8 m/s) instead of far past it: red deer 12 → 7.5, roe deer 11 → 7, boar 8 → 5.5 (slower than a sprint, so you can get clear of a charge), hare 9 → 7, fox 9 → 6.5, grouse 8 → 6, mallard and goose 7 → 5, wolf 6.5 → 6.
  Fish and beavers are unchanged.
- **Co-op menu off-centre (fixed):** it centres on screen like the other panels.
- **Hunger drained too fast (tuned):** resting burn 80 → 50 kcal an hour and work 70 → 45 extra, so a game day without food leaves you Hungry rather than nearly starving.
- **Chert hard to find (tuned):** a fifth of the cobbles on stream and river banks and the ford gravel bars are now chert nodules washed down from the hills (`WorldGenerator.BANK_CHERT`; more often weathered or flawed), so chert turns up near water close to spawn as well as on the limestone outcrops.
  They replace hammerstones in place, so generated entity ids are unchanged.
- **Every tool and bare hands do damage (asked for by Block):** a held item without its own strike, or an empty hand, makes an improvised blow at an animal: bare hands do 1, anything else 1.5 plus 4 per kg (at most 7), plus 3 with a cutting or chopping edge, quality-scaled like other strikes (`Hunting.strike_data`, `hunting.improvised` in `data/animals.json`).
  Clubs and spears still hit harder.
  Damage to other players was not part of this; PvP came later as the host's switch (asked for by Kyle, 2026-12-28; `m6-pvp.md`).
- **F6 items sorted into groups (asked for by Block):** the F6 item list has a group picker (Building, Tools, Hunting and traps, Fire and light, Food, Clothing and gear, Containers, Blocks and soil, Parts, Materials; worked out from item data by `ItemCategories`) and a search box.
  A "Give building kit" button gives every building piece (`test_kit.building` in `data/items.json`), with a one-line reminder of how placing works.
- **"M5 building doesn't seem to be in" (looked into):** every M5 piece is on main and placed as the F1 help describes.
  The gap is discovery: nothing in play points from raw timber, poles, withies or reeds to posts, beams, rafters, panels and thatch.
  The F6 building kit covers testing; the field guide chapter and "leads to" lines are separate work (other threads).
- **Panels duplicated when broken and picked up (fixed; found by Block in a co-op game, 2026-12-22):** a building piece placed from a stack (a wall panel, door, post, bed...) kept the whole stack's count in the block, so taking it down gave back the whole stack, and each round grew it (three panels became eleven in three rounds).
  It happened alone as well; co-op wasn't the cause.
  A placed piece now keeps one of its item, and a piece placed before the fix comes down as one (`Shapes.place`, `Shapes._stack_of`; checks in `tests/smoke_piece_stacks.gd`, the co-op one from a client on loopback).
  Panels already multiplied in a save stay in the inventory; only new ones stop.
- **No free items from breaking or taking things back (checks asked for by Kyle, 2026-12-23: "we don't want people breaking the game for loot"):** the smoke step `smoke_no_free_items` places every placeable item from a stack of three and takes it back three times, and does the same for a beam run (taken down and let fall), a covered rafter, a workpiece taken apart, the kiln, dropping and picking up, and moving and splitting stacks; no item may come back more than was put in.
  It found one more: wood scraps laid as a fire's tinder came back as a tinder bundle (1 scrap made 1 bundle). The fire now keeps the tinder's item and gives that back (`Fires.tinder_item`); tinder laid before the fix still comes back as a bundle.
- **Plants came up inside each other (fixed; asked for by Kyle, 2026-12-20):** a wild plant has its block to itself: no tall grass on it, no tree trunk, no fallen log over it, at world generation and when plants spread (design in `docs/design/plants-and-trails.md` and `docs/design/tall-grass.md`; save version 42).
- **No placing on tall grass (decided by Kyle, 2026-12-20):** a fire, trap, store, rack, woodpile, mortar, compost bin, hive, hot-stone pit or building piece can't be placed on a block of tall grass until the grass is pulled or cut ("Tall grass grows here: pull or cut it first."), and the grass doesn't grow back under it while it stands (`TallGrass.placing_blocked`, `cleared_at`).
  Items set down still lie pressed flat in the grass (Block, question 951), placed blocks and cells cover it as before, and an in-world workpiece clears the grass under it without being refused.
- **Graphics driver resets on Kyle's AMD card (fixed; found by Kyle, 2026-12-22):** every build since the diagonal paths reset his Radeon RX 5600 XT's driver a few minutes after a world loaded.
  The cause was the form of the ground shader's new `fragment()` code, not its data; it is rewritten with selects and looks the same (`docs/design/plants-and-trails.md`; questions 2070 to 2072 in `docs/questions/q2070-amd-ground-shader-reset.md`).
  Tried on Kyle's PC: the old form reset the card in five runs out of five, the new one ran clean.
- **Hit boxes that fit (asked for by Kyle, 2026-12-28: "everything needs better hit boxes"):** trees, animals, plants, people and things set down are aimed at, hit and outlined by the shape that is drawn, turned with it, and you bump into a trunk as thick as it looks (`docs/design/aim-shapes.md`; first draft on main (pull request 1114); still to do: a try on a graphics card by Kyle, from a main build (Block, 2026-12-28)).
- **Still open from the notes (other threads):** tall grass and tree-trunk textures, progression hints, the guidebook update and search.
  Quarter-block terrain has its own entry below.
  Placeable general storage and the options menu with ambient sound were built alongside (see their own entries).
