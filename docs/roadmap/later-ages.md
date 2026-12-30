# Later ages

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

- **Bronze (Stage 4):** alloying.
  - Tools: alloy edges, specialised harvesting tools, better hoes, metal hammers (forging becomes practical), better tongs and bellows, finer cutting tools.
  - Farming: larger plots and faster clearing.
  - More controlled smelting, and the first forging.
  - **Blowers:** paired pot bellows, pumped by hand or foot (Block, question 3970, 2026-12-24); the wooden fan, hand-cranked then belt-driven, waits for iron.
  - **Started (asked for by Block, 2026-12-23: "Begin aging bronze to the world and associated recipes tools machines, and mechanics").**
    Tin comes from Kyle's work: stream tin on the granite moor (pull request 535) and tin smelting in the shaft furnace (pull request 574; `docs/roadmap/biomes.md`); bronze builds on them and merges after them.
    The plan, one system per pull request (questions 3460 to 3469):
    1. **Alloying and bronze tools: first draft on main (pull request 599).** Tin melts into copper in the crucible, as whole tin ingots or as pieces cut from one, and the bath is bronze, best at one part tin to nine of copper (Block, questions 3460 and 3461); a large fireclay crucible takes a whole charge of nine copper ingots and one tin ingot (question 3460); every copper mould casts bronze, and the tools are the copper tools named and drawn in bronze, as the hafting plan has it (`docs/design/copper-working.md`).
       A bronze pick breaks sound granite slowly (Block, question 3462), and the bronze numbers stay as they are until the playtest (Block, question 3463).
       Block OK'd the bronze art for now (2026-12-23: "Those images will work for now we'll update them soon with discussion with Kyle"; `previews/bronze/bronze_icons_v1.png` and `axe_adze_v3.png` in the project files), so the bronze, flat axe and adze looks may change after Block and Kyle talk them over.
       Next: step 2.
    2. **First draft on main (pull request 634).** Metal hammers and the first forging, and bronze edges whetted with little loss (`docs/roadmap/tool-heads-materials-hafting.md`).
       A metal hammer, its head cast in a new mould and hafted, is better than the hammerstone at every hammering step (fewer blows, better hardened edges) and is needed for forging and fine work (Block, question 3464).
       The first forging is hot hammering on a stone anvil: metal heated glowing in a fire and hammered with the metal hammer draws ingots into bars, sheet and wire by hand without going brittle (Block, question 3465).
       A sandstone whetstone held in the off hand whets a bronze tool's edge back with a small quality loss; copper keeps its anneal-and-hammer re-edge (Block, question 3466).
       A bronze tool right-clicked onto a plain fire anneals like copper, and the hammer re-hardens its edge (Block, question 4060 (a)).
       Built: the whetstone (`Whetting`), the cast hammer (`MetalHammer`; head mould, cast head, hafted hammer) and hot forging of copper ingots into bars, sheet and wire (`forge_copper_*` recipes), so bars and sheet no longer need a trip hammer (`docs/design/copper-working.md`).
       Bronze stock to forge comes with step 3 (Block, question 3467): an ingot mould the crucible pours copper or bronze into, bronze ingots, bars, sheet and wire, and bronze remelting with its tin kept.
       Block OK'd the art (2026-12-23: "the art looks good"; `previews/bronze/hammer_whetstone_v1.png` in the project files).
       Next: step 3.
    3. **First draft on main (pull request 651).** The bronze sickle and saw (specialised harvesting and finer cutting tools), with the ingot mould and bronze stock (question 3467).
       An ingot mould takes copper or bronze from the crucible; bronze ingots, bars, sheet and wire are named and drawn in bronze, and bronze stock melts back down with its tin (Block, question 3467).
       The bronze sickle is a curved blade cast in its own mould (bronze only) and hafted: it reaps a wider sweep than the stone sickle, wears far slower and is whetted keen (Block, question 3468).
       The bronze saw is cut and toothed from bronze sheet and saws raw timber into 4 planks by hand with no wedge (Block, question 3469).
       Built: all of it (`docs/design/copper-working.md`).
       Block OK'd the art (2026-12-23: "looks good"; `previews/bronze/sickle_saw_v1.png` in the project files).
       Next: step 4.
    4. **First draft on main (pull request 677).** Socketed axes cast in two-piece moulds (bronze adds socketed hafting; Block, 2026-12-24: "yes").
       The mould is two halves, carved in sandstone or fired in clay, and each pour takes a small baked clay core seated between them and a cord to bind them (Block, question 3960).
       The head goes onto a knee haft carved from a branch, lashed through a small loop cast on its side (Block, question 3961).
       The socketed axe takes a third less bronze than the flat axe, wears slower, chops a little faster, and is cast in bronze only (Block, question 3962).
       Built: all of it (`docs/design/copper-working.md`).
       Block OK'd the art (2026-12-24: "good"; `previews/bronze/socketed_axe_v1.png` in the project files).
       Next: step 5.
    5. Paired pot bellows for furnaces: clay pots under leather, pumped by hand or foot for a steady blast (Block, question 3970, 2026-12-24).
       Grok's research for Block (2026-12-24) found no hand-cranked fan blower in the Bronze Age, so the cranked wooden fan moves to the iron age (see below).
       They are set down beside a fire or furnace, and holding E pumps them: the blast keeps up the whole time E is held and for a moment after (Block, question 3971).
       Their blast runs about 100 °C hotter than the hand bellows' and a shaft furnace smelts faster under it; the hand leather bellows still work, only weaker (Block, question 3972).
       **First draft on main (pull request 703).** Built: all of it (`docs/design/copper-working.md`); Block OK'd the art (2026-12-24: "good"; `previews/bronze/pot_bellows_v1.png` in the project files).
       The mill bellows keep their heat, since no one has to pump them (Block, question 3973 (a)).
       Next: step 6.
    6. **First draft on main (pull request 730).** Better hoes and faster clearing, the next unbuilt bronze lines above (Block, 2026-12-24: "begin all of those", when offered bronze step 6).
       The bronze hoe, cast in bronze from the copper hoe's mould, tills one block a stroke about half again faster than the copper hoe and wears slower (Block, question 4260 (c)).
       It hoes weeds off a plot the same way: faster than copper, one plot a stroke, wearing less (Block, question 4261 (a)).
       Built: all of it (`HoeEdge`, `docs/design/copper-working.md`); no new item, so no new art.
       Next: step 7.
    7. **First draft on main (pull request 754).** Better tongs and more controlled smelting, the last unbuilt bronze lines above (Block, 2026-12-24: "lets work on the next immediate task").
       Riveted bronze smith's tongs, forged hot from two bronze bars and a rivet: carried, they hold the glowing piece so hot forging takes fewer blows, pours hardly wear them, and only metal tongs lift the large crucible (Block, question 4410 (a)).
       Block asked for them to look like modern blacksmith tongs (2026-12-24): long reins clipped shut by a ring, a riveted round boss and short flat-bit jaws, kept in bronze; Block OK'd the art (2026-12-24: "those look good"; `previews/bronze/smith_tongs_v2.png` in the project files).
       Both ways of controlling the melt (Block, question 4411 (c)): the heat a pour is made at sets the casting's quality (best a good way above the melting point; just molten it misruns, far too hot it comes out gassy, and the crucible's line says which), and copper smelted from ore in the crucible carries dross that a stick skims off before the pour.
       Built: all of it (`SmithTongs`, `MeltControl`, `docs/design/copper-working.md`).
       Next: none of the bronze plan lines above is left unbuilt; what comes next is for Block or Kyle to choose (ox carts are built, see below; wheelbarrows stay a suggestion, question 2218).
    Wheelbarrows are a suggestion only (question 2218), and wells, mine air and the treadle wheel come with iron, so they wait.
