# Wind and better weather effects (asked for by Block, 2026-12-18)

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

Block asked for "better quality weather effects, visual, physical, and audible" and "a wind system to go along with future windmills".
First draft, branch `claude/project-thread-obp08i` (after PR 144).
Still stateless from the clock and the world seed: nothing saved, co-op agrees.

- **Wind (`Wind`, `scripts/gameplay/wind.gd`; numbers in `data/climate.json` "wind"):** a mean speed from Weather's 0-1 wind (0.5 to 17 m/s, most of the time a breeze), a direction veering slowly about a prevailing west-southwest wind, and gusts of a second or two (more in rain).
  Speed grows with height and drops over rough ground (the log wind profile: open, forest, water).
  Words for the Surroundings panel ("Fresh breeze from the west", Beaufort names) and the speed through `Units.speed`.
- **Windmill hook:** `Wind.sample(world, pos, hours)` (the wind at a place, at its height over its ground) and `Wind.sail_power_w(world, pos, area_m2, hours)` / `Wind.power_w(speed, area)` (watts from swept sail area: nothing below 3 m/s, held at 11 m/s, sails furled from 20 m/s).
  The same shape as world generation's `WaterPower` for waterwheels, so mills and later machines all read watts.
  The post windmill reads it (first draft, `docs/roadmap/mills.md`).
- **Physical:** a cross wind bends thrown spears and sticks and, less, arrows and darts (`Wind.deflect` in `Hunting._fly`); wind fans an open fire so it burns its wood faster, up to 1.5x (`Fires.fan_mult`); things dry faster in the open in wind: woodpiles, racks, cut grass and a wet player (`Wind.dry_mult`, up to 1.6x); walking into a strong wind (above 9 m/s) in the open is slower and with it a little faster (`Wind.walk_mult`).
- **Storms (`data/climate.json` "storms"):** warm heavy rain is a thunderstorm; lightning strikes are decided per game minute from the clock and seed (`Weather.lightning`: time, distance, bearing, power), so every player sees the same flash.
  These far flashes (250 m and beyond) stay look and sound only; strikes near players are the ground strikes below.
  `Weather.ground_wet` says how wet the open ground looks after the last hours of rain, drying faster in wind.
- **Lightning strikes and fires (decided by Block, 2026-12-18, widening his answer to question 351): "Lightning should hit any block or object over 4 m from the ground; if the object is flammable it should cause fire."** Lightning never hits players (Block, question 351).
  **First draft built on `claude/project-thread-7zfaf7`, stacked on Kyle's fire spread (PR 210), since a struck thing burns as one of its wild fires** (`Lightning`, `scripts/gameplay/lightning.gd`; numbers in `data/climate.json` "storms" "ground"): the land is cut into 64 m cells, and in a thunderstorm each cell has a small chance a game minute of a strike at a point in it, worked out from the clock and seed (`Lightning.strike_in`, `strikes_near`), so co-op players see the same strikes.
  The authority handles every strike within 256 m of a player once its minute is over (`Lightning.step_all`, from `Fires.step_all`).
  A strike hits the tallest block or object whose top is more than 4 m above the ground (the generated surface, or the water over it) within 20 m of where it comes down (`Lightning.target`: blocks scanned up to 32 m higher, and trees, placed storage, racks, woodpiles, items and the like; never players or animals).
  If that can burn by fire spread's lists (a tree, thatch, wattle, a post, a beam, a woodpile, wood lying on a roof...), it catches as a wild fire (`FireSpread.ignite`), which burns, spreads in dry weather and goes out in the rain like any other; stone and the like are hit and nothing happens.
  Nothing that tall: it goes into the ground.
  Players within 150 m are told.
  The look: `WeatherView` works out the same strikes round the camera (768 m since question 550) and flashes, thunders and draws a bolt down to what was hit (`_step_ground_strikes`, `_show_bolt`; look only).
  **Seen often, burning seldom (answered by Block, 2026-12-18, questions 550 and 551), built on `claude/project-thread-ogicun`:** at full storm about 7 or 8 strikes a game hour come down within 256 m of a player (was about 3), and bolts show longer, flicker with their return strokes and are drawn wider far off.
  Only `fire_share` (35%) of strikes can start a fire, and at most one strike a game hour sets anything alight.
  A strike can land up to 1.5 km out from its storm, so now and then one comes down where no rain falls; with nothing tall to hit it sets the dry tall grass there alight (no rain falling there, no snow, the ground not wet), counted in the same hourly cap.
  Tests: `tests/smoke_lightning.gd` (steps `smoke_lightning`, `smoke_lightning_fires`).
  Field guide: "Seasons, weather and air temperature" and "Fire spreading".
