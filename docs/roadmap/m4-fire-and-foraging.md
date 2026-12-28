# M4: Fire and foraging

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

## Status

- **M4** (moved from the status table in `ROADMAP.md`, 2026-12-18): Fire, firewood, kindling, woodpiles, boiling, drying rack for bark, fire-hardening, resin glue, stone knife, wild plants, cattail roots, spoilage and health, food drying, acorns, carried embers, pitch sealing, mortar and pestle, ochre glue, flint and pyrite sparks, heat-treating chert, smoking, bowls and food storage: first draft built. Tall grass (asked for by Block): first draft built. Textures for the new items: built (Block's rule: every current item textured first)
- **Healing** (moved from the status table in `ROADMAP.md`, 2026-12-18): First draft on main (PR 169): yarrow, plantain, moss dressing, resin salve, willow bark, charcoal for the stomach (see "More wild plants" under M4)

## Plan

Fire and foraging come together: foraged food is what you cook, and acorns need water and time before they are worth eating.

**Who builds what (decided by Block):** who takes each part of M4, and the order beyond the dependencies below, is decided as the work goes.

**Fire** (first draft built; see "Built so far".
Firewood, kindling, woodpile drying, the fire pit with ash, bark water containers and boiling in a bark pot are built too.
Hot-stone boiling with tongs in a bark tub and drying bark on a rack are built too.
Rain comes with weather.)

- Ignition with a fire drill or bow drill. Tinder dryness matters. (Built.)
- **The drills (decided by Kyle, built):** a fire drill is a stick (the spindle) plus raw timber (the hearth board).
  A bow drill adds a second stick and cordage.
  Both need dry wood: green wood can't make a drill.
- **Lighting never fails by chance (decided by Kyle, built):** damp tinder, a poor drill, or cold or tired hands only add strokes.
- **Dry wood on day 1 (decided by Kyle, built):** dead fallen logs lie near trees, so dry raw timber exists from the start.
- **Fuel until firewood exists (decided by Kyle, built):** raw timber (item ID `billet`) stood in as fuel.
  Firewood is now in `data/fire.json` (`pieces`) as fuel, and raw timber still burns too.
  Wood scraps are a tinder item with dryness entries there (built).
- A fire registers in `GameAuthority.warmth_sources` (built in M3) to warm nearby players, and dries wet clothes faster (drying already scales with felt warmth).
  (Built.)
- Cooking methods: roasting first, which turns food into its `cooks_into` item (the cooked items exist since M3).
  Drying depends on racks (the drying rack comes with spoilage; see "Spoilage and preservation" under "Tool stages").
  (Roasting is built; drying is not.)
  - **Food shown where it cooks (asked for by Block, 2026-12-20):** "When cooking on a firepit all food models should display either on a spit or on the stones around it."
    Built on main (`CookViews`): fish and meat on a spit over the flames, everything else on the ring stones, browning halfway, any number of portions.
    **Decided (Block, 2026-12-21, questions 1290-1292):** only raw fish and meat hang on the spit, the spit stays a free look, and cooked food left on a burning fire chars (drawn darker, quality cut to 40%).
    Charring is built (`Fires._char_step`, branch `claude/project-thread-ooiaz7`); the rest was built as drafted.
- **Boiling (decided by Block):** both Stone Age methods, with pottery (M8) later making boiling direct and bigger.
  Built (first draft: `Boiling` on embers, `HotStones`; fireproof pots boil over flames).
  - **Bark pot on embers:** a watertight birch-bark container of water set on coals (not open flame).
    Simple, small and fragile; it burns if it boils dry.
    Comes with M4 fire, once a watertight bark container exists.
    - **Built (first draft):** right-click a filled bark container onto a fire's embers (refused on a burning fire).
      A litre takes 20 game minutes to boil, only on embers; raw food right-clicked onto the fire then goes into the pot (2 portions per litre) and boils in 15 minutes, while 0.6 litre an hour steams away.
      If the fire flares up under it, or it boils dry, the bark burns with what's in it.
      E takes the boiled food, then the pot.
      The numbers are first-draft tuning in `data/fire.json`.
  - **Hot-stone boiling:** stones heated in the fire, dropped into water in a watertight bark or hide container (or a hide-lined pit).
    Slower and more work, but bigger batches.
    Bark containers come with fire; hide containers with hide work.
    - **The bark container for it (decided by Block):** a new, bigger bark tub (3 litres) that works both ways: set down on the ground for hot stones, or set on embers as a bigger pot.
    - **Built (first draft):** the bark tub is a steps recipe (4 sheets of birch bark, 4 root lashing) and the tongs one too (split a stick partway with a flake, bend the arms).
      Right-click a hammerstone or chert nodule onto a burning or glowing fire to heat it (up to 6 stones); it's hot after 30 game minutes.
      Each heating can crack it: about 3% for sound granite, 12% for limestone and 30% for chert at first, rising with every heating, and 1.6× for weathered or 2.5× for flawed stones; a cracked stone is lost.
      Right-click a filled tub onto the ground to set it down and raw food into it (2 portions per litre).
      With tongs, hold the left mouse button on the fire to lift out a hot stone (it stays hot 10 minutes) and on the tub to drop it in.
      A litre needs 1.5 stones' heat to boil; each stone from then on keeps a litre boiling 10 minutes, and between stones the water cools.
      Spent stones are lifted out with the tongs and reheated; the tub is picked up with E once the food and stones are out.
      Stones in a dead fire cool and come back by hand.
      All numbers are first-draft tuning in `data/fire.json`.
  - **Pottery (M8):** direct boiling, bigger and more durable.
  - **Water containers (decided by Block):** birch bark stitched with spruce-root lashing, so the lashing comes into M4 too.
    They come in M4, before boiling, which needs them.
  - **Drinking from them (decided by Block):** you can drink from a filled container anywhere, not only at the stream.
    A container holds about a litre to start, tuned in playtests.
  - **Built (first draft):** spruce roots are dug up by loosening dirt or grass within 3 m of a standing spruce (up to 4 per tree), and split into 2 root lashing with a flake (a steps recipe).
    The bark water container is a steps recipe: fold 2 sheets of birch bark, pierce stitch holes, stitch with 2 root lashing.
    Right-click water with it to fill it (1 litre); right-click anywhere else to drink a sip (0.25 litre, the same +10 water as a sip at the stream, so 4 sips).
    The water adds its weight.
    How roots are found, the recipe amounts and the sip size are first-draft choices, open to change.
    Bark containers wearing out isn't modelled.
  - **Sealing with pitch (decided by Block: unsealed ones slowly leak):** stitched bark seams leak; spruce pitch worked into them stops it.
    **Built (first draft):** the bark container and bark tub recipes end with an optional step, "seal the seams with spruce pitch" (1 pitch for the container, 2 for the tub), skipped when you have none.
    **Leaking depends on how a container is made (decided by Block, from real examples; replaces "every primitive container leaks"):** stitched birch bark and most woven baskets leak until sealed with pitch; folded single-sheet birch bark, rawhide, paunch and hide bags, wooden bowls carved from one piece, and gourds hold water as made (hide seeps a little); low-fired pottery (M8) seeps slowly unless burnished or coated with pitch or fat.
    Each container's rate is its own data (`leak_l_per_hour`, 0 for watertight ones).
    Both built containers are stitched bark, so they leak: an unsealed one loses 0.1 l an hour (the tub 0.15) of game time, carried, lying on the ground, set down as a tub or on the fire as a pot, and its label says it leaks; a sealed one holds water indefinitely (`Sealing`; rates in `data/items.json`).
    **A container can be sealed at any time (decided by Block):** right-click with spruce pitch selected seals the tub or pot you aim at, otherwise the first unsealed container you carry (1 pitch for a container, 2 for a tub).
  - **Boiled foods (decided by Block):** boiling makes a boiled version of each existing food.
    Stews that combine several ingredients come later.
    (Built: boiled cattail root, ramps, dandelion greens, fish and meat, each about as filling as the roasted version, wetter, with greens losing a little.
    Acorn meal is already leached and cooked; acorn leaching comes with foraging.)
    - **One-pot stews (decided by Block, 2026-12-18, question 330: "one-pot stews first"; picked to build next by Block, 2026-12-22).** The fireproof clay pot now exists, so the "later" stews can be placed: several foods boiled together give their combined nutrients and a little more food value, and meal thickens them (Vintage Story's cooking-pot meals and TerraFirmaCraft's soups do the same).
      First draft on main (pull request 447, branch `claude/project-thread-hjqnq6`; `docs/design/stews.md`): two or more different foods in a fired clay pot become stew portions with the parts' values, meal or flour thickens it with the pot's broth, portions are eaten from a bowl, and the pot shows what it holds.
      **Fired clay pots only; +10% energy for each kind past the first, up to +30%; meal or flour thickens a stew and keeps the broth in it (decided by Block, 2026-12-22, questions 2000-2002 in `docs/questions/q2000-one-pot-stews.md`).**
      Block OK'd the stew icon and the pot's contents look from the previews (2026-12-22; `previews/stews/` in the project files).
      Stew left in a lidded pot by a warm fire keeps a few days longer than a day fresh (decided by Block, 2026-12-22, question 2003): first draft on main (pull request 509), kept hot it spoils at a quarter of the rate, so it stays fresh about four days.
      Each stew portion carried needs a bowl, not only to be eaten (decided by Block, 2026-12-22, question 2004): first draft on main (pull request 509), E ladles one portion into each carried bowl, the bowl comes back empty when it is eaten or the stew rots in it.
  - **What boiling is for (decided by Block):** cooking, and making partly spoiled food usable again, at lower quality.
    Crafting uses are added as crafting ideas come, each mirroring a real-world use.
  - **Heating stones (decided by Block):** every heating can crack a stone, and the chance grows with each use.
    Each stone type's heating quality reflects how well it stands up to heat.
    The ranking was worked out from published heating studies, at Block's request:
    - **Granite, best of the game's stones:** it survives many heatings but weakens a little each time.
      Its quartz expands suddenly at 573 °C and its minerals expand at different rates, so cracks grow with every heating.
    - **Limestone, fair for a few uses:** in a hot fire (around 900 °C) it starts turning to quicklime and crumbles, and it falls apart in water.
    - **Chert, worst:** boiling stones work best above about 500 °C, but chert crazes and fractures when heated too hot or too fast (above about 450 °C), and it can burst.
    - Weathered or flawed stones crack sooner: heat mainly widens the cracks a stone already has.
    - If soapstone is ever added, it is the best: it doesn't break when heated and holds heat better than other materials, which is why it was prized for cooking stones and pots.
    - **Which stones (decided by Block):** the stones along the stream (picked up today as hammerstones, granite or limestone) and chert nodules all work as heating stones, as long as they meet the quality and cracking rules above.
      There's no separate heating-stone item.
  - **Tongs (decided by Block):** hot stones are moved with tongs made from green sticks, not by hand.
  - **Batch sizes and times (decided by Block):** start with reasonable numbers when boiling is built, then tune them from playtests.
- Fire stages: tinder → kindling → fuel. (Built, with embers and out after them.)
- **Fire pit and ash (decided by Block):** a burned-out fire leaves its base, a fire pit, so it's easy to relight.
  Burning builds up ash, and with too much ash the fire won't burn.
  The wooden spade clears the ash, which can be collected as fertilizer.
  Using the spade when no ash is left removes the fire pit.
  (Built, first draft: a burned-out fire stays as a fire pit that takes new tinder.
  Every piece that burns leaves 5% of its weight as ash; at 2 kg the fire is choked (nothing new catches and it can't be lit).
  A wooden spade swung at a cold pit scoops out 0.25 kg per swing as a wood ash item, and fills the pit in once no ash is left.
  The amounts are first-draft tuning in `data/fire.json`; ash as fertilizer comes with farming.)
- A fuel table by wood species and condition, covering burn time, heat and ease of lighting.
  (Built: burn time by species and weight, heat by species and condition, ease of lighting by condition only.)
- **Firewood (decided by Block):** raw timber is split into firewood.
  - Firewood keeps the timber's species and condition (green or seasoned), which feed the fuel table.
  - Split firewood seasons faster than whole raw timber. Green wood takes 48 game hours now; the firewood time is a tuning number for M4.
  - In M4 the axes split it: a hand axe or a hafted axe.
    Wedges and a mallet come with the next batch of tool additions, within the next few milestones (decided by Block).
  - **Splitting is a swing (decided by Block):** you swing the axe at raw timber lying on the ground, the way bark is stripped, not a recipe in the craft panel.
  - **Yields (decided by Block):** wedges and a mallet give about 90% firewood, a hafted axe about 80%, and a hand axe about 60%, which makes the most scraps; the rest is scraps.
    Tool quality changes the total by about 5% either way.
  - Scraps (shavings, splinters and the like) are a usable item: dried, they serve at least as tinder or kindling, feeding the tinder → kindling → fuel stages and tinder dryness above, and other uses may come later.
    Larger offcuts count as kindling (decided by Block).
  - **Kindling (decided by Block):** shaving with a flake and splitting with an axe both turn firewood and sticks into kindling.
    Both are swings at the piece lying on the ground, like splitting firewood (decided by Block).
    Whole sticks still count as kindling, but less efficiently than processed pieces.
  - **Built (first draft):** splitting, kindling, scraps and the yields above, in the `Firewood` helper.
    One raw timber is 8 pieces' worth by weight; at average quality a hand axe gives 5 firewood and a hafted axe 6, and each piece that isn't firewood comes out as one kindling and one wood scraps.
    Dry scraps are tinder (green scraps won't take a spark) and count as kindling on a fire that already has tinder.
    Whole sticks get fuel going half as fast as split kindling (12 minutes instead of 6).
    Firewood seasons in 24 game hours, kindling and scraps in 12.
    These numbers are first-draft tuning, in `data/fire.json` and `data/items.json`.
- **Drying (decided by Block, moved into M4 from "Follow-ups from M2" by Block):** wood dries only when stacked in a woodpile, and bark only on a rack (the same rack that dries food; decided by Block), both in a dry place out of the rain.
  A roof keeps rain off but isn't required.
  The rain check comes with weather.
  - **Built for wood (first draft):** wood seasons only stacked in a woodpile (the `Woodpiles` helper).
    Carried wood, loose wood on the ground and logs no longer season.
    Right-click firewood onto the ground to start a pile (raw timber and sticks are craft stock, so right-click lays them as a workpiece); any wood can then be stacked on it, up to 36 kg; E takes back the driest piece.
    - **Choosing what to take (asked for by Block, playtest 2026-12-19: "need a way to choose what to pull from a woodpile"; built, first draft):** Block chose **a list** (2026-12-19, on a card): E on a pile holding more than one kind of wood opens a list of its wood, driest first, with "Take 1" and "Take all" on each row; with one kind, E still takes a piece straight away (kept by Block, 2026-12-19, question 771); hold E takes the whole pile (see `docs/design/drying-and-curing.md`).
    How a pile is started, its size and the take-back order are first-draft choices, open to change.
  - **Built for bark (first draft):** the drying rack is a steps recipe (4 sticks set up as an A-frame with a crossbar, 2 root lashing).
    Right-click it onto the ground to set it up; right-click birch bark onto it to hang it (up to 12 pieces).
    Bark dries in 24 game hours, only on a rack: it no longer rets on the ground or in the pack (nettle still rets on the ground).
    E takes back the driest piece, then the empty rack.
    Dry bark makes better tinder (95% dry against 75% fresh); fresh bark is still what containers are made from.
    The recipe, size and drying time are first-draft choices, open to change.
    Food drying joins the rack with spoilage (decided by Block).
- Heat and light radius, which feeds body temperature. (Built.)
- **Rain puts out fires (decided by Block).** **Built with weather (first draft):** rain or snow on a fire with nothing covering it overhead soaks it; it goes out after about 45 minutes of full rain on fuel, or 12 minutes as tinder, kindling or embers, and dries off again when the rain stops (`Weather.rain_on_fire`).
  Fire spread is built (see the next item).
- **Fire spread (asked for by Kyle, 2026-12-18; answers question 352).** Kyle chose that fire spreads to everything flammable, standing trees included, and that **only flammable things can burn** (decided by Kyle).
  **First draft built on `claude/project-thread-l4od36`** (`FireSpread`, numbers in `data/fire.json` "spread"):
  - **What burns:** tall grass stands, the block types listed in "spread" "blocks" (leaf bedding, the reed mat, thatch and bark roofs and ridge caps, wattle and bark wall panels, hurdle and plank doors, the plank shutter, pen hurdles, drive fences, posts, beams and rafters), woodpiles (not a charcoal clamp under its earth), dropped items whose main material is wood or fibre (not one holding water), and standing trees.
    Ground, stone, sod and the chimney never burn.
  - **Starting one (decided by Kyle, 2026-12-18, questions 521 and the follow-up):** a campfire in its pit never spreads.
    A spreading fire is started on purpose: a lit torch right-clicked onto a flammable building piece, a tree, a woodpile or wood or fibre on the ground sets it alight (Shift+right-click for tall grass, so a plain right-click still pushes the torch into the ground; `FireSpread.torch`).
    Lightning is the other way (Block, question 351): a strike on a flammable thing more than 4 m up sets it alight (see "Lightning strikes and fires" under seasons and weather; branch `claude/project-thread-7zfaf7`).
  - **Spreading:** anything that catches becomes a "wild" fire entity (the fire entity with `wild`, `key`, `at` or `target`, `flame_m`), so it warms, lights, saves, reaches co-op clients and is put out by rain like a campfire.
    A wild fire lights what is within its own reach (grass 1.6 m, built pieces and woodpiles 1.8 m, a tree crown 4.5 m).
    The chance each game minute grows with the target's catch, dryness, nearness and the wind: fire reaches up to 2.5x further downwind and less upwind.
    Dryness is the season's value (spring 0.6, summer 1, autumn 0.8, winter 0.3) times how dry the ground is (`Weather.ground_wet`); rain overhead and lying snow stop it.
    Trees catch slowly (resinous pine and spruce most, oak and elm least) and burn for about 1.5 game hours.
  - **What it leaves:** burned grass counts as pulled and grows back twice as fast, and ground tilled within 480 game hours of a burn starts with the fertility of a dressing of wood ash (decided by Kyle, question 522; the grass state's `burned`, `FireSpread.ash_fert`); roof coverings burn off to their bare rafter or beam (which can burn next); a beam or rafter run burns whole; other pieces burn away; woodpiles and dropped items are lost; a burned tree leaves a charred stump (`burned`).
    Nothing burned drops an item.
  - **Wind-blown embers (asked for by Block, 2026-12-20: "We need some more fire spread dangers even if a pit doesn't spread"; Block chose embers only, question 1132).**
    **First draft built on `claude/project-thread-ad2zuu`** (`FireEmbers`, numbers in `data/fire.json` "spread" "embers"):
    in a strong wind (at least 0.4 of full strength) a burning tree, woodpile or built piece throws embers 3 to 12 m downwind (further the stronger the wind), up to 6 a game hour at full wind for a tree (a woodpile 0.6 and a built piece 0.5 of that).
    Where one lands it can light grass, a building piece or roof, a woodpile or dropped wood, by how readily that catches and how dry it is there, so a fire can jump a path or a cleared gap.
    Players within 40 m are told when one catches. Grass fires and campfires never throw embers; the pit rule (question 521) is unchanged.
    Not chosen for now (Block, 2026-12-20): smouldering stumps and ground after a fire, and torches set in the ground catching what is beside them (question 1133).
  - **Animals (decided by Kyle, question 523):** prey and predators within 18 m of a burning wild fire run from it (`FireSpread.animal_flees`, from `Animals.step`).
  - **Safety and fighting it:** laying a fire flattens the grass stand under it.
    A water container right-clicked onto a wild fire puts out every wild fire within 1.2 m for 1 litre (`FireSpread.douse`).
    Standing in a wild fire burns you (see "Standing in a fire burns you" below).
  - **Performance:** at most 300 spots burn at once; grass lookups are cached per step; only some burning grass patches carry a light.
  - Open: question 520 (numbers).
  - Open: question 1132 (the ember numbers) and question 1130, whether a campfire in its pit should spread to the tall grass beside it (Block asked for it, 2026-12-20; Kyle's question 521 answer says a pit never spreads, so it stays that way until both agree), and question 1131 (a hearth stopping it).
- **Standing in a fire burns you (asked for by Kyle, 2026-12-20).** Any lit fire burns a player standing in it, a campfire in its pit as well as a wild fire; before this only wild fires hurt, and slowly.
  **First draft built on `claude/project-thread-tq64xl`** (`FireBurns`, numbers in `data/fire.json` "burns"):
  - Your feet within 0.55 m of a lit campfire, across the ground, cost health each game minute by its stage: 120 an hour on tinder, 420 on kindling, 600 on fuel and 240 on embers, times how hot its wood burns (green wood burns cooler), like the warmth.
  - A wild fire burns within 0.8 m at the fuel rate times its heat (burning grass about 300 an hour, a burning tree 600).
  - On fuel that is about 10 game minutes (20 real seconds) from full health to dead; you are told the first moment you burn, a sleeping player wakes, and you don't heal while you burn.
  - Death from it is "burns"; burns heal like other harm once you are out.
  - Laid, unlit or dead fires don't burn; stepping over a fire pit (feet a metre above it) doesn't either.
  - Open: questions 1050 to 1052 (the numbers, whether wet or worn clothes protect, and lasting burn wounds).
- **A fire's warmth is stronger (asked for by Block, 2026-12-20: "warming buff from fire is too small").**
  **First draft built on `claude/project-thread-g1jgcg`:**
  - A player feels a fire's heat at `felt_mult` (2) times the air warmth (`data/fire.json`, `Fires.felt_warmth`): up to about 28 degrees beside a well-burning fire of good wood, up from 14, since its heat reaches a body mostly as radiant heat.
    Only players feel the extra; food spoiling, drying racks and room warmth still use the air warmth, so they don't change.
  - Warming back up is faster the warmer you feel: above the temperature you need, `warm_per_hour` (1.5 degrees a game hour) plus `warm_per_c_hour` (0.08) for each degree above it, up to `warm_max_per_hour` (4) (`data/survival.json` body, `Survival.step`).
    Beside a good fire on a cold night that is about 3 to 4 degrees a game hour, instead of 1.5 whatever the fire.
  - **Decided (Block, 2026-12-21):** keep the strength (`felt_mult` 2, Q1100) and the warm-back-up rate (Q1101); widen the reach (Q1102): full warmth to 2 m and fading to nothing at 6 m (`full_radius_m` 2, `radius_m` 6 in `data/fire.json`), embers unchanged; built on main.
- **Fire upkeep that doesn't feel like a chore (asked for by Block, 2026-12-22: "Fire doesn't last long enough"; not an endless fire).**
  Investigated first (`docs/report/2026-12-22-fire-upkeep.md`): a stick or piece of firewood burned about 12 game minutes (24 real seconds) and raw timber 90 (3 real minutes) for birch; embers lasted 1 game hour, then the fire needed relighting from tinder; only the target box showed the wood left.
  **Decided (Block, 2026-12-22, question 2300):** all wood burns twice as long (`hours_per_kg` 1.0 in `data/fire.json`): a birch stick or piece of firewood about 24 game minutes, raw timber 3 game hours.
  **Decided (Block, 2026-12-22, question 2301):** embers last 3 game hours (4.5 on shale paving, 6 on fireclay bricks), and holding left mouse with the wooden spade on embers with ash in the pit banks them: banked embers keep 8 game hours, give about a tenth of a fire's warmth and almost no light, and dry wood put on brings the fire back with no drilling.
  **Decided (Block, 2026-12-22, question 2302):** the fire shows its fuel: the wood drawn in it shrinks as it burns (three looks), its flames and light drop for the last 15 game minutes, players within 12 m are told "The fire is burning low" at 15 game minutes left, and the target box counts wood waiting, says when wind burns it faster, gives the wood's weight and the right embers time on a hearth.
  **Decided (Block, 2026-12-22, question 2303):** Shift with right-click puts the whole stack in hand on a fire; a plain right-click still adds one piece.
  **Built (first draft on main, pull request 495):** all four, with smoke checks in `tests/smoke_fire_upkeep.gd`; design in `docs/design/fire.md`.
  Questions 2300 to 2303 (`docs/questions/q2300-fire-upkeep.md`) are all answered.
- **Flint and pyrite sparks (decided by Block, 2026-12-16):** strike a flint or chert edge against pyrite to throw sparks into tinder or amadou.
  Faster than a drill but needs pyrite, a rarer find (a new stone, found in outcrops).
  It pairs with the amadou ember-catcher (tall grass, PR 19).
  Neanderthals made fire this way about 50,000 years ago: flint hand axes from French sites carry the wear of striking pyrite ([Leiden University](https://www.universiteitleiden.nl/en/news/2018/07/neanderthals-could-make-fire)).
  - **Built (first draft, `Sparks`):** pyrite nodules lie on the bare rock of the limestone hill (see "Ochre and pyrite on stone" below), rarer than ochre, dug with a digging stick (1 nodule; another shows after 30 game days).
    Hold the nodule on the hotbar and hold LMB on laid tinder, carrying a flint or chert striker (sharp flake, nodule, core or hand axe).
    Without amadou, only tinder at least 90% dry catches (dried birch bark or grass): 11 strikes on dry bark, about 4 s against 12 s for a fire drill.
    Carrying amadou, the sparks catch on it first: any tinder, half the strikes, one amadou used.
    The numbers and which items strike are first-draft choices, open to change.
    Still open: whether the striker wears too (now only the pyrite does), and whether sparks onto amadou should also make smouldering amadou to carry.

- **Carrying embers with amadou (from the wild plants Block decided on; see PR #19's "More wild plants"):** horse-hoof fungus grows on birches, mostly dead fallen ones.
  E knocks a bracket off by hand; it doesn't grow back.
  A flake and pounding turn one into 2 amadou.
  Right-click amadou onto a burning or glowing fire and it catches an ember that keeps for 4 game hours in the pack.
  Right-click that onto laid tinder to light the fire without a drill; after its hours it burns out.
  (Built, first draft; numbers in `data/items.json`, rules in `Embers`.) Still open: whether water or rain puts a carried ember out, and whether amadou should also be tinder on its own.

**Tools that need fire** (see "Tool stages")

- **Fire-hardening (decided by Block):** stays in M4, for wooden tools such as digging sticks: a harder, longer-lasting point.
  The fire-hardened spear moved to M4.1, where it's first used, and reuses it (decided by Block).
  - **How (decided by Block):** lay the point on a fire's embers and take it off in time, like cooking; left too long it chars.
  - **Built (first draft, `FireHardening`):** right-click a digging stick onto embers (refused on an open flame; 2 at a time).
    After 10 game minutes the point is hardened: +5 quality (up to its stage ceiling) and 1.5× the durability, and the label says "fire-hardened".
    Past 25 minutes it chars and loses a quarter of its quality.
    If the fire flares up it heats 3× as fast.
    E takes it off; taking it off early keeps the progress.
    Re-edging carves the hardened wood away.
    The numbers are first-draft tuning in `data/fire.json`.
- **Hafting glue (decided by Block):** spruce resin first; birch tar later (see "Stone Age slice features not yet placed in a milestone").
  Gluing is an optional step added to hafting (M3.1 hafting is carve a socket, seat the head, bind with cordage): a properly glued head raises the tool's quality.
  - **Making the glue (decided by Block):** resin scraped off spruces, warmed with wood ash on embers into pitch.
  - **Built (first draft, `Resin`):** hold LMB with a sharp flake on a standing spruce to scrape a lump of resin (4 swings; 3 lumps a tree, and a scraped tree weeps one more every 48 game hours).
    Spruce pitch is a steps recipe on the resin: warm 2 resin by the embers, then stir in 1 wood ash, both needing a burning fire or embers within 2 m of the workpiece (a new `fire` stage flag); it makes 2 pitch.
    The hafted axe has a new optional step between seating and binding: glue the head with 1 pitch, a x1.08 quality modifier.
    Optional steps (a new `optional` stage flag) are skipped when you don't have what they use.
    The amounts, regrowth and bonus are first-draft choices, open to change.
  - **Ochre in the glue (decided by Block).** **Built (first draft):** red ochre seams lie on the bare rock of the limestone hill.
    **Ochre and pyrite on stone (decided by Kyle, 2026-12-28):** both deposits lie on stone, not on the grass round the hill as first built.
    First draft on branch `claude/project-thread-8raihz` (pull request 1048), with voxel models for both from Kyle's art pack; next step: Kyle's look at the flat models, then the save version.
    **Flat to the rock (decided by Kyle, 2026-12-28):** the pack's models were mounds, and Kyle wanted them flatter, so both are now thin patches in the stone, 3 cm high at most, and a dug-out one leaves a faint stain.
    About as many lie on the map as before (densities raised for the smaller ground), and a cave's ochre seams keep off its clay patches.
    They are dug like roots: 2 lumps, and the seam shows more after 20 game days.
    Pound the lumps to ochre powder in the mortar.
    Ochre pitch is spruce resin warmed by the embers with ochre powder stirred in, and it makes 2.
    A gluing step uses ochre pitch first when you carry some, for a x1.12 quality modifier against x1.08 for plain pitch (a new stage key, `alt`).
    The amounts and bonus are first-draft choices, open to change.
- **Stone knife (decided by Block, placed in M4 right after the resin glue by Block):** a sharp flake given a handle.
  Carve a short handle from a stick, cut a slot, seat the flake, glue it if you like, bind it with cordage (sinew later).
  It cuts, carves and (later) butchers faster than a bare flake and lasts longer, and a worn flake can be retouched in the handle or swapped for a new one.
  - **Built (first draft):** a steps recipe on a stick: carve the handle, cut the slot (both with a cutting tool), seat a sharp flake, the optional pitch glue step, bind with cordage.
    The blade keeps the flake's quality (parts: blade 0.6, handle 0.25, binding 0.15).
    It carves 1.3× as fast as a flake (the flake is 1.0), peels bark and shaves kindling in fewer swings, and has 150 uses at quality 50 (a flake has 60).
    A worn knife is laid down like any worn tool: retouch the flake with a hammerstone (a repair, -10% quality), or swap in a new sharp flake (a repair with a new `replace_part` key: the blade takes the new flake's quality, durability is full, and the old glue is lost).
    The speeds and uses are first-draft choices, open to change.
- **Heat-treating chert (placed by Block, 2026-12-16):** bury nodules under a fire pit, burn a hot fire over them, and dig them out the next day.
  Treated stone flakes more easily (fewer fractures, higher knapping quality) and turns glossy and red.
  Builds on the fire pit and knapping.
  Silcrete was heat-treated this way at Pinnacle Point, South Africa, about 164,000 years ago ([ASU](https://news.asu.edu/content/early-modern-humans-use-fire-engineer-tools)).
  - **Built (first draft, `HeatTreating`):** right-click chert nodules or cores onto a bare fire pit to bury them (up to 4).
    A fire over them for 3 game hours treats them (embers count half); after 8 hours with no fire, E on the bare pit digs them out.
    Treated chert has a new `heat_treated` condition: fracture x1.1 (fewer knapping fractures, better edge), toughness x0.9; 10% craze and come out flawed.
    Glossy red appearance waits for item textures.
    The numbers are first-draft choices, open to change.
- **Ochre in hafting glue (decided by Block, 2026-12-16):** red ochre, dug from deposits and ground in the mortar, mixed into the resin pitch gives a stronger glue that is less brittle and holds up in damp (a higher quality bonus than plain pitch).
  Ochre in plant gum made such glue on tools from Sibudu Cave, South Africa, about 70,000 years ago ([Wadley et al. 2009](https://pmc.ncbi.nlm.nih.gov/articles/PMC2700998)).
  Pigments and painting come in M5.

**Foraging** (the food items and eating exist since M3; this puts them in the world)

- **Plants gathered with E:** ramps, dandelion greens and nettle tops, in the damp valley and the meadows.
  They work like the existing nettle patches.
  Nettle patches give fibre today; their tops become food too.
- **Cattail roots at the stream edge.** They need digging, and wading in gets you wet under the M3 wetness rules.
  - **Built (first draft):** cattail stands grow in the shallows at the stream's edge, rooted in the bed under about a block of water, so reaching them means wading in.
    E can't pull them: hold LMB with a digging stick (any tool that loosens) to dig out 2 roots (4 swings with an improvised stick).
    A dug stand grows back in 5 game days.
    Any species in `data/plants.json` with `"dig"` works the same way, so other root plants plug in as data.
- **Acorns gathered under oaks,** then leached in water over game time (like retting) into the existing acorn meal.
  **Leaching (decided by Block):** in a container set in the stream, or faster by boiling.
  - **Built (first draft):** acorns lie under oaks (a plant species `oak_acorns`, `where: under_oak`, within 3 blocks of an oak).
    E gathers 6, and more fall after 10 game days (seasons aren't modelled yet).
    Raw acorns are refused as too bitter.
    To leach them in the stream, right-click the water with a full bark tub: it is set on the bed in the shallows, and acorns in it become acorn meal after 36 game hours.
    A tub in the stream takes only acorns.
    Boiling them in a pot or tub works in 60 game minutes of boiling (a new per-item `boil_minutes`).
    Acorns keep about three months.
    The counts and times are first-draft choices, open to change.
- **Mortar and pestle (decided by Block: an early mortar in M4 foraging that grinds acorns and dried cattail roots).**
  - **Built (first draft, `Mortars`):** a stone mortar is a steps recipe on a hammerstone: peck a hollow with another hammerstone, then grind it smooth.
    Right-click it onto the ground to set it down, put up to 4 portions of acorns or dried cattail roots in the hollow, and hold LMB with a hammerstone as the pestle (it wears).
    Every 6 pounds (acorns) or 5 (cattail) grind one portion.
    Acorns become ground acorns, which leach in 12 game hours in the stream or 30 minutes of boiling, against 36 hours and 60 minutes for whole acorns.
    Dried cattail roots become cattail flour, which keeps about three months.
    Following Block's list of what flour and meal are for, cattail flour and acorn meal bake into flatbread on a fire and boil into gruel.
    Mixing dough with water waits for bowls.
    Grinding counts, times and food values are first-draft choices, open to change.
    First draft on main (pull request 609; Block, 2026-12-23 material-loss audit): refuse grinding fully rotten stock, leave it available to recover, and avoid wearing the tool; next the playtest.
  - **Built (first draft):** wild plants are data in `data/plants.json` ("species": name, where it grows, density, regrow days, what E gives), so more species plug in as entries.
    Ramps grow in the damp valley among the nettles (3 per patch), dandelions in the open meadows (3 greens), and nettle patches now give 2 nettle tops with their 4 stalks.
    Raw nettle tops sting and must be boiled (new item key `eat_refuse`).
    Counts and densities are first-draft choices, open to change.
- **Regrowth:** picked patches come back over game days. Nettle patches don't regrow yet either; they will.
  - **Built (first draft):** a picked patch stays in the world, low and dull, and grows back after its species' regrow days (nettle 4, ramps 3, dandelion 2), checked with curing.
    What didn't fit in the pack stays on the plant.
    Stone Age farming (tending and replanting wild patches) builds on this; see "Farming and husbandry" under "Tool stages".
- **Spoilage** comes with foraging (decided by Block; see "Spoilage and preservation" under "Tool stages").
- **Fish and small game** moved to their own milestone, M4.1 (decided by Block).
- **An early mortar and pestle (Stone Age, decided by Block; in M4 with foraging, decided by Block).** A hollowed stone or a flat grinding stone with a hand-held pounding or rubbing stone, picked to shape or pecked with the hammerstone; a wooden mortar from a hollowed log is another Stone Age form.
  It grinds foraged food into meal or flour, such as acorns (before leaching into the existing acorn meal) and dried cattail roots.
  Grinding stones from Bilancino II (Italy), Kostenki 16 (Russia) and Pavlov VI (Czech Republic), about 30,000 years old, carry starch mainly from cattails and ferns ground into flour ([Revedin et al. 2010, PNAS](https://pubmed.ncbi.nlm.nih.gov/20956317/); [CBS News summary](https://www.cbsnews.com/news/stone-age-menu-featured-flour-from-wild-grains)).
  Dried flour stores longer than fresh roots, which ties into spoilage.
  What else it grinds (pigments, salt, crushed grog for M8 fireclay), is still open.
  - **What flour and meal are for (decided by Block),** each after a real use:
    - **Flatbread:** flour and water make dough, baked on embers or a hot stone.
      The oldest known bread, from Shubayqa 1 in Jordan, is about 14,400 years old, older than farming: wild barley, einkorn and oat ground, sieved and kneaded before cooking ([UCL](https://www.ucl.ac.uk/news/2018/jul/bread-predates-agriculture-4000-years)).
    - **Gruel, porridge or mush:** meal boiled in the bark pot or by hot-stone boiling.
      Filling, wet and starchy (the carbs nutrient).
      California peoples made coast live oak acorns into gruel ([Bay Nature](https://baynature.org/article/traditional-modern-methods-acorn-preparation/)).
    - **Acorn bread and pancakes:** acorns cracked with the hammerstone, leached of their bitter tannins (the leaching already decided under Foraging), then pounded to flour in the mortar.
      Valley oak acorns went into bread and pancakes (same source).
    - **Storage food:** dried flour and whole acorns spoil slowly, so they are winter food.
      Ground cattail and fern roots made a dried flour that could be stored and cooked later, about 30,000 years ago, and stored acorns kept for up to a decade because their tannins preserve them.
    - **Later, with stews:** meal thickens stews (stews already come later; see "Boiled foods" under M4 Fire).
      Mesolithic pots show plant foods cooked together with fish ([University of York, 2026](https://www.york.ac.uk/archaeology/about/news/2026/bioarchaeological-research-mesolithic-cuisine/)).
- **Grass or cattail-leaf twine** (Stage 0 cordage; placed in M4 by Block, 2026-12-16): quick, weak, rots fast.
  (Tall grass, PR 19, makes the first grass twine.)

**Tall grass (asked for by Block)**

Growing grass on top of grass blocks, harvested as a crafting resource.
First draft built on its own branch (numbers in `data/plants.json`, rules in `TallGrass`); every choice below that Block hasn't confirmed is provisional and listed under "Open questions".

- **Where it grows (asked for by Block):** on top of grass blocks.
  As built, on every exposed grass block except a seeded share of bare turf (70% carry it).
  Not entities: only pulled stands are saved.
  Digging the grass top away removes the stand.
  - **Patchier and more random (asked for by Block, 2026-12-18):** "tall grass should spread more across single blocks and density should be more random".
    **First draft built** on `claude/project-thread-s3wlha`: the share of grass blocks carrying a stand now has two layers, wide swaths (`patch_m` 22, `patchiness` 0.8) and small clumps and gaps a few metres across inside them (`fine_m` 6, `fine_swing` 0.6), around a mean of about 60% (was about 70%, almost all between 50% and 90%).
    So some ground is thick, a good share is thin with lone tufts on single blocks, and some is near bare.
    Each stand's clump was first sized and placed by its ground (`TallGrass.fill_at`, `fill_min`, `fill_jitter`): full clumps on thick ground, smaller off-centre tufts on thin ground.
    Since question 461 (Kyle's choice, agreed by Block, 2026-12-18) every clump is full-size and centred, so grass reaches its neighbours and the patchiness comes only from bare blocks.
    Read as both: more scattered single-block stands, and less even coverage.
    Mean raised back to about 70% by Kyle (2026-12-18, question 460).
  - **Scattered tufts, sparse stretches and gradual thinning (asked for by Block, 2026-12-20):** "Tall grass needs to spread more across a block not be so tightly grouped, heights and density should vary to avoid looking copy and pasted"; after the first preview "the placement is too uniform it looks too unnatural, with the next preview try to keep it's effects on graphics minimal"; after the second "We need some more sparse areas, as well as another transition from one block to the next".
    **First draft built** on `claude/project-thread-i4ufcs` (`GrassTufts`, `TallGrass.thick_at` and `height_at`, `tufts` in `data/plants.json`), replacing the earlier attempt on `claude/project-thread-vdv4n4` (pull request 327, not merged; its questions 1190 to 1192 are withdrawn).
    A stand is drawn as one to three small tufts cut from its clump, on spots that ignore the block grid, each turned, sized and leaning its own way; thin ground shows one short tuft and thick ground three tall ones, with sparse stretches over about 30% of the land that ease in over a few blocks.
    "Another transition from one block to the next" is read as: grass should carry across block borders and step down gradually from thick to thin to bare. Block hasn't confirmed that reading yet.
    Only the drawing changed: which blocks carry a stand (about 70%, Kyle, question 460), yields and regrowth are as before.
    It draws less than the whole clumps did (15% fewer draw calls, 16% fewer triangles at six measured spots).
  - **Grass drawn twice as far (asked for by Block, 2026-12-20):** "Can we render distant grass more without hurting fps".
    **Built** on `claude/project-thread-i4ufcs`: grass reaches 92 m where it reached 46 m, the far part drawn as one light tuft a stand in tiles shared by four chunk columns, for 4% fewer draw calls than the tufts at 46 m (19% fewer than the whole clumps before) and no more main-thread time while walking.
    This goes past Block's own answer to question 890 (keep 34 to 46 m), on his later ask; the reach and the hand-over distance are open as questions 1274 and 1275.
  - **Fewer grass triangles sent to the graphics card (asked for by Block, 2026-12-21):** "The earlier census showed grass as the biggest triangle load", "A lighter far-grass version hasn't been built".
    Measured first: the distant tufts were already light, and the load was near the player, where each detail level was sent every tuft of its chunk column and the shader threw away those it didn't draw.
    **Built** on `claude/project-thread-wobyem` (pull request 357): each detail level is sent only the 4 m cells it can draw, and the full-detail tufts share their corners.
    At six measured spots 3.35 million triangles are sent where 5.41 million were and 6.7 million vertices where 13.7 million were; what is drawn is the same to the pixel (1.25 million triangles).
    **Measured by Block (F10 benchmark, 2026-12-21, High):** triangles a frame 12.3 million to 6.4 million and graphics card time 10.1 ms to 5.5 ms since his run the day before (together with the baked far tree views), but the frame rate is the same, about 38 a second, because the main thread's draw step (20 ms) holds it, not the graphics card.
    Moving the detail hand-overs nearer is open as question 1380; that run gives no reason to.
  - **Darker tall grass (asked for by Block, 2026-12-21):** "tall grass needs to be darker so the color matches the grass block better".
    **Built** on `claude/project-thread-wobyem`: one multiplier on the grass's colour (`tone` in `data/plants.json`, 0.6), near and far.
    **Decided by Block (2026-12-21, question 1385):** 0.6 of the art's brightness, which leaves the grass a touch lighter than the ground (he picked it from previews of 0.75, 0.6 and 0.5, in the project files under `grass-tone/`).
  - **Every tuft its own shape and green (asked for by Kyle, 2026-12-23):** "the grass on top of the grass blocks need more models, they look all the same".
    A chunk column drew each of the four clump shapes as one tuft mesh, so every tuft of a shape within 16 m was the same blades turned and sized.
    **Decided by Kyle (2026-12-23, from previews in the project files under `grass-tufts/`):** look B, each tuft curled, fanned, squashed and bowed its own way in the shader, with its own warmer or cooler green and some paler tips; no new meshes or draw calls.
    First draft on main (pull request 540); not tried on a real graphics card yet.
    Drawing two or three different tuft meshes per column as well was offered and not picked, because it costs draw calls.
  - **Grass distance option (decided by Block, 2026-12-21, question 1274):** a Graphics option, 46, 70 or 92 m, so a weaker card can pull the grass in; 92 m stays the High default.
    **Built** on `claude/project-thread-wobyem` (`GameSettings` `grass_m`, `TallGrassView.reach_for`); Low uses 24 m and Medium 92 m since the Low preset trims (Block, question 1611, 2026-12-21; the option gained an Off step).
  - **Grass gives way round low plants (decided by Block, 2026-12-21, question 1150):** grass on the eight blocks around a low plant is drawn shorter and sparser; looks only, it can still be cut.
    **Built** on `claude/project-thread-wobyem` (`give_way` in `data/plants.json`, `TallGrass.gives_way_to`); which things count as low plants and how strongly the grass gives way are open as question 1381 (previews in the project files, `grass-give-way/`).
    **Measured by Block (F10 benchmark, 2026-12-21, High):** grass out to 92 m costs next to nothing on his PC (25.8 ms a frame at 92 m, 25.8 at 70 m, 25.3 at 46 m), which was the check still owed from question 1274.
    The tufts stand off the block's middle, which changes how question 461's centred clumps look (Kyle's choice): open as question 1193 until Kyle agrees; `tufts` 1 on every model with `seeded_tufts` 1 and `seeded_every` 1 draws one whole clump in the middle of its block again.
    Block on the previews (2026-12-20): "That looks great, we can push for now and change after a playtest", so it goes in as built and is tuned after he has played with it.
    Open: questions 1270 to 1273.
  - **Thinner far grass and a 128 m grass distance (asked for by Kyle, 2026-12-21; built as a first draft, branch `claude/project-thread-m7ehf8`):** Kyle asked how grass could be drawn further without costing frames and picked four ways: no shadows on far grass, a dithered edge, small see-through edges, and thinning with distance with the kept clumps wider.
    The first three were already in the game; thinning is built: past 40 m fewer of the distant tufts are drawn, down to a quarter at 128 m, each kept one wider, and a far tile is sent only the tufts it can show.
    Grass distance gained a 128 m choice; 92 m stays the default and what High uses (Block's answer to question 1274 stands).
    Measured headless at six spots: 128 m sends 2% fewer draw calls and 4% more triangles than 92 m did before, and 92 m itself got 8% fewer draw calls.
    Design in `docs/design/tall-grass.md`; open: questions 1630 to 1632 (how strongly to thin, whether High should use 128 m, and Kyle's F10 run on his card).
  - **Grass distance out to 256 m for fast cards (asked for by Kyle, 2026-12-22: "for higher end cards we should make the grass spawn out farther"; first draft, branch `claude/project-thread-veh9p1`):** the Grass distance option gains 160, 192 and 256 m, as choices a player with a fast card picks; 92 m stays the default and what High uses (Block's answers to questions 1274 and 1631 stand).
    It followed a friend's F10 runs on an RTX 4070 (Medium and maxed settings, `docs/benchmarks/coodyyy-pc/`), where the grass distance rows were within 2 FPS of each other.
    Past 128 m the distant tufts keep the quarter share they thin to there; the reach also stays 16 m inside the view distance, so 256 m needs a view of 272 m or more (High's 300 m).
    Measured headless at three spots on High: 256 m sends 26% more grass triangles and 47% more grass draw calls than 92 m (about 90 more), and the grass step walking took 2.0 ms a frame instead of 1.3 on a 4-core CI machine.
    Open: questions 1633 and 1634 (thinning past 128 m, and an F10 run at 256 m on a fast card).
    Grass distance is a slider (asked for by Kyle, 2026-12-23): Off, then 24 to 256 m in 2 m steps, applied when the player presses Apply or leaves the menu, so dragging it doesn't lag the game.
  - **By light and water (answered by Block, 2026-12-17, question 24):** grass grows thinner under tree crowns (the share x0.3 within 3.5 m of a generated tree, fading out) and thicker on open damp ground (up to +0.2 near water).
    **First draft built** on `claude/answers-grass` (`TallGrass.site_density`, `canopy`; `shade` and `damp` in `data/plants.json`).
    Shade follows the trees the world was generated with, so felling doesn't change it yet.
    Hay-style drying stays open until weather exists.
- **Harvesting (asked for by Block):** E on the grass block pulls the stand by hand and gives fresh **cut grass** (3 from a full stand). The grass block stays.
  - **Cutting with a sharp edge (answered by Block, 2026-12-17, question 22):** holding a flake, knife or hand axe (any tool that carves) cuts the stand at the base for 5 and wears the tool.
    **First draft built** on `claude/answers-grass` (`cut` in `data/plants.json`, `TallGrass.cuts_with`).
    Gathering grass is instant either way, so the "quicker" part has nothing to shorten yet; a sickle comes later.
    The sickle (chosen by Block, 2026-12-22; first draft on main, pull request 450) cuts like a flake and takes the stands on either side in the same stroke (question 2040).
- **Growing back:** a pulled stand grows back over game time (provisionally 3 game days), drawn shorter while it does; it can be pulled again once half grown, for fewer handfuls.
  This is the first built case of the foraging "Regrowth" bullet above.
  - **Overuse (answered by Block, 2026-12-17, question 21):** each pull before a stand has fully grown back makes it 50% slower to come again, and the fourth such pull kills it back to bare dirt (grass can creep back over it, `PlantSpread`).
    A stand left to grow back fully recovers.
    **First draft built** on `claude/answers-grass` (`overuse` in `data/plants.json`, the grass state's `strain`).
- **What it crafts into (asked for by Block: a crafting resource):**
  - **Grass twine:** the Stage 0 "grass or cattail-leaf twine" from "Cordage", moved here from the not-yet-placed list.
    It is cordage with a grass part: weak and quick to rot (low tensile and decay resistance), so nettle cordage beats it.
  - **Tinder bundle from grass (decided by Block):** dried grass is good tinder, fresh grass poor (dryness in `data/fire.json`).
  - Fresh grass dries ("retted and dried", the built fibre rule) lying on the ground for a game day, like nettle stalks.
  - **Wrapping food for cooking (decided by Block):** grass around food roasted on embers or in a pit. Comes with M4's fire cooking. Not built.
- **Every use of cut grass, by milestone (decided by Block, from a brainstorm with Claude).** Each is also listed in its milestone.
  How each one works is still open, and is decided when it is built.
  - **M4:** grass twine (built), tinder (built), wrapping food for cooking.
  - **M4.1:** stuffing for clothing and footwear (insulation); a grass broom or brush for cleaning hides; green grass for smudge fires that smoke hides and fish and keep insects off.
  - **M5:** thatch bundles for roofs; grass bedding; woven grass mats for floors, doorways and windbreak panels; chopped grass as temper in mudbrick, cob and daub.
  - **Stone Age, not yet placed:** coiled or woven grass baskets; mulch, compost, animal feed and hay for farming and husbandry.
  - **M8:** packing for pottery; quick fuel for pit firing; straw-tempered linings for furnaces.
  - **Later ages:** straw-tempered bloomery linings (Iron); paper-like grass fibre (Industry).
- **Art:** clumps of blade triangles in the texture style guide's olive, drawn near the player. The textures thread may replace them with textured cards.

**Plant growth stages and natural spread (asked for by Block, 2026-12-16)**

Block asked for grass and the other plants to have several looks and growth stages, and to be spread out the way they grow in nature, for a livelier, more realistic world; and for cattails to grow 2 to 3 m tall and flower only once they pass 2 m.
First draft built (rules in `PlantGrowth` and `PlantPlacement`, numbers in `data/plants.json`); the numbers and stage lists are first-draft choices, open to change.

- **Growth stages:** every wild plant patch grows over game time from when it was picked (or sown young by world generation) through its stages: nettle, ramps, reeds and rushes young, grown, flowering; dandelion young, grown, flowering, seeding; cattail shoot, young, grown, flowering; hazel and willow coppice cut, young, grown.
  It grows taller as it goes.
  It can be gathered once grown, so regrow times are unchanged.
  Sphagnum and acorns have looks but no stages; ochre and pyrite are either whole or dug out.
- **Until seasons exist:** a grown patch goes round its later stages (flowering, seeding, back to plain leaf) every couple of weeks of game time (`cycle`); **with seasons built (first draft), the months drive it instead:** a grown patch shows flowering or seeding only in its months (`months` in `data/climate.json` "plants", or a species' own), otherwise plain leaf; growth stops in winter.
  A fixed climate (tests) keeps the old cycle (question 66).
- **A new world** starts with a mix: about a fifth of patches young (not yet ready to gather), the rest grown and at different points of their cycle.
- **Young greens (answered by Block, 2026-12-17, question 67):** E on a young nettle, dandelion or ramps patch picks 1 tender nettle top, dandelion green or ramp (no stalks or roots), and the patch grows back from the start; other young plants still give nothing.
  **First draft built** on `claude/answers-grass` (`young_gives` in `data/plants.json`, `Gathering._gather_young`).
- **Cattails (decided by Block):** each stand grows to its own height between 2 and 3 m, and flowers (the brown spike) only once it is past 2 m.
  Its roots can be dug once it is grown, before it reaches full height (about two thirds of it).
- **Looks (decided by Block: several models):** two look variants per stage for every plant (sprites `plant.<species>_<stage>` in `data/textures.json`, generator `plants_stages.py`), with size and tint varying per stand.
  Tall grass has four clump shapes (meadow, fine, tussock, short turf), each growing in its own patches, and seed heads on a share of full stands.
- **Natural spread at generation (decided by Block):** plants grow in colonies and clumps instead of one per 7-block cell: a smooth patch field per species says where its colonies are (`patch_m`, `patch_cover`), and each patch brings a clump of stands around it (`cluster`).
  Nettles and ramps grow in colonies, cattails, reeds and rushes in dense stands with gaps, dandelions scattered in small groups.
  The total number of patches stays about the same.
  Tall grass grows in swaths: about 70% of grass blocks on average, thick in some places and thin in others, with short turf where it's thin (this answers the patchiness part of question 24).
  Made patchier and more random by Block's request of 2026-12-18 (see "Tall grass" above): with clumps, gaps and lone tufts, about 70% on average again (Kyle, question 460).
- **Spreading during play (decided by Block, 2026-12-16; first draft, `PlantSpread`):** every 6 game hours, grown patches within 96 m of a player may seed a new young stand nearby (each species' `spread`: chance per game day, reach, and a crowding limit), on the same kind of ground as the parent (grass, clay, or the shallows a block deep for cattails, at about the same distance from water for shore plants).
  Nettles, cattails and reeds spread fastest; ramps, rushes, sphagnum and willow slower; hazel very slowly; acorns, ochre and pyrite don't spread.
  At most 1,500 spread-born stands exist, so saves stay small.
  Bare dirt the player opened up next to grass turns back into grass (a quarter chance per game day), and laid cut sod roots into grass after 3 game days; tall grass then grows in from nothing.
  Only ground the player has edited is watched, so the generated world doesn't change by itself.
- **Pulling plants up by the roots (decided by Kyle, 2026-12-20):** a wild plant can be pulled up and gone for good, so picked plants don't leave roots that can never be cleared.
  Kyle found picked mullein roots couldn't be broken, and asked for the other plants to work the same way.
  **First draft built** (`Uprooting`, `uproot` per species in `data/plants.json`): hold the left mouse button on a wild plant; soft plants come up by hand in 1 to 3 pulls, cattail rhizomes and cut hazel or willow stools need a digging stick (they are still dug or cut first as before).
  What is still on the plant comes up with it (into the pack, the rest dropped where it grew); shellfish, nests, acorns and seams aren't plants and stay as they were; crops on a plot are harvested, not pulled.
  The pull counts are first-draft choices, open to change.
  The numbers are first-draft tuning in `data/plants.json`.
- **Status for whoever picks this up:** done and tested (smoke checks under "plant growth stages"): stages (merged in PR 63), cattail heights, look variants, clumped placement, grass swaths and clump shapes.
  Spreading during play is built too, in the follow-up pull request after PR 63 (smoke checks "grown plants near the player seed new stands" and "bare dirt beside grass turns to grass").
  Not done: the answers to questions 66 and 67, and an in-game screenshot check of the new looks (only the sprite sheet and layout map were previewed).
  Art is redrawn with `plants_stages.py` from the project's texture generator folder (Block has it).

**Trails from packed ground (asked for by Block, 2026-12-16)**

Block asked for ground that packs down into trails where the player or animals pass again and again.
**Block's rule (2026-12-16): wearing a trail is a very slow mechanic; the first couple of stages come relatively quickly, and each later stage takes far longer (exponentially slower).** First draft, `Trails` (numbers in the `trails` section of `data/plants.json`, all open: question 75):

- **Wear:** each time a walker steps onto another block whose top is soil (grass, dirt, cut dirt or cut sod) with open air above, that column gains the walker's wear: the player 1, a wolf 0.4, a hare 0.1, a grouse 0.05 (fish none).
  Jumps, swimming and steps on stone, sand, gravel or placed pieces leave nothing.
  Wear fades by 1 a game day and stops at 300, so a path walked once a day holds its stage.
- **Stages, each about seven times the walking of the one before:**
  - **Trodden (3 passes; the trampling part of question 21):** the tall grass on the column is trodden flat (its stand starts regrowing from nothing) and kept short while the path is used; grass doesn't creep back onto bare dirt there either (`PlantSpread` asks `Trails.holds`).
  - **Bare (20 passes):** the grass is worn off and the top block becomes dirt.
  - **Packed (150 passes):** the top becomes **packed earth**, a new block: harder to loosen than grass (toughness 1.6 against 1.2) and loosened into ordinary loose dirt; nothing roots on it, since plants spread only onto the same kind of ground.
    Texture: `packed_earth_1` and `_2` on top, dirt on the sides, made by `packed_earth.py` in the project's texture generator folder.
- **Fading:** checked at most once a game hour from `cure_now`.
  Packed earth whose wear falls below the bare stage loosens back into dirt; once wear is below the trodden stage, grass creeps back over the dirt from the edges as it does onto any bare ground.
  A trail walked to the cap takes about nine game months unused to lose its packed earth, and close to a year before grass starts creeping back.
- **State:** the authority's `trails` dict (`wear`: column to [wear, game hour], `fade_h`), saved (save version 18).
  The player's moves reach it through `update_player_position`, animals' through `Animals._move`.
- **Block's answers (2026-12-17), first draft built on `claude/answers-trails`:**
  - **Numbers (question 75):** trodden at 5 passes, bare at 50, packed at 300; wear is capped at 450 so a packed trail holds; fading stays 1 a game day.
    Deer and boar wear 0.6, roe deer 0.3, beaver 0.2, fox 0.15, geese 0.1, ducks 0.05.
  - **Game trails (question 76):** once per world (`Trails.seed_game_trails`, run from the first fade, also for older saves), trails are laid from points spread over dry land 14-60 from water, each following the distance-to-water field down to the bank; each soil column gets wear 150 (bare earth).
    Land animals keep to habitual routes (`Animals.route_goal`, `routes` in `data/animals.json`): 60% of the time they walk 6 m legs toward water, then back toward cover, picking the step nearest their aim and pulled toward worn trail ground, so their walks fall into the same lines.
    Since the repository review (2026-12-18, asked for by Block): game trails are laid one active-area cell a frame (`Trails.seed_some`; laying every cell in reach at once froze the game for 1.3 s), without marking chunks as changed by a player (they had put 132 untouched chunks into a new game's first save and kept them loaded), and laid again when the generator fills a column (`Trails.restamp`); grass creeping back over a faded trail doesn't mark the chunk either (the smoke run's world went from 784 edited chunks to 90).
  - **What a trail does (question 77):** walking speed x1.04 trodden, x1.08 bare, x1.12 packed, and x0.85 pushing through a tall grass stand at least 60% grown (`Trails.ground_speed`, in `GameAuthority.speed_factor`).
    Not built: mud and puddles on packed ground (wait for weather), and M5 tamping (it will make the same packed earth block).
  - **Other ground (question 78):** flat sand takes tracks: wear 0.3 (one player step) churns the top into loose sand, which smooths back to sand as wear fades (`tracks`).
    Clay packs into packed earth and loosens back into clay (`was`).
    Gravel never wears.
    A trodden column tramples nettle, dandelion, ramps, rushes and sphagnum patches and seedlings: they grow over as if picked (`Trails.trample`), and plants don't spread onto or from a walked trail.
    Snow tracks wait for snow.
- **Own looks for every stage (asked for by Block, 2026-12-20: "Trampled paths should have a unique texture not the same as just plain dirt", paths from walking and animal trails should look more natural in the open world):** built on main.
  Trodden ground becomes `trodden_grass` (grass pressed flat, blades lying down, bits of earth showing), bare ground becomes `trail_earth` (dusty compacted earth, lighter and greyer than dug dirt, few pebbles, faint hoof and foot prints) from grass, sod or dirt alike, and packed earth is redrawn as a pale, hard crust; game trails are laid as trail earth.
  Where tops of different wear meet, the edge frays across block borders instead of stopping square (`worn` in `blocks.json`, `ChunkMesher._edge_code`, `path_edge` in `blocks.gdshader`), at no extra draw calls.
  Fading: packed earth loosens into trail earth, trodden grass springs back to grass below the trodden stage, and grass creeps back over unused trail earth.
  Block approved the look from the previews (2026-12-20), with trodden grass kept subtle (question 1220).
  Textures from `tools/ground/trail_textures.py`, previews in `trail-look/` in the project files; open questions 1221 to 1223.
  Block answered on 2026-12-21: edges also fray across half-metre steps (question 1221, built on main) and trail tops turn along the path (question 1223, accepting seams at bends).
  The turning is built in the mesher and block shader (`ChunkMesher.TURN_CODE`); the directional art (prints, streaks and blades along east-west, drawn by `tools/ground/trail_textures.py`) was approved by Block on 2026-12-21 from `previews/trail-direction/` and is in.
  Path sides (asked for by Kyle, 2026-12-22: the side of a path block at a step was plain dark dirt with a hard edge, unlike grass with its fringe; Kyle picked the worn fringe from three options, in-game previews in `path-edges/` in the project files): trail earth's sides show a band of the path's paler earth along the top, a few roots and a sparse strip of dry, flattened grass over the lip, and packed earth's sides a thin pale crust with pebbles pressed in, no grass.
  Side textures only (`trail_earth_side_*`, `packed_earth_side_*`, drawn by `tools/ground/trail_side_textures.py`), no shader change; trodden grass keeps the grass side.
  Corner joints (decided by Block, 2026-12-22, question 2060, from the diagonal path check): a path one block wide whose tops meet only at a corner (every diagonal stretch of a game trail) drew as patches touching at points, so the path now runs on across such a corner in a band about 0.84 m wide, worked out in the block shader (`BRIDGE_HW`); built on main, previews in `diagonal-paths/` in the project files.
  Inside corners of bends and staircases are cut too (decided by Block, 2026-12-22, question 2061 (b); `BEND_CUT` 0.55 m), and the band stays 0.42 m either side (question 2062 (a)).
  The same branch lets a top at a chunk's corner see its diagonal neighbour (the mesh snapshot carries the diagonal chunks' edge columns), which the path edges and the diagonal drawing missed there before.
- **Status for whoever picks this up:** built on main (PR 76, after plant spread in PR 71).
  Smoke checks under "trails from packed ground".
  Not done: the answers to questions 75 to 78, and an in-game look at a real trail (only the texture sheet was previewed).
  Animals wander at random today, so they wear trails only where they happen to cross the same ground; game trails wait on question 76.

**More wild plants (decided by Block, from a brainstorm with Claude)**

All of these are to be built, each in the milestone below and each tied to a system that is already planned.
How each one works is decided when it is built.
The plants the roadmap already had (nettle, ramps, dandelion, cattail, acorns, and willow, hazel and basswood for cordage) are unchanged.

- **M4, foraging food (wild berries built 2026-12-21, see the next bullet):** wild berries (raspberry, blackberry, elderberry) at forest edges, ripening by season once seasons exist and dried on the drying rack; hazelnuts and beechnuts, which keep well against spoilage; wild onion, wild garlic and burdock root, dug with a digging stick like cattail roots; cattail pollen and shoots as more uses of cattail; pine needle tea, brewed by boiling, for the greens nutrient.
- **Wild berries (built as a first draft, asked for by Block, 2026-12-21: "Add berry bushes"; first draft on main, pull request 365, branch `claude/project-thread-fi8lx6`):** raspberry canes (grass near trees), blackberry brambles (damp valley ground) and elder shrubs (stream banks) as wild plant patches that ripen by season (`gives_stage`: E takes fruit only in the fruiting months, and a picked bush keeps its size, `picked_keeps`), their berries eaten fresh, dried on the rack (`berries_dried`) or, for elderberries, boiled (raw ones make you ill).
  Voxel plant models for every stage (young, mature, flowering, fruiting, bare in winter), icons and ground models for the six new items, a field guide section.
  Design: `docs/design/berry-bushes.md`; report: `docs/report/2026-12-21-berry-bushes.md`; open questions 1460 to 1466 (`docs/questions/q1460-berry-bushes.md`): thorns, animals eating berries, next fruits, jam and dye, elderflower, replanting, numbers.
  Art looked at and approved by Block (2026-12-21), both looks of each stage in use (each stand picks one by where it grows).
- **Berry juice (decided by Block, question 1495, 2026-12-21: mash, then strain):** berries pounded in the mortar into mash, squeezed through a cloth or grass basket into a set-down container, giving juice and pulp; juice ferments into berry wine, which sours; elderberry juice is unsafe until boiled.
  Built on its own branch (`Juicing`; `docs/design/juicing.md`; report `docs/report/2026-12-21-juicing.md`); open questions 1496 to 1499 (`docs/questions/q1495-juicing.md`).
- **Juice press (asked for by Block, 2026-12-21: "a mechanical juice press, not with water wheel or windmill just a screw press style that you turn the crank on"; Block chose after copper tools, question 1500):** a hand-cranked screw press that squeezes berry mash into its trough, giving more juice than a cloth.
  Built on the juicing branch (`JuicePress`, `PressVoxels`); open questions 1501 to 1503 (`docs/questions/q1500-juice-press.md`); Block approved the press and juicing art (2026-12-21: "That will work"), with the bark pail made darker at his ask; the press shows its icon's browns once the shared placed-piece colour fix lands.
  First draft on main (pull request 608; Block, 2026-12-23 material-loss audit): refuse a pressing that cannot fit or would overwrite a different liquid, keep interrupted work and recover only the unpressed stock that does not already fit in the player's inventory; next the playtest.
- **Oil seeds in the press (decided by Block, 2026-12-21: question 1501 (c), the press also squeezes apples and other fruit when they come, and oil seeds: flax into linseed oil, beech nuts):**
  Built on main (`Juicing.takes`/`pressable`, `JuicePress`; `docs/design/juicing.md`): flax seed pressed in threes into linseed oil and a seed cake, the oil burning in a set-down lamp like rendered fat.
  Not built: apples and cider (no fruit trees yet; the press takes any item with `strains_into`), beech nuts (no beech trees yet), oil as a paint binder or wood finish.
  Decided by Block (2026-12-21, `docs/questions/q1756-oil-seeds.md`): beech trees and their nuts come with the next tree pass (question 1756).
  Decided by Block (2026-12-21) and built on main: linseed oil is also a wood and tool finish against rot and wet (question 1757: `WoodFinish`, oiled wooden and hafted tools wear slower for a while; wooden tools only, Block, question 1880 (b)); a flax plot gives 10 seed back, enough for a lamp's worth of oil and one to sow (question 1758); seed cake is also feed for kept goats and sheep (question 1759).
  Not built: a finish for weirs, posts, walls and roofs, which waits for a rot system (Block, question 1880 (b)).
- **Stained and dyed cloth (decided by Block, 2026-12-21: question 1496, straining stains the cloth red or purple, which counts as a dyed cloth; questions 1463 and 1497 (c), berry juice as a cloth dye and a paint, and jam):**
  Built on main (`Dyes`; `docs/design/dyes.md`): straining mash through a cloth stains it, and cloth and cloth garments dipped in a set-down vessel of berry juice come out dyed; both show in the icon, on the ground and worn.
  Open questions 1750 to 1752 (`docs/questions/q1750-dyes.md`).
- **Berry paint, jam and berry mead (decided by Block, 2026-12-21: question 1463 (c), jam and berry mead later and berry juice as a pigment; question 1497 (c), dye and paint, and juice boiled down with honey into a jam that keeps):**
  Built on main (`BerryMead`; `docs/design/juicing.md`): berry and elderberry pulp smeared on a block face paints a crimson or purple mark that fades and washes off like water paint; mash worked beside a fire with honey, a comb or birch syrup makes jam that keeps for months; liquid honey stirred into berry juice makes honeyed juice that ferments into berry mead.
  Open questions 1753 to 1755 (`docs/questions/q1753-berry-preserves.md`).
  Waits on Block's look at the mash and pulp icons before the pull request is marked ready.
- **M4, fire:** horse-hoof fungus (amadou) from birches, an ember-catching tinder that can also carry an ember to a new fire; milkweed fluff, mullein leaves and shredded cedar or juniper bark as tinder, like birch bark; spruce and pine resin mixed with charcoal and grass into pitch, to waterproof bark containers (resin glue is already in "Tools that need fire").
- **Cordage, Stages 1–2:** dogbane or milkweed stem fibre, the strongest plant cordage, a step up from nettle; wild flax, retted like nettle, which later leads to linen for the deferred clothing system (see "Cordage").
- **M4.1, hide work:** oak galls and oak bark tannin for tanning leather, beside brain tanning.
- **M5, building:** reeds and rushes at the stream, with grass, for thatch, mats and baskets; sphagnum moss to chink gaps between logs in walls; clubmoss and bracken fern as bedding and thatch; mullein stalks dipped in fat or resin as torches, and rush lights (rush pith soaked in fat), for M5 lighting.
- **Farming:** bracken ash as fertilizer, beside wood ash.
- **Early healing remedies (asked for by Block, 2026-12-17/18): first draft built on `claude/project-thread-mz7jq9`.** Block chose **remedies only**: no new injuries (no bleeding or wound states); each remedy gives health back faster than resting.
  **Timing (decided by Block):** quick items give less health over 1 to 2 real seconds, slower items give more over 30 seconds to a minute (in game time: 1 game minute, and 10 to 30 game minutes).
  Built (`Remedies`, items with a `remedy` block in `data/items.json`, numbers in `data/survival.json` "remedies"): **yarrow** (new meadow plant, white flat-topped flowers) and **broadleaf plantain** (new plant on damp grass near water) give leaves that are quick poultices (8 and 6 health in a moment); a **moss dressing** (2 sphagnum, 1 cordage) gives 25 over about 40 seconds; a **resin salve** (spruce resin warmed with fat or tallow by a fire) gives 35 over about a minute; better-made dressings and salves give a little more (quality x0.8 to x1.2), and at most 50 health can be waiting at once.
  **Willow bark** (2 more with every willow cut) is chewed to ease the Unwell and Sick penalties for 8 game hours, never Gravely ill and without healing.
  **Willow bark tea** (Block, question 271): willow bark boiled in a pot or tub (10 game minutes) eases them for 16 game hours and gives a little water; it can be drunk while thirsty even when well.
  **Charcoal powder** swallowed while the stomach is upset (bad pond water) ends it within a game hour.
  All are used with a right-click like food (through `request_eat`); the HUD shows "Mending" and "Aches eased" badges; the F6 list has a "Remedies" group; the field guide has a "Healing remedies" page.
  Herbs don't wilt (Block, question 272).
  Still open: poisonous look-alikes (water hemlock beside wild carrot, death camas beside wild onion), and question 270.
- **Suggested (Vintage Story and TerraFirmaCraft comparison, added as a suggestion at Block's request, 2026-12-18; not decided; question 330):** crab apple and sloe beside the planned berries.
- **Mushrooms and food poisoning (chosen by Block, 2026-12-22, from the Vintage Story comparison; first draft on main, pull request 452, branch `claude/project-thread-d1vndz`; design in `docs/design/mushrooms-and-poisoning.md`).**
  **Decided (Block, question 2020):** four look-alike pairs: field mushroom and death cap, chanterelle and false chanterelle, cep and fly agaric, morel and false morel (spring); stands show only in their season.
  **Decided (Block, question 2021):** fully realistic: one death cap can kill, unless charcoal powder is swallowed before the sickness starts; the sickness comes hours after eating, with a false recovery before the end.
  **Decided (Block, question 2022):** a mushroom goes by its look ("Pale gilled mushroom") until the player studies a raw one in hand (I) or eats one; each player learns for themselves.
  **Decided (Block, question 2023):** cooking helps only some: the death cap stays deadly, boiling makes fly agaric and false morel milder, morels are safe only cooked.
  **Decided (Block, question 2024):** one illness system for all: spoiled food, raw shellfish, snails and elderberries, pond water and mushrooms all make you ill some hours later, with vomiting, at the same totals as before.
  Built: all of the above, the field guide's "Mushrooms" and "Food poisoning" pages with a look-alike picture, voxel art for stands and items.
  Block OK'd the art previews (2026-12-22, project files `previews/mushrooms/`).
  Codex's redrawn mushroom models (pull request 630, approved by Block) are a draft on branch `codex/mushroom-art`; the follow-up art below is drawn in their style.
  **Decided (Block, question 2025):** ceps, chanterelles and morels dry on a drying rack and keep for months.
  **Decided (Block, question 2026):** in co-op a player who knows a kind tells a nearby player when either studies it.
  **Decided (Block, question 2027):** fly agaric also makes the view sway and blur a little while it lasts.
  **Decided (Block, question 2028):** tall grass grows on a mushroom's block while nothing shows.
  **Decided (Block, question 2029):** puffballs and parasols on the meadow.
  **Decided (Block, question 3860):** no look-alikes for puffballs and parasols for now.
  **Decided (Block, question 3861):** parasols don't dry on the rack, as built.
  **Decided (Block, question 3862):** a puffball doesn't go past its prime, as built.
  Questions 2025 to 2029: first draft on main (pull request 674, branch `claude/project-thread-pkedon`): dried cep, chanterelle and morel, a fresh mushroom hung only once its kind is known; study teaching within the skill teaching distance; the sway and blur (`DizzyView`); grass over hidden stands; puffball and parasol stands, items and art.
