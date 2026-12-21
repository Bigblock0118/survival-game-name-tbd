# Build report: the generator's placement caches given back (2026-12-21)

First step of question 1602 (memory given back as players explore; Block: "work on each of these"); plan in `docs/roadmap/memory-release.md`.

- Splitting the growth by cause found the biggest part was not in the audit: the world generator kept every column's trees (`_tree_cache`) and every plant clump's stands (`_clump_cache`, 3 million entries) for the whole session, 625 MB after walking 2 km.
- They are only needed while a region next to them is still to be made, so a finished region now drops the entries of the columns that every region able to read them has made (`GenPlacement.drop_settled`, region by region; a column's entries are read up to two columns away).
  The ones beside a region not made yet stay, so every region comes out exactly as before.
- Measured (headless, High, new game, walking 2 km east): 1,600 to 1,430 MB after boot, 2,887 to 2,387 MB after 2 km; the caches then hold 61 MB.
- Checks: `smoke_regions` now also checks that a world with every region made keeps no cached trees or clumps, and that a world part made keeps them only beside regions not made yet; its order checks (regions come out the same whatever order they are made in) still pass.
