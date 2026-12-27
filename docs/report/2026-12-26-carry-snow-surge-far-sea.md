# Carry of Kyle's snow, storm surge and far sea drafts (pull requests 936, 938, 941)

Kyle handed these drafts to Block's side on 2026-12-26; they are carried unchanged in one branch, so each is marked merged when the carry merges.

## Fitted to the larger world (pull request 910)

- 936: the snow layer's shader read the drawn position for its patch noise, so its patches would jump each time the world origin moves; it now adds `world_origin`.
- 938: `StormSurge.show` was passed `player.global_position`, a drawn place; it now gets `player.position`, beside 910's `cam_at` in `main.gd`.
- 941: the far sea sheet followed `cam.global_position`; it now uses `WorldOrigin.world_of(cam)`, and the hole round the eye adds `world_origin` to the camera.
- 938 and 941 both changed the deep-sea wave line in `water.gdshader`: the line keeps 938's `UV.x - over` and 941's `(1.0 - far_sheet)`.

## Fixed

- The far sea sheet was never built in the game: its job resized `_job["sea"]`, which resized a copy, so the first row wrote into an empty array (a script error every frame) and no sheet was made.
  `FarSea.new_job` sizes the mask before it goes in the job, and `tests/smoke_far_sea.gd` builds a sheet round the shore nearest the start.
- Stills of the look build on Block's RTX 4070 (D3D12) showed two more faults in the far sea.
  The camera's far plane was the view distance plus 20 m, so the sheet, meant to reach 3 km, was cut off a few metres past the drawn water in a straight edge.
  Its squares stopped 48 m off every shore, and since no land is drawn past the chunks, the sky showed through in dark stepped gaps round islands and coasts.
  The far plane now reaches the sheet's corners (`FarSea.FAR_M`; chunks keep their own visibility range and the cloud deck stays just inside the view), and every square that touches the sea is drawn, islands left out.
  `tests/smoke_far_sea.gd` checks the shore line's square is sea, a square well inland is not, and the far plane reaches the corners; it still needs a look on a card.
- Design lines for the far sheet and the gale caps in `docs/design/sea.md`, which 941 left for later.

## Tested

Locally on the carry with `main` 19d643d28 merged: `smoke_world_origin`, `smoke_snow_layer`, `smoke_snow_tide`, `smoke_storm_surge`, `smoke_sea_waves`, `smoke_water_look`, `smoke_mountain_snow` (138 passed) and `smoke_far_sea` (5 passed); the changed shaders compile under OpenGL 3.
How they look waits for Block's or Kyle's look (check-list lines 7 to 11 and 14 of the look build).
- The same stills showed the ground round the player bare right after 20 hours of snow while the far ground was white.
  The cover map is made a few rows a frame and only while snow lies, so just after a jump or when snow has just begun it still lay elsewhere (or nowhere), and the block shader gave snow outside the map only past `cover_far` from the camera.
  Outside the shown map every top face now counts as open, near the camera too; `tests/smoke_snow_layer.gd` checks the shader's rule.
- A second set of stills after those fixes showed the far sheet reaching the horizon, with two smaller faults.
  Seen from high up, a dark ring lay between the chunks' water and the sheet: the chunks stop at the view distance from the eye, so they reach less far across the sea, while the sheet's hole kept its full width. `FarSea.hole_m` now shrinks the hole with the eye's height over the sea.
  A hairline crack ran along the rows, where one row's runs met the next row's at T-junctions: the sheet is now one quad per sea square.
