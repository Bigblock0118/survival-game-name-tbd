# Lake outflows and co-op dam sync (2026-12-18)

Branch `claude/worldgen-outflows`, asked for by Block (2026-12-18: start on the world generation leftovers).

- Lakes spill into the next valley: a lake drains into the lowest side neighbour basin by a seeded potential, over the lowest saddle, through a wide river channel that falls a block per lake, since lakes step down along each chain (Block, Q641) (`Basins.drains_to`, `Basins.outflow_path`). About a third of lakes stay closed; the start basin is unchanged.
- Waterfalls (asked for by Block): about one basin river in four drops 3 to 6 blocks at a natural ledge, with white water, a waterwheel head and a roar heard from about 110 m (`Basins._levels` "falls", `VoxelWorld.falls` / `fall_spots`, `Ambience` "falls").
- Co-op: dam pools and their spills (player dams and beaver ponds) are mirrored on clients through the shared state (`NetSync` "dams", `Dams.mirror`).
- Save VERSION 35 (lake levels outside the start basin change: closed lakes 16, up to 20 up a chain).
- Tests: `tests/smoke_basins.gd` (outflows), `tests/smoke_dams.gd` (co-op mirror).
- Questions 640 to 642 answered by Block (keep closed lakes, keep the step-down, keep the start lake closed); 643 and 644 open (`docs/questions/q640-lake-outflows.md`).
