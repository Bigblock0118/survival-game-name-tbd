# Spoilage, health and food storage (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Spoilage and health (M4): each food has a fresh life and a spoiling time (`spoil` in `data/items.json`); a stack's `spoil` fraction runs 0–1 fresh, 1–2 spoiling, then it becomes rotten food (`Spoilage`, numbers in `data/survival.json`).
  Warmth speeds it, cold slows it, sunlight speeds food left out.
  The warmth is the air at the food's latitude (`Climate.latitude_at`; carried food at the carrier's), and the sunlight follows that latitude's sunrise and sunset and the cloud there.
  Food auto-stacks only with close freshness; by hand it always merges, averaging.
  An item with `spoil.ripens_into` instead turns into that item, fresh, when its `keeps_h` is up (`Spoilage.ripen`; its line says "ready in"): bread dough rises, by warmth like spoiling (see [Clay oven and sourdough bread](clay-oven-and-bread.md), question 2213).
  Eating spoiling food unboiled gives less food and, some hours later, food poisoning (`FoodPoisoning`, see [mushrooms-and-poisoning.md](mushrooms-and-poisoning.md); Block, question 2024); boiling makes it safe at lower quality.
  Health (0–100) recovers while fed, watered, warm and rested; 0 is death.
  A carried bowl is needed to bake flour or meal into flatbread and to eat porridge (`Bowls`).
  Food keeps longer in a lidded bark box (more so sealed with pitch) or a bark- or grass-lined storage pit dug in the ground; both are grid storage (`Storage`, with each container's `spoil_mult`).
  Damp and dry stores (Kyle, question 4301 (a), 2026-12-24; first draft, `DampStores`, lists and numbers in `data/survival.json` "spoilage" "damp"): cellars, caves, store rooms sunk `damp_depth_m` or more and pits lined without `pit_lining.dry` (birch bark has it) are damp, and storage open to the sky (`Weather.exposed`) is damp while `Weather.precip` is at least `rain_min`; a container with `keeps_dry` (the lidded storage jar, the raised cache) or `sealed_keeps_dry` once sealed (the bark box) keeps dry anywhere.
  In the damp the `moulds` foods spoil `moulds_mult` as fast and the `keeps` foods `keep_mult` (`DampStores.mult`, per stack in `Storage.step`); the storage target box says when a store is damp or rain is getting in (`Storage.damp_line`).
  Pickling (Block, question 612; `Pickling`, numbers in `data/survival.json` "spoilage" "pickling"): vinegar right-clicked onto a placed storage jar pours in (`vinegar_l` on the jar's stack, up to `brine_l`); with its lid on and `l_per_portion` for every food portion in it, food spoils at `jar_mult` (`Storage.spoil_mult`) and soaks (`pickle_h`), and after `soak_h` is `pickled` (using `soak_l` a portion).
  Pickled food spoils at `pickled_mult` anywhere (`Spoilage.advance`), never stacks with fresh (`Inventory.same_kind`) and says "(pickled)".
  Salting (Block chose salt, 2026-12-22; `Salting`, see [Salt springs, brine and salting](salt.md)): salt rubbed into raw meat, fish or a fresh hide marks the stack `salted`, and it spoils at `food_mult` or `hide_mult` anywhere, stays apart from unsalted stacks and says "(salted)".
  Spring brine in a lidded storage jar salts the raw meat and fish in it after a soak, and they keep at the jar's brine rate meanwhile (`BrineJars`, question 2012 (b)).
