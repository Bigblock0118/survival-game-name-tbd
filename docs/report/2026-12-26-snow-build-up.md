# Snow on the tide flats, and snow that builds up (2026-12-26)

## Snow on the tide flats near the player

Kyle's report: on a beach in winter, snow lay on the far ground but none near the player ("snow starts far away and is not close to the player").
It is on `main`, not caused by a pack.

- Cause: `SnowView`'s cover map (96 m round the camera) counts water as cover, and the sea's blocks stay water when the tide goes out (only the shader draws the surface lower).
  So the flats the tide had left were "under water" for the snow near the camera, while beyond the map every top face counts as open and got its snow.
- Fix: the cover map is now two channels (`FORMAT_RGF`); G is the share of the tide the column's cover takes (`SnowView.cover_at`, `tide_share_at`: 1 out at sea, fading up a river's last reach as `Sea.tide_share`, 0 for anything else).
  `blocks.gdshader` gets the tide as `tide_m` and lowers the cover by it, so the flats get snow at low water and none at high water, and the map needn't be rebuilt as the tide moves.
- Test: `tests/smoke_snow_tide.gd` (found step) finds sea flats a metre deep and dry land in a world at the shore, and checks the flats' cover at high and low water and that dry land's cover takes no tide.
- Not changed: snow depth still works as before (Snow's hourly series); a tide pool (ocean pack) still lowers its snow cover with the tide, so snow can show on a pool's bed under its water.
- No save change.

## Snow builds up

Kyle: "the more it snows it should build up".
Snow depth already built up hour by hour (Block's `Snow` series, up to 60 cm, slowing walking), but it only whitened top faces, white all over from about 6 cm.
Kyle picked a raised layer near the player on a card (over a shader-only look, or leaving it).

- `SnowView.layer`: one mesh of the cover map's 96 by 96 columns, a top and four sides each (184,320 vertices, 92,160 triangles), one draw call, no shadows, placed with the cover map.
- `scripts/world/snow_layer.gdshader` lifts each column to its cover height plus the snow at that height, sides down to the cover height; water, sloped covers, unknown columns and snow under 2 cm get none; it thins out from 24 to 32 m from the camera and is patchy while thin, like the block shader's white.
- The cover map gained a third channel (what the cover is) for that.
- Footprints in snow are lifted onto the layer (by the depth at the player).
- Not built: snow on trees, plants and built pieces' sides; drifts; digging or melting the layer locally (fire, footsteps); the layer reaching farther than about 30 m.
- Tests: `tests/smoke_snow_layer.gd` (found step).
- No save change.
