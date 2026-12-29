# Hunting, trapping, fishing and butchering (decided by Block)

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

Block added these to the plan after a research write-up on historically accurate Stone Age tools (2026-12-16).
Each one follows a real tool or find; the main sources are listed at the end of this section.
The details are first-draft ideas, and the open choices are under "Open questions" (22–28).

**In M4.1, with fish and small game:**

- **Fire-hardened wooden spear** (Stage 1; already decided).
  Thrust at fish in shallow water and at trapped or cornered game, or thrown at short range.
  The Schöningen spears in Germany, found with the remains of more than 50 horses, are about 200,000 years old (redated in 2025).
  Whether fire-hardening should also make the point more brittle is open (question 22).
- **Throwing stick** (Stages 0–1): carved from a stick or split raw timber to a flat, slightly curved outline (a pattern recipe, like the haft).
  The first ranged weapon, for small game and ground birds; you walk over and pick it up.
  Hardwood hits harder; green wood warps.
  Double-pointed throwing sticks lie with the Schöningen spears.
- **Snare** (Stage 1): a cordage noose on a stake, optionally on a bent sapling.
  Set on animal paths and checked after game hours.
  The cordage material matters: sinew or nettle holds, grass twine breaks or rots.
  A placed snare is an entity stepped in game time, like a fire, in its own helper.
  Snares rarely survive; the best evidence is indirect (small, shy antelope at Panga ya Saidi, Kenya, back to about 78,000 years ago).
