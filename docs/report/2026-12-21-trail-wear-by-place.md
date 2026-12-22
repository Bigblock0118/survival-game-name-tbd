# Trail wear sent only near each player (question 1661)

Decided by Block, 2026-12-21, on a card: (b), split trail wear by place now, so a far player gets only nearby trail wear.
Branch `claude/project-thread-ns40fj`.

## What changed

- Trails already went to clients as changes (question 1604): the worn columns that changed since the last send.
  Now `NetInterest.take` splits that change for each client: worn columns within 448 m of its player (`NetInterest.NEAR_M`, as for entities and chunks) go now, the rest are kept for that player in 64 m squares.
- When the player comes near a kept column, it is sent as the host has it then: its wear now, or dropped if the wear faded away meanwhile.
  This covers the three parts of the trails state keyed by column: wear, sand tracks and what packed clay loosens back into (`NetInterest.TRAIL_PARTS`).
- The rest of the trails state (when fading last ran, which land has game trails laid) is small and still goes to everyone.
- Trails sent whole (the first send, and once more after a player joins) carry every column, so nothing stays kept after one.
- Holding back for one player never changes what the others get: players near every change still share one packed message.
- Single player is unchanged: none of this runs without a host.

## What a far player sees

- A trail's look is in the ground blocks, which were already held back by place with the chunks, so nothing a player can see is late.
- Wear numbers feed walking speed on trails (`Trails.ground_speed`, always near the player, so always current) and the trails drawn on a map: a client's map shows wear near where its player has been, as of when they were last near.

## Numbers

- Not measured again here: the throwaway probe from question 1604 wasn't kept.
  The question's estimate was about 0.5 KB/s of trail wear to a far player while the other walks into new land (game trails laid there); with this change that player gets none of it until they walk there, and then only the columns kept for them, once.

## Checks

- `tests/smoke_coop_sync.gd` (`_trail_interest_checks`): near wear goes and far wear, a far fade and far tracks are kept; the shared change stays whole for the others; a player by the far wear gets it at once; walking there brings the kept columns as the host has them then (faded ones dropped), after which the client's trails equal the host's; trails sent whole leave nothing kept.
- `_test_coop` (through the real ENet link): wear near the client reaches it whole once and then as changes, and wear 750 m away is kept back.
