# Dreary days (current design)

Asked for by Block, 2026-12-28 ("an overall dreary industrial feel to the basic design style"; the mood itself is in `docs/art_mood.md`).
Look only: nothing here changes the weather, warmth or light you can work by.

- **Clear days** have a greyer sky, a bit more haze and a softer, paler sun than before (the `keys`, `fog` and `agx` numbers in `data/lighting.json`).
  Sunrise and sunset keep part of their warm glow, and the haze leaves the night sky alone (`fog.sky_affect_night`), so the stars you find your way by stay clear (Kyle, 2026-12-24).
- **Dreary days** come on top of that when the sky is overcast (Block: some days look like "a dreary overcast fall or winter day", "it shouldnt always be that dark").
  `DrearyDays.strength` (`scripts/world/dreary_days.gd`) is 0 up to half cloud cover, full from 0.88, times the season's share: all of it in autumn and winter, half in spring and summer, blended through the year.
  At full strength everything loses half its colour, turns a little brown and the picture is slightly darker and harder (`dreary` in `data/lighting.json`).
  None of it reaches deep into a cave or under water.
- **What keeps its colour** (Block): flames, embers, blood, ripe food and fresh metal.
  So the colour isn't drained by a filter over the picture but by each shader: `scripts/world/dreary.gdshaderinc` reads the shader global `dreary`, which `WorldLighting` sets, and `dreary_look` is the last thing done to a surface's colour.
  Flames, coals and glowing metal have shaders of their own that don't call it, and blood on the ground is drawn with a plain material.
  Voxel models carry `keep` in their material (`DrearyDays.keep_of`, from the item's category and parts): food and metal things keep all their colour, a plant in fruit or ripe keeps everything but its greens, and a fire's ember bed keeps its glow.
  Snow stays white.
- A new shader that draws something in the world calls `dreary_look`, or is named in `tests/smoke_dreary_days.gd` as one that keeps its colour.
- Not done: things drawn with a plain `StandardMaterial3D` (dust, a few small parts) aren't drained.
