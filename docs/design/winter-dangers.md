# Winter dangers: blizzards, frostbite, hungry wolves and thin ice

First draft, asked for by Kyle (2026-12-28); the plan is in [docs/roadmap/winter-dangers.md](../roadmap/winter-dangers.md).
None of the four needs a new save version: what they keep is optional.
A fixed climate (tests) has none of them.

## Blizzards (`Blizzards`, data/climate.json "blizzard")

- A blizzard is snow of at least `min_precip` in a wind of at least `min_wind`; `Blizzards.strength` (0-1) reads it off a `Weather.report`, so it comes from the clock and the seed and every co-op player has the same one.
- Measured over several winters: 2 to 5 a winter near the start, by the place (hills and shower bands), about 4 at 12 degrees north, 1 in the driest far north, each about half a day long.
- The whiteout: `WorldLighting.follow_blizzard` looks it up twice a second and eases the haze toward `view_m` of sight, over any sea fog; under a roof it is `indoor_share` of that.
- The haze is light on purpose: blowing snow hides the land, not a flat white wash (Kyle, 2026-12-28, after the first test: "less white wash and more snow blowing to block your view").
- `BlizzardSnow` (`scripts/world/blizzard_snow.gd`, owned by `WeatherView`) draws it: `flakes` streaking flat along the wind and `billows`, wide ragged sheets of snow (`snow_billow.gdshader`), both stopped by roofs; the Low preset draws 45% of them, and nothing is drawn outside a blizzard.
- The cloud deck fades into the haze (`WeatherView.set_veil`), so pale land never stands under a dark, clear sky.
- `Weather.wind_chill_for` adds up to `extra_chill_c`, which shelter keeps out as it does other wind; `walk_mult` (in `GameAuthority.speed_factor`) slows walking in the open.
- `Footprints.drift_hours` counts the hours of drifting over a print, kept per square like heavy rain; `drift_cm_per_h` buries it.
- `Blizzards.warn` (each game minute, `PlayerSurvival.step_all`) tells a player once that one is coming, `warn_ahead_h` ahead, then that it is on them and that it is over; looking up at the sky (I) says so too.
- F6, Weather, has a "Blizzard" button.

## Frostbite (`Frostbite`, data/survival.json "frostbite")

- Vitals `frost_hands` and `frost_feet` (numbness 0-100) and `bitten_hands` and `bitten_feet` (game hours of injury left), there only while above 0.
- `rate` uses the air as it feels (wind, fire and shelter counted); each degree of `Clothing.warmth` on the gloves or shoes moves the limit `c_per_warmth` lower, and being wet speeds it.
- Bare-handed at -10 °C: numb in about an hour and a half, frostbitten in about three hours; fur mitts and stuffed foot wraps keep it out to about -10 °C.
- `effect` joins `Survival._effects` (speed, sprint, craft) and `work_mult` lengthens swings in `GameAuthority.swing_seconds` and the host's rate check.
- The bite costs `bite_health`, never below `least_health`; the injury heals `warm_heal_mult` times as fast from `warm_c`.

## Hungry winter wolves (`Animals.at_season`, the wolf's "winter" block in data/animals.json)

- `at_season(species, key, hours)` gives the winter block's number in winter and the species' own else; any species can have one.
- Winter wolves are out 17:00 to 08:00, on 75% of nights, in packs of 3 to 5; lone wolves on the first nights stay as they were.
- `Raiders.hungry_mult` doubles their raids, and they always go for meat left lying when they have no prey.
- `Predators.kept_weight` lets them hunt kept animals, but not dogs, nor near a dog on duty or a lit fire (`kept_fire_m`); pen hurdles stop them as they stop other animals, and the owner is told of a kill.

## Thin ice (`ThinIce`, data/climate.json winter "thin")

- `Ice.holds` bears a person from `hold_cm` (2 cm); under `walk_cm` (5 cm) it cracks when you move, from there to `run_cm` (8 cm) when you run, thicker is safe.
- `ThinIce.step` (host, every frame) builds the strain while you move on ice too thin for it and eases it when you stop; the creak and a message come first, the break `crack_s` seconds later.
- Running counts before what slows you (deep snow, a load), so a sprint through snow still cracks it.
- Holes are `GameAuthority.ice_holes` (column to game hour), saved, sent to co-op clients every 200 ms (`NetSync` "ice") and read by `Ice.thick_cm` through `VoxelWorld.ice_holes`; they freeze over again in `refreeze_h`.
- Ice that forms round a swimmer breaks, so nobody is held fast.
- The water shader draws the holes open (up to 48 near the camera), and ice looks white and solid only from `run_cm`, so clear dark ice is thin; the target box reads its thickness.
- Creak and break sounds reuse the ice footstep, lower and louder, through `Footsteps` (the player's `ice_sound` count).
- Animals and boats don't break ice.
