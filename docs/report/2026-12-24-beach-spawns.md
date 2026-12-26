# Land animals keep off beaches and tidal flats (2026-12-24)

Kyle reported (2026-12-24) that "normal animals are spawning on the beaches" and that they "are runing under water".

- Land animals don't spawn on the generator's sand beaches any more (`Animals.on_beach` in `habitat_spot`). Shore animals such as ducks, geese and beavers still do. Animals may still wander down to the sand.
- Land animals count the sea's blocks as water whatever the tide (`Animals._wet_for_land` in `land_spot` and `_reach_spot`).
  - Before, at low water the flats the tide had left were dry ground to them. They walked out onto the flats, and the rising tide then covered them.
  - Sea creatures still go by the tide (`Animals._water_at`, `Sea.water_left`).
- Checks in `smoke_sea_life`. No save change.
