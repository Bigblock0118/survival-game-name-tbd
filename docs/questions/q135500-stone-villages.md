# Questions 135501 to 135599

Raised by the second of the village pieces, the iron age stone village (asked for by Block, 2026-12-29 and 30; pull request 1355, `docs/roadmap/settlements-and-trade.md`, `docs/design/villages.md`).
Each stays open until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

135501. **Where a stone village can stand:** `stone_sites` in `data/villages.json`.
      Built at a 60% chance in each 512 m region at least 1000 m from where a new world starts looking, on land that varies by no more than 3 blocks, 32 m from water and 90 m from camps, old sites, ruins and farming villages.
      On three worlds tried, 7 of 18 far regions had one.
      **As built until a playtest (Block's rule, 2026-12-24).**
135502. **When stone villages come and how they are found:** `StoneVillages.known`, and `smoke_m`, `news_m`, `build_m` and `clear_m` in `data/villages.json`.
      Built at someone's first iron bloom and someone's first machine run on power, smoke seen from 1500 m, bands telling of one within 2500 m, put up when a player is 200 m away and none within 500 m of a player's camp.
      **As built until a playtest (Block's rule, 2026-12-24).**
135503. **How big it is:** `R`, `WALL_H`, `TOWER_H` and `BUILDINGS` in `scripts/world/stone_village_layout.gd`.
      Built at 45 m across its wall, walls 4 m and towers 6 m high, a hall 13 by 9 m and three houses of 7 by 7 m, with 10 to 14 people.
      **As built until a playtest (Block's rule, 2026-12-24).**
135504. **When the gate shuts:** `gate` in `data/villages.json`.
      Built at 4 seconds to slide down or up, shut at night, opening within 6 m for anyone they don't mind, and by day for anyone within 30 m whose ill will is 8 hours of work or more.
      **As built until a playtest (Block's rule, 2026-12-24).**
135505. **What it has to trade:** `stone_village` `goods` in `data/villages.json`, against `data/trade.json`.
      Built with 3 to 8 wrought iron bars, 1 to 4 grilles of iron bars, and 16 to 40 each of dark stone blocks and cobble paving a season, besides food, cloth, leather, salt and charcoal.
      **As built until a playtest (Block's rule, 2026-12-24).**
135506. **What the new pieces cost:** `data/recipes/stone_village.json`, `data/smithing.json` and `data/trade.json`.
      Built at 8 stones a dark stone block, 8 stones and 2 gravel for 4 cobble paving, and 3 iron bars a grille, worth 1.2, 0.5 and 38 in trade.
      **As built until a playtest (Block's rule, 2026-12-24).**
