# Kelp tops kept under the water (2026-12-28)

Kyle (test copy 18, from above): one kelp drawn as a brown mat on top of the sea while the others showed dark below; "make it be like the other ones under the water barely".

- Cause: a tall kelp lays its top along the surface (`SeaweedDroop`), only 0.08 m under it (`Sea.PLANT_UNDER_M`). The views redraw seaweed only each 0.1 m the tide moves, and the swell's troughs dip the surface, so on a falling tide that top stood just above the drawn water. Shorter plants never reach the surface, so only the tallest showed.
- Fix: `PLANT_UNDER_M` 0.25 (its rising band `PLANT_FLOAT_M` 0.45 to 0.6 to match). Data and drawing unchanged otherwise; no save change.
- Checks: `smoke_sea_life` with a new check that a top keeps a hand and more under the surface.

Kyle, same copy: "plants are goin g under the sand when the tides go out iw ant them to lay jus ton top of the sand".

- Cause: the canopy fix of 2026-12-25 (`SeaweedDroop.LIFT` -0.03) made a laid frond sink a little as it went out; out of the water the surface is the bed, so the whole plant went into the sand.
- Fix: a laid frond never goes lower than `SeaweedDroop.ON_BED` (3 cm) over its foot, so dry seaweed lies on top of the sand. Every sea plant with `low_tide_lies` shares this code.
- Not done: on a sloping bed a lying plant is still laid level from its foot (the sea flats are mostly level).
- Picture: `/mnt/project-files/sea-life/13_eelgrass_low_tide_before_after.png` (left before, under the sand; right after).
