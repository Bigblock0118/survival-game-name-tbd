# Co-op sending less (question 1604)

Asked for by Block, 2026-12-21 ("Work on each of these", of the efficiency audit's remaining items; `docs/report/2026-12-21-efficiency-audit.md`, item 7).
Block also answered question 1604 on a card the same day: (a), before full co-op, with trail deltas sooner; this branch builds it early.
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

## Step 2: changes go to the players near them

- Before: every client got every entity and chunk change wherever it happened (only animals' positions were held to 256 m).
- Now: `NetInterest.take` sends a client the entity and chunk changes within 448 m of its player (the longest view distance, 400 m, and the renderer's 32 m margin) and keeps the rest for it in 64 m squares: entities by id (sent as they are when the player comes near), chunks as last changed, animals checked wherever they have walked since.
  Removals, players, shared state and the clock go to everyone at once, and clients that get the same thing share one packed message, so players near each other see no difference.

## Step 3: players as changes

- A player went whole (about 490 bytes compressed) every time a meter or the inventory changed: 290 B/s per client while walking.
- Now they go whole once, then as changes (`players_d`, 72 bytes for one meter): 110 B/s.

## Step 4: starting to host

- `NetSync.start` hashed every entity (89 to 106 ms here, at 76,000 entities; it grows with the land walked) so its sweep could find changes made without a signal.
- Now the first player to join does it (`NetSync.baseline`, while they are being sent the world anyway), and nothing is swept while nobody has joined.

## Totals

Over a 75 s sprint of 512 m into new land (the walking player's land is all that changes):

| Who | Before (all steps) | After |
|---|---|---|
| A client beside the walker | about 5.3 KB/s, growing with the land walked | 2.5 KB/s |
| A client standing where the walk started | the same | 1.8 KB/s |
| A client 1.5 km away | the same | 0.8 KB/s |

- What a far client still gets is mostly trail wear from the other's new land and the players (question 1661).

## Checks

- `tests/smoke_coop_sync.gd`: shared state and players as changes, near changes sent and far ones kept, kept ones sent as they are when the player arrives, an animal that walked near, removals, a leaver, no hashing at host start.
- `_test_coop` (real ENet link): trails reach the client whole and then as changes; an entity added 568 m from the client is kept, then arrives when its player walks there.
  The sweep check now marks the tree nearest the client, since a far tree's change waits for the client to come near (a change on purpose).

## Still to do

- Questions 1660 to 1662: hold back by each player's own view distance, send only nearby trail wear, send entities and chunks as changes.
