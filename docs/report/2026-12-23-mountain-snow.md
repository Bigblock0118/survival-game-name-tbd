# Snow on the mountain tops: colder up high (2026-12-23)

Step 3 of the 320-block world (`docs/roadmap/world-height-and-mountains.md`), built to Block's answer to question 3225: colder with height for everything.

## What was built

- `Climate.cool_c(y)`: the air is 0.075 °C colder for each metre above 50 m, capped at 14 °C, so about 12 °C at a 210 m peak (`data/climate.json` "temperature": `cool_from_m`, `c_per_m_up`, `cool_max_c`).
  `Climate.cool_at(world, pos)` reads it at a position; `air_c`, `day_mean_c`, `ground_c` and `seasonal_mean_c` take it as `cool`.
- Every reader of the air temperature passes it: a player's air and felt warmth, shelters evening out the air, caves and cellars, food spoiling (carried, on the ground, in pots, on racks, in storage, carcasses), milk souring, frost killing crops, sap runs, compost, and the weather's rain or snow (`Weather.place` carries "cool").
- Snow and ice series hold eight height levels, 2 °C apart, worked out in the same pass: 100 days of a latitude's series take 86 ms against 81 ms for one level on the 4-core test machine.
  `Snow.value`, `depth_cm` and `Ice.still_cm` take `cool`; `Snow.lying_cm`, `Ice.ground_frozen` and `Ice.thick_cm` read it by height.
- `SnowView` hands the shaders every level (`snow_levels`, `ice_levels`) and the cooling numbers; the block and water shaders pick a face's level by its height.
  Beyond the cover map round the camera every top face counts as open, so far mountain tops show their snow (before, snow was drawn only inside the cover map, about 40 m round the camera).
- On the test seed at the start's latitude, the peaks have snow on about 78 days of a 112-day year, a 130 m slope about 52, the lowland about 10.
- Field guide: a "Cold up high" paragraph on the "Mountains" page, and a line about climbing on the temperature page.
- Smoke step `smoke_mountain_snow`: the cooling, the air, day mean and ground, the snow levels against the depth, days of snow by height, a spot at 210 m against the valley floor, a climber's air, rain turning to snow up high, ice by height, and the shader parameters.

## Not changed

- No save or generation change: `SaveSystem.VERSION` stays main's (52) and the generation fingerprint is the same.
- The sea (question 2455) keeps one value an hour for its ice and water: it lies at sea level, with no cooling for height.
- Tests run in a fixed climate, where the cooling is 0.
