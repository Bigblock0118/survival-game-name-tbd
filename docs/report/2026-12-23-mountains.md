# Mountain ranges (2026-12-23)

Step 2 of the 320-block world (`docs/roadmap/world-height-and-mountains.md`), asked for by Block, built to his answers to questions 3220 to 3224.

## What was built

- `Mountains` (`scripts/world/mountains.gd`): ranges about 2.5 km across where their own noise is highest, near the start too (3221) but not over the start's own lowland, about 560 m round it (Block, question 3226), peaks of about 200 to 220 m with crags, headroom left under the ceiling (3220).
- Slopes mostly in half-metre steps, with the hills' sharp ridges calmed under the mountains and ledged cliff faces in patches (3223).
- Rivers, streams and ponds laid out as before and kept in broad valleys: the rise fades out 220 m beyond a river's valley, 120 m beyond a stream's and a little beyond a pond's; ponds and salt springs stay off the slopes.
- Trees thin and shrink toward a tree line at 140 m, thin alpine meadow above it, bare rock from about 182 m (3222).
- The rock is the beds already there, so most of a mountain is limestone with chert (3224).
- The column fill writes the limestone under a tall column in one quick loop: a mountain column fills in about 15 ms on one thread instead of 38 ms (a lowland one in about 10 ms).
- Field guide page "Mountains" (The land chapter).
- Smoke step `smoke_mountains`: peaks, headroom, slopes, cliffs, gaps, tree line, bare tops, and the fill matching `gen_block` in a made mountain region.
- `SaveSystem.VERSION` 51: generated land changes, the first map too, so older saves are refused; `tests/golden/generation.txt` written again.

## Measured (4-core cloud machine, no graphics card, test seed)

| | |
|---|---|
| Mountain ground in half-metre steps / by at most a block a metre / cliff faces | 65% / 92% / 2% |
| Highest peak in 16 km × 16 km | about 220 m |
| A mountain region's terrain data, one thread | 2.0 s (lowland 1.5 s) |
| Walk test from the start, High | avg 22.0 ms, worst 96 ms, 0 frames over 100 ms (main the same hour: avg 19.7, worst 73) |
| Walk test from the start, Low on 2 threads | avg 13.7 ms, worst 79 ms, 0 frames over 100 ms |
| Walking across a mountain top, High | avg 14.1 ms, worst 63 ms, 0 frames over 100 ms |

Booting took 59 to 64 s against 44 s for main in one run each on this machine (noisy; mountain columns near the start cost more to fill).
Jumping straight into land that isn't made yet (a test that moves the player 2 km at once) builds the nearest region at once on Low, which is a frame of several seconds on main too (5 s there, 8 s in mountains); walking never does this.

## Not done yet

- Lying snow on the highest tops (question 3222) needs the air to get colder with height (question 3225, open).
