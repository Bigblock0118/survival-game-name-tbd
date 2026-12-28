# The iron forge, anvils and blowers

Asked for by Block (2026-12-27): "after bloomery we will need to work on iron age forges and other blacksmithing mechanics like blowers anvils etc...".
It is Iron Age step 2, after the bloomery and the first iron (`bloomery.md`, pull request 987).
Block answered questions 99801 to 99807 (`docs/questions/q99800-iron-forge.md`) on cards on 2026-12-27.
First draft on main (pull request 998): the forge hearth, the stone and iron anvils, iron's working heat, the wooden and iron fans and the trip hammer on iron (`docs/design/forge.md`).
Block looked at the art previews on 2026-12-27 ("art is good").
Next step: forge welding (Block, question 99806 (a)).
The rest of the iron tools and the building fittings are first drafts on main (pull request 1087, below).

## What the game has now

- **Hot forging** (Block, question 3465 (a); `docs/design/copper-working.md`): a workpiece laid on stone ground, with a fire burning beside it, is heated by hand and drawn with a metal hammer (tool action `forge`, metal hammer only).
  Copper and bronze bars, sheet, wire, nails, rivets, the bronze saw and the smith's tongs are made this way.
  The "anvil stone" is the stone ground under the workpiece; there is no anvil item or placed anvil.
- **Smith's tongs** (Block, question 4410 (a)): carried, they halve the blows of a hot forging stage.
- **Blowers:** the hand leather bellows (crucible and shaft furnace), the paired pot bellows (Block, questions 3970 to 3972: hold E, a steady blast about 100 °C hotter) and the mill bellows worked by cams (Block, question 3973 (a): as hot as the hand bellows).
  The hand-cranked wooden fan, then belt-driven, was moved to the iron age (Block, question 3970 (a)).
- **The trip hammer** (Block, questions 1900 to 1905): mill-driven, it crushes ore, re-edges copper tools and draws ingots into bar and sheet.
- **The bloomery branch** (pull request 987): iron is forged from bars on an anvil stone beside a fire, like copper (bloom into bar, iron sheet, wire, nails, rivets, hinge straps, axe, pick, knife, hammer and tongs heads).
  Its hot stages ask only for a fire beside the workpiece, so a plain wood fire works iron as well as copper.

## What this step decides (Block's answers, 2026-12-27)

- How the smith's forge hearth is built (question 99801): **decided by Block (2026-12-27): a raised, waist-high hearth of stone or fired brick with a chimney hood, worked standing.**
- Whether iron needs a blown forge's heat to be worked (question 99802): a wood fire stops near 900 °C, and iron is worked at a yellow to white heat, about 1100 to 1300 °C, which takes charcoal and forced air.
  **Decided by Block (2026-12-27): iron's hot stages work only beside a forge hearth with a blower going; copper and bronze still forge beside a plain fire.**
- What an anvil is (question 99803): **decided by Block (2026-12-27): a dressed stone anvil you place and forge on, instead of bare stone ground, then an iron anvil on a stump, forged from many bars, which takes fewer blows and gives better quality.**
- A hot piece's heat while it is hammered (question 99804): **decided by Block (2026-12-27): the piece has a heat that drops as it is hammered, shown by its glow; hammering it too cold adds flaws and too hot burns it, so it goes back in the fire.**
- Which blowers come now (question 99805): **decided by Block (2026-12-27): the wooden fan comes in this step both hand-cranked and belted to a mill shaft, so no one has to crank.**
- What this step covers (question 99806): **decided by Block (2026-12-27): the hearth, anvils, the fan and iron's working heat; forge welding, steeled edges, quenching and tempering come in the next steps.**
- The trip hammer on iron (question 99807): **decided by Block (2026-12-27): it beats blooms and draws iron bars and sheet, only for a piece brought hot from a forge hearth next to it.**
- An iron fan as well as the wooden one: **asked for by Block (2026-12-27): "art is good make metal blower as well".**
  Built as a second fan forged on an anvil from an iron sheet and rivets, cranked or belted like the wooden fan and blowing hotter.
  Its look: **asked for by Block (2026-12-27): "use actually forge blowers as reference."** It is drawn after old hand-cranked smith's blowers (a snail-shaped iron case with a round outlet, a gear case with a long crank, a three-legged stand), and the wooden fan got a snail-shaped case on a trestle; Block: "the art looks good now".

## As built (first draft on main, pull request 998)

