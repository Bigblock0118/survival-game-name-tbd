# Immersive progression aids (decided by Block, 2026-12-17)

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

## Status

- **Progression aids** (moved from the status table in `ROADMAP.md`, 2026-12-18): Inspect thoughts: first draft (PR 127). Abandoned camps: first draft (PR 132). Journal and teaching: first drafts (PRs 135, 137). Carvings and clues: first drafts on main (PR 145). All six built

## Plan

Block chose all six ideas from the field guide work's proposal, to teach the early game through the world and the character rather than through menus.
They build on the journal's next step and "Leads to" lines above, and the field guide stays the deeper reference.
Built in order of early-game impact, one pull request per idea or small batch.
Numbers live in `data/discovery.json`.

1. **Inspect thoughts:** press Inspect on an item or object (Block's brief said E; he then chose a separate key, I, question 141) and the character remarks on it in their own words, for example "This edge would bite into a haft if it were bound tight." A remark shows only once the other parts it involves are carried, so it reads as the character noticing, not a recipe list.
   - **Built (first draft, branch `claude/project-thread-av4bjk`):** `Thoughts` (`scripts/ui/thoughts.gd`) picks a remark from `data/discovery.json` "thoughts" (about 50, for the first days: sticks, stone, flakes, axe heads and hafts, trees, logs and stumps, bark, roots, resin, tinder and drills, fire, clay, limestone, gravel, coppice, reeds, cattails, carcasses, bone and water).
     Each thought names its subjects (`item:ID`, `tree`, `tree:SPECIES`, `log`, `stump`, `plant:SPECIES`, `block:TYPE`, `fire`, `carcass`, `water`) and the groups of things that must be carried (an item, or `action:NAME` for any carried tool with that action); the one needing the most carried parts wins.
     Inspect has its own key, **I** (decided by Block, question 141): I at a thing inspects it, I aimed at nothing inspects the held item, and E stays gather, pick up and open only.
     With nothing that fits what is carried, the character says nothing comes to mind yet.
     Hovering an item in the inventory shows its thought under the details.
     Shown as a quoted line in a warmer colour (`HUD.thought`).
     Read-only, like the hints (no `request_*`), so every co-op player gets their own.
   - **Asked for by Block (2026-12-28):** I is a tool for finding out: key things say something when looked at with nothing else carried ("Soft enough to shape..." at raw clay).
     First draft on main (pull request 1151): bare thoughts for stones by their rock, many blocks and wild plants, and a block's half, rubble and loose forms count as the block.
2. **Abandoned camps:** world generation places a few old campsites: a cold fire pit with a drill beside it, a snare on a game trail, a half-built lean-to, a knapping spot with flakes and a broken axe head.
   The player learns by seeing what was possible and can loot a few starter parts.
   - **Built (first draft, branch `claude/progression-camps`):** `Camps` (`scripts/world/camps.gd`) places five camps per 512 m region (`data/discovery.json` "camps"): the first 30 to 70 m from the spawn area with every part, the others spread over the map at least 90 m apart, each with a cold fire pit plus two of the other parts.
     Sites are open, nearly flat grass or dirt 8 to 60 m from water and clear of trees.
     A camp has a cold fire pit (a burned-out fire with a little ash) with a worn fire drill, dry firewood and birch bark beside it; a half-built lean-to (two wooden posts and a wattle panel standing, with seasoned poles, withies and cord lying by them); a knapping spot (flakes, a core, a botched and worn axe head and a hammerstone); and a snare set a few metres off toward water.
     Everything is ordinary items, entities and placed pieces, so it is looted and taken down as usual.
     Camp entities are generated entities added after the deadfall, so the earlier ids keep their numbers; the lean-to's blocks are stamped by `VoxelWorld` once the chunks are finished (and again for regenerated columns on load), as generator output rather than edits.
     Save version 23 (new generated entities).
   - **Decided (Block, 2026-12-20): the camps' lean-tos stand as a simple, whole lean-to** instead of two posts and a wattle panel.
     Built (first draft, branch `claude/project-thread-r9dcok`): posts and a beam across the open front facing the fire, two thatched rafters leaning to the ground behind with grass thatch between them, wattle panels closing the sides and a leaf-litter bed under the roof, all real placed pieces (see `docs/design/progression-aids.md`).
     Open: questions 1210 and 1212 (the roof covering, and how much a lean-to gives a new player).
   - **Decided (Block, 2026-12-21, question 1211): old camps have fallen in.** The first camp you find stands whole, most other lean-to camps are at different states of decay (weathered, sagging, fallen, ruin) and whole ones are rare; what fell lies about as items. Block added that the current camp items are the baseline: some camps have more, and decayed ones have more or less, at random.
     Built (draft, branch `claude/project-thread-rirafi`): `Camps` decay states rolled per camp from the seed, `Camps.loot_for` varying the loot, tests in `tests/smoke_camp_decay.gd`.
     Open: questions 1370 to 1375 (the weights, weathered timbers, whether a weathered lean-to is a camp, the bed, the loot chances, thoughts for ruins).
     The field guide's "Where to find things" mentions them.
   - **Hook for world generation phase 2:** `Camps.place(gen, trees)` is one call at the end of `WorldGenerator.run`, and `Camps.stamp(world, cols)` is called from `VoxelWorld.generate` and `regenerate_columns`.
     With the 1024 m map (PR 129) camps scale by region; once generation goes per chunk column (phase 2 step 3, endless map), sites must be found per region from the seed and position rather than from global entity order.
     Done on `claude/worldgen-regions`: `Camps.place_region` finds each region's sites as it is built.
3. **Carvings on rock:** ochre or pecked drawings on the limestone outcrops show something people once did.
   Finding one adds its sketch to the field guide, so the guide's pictures turn up in the world as well.
   Block approved the preview (2026-12-17, "Go"): four drawings (hunters and a stag, fish and a woven trap, a fire drill, a thatched shelter), in a mix of ochre and pecked by site.
   - **Built (first draft, branch `claude/project-thread-av4bjk`):** `Carvings` (`scripts/world/carvings.gd`; numbers and motifs in `data/discovery.json` "carvings") finds a bare limestone face (2 by 2 blocks, open air in front) at each outcrop that gets one, searching outward ring by ring from its centre: the first region's four outcrops always get one each, in motif order, the rest with `chance`.
     Called from `VoxelWorld.generate` once the chunks are finished; the sites live in the world's meta and nothing is written into the blocks, so a carving vanishes when any of its blocks is dug away (`Carvings.intact`).
     `WorldClues` draws each as a decal on its face (`assets/textures/carvings/`).
     Standing within 6 m in front of one copies it into the journal once (`Carvings.step` from `Journal.step`; the journal page shows the sketch from `assets/guide/carving_<id>.png`, what it shows and a link to the guide page it hints at: hunting, traps, fire, building).
     The art comes from `/mnt/project-files/previews/aids/carvings_art.py`.
     Hook for world generation phase 2: `Carvings.place(world)` searches the finished blocks, so per-column generation will need it run per outcrop as its chunks are made.
4. **A personal journal tab in the guide:** it records what the player has made, found and learned ("First fire, day 1") and suggests a next step from their own history.
   Every page of the guide stays open (decided by Block).
   - **Built (first draft, branch `claude/progression-journal`):** "Your journal" sits at the top of the field guide's list (`Journal`, `scripts/gameplay/journal.gd`; texts in `data/discovery.json` "journal").
     It notes each thing the first time: made (a finished workpiece), found (a first pickup of something not made), the first fire lit, the first animal of each kind brought down, the first time in a closed shelter and coming upon an old camp, each with its day ("First fire, day 1"), newest first.
     The suggestion at the top comes from the player's own history: the newest thing made or found that a recipe could turn into something not made yet ("Stone axe head could become a hafted stone axe.", a link to the recipe), else the next step along the road.
     The entries live in the player's state (`players[pid]["journal"]`), so they are saved and reach co-op clients; the authority writes them where those things happen (no new `request_*`).
     Nothing in the guide is locked.
   - **A tech tree page beside the journal (asked for by Kyle, 2026-12-24):** "a tech tree that opens up with the new things you pick up; it will unlock the thing it can be used to craft with".
     Decided by Kyle (2026-12-24): the tree only reveals; crafting stays open and so does every other guide page (Block's question 8 stands).
     First draft on main (pull request 728; `TechTree`, `docs/design/progression-aids.md`): each thing picked up or made opens the recipes it goes into, a recipe unlocks once everything it needs has been come across, and needs not found yet show as ???.
     Decided by Block (2026-12-28, question 4122): a tips line the first time a recipe unlocks, at most one a minute. First draft on main (pull request 1118; `UnlockNotes`, `scripts/ui/unlock_notes.gd`).
     Changed by Block the same day: one grouped line at once on first pickup ("Clay found — opens pottery, bricks & kiln work (G)") and a small unread dot on newly opened tech tree and guide nodes, instead of the trickle.
     First draft on main (pull request 1151); the dot on tech tree boxes also needs the hook in pull request 1146.
   - **Fewer places that push advice (decided by Block, 2026-12-28):** "Let StartTips cover only the first few minutes (controls + first stone/fire) and then retire; merge the rest into pull-based discovery (I to inspect, G Journal/Tech Tree, and your optional Pinned Project)."
     First draft on main (pull request 1151): the start steps end with the first fire (the shelter step Block asked for that week goes with it), the next step along the road is no longer shown on screen, and the journal lists the early goals.
     Kept on screen, as the building session's reading since the message named neither: warnings (the first night by a fire, cold, spoiling pelt or fish, two parts in the hands) and the first-time tips Block asked for on all added content.
     "Current goals" is off the Tab screen too (its list is in the journal); the tech tree's "Next to try" line gives way to the pinned project in pull request 1146.
     Open: questions 4120 and 4121 (`docs/questions/q4120-tech-tree.md`).
   - **A drawn tech tree (asked for by Block, 2026-12-26, plan approved on a card the same day: "Build it, reveal-only"):** "a true tree showing what each tool unlocks and growing to aid direction to progress, toggleable settings to only show certain segments".
     First draft on main (pull request 917): the same page drawn as boxes joined by lines, laid out by making step (`CraftOrder`), a Show choice (next steps, what I have found, the whole tree), segment toggles, and a click on a box showing what it needs and opens.
     Still reveal-only: nothing is locked (Kyle's design and Block's question 8 stand).
     Decided by Block (2026-12-28, question 103101, from his build 6 check sheet "its too difficult to follow the tech tree through progression", on a card from three mock-ups): the tree is a pruned trunk (only tools, stations and the materials leading to them are boxes, one line per real need, plain materials named in the box), finished goods are off by default and listed under the box that opens them, and a tap on a box lights its way back and lists it in the panel.
     This replaces his answers of 2026-12-27 to questions 91701 (finished goods on by default) and 91702 (a line from every tool that can do the work).
     First draft on main (pull request 1031); Block looked at the picture and said "all good" (2026-12-28).
     The list stays as the page's second view; Kyle's data (`TechTree.known`, the recipe graph) is reused unchanged.
     Asked for by Block (2026-12-28): keep the current style and polish it, and "the tech tree needs a lot more polishing then the inventory system"; the polished page is first draft on main (pull request 1128).
     Block on the polished look (2026-12-28): "That looks good, the goal is to keep it covering all progression, but still be easy enough to follow to be useful without much effort. If that holds true with the actual in game systems I'm happy."
     So the tree carries what the recipes cannot say (the same pull request): tin, bronze, iron behind a bronze pick and hammer, the bloomery, the forge, the kiln and lime, copper smelting with its charcoal and tongs, fire drills, workstations and mills; a system added later adds its steps to `data/discovery.json` "tech_graph".
     Asked for by Block (2026-12-28, "Turn the tech tree into a map you can read"): age chapters (Stone, Hearth and clay, Copper, Bronze, Iron), turning points that stand out, a project the player pins themself (never one the game picks) kept in a screen corner, and a one-line place clue under a missing raw material, with no map marks; first draft on main (pull request 1146).
     Redesigned before it merged (asked for by Block, 2026-12-28, after the first pictures): leather tabs for an overview of the turning points and one page per age instead of one wide canvas, earlier ages as pills at the left, centred branches with curved arrows on one parchment sheet, wax seals for what is unknown, one Filter button beside search, and a card with only the next few steps; first draft on main (pull request 1146).
     Asked for by Block (2026-12-28): "tech tree needs to include bulding elements"; shown a picture of a separate Building tab, Block picked "Put parts on the age pages" (card, 2026-12-29): a Building parts section under each age's tree (`TechBuilding`), built (pull request 1301); Block looked at the pages: "Yes that looks good" (2026-12-29).
5. **Clues in the world:** a chert nodule glints on wet gravel, a stump's cut face shows the notch, a felled log shows where it would split, and the place-preview outline appears for building parts before the player can afford them.
   Block approved the preview (2026-12-17, "Go").
   - **Built (first draft, branch `claude/project-thread-av4bjk`):** numbers in `data/discovery.json` "clues".
     Chert nodules lying within 3 m of water twinkle (`WorldClues.glint_spots`, `twinkle`: a sparkle sprite each, within 18 m of the player, at most 24).
     Felling keeps the fall direction and how it went on the stump (`fall`, `cut`), and `EntityViews` draws the notch wedge, the back cut's step and the torn hinge on its top (`WorldClues.stump_marks`; no notch when it was felled without one).
     Logs show two cracks across each end, darker once dry (`WorldClues.log_marks`).
     The place outline (holding part of a building piece's makings outlined the nearest piece on the ground, with what was still missing) was removed: Block chose no outline before a piece can be made, the field guide and hints saying what it takes (decided by Block, 2026-12-23, question 3110 (c); first draft on main (pull request 548)).
6. **Teaching in co-op:** working beside another player who has the skill gives a small bonus to skill gain, so players pass knowledge on the way people really did.
   - **Built (first draft, on main):** `Teaching` (`scripts/gameplay/teaching.gd`; numbers in `data/discovery.json` "teaching").
     When a player practises a skill (every knapping strike, carving cut, assembly step, weave and finished piece goes through `Workpieces._practice`), another player within 6 m, awake and at least 10 skill levels ahead in that skill raises the gain: up to half as much again, reached at a lead of 40 levels (the best teacher nearby counts).
     The learner is told once when someone starts teaching them a skill ("Working beside Kyle, you pick up something of their knapping.").
     The teacher gains a little skill too: a fifth of the learner's practice (`teacher_share`; Block, question 171).
     It runs on the host's authority, so it needs no new forwarded call.

**Old work sites that teach a technique (decided by Block, question 2212, 2026-12-22: all four kinds):** world generation places a few sites left by earlier people, like the decayed camps, each showing a later step.
- A fallen-in charcoal mound (charcoal).
- An old fire-set adit with a broken antler pick (mining).
- A slag heap with crucible sherds (smelting).
- A ring of kiln bricks (the updraft kiln).

Finding one writes its step in the journal and unlocks its hint.
- **First draft on main (pull request 578):** `OldSites` (`docs/design/old-work-sites.md`).
  Each region rolls once per kind; a site is found by walking up to it, which writes a journal line with a link to the step's guide page ("Old work sites" page in the guide).
  Block answered questions 3400 to 3406 (`docs/questions/q3400-old-work-sites.md`, 2026-12-23): as built for how common, the kiln ring and the slag heap; larger supplies at all four sites (3404 c, first draft on main (pull request 883)); text now, pictures after previews; later sites wait for the next age.
  Question 3401 answered (c): the hints stay as they are, and a site is also marked on a map you carry.
- **Old work sites on the map (Block, question 3401 c): first draft on main (pull request 650).**
  Walking up to a site marks it on every map you carry whose marked page covers it, once per map, with an "Old work site" sign named for the kind ("Old charcoal mound"), not counted against the page's sign cap (`Maps.mark_place`, `OldSites.step`).
  Open questions 3790 and 3791 (`docs/questions/q3790-old-sites-on-maps.md`): one sign for every kind or one each, and whether a blank map gets a page laid for the site.
  Waits on: Block's answers to questions 3790 and 3791.
- **A worksite for each change of age (asked for by Block, 2026-12-28): first draft on main (pull request 1142).**
  Two or three rare abandoned worksites tied to the change between ages, so players learn what a station looks like and which ground holds the next age by exploring.
  Built as the three Block named: a caved-in firing pit where clay lies, an old panning place with a worn dish on a tin stream below a granite moor, and a ruined bloomery in bog-iron country.
  They join the old work sites (`OldSites`), which is the wait for the next age that question 3406 (a) asked for.
(From the Vintage Story comparison check, `docs/report/2026-12-22-vintage-story-ideas-check.md`.)
