# Curing pass skips what can't change (2026-12-21)

The third of the efficiency audit's quick fixes (Block chose them, question 1600; audit report `docs/report/2026-12-21-efficiency-audit.md`).
Branch `claude/curing-skips-idle`.

- Every 5 s the curing pass stepped every entity within 192 m of a player: about 5,000 near the spawn, and in the audit's measurement none of them changed.
  About 1,000 were generated sticks and stones, each running ember, pottery, raider, husbandry, curing, spoilage and leak checks (about 16 µs each), and about 1,300 were standing trees, which have no step at all.
- Now `Gathering.cure_cell` passes over standing trees, and `Gathering.item_may_change` lets an item through only if something in the pass can change it: a curing rule for its material and condition, an ember, greenware, food, a live animal, a leaking container, or anything holding contents.
  The answer is kept per item, material and condition in the authority's meta, so a deadwood stick and a green one get different answers, and a stick that seasons asks again under its new condition.
- Measured near the spawn (4-core cloud CPU, headless, High, three passes each): a whole pass 38 to 45 ms before, 21 to 25 ms after; the worst cell 1.6 to 3.7 ms before, about 1 ms after.
  The items alone: 722 near the test site, 11.7 ms before, 3.4 ms after (719 of them skipped).
- Same outcome: the check list is the old item step's own conditions.
- Checks: `tests/smoke_curing_skips.gd` (deadwood sticks and stones skipped; green sticks, food, leaking containers and anything holding contents still stepped; every skipped item near the player run through a day of the old step's checks comes out unchanged).
- Step 2 of this item in the audit (each entity saying when it next needs a step) is not built; it is for before farming at scale and the metal processes.
