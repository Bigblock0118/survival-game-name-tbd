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

## Next steps plan: forge welding, steeled edges, quench and temper (not built, not decided)

Block set these as the next steps after the hearth, anvils, fans and working heat (question 99806 (a), 2026-12-27), and question 98705 kept wrought iron only slightly above bronze until steel arrives (`data/materials.json`: `wrought_iron` hardness 55, toughness 80, edge retention 76 versus `bronze` 50, 70, 70).
None of the mechanics below is decided or built yet; each choice stays open for Block in `docs/questions/q107300-forge-welding.md` (questions 107301 to 107318, pull request 1073).

### Real-world background (short)

- **Forge welding:** bloomery iron comes out porous and uneven, so smiths consolidated blooms, repaired breaks, built larger tool heads, and joined steel edges onto iron bodies by welding.
  Work is scarfed (tapered into overlapping faces) and heated in a deep, reducing charcoal fire to a blinding bright white (~1,250–1,350 °C for wrought iron; cooler for high-carbon steel).
  Clean silica sand (`SiO2`) sprinkled on the hot faces reacts with iron oxide scale (`FeO`) to form a fluid silicate slag that shields the seam and squeezes out sideways under light, rapid centre-outward taps ("setting the weld") before heavier forging blows.
  Too cold or scaly leaves a hidden cold shut (a dark seam that peels apart under load); too much sand or hammering edges first traps glassy slag pockets; too hot or oxidizing throws bright white sparks and burns the iron crumbly beyond repair.
- **Steeled edges:** pure wrought iron is tough and shock-resistant but soft, while steel holds a keen edge but is scarce and brittle if used whole.
  Early smiths obtained steel edges three ways: sorting and piling (faggoting) higher-carbon patches out of a bloom into layered bars; forge-welding a small steel wedge or strip (a *bit*) into a scarf or cleft along an iron body; or carburising (case hardening) iron sealed in clay with charcoal, bone or leather at red-orange heat for hours so carbon diffuses into its outer skin.
  Decarburising in an oxidizing fire burns carbon back out, overheating a steel bit ruins it before the iron body burns, underheating delaminates the bit, and a cracked clay pack scales the iron instead of carburising it.
- **Quenching and tempering:** only steel hardens sharply when quenched; wrought iron stays relatively soft.
  After reheating a steeled edge to cherry-red (~750–850 °C), smiths quenched it (often just the cutting edge, leaving the spine tough) in brine (fastest, deepest, highest crack/warp risk), water (fast, standard), or oil/fat (slower, gentlest, lowest crack risk) to lock in hard, brittle martensite.
  They then scrubbed a patch bright and gently reheated it, watching thin oxide temper colours creep toward the edge — pale straw (~200–220 °C, keenest for knives/chisels), bronze/brown (~240 °C, general blades), purple (~260–280 °C, tough for axes/adzes), blue (~290–320 °C, springy for saws) — dipping again to lock the chosen colour.
  Too cool leaves the edge soft; too aggressive a quench pings and cracks thin edges; skipping temper leaves glass-hard steel that chips; running past blue softens the steel to grey until re-hardened.

### Order of steps and what each unlocks

1. **Step 3 — Forge welding** (builds directly on the blown forge and forging by hand, `Smithing`): scarfing and fusing iron pieces at welding heat with aimed blows, with flux, seam-setting and failure states still open.
   Lets a player weld proper iron smith's tongs (or stronger welded tongs alongside the riveted bronze/iron pair in `data/recipes/tools.json`), join short bars into longer or heavier stock, consolidate blooms more deliberately (giving the six-bloom `iron_anvil` a real weld once decided), and eventually build linked iron chain and bigger iron fittings.
2. **Step 4 — Steeled edges** (needs forge welding if bits are welded onto iron bodies): introducing a steel tier above wrought iron (`wrought_iron` sits just above `bronze` today), via bloom sorting/piling, clay-packed carburising, or direct case hardening of finished tool heads.
   Lets a player make steeled axes, picks, knives, chisels, saws, adzes and spade shoes with markedly higher hardness and edge retention while keeping tough wrought-iron bodies.
3. **Step 5 — Quenching and tempering** (needs steel edges to matter, since wrought iron barely hardens): hardening heat, quench media choice (water, brine, oil/fat), optional edge-only quench, and colour-band tempering.
   Lets a player tune steeled tools for their job (harder straw/brown knives and chisels, tougher purple axes and adzes, springy blue saws) and introduces meaningful failure and rework loops (re-hardening over-tempered steel, cracking or chipping brittle steel).

### Existing systems this reuses

- **Forging by hand (`Smithing`, `SmithShape`, `data/smithing.json`):** this is how iron is worked now ("Forging by hand at the anvil" below), so the new steps build on it, not on click-through stages.
  A piece is a row of parts, each with a width and a thickness, worked to its recipe's goal shape by aimed blows (draw out, spread, thicken, upset, bend, punch, cut).
  `consolidate_bloom`, `forge_iron_*`, `iron_hinge_straps`, `iron_saw`, `smith_tongs` and `iron_anvil` all have shapes there; a bloom's `loose` parts, closed up by striking them, are the nearest thing to a weld so far.
