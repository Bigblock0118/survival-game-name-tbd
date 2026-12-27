# Co-op (moved to the end of the plan; decided by Block)

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

## Status

- **Co-op** (moved from the status table in `ROADMAP.md`, 2026-12-18): Full co-op (dedicated server, 2–8 players, streaming): planned

## Plan

Comes last, after the metal ages (the M8 copper bridge, then bronze and iron), which are developed first, and after kinetics and industry (decided by Block; it was M7, right after the M6 Stone Age playtest, also decided by Block).
It still needs all core systems tested and the game working solo.
Until then, every system stays co-op ready (the Architecture rules in `CLAUDE.md`), so adding co-op later needs no rewrite.

- 2–8 players. A listen server first (a minimal one for 2–4 players is built for the M6 playtest, see M6), then a dedicated headless server.
- Chunk sync. Every edit goes through the authority, which is already in place.
- Autosave every 5 minutes.
- Any player can continue any workpiece.
- Steam joining: once the studio's Steamworks account exists, the GodotSteam plugin adds inviting a friend from the Steam overlay as a second way to join beside the address, behind one helper so the game still runs without Steam (decided by Block, 2026-12-27, question 81801 (a)); not built yet.
