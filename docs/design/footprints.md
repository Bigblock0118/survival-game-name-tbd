# Footprints and animal tracks (current design)

This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

Decided by Block (questions 78 and 2214, 2026-12-22): snow footprints for players and animals, and animal tracks in snow, mud and sand that fade over hours and read as "deer tracks, a few hours old".
Kyle picked it to build on 2026-12-23.

## What the player sees

- A player or land animal that steps onto another block leaves its print there when the ground takes one: lying snow, sand, or mud.
- Mud is bare soil (`mud_on`) within `mud_water_m` of water, or wet from rain in the open (`Weather.ground_wet` at least `mud_wet`).
- Aiming at the ground under a print reads it: "Red deer tracks in the snow, a few hours old, heading north".
- An animal's print with a blood drop beside it (`Footprints.BLOOD_NEAR_M`) adds ", spotted with blood", so a wounded animal's tracks can be told apart from the rest of its herd's.
- A player of the hunter class reads tracks better (Block, question 3553 (c), pull request 1039): prints last `hunter_life_mult` (1.5×) as long, are drawn out to `hunter_view_m` (48 m instead of `view_m` 32 m), show exact hour age ("under an hour old", "1 hour old", "4 hours old"), and estimate the count of animals or people heading the same way ("Red deer tracks (3 animals) in the snow, 3 hours old, heading east"; "Footprints (2 people) in the sand, under an hour old, heading east").
- Prints fade over game hours (`life_h` by ground).
  Heavy rain in the open takes time off what a print has left, and the cut stays once the rain stops (Block, question 3552 (a), 2026-12-24): each hour of heavy rain since it was made takes `heavy_rain_age` hours off (1 at first, so it fades twice as fast while it pours).
  Prints under a roof, in a rock shelter or under anything that covers (`Weather.exposed`, as for fires and drying) keep their time.
  In snow they also go when it thaws, and pale as new snow falls on them (`bury_cm`).
- A print goes when its ground is dug away or built on.
- A player in shoes leaves the outline of the shoe instead of a bare foot (asked for by Kyle, 2026-12-23): moccasins, fur foot wraps and rough fibre foot wraps each have their own, and the crosshair names them ("Moccasin footprints in the snow, fresh, heading east").
- Fish leave none, nor does a dragged load.
- In deep snow prints lie at the bottom of the path pressed into it ([Trails in the snow](snow-trails.md)).

## How it works

- `Footprints.lay` is called from `Trails.step`, on the host.
- One print a column, the newest: `trails["prints"]`, column -> [walker, game hour, x, height, z, yaw, ground, snow depth].
  When more than one walker shares a print (a wild herd arrival from `Animals.add_wild`, or distinct live animal `actor_id`s stepping across the same column within `hunter_group_h` in a similar heading, tracked in non-saved `footprint_actors` meta), an optional 9th element (`Footprints.COUNT`) stores the count; older 8-element prints default to 1.
  `Footprints.trail_count` combines `print_count` with parallel same-way prints within `±hunter_group_m`, `±hunter_group_h`, 2.5 m vertically and `cos(Δyaw) >= 0.5`, bucketed into 1-block lanes perpendicular to the heading so one animal walking in a line counts as 1 and two side-by-side count as 2.
  `Footprints.reading(a, b, pid)` and `FootprintViews` (whose `viewer_pid` follows the player node, since a co-op client's id comes after the world is built) read the viewer's class by `pid` (`Classes.of(a.players[pid])`).
  `Footprints.fade` and `_rain_cell` use `max_life_h()` (`_longest_h() * hunter_life_mult`) so prints remain until no hunter can still read them.
  The log keeps insertion order. A fresh step replaces the previous print on its column. At the limit the earliest insertion goes first. Hourly cleanup stops at the first young entry. An older arrival print behind it can occupy a slot longer, but still fades from view on time.
- A wild animal or herd leaves one trail leading toward its spawn (Block, 3551). The host checks loaded, walkable ground behind the leader, stopping at water or a steep step. Fish, birds, births and released animals leave no approach trail.
  Each print uses snow depth and wetness at its own hour. A newer print, a full log or a time before the current summer snow reset prevents an old print. See [playtest values](../questions/q96200-old-tracks.md).
- `Footprints.clearness` works out how clear a print is when it is read or drawn; nothing ticks.
- Rain's wetness is worked out once per 64 m square and quarter hour, since a herd asks at every step.
- Heavy rain on a print (`Footprints.rain_hours`) is read back from the weather between the hour it was made and now, since the weather is worked out from the clock: nothing more is saved and co-op clients get the same answer as the host.
  Each 64 m square (and 16 m of height, for snow up high) keeps whether each hour gone by had heavy rain (`weather.names.heavy` or more, rain not snow), read once, at the square's middle; the hour going on now is read again each quarter hour.
  So held weather (F6) that was seen falling stays fallen once it is let go.
  Whether a print is covered is read when it is read, as drying is: a roof built over a rained-on print after the rain gives it its time back, and one taken off charges it for rain before.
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

Tests: `tests/smoke_footprints.gd`, `tests/smoke_old_tracks.gd`, `tests/smoke_hunter_tracks.gd`.
Open choices: questions 3550 to 3553 and [103900 to 103902](../questions/q103900-hunter-tracks.md).
