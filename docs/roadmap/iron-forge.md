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

## Later steps (not decided)

- Forge welding, then steeled edges, quench and temper (Block, question 99806 (a)).
- The treadle spinning wheel's iron parts (Block, question 1562).
- Forging worked by hand in the world instead of clicked through step by step (asked for by Block, 2026-12-28): not designed yet.
  Every forge recipe, this branch's included, is still steps until then.

## The full iron tool set (first draft on main, pull request 1087)

**Decided by Block (2026-12-28), on a card: "Full set, forged from bars"**: an iron saw, chisel, adze, hoe, sickle and spade shoe forged from bars, plus hinges, brackets and strap fittings for building.

- Iron chisel, adze, hoe and sickle heads and the saw are forged on an anvil beside a blown forge and finished like the copper and bronze ones.
- The spade shoe is nailed onto a wooden spade to make an iron-shod spade.
- Hinges were already there (iron strap hinges, pull request 987).
- Brackets brace a level beam about a third longer than it would hold, and strap fittings make an iron-banded plank door or shutter.
  Block chose what comes in the set; he also picked what the fittings do in building: longer beams and banded doors (question 108701, `docs/questions/q108700-iron-tools.md`).
- Block OK'd the look of the new iron pieces and icons (2026-12-28).
