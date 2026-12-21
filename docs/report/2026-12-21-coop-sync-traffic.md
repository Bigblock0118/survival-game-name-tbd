# Co-op sending less (question 1604)

Asked for by Block, 2026-12-21 ("Work on each of these", of the efficiency audit's remaining items; `docs/report/2026-12-21-efficiency-audit.md`, item 7).
Branch `claude/project-thread-kng773`.

## How it was measured

- A throwaway probe (not committed) booted the real game headless on High, started a host's `NetSync` beside it, walked the player 270 m east-north-east at sprint speed (40 s), and packed every `collect()` the way `NetSession` sends it (zstd), summing the bytes by part.
- 4-core cloud machine, no graphics card; bytes don't depend on the machine.

## Step 1: shared state as changes

- Before: the trails state went whole every time it changed, checked every 4 s; while walking that was 2.6 KB/s, and one send was 20 KB after 270 m, growing with the land walked.
  Tall grass and dams went whole the same way (0.2 and 0.3 KB/s while walking, since new land brings new beaver ponds).
- Now: `StateDelta.diff` compares the new saved form with a copy of what was last sent and sends only the keys that changed (`state_d`); a client patches its copy and reads it as before.
  A key is sent whole the first time, and again to everyone after a player joins (the newcomer has it only from the snapshot).
- Measured over the same walk: shared state 3,096 B/s before, 707 B/s after; trails 2,618 B/s before, 563 B/s after; a trails send is now the blocks that changed (about 1.8 KB a send while seeding game trails in new land, 90 bytes for two worn blocks), not the whole 20 KB.
- Single player is unchanged: none of this runs without a host.
- Checks: `tests/smoke_coop_sync.gd` (diff and patch, trails and grass sent as changes and matching the host's, whole again after a join, a change before the whole is ignored) and a trails check through the real ENet link in `_test_coop`.

## Still to do

- Entity and chunk changes sent only to players near them, the rest kept until a player comes near (`NetSync` today sends every change to every client; while one player walks alone, chunks are 1.7 KB/s and entities 0.3 KB/s, all of it near the walker).
- Hosting starts by hashing every entity (89 ms at 76,000 entities here).
