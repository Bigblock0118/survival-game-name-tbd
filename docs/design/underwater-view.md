# Under water (asked for by Kyle, 2026-12-28)

Part of "Current design" in `CLAUDE.md`: how the game works right now, an early draft that may change.

- `UnderwaterView` (`scripts/world/underwater_view.gd`, made in `WorldStart.surroundings`) draws the world as seen from inside water while the local camera is under the surface.
  Look only: it reads the world and changes nothing in the game, the save or co-op.
  Breath, drowning and the muffled sound still go by `PlayerSurvival.head_under`.
- Where the surface is: `UnderwaterView.depth_at` measures to the surface as it is drawn (`Swimming.surface_at` less the mesher's `WATER_DROP`), so it follows the tide, a surge and the waves, and the look changes as the eye passes the drawn water line.
  It eases in and out over `ease_s`.
- The murk: the view sets `WorldLighting.under`, `under_depth` and `under_salt`, and `WorldLighting._go_under` puts the water's own fog in place of the air's, after everything else in `update`.
  Lakes and ponds are murky brown-green, the sea is blue, and rivers are greener and clearer than ponds (Kyle, 2026-12-28: "murky water for lakes and ponds and the blue water for the ocean"); all get darker with depth, at night and in caves, and the sun and sky light is dimmed and tinted the same way.
  Back in the air nothing of it is left (`tests/smoke_underwater_view.gd`).
  The F6 Fog switch hides this murk too.
- The surface from below (`eye_under` in `water.gdshader`): the sky shows only in a round window overhead, as light can't leave water at a flatter angle than about 49 degrees; outside it the surface mirrors the dark water.
  The sun shines through the window, ripples and waves break up its edge, and ice shows as a dim, even sheet.
- Light rippling over the bed (`underwater_light.gdshader`): one sheet over the screen that reads the depth buffer, so it lies on the bed, plants and animals alike and needs nothing in their own shaders.
  It needs the sun or moon and fades out by `bed_light_to_m`.
- Rivers show the water flowing (Kyle, 2026-12-28: "can we make one for rivers with flowing water"): the current at the eye (`Swimming.current_at`) carries the specks, streaks of fine bubbles, wisps of silt and the light on the bed downstream at its own speed.
  The streaks lie along the flow in the world and only turn round their own length to face you (`underwater_streak.gdshader`), so turning your head leaves them where they are, and looking up or down the current they shorten to dots (Kyle, 2026-12-28: "they should follow the flow of the water").
  A faster current draws them longer, and none are drawn right in front of the eye.
  Water counts as a river by its current, from `still_mps` up to `full_mps`, so a slack pool in a river looks like a pond and the look eases from one to the other.
  A swimmer who lets go drifts with the water, so the flow shows most when you hold your place.
- The picture (`underwater_view.gdshader`): it wavers a little, softens and darkens toward the edges, with faint shafts of sun.
  It lies under the dizzy view and the HUD, so text stays sharp.
- Specks drift past, bubbles rise as the head goes under, and rain, snow and the clouds aren't drawn from below the surface.
- Cost: in the air, one block lookup a frame; under water, two passes over the screen and three small particle systems.
- Numbers: `under_water` in `data/lighting.json`, checked at startup by `GameData` (question 104901).
- Not built: a water line across the view when the eye is half under, and a dimmer look in brown bog water.