- **Visual (`WeatherView`):** rain falls as streaks along their own velocity, slanted by the wind, with small splashes where drops land; snow blows sideways; a cloud deck as thick as the weather's cloud drifts with the wind; lightning lights up the clouds and the land (`WorldLighting.flash`); fire smoke leans downwind.
  Shader globals (`project.godot` [shader_globals]: `wind_dir`, `wind_strength`, `wind_gust`, `rain_wet`, `rain_rate`) make plant sprites, leaf cards and tall grass sway and lean downwind, darken and gloss the ground after rain, and run wind waves and rain rings over water.
  Previews shown to Block before merging.
- **Audible (`Ambience`, sounds generated by `tools/audio/make_ambient.py`, thunder recorded since 2026-12-23):** heavy rain crossfades into its own loop, rain patters on a roof over you, the wind swells with the gusts, leaves rustle among trees in the wind (less in winter), and thunder follows each flash after its distance over the speed of sound (a crack and roll close by, a rumble far off; quieter inside).
  Captions for each.
- **Thunder you can hear (asked for by Block, 2026-12-23: "thunder needs sound"):** the thunder was built but went unheard: its generated sounds sat 10 to 20 dB under the heavy rain and were mostly bass below 150 Hz, which most speakers and headphones barely play.
  Following the project's free-asset rule, the thunder is now four CC0 recordings from Freesound (two cracks and rolls for strikes within 1.5 km, two rumbles low-passed for far ones; sources in `assets/sounds/ambient/SOURCES.md`), levelled louder than the heavy rain.
  It still comes distance over the speed of sound after the flash (about 3 s a km), fades with the square root of distance as a bolt is a line (full within 600 m, never under 0.3 so the farthest flash is still heard), is quieter in a closed room, muffled under water, faded in caves and on the Ambient volume slider, and up to four can roll over each other.
  In co-op each player hears the thunder of the flashes round them, after their own distance; a far flash picks the same sound for everyone.
  **Decided by Block (question 3280, 2026-12-23): about one far flash every 10 real seconds in a full storm** (`strike_chance` 0.2 a game minute, was 0.55), so each clap can roll out before the next; the ground strikes that start fires (question 550) are unchanged.
  Partly built on `claude/project-thread-huqxez` (draft pull request 563; next step: Block listens in a storm, F6 Weather, Thunderstorm).
- **Wet look (asked for by Block, 2026-12-18: "wetness should have a visual effect on the character"):** a wet player looks wet: a dark, glossy film over body and clothes that grows with the wetness meter, drops falling from them above about a third wet, on co-op players, the Tab view's model and your own first-person hands (`WetLook`, `wet_look.gdshader`).
  Visual only.
  Previews shown to Block before merging.
- **Tests:** `tests/smoke_wind.gd`.
- **Debug weather and season controls (asked for by Block, 2026-12-18):** the F6 debug menu's Weather page holds the weather at a preset (clear, overcast, rain, heavy rain, thunderstorm, snow, gale; `data/climate.json` "debug_weather", `Climate.set_weather_override`, `GameAuthority.debug_set_weather`, shared with co-op players, never saved; snow and thunderstorm also set the air temperature they need) until Natural is picked, and jumps the clock forward to the first day of the next spring, summer, autumn or winter at the same time of day (`DebugMenu.hours_to_season`).
  A fixed climate (tests) ignores held weather.
- **Windmills:** a first draft of a post mill grinding grain is built with the waterwheel mill (asked for by Block, 2026-12-21; see `docs/roadmap/mills.md`); question 350 put it in the bronze age, and Block moved both mills to the copper age (question 1470: their axle and post need a copper adze or axe).
  Lightning fires (351) are built on `claude/project-thread-7zfaf7` and wind spreading fires (352) with fire spread (PR 210): see above and under M4.
