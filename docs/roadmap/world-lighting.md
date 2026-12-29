# World lighting (asked for by Block, 2026-12-17)

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

Block asked for better, more immersive world lighting, and for moonlight with moon phases.
His style guide keeps block textures flat and evenly lit, so the light carries the mood.

- **Moon phases (decided by Block, 2026-12-17):** the moon goes from new to full and back **once a month**, and a month is a third of a season (a season is about 3 months, Block), so one cycle is 28/3 ≈ 9.3 game days, three per 28-day season.
- **Built (first draft, branch `claude/project-thread-3wrjbs`):** look only; gameplay daylight stays `GameClock.daylight`.
  - `SkyLight` (`scripts/world/sky_light.gd`, static, numbers in `data/lighting.json`, validated by `GameData`): the sun follows a real solar path for a latitude and declination (45° and 2.8° now, so it rises and sets at the hours the clock's daylight uses); the moon trails the sun by its phase (new with the sun, full opposite it, first quarter highest at sunset), and how much of it is lit follows the phase.
    The sky, fog, sun and ambient colours come from keys by sun height, blended, so dawn and dusk colour themselves and will follow the seasons' day length.
  - `WorldLighting` (`scripts/world/world_lighting.gd`, made by `main`): the WorldEnvironment, a sky shader (`scripts/world/sky.gdshader`: horizon gradient, a warm glow round a low sun, the sun's disc, the moon lit on the side facing the sun so its phase shows, stars that come out at dusk) and one shadowed directional light that is the sun by day and the moon by night, so a full moon casts soft shadows and a new moon leaves only starlight.
    Fog takes the sky's colour in the distance, and a thin mist lies over low ground in the early morning.
    **Low keeps Medium's fog (decided by Kyle, 2026-12-25):** a view shorter than 160 m no longer thickens the fog, since Low (96 m) looked "really foggy"; the edge of the drawn land shows a little more on Low.
  - Fire: burning fires can cast shadows (Graphics "Firelight shadows", on with the High preset); bloom adds a glow round flames and the sun.
  - **Held lights cast shadows (asked for by Block, 2026-12-18; first draft):** a lit torch or fat lamp in your hand or off-hand, or in another player's, casts flickering shadows under the same "Firelight shadows" option.
    A light never takes shadows from whoever holds it (their hand, arm, body and torch), so it doesn't black out the view; other players and everything else still throw shadows from it.
    Held and placed torches and lamps share two shadows (Block, question 480).
    Only the two lights nearest the camera cast shadows at once, and the rest still give light.
  - Graphics options: "Bloom", "Firelight shadows" and "Night brightness" (how dark nights are, for screens and taste; 50% is as tuned).
  - Hooks: `WorldLighting.overcast` (0-1) dims the sun, greys the sky and thickens fog, for weather; `SkyLight.sun_dir`'s declination and latitude arguments are where seasons and latitude climates plug in.
    Seasons and weather now drive them: `main._update_lighting` sets `overcast` from `Weather.at` (cloud) and `WorldLighting.declination` from `Calendar.light_phase` (up to 23.44° at midsummer), passed through `SkyLight.state`; latitude waits for latitude climates.
  - Eye adaptation (Block, question 152): the eye opens up slowly in the dark, capped at 2.5x, so complete darkness still needs a light (`SkyLight.eye_target`, `WorldLighting.eye`, Graphics "Eye adaptation").
  - The moon affects only the lighting, not gameplay (Block, question 153).

## More depth in the land's look (asked for by Block, 2026-12-28)

Block asked for four changes to the renderer, with nothing added to the texture arrays and materials still shared (`.claude/rules/rendering.md`).
The block pictures themselves are drawn again in a separate piece of work, also asked for by Block that day.

- **Corner shading (voxel ambient occlusion):** each corner of a block's face is darkened by the cells that crowd it, baked into the vertex colour by the mesher, so steps, crevices, overhangs and rooms get depth.
- **Sky light, AgX and contact shadows:** the light in the shade comes partly from the sky (about 0.6 to 0.8 of it), so tops in shadow turn cool and undersides warm; the AgX tone mapper instead of Filmic; and gentle short ambient occlusion (about 0.6 m) on Medium and High, so placed things, animals and feet sit on the ground.
- **Surface relief and puddles:** the height of each picture's surface goes in its alpha channel, and the block shader reads bumps, roughness (0.96 for soil and mortar to 0.72 for stone) and rain puddles in the low places from it, with no second texture array and no more texture reads.
- **No repeating grid:** a slow change of brightness (7 to 9 percent) and warmth over 6 and 24 m of land, and ground pictures turned and mirrored at random per block.

- **Damp banks:** a darker, glossier band about 0.35 m wide on ground beside water (asked for by Block later the same day).
- **Foot of trunks and stones:** soft dark ground round them, on every preset (asked for by Block later the same day).

First draft on main (pull request 1150): [block-looks.md](../design/block-looks.md) and [world-lighting.md](../design/world-lighting.md) say how each works.
What it costs is at the end of block-looks.md; numbers left for a playtest are questions 115001 to 115005.

## The dreary mood in the light (asked for by Block, 2026-12-28)

Block wants "an overall dreary industrial feel to the basic design style", with the light first ([art_mood.md](../art_mood.md)).
Clear days get a greyer sky, a bit more haze and a softer sun, and overcast days, mostly autumn and winter ones, lose about half their colour, while flames, embers, blood, ripe food and fresh metal keep theirs.
First draft on main (`WorldLighting`, `DrearyDays`): [dreary-days.md](../design/dreary-days.md).
Block approved the look from pictures of twelve views in the game (2026-12-28).
The numbers are question 120006, as built until a playtest.
