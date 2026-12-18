# Lake outflows and co-op dam sync (2026-12-18)

Branch `claude/worldgen-outflows`, asked for by Block (2026-12-18: start on the world generation leftovers).

- Lakes spill into the next valley: a lake drains into the lowest side neighbour basin by a seeded potential, over the lowest saddle, through a wide river channel that falls a block per lake, since lakes step down along each chain (Q641 option (b), to confirm with Block) (`Basins.drains_to`, `Basins.outflow_path`). About a third of lakes stay closed; the start basin is unchanged.
- Co-op: dam pools and their spills (player dams and beaver ponds) are mirrored on clients through the shared state (`NetSync` "dams", `Dams.mirror`).
- Save VERSION 35 (lake levels outside the start basin change: closed lakes 16, up to 20 up a chain).
- Tests: `tests/smoke_basins.gd` (outflows), `tests/smoke_dams.gd` (co-op mirror).
- Open questions 640 to 642 (`docs/questions/q640-lake-outflows.md`).
