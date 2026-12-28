# Co-op: a long frame no longer drops the joined player (2026-12-28)

Block and Kyle played co-op on test build 6 (commit 5522bd479, save version 102).
Block reported "coop desync and joined player crashed": Kyle saw Block standing still, Block couldn't see Kyle, then Kyle was put out of the game.

## What happened

Kyle's log shows no crash: no script error, no engine crash and no driver reset.
Kyle pressed the F6 jump to the nearest sea shore from 273, 133, 1066, which lands at 1972, 91, 3842 (reproduced in the cloud from the same spot on build 6: the jump lands on exactly that place).
A jump makes the land there in one frame behind its loading screen, and on Kyle's PC that frame took 63.8 s.
The host waits `NetSession.LINK_WAIT_MS` (60 s) for a silent link, so it dropped Kyle and played on without him.
The host's ENet sends nothing when it gives up on a peer, so Kyle's game was never told: it played on alone, with Block's last position frozen, until its own side timed out 90 s later.

## The fix

- `NetSession.long_step_ahead()`: before a long frame of its own while playing, a game tells the other side (`_c_busy` from a client, `_h_busy` from the host to every client) and flushes it out before the frame stops; both sides then wait `JOIN_WAIT_MS` (300 s), as for a join, and go back to `LINK_WAIT_MS` after `SETTLE_MS` of play (`_settle`).
- `main._ready_regions` calls it before any land is made at once while online (an F6 jump, a save loaded, a longer view chosen while playing), and `main._debug_action` before every F6 jump's search for its place (`to_*`).
- A host told by a client tells every client too (`_host_busy`), since it may be next, and a long frame on the host starts a waiting link's settling again.
- These cases and the hook in `_ready_regions` are from Kyle's pull request 1029, which fixed the same drop; Block chose this pull request to go in (2026-12-28), with Kyle's cases carried over.
- A client counts its settling time only while it hears the host, so a host that is itself in a long frame is not given up on half way through it.
- `NetSession.PROTOCOL` is 9 (new messages), so a copy of the game without the fix is refused with a clear message instead of joining.
- No save version change: the save format and generation are untouched, and the same change applies cleanly on test build 6.

## Tested

- `tests/smoke_coop_long_step.gd`, run from the smoke test's co-op step on a real loopback link: with the host's patience cut to 1.5 s, a client that says so first and then stops for 3.5 s keeps its link; the host and the client go back to their usual patience after `SETTLE_MS`; a host's notice reaches its client; a client doesn't settle while the host is silent; land made at once tells the other side first; a long frame on the host starts a waiting link's settling again.
- A host on Block's World 18 save and a second copy joining (both build 6, two processes in the cloud): joining, travelling together 4 km and the F6 sea jump from Kyle's spot all kept the link (the jump took 29 s there, under 60 s, so the drop itself showed only with the shorter limit in the smoke check).

## Seen, not fixed here

- The joined game still freezes while making land: 49 to 53 s on joining, 4 to 10 s at times while walking into new land, and the jump itself (29 s here, 63.8 s on Kyle's PC); the host had frames of 8 to 9 s while making land round a client that had jumped.
