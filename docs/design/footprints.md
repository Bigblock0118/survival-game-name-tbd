# Footprints and animal tracks (current design)

This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

Decided by Block (questions 78 and 2214, 2026-12-22): snow footprints for players and animals, and animal tracks in snow, mud and sand that fade over hours and read as "deer tracks, a few hours old".
Kyle picked it to build on 2026-12-23.

## What the player sees

- A player or land animal that steps onto another block leaves its print there when the ground takes one: lying snow, sand, or mud.
- Mud is bare soil (`mud_on`) within `mud_water_m` of water, or wet from rain in the open (`Weather.ground_wet` at least `mud_wet`).
- Aiming at the ground under a print reads it: "Red deer tracks in the snow, a few hours old, heading north".
- Prints fade over game hours (`life_h` by ground).
  Each hour of heavy rain adds `heavy_rain_age_h_per_h` game hours to a print's age in the open (`data/animals.json`); the hourly trails-ageing pass charges each interval once, and the extra fading stays after the rain stops. `Weather.exposed` keeps covered prints out of the rain.
  In snow they also go when it thaws, and pale as new snow falls on them (`bury_cm`).
- A print goes when its ground is dug away or built on.
- A player in shoes leaves the outline of the shoe instead of a bare foot (asked for by Kyle, 2026-12-23): moccasins, fur foot wraps and rough fibre foot wraps each have their own, and the crosshair names them ("Moccasin footprints in the snow, fresh, heading east").
- Fish leave none, nor does a dragged load.

## How it works

- `Footprints.lay` is called from `Trails.step`, on the host.
- One print a column, the newest: `trails["prints"]`, column -> [walker, game hour, x, height, z, yaw, ground, snow depth].
  A retrodden column is taken out and put in again, so the oldest always come first: `Footprints.fade` (once a game hour, from `Trails.fade`) stops at the first young one, and past `max` the oldest is dropped.
- `Footprints.clearness` works out how clear a print is when it is read or drawn. The hourly ageing pass advances its stored hour for heavy rain in the open; it uses the previous `trails["fade_h"]` so rain isn't charged twice.
- Rain's wetness is worked out once per 64 m square and quarter hour, since a herd asks at every step.
- Saved with the trails state; a save from before loads with no prints, so the save version stays.
- Co-op: a part of the trails state like "wear" (`Trails.put` and `drop`, `NetInterest.TRAIL_PARTS`), so clients get prints near them, up to 4 s after the step.
- `FootprintViews` draws the prints within `view_m` as one MultiMesh with one material (one draw call), looking through the columns round the player a little each frame (`FrameBudget`; "footprints" in the F10 report).
- The art is `assets/textures/fx/footprints_4x4.png`, drawn by `tools/fx/footprint_art.py`: fourteen prints, tinted by the ground in `footprints.gdshader`.
- `Trails.step` is given the player's id, and `Footprints.shod` gives the shoes worn; the print keeps the shoe's item id as its walker ("shoes" in the data).
  A new item worn on the feet needs a line there, or the smoke test fails (`Footprints.shoes_missing`); in the game it leaves a bare foot's print.
- Numbers, each walker's print, size and name: `data/animals.json` "footprints", checked by `Footprints.validate`.
- A new land animal needs its own line there: the smoke test fails without it (`Footprints.missing`).
  In the game such an animal only leaves no tracks, with a warning in the log and nothing on the screen.
- The prints to pick from are `FootprintViews.PRINTS`: "web" fits any web-footed bird (ducks, gulls, puffins) and "ox" any cattle.
- Sand still churns to loose sand when trodden, as before (`Trails`, question 78).

Tests: `tests/smoke_footprints.gd`.
Open choices: questions 3550 to 3553.
