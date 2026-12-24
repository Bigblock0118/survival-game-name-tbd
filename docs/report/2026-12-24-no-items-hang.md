# The game hung with no ground item near any player (2026-12-24)

Found by Kyle's overnight bug hunt on main `b7704cca`, and proven by another of Kyle's threads to be the freeze he had on a beach.

- With no ground item within the active area (64 m cells within 192 m of any player), `FloatingItems._scan` went round its empty cells for ever: empty cells count for nothing against its quota, and the clock was only checked after an item.
  The game never came back.
  It happens about 350 m out to sea (flying, swimming or in a canoe) and on a wide bare shore.
  The loop came in with the spike pass (pull request 572), which made the look go cell by cell.
- The look now opens at most one round of cells a call and checks the clock between cells as well.
  A few items left over from the place before, counted first, no longer get it past that.
- Pull request 643 (sea waves) carries a narrower guard for the same loop, which misses the leftover-items case; this fix takes its place there when main is merged in.
- No design change, no save version change.

## Tests

- `tests/smoke_spike_pass.gd` gains `_floating_no_items`: the look ends with no item in the active area, and with three leftover ids followed by an area with none.
  Without the fix neither check comes back (the step hangs).
- Played headless on seed 12345: from the nearest sea shore out 900 m over open water, the game hung at about 350 m before the fix and runs on with it.