- **Iron (Stage 5):** a bloomery, where the airflow has to be balanced: more air means higher heat, but the fuel also burns faster.
  The bloomery and the first iron are built: first draft on main (pull request 987), plan in `bloomery.md`, with the forge, anvils and blowers next (asked for by Block, 2026-12-27; planned in `iron-forge.md`, pull request 998).
  Too little air never reaches the heat; too much wastes charcoal.
  - Tools: iron and steel tools that hold an edge far longer; specialised tools for mining, forestry, farming and building.
    Metal hammers are needed for proper forging.
  - **The hand-cranked wooden fan blower** comes here, then belt-driven (Block, question 3970, 2026-12-24: moved from the Bronze Age, where pot bellows take its place).
  - Powered blowers (metal bearings, better power transfer).
  - Then larger furnaces, with tighter airflow and heat balance.
  - **Metalworking lathes, later in the iron age (asked for by Block, 2026-12-30: "Add metal working lathes to later iron age on the roadmap."):** lathes that turn metal as the pole and powered lathes turn wood (automation slice 5, `docs/design/lathes.md`).
    Not designed yet: what they make, what drives them and what cuts the metal come back to Block or Kyle before it is built.
  - Farming: an ard or plough (with draft animals), fertilizing at scale, irrigation, larger-scale farming.
  - Straw-tempered bloomery linings (decided by Block; see "Tall grass" under M4).
  - **Treadle spinning wheel (decided by Block, question 1562, 2026-12-21: yes, in the iron age):** a foot-driven wheel that spins faster than the hand-turned great wheel and leaves both hands free to draft the fibre.
    First draft on main (pull request 1318, carrying 1178): `treadle_wheel` with forged `iron_flyer` (wrought iron only), reusing `SpinningWheels` (`docs/design/spinning-and-weaving.md`); art preview waits on Block's look.
- **Lighting through the ages (decided by Block):** after M5's torches, candles, lanterns and other light sources used in history, changing with each age.

