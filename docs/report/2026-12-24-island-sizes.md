# A mix of larger and smaller islands (2026-12-24)

Asked for by Block (2026-12-24, question 3511: "we need more larger and smaller islands"; picked "Mix of larger and smaller" on a card).
First draft on branch `claude/project-thread-zfockj`, stacked on Kyle's islands (pull request 627); design in `docs/design/sea.md`, questions 4210 and 4211 in `docs/questions/q4210-island-sizes.md`.

- `Basins.islands_of` now picks sizes in three bands, largest first: a large island 300 to 400 m across in about half the sea basins, none to two medium ones 100 to 280 m across, none to four small ones 60 to 100 m across.
- Each is placed where it keeps `ISLE_GAP` (40 m) from every other island's shore and 120 m from the mainland's, trying four places before it is left out.
- Over eight seeds (377 sea basins): islands in 98% of sea basins (81% before), 3.0 a basin (1.4 before); 354 under 80 m across (none before) and 139 over 320 m across (67 before).
- Shoals and their islets (10 to 28 m round) are unchanged; the smallest island is now 30 m round, so the islets stay smaller than any island.
- Save version 94 (main's next once pull request 910 took 93, 2026-12-26); the generation golden file's version line is written again.
- `smoke_islands` checks the mix of sizes and that no two islands of a basin crowd each other.
- Preview: a top-down map before and after, shown to Block (`previews/islands/island_sizes_v1.png` in the project files).

Seabird nests (2026-12-27): with the larger islands, ground below the sea's level along an island's shore is under the sea in the world even where the generator's column holds no water, and one gull nest lay in the water (smoke_seabirds, CI shard 2). A seabird nest now needs its ground at or above the sea's level (`GenPlacement._place_sea`); the first map's fingerprint is unchanged.
