# One-pot stews (current design)

First draft, built 2026-12-22 from Block's pick of one-pot stews in "Rank missing survival systems vs Vintage Story" (question 330; Block's choices are questions 2000-2002 in `docs/questions/q2000-one-pot-stews.md`).
This is how the game works right now: an early draft that may change.
When a branch changes this system, it updates this file in the same pull request.

- `Stews` (`scripts/gameplay/stews.gd`) is called from `Boiling`: numbers are in `data/fire.json` "stew".
- Two or more different foods boiled together in a fired clay or fireclay pot (`Boiling.fireproof`) make a stew (`min_kinds`).
  Bark pots and hot-stone tubs still boil each food on its own (`any_pot` false; decided by Block, 2026-12-22, question 2000).
  Kinds are counted by what a food boils into, so fat and marrow both rendering to tallow are one kind, and raw and dried fish are one kind.
  A food goes in when its boiled form is food and it isn't leaching (`Stews.goes_in`: acorns and hide-glue skins don't).
  A pot holding anything that isn't a stew food boils as before.
- `Boiling` writes what went in on each entry as it boils (`raw`).
  While a pot is making a stew, E doesn't take the boiled parts out one by one (`Stews.take_refusal`, "The stew isn't done: ... still cooking").
- When everything in the pot is done (`Stews.settle`, after each boiling step), the boiled entries become as many entries of item `stew`, each with:
  - `meal`: its share of the parts' food values added up (kcal, the four nutrient groups, water, bulk), each part scaled by its worth (lower when boiled from spoiled food), with 10% more energy for each kind past the first, up to 30% (`Stews.bonus`; decided by Block, 2026-12-22, question 2001);
  - `parts`: the boiled item ids, for its name ("Stew of fish and wild leek", `Stews.stack_name`, also used by `ItemDefs.stack_name`);
  - `thick`: whether meal or flour went in.
  - in the pot only, `part_kcal` and `broth_kcal` (per portion, before the bonus and from the broth), so food added to a stew later joins it and the bonus is reckoned again on the whole pot.
- Meal or flour (`thickeners`: grain flour, cattail flour, acorn meal) thickens it (decided by Block, 2026-12-22, question 2002): the stew takes up to `thicken_l_per_portion` litres of the pot's liquid into each portion, that share of a broth's energy (`broth_kcal`) and `water_per_l` hydration a litre.
  A thin stew leaves its broth in the pot to drink (`FoodLiquids`).
- Stew entries are ordinary pot entries: they spoil in the pot like boiled food, show in the fire's line, and E ladles them out (`Spoilage.entry_stack` copies `Stews.KEYS`; action `take_stew`).
  Food added to a pot holding stew joins it once it has boiled.
- Each portion carried needs a bowl (decided by Block, 2026-12-22, question 2004): E on the fire ladles one portion into each wooden, bark or clay bowl carried (not one in an open store), in that bowl's slot (`Stews.give`, the bowl's whole stack kept on the portion under `bowl`).
  With no bowl E refuses and the stew stays in the pot (`Stews.bowl_refusal`); with fewer bowls than portions the rest waits in the pot, and the fire's target box says so.
  Rotten portions in the pot still come out without a bowl.
  A portion in a bowl never stacks (one bowl, one slot), weighs its stew and its bowl (`Stews.bowl_weight`), and its label says the bowl ("(in a wooden bowl)", `Stews.tag`).
- A stew stack eats by its own values (`Stews.food_of_stack`, passed to `Survival.refuse_eat` / `eat` / `describe_food`) and keeps a day (`spoil` on the item).
  A portion in a bowl is eaten from it, and the empty bowl stays in its slot (`Stews.return_bowl`); a portion without one (from a save before bowls were needed) needs a bowl carried, like porridge (`eat_from_bowl`).
  Stew that rots in its bowl is tipped out and the stack becomes the empty bowl again (`Stews.tip_out`, from `Spoilage.rot`), in the inventory and on the ground.
  Stacks of stew without bowls merge only with the same values and parts (`Stews.same` in `Inventory.same_kind`).
- Stew in a lidded fired clay pot (`Pottery` lid on the pot) on a fire that still heats it (kindling, fuel or embers) is kept hot (decided by Block, 2026-12-22, question 2003; `Stews.kept_hot`): it spoils at `kept_hot_mult` (0.25) of the rate at the reference temperature whatever the fire's warmth (`Stews.keep_mult` in `Spoilage.step_entries`), so it stays fresh about four days and rots after about eight.
  Open, or once the fire is out, it spoils by the air and the fire's warmth as before; the fire's pot line says "The lid keeps the stew hot" (`Stews.hot_note`).
- A poisonous mushroom keeps its poison in the stew: `Stews.settle` adds up the parts' `poison` doses by kind and gives each portion its share (`poison` on the entry and stack), and eating a portion starts that share of the illness (`Stews.after_eating`, `FoodPoisoning.start`; see `docs/design/mushrooms-and-poisoning.md`).
  A death cap boiled with fish poisons both portions with half a dose each.
- Look: the stew icon is the porridge bowl of Block's sheet 08 with broth and pieces (`tools/items/stew_art.py`, which also writes its ground model).
  Block approved both looks from the previews (2026-12-22).
  A clay pot on the fire shows what it holds in its neck (`PotContents`, from `FireMeshes._fire_rest_pots`): water (white flecks when boiling), broth, a thin stew with pieces in the colours of its parts, or a thick stew with lumps; one shared voxel mesh per look.
- Co-op: the pot and its entries live in the fire entity and stews are inventory stacks, so they sync on the existing paths; no new `request_*`.
