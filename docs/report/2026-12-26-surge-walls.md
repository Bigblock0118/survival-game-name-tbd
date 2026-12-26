# Straight strips of bare bed out at sea in a storm (2026-12-26)

Kyle, on the test copy: "broken water", with dead straight sand strips and a square corner in open sea at night.

- **Cause.** A storm surge (`StormSurge`, pull request 790, in the Ocean pack) raises the sea by whole blocks of water in a square 72 m each way round the player.
  Out at sea the raised water stopped in a straight wall 1 or 2 m high, and the water shader draws no side faces on the sea while the tide is below high water, so you looked through the wall at the sand.
  A player who moves on leaves pieces of older squares behind for a while, which made the extra parallel strips.
  It isn't on main: main has no storm surges.
- **Fix.** The surge's surface no longer follows its blocks.
  It is drawn and swum at the surge's own smooth height, whole within 24 m of the player and sloping down to the tide's level at 64 m (`docs/design/storm-surge.md`, "Its surface").
  On the shore the flood now stands at the real level too, instead of the nearest whole metre.
- **Changed on purpose.** The sea's cells no longer taper in steps with distance from the shore; the player's own distance fades the surge instead.
- **Tests.** `tests/smoke_storm_surge.gd`: the raised sea has no step along three lines out from the shore, the mesher marks all of the surge's water, and a pool on the beach in quiet weather keeps its own top.
- No save change and no generation change.
