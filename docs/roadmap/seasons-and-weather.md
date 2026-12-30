# Seasons and weather, built (first draft, `claude/project-thread-obp08i`; Block, question 52)

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

## Status

- **Seasons and weather** (moved from the status table in `ROADMAP.md`, 2026-12-18): First draft on main (PR 144); wind, storms and better weather effects on main (PR 177; see "Wind and better weather effects"). Lying snow and frozen ponds (questions 200, 126, 150), rain gear (question 204) and winter grains (question 205) on main. Local weather (question 203) and local wind (question 354) on main (PR 222). The winter look (question 202) and winter stands (question 411): first draft on `claude/project-thread-u1gq4v`. Spring growth (Kyle, 2026-12-19): first draft on `claude/project-thread-dh6jsj`; spring grass (Block, question 910): first draft on `claude/project-thread-1630hu`. Next: seasonal animals and bees, windmills. Questions 350 to 354 answered by Block (350 to 353 not built yet)

## Plan

Built in its own thread ("Add seasons and weather", asked for by Block, 2026-12-17) alongside world generation steps 2 and 3.
Everything is worked out from the game clock and the world seed, so nothing new is saved (no save version change) and co-op clients compute the same weather as the host.
Numbers in `data/climate.json`; rules in `Calendar` (`scripts/core/calendar.gd`), `Climate` and `Weather`.

- **Calendar:** four seasons of 28 game days (Block, question 52), spring first; each season has three months of 9⅓ days, named early, mid and late (Block, 2026-12-17: a season is about three months).
  The game starts on day 8 of spring (early spring, a week before the equinox).
  Day length follows the year: about 12½ hours at the start, 16 at midsummer, 8 at midwinter, with sunrise and sunset in Tab's Surroundings panel.
  `GameClock.daylight()` is now seasonal; `GameClock.daylight_at` stays the first day's curve.
  The moon (3 cycles a season, one a month) belongs to the lighting work (`SkyLight`), which takes the sun's declination from `Calendar.light_phase`.
- **Temperature:** the day's mean follows the year (about 7 °C at the start, 20 °C in midsummer, 0 °C in midwinter), with a day's swing of about 9 to 12 °C (wider in summer, narrower under cloud) and a slow weather anomaly of up to 4 °C either way.
  The first day matches the early-spring numbers from before seasons (1.5 to 12 °C).
  `Survival.air_c(hours, lat)` forwards to `Climate.air_c`, so survival warmth, spoilage, racks, storage and cellars all follow it.
- **Weather:** smooth noise over game time from the world seed (fronts over a couple of days, shorter showers): cloud, rain or snow intensity and wind.
  It rains or snows about 30% of the time in spring, 22% in summer, 34% in autumn and 30% in winter, as snow below 0.5 °C.
  The same weather everywhere on the map for now.
- **What it does:** rain soaks a player out in it slowly, up to 85 of 100 (Kyle: not all at once like water); snow a quarter as much; clothing `rain_shed` or a fur treatment slows it.
  **Rain gear (Block, question 204; first draft, branch `claude/project-thread-u1gq4v-rain-gear`):** three tiers, early to later: the woven grass rain cape (twined on a weaving pattern from cut grass or reeds; sheds 60%), the birch bark rain cape (six bark sheets stitched with spruce-root lashing; sheds 80%, heavier, slows you a little more) and oiled leather (deer or boar leather clothes treated with tallow or beeswax shed more than treated fur: `oiled_rain_shed` per garment, 55% tunic, 45% leggings, 35% moccasins).
  The best garment worn counts.
  Capes go in the jacket slot, so a cape or the fur cloak, not both (Block, question 410), each with an icon and its own look on the player model.
  Both capes are slim on the player (decided by Kyle, 2026-12-18: the first look was too puffy): close round the body, as wide as the chest, short flaps over the upper arms and the arms free.
  Wind chills a player in the open by up to 5 °C, less inside a structure (warmth source "wind", a HUD badge).
  Rain puts out fires (Block) and lights (Block, question 15) with nothing overhead.
  Rain stops drying in woodpiles and on racks and slows cut grass drying on the ground (Block, question 24; item `rain_delays`).
  "Overhead" means any block that covers (`VoxelDefs.covers`), up to the sky.
