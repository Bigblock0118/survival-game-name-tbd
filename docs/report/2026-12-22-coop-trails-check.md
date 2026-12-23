# The co-op host's trails check, from changed columns only (2026-12-22)

Built from Block's answer to question 2091 (2026-12-22, on a card: "Send only changed trail columns"), after his F10 run as a co-op host showed a frame of about 55 ms every 4 seconds (`docs/report/2026-12-22-coop-host-f10-review.md`).

## What changed

- Every 4 s the host checked the shared trails state for co-op by copying the whole of it (`Trails.to_save`, every worn column), hashing the copy, and when it had changed, comparing it key by key with the last copy sent (`StateDelta.diff`) and copying it again.
  That ran whether or not anyone was connected, and it grew with every column of game trail laid and every column walked.
- Now `Trails` notes each column of "wear", "tracks", "was" and "seeded_cells" it sets or drops (`Trails.put`, `Trails.drop`, `Trails.note`) in a log kept in the trails state while hosting ("_net", started by `NetSync.start`, dropped by `NetSync.stop`, never saved).
- The host's check (`NetSync._trails_check`) takes that log and sends just those columns, as the host has them then, with "fade_h" and "seeded" when they changed.
  The change has the same `StateDelta` form as before, so clients (`NetSync.mirror_state`) and holding far columns back by place (`NetInterest`, question 1661) work as they did; `NetSession.PROTOCOL` is unchanged.
- The state still goes whole when no client has a copy to change (just after hosting starts, once after a player joins) and after a load replaced it (its log is gone with the old state).
- Nothing changes for a solo game: with no log, noting a column is one dictionary lookup.
- Code that changes those parts of the trails state must go through `Trails.put` and `Trails.drop` (or call `Trails.note`), or clients miss the change; `docs/design/coop.md` and `docs/design/plants-and-trails.md` say so.

## Measured

Headless on this container (a 2.1 GHz Xeon, about half the speed of Block's PC per thread), the real game booted on High, a 60 s sprint into new land, then the trails check timed on the world as it stood:

| | Before | After |
|---|---|---|
| Trails check, nothing changed | 8.6 ms (at 3,887 worn columns) | 0.01 to 0.08 ms |
| Trails check, one column changed | 19.0 ms (6.9 copying, 1.4 hashing, 6.6 comparing, 4.1 copying again) | 0.02 to 0.14 ms |
| The one whole send (hosting starts, a player joins) | | 1.7 ms at 2,150 columns |

Before, both grew with the worn columns; after, the cost follows the columns that changed.
The smoke check with 20,000 columns and one changed: 92 µs a check, against 5,086 µs for one whole copy.

## Checks

New in `tests/smoke_coop_sync.gd` (`_trails_notes_checks`): the notes are never saved or sent; with nothing changed the check sends nothing; one changed column among 20,000 sends just it, at a fraction of one whole copy's cost; columns that faded away through `Trails.fade` and the fade's hour go as a change and the client's trails match the host's; trails replaced by a load go whole once and then as changes; stopping hosting stops the notes.
The existing co-op trails checks (`_state_checks`, `_test_coop`) now wear their test columns through `Trails.put` and `Trails.drop`, as the game does.

## Not done

- Block's own world wasn't rerun; the next F10 run as a host on it would show whether the 4 s hitch is gone (F10 naming co-op's parts, question 2090, is the next pull request).
