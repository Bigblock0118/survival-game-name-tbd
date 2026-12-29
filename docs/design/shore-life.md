# Small life of the beaches and tide pools (current design)

Asked for by Kyle (2026-12-28: "small fish to the beaches minnows and stuff like that", and hermit crabs in the tide pools).
First draft on main (pull request 1103).
Helper: `ShoreLife` (`scripts/gameplay/shore_life.gd`); models in `scripts/entities/shore_life_models.gd`; numbers on the species in `data/animals.json`; checks in `tests/smoke_shore_life.gd`.

## The four animals

- **Sand eel:** shoals of 7 to 10 a few metres off a beach by day.
  Frightened, the shoal darts off and after about a second dives into the sand, and swims up 15 to 40 seconds later when no player is near.
  It sleeps buried at night and is away (in the sand) through the winter.
- **Three-spined stickleback:** loose shoals of 4 to 6 in the shallows, now and then in a tide pool.
- **Sand goby:** one or two on a sandy bottom, coloured like it, letting a player come close.
- **Hermit crab:** 2 to 4 in a tide pool, creeping over its rock bottom.
  Come within about 1.3 m (less when sneaking) and it stops and draws into its shell; it comes out 5 to 12 seconds later if no player is near.
  Its id picks its shell: periwinkle, dog whelk or common whelk, drawn about twice life size to match the shellfish of the sea bed (Kyle, 2026-12-28).

Real minnows are river fish and are already in the streams ([river and lake fish](river-fish.md)), so the beaches have the fish that fill their place on a cold northern shore.
The sand smelt was left out: Scotland is about its northern limit.

## How it works

- They are ordinary water animals: depth, bed and height in the water (`FishHabits`), the tide (`TideStrand`), herds, stocks, traps, wounds and carcasses are shared with the other fish.
- **Spawning** (`shore` on the species): a ring of random spots round the player seldom hits a strip a few metres wide, so `ShoreLife.spawn_spot` reads which way the sea lies from three sea distances and picks a spot in the strip, 10 to 26 m along the shore.
  For the hermit crab it takes the pool of the tide pool cell there.
  More than 40 m from a shore line it tries nothing.
- **Tide pools** (`pools`: "only" or "also"): `Animals.in_waters` lets only these species into a pool.
  Before this a pool counted as fresh water, so a trout could turn up in one.
- **Hiding** (`hides`): the state "hide", which nothing else moves.
  `EntityViews` hands it to the rig (`AnimalRig.tucked`), which draws the crab's legs and head in; a buried fish simply lies under the sand's top.
- **Cost:** they are let go 48 m away instead of 80 (`despawn_m`), stepped ten times a second unless within 4 to 5 m (`calm_m`), not drawn past `AnimalFar.FAR_M`, throw no shadow and share their meshes.

## Eating and catching

One raw fish from each small fish, as from a minnow, and one raw crab from a hermit crab.
Nets, the beach seine and tidal weirs take sand eels, nets and basket traps take sticklebacks, and a basket trap set in a tide pool takes hermit crabs.

Buried sand eels can't be dug out of the bared sand at low tide; they are caught with nets (decided by Kyle, 2026-12-28, question 110302).
Open questions: [110301 to 110304](../questions/q110300-shore-life.md).

Measured headless with all 23 of them alive round a player (2026-12-28): about 0.4 to 0.6 ms a frame to step, and under 3 ms in the worst frame when a shoal bolts.
`ShoreLife.dart_goal` is why: with the flight search the big animals use, one bolting shoal held a frame for 97 ms.
