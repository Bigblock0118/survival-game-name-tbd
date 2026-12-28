# Dams and trenches that work however they are built (2026-12-28)

Asked for by Block after the playtest of 2026-12-26 ("water doesnt seem to function for proper dam mechanics yet"); pull request 1162.
How it works now is in [docs/design/water-power-and-dams.md](../design/water-power-and-dams.md).

What failed on main, each found by building it in the test world, and now a check in `tests/smoke_dam_reliability.gd` (12 of them fail with main's code):

- A dam laid from bank to bank, or from the stream outward, never filled: water was looked at only when a block changed beside it, and the last block goes on the dry bank.
- Shutting a gap high in the wall did nothing, for the same reason.
- A wall one clod (half a block) thick held nothing back.
- A dip or a pit in the bank stopped the pond rising for good.
- A full pond spilled in up to 64 places, the furthest 101 blocks away, so a wheel at the dam got 1/64 of the stream (283 W in the test, now 3,016 W with 12 spots within 3 blocks).
- A trench off a pond didn't drain it when its far end was opened to lower ground.
- Water stopped at the first step down in a sloping trench.
- A few slabs of water stayed on the banks after a pond drained.

Also: draining a 4,000 column pond took 90 to 150 ms in one frame, and the look at its own drained water 1.7 s of the frames' water budget after it; now the work is spread and the worst frame is the look itself, about 50 ms on the cloud machine for a pond that size and under 25 ms for one of 900.

- No save version bump: the format and what the seed generates are unchanged. A save made before opens as it was, and its ponds are looked at when something changes near them.
- No new art.
- Not built: a current in dug channels (question 116203).
