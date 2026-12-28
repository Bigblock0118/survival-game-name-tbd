# Taking over Kyle's draft 994: fog switch built, sea water walls checked

Block asked to take over Kyle's open draft (pull request 994, notes on sea water bugs from `playtest-2026-12-26d` plus a request).
Kyle's notes stay in `docs/report/2026-12-27-kyle-water-bug-notes.md` on that branch.

## Built

- The F6 fog switch Kyle asked for (`docs/design/fog-switch.md`, `tests/smoke_fog_switch.gd`).

## Checked, nothing found to fix

The long straight walls of raised water near z = -4096 (pictures 6 to 8) looked like a seam at a 512 m generation region edge.
Checks on current main, run as throwaway scripts (not committed):

- Terrain and water surface across z = -4096 and three other region edges, x = -3900 to -3380, on the three lowest seeds that have open sea there (6, 10 and 15): no jump along any seam out at sea.
  The few jumps found were single shore columns where the bank is steep, the same as anywhere along a shore.
- Shore distance from a chunk's own sea sheets against a single-point lookup, over 4,000 places on six seeds: the same except far from any shore (over 300 m), where the two lookups may list different sheets and give different numbers that nothing draws or reads.
- `FarSea` (the flat sheet past the drawn chunks) was not in `playtest-2026-12-26d`, so it can't be the cause there.
- 938 (storm surge no longer leaves straight strips) is in `playtest-2026-12-27`, which Kyle has not played.

So the walls are most likely the surge strips 938 fixed.
Next step: Kyle looks at the same places on `playtest-2026-12-27` or later, in calm weather and with `StormSurge.force(1.7)`.
If walls remain in calm weather, send positions and the seed so the place can be rebuilt here.
