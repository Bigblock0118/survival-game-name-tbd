# Others' things in co-op (question 530) and balanced test shards

Asked for by Block on 2026-12-18, branch `claude/project-thread-170jz1`.

## Others' things (Q530)

Block's answer: everything stays shared like one camp, and the owner is told.
Taking apart someone else's piece gives every part to whoever takes it apart ("if Kyle starts a pot and I remove pieces they should go into my inventory").

- New helper `Ownership` (`scripts/gameplay/ownership.gd`): `owner_of`, `name_of`, `tell`, `tell_owner`, `deliver`.
- Workpieces: taking apart, or a weave or coil unpicking itself, now gives the piece and every part to whoever does it (the first draft from PR 221 gave each part back to whoever put it in).
  The one who laid it and anyone who put a part in are told; finishing, picking up or ruining someone's piece tells them too.
- Traps and placed storage now record who set them (`by`).
  Emptying or taking up someone's trap, taking from or picking up their storage (`Storage.peek_take` before the move), and killing their kept animal tell the owner by name.
  Putting things into someone's storage tells nobody.
- A player who is away gets the messages as `news` in their saved player dict (at most 20), handed over by `GameAuthority.tick` once they are back.
- Things from older saves record no owner, and nobody is told about them.
  No save version change: the new keys are optional.
- Field guide "Co-op" page has a new "Others' things" paragraph.

## Balanced test shards

The four CI shards had drifted far apart (step time about 82, 53, 166 and 144 s on CI).
`SHARD_STARTS` is now `test_mover`, `smoke_water_power`, `smoke_m5_mullein`; run locally side by side the shards took 154, 155, 112 and 128 s of step time (before: 104, 68, 263 and 209 s on the same machine).
No check was added, removed or changed for this.

## Tested

- All four shards with the new split: 1,416 + 191 + 629 + 1,122 passed; the 2 that failed were in the new co-op checks (they assumed the host had no name, but an earlier step in the same shard names it) and pass after the fix (`--only=test_coop,smoke_coop_workpieces`: 97 passed, 0 failed).
- `tests/smoke_coop_workpieces.gd` now has 20 checks: two players on one piece, a leaver told on rejoin, an old piece, a snare, a basket and a kept goat.
- Boot test: "BOOT TEST DONE".
