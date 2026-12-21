# Wild foods and bees (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Wild foods (M4.1, first draft, asked for by Block): crayfish, mussel beds, snails and bird nests are patches in the plant framework (`data/plants.json` species, with an optional `tip`); raw shellfish and snails cost health when eaten (`raw_risk`).
  Beetle grubs live in dead fallen logs and wild bees in some oaks; a smouldering ember smokes the bees calm before E takes honeycomb, and eating the comb leaves beeswax (`eat_leaves`; `WildFoods`, `Bees`).
  Kept hives (log or bark, entity type `beehive`) are set on the ground; a swarm moves in only from a wild bee tree nearby (sooner when baited with beeswax), combs build over game days, and taking the last comb drives a colony out.
  Flowering patches (`bee_forage`) near a hive speed its combs, and patches near bees regrow faster; each comb also gives propolis (eaten to heal, or used as a sealant like pitch, `sealant` on the item).
  Honeycomb put in a full watertight container ferments into mead over game days (`Bees.start_mead`, the vessel stack keeps `brew_h`); honey also preserves cooked meat and fish and sweetens flatbread.
  Once fermented, mead sours into vinegar after `sour_h` game hours open to the air (see "Souring" in [water-and-liquids.md](water-and-liquids.md)).
  The wild nest and its combs (Kyle's honeycomb plan, Block's answers to questions 1040 to 1045, 2026-12-21; `BeeNests`, drawn by `BeeNestViews`): the nest is a narrow crack in the trunk `height_m` up; an axe or adze right-clicked onto the tree cuts it wider (`nest_open` on the tree), which shows one comb slab per comb, and only then does E take comb.
  After the last honey comb E takes the brood comb (`brood_comb`), which always drives the colony out; an abandoned nest keeps its brood `brood_keep_h` (`left_h`, `brood_h`, a kept hive's `arrived_h`).
  E on a kept hive lifts its cap first (`cap_h`, open `cap_open_h`) and E again takes comb.
  A felled bee tree passes its broken hollow to the log (`nest` on the log: combs less `felled_lose`, brood, angry for `angry_h`); E takes from it, and the log can be smoked.
  Honeycomb right-clicked onto a set-down container that doesn't leak is crushed into it (liquid `comb_honey`, the wax back at once) and drains into `honey` after `drain_h` (`BeeNests.drain_all` in the curing pass).
  Stings (`Stings`): bees that aren't calm (smoked with an ember, or a smudge fire within `smudge_m`) sting for `health` (cutting a hollow `open_health`, a felled nest `angry_mult` harder), less each worn garment's `sting_guard`, up to `max_guard`.
  Hive raiders (`HiveRaiders`, Block's choice of the badger and the brown bear, 2026-12-21; numbers in `data/animals.json` "hive_raiders"): hourly rolls on kept hives with nobody near, and live raiders walking to hives (`WalkIns`, kind "hive"); a badger can't reach a `raised` hive (worked out at set-down: the ground a metre below on every side), a bear reaches any and tears wild nests open; a raid takes combs, eats the brood with the last of them and leaves a kept hive `tipped` (no comb until E sets it upright).
  Unbuilt bee tie-ins and the branch status are in ROADMAP (M4.1, Beekeeping).
  The animals that move (fish, game, birds, predators) come with M4.1's animal AI.
