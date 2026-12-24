# Falls and sprains happen less (2026-12-24)

Block: "spraining ankles and fall damage occurs too often".

## What was found

The fall tracker counted a fall from the highest point of the time in the air to the landing.
The player has no step-down snap, so running down a hill of half-block steps keeps it in the air, and the whole hillside passed over counted as one fall.
Measured with the player's own movement (`VoxelMover`, walk 4.3 and sprint 6.8 m/s, the jump) on staircases built in the sky:

| Slope (down per across) | Walk | Sprint | Sprint with jumps |
| --- | --- | --- | --- |
| 0.5 m per 1 m | 1.0 m, now 0.5 m | 1.5 m, now 0.8 m | 5.8 m, now 3.4 m |
| 45 degrees | 2.5 m, now 1.0 m | 6.0 m, now 1.8 m | 12.8 m, now 5.8 m |
| 1.5 m per 1 m | 6.0 m, now 2.6 m | 13.5 m, now 5.3 m | 20.3 m, now 9.9 m |

On the generated test world, 24 sprint lines of 25 s each (with and without jumping) gave 31 landings of 3 m or more (harm) and about 22 of 4 m or more (a sprain) before the fix, 18 and 13 after; most of what is left are real cliffs the straight lines ran off, and jumps while sprinting downhill.

## What changed

- A fall counts no more than the most the player was above the ground under it (`FallDamage.ground_gap`, `track`'s new "gap"); a cliff or ledge still counts its whole height.
- Tuning built as the recommended answer to question 4050: harm from 3.5 m (was 3 m), sprains from 5 m (was 4 m) and only a chance at first, half the time at 5 m to every time from 8 m (`sprain_chance`, rolled by the host from the player, the place and the game minute).
  Falls of 6 m and more hurt as before.
- Field guide page "Falls and sprains" says so.

## Tests

`tests/smoke_fall_damage.gd`: walking and sprinting down a 45 degree staircase are no fall, a jump while sprinting down it counts the hop not the hillside, falling past its edge still counts the whole drop, the ground under the feet is found, the sprain chance and its rolls.
