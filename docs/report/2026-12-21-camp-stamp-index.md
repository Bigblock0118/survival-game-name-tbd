# Camp lean-tos: stamping looks up only nearby camps (2026-12-21)

From Block's High F10 settings run (2026-12-20, thread "Reduce in-game lag"): 17.8 FPS, with 77 ms a frame in "chunk meshes".
Branch `claude/camp-stamp-index`.

- Cause: each chunk column the world fills runs `Camps.stamp` for that column, which looked through every camp site (hundreds once a few regions are known) and worked out each one's lean-to blocks, only to skip nearly all of them.
  On High (300 m view, about 2,000 chunk meshes) that held frames for 0.1 to 0.65 s while the far land filled in.
- Fix: `Camps._sites_near` keeps an index of lean-to sites by the chunk columns they reach into (world meta `camp_site_cols`, never saved), grown as regions add sites, so a column finds its few camps at once.
  The order and result of stamping are unchanged.
- Measured with the headless walk probe on High (4-core cloud CPU): standing at the start 82 to 36 ms a frame, and 81 to 13 ms once the first region is in; the worst frames (0.5 to 0.65 s) are gone.

Tests: `tests/smoke_camps.gd` checks that every lean-to block's and bed's column finds its camp, and that a column no camp reaches finds none.
Smoke passed in 4 shards (one timing check, the heavily dug remesh, passed when re-run alone: it ran beside the boot test); boot test 0 failed.
