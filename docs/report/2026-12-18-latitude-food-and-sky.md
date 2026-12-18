# Food keeping and the sky follow latitude (2026-12-18)

Asked for by Block (the coordinator's list of next steps, 2026-12-18); branch `claude/project-thread-ngbd3h`, thread "Make food storage use latitude".
A next step from seasons and weather: spoilage, racks, storage and cellars read the start band's air, and the sky kept the lighting data's latitude.

What the player sees:

- Food keeps longer in the cool north and spoils faster in the warm south: carried food at the carrier's latitude, and food on the ground, waiting on a fire or in a pot, on a drying rack, in placed storage, in a cellar or as a carcass at its own.
- A cellar dug far north is colder (its deep ground is `Climate.ground_c(hours, lat)`), and Tab's Surroundings shows the cellar's temperature for where it is.
- Food set out in the open and on racks gets sun between that latitude's sunrise and sunset, under the cloud there (`Spoilage.daylight(hours, where)`, `Spoilage.sky_place`, cheap: no ground lookups).
- Tab's Surroundings gives the sunrise and sunset for where you stand.
- The sun's path in the sky follows how far north you are (`Calendar.sky_latitude_deg`, `WorldLighting.latitude`, `SkyLight.state(..., lat_deg)`), chosen so the sun seen rises and sets when the calendar says it does; the start band's sky moves from 45 to about 51 degrees (question 620).

No save change: latitude comes from the position.
A fixed climate (the smoke test) keeps latitude 0, so the other checks are unchanged.

Tests: `tests/smoke_latitude_food.gd` (step `smoke_latitude_food`): meat waiting 24 h in summer at the start, 20 degrees north and 10 south; a basket set down north against the start; cellar ground north and south; a winter hour light at the start and dark up north for rack sun; the sky's sunrise against the calendar's at three latitudes (within 1 degree); the noon sun lower north.

Left: `GameClock.daylight` (gameplay daylight for the HUD and animals) still uses the start band's day length; questions 620 and 621.
