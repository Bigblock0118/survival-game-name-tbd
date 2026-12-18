# World lighting (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- World lighting (asked for by Block, first draft): `WorldLighting` (`scripts/world/world_lighting.gd`, made in `main._build_environment`, stepped in `_update_lighting`) owns the WorldEnvironment, the sky (`scripts/world/sky.gdshader`: gradient, sun glow and disc, phased moon, stars) and one shadowed DirectionalLight3D that is the sun by day and the moon by night (`main.sun`, `main.env` still point at them).
  `SkyLight` (`scripts/world/sky_light.gd`, static) works out sun and moon directions (real solar path: latitude, declination), the moon phase (once a month, a third of a season: Block) and the look by sun height from keys in `data/lighting.json` (validated by `GameData`).
  Look only: gameplay daylight stays `GameClock.daylight`.
  Hooks: `overcast` (weather), the declination and latitude arguments (seasons, latitude climates).
  Eye adaptation (Block, question 152): `SkyLight.eye_target` from the sky light, the shelter class and a nearby fire or lit torch (`Fires.burning_light_near`, `Lights.held_glow`) sets the tonemap exposure, only brightening and capped by `eyes.max_boost` so dark nights still need a light.
  Graphics options Eye adaptation, Bloom, Firelight shadows (fire OmniLights in group `EntityViews.FIRELIGHT_GROUP`, `set_light_shadows`; held torches and lamps too, see below) and Night brightness.
  Held lights cast shadows (asked for by Block, first draft): `LightViews.set_lit(at, glow, holder_layer)` with a holder layer (`LightViews.HOLDER_LAYERS`: slot 0 your first-person tool and hands, 1-3 other players, visual layers 17-20) makes a held light (group `HELD_GROUP`) whose `shadow_caster_mask` leaves out its holder; `LightViews.mark_holder` puts a holder's meshes on its layer (again after its held model is rebuilt); `LightViews.pick_shadows` (each frame from main) lets only the `MAX_SHADOWED` nearest to the camera cast shadows, when Firelight shadows is on.
  Lights set in the ground pass no layer and stay shadowless.
  The sky's uniforms are only set when the light has moved enough to see, since each change redraws its reflection map.
