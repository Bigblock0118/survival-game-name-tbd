# Boulders and marker stones (asked for by Block, 2026-12-27)

Block, 2026-12-27, on the missing blocks and terrain research: "these are good additions we can start on now as well" (item 6 of the short list: boulders, and loose surface stones that show which rock lies below).
Block decided that stones of different shapes stay the same item (the knapping stone, `chert_nodule`).
Design: `docs/design/marker-stones.md`. Questions in `docs/questions/` from this pull request's number.

## Status

- **Decided by Block (2026-12-27): build boulders and surface marker stones.**
- **Decided by Block (2026-12-27, question 98401): keep the granite boulders, add boulders of the local rock, and make every boulder a varied shape and size instead of a large cube.**
- **Found on main while planning:** erratic granite boulders already exist (`WorldGenerator._place_erratics`, 2x2 and one or two blocks tall, in about 6 of 10 cells of 40 m, always granite wherever they stand). So "boulders" here means new boulders that are not always granite, and the stones are the new part.
- **Decided by Block (2026-12-27): every loose cobble shows one of 3 or 4 looks (same item, so they still stack; the look is only drawn differently to add variety).** Built as four looks per cobble (ridged, egg, flat, angular), chosen by id. The new shapes wait for Block's look at `previews/marker-stones/cobble_styles_v1.png` before the pull request is marked ready.
- **Decided by Block (2026-12-27, question 98403): rare lumps of copper ore lie on the ground over shallow ore, as built.**
- **Decided by Block (2026-12-29, question 98402): sandstone and shale cobbles are too soft to knap or use as hammerstones, as built.**
- **First draft on branch `claude/boulders-marker-stones`:** see the pull request.
- **Waits on:** the save version and the generation golden, taken just before the pull request is marked ready (iron ore with slate and hot springs change generation too). Art for the sandstone and shale cobbles approved by Block (2026-12-27: "the art looks good").

## Plan

- Marker stones: loose stones lying on open ground whose rock is the rock under the soil there, read from `Geology.rock` (the function that fills the blocks), so any rock a branch adds to `Geology.rock` is read the same way.
- Ore lumps lie over shallow ore: a green-stained lump of the existing copper ore item over copper ore within the panning depth. A new ore adds one line to `data/discovery.json` "markers".
- Boulders of the local rock on open ground, and the granite erratics reshaped, all in varied sizes and shapes: a landmark, cover, and a clue to the rock below.
- A field guide page, "Reading the ground", and smoke checks that fail when a rock the generator can make has no marker.

## Not in this plan

- Studying a marker with I to put a sign on the map (ore finds already do it: `ProspectFinds`). Left for Block's word.
- Chalk, mud and bog iron (Kyle's, `docs/roadmap/biomes.md`).
