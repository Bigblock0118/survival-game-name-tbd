# The bloomery and the first iron

Asked for by Block (2026-12-27): "begin working on a bloomery and its uses so we can start implementing uses for the new iron being added".
This is the first step of the Iron Age (Stage 5 in `later-ages.md` and `tool-stages.md`).
Partly built: first draft on branch `claude/project-thread-dtm7iz` (pull request 987).
Built there to Block's answers (questions 98701 to 98706, all answered 2026-12-27): the clay bloomery, ore roasting, the iron bloom, wrought iron and its first uses; design in `docs/design/bloomery.md`.
Block looked at the art previews (`previews/bloomery/`) and asked for the bar, pick and nails redraw, then OK'd the redrawn picks (2026-12-27); all four smoke shards pass on the branch with main in.
Next step: its merge; then the forge and anvil, then blowers.

## What comes after (Block, 2026-12-27)

Block, the same day: "after bloomery we will need to work on iron age forges and other blacksmithing mechanics like blowers anvils etc...".
So the plan for iron, one theme per pull request:

1. **The bloomery and the bloom (this branch):** iron smelted from ore, the bloom broken out and beaten into wrought iron, and the first things made from it.
2. **The smith's forge and anvil:** a charcoal forge hearth with a blower, an iron anvil, and blacksmithing on them (drawing, punching, welding iron together).
3. **Blowers:** the hand-cranked wooden fan blower, then belt-driven (Block, question 3970), and powered blowers later (`later-ages.md`).
4. Iron tools and uses that wait on iron already in the plan: the treadle spinning wheel (question 1562), wells and mine air (question 2218, suggestions only), the ard or plough.

Steps 2 to 4 are planned in their own pull requests; this file covers step 1.

## What it builds on

- **Iron ore** comes from the iron ore and slate work (first draft on main, pull request 982, `iron-ore-and-slate.md`): a red hematite ironstone bed in the shale or slate, weathered to brown limonite near the ground (Block, question 98202), with no use until the bloomery (Block, question 98203).
  Bog iron is Kyle's (questions 3105 and 3106, `fen-and-bog.md`); once it exists it can be one more charge line.
- **Charcoal** from the charcoal mound, the **pot bellows** and hand bellows (`docs/design/copper-working.md`), the **metal hammer**, **hot forging on a stone anvil** and **smith's tongs** from the Bronze Age.
- **Straw-tempered bloomery linings** (decided by Block; "Tall grass" under M4, `m4-fire-and-foraging.md`).
- **The airflow balance** (`later-ages.md`, Stage 5): more air means higher heat, but the fuel also burns faster; too little air never reaches the heat, too much wastes charcoal.

## How it was planned (built as `docs/design/bloomery.md` says, to the answers below)

How it went in history, which the draft follows: a clay shaft about waist to chest high is built over a hearth pit, with a clay pipe (tuyere) near its foot for the bellows.
It is dried and preheated with wood, then filled with charcoal, and roasted, broken ore and more charcoal go in at the top in turns for several hours while the bellows blow steadily.
Iron never melts in a bloomery: it gathers at the bottom as a spongy lump, the bloom, soaked in runny slag, and the slag is tapped out through a hole at the foot.
At the end the front is broken open, the bloom is pulled out glowing and beaten at once to squeeze the slag out and close it up, then reheated and beaten again until it is a bar of wrought iron.
Iron is forged, never cast, so iron tools are hammered out from bars hot.

- **Building it:** what it is built from and how is question 1.
- **The air balance:** how the player sets the air is question 2.
  In the draft, the bloomery's inspect line reads the fire by colour and heat as the crucible's does, and says whether the air is too weak, right, or too strong (the charcoal going fast and the iron burning back into slag).
- **The charge:** ore is roasted first or goes in as mined (question 3), and goes in with charcoal by weight; the charcoal-to-ore balance matters too.
- **The bloom:** what comes out and how it becomes iron is question 4.
- **How good iron is** against bronze is question 5.
- **The first uses** built in this branch are question 6.
- Settings go in `data/metal.json` under `bloomery`, logic in a focused helper (`Bloomery`) plugged in through the system registry or the fire entity like the shaft furnace, never in `game_authority.gd`.
- **Art:** the bloomery in its stages, the bloom, wrought iron and the first iron items, in the game's voxel style, shown to Block as a preview before any goes in, with a provenance record.
- **Save version:** unchanged; the bloomery's state is new keys on its fire entity, which older saves simply lack.

## Open questions

Questions 98701 to 98706 in `docs/questions/q98700-bloomery.md`, all answered by Block on cards (2026-12-27):

- 98701 (a), decided by Block: a straw-tempered clay shaft built in courses on a cold fire pit, a fired tuyere at its foot, dried, kept between smelts and mended with clay.
- 98702 (c), decided by Block: both a tuyere opening set by right click (closed, half, open) and the bellows' pace count.
- 98703 (a), decided by Block: roasting in an open fire helps (a bigger bloom) but isn't needed.
- 98704 (c), decided by Block: a spongy bloom pulled with tongs and beaten hot on a stone anvil over two or three heats into bars; a cold bloom keeps.
- 98705 (c), decided by Block: wrought iron a little better than bronze; steeled edges later, better again.
- 98706 (c), decided by Block: iron bars, nails, rivets and fittings, the iron axe, pick and knife, plus the iron hammer and iron tongs, all in this branch.

Numbers chosen while building (how much iron a piece gives, drying times, the air bands) are in `data/metal.json` and are tuning numbers, as built until a playtest.
