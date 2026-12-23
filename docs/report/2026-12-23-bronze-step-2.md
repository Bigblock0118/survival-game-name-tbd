# Bronze step 2: metal hammer, hot forging and whetting (2026-12-23)

Asked for by Block ("Let's begin the next steps", after bronze step 1, pull request 599), built to his answers to questions 3464, 3465 and 3466.
Branch `claude/bronze-hammers-179805972326132`, pull request 634.

## What was built

- **Metal hammer** (question 3464 (c)): a hammer head cast in a new stone or clay mould and bound on a haft, in copper or bronze.
  At every hammering step it takes fewer blows than a hammerstone (a five-blow stage takes three) and works the metal just as hard; an edge it hardens takes a small quality bonus.
- **Hot forging on a stone anvil** (question 3465 (a)): with a fire beside the anvil stone, a copper ingot is heated and drawn into a bar, and a bar into sheet or six coils of wire, with the metal hammer only.
  The metal comes out soft, never brittle, and bars and sheet no longer need the trip hammer.
- **Whetting** (question 3466 (a)): four whetstones split from a sandstone slab; one held in the off hand whets a worn bronze edge back to full for a point of quality, and wears.
  Copper is refused, with a pointer to re-edging.
- Field guide page "Metal hammers, forging and whetting"; icons and ground models for the five new items.

## Open

- Question 3467: bronze stock (ingots, bars, sheet) to forge, and remelting bronze with its tin kept.
- A field guide picture for forging and whetting, after Block's look at the art.

## Tests

- New smoke step `smoke_bronze_working` (whetting, blows and bonus on a real workpiece, forging with and without a fire and with the wrong hammer).
- `smoke_bronze`, `smoke_cold_work`, `smoke_copper_stock` and `smoke_copper_tools` still pass.
