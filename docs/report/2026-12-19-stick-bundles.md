# Sticks stack as bundles by dryness (2026-12-19)

Asked for by Block after the 2026-12-19 playtest: "sticks should have less variables so collecting them doesn't clog the inventory".
Block chose "bundle by dryness" on a card (question 820).
Branch `claude/project-thread-pbf5q9`.

## What was splitting stick stacks

- Stacks merge only when the item, quality tier and every part's material and condition match (`Inventory.same_kind`).
- A stick has one part: its tree (oak, birch, hazel, willow, elm, yew, pine, spruce) and state (green, dead, seasoned, punky), so up to 32 kinds.
  Quality comes from those two, so the tier added nothing more. Sticks have no length or wear.
- What reads them: fires (dry or not, heat and burn time by tree), the fire and bow drills (dry wood), recipes whose part comes from the stick (a dead yew stick makes a quality 69 haft, pine 42), woodpiles (green wood seasons).

## What changed

- Sticks of any tree now stack together, one stack each for green, dry (dead or seasoned) and punky wood.
- Firewood, kindling and wood scraps bundle the same way (Block, question 821: "yes do those too").
- The stack keeps a tally of its sticks by tree and state (`"mix"`), shown on inspect ("Bundle: 3 birch (dead, sound), 2 oak (seasoned)"), and the slot reads "Stick (dry, mixed wood)".
- Its quality is the average of its sticks; a stick taken off is a real single stick with its own quality.
- Sticks leave in a fixed order (the front kind, then the most common), so splitting, moving, putting on a fire or a woodpile, and taking for a recipe stage keep the tally exact.
- Laying a stick down to carve takes the best stick in the bundle for carving.
- A green bundle seasoning in a woodpile turns every stick in it seasoned and joins the pile's dry sticks.

## How it works

- `Bundles` (`scripts/gameplay/bundles.gd`) holds the tally logic; `Inventory.same_kind`, `_merge`, `_piece`, `remove` and `add` call it for items with `"bundle": true` in `data/items.json` (`stick`, `firewood`, `kindling`, `wood_scraps`).
- `Woodpiles._put` now merges through `Inventory._merge`; `Curing.advance` reconditions a bundle's tally; `Workpieces.place` picks the best stick (`Bundles.best_for_crafting`); `Quality.describe` lists the tally.
- Code that only lowers a stack's `count` still works: the tally is scaled to the count when next read.
- No save change: `"mix"` is a new optional key on a stack, and old saves have single-kind stacks.

## Tests

- `tests/smoke_bundles.gd` (step `smoke_bundles`): gathering 7 kinds from 6 trees fills 3 slots, the tally, average quality, label and inspect line, exact splits and merges, overflow into a new slot, moving part of a bundle, seasoning in a woodpile, and laying the yew stick from a pine and yew bundle.
