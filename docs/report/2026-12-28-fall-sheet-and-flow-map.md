# A waterfall's sheet and the flow map (2026-12-28, pull request 1020)

Asked for by Kyle (2026-12-25, then "do all" on 2026-12-28): at a river's step the falling sheet was missing, the water on both sides looked dark and lowered, and a few seconds later "it fixed it self".

## Cause

The water's flow map (`ChunkRenderer`, 1024 m across, following the player) says where the sea is in its alpha.
`water.gdshader` lowers sea water with the tide and does not draw its side faces while the tide is out.
The map is made a little behind the player and read smoothed.
So it could say "sea" over a river: the river sank with the tide, took the sea's colour, and its waterfall's sheet, which is side faces, was not drawn until the next map arrived.

In Kyle's build of 2026-12-25 the main way this happened was past the map's edge, where the map's last row was read.
Commit 1975cc6f (pull request 937, 2026-12-26) already stopped that.
Two ways were left, both inside the map: land not made yet when the map was built (`_flow_sea_ahead` marks the sea from the seed alone, 2.5 m up the shore), and the smoothed read next to sea cells.

## What changed

One rule in the shader's vertex stage: water standing more than 0.3 m above the sea's height is never the sea, whatever the map says.
A storm surge's water (marked in the colour's green) is left out, since it does stand higher.
The sea, a river's tidal reach, tide pools and sea caves all lie at the sea's height, so they are drawn as before.

No save change and no data change.

## How it was checked

- `tests/smoke_fall_sheet_map.gd`: the shader holds the rule before the tide, the salt colour and the waves are worked out, and no waterfall lands on water at the sea's height (19 falls in the test world, the lowest pool 1.00 m over the sea).
- Pictures on the software renderer (lavapipe) of one waterfall at low tide: with the map right, with the place past the map's edge, and with the map forced to say "sea".
  Before the change the forced map gave Kyle's picture: no sheet, bared banks, dark water.
  After it the sheet and the river are drawn in all three.
- Seen by Kyle on his graphics card in a test build with this change (2026-12-28): the water was falling the moment he arrived at a waterfall.

## Left as it is

Past the map's edge a river is drawn calm, with no current streaks or white water, until the map arrives.
That is a smaller change of look than a missing sheet and was not changed here.