- **Suggested additions (Vintage Story and TerraFirmaCraft comparison, added as a suggestion at Block's request, 2026-12-18; not decided; question 332):**
  - **Spinning and weaving cloth:** a drop spindle (thread from nettle, flax or lime bast) and a warp-weighted loom with clay weights, after pottery.
    It opens the deferred cloth clothing and layers, and could come in the Stone Age (question 244 lists spindle whorls and loom weights).
    - **Built (first draft, branch `claude/project-thread-ojkr31`; Block answered question 332 "soon", 2026-12-18, and chose how it plays in questions 570-573):** the clay whorl and loom weight recipes are back (question 447).
      A **drop spindle** (a carved stick with a fired whorl pushed on) spins carried fibre into **thread** while you hold right click, a turn at a time (8 turns at quality 50, fewer with a better spindle), and you can walk while you spin; it needs the off-hand free (`Spinning`, the `spin` block on fibre items, the Spinning skill).
      Fibres: retted nettle stalks (2 a thread; fresh ones are refused until retted), withies (2, for their willow bast) and raw wool (1).
      Thread quality comes from the new `yarn` role (tensile, flexibility, workability) and the new `wool` material.
      The **warp-weighted loom** (3 poles, 4 cordage, 8 loom weights) is placed storage (rack `loom`, keeps spare thread) standing facing you; thread right-clicked onto it is laid as a weave on the loom (`Looms`, surface `loom`, the only surface for the `cloth` recipe: 8 thread, 6 rows of plain tabby, 4 mistakes allowed), and E on the loom opens the weave.
      The cloth grows on the loom as it is woven (`RackModels.loom`, the loom entity's `web`).
      **Cloth** keeps its fibre and is sewn with thread and a needle or awl into a **cloth tunic** (2 cloth, 4 thread), **cloth leggings** (1, 3), a **cloth cloak** (2, 3, pinned; sheds a little rain) and a **cloth blanket** (bedding, 2 cloth, 2 thread), and bags (Block, question 573): a **cloth pouch** for a belt loop (1 cloth, 2 thread; 3 slots) and a **cloth sack** worn on the back (2 cloth, 3 thread, 2 cordage; 8 slots, set down as storage), both hung on the clothes rack.
      Their warmth follows the fibre (`by_material` in the item's `clothing`, `Clothing.numbers`): wool warmest and keeping most warmth wet, willow bast coolest; cloth can't be treated with fat.
      Voxel icons (`icons_cloth_voxel.py`), player-model garments in three fibre colours, a held spindle model and a spin motion.
    - **Built (first draft, branch `claude/project-thread-pazmdo`, Block, questions 1490 to 1493, 2026-12-21):** wild flax and milkweed as fibres (retted, then spun or twisted), plied twine and laid rope, and a hand-turned great wheel after copper tools that spins faster and better than the spindle; see [cordage](cordage.md).
    - **First draft on branch.** The held-action bar tracks spindle and wheel turns. Picking up a loom unwinds the warp and recovers spare thread.
  - **Soaking vessels:** one process (a lined pit or storage jar, a liquid and game time) for oak-bark tanning, brining and lime.
    Barrels come with metal tools (both games soak, brine and tan in barrels).
    - **Decided (Block, 2026-12-23, question 3534 (b)):** the first soaking vessel is a lidded clay jar, the kind pickling uses.
      First draft on main (pull request 672): a big lidded soaking jar where oak bark steeps into tan liquor that tans hides under the lid, and limewater dehairs them; brining stays in the storage jar ([soaking jars](../design/soaking-jars.md); questions 3900 to 3909).
      Block answered questions 3900 to 3909 (2026-12-24): its own big jar, one liquor at any temperature that wears out only by the litre, oak bark easy to peel in spring and early summer and slow otherwise, no oak galls for now, oak-tanned leather the same item with better quality, limewater the same lid on or off, brine as built, and brine and lime kept apart.
      Block OK'd its art (2026-12-24).
  - **Arsenical copper:** copper smelted from mixed ores comes out harder, a step between copper and tin bronze.
    Being built (pull request 1079): [arsenical copper](arsenical-copper.md).

- **Suggested additions (Vintage Story comparison check, listed as suggestions by Block, question 2218, 2026-12-22; not decided):**
  - **Carts pulled by oxen (decided by Block, 2026-12-28, as a bronze age landmark: "oxen pull them, so roads become worth building"):** first draft on main (pull request 1112; `Carts`; `docs/design/draft-animals.md`): a cart with plank wheels that rolls well only on roads, bogs down in mud and is heaved over a whole block's step at a crawl.
    Decided by Block on cards, 2026-12-28: "Slow off road, fast on roads", and up a full one-block step "Yes, but slowly".
  - **Hand carts and wheelbarrows** (still a suggestion) with bronze tools (wheels need finer woodworking).
  - **Pack animals** once animals are tamed: pack cattle are decided (Block, question 106404 (a), 2026-12-28; `farming-and-husbandry.md`); horses stay a suggestion.
  - **Wells** with iron tools.
  - **Air and water in deep mines** with iron: ventilation shafts and drainage as mines go deeper.
  Each comes back to Block or Kyle before it is built (`docs/report/2026-12-22-vintage-story-ideas-check.md`).

- **Kinetics and automation** in the spirit of Create.
  Started as a plan (asked for by Block, 2026-12-28: "we need more machines and mechanical components to add automation"): `automation.md`, pull request 1008, questions 100801 to 100807.
- **Industry** (19th–20th century).
  - Paper-like grass fibre (decided by Block; see "Tall grass" under M4).
