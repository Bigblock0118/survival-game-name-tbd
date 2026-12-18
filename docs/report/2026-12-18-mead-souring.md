# Mead souring (2026-12-18)

Asked for by Block (picked from the coordinator's next-work list), to finish his answer to question 445: a lid seals a jar like pitch and keeps mead from souring.
Branch `claude/project-thread-yr8xip`.

What the player sees:

- Mead that has finished fermenting, left in an open-mouthed container (a bark container, tub, bucket, pot, trough, or a water jar without its lid), sours into vinegar after about 10 game days.
- Birch wine sours the same way after about 4 game days.
- A clay pot lid pressed onto a water jar, or a waterskin or bladder flask (tied shut), keeps both for good (Block chose this on a card, question 610).
- Pitch on the seams stops leaks but doesn't keep the air out.
- A container's line warns "(open to the air: it will sour)", then "(open: turning sour)" past half way; a message says when a carried drink has soured.
- Vinegar can still be sipped (sharp and sour, a little food energy).
- The field guide's mead, birch wine and pottery lid paragraphs say so.

How it works:

- New helper `Souring` (`scripts/gameplay/souring.gd`), called once per curing pass (`GameAuthority._cure_pass`) with the hours since the last pass, over carried stacks, set-down vessels and placed storage.
- Liquids that sour carry `sour_h` and `sours_into` in `data/survival.json` hydration "liquids" (checked by `GameData`); new liquid `vinegar`.
- The stack keeps its hours in the open as `air_h`, poured along by litres; mead counts only from when it finished fermenting.
- Items with `stoppered: true` (waterskin, bladder flask) count as closed, as does any stack with a `lid`.
- No save version bump (only optional new keys); no new `request_*`; no new items, so no new art.

Tested: new step `smoke_souring` (`tests/smoke_souring.gd`).

Block kept the timings for now, to adjust after playtesting (question 613).

Left: open questions 611 (sipping from a lidded jar) and 612 (what vinegar is for).
