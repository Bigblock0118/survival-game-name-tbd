# River and lake fish (current design)

Asked for by Kyle (2026-12-24: "we should make more fish for the rivers and the lakes", each acting like its real counterpart).
Kyle picked all six proposed on the card: the Atlantic salmon, grayling, roach, bream, tench and burbot.
First draft on main (pull request 688; Kyle saw it on his PC, 2026-12-24: "looks good"; see `docs/roadmap/m4-1-fish-and-small-game.md`).

All six are real fish of north-west Europe's rivers and lakes in the Mesolithic (Danish and British sites have pike, perch, roach, bream, tench, eel and salmon bones).
They join the brown trout, pike, perch and eel.

## Where and when each lives

`FishWaters` (`scripts/gameplay/fish_waters.gd`) adds two keys to a species in `data/animals.json`, and `Animals.in_waters` asks it, so spawning and trap catches both follow them.

- `current`: what moving water it lives in, read from the generator's current (`VoxelWorld.flow_at`).
  `fast` is at least `currents.fast_mps` (0.3 m/s: the streams and the river's channel), `slow` at most `slow_mps` (0.5: lakes, ponds and the river's slack edges), `still` at most `still_mps` (0.05: ponds and lakes).
  Only fresh water is checked.
- `months`: `{"fresh": [from, to], "sea": [from, to]}`, Calendar months (0 early spring to 11 late winter, wrapping) when it is found in that water.
  A water with no entry is any time.

The fish:

- **Atlantic salmon:** `waters: both`, `months.fresh` 5 to 8 (late summer to late autumn), `current: fast`.
  It lives at sea all year and comes up into running fresh water only in its run, singly or two or three together.
  The biggest catch: gutting gives 4 raw fish, fat, a bone and 2 skins.
- **Grayling:** `current: fast`, loose shoals of 3 to 5 (`school`), out 05:00 to 21:00, low in the water.
- **Roach:** `wide_water`, `current: slow`, tight schools of 5 to 8, out by day, high in the water by day; the net takes most of them.
- **Bream:** `wide_water`, `current: slow`, shoals of 3 to 5 low over the bed, out 16:00 to 08:00 (dusk and night feeding), at least a metre of water.
- **Tench:** `wide_water`, `current: still`, `bottom`, out 18:00 to 08:00, `months.fresh` 1 to 7: from autumn to early spring it lies up in the mud and isn't found.
- **Burbot:** `wide_water`, `current: slow`, `bottom`, out 19:00 to 07:00, all year (a cold-water fish, found in winter when the tench is gone); gutting gives fat from its oily liver.

`depth_m`, `swim_at` and `beds` on these rows are read by `FishHabits` (`scripts/gameplay/fish_habits.gd`, pull request 687): how deep a water each needs, how high in it it keeps by day and by night, and what bed a bottom fish keeps to.

## Catching, gutting, stock

- Every fish trap kind catches some of them (`data/animals.json` "traps"): the basket trap salmon, roach, tench and burbot best; the net roach, bream and grayling; baited lines burbot, bream, tench and salmon.
- All six spoil as raw fish and are in the fish stock group (`WildStocks`).
- Each splashes when it bolts (`data/sound.json`).

## Looks

- Box models in `AnimalModels` (`_salmon`, `_grayling`, `_roach`, `_bream`, `_tench`, `_burbot`) in the style of the other fish, all `SWIMMERS`, with forked tails (`_fork`) where the real fish has one and red-ringed eyes on the roach and tench (`_ring_eyes`).
- Coats `surface.coat_<species>` from `tools/items/freshwater_fish_art.py` (the perch's coat recoloured, mottled for the burbot and grayling).
- Field guide: the "River and lake fish" page (`river_fish`), and the auto animal list says each one's current and season.

## Not built (questions 3990 to 3993)

Salmon visibly running upstream and leaping falls, spawning gatherings in the shallows, salmon dying after spawning, the Arctic char.
