# Milk souring, curds and cheese (`Dairy`)

Block's answer to question 420 (a), 2026-12-18: milk sours over a day or two into soured milk, then curds and cheese are the way to keep it.
First draft, built 2026-12-22 on branch `claude/project-thread-xodqsd`; curds come from soured milk warmed to the boil and strained (Block, question 2050 (a)); pressed into young cheese and aged on the rack or smoked (Block, question 2051 (a)); see `docs/questions/q2050-milk-and-cheese.md`.
Milk itself comes from kept goats and sheep (`docs/design/husbandry.md`).

- Liquids in `data/survival.json` hydration "liquids" with a `dairy` block age (`Dairy`, `scripts/gameplay/dairy.gd`): `milk`, `soured_milk`, `curds_whey` (curds and whey) and `whey`; at the end they turn into `spoiled_milk` ("milk gone off", not drinkable).
  The stack keeps its age in `dairy_h`: game hours counted at the spoilage reference temperature, so `Spoilage.temp_mult` speeds it when warm and slows it when cold (frozen milk almost stops).
  At `turns_h` the liquid becomes `turns_into`, same litres, its age starting again.
  Milk sours into soured milk after 72 such hours (about 36 hours on a 20 °C day).
- Souring is the milk's own, so a lid doesn't stop it (unlike mead, `Souring`); the cool of where it is kept does (Block's rule for food: temperature and storage spot).
  `Dairy.step_all`, from the authority's curing pass after `Souring.step_all`, steps carried containers (the air where the carrier stands plus their warmth), set-down vessels and pots on fires (the air plus a fire's warmth, `Fires.warmth_near`) and containers in placed storage (`Storage.keep_place` and `keep_air_c`: a pit's cooler ground, a cellar or cave's share of the deep ground, shared with `Storage.step`).
  A carried container that turns says so.
  On branch `codex/food-preservation`, the same pass handles broth (Q450), including dropped filled containers via the existing active-area curing pass.
- `dairy_h` mixes by litres when milk is poured (`Liquids.transfer`, with the souring air hours) and when fresh milk is milked into old milk (`Dairy.on_milked`, from `Husbandry.milk`); `Liquids.empty` clears it.
- Heat (`Dairy.on_heated`, called from `UnsafeWater.on_boil`, so from the pot on a fire, a fired pot and hot stones in a tub): fresh milk brought to the boil starts its age again (`heat_resets`); soured milk splits into curds and whey (`curdles_into`).
  A pot set on the fire now says which liquid it holds.
- Straining (`Dairy.wants`/`strain`, from `PlaceUses` before the juicing line for vessels and before the fire's own lines for a pot on a fire): a cloth or grass basket (the juicing strainers and their shares) right-clicked onto a set-down vessel or a fire's pot of curds and whey, off the boil, gives `per_l` `fresh_curds` a litre times the strainer's share (whole handfuls, given or dropped at the feet), and leaves `whey_share` of the litres as `whey`.
  It refuses a lidded jar, a pot or tub still boiling, and too little to make a handful.
- Cheese: the recipe `young_cheese` (steps; four fresh curds, the last stage pressed under a hammerstone) is worked in the hands, curds in one hand and more in the other, hold R (`HandAssembly`), and gives three `young_cheese`.
  On branch `codex/food-preservation` (Block, Q2052), rub salt into young cheese using the existing salt action before it can `dries_into` `hard_cheese` on a drying rack (240 hours).
  Unsalted young cheese can still hang for smoking into `smoked_cheese` beside a fire or in a smokehouse (72 hours); the rack explains why unsalted cheese cannot harden.
  Salt is a prerequisite for hardening rather than another multiplier on cheese keeping times (Q2053 keeps those numbers until playtest).
  Keeping (`spoil` keeps_h): fresh curds 3 days, young cheese 2 weeks, hard cheese 120 days, smoked cheese 150 days.
- Looks: icons and ground models from `tools/items/cheese_art.py` (curds heaped on a cloth scrap, a pale young cheese, hard and smoked cheeses with a wedge cut out; approved by Block, 2026-12-22); the liquids have no look of their own.
- Hints: `DairyHints.rmb_strain` (the right-click line on a vessel or a fire's pot); the container's line says "(fresh)", "(turning sour)" or "(going off)" (`Dairy.tag` in `Inventory.label`).
- Field guide: page `dairy` ("Milk, curds and cheese") and source lines for the curds and cheeses.
- Co-op: no new `request_*`; straining is a `request_place` on the vessel or fire entity, pressing is `request_hand_work`, and souring runs on the host in the curing pass.
- Save: no `SaveSystem.VERSION` bump (new stack keys and liquid kinds only).
- Tests: `tests/smoke_dairy.gd` (step `smoke_dairy`).