- **Heat and blast (`Forge`, `Smelting`, `Machines`):** iron laid in the coals reaches its working heat only in a complete, burning, blown forge (`Smithing.fire_c`); once hot it can be hammered with the blower stopped.
  `Smelting.target_c` already gives natural heat bands for these steps: charcoal (`1150 °C`) + plain blast (`220 °C`) = `1370 °C`, pot bellows or wooden fan (`+100 °C`) = `1470 °C`, iron fan (`+80 °C`) = `1550 °C`.
- **Piece heat, glow and gauge (`Smithing`, `IronHeat`, `HotPiece`, `HeatLook`, `HeatGauge`):** the piece itself carries `heat`, `heat_at`, `cold_flaws` and `burnt`; it warms in the coals over `fire_tau_h` and cools out of them (`data/smithing.json` "heat"; `data/metal.json` "iron_heat": `blow_c` 40 °C, `cool_tau_h` 0.5 h, `work_c` 850 °C, `burn_c` 1350 °C, `flaw_q` 2, `burn_q` 4).
  `HotPiece` draws it glowing smoothly by its temperature from 500 °C up (`HeatLook.STOPS`), and the target box shows that temperature and the stretch it can be hammered in (`Smithing.gauge_for`, `HeatGauge`).
  The older heating turns (`IronHeat.heat_turn`, `IronGlow`) are kept only for an iron recipe with hot stages and no shape.
- **Anvils (`Anvils`):** `stone_anvil` (quality 1.0) and `iron_anvil` (1.1, one blow fewer a move, never below one) carry the pieces being shaped.
  A recipe's stages after its shape is right, such as setting the anvil in its stump, are still worked as `Workpieces` stages.
- **Trip hammer (`Machines` kind `trip_hammer`):** already beats `iron_bloom` into `copper_bar` (`wrought_iron`) and draws bar into sheet while a blown forge is within `trip_m` (2.2 m), so it can also consolidate piled bars or rough-draw longer stock if desired.
- **Items and liquids already in `data/`:** `sand`, `salt`, `charcoal`, `charcoal_powder`, `clay`, `brine` (`Salt` / `SaltSprings`), `linseed_oil` (`WoodFinish`), `tallow` / `animal_fat` (`FoodLiquids`), and containers (`dugout_trough`, `log_trough`, `bark_tub`, `water_jar`, `soaking_jar`, `storage_jar`).
- **Existing placeholder:** `iron_anvil` is shaped by hand from a block standing for all six blooms, and the other five are taken when its shape is right, with no separate welding rule yet.

### What does not exist yet

- **Forge welding rules:** no flux check (`sand`), no way to join two shaped pieces on the anvil, no scarf or light "set the weld" blow among the moves, no welding-heat window distinct from `work_c`/`burn_c`, no cold-shut or trapped-slag flaw state, and no `steel`-lower-burn-heat offset.
- **Steel and carburising:** no `steel` material in `data/materials.json`, no steely-iron bloom output in `Bloomery`, no bloom-sorting or piling/faggoting mechanic, no clay-pack carburising vessel/timer/seal check, and no per-edge "steeled bit" or `parts` override on iron tools.
- **Quenching:** no quench trough entity/action (reusing `dugout_trough`/`log_trough`/`bark_tub` or adding a dedicated tub), no hardening state on finished or in-progress workpieces, no quench crack/warp check or ping feedback, and no water vs. brine vs. oil/fat curve.
- **Tempering:** no oxide temper colours (the heat gauge already gives the temperature at ~200–320 °C, but the metal is drawn dark below 500 °C and no words name straw, brown, purple or blue), no scrubbing-bright step, no reheat-and-dip temper state, and no over-temper softening or brittle-chipping penalty.
- **New items and recipes:** no welded tongs variant, long/heavy iron bars, iron chain or chain links, steel bits/bars, carburising pack, or steeled tool heads.

### Open items

- Open mechanics and starting-number questions for steps 3–5 are in `docs/questions/q107300-forge-welding.md` (questions 107301 to 107318, pull request 1073).
- Questions 107301 to 107315 still need their issue labelled `decision:needed`, where Block or Kyle answers them.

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

- Forge welding, then steeled edges, quench and temper (Block, question 99806 (a)); planned under "Next steps plan" above.
- The treadle spinning wheel's iron parts (Block, question 1562).

## The full iron tool set (first draft on main, pull request 1087)

**Decided by Block (2026-12-28), on a card: "Full set, forged from bars"**: an iron saw, chisel, adze, hoe, sickle and spade shoe forged from bars, plus hinges, brackets and strap fittings for building.

- Iron chisel, adze, hoe and sickle heads and the saw are forged on an anvil beside a blown forge and finished like the copper and bronze ones.
- The spade shoe is nailed onto a wooden spade to make an iron-shod spade.
- Hinges were already there (iron strap hinges, pull request 987).
- Brackets brace a level beam about a third longer than it would hold, and strap fittings make an iron-banded plank door or shutter.
  Block chose what comes in the set; he also picked what the fittings do in building: longer beams and banded doors (question 108701, `docs/questions/q108700-iron-tools.md`).
- Block OK'd the look of the new iron pieces and icons (2026-12-28).
