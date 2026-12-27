# Sea water bugs seen by Kyle on playtest-2026-12-26d (notes for Block's side)

Notes only: nothing was built or changed.
Kyle played the `playtest-2026-12-26d` build on 2026-12-26 (Radeon RX 5600 XT, Quality High, flying) and sent eleven screenshots.
He asked for a write-up for Block's side instead of a fix.
The cause was not tracked down, so everything under "Likely cause" is a lead, not a finding.

## What Kyle saw

Positions are from F3, as x, height, z.
The tide was 0.28 to 0.35 m below high water in every picture, rising in some and falling in others.

1. A flat teal sheet of sea with a hard straight edge lying over sand and gravel that shows through it, while the sea farther out sits lower (no position).
2. A block of water about one block tall standing up out of the beach edge beside the sea (no position).
3. A longer strip of the same raised water blocks along the shore edge (no position).
4. A pale wedge-shaped spot on the dark sea surface ("weird water texture white spot"): about -3052.5, 18.8, -3935.8, tide 0.30 m below high water and rising.
5. A raised slab of water floating above the beach, with a dark triangle on its top and sand visible under it: -3311.7, 18.4, -4065.2, tide 0.29 m below.
6. A long straight sea surface sitting above a strip of sand, with a dark gap where the water ends, out from the shore: -3337.0, 19.8, -4109.0, tide 0.29 m below and rising.
7. From above, a very long, dead straight double wall of raised water running across the sea: -3628.9, 37.3, -4104.9, tide 0.28 m below and falling, air -9 °C.
8. From higher up, two long, parallel, straight raised walls of water far out at sea on the same bearing as 7: -3653.2, 60.4, -4107.7, tide 0.29 m below and falling.
9. "Broken river": a long, straight, raised ridge of water and blocks running out to sea where a river meets it: -4876.1, 33.7, -4054.6, tide 0.35 m below and falling.

## Likely cause (leads only)

- **Pull request 938 may cover part of it, and the build Kyle played does not have it.**
  938 (storm surge: no more straight strips of bare bed out at sea) merged to main on 2026-12-27, after the `playtest-2026-12-26d` tag was cut.
  Its bug was the storm surge raising the sea by whole blocks in a square round the player, with no sides drawn on the sea while the tide is below high water.
  That matches pictures 1 and 6 well (a raised sheet with a straight edge, bare bed in the gap, the tide below high water each time).
  Kyle did not say whether a storm was blowing, so this is not confirmed.
- **The long walls look tied to a region boundary, which 938 would not explain.**
  Pictures 6, 7 and 8 were taken at z of about -4105 to -4109, and 5 and 9 at about -4065 and -4055.
  z = -4096 is a multiple of 512, the size of a generation region (`WorldGenerator.REGION`).
  A surge square moves with the player, but 7 and 8 show the same walls from two places, so they look fixed in the world.
  Worth checking: the sea level or the tide's water columns on the two sides of the region seam at z = -4096, between x = -3300 and -3700.
- **The raised blocks on the beach (2, 3, 5) and the river ridge (9) may be real water blocks left standing**, not only a drawing fault: water laid by the surge or the tide and not drained, or a river's own level meeting the sea's at its mouth.
- **The pale wedge (4) and the dark triangle (5)** look like single triangles of the water surface drawn with the wrong height or colour at a corner, possibly the same seam.
- Pull request 663 (the deeper sea) also merged after the tag and changes what the seed generates, so these places may look different in a new world on main.

## Suggested check

Look at the same places on current main (which has 938 and 663), in calm weather and then with `StormSurge.force(1.7)`.
If the long walls near z = -4096 are still there in calm weather, they are a second bug at the region seam and need their own fix.

## Also requested by Kyle: a fog switch on the F6 panel

Kyle asked (2026-12-26) for a switch on the F6 debug panel that turns fog off and on.
Not built; recorded here for Block's side to pick up.