- The forge: stone or brick blocks laid one a course on a cold fire pit, three courses, a tuyere, then a hood of two blocks; taken down for exactly what went in.
- Iron's hot stages need an anvil and a blown forge within 2.2 m; copper and bronze keep bare stone and a plain fire, and may use an anvil too.
- The stone anvil is pecked from a granite or basalt cobble; the iron anvil is forged from an iron bloom and set in a stump, and takes one more hit a blow.
- The piece's heat: each turn in the forge brings it 45% of the way to the forge's heat; each blow takes 40 °C off; below 850 °C a blow adds a flaw, over 1350 °C it burns; each flaw costs 2 quality, each burn 4.
- The wooden fan keeps a fire blasting as hot as pot bellows; the iron fan 80 °C hotter again.
- The tuning numbers are questions 99808 to 99812, as built until a playtest.

## Forging by hand at the anvil (asked for by Block, 2026-12-28)

Block, after the forge test on test build 7: "forging doesnt seem to function at all and is not very intuativce, forging also needs actual in world crafting not just click through steps".

- How hot metal is shaped: **decided by Block (2026-12-28, on a card): real smithing moves: aim at the end, middle or edge to draw out, thicken, punch or bend, and watch the shape change; every item has its own shape.**
- One player alone: **asked for by Block (2026-12-28): "the blower should be able to heat iron by hand as well".**
  A turn of the fan's crank now keeps the blast up for about 20 seconds, so one player can crank, lift the iron and hammer it.
- The tongs and the coals: **asked for by Block (2026-12-28): "the tongs should physically hold the iron, it shgould also visibly place it in the coals".**
- The look of it: **asked for by Block (2026-12-28), on the forging video: "The shaft needs a visual connection, and the metal needs a better heat visual probably with a temperature shown in the tip, the mechanic looks good without testing it otherwise."**
  So the way of forging stands as built until a playtest, the shaft is drawn running into the machine it drives, and hot metal glows smoothly by its own temperature, shown as a number and a bar in the target box.
- A shaft and its machine turn together: **asked for by Block (2026-12-28), on the second forging clip: "The shaft spins opposite to the blower and it doesn't look like there's a gear box to change rotation."**
- A machine fed through another machine it doesn't visibly line up with (the forge test's fan, fed through the trip hammer) is the automation work's to fix (`docs/roadmap/automation.md`).

Built, first draft on main (pull request 1089; `docs/design/forge.md`, "Forging by hand"):

1. The moves: a piece is a row of parts, each with a width and a thickness; a blow at the tip draws it longer, in the middle spreads it, at a side edge thickens it; R stands it on end (a blow shortens it) or hangs it over the anvil's edge (a blow bends the end); a chisel punches a hole or cuts a strip away.
2. The piece drawn as it stands, a gold outline of the shape to reach, and what the aimed blow will do in the target box.
3. The heat: the piece itself is lifted with tongs, laid in the coals, seen to glow, and carried back to the anvil.
   Hammering iron no longer asks for the blower to be going beside the anvil at that moment; the metal has to have been brought to its heat in a blown forge (question 99802 stands).
   It glows by its temperature as it warms and cools, lights the anvil, and the target box shows that temperature and where it can be hammered.
4. All 24 hot-forged recipes have a shape, the iron tool set's eight included; the recipes stay in the data as they are.
5. The numbers are questions 108901 to 108904, as built until a playtest (`docs/questions/q108900-hand-forging.md`).

The look of the hot metal, the heat gauge and the shafts running into their machines was OK'd by Block (2026-12-28).

Next step: a playtest of the numbers in the forge test world.

## Later steps (not decided)

- Forge welding, then steeled edges, quench and temper (Block, question 99806 (a)).
- The treadle spinning wheel's iron parts (Block, question 1562).

## The full iron tool set (first draft on main, pull request 1087)

**Decided by Block (2026-12-28), on a card: "Full set, forged from bars"**: an iron saw, chisel, adze, hoe, sickle and spade shoe forged from bars, plus hinges, brackets and strap fittings for building.

- Iron chisel, adze, hoe and sickle heads and the saw are forged on an anvil beside a blown forge and finished like the copper and bronze ones.
- The spade shoe is nailed onto a wooden spade to make an iron-shod spade.
- Hinges were already there (iron strap hinges, pull request 987).
- Brackets brace a level beam about a third longer than it would hold, and strap fittings make an iron-banded plank door or shutter.
  Block chose what comes in the set; he also picked what the fittings do in building: longer beams and banded doors (question 108701, `docs/questions/q108700-iron-tools.md`).
- Block OK'd the look of the new iron pieces and icons (2026-12-28).
