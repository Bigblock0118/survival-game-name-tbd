# World lighting (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- World lighting (asked for by Block, first draft): `WorldLighting` (`scripts/world/world_lighting.gd`, made in `main._build_environment`, stepped in `_update_lighting`) owns the WorldEnvironment, the sky (`scripts/world/sky.gdshader`: gradient, sun glow and disc, phased moon, stars) and one shadowed DirectionalLight3D that is the sun by day and the moon by night (`main.sun`, `main.env` still point at them).
- The stars turn once a day round a still star over north, with the Plough and the W round it, and I at the sky reads the way (Kyle, 2026-12-24; `docs/design/finding-the-way.md`).
  `SkyLight` (`scripts/world/sky_light.gd`, static) works out sun and moon directions (real solar path: latitude, declination), the moon phase (once a month, a third of a season: Block) and the look by sun height from keys in `data/lighting.json` (validated by `GameData`).
  Look only: gameplay daylight stays `GameClock.daylight`.
  Hooks: `overcast` (weather), the declination and latitude arguments (seasons, latitude climates).
  Fog thickens as the view distance shortens (`fog.density_per_view` over the view), so it hides where the drawn land ends, but never thicker than at `fog.min_view_m` (160 m, Medium's view), so Low's 96 m view has Medium's fog instead of 1.7 times it (`WorldLighting.fog_density_for`; Kyle, 2026-12-25, after Low looked "really foggy").
  Eye adaptation (Block, question 152): `SkyLight.eye_target` from the sky light, the shelter class and a nearby fire or lit torch (`Fires.burning_light_near`, `Lights.held_glow`) sets the tonemap exposure, only brightening and capped by `eyes.max_boost` so dark nights still need a light.
  Graphics options Eye adaptation, Bloom, Firelight shadows (fire OmniLights in group `EntityViews.FIRELIGHT_GROUP`, `set_light_shadows`; held torches and lamps too, see below) and Night brightness.
  Held lights cast shadows (asked for by Block, first draft): `LightViews.set_lit(at, glow, holder_layer)` with a holder layer (`LightViews.HOLDER_LAYERS`: slot 0 your first-person tool and hands, 1-3 other players, visual layers 17-20) makes a held light (group `LIGHT_GROUP`) whose `shadow_caster_mask` leaves out its holder; `LightViews.mark_holder` puts a holder's meshes on its layer (again after its held model is rebuilt); `LightViews.pick_shadows` (each frame from main) lets only the `MAX_SHADOWED` nearest to the camera cast shadows, when Firelight shadows is on.
  Placed torches and lamps join the same group and share the two shadow slots with held lights (Block, question 480).
  They pass no holder layer, so every player can cast a shadow.
  The sun or moon draws its shadow pass only while it gives light (`WorldLighting.shadows_on`, the Shadows option, and the light's energy above 0): under the horizon, with the moon set or new, its energy is 0 and Godot would still draw every caster for nothing (half the graphics card's time on a moonless night on lavapipe; `docs/report/2026-12-23-snow-low-sun-gpu.md`).
  Below `sun.one_split_below_deg` in `data/lighting.json` (5°) the light casts its shadows in one split instead of two, since a grazing light about doubles the shadow pass's filling for the same triangles (Block, question 3310, 2026-12-23).
  The sky's uniforms are only set when the light has moved enough to see, since each change redraws its reflection map.
- Light in the shade (asked for by Block, 2026-12-28): the ambient light comes partly from the sky (`sky_share` 0.7 in `data/lighting.json`), so tops in shadow are cooler and undersides warmer (`bounce`, the sunlit ground's light, in the sky shader's lower half for the ambient light only).
  `WorldLighting._split_ambient` takes the sky's mean light off the even part, so the shade stays as bright as the keys say; the share goes down in caves, under water and at night, where the sky is brighter than the shade should be.
  The tone mapper is AgX (`agx`: white, contrast, saturation), with `exposure` 1.08.
  The greyer clear sky, the haze and the look of overcast days are in [dreary-days.md](dreary-days.md).
  Ambient occlusion is short and gentle (`ssao`: 0.6 m) and on for Medium and High, off for Low; it darkens only the light in the shade.
  Blocks' own corner shading is in [block-looks.md](block-looks.md).
