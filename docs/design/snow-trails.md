# Trails in the snow, and grass under it (current design)

This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

Asked for by Kyle, 2026-12-28: "i like the snow maybe we should leave a trail in the snow", and of the grass standing through deep snow, "snow should not show the grass in it".

## What the player sees

- Walking through snow from `from_cm` (5 cm) deep presses a path about 60 cm wide into it, with the footprints ([Footprints](footprints.md)) at its bottom.
- The first walk presses it down by half the snow's depth, each walk along it again a tenth more, to at most 85%.
- New snow fills it by half of what falls, a little more drifts in every hour, and a thaw takes it with the snow.
- Players, land animals and dragged loads leave them. Light animals hardly sink in (`sink`): a deer ploughs a path, a hare leaves a shallow one.
- Tall grass is pressed down as the snow deepens and is out of sight from `bury_cm` (20 cm).
  Buried grass can't be pulled, cut or hidden in, and doesn't slow walking (the snow does); the target box says "The tall grass here is buried under the snow".
  A stand under a roof has no snow on it and stays.
- A trail is easier going: it slows a player only by the snow left in it, so the more it is trodden the faster it is (Kyle, [question 109702](../questions/q109700-snow-trails.md)).
  In 30 cm of snow a player walks at 64% of full speed off a trail, 82% on one walked once and 95% on one trodden right down.
  Breaking a new trail and stepping off one are as slow as before.

## How it works

- `SnowTrails.press` is called from `Trails.step` at every move, on the host, and leaves at once unless the walker came onto another 25 cm cell.
- `trails["snow"]`: column -> [pressed cells (4 by 4, bit x + 4 z), groove in cm, game hour, ground height].
  Nothing ticks: `SnowTrails.groove` works out what has filled in since from `Snow.fallen_cm` (every rise of the snow's depth), so host and clients get the same answer.
  `SnowTrails.fade` (from `Trails.fade`, once a game hour) forgets the filled ones, 500 columns a call.
- `SnowTrails.walk_ease` gives the speed on a path, over `Snow.walk_mult` for untouched snow.
  It reads the path 55 cm ahead in the direction walked, since the snow under the feet is always freshly pressed.
  `player.gd` applies it like the wind's, as it needs the direction, so the inventory's speed figure doesn't include it.
  Animals and dragged loads keep their speeds.
- Saved with the trails state; a save from before loads with none, so the save version stays.
- Co-op: a part of the trails state like "prints" (`Trails.NET_PARTS`, `NetInterest.TRAIL_PARTS`), so other players' and animals' trails arrive up to 4 s after the step, a joined player's own too.
- `SnowTrailViews` draws them: one MultiMesh, one instance a trodden column, one draw call, only where `SnowView`'s raised layer stands (about 30 m).
  It tells the layer's shader which columns to leave out in a small picture (`trod`) at the same moment.
  `snow_layer.gdshader` and `snow_trail.gdshader` share `snow_layer.gdshaderinc`, so their snow always meets.
- The grass's shader (`grass_sway.gdshaderinc`) reads the depth at the stand from `snow_height.gdshaderinc`; `SnowView.bury_grass` hands every grass material the snow and the cover map.
  The rule side is `TallGrass.buried`; `TallGrass.at_block` gives -1 for a buried stand, so every system treats it as not there.
- Numbers: `data/climate.json` "snow_trail", `data/plants.json` tall_grass "bury_cm".

Tests: `tests/smoke_snow_trails.gd`.
Open choices: [questions 109701 to 109703](../questions/q109700-snow-trails.md).
Not built: trails of rolled or dropped things, snow pushed up at a path's edges, a blizzard's drift filling trails faster (pull request 1057 brings the blizzards).
