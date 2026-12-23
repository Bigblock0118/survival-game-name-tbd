# Trail markers (current design)

Asked for by Block (2026-12-22: "Simple, easy to do ways to mark trails for ease of returning home and traveling").
This is how the game works right now: an early draft that may change.
When a branch changes this system, it updates this file in the same pull request.
Open questions 2110 to 2115 (`docs/questions/q2110-trail-markers.md`).

Three markers, each made in a moment on the first day from things already at hand, a torch to set in one for night, and the live minimap pointing home (Block chose all five, question 2110).
Each marker points the way the player faced when making it.
Settings: `data/survival.json` "trail_markers"; logic in `TrailMarkers` (`scripts/gameplay/trail_markers.gd`), a registered placed system (`docs/design/system-registry.md`).

## Cairn (`cairn` entity)

- A cairn stone is rubble of any rock (anything `DryStone.fits`) or an item in cairn `stones` (the knapping stone).
- C with rubble in hand now cycles three ways: tipped loose, fitted as dry stone, stacked as a trail cairn; with a knapping stone or a stick it turns marking on or off (`Player._cycle_marker`, `marking()`).
  The choice rides in the place target as `marker` (`Player._with_marker`), as `fitted` does, so co-op clients send it with `request_place`.
- Right-click the top of the ground with marking on: a cairn of one stone (`TrailMarkers.place`, `PlacedThings.is_free` with `radius_m`).
- Right-click any stone onto a cairn: one more, up to `max_stones` (5); one more after that is laid across the top as a long pointer stone, and the cairn turns to point the way the player faces (`yaw`, model +Z).
- E (or hold E) takes the top stone back, the pointer first; taking the last takes the cairn away.
- Entity: `{"type": "cairn", "pos", "yaw", "stones": [stacks], "pointer": stack (once laid), "by"}`.
- Drawn by `MarkerVoxels.cairn(stones, rock, pointer)`: rounded stones in the first stone's rock colour, each a little off the one below, shared per look; about 0.8 m tall at five stones.

## Marker stick (`marker_stick` entity)

- With a stick in hand and marking on (C), right-click the ground: the stick is pushed in leaning the way the player faces (`MarkerVoxels.LEAN`), instead of starting a woodpile.
- Right-click cut grass, birch bark or cloth onto it to tie one at the top (`ties` in the data, item to look); a dyed cloth keeps its dye (`Dyes.recolour`).
- E pulls it up and gives back the stick and its tie.
- Entity: `{"type": "marker_stick", "pos", "yaw", "stack", "tie": stack (once tied), "by"}`; drawn by `MarkerVoxels.stick(tie, dye)`.

## Blaze (on a tree)

- Right-click a standing tree with an item whose tool data has one of blaze `tools` (carve or chop: a flake, knife or axe) to cut a blaze facing the player (`TrailMarkers.cut_blaze`).
  A shut bee hollow with an axe or adze still opens the hollow first (`BeeNests.wants_open`), and sap spouts keep their own use.
- The tree keeps `blazes`: `[[angle, made_hour], ...]`, the angle round from south as sap taps use it, at most `max` (2: front and back for a trail walked both ways).
  A cut within `same_deg` of one already there freshens it.
- `TrailMarkers.blaze_age`: 0 while fresh (`fresh_days`, 28), greying to 1 by `grey_days` (56), and over 1 (grown over, not drawn) after `heal_days` (224).
  A blazed tree is a changed tree, so it is saved and never let go far away (`FarEntities`).
- `BlazeViews` (made in `main.gd` beside `SapViews`) draws them within `view_m`: it keeps the ids of blazed trees from the entity signals, so each half-second scan measures only those, never every tree near the camera.
  Each blaze is `MarkerVoxels.blaze(r, age)`: the outer shell of the trunk over the patch in pale wood with the bark's cut edge darker round it, built for the trunk's drawn radius (`TreeBark.surface_at`, else the tree's `radius`) and shared per radius and age step.

## A torch for night (question 2113)

- Right-click a torch (lit or not) onto a cairn or a marker stick: it is wedged between the cairn's top stones (beside the pointer) or tied along the top of the stick, its head just above the tip (`TrailMarkers.torch_pos`).
- It becomes an ordinary light set down (`Lights`): entity `{"type": "light", "pos", "stack", "in": marker id}`, and the marker keeps `"torch": light id`.
  So it burns its normal time (1 to 3 game hours), rain or snow puts it out, a lit torch relights it, it lights yours, and its light and flame are the usual ones (`FireMeshes._light_mesh`).
- `TrailMarkers.torch_of(a, e)` is the live torch or -1: a torch that burned away or was taken back on its own leaves a stale `torch` id that it ignores.
- One torch a marker; stones added to a cairn lift it with the top.
- E on the marker takes the torch back first, then stones or the stick; E on the torch itself takes it too.

## Home on the minimap (question 2114)

- A live map in the map slot (bark or slab) whose page is marked carries `home` in its view (`Maps.view`: `{"x", "z", "d"}` from `players[pid]["camp"]`, `HomeCamp`) when the player has a camp.
- `MapCanvas._draw_home`: the camp sign where the camp is when it is on the page (unless the map's own "My camp" sign, `Maps.mark_auto`, is there already); otherwise an ochre arrow just inside the page's edge where the line from the player's arrow to the camp leaves the page (`MapCanvas.home_edge`), with "Camp" and the distance through `Units`.
- Only live maps point home (the full map screen of a held map doesn't), so it needs a map in the map slot.
- Co-op: the camp is in the player dict, which clients already get.

## Maps, hints, guide

- Maps that record marks (slab and bound) show cairns and marker sticks with the new `waymark` sign ("Trail marker"), which players can also put on a map by hand (`data/maps.json` "marks" and "signs").
- `MarkerHints` (`scripts/ui/target_hints/marker_hints.gd`): the target box for a cairn or stick, and the right-click lines for starting one, building it up, tying a stick and cutting a blaze.
  `HintCtx.marker` carries the C choice; rubble's dry stone line steps aside while it is on.
- Field guide: "Marking a trail" in the Maps chapter (no picture yet), with the torch and the minimap's home arrow.

## Co-op

Nothing new to forward: setting, building up and tying go through `request_place`, taking down through `request_interact`, and the C choice is in the target.
Markers are entities and blazes live on tree entities, so clients see them through the usual entity sync, and `BlazeViews` reads only entities.