- **Plants and crops:** nothing grows in winter, autumn at half pace (`Climate.growing_hours`, exact across season boundaries); grown wild patches flower and seed in their months (question 66; species `months` in `data/plants.json`: dandelions flower in early spring, nettles in summer, wild grain ripens from mid summer to early autumn, great mullein flowers through summer and its dry seed stalks, the torch stalks, stand from early autumn to early spring).
- **Shelters even out the inside air (Block, question 89):** a Shelter or Solid shelter pulls the air toward the day's mean by its insulation, so it is cooler on a hot afternoon and warmer on a cold night; the flat shelter bonus fades out as the outside air warms from 14 to 24 °C.
- **Cellars:** the deep ground follows the year, coldest in early spring and warmest in early autumn (`Climate.ground_c`).
- **Sight and sound:** rain streaks and snowflakes fall around the camera and stop on anything overhead (`WeatherView`, no texture files); rain is also seen falling over the land, thickens the haze, wets open ground and drips off roof edges (`RainLook`; asked for by Block, 2026-12-29; first draft on main, pull request 1300); a generated rain loop (`tools/audio/make_ambient.py`), louder wind in windy weather and fewer birds in rain and in winter (`Ambience`).
  The sky's cloud cover is for the lighting work: `lighting.overcast = Weather.at(hours)["cloud"]`.
  Improved with wind (see "Wind and better weather effects").
- **Latitude:** `Climate.latitude_at(world, pos)` (degrees north of the start band) reads world generation's `WorldGenerator.latitude_deg(z)` (0 in the middle of the first map, about 5 degrees a km north, held at 25 past 5 km; Block, questions 160 and 164; on pull request 910 three bands instead, rising from 0 to 6 degrees across the first 10,000 blocks each way, 10 degrees for the next 30,000 and 25 beyond, Block, questions 91000, 91005 and 91007); going north costs 0.6 °C a degree (about 15 °C colder at the north limit, 15 °C warmer at the south) and widens the yearly swing and day length.
  The player's air, the HUD and Surroundings use the player's latitude; Surroundings names the region by latitude band (`data/climate.json` "regions": Warm south to Far north).
  Food keeping follows the latitude too (asked for by Block, 2026-12-18; branch `claude/project-thread-ngbd3h`, thread "Make food storage use latitude"): carried food feels the carrier's air, food lying out, waiting on a fire or in a pot, on a drying rack, in placed storage and in cellars feels the air where it is, cellars hold food near the deep ground's temperature at their latitude (`Cellars.earth_c(hours, lat)`), a carcass spoils at its own latitude, and the sun on racks and food in the open rises and sets by the latitude's day length and the local cloud.
  Tab's Surroundings gives the sunrise and sunset for where you stand.
  Food keeping goes only by the temperature where the food is and the storage spot (cellar, pit, container, nearby fire), with no separate latitude factor: latitude only sets the local air, the same air the player feels there (decided by Block, 2026-12-18; question 621 is open).
  The sky still keeps the lighting data's latitude (dropped from this branch at Block's word, 2026-12-18).
  Still map-wide: `GameClock.daylight` (gameplay daylight such as the HUD and animals) uses the start band's day length.
