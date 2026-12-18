# Wild foods and bees (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Wild foods (M4.1, first draft, asked for by Block): crayfish, mussel beds, snails and bird nests are patches in the plant framework (`data/plants.json` species, with an optional `tip`); raw shellfish and snails cost health when eaten (`raw_risk`).
  Beetle grubs live in dead fallen logs and wild bees in some oaks; a smouldering ember smokes the bees calm before E takes honeycomb, and eating the comb leaves beeswax (`eat_leaves`; `WildFoods`, `Bees`).
  Kept hives (log or bark, entity type `beehive`) are set on the ground; a swarm moves in only from a wild bee tree nearby (sooner when baited with beeswax), combs build over game days, and taking the last comb drives a colony out.
  Flowering patches (`bee_forage`) near a hive speed its combs, and patches near bees regrow faster; each comb also gives propolis (eaten to heal, or used as a sealant like pitch, `sealant` on the item).
  Honeycomb put in a full watertight container ferments into mead over game days (`Bees.start_mead`, the vessel stack keeps `brew_h`); honey also preserves cooked meat and fish and sweetens flatbread.
  Once fermented, mead sours into vinegar after `sour_h` game hours open to the air (see "Souring" in [water-and-liquids.md](water-and-liquids.md)).
  Unbuilt bee tie-ins and the branch status are in ROADMAP (M4.1, Beekeeping).
  The animals that move (fish, game, birds, predators) come with M4.1's animal AI.
