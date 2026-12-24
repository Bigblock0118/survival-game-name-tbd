# Fish habits: depth, bed and height in the water (2026-12-24)

Asked for by Kyle: move the cod deeper, check the rest of the sea fish, no fish swimming where there is barely any water, and all the fish behaving like their real-life counterparts.

## What was built

- `FishHabits` with three optional species keys: `depth_m` (water over the bed now, with the tide), `swim_at` (height in the water by day and night) and `beds` (sand, gravel, rock, mud).
- Spawning and every swimming step respect them; a fish in water the falling tide makes too shallow goes out to water of its own depth.
- Sea: cod 20 m and deeper near the bed (5 m in a sea too shallow for that); herring 3 m and deeper, rising at night; flounder on sand or mud, 0.5 to 20 m, active at night; edible crab and lobster on rock or gravel, active at night.
- Block's fish (small, listed changes): trout, pike and eel swim heights, pike resting 23:00 to 04:00, perch in twos and threes.

## Tests

- `tests/smoke_sea_life.gd` `_habits`: every sea animal spawns only in its own depth and on its own bed off the test coast; herring higher at night; crabs and lobsters at night; a cod won't swim into the shallows but may swim out; a herring left in the shallows by the tide goes out.
- Animal, trap, weir, stock and beaver steps pass (268 checks).

## Open

- Questions 3850 to 3853.