- **Deadfall** (Stage 1, optional): a stone or log propped on a carved stick trigger.
  Built in M4.1 and finished 2026-12-19 (Block chose the full version): baited trigger, the stone falls and is propped again, a heavy slab for foxes; then (Block's answers 800 to 803) empty falls, trigger cracking, a short felled log as the weight and a field guide picture.
  Common in ethnography, but no dated Stone Age find, so it is plausible rather than proven.
- **Basket fish trap** (Stage 1): a funnel basket woven from withies and bound with root lashing (built in M4), set in the stream.
  The reliable passive fish supply; it catches unselectively.
  Danish traps go back to about 5900 BC.
- **Leister** (fish spear, Stages 1–2): a shaft with two or three carved prongs bound on with cordage (an assembly recipe); bone prongs later.
  Active fishing from the bank or wading (which wets you under the M3 rules).
  Danish leisters date from about 6000 BC.
- **Gorge on a line** (Stage 1): a pointed wood or bone sliver on a nettle-cordage line (nettle is already the fishing-line fibre under "Cordage"), baited.
  Cheap and low-yield, or set overnight.
  Bone hooks come later; the oldest known hooks are shell, about 23,000 years old, from Okinawa.
- **Butchery** (Stages 0–1): a new `butcher` action on the sharp flake and the hand axe.
  A carcass is an entity worked in ordered steps (skin, gut, joint), like assembly; the steps give raw meat, hide, sinew, bone and fat.
  Tool, quality and skill change time and yield, and carcasses spoil (see "Spoilage and preservation").
  In a 2024 roe-deer experiment flake scrapers were fastest and cleanest, hand axes close behind and better on thick skin, but hand axes pierced the hide when scraping.
- **Scraper** (Stage 1, moved here from the "not yet placed" list): a knapped pattern recipe, the hide-fleshing tool of "Hide work".
  Scraping with a hand axe works but tears the hide (lower quality).
- **Bone awl** (Stage 1): pierces hide for lacing hide and fur clothing. Bone comes from butchery.
- **Club** (Stage 0, moved here from the "not yet placed" list): a plain branch for finishing trapped or wounded animals.
- **Marrow:** cracking long bones with the hammerstone gives a fat-rich marrow food (fat is one of the M3 nutrients).

**Later Stone Age (Stage 2), also in M4.1 (the weir in M5) (placed by Block, 2026-12-16):**

- **Stone-tipped spear:** knap a point, split the shaft for a socket, seat the point, glue it (spruce resin, later birch tar) and bind it with sinew or cordage.
  The same steps as M3.1 hafting plus the planned glue step.
  Better penetration on larger animals; the point can snap or come loose.
  Birch tar on flint flakes at Campitello, Italy, is at least 191,000 years old.
- **Stone knife** (a sharp flake with a handle; decided by Block, comes in M4 after spruce resin glue, see the "Stone knife" bullet under "Tools that need fire" in M4): Ötzi's dagger was a flint blade in an ash handle bound with sinew, in a lime-bast sheath.
- **Eyed bone needle,** for the "proper stitching" that hide clothing does best with (Eurasia, about 40,000–20,000 years ago).
- **Pressure flaker** (retoucher): a wooden stick with an antler tip, like Ötzi's.
  Better retouching of flakes and the tool for fine arrowheads: less quality lost and fewer fractures than the hammerstone.
- **Wattle fish weir:** stakes and hazel wattle set in a V or Z across a current, leading fish into basket traps.
  Needs upkeep and can be rebuilt for years (one Danish weir was used for at least 43 years).
  Traps come out for winter.
  **First draft built on `claude/m5-weir` (M5 leftovers):** pen hurdles driven into a stream or river bed (right-click the water with a mallet carried) form weir arms; a basket fish trap or net at the mouth of one arm catches 1.5 times as often, at a V of two arms 2.5 times, only where the water runs (`Traps.weir_arms`, `data/animals.json` "weirs").
  Upkeep and taking traps out for winter are open (questions 125, 126).
- **Fishing net:** much bast or nettle cordage knotted into mesh, with bark floats and stone sinkers; a separate net item (see "Cordage").
  Big catches for a big fibre cost.
  The Antrea net (about 8540 BC) was willow bast, about 6 cm mesh and 27–30 m long.
- **Spear-thrower and darts:** a carved board with a hook.
  More range and power than a thrown spear, before the bow.
  The oldest known hook is reindeer antler from Combe-Saunière, France, about 19,000 years ago.
- **Bow and arrows:** a seasoned stave carved to an outline, a bowstring (sinew or strong fibre, a separate cordage item), straight shoots for shafts, knapped arrowheads, and fletching set with glue and binding.
  The best Stone Age ranged weapon.
  Comes with wildlife.
  The Holmegaard bows (Denmark, about 7000 BC) are elm; Ötzi carried a yew stave, arrow shafts of wayfaring tree and dogwood, and fletching fixed with birch tar.
- **Pit traps and drive fences,** for deer-sized game: dig a pit with the existing two-step digging, cover it with sticks and leaf litter, and steer herds with fences, as in the pit systems of Scandinavia.
- **Barbed antler points and harpoons,** once antler exists (the groove-and-splinter technique).
  - **Harpoon on a line (asked for by Kyle, 2026-12-24: "a bone harpoon on a line for seals and big fish"):** a barbed harpoon with a 15 m rope tied at its binding; a struck animal that lives is held on the line, tires pulling at its end and is hauled in by holding right click, then finished with a strike; a fresh, strong one can snap the line; a miss is hauled back.
    **Decided (Kyle, 2026-12-24):** "play it and haul it in", a bone point as well as antler, a 15 m rope, misses pulled back, and the throw reaching exactly as far as the line ("keep the reach as long as the rope").
    First draft on branch `claude/project-thread-h4c5jz` (pull request 788), carried in the ocean pack (pull request 900); design in `docs/design/harpoon-lines.md`, open questions 4850 to 4854 in `docs/questions/q4850-harpoon-line.md`.
    **A first version, to be improved later (Kyle, 2026-12-26: "sent it we will upgrade it later"):** it goes in as built, after Kyle first held it back because it "need[s] more work"; what to improve is not decided yet.
    Beached whales after storms, Kyle's other pick with it, are built by the sea animals work (pull request 776), not here.
- **Birch tar ladder** (birch tar is already planned after spruce resin): the simplest method, condensing tar on a stone, needs about 40 times as much bark as a raised earth structure with a vessel, so a slow, bark-hungry method can come first and a better one later.


**Game and fish that thin out where they are hunted (decided by Block, question 2210, 2026-12-22: game and fish both):**

- Each region keeps a stock per kind (deer, boar, small game, and fish for each stretch of water).
  Kills, catches and trap takes lower it, and it grows back over game weeks.
- Spawns near a player and catch chances follow the local stock, so a valley or stream that is hunted or fished hard gives less until it recovers.
- The field guide and inspect thoughts hint at it ("few tracks here lately").
- It runs on the host only and keeps a few numbers per region in the save; no new art.
- First draft on main (PR 493; `WildStocks`, design in `docs/design/wild-stocks.md`): stocks per 256 m square for deer, boar, wild goats and sheep, small game, waterfowl, furbearers and fish.
  Block answered its questions 2230 to 2233 on 2026-12-23: 256 m squares, keep the numbers until a playtest, only players' takes count, and wolves and bears get a stock of their own.
- **Predator stock (decided by Block, question 2233, 2026-12-23: a predator stock that thins when wolves and bears are killed):** wolves and bears share one "predators" group, so killing them makes fewer wolves come at night, packs smaller and bears rarer where they were hunted, until it grows back over game weeks.
  First draft on main (pull request 667); Block kept one group (2026-12-29, question 3840) and its numbers until a playtest (question 3841), and decided raids by unseen animals scale with the stock (question 3842; not built).


**Smarter wolves (asked for by Kyle, 2026-12-28: "lets try teh wolfs", wolves that plan, surround you and back off):** first draft on main (pull request 1096; `WolfPacks`, design in `docs/design/wolf-packs.md`, its numbers question 109601).
Kyle asked for a trial of the LimboAI plugin for it: it works, but was a little slower than the same plan in our own code and the game's scripts would no longer compile without its library, so no plugin was added (`docs/report/2026-12-28-smarter-wolves.md`).
**Decided (Kyle, 2026-12-28):** "use are own code for now"; LimboAI may be looked at again later.
Only wolves changed; the hungry winter wolves (pull request 1057) hunt by the same plan.


**Tracks to read and follow (decided by Block, question 2214, 2026-12-22: players and animals):** the snow footprints decided in question 78 are built for players and animals together.
Animals leave tracks in snow, mud and sand that fade over hours, and the crosshair reads them ("deer tracks, a few hours old").
Hours-old tracks can lead to a newly appeared animal or herd (Block, answer 3551), first draft on main (pull request 962).
Kyle picked it to build on 2026-12-23: first draft on main (pull request 657) (`Footprints`, `FootprintViews`; design in `docs/design/footprints.md`), with its open choices in questions 3550 to 3553.
Kyle looked at them in the game on his own graphics card (2026-12-23): "the foot prints look good".
**Shoe prints (asked for by Kyle, 2026-12-23):** a player wearing shoes leaves the outline of the shoe instead of a bare foot, one outline for each kind of footwear, in the same pull request.
Next step: a try in a live co-op game.

Sources: [Schöningen spears redated (Mainz, 2025)](https://press.uni-mainz.de/age-of-schoningen-spears-revised-to-200000-years/); [fire-hardening (Ennos and Chan 2016)](https://pmc.ncbi.nlm.nih.gov/articles/PMC4892246); [Obłazowa boomerang redated (2025)](https://archaeology.org/news/2025/06/30/new-dating-suggests-worlds-oldest-boomerang-was-made-40000-years-ago/); [birch tar (Schmidt et al. 2019)](https://pmc.ncbi.nlm.nih.gov/articles/PMC6825292); [Combe-Saunière spear-thrower hook](https://donsmaps.com/combesauniere.html); [Holmegaard bows](https://en.natmus.dk/historical-knowledge/denmark/prehistoric-period-until-1050-ad/the-mesolithic-period/the-stone-age-hunters-bow-and-arrow/the-worlds-oldest-bows/); [Ötzi's equipment](https://www.iceman.it/en/oetzi/equipment); [Panga ya Saidi trapping](https://www.gea.mpg.de/38631/panga-ya-saidi-small-game-traps); [Norwegian reindeer trapping](https://resolve.cambridge.org/core/journals/antiquity/article/trapping-reindeer-in-south-norway/A231F9EA47AC3A66724A44E83C80623A); [Danish fish traps, weirs and leisters (Syltholm, 2024)](https://www.cambridge.org/core/product/5A369D414D231A844450162B300CD53D); [Sakitari Cave hooks](https://www.smithsonianmag.com/smart-news/worlds-oldest-fish-hooks-discovered-okinawa-180960529/); [Antrea net](https://en.wikipedia.org/wiki/Antrea_Net); [butchery experiment (2024)](https://link.springer.com/article/10.1007/s41982-024-00172-4); [Palaeolithic eyed needles](https://archaeology.org/issues/september-october-2024/artifacts/paleolithic-eyed-needles/); [Old Copper complex](https://en.wikipedia.org/wiki/Old_Copper_complex).