- **Tests:** the smoke test runs in a fixed climate (`Climate.set_fixed(true)`: the first day, no weather, the old flowering cycle), the way `wildlife = false` keeps animals out; `tests/smoke_weather.gd` turns seasons and weather on and checks them.
- **Lying snow and ice (Block, question 200: "snow lies and water freezes", its own pull request; first draft, branch `claude/project-thread-u1gq4v`, thread "Add winter snow, ice and rain gear"):** `Snow` and `Ice` (numbers in `data/climate.json` "winter") work out the snow depth and the ice on still water hour by hour from the weather and air temperature since the last midsummer, per whole degree of latitude, kept in Engine metadata and only run forward, so nothing is saved (no save version change) and co-op clients agree.
  Snow falling below freezing adds up to 1.5 cm an hour (most 60 cm), melts in a thaw (0.07 cm a degree-hour) and in rain; it lies only where nothing covers overhead, slows walking (1.2% a cm, at most 45%, in `speed_factor`) and shows on Tab's Surroundings ("Ground:").
  Still water cools toward the air over days and then freezes from the top, thickening by Stefan's law (thin ice grows fast, thick ice slowly), and thaws above freezing; running water freezes thinner in proportion to its current and stays open from 0.5 m/s (the middles of streams and the river).
  **Ice mostly in winter (asked for by Kyle, 2026-12-23; first draft on main (pull request 552), tried by Kyle on his PC 2026-12-23; Block's view is question 3150):** ice starts only after a cold spell (the air's mean over about two days below -1 degrees), not on one frosty night.
  The spring sun and rain melt it, and it thaws faster a degree, so a new world's ponds are open from the start to about 1.5 km north.
  Shallow water (ponds, lake edges, to 2 m) freezes first; deep water (a lake's middle, from 5 m) stays warm longer and freezes about a week later.
  Ice from 5 cm holds a person: the top water cell blocks movement (`VoxelWorld.ice_hours`, set by `Ice.refresh` from main and the authority, asked by `VoxelWorld.cell_blocks_box`).
  On the test seed the start latitude gets snow on 10 to 30 winter days and only brief hard ice; 5 degrees north, about 40 snow days and 17 days of walkable ice; 20 degrees north, snow all winter and ice to 40 cm (the first draft's numbers; with Kyle's ice rule above, on three seeds: no walkable ice at the start latitude, a few days 2 degrees north, 13 to 19 days 4 degrees north, all of it in winter).
  Drinking or filling a container through the ice needs a carried tool to break it.
  Fish traps (Block, question 126): a water trap in frozen water catches nothing and loses 0.15 quality an hour frozen in (at most 30), applied when taken up ("worn by ice"); traps can't be set in frozen water.
  The sledge (Block, question 150): `Haulers.ground_at` reads "snow", "ice" and "frozen" ground (still-water ice of 3 cm or more), where the sledge drags 1.8, 1.7 and 1.3 times easier (the travois barely changes), and no hauler ever makes you faster than walking unhitched.
  Looks: `SnowView` (client side) builds a small cover map round the camera only while snow lies, so the block shader whitens top faces open to the sky (patchy at first, whole from a few cm), and the water shader shows ice by the current and snow on it.
  **Snow builds up (asked for by Kyle, 2026-12-26: "the more it snows it should build up"; he picked a raised snow layer near the player on a card over a shader-only look; first draft on main (pull request 936)):** near the camera (about 30 m) a snow surface stands over each open column as high as the snow lying there (from 2 cm up to 60 cm), with sides down to the ground where it steps, so grass, low plants and things on the ground are buried as it deepens and you stand in it; farther off the white tops go on alone.
  Footprints in snow are drawn on it.
  **Trails in the snow (asked for by Kyle, 2026-12-28: "maybe we should leave a trail in the snow"; first draft on main (pull request 1097), still to be tried on Kyle's graphics card):** walking presses a path into it, deeper each time, that new snow and drift fill again ([design](../design/snow-trails.md)).
  A trodden path is faster to walk than untouched deep snow (decided by Kyle, 2026-12-28, question 109702).
  **Deep snow hides the tall grass (Kyle, 2026-12-28: "snow should not show the grass in it"; same pull request):** from 20 cm it is out of sight and can't be pulled.
  Kyle on the previews, 2026-12-28: "love the trailes" and, of the grass, "way better"; the dark strip of ground under snowy steps is covered too, at Kyle's ask.
  Next: Kyle's look at both on his graphics card.
  The tide flats near the player get their snow at low water too (Kyle, 2026-12-26: the flats near him were bare while far ground had snow).
  Next: Kyle's look on his graphics card.
  Field guide: seasons page.
  Checks in `tests/smoke_winter.gd`.
  Not built: snow on trees, plants and built pieces, snow drifts, animals on ice (falling through thin ice is in [Winter dangers](winter-dangers.md)).
- **Local weather (Block, question 203: "yes, with latitude climates": fronts move across the map and hills get more rain; first draft, branch `claude/project-thread-u1gq4v`):** `Weather.at(hours, where)` takes a place (`Weather.place(world, pos)`: x, z, the generator's hill share, latitude).
  The weather systems move across the map with the prevailing west-southwest wind at `front_kmh` (2 km a game hour), so a spot downwind gets a front later; showers fall in bands across the front (`band_m`, shifted up to `band_shift_h`), so it can rain in one valley and not the next (about 7% of hours differ 4 km apart); the hills rain more often and harder (`hill_wet`: about 44% of hours at the top against 33% on low ground); and the latitude shifts how wet it is (`lat_wet`: the warm south drier, the cool north wetter, the far north drier again).
  With no place it is the weather at the start, as before.
  The player's soaking and drying, fires and lights going out, racks and woodpiles drying, water paint washing off, the wind (`Wind.at(hours, where)`, so gusts and walking into the wind follow the local front), Surroundings, the F6 weather line, the sky's cloud, rain and lightning around the camera (`WeatherView.world`) and the ambient sound all read the weather where they are.
  Lying snow takes each latitude band's weather on its line through the start (`Weather.place_lat`).
  Map-wide still: the temperature anomaly and its cloud (so the air is the same at one latitude), and the river current's rain (`WaterPower.flow_mult`).
  Numbers in `data/climate.json` "weather"; tests `tests/smoke_local_weather.gd`.
- **Local wind (Block, question 354: "yes, hills, valleys and woods shelter or funnel the wind, together with local weather"; first draft, branch `claude/project-thread-u1gq4v`):** `Weather.place` also reads the generated ground 40 m round a place in 8 directions and whether it is wooded (`Wind.terrain`: `ring`, `woods`), and `Wind.local_mult(where, dir)` turns that into a speed multiplier for the wind blowing that way: a hilltop or ridge standing above the ground round it catches more (about 1.35× for 12 m up), a hollow or valley floor less, the lee of higher ground upwind less again, a valley running with the wind funnels it (its sides higher than the ground along it) and woods shelter the ground under them (0.6×); held between 0.35× and 1.6×.
  `Wind.at(hours, where)` scales its speeds by it (`local_mult` in its result), so wind chill (`Weather.wind_chill_for`), walking into the wind, drying, fanned fires, shots and throws, Surroundings, the sway and the wind sound all feel it.
  A windmill's `Wind.sample` uses the ground shape but leaves woods to its forest roughness.
  Numbers in `data/climate.json` "wind" "local"; tests in `tests/smoke_local_weather.gd`.
- **Winter look (Block, question 202; first draft, branch `claude/project-thread-u1gq4v`):** birch, oak and elm leaves turn their autumn colours (birch yellow first, oak orange-brown last, elm between) and fall a few at a time through the autumn, each tree on its own schedule, near and far; trees stand bare through the winter and leaf out over the first quarter of spring; the colder north turns earlier and leafs out later; pines and spruces stay green.
  Grass (blocks and tall grass) dries toward straw from late summer and greens again in early spring.
  Nettles, cattails, reeds, rushes, hazel and willow show a `dormant` winter stage (dead stalks, bleached cattails bursting into fluff, golden reeds, bare hazel with catkins, red willow rods).
  A dead winter nettle gives only stalks, already retted, and nothing to eat (Block, question 411).
  Look only otherwise: worked out from the clock, nothing saved. Design in `docs/design/season-look.md`; tests `tests/smoke_season_look.gd`.
- **Far bare trees show their branches (asked for by Kyle, 2026-12-23: "fix the bare trees"; first draft on main (pull request 664); Kyle looked at it on his graphics card, 2026-12-23: "looks good"):** a far oak, birch, elm or alder with its leaves down was its leafy far picture with about one crown pixel in five kept as "twigs", a see-through speckle.
  Each now has a bare picture baked in the same frames, and the far view goes over to it as the leaves fall and back as they come out in spring (`docs/design/trees-and-felling.md`).
  The wildwood's seven trees (pull request 554) have theirs too; a tree added later that drops its leaves needs its bare pictures baked the same way.
- **Spring growth (asked for by Kyle, 2026-12-19; decided by Kyle from his approved previews, `docs/previews/trees/`; first draft, branch `claude/project-thread-dh6jsj`):** through the early spring, fresh oak, birch and elm leaves are a brighter, yellower green that fades into the summer colour by early summer (built crowns and cards, Block's pack models and their far views).
  The evergreens show it as real ones do: pale lime new shoots in patches at the tips of pine, spruce and yew sprays, and lime flecks on their solid crowns.
  It is `season_look.w` (`SeasonLook._fresh`), with numbers in `data/climate.json` "season_look" "spring"; built crowns carry `SeasonLook.crown_code` (evergreens 4 to 6).
  Grass blocks and tall grass green up brighter through the early spring too (decided by Block, 2026-12-20, question 910; first draft, branch `claude/project-thread-1630hu`): the same lift as the leaves, a little softer (`lift_grass`), on their green parts only, fading with the leaves by early summer.
  **Decided (Block, 2026-12-20, Q910 spring growth):** grass blocks and tall grass green up brighter through the early spring too, like the leaves; built (first draft on main, PR 302).
- **Not built yet (next steps):** spring eggs for land birds (deer, goats and sheep already come less often in autumn and winter, `data/animals.json`), bees overwintering (colonies already swarm once a year, `BeeForecast`), mud on trails (question 77), thatch leaks (question 106).
  Rain waters open plots (asked for by Block, 2026-12-28; `docs/design/farming.md`).
- **Summer heat (decided by Block, 2026-12-23, question 3533 (b): "summer only spoils food faster and dries wet things, using systems already built", and question 3630 (c): body heat runs hot in any hot summer too; first suggested from the Vintage Story and TerraFirmaCraft comparison, question 330; first draft on main, pull request 652, `docs/design/summer-heat.md`):** no new meter.
  Body heat runs hot in any hot summer weather (Block, 2026-12-23, question 2503 (a) widened by question 3630 (c)): the sun out in the open, half the warmth of worn clothes and work heat the body above normal when the heat on it passes about 30 °C, and shade, fewer clothes, rest, wet skin and water cool it; Hot, Overheating and Heatstroke stages make you thirstier, slower and at worst cost health (`SummerHeat.heat_load_c`).
  The sun warms food lying out in the open by the season and the time of day (`SummerHeat.sun_c`, up to about 12 °C at a clear midsummer noon), so it spoils faster in summer than in winter, in place of the old flat sun multiplier.
  Warm air above about 15 °C, plus the sun out in it, dries woodpiles, peat stacks, cut grass, drying racks, clothes racks, greenware and mud bricks, a new clay oven's walls and a wet player faster, up to twice as fast (`SummerHeat.dry_mult`); cooler days dry as before.
  Decided by Block (2026-12-29): cold does not slow drying (question 3631), carried food does not feel the sun (question 3632), and the sun does warm a cold body (question 3633, not built yet).
