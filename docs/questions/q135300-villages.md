# Questions 135301 to 135399

Raised by the first of the village pieces, the timber farming village (asked for by Block, 2026-12-29; pull request 1353, `docs/roadmap/settlements-and-trade.md`, `docs/design/villages.md`).
Each stays open until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

135301. **Where a village can stand:** `sites` in `data/villages.json`.
      Built at one in the start region, 250 to 500 m from where a new world starts looking, and an even chance of one in each further 512 m region, on land that varies by no more than 2 blocks, 24 m from water and 70 m from camps, old sites and ruins.
      **As built until a playtest (Block's rule, 2026-12-24).**
135302. **When it goes up and who is drawn:** `build_m`, `clear_m`, `spawn_m`, `despawn_m`, `max_near` and `people` in `data/villages.json`.
      Built at 180 m for putting it up, none within 90 m of a player's camp, people drawn from 96 m and dropped past 140 m, 8 to 10 living there and at most 9 drawn.
      **As built until a playtest (Block's rule, 2026-12-24).**
135303. **How big it is:** `R` and `HOUSES` in `scripts/world/village_layout.gd`.
      Built at 31 m across inside its wall, with five houses, a 9 by 9 m pen and a 7 by 7 m field.
      **As built until a playtest (Block's rule, 2026-12-24).**
135304. **What it has to trade:** `goods` in `data/villages.json`, against `data/trade.json`.
      Built as grain, peas, flax seed, raw wool, cloth, clay pots and cheese in the amounts listed there, each season, with no metal.
      **As built until a playtest (Block's rule, 2026-12-24).**
135305. **What taking from it costs:** `crop_h` and `animal_h` in `data/villages.json`.
      Built at 2 hours of goodwill for picking one of its crops and 6 for harming one of its animals; taking down a piece costs what the piece is worth in trade, as at a band camp.
      **As built until a playtest (Block's rule, 2026-12-24).**
135306. **What it keeps:** `goats`, `sheep` and `crops` in `data/villages.json`.
      Built at 2 goats and 3 sheep, and emmer, barley, peas and flax already up when the village is found.
      **As built until a playtest (Block's rule, 2026-12-24).**
