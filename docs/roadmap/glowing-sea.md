# The glowing sea on summer nights (proposal; asked for by Kyle, 2026-12-24)

Part of the plan in `ROADMAP.md`.
Record decisions, status and partly built work for this part of the plan here.

Kyle picked "glowing water on warm summer nights" from a list of ocean ideas (2026-12-24).
He then asked that this be left as notes for Block, because it is hard graphics work (2026-12-24).
Nothing is built.
This is a proposal, not a decision: the open questions are in `docs/questions/q4630-glowing-sea.md`, and only Block or Kyle decide them.
Agent: Claude Code (notes only), branch `claude/glowing-sea-notes`.

## What it should look like (true to life)

Bioluminescence in the sea is plankton that flash a cold blue-green light when they are disturbed, so the glow is a light of movement, never a steady sheet.

- Small blue-green sparks and a short soft glow where waves break and where the surf washes up the shore.
- A bright trail where something moves through the water: a swimmer, a canoe's wake and paddle strokes, a fish or a school close to the surface, a thrown stone or a dropped item.
- The glow lasts about a second and fades, so a swimmer leaves a trail behind them that dies away.
- Rarely, a faint milky glow over still water far out on the calmest nights; not in the first draft.
- Dark water only. The glow cannot be seen in daylight, and the moon washes it out, so a bright full moon makes it faint and a new moon makes it strong.
- It is cold light and adds no light to the world: it does not light the player, the shore or a boat (no `OmniLight3D`), only the water's own colour.

## When it shows

- Only some nights, not every night. Real blooms come and go over days to weeks, and the sea is dim most summer nights.
- Warm water and calm to moderate seas favour a bloom. Storm seas, rain, high waves and a thick cloud of foam break it up in practice, so a storm night has little of it.
- It is a summer thing, strongest in the warm months and absent in cold ones (and never under ice; `sea_ice_cm` already says where the sea is frozen).
- Latitude: the warm south of the map has it longest, the cold north little or none (`Climate.latitude_at`).
- Sea only. Fresh lakes and rivers do not glow (a flow map alpha under 0.75 is the sea; see the tide lines in `water.gdshader`).
- Surf only needs the shore: the sparks sit where the existing white foam lines are (`shore`, `fast` in the fragment), so the glow follows the foam the shader already makes.

A bloom needs a rule that is pure in game time and place, so co-op clients agree and nothing is saved:

- `SeaGlow.level(hours, lat, where)` (a new helper, 0 to 1) from the season (warm months), the temperature (`Climate.air_c`), the wind and rain (`Weather.at`, calm is better), the night (`Calendar.daylight`, and the moon's phase from `SkyLight`), and a slow noise in game time and place (as `Weather.noise`) so a bloom comes and goes over a few days and covers part of a coast.
- It follows the same stateless pattern as `SeaWaves` (pull request 643): the clock, the seed and the place decide, no state is stored, and there is no save change.

## How it could be drawn

The sea is one shader, `scripts/world/water.gdshader`, on one shared material (`ChunkRenderer.water_material`), so the glow is an addition to its fragment.

- A new uniform `sea_glow` (0 to 1), set each frame by `SnowView.update` beside `sea_ice_cm` and `tide_m` (that is where the water material's other time-and-place values are set), or by a small view of its own in `WorldStart.surroundings`.
- In the fragment, where the sea's flow-map alpha says sea: add an emissive blue-green (`EMISSION`) scaled by `sea_glow`, by the night (the sun's height) and by a mask:
  - the breaking mask from the wave crests and foam (`SeaWaves`, once pull request 643 is on main, gives the crest height and slope; until then the existing foam terms),
  - the shore wash mask (`shore`, `lap`),
  - sparkle: a fast-flickering gradient noise (`gnoise`) thresholded to small points, so it reads as sparks and not as a lit surface.
- Things moving through the water: the shader cannot know where the player is on its own. Options are a small array of recent disturbance points (position, age) passed as a uniform (like `snow_levels`), or a small ring texture the CPU stamps swimmers, canoes and splashes into and the shader fades with age (like the flow map). The array is cheaper and enough for a handful of players and boats.
- The CPU side finds the disturbances from things that already exist: swimming (`Swimming`/water depth lookups), the canoe's position and speed (`Canoes`), and the wave and foam code. Nothing new ticks every distant entity: only the camera's own neighbourhood needs it.
- Bloom, so tonemapping and glow make it shine: `WorldLighting.apply_graphics` already takes a `bloom` flag, and eye adaptation (`SkyLight.eye_target`) must not wash the glow out. Block should try it with and without bloom, and on Low.

## What it touches

Files:

- `scripts/world/water.gdshader` (the glow), `scripts/world/snow_view.gd` or a new view (setting `sea_glow` and the disturbance points), a new `scripts/world/sea_glow.gd` helper, `data/climate.json` for the numbers (a `sea_glow` block, tuned there as the rules ask).
- `docs/design/sea.md` and `docs/design/water-in-the-world.md` for the design, `docs/design/world-lighting.md` if the bloom changes, and a field guide page with a picture (`data/guide.json`, `tools/guide/`).
- A smoke check that the level is pure in game time, zero by day, in winter and in storms, and the same on every client.

Open pull requests that touch the same lines (checked 2026-12-24); build after them or merge main and keep their lines:

- 643 (storm waves): changes `water.gdshader`'s vertex and fragment (wave height, white caps) and `sea.md`. The glow's wave-break mask should read its crest height, so build after it.
- 683 (murky sea water): changes the sea's colours in `water.gdshader` (grey-green shallows, dark deep water).
- 663 (deep sea): the world 64 blocks higher and a deeper open sea.
- 714 (waterfalls): the shader's side faces; the glow touches only top faces.
- 665 (seaweed under the surface), 684 (blocks sink into water), 772 (kelp and seagrass): sea content that a glow would sit over; no shader overlap, but check the look.

Performance (Low is the Minimum tier and the walk test checks frames):

- Everything is in the fragment shader on the water only, with a few noise lookups; keep it to one or two `gnoise` calls and skip it all (a uniform branch on `sea_glow`) by day and in winter, when it is zero.
- The disturbance array is a fixed size (say 16) with no allocation per frame.
- It adds no lights, meshes, materials or draw calls (see the rules on shared materials and draw calls in `CLAUDE.md`).

## Not for the first draft

- Glow on land water (lakes, rivers), glowing fish or jellyfish as animals, and any gameplay use (light for fishing, a warning of a school, a map mark). The ideas fit later: fish shown by their trail would fit the fishing and weirs work.
- A light cast on a boat or the shore.

## Status

- Not built. A proposal for Block, who asked to be given the graphics work; the room for it is the shader, after pull requests 643 and 683 land.
- Next step: Block or Kyle answer the open questions (4630 and on); then a first draft with the surf and swimmer's trail only, shown to Kyle on his graphics card before it is marked ready (the rendering rule).
