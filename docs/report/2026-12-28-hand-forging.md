# Forging by hand at the anvil (pull request 1089)

Asked for by Block after the first forge playtest (2026-12-28): "forging also needs actual in world crafting not just click through steps"; on a card Block chose "Real smithing moves".

## Built

- Hot metal has a shape that every aimed blow changes: the tip draws out, the middle spreads, a side edge thickens, on end it is driven down, over the anvil's edge it bends, and a chisel punches holes.
- A gold outline on the anvil shows the shape to reach, and the target box says what the next blow would do.
- Metal is heated in the fire itself: right-click lays it in the coals, where it is seen to go down and glow; tongs lift it and grip it in the hand.
- A turn of a fan's crank blasts for about 20 seconds, so one player can crank, lift and hammer; the crank and pulley are seen turning. In the test one player makes an iron axe head in 4 heats and a little over a minute.
- All 24 hot-forged copper, bronze and iron recipes are made this way, with nothing changed in what they cost or give.

## What changed for the player

- An empty hand no longer "heats" a piece lying on the anvil.
- A hammered piece needs its own heat, not a fire beside the anvil. Iron still gets that heat only in a forge with a blower going.
- Punched shapes (axe, pick and hammer heads, hinge straps, strap fittings, brackets, the spade shoe, the iron anvil) need a copper or bronze chisel.

## Tests

`tests/smoke_smithing.gd` (new): the moves, every recipe made through a player's requests, the coals, tongs, flaws and burns, and one player alone with the hand crank.
The older forging checks were moved to the new way of working (`tests/smith_helper.gd` shapes a piece by following its outline); the ones about heating turns on the anvil went with the mechanic.

## A bloom takes a bronze or iron hammer

- Main brought in Block's rule that beating a bloom takes a bronze or iron hammer (question 107101), and hand forging now keeps it: a copper hammer is refused on a bloom before anything changes, and the target box says which hammer it needs.
- Iron bars still shape under any metal hammer.
