# Simpler building: a review of walls, roofs and beams

Asked for by Block (2026-12-22): "Building mechanics are overly complicated compared to other voxel games."
He added: "Walls roofs and beams were very difficult to place well", and "I want to lean into Vintage Story inspiration while keeping our realism."
This file reviews how building works on main (`a68dd30`) and offers three ways to make it simpler.
**Decided by Block (2026-12-22, question 2100): option C**, placement aids, roofs placed the Vintage Story way, full-block wall materials and level beams in one click (section 4).
Block also answered question 2101 (walls continue their line) and question 2103 (one weave makes 4 wattle panels, built); question 2104 (keep C, show its setting in the right-click line, a level end always a beam) was answered (a) by Block and built; the other choices are open questions 2102 and 2105 (`docs/questions/q2100-building-simplification.md`).

## 1. What a player has to know to put up a hut today

The example hut: a room 3 by 3 blocks inside, wattle walls two blocks high, a hurdle door, and a thatched gable roof on rafters with a ridge beam.
The amounts below are rough estimates from `data/recipes.json` and `data/items.json`, not measured in play.

Making the parts (before anything is placed):

- About 22 wattle panels and a hurdle door: about 290 willow rods and 70 poles, cut from about 35 to 50 hazel and willow shrubs (a hazel gives 2 poles and 4 rods, a willow 1 pole and 6 rods).
- Each wattle panel is a weave of 6 rows of 8 crossings, each crossing a left or right click in the right order: about 1,050 clicks for the walls and 64 more for the door, which also needs 2 cordage twisted from nettles.
- About 25 roof blocks at 2 thatch bundles each: about 50 bundles, so about 600 reeds and 50 rushes.
- About 12 rafter poles, and a 5 m ridge beam hewn from 5 raw timber (a felled tree, bucked, then hewn 10 swings a metre).

Placing it: about 70 right-clicks, under these rules.

1. A piece goes into the block in front of the face you aim at, and needs a solid block top, a post, a panel or a beam under it.
2. A panel, door or shutter faces away from where you stand, so you must stand to one side of the wall line and look across it.
   Standing at the end of the line, or near a corner on the diagonal, turns the panel the other way.
3. C sets "middle" or "flush", and flush means against the side of the block away from you, so a wall placed half from inside and half from outside comes out jagged.
4. A door needs 2 blocks of clear height; two doors side by side pair up.
5. A beam or rafter is two right-clicks: where it starts, then where it ends, with a green or red preview between them.
6. The first click's height on the face (lower, middle or upper third) sets a beam low, middle or high in its block.
7. If the end is level with the start it becomes a beam; if higher, a rafter, and the end has to line up exactly with a 1:2, 1:1 or 2:1 slope.
8. C fixes a rafter's pitch; while it is fixed, a level beam can't be placed until C is cycled back to automatic.
9. A beam needs a bearing at both ends and can only span as far as its weakest timber allows (green or rotten wood spans less, the best about 6 m).
10. A rafter needs its foot on something and its top on a ridge, wall or another rafter, unless it is short.
11. A run takes 1 hewn beam a metre or 1 rafter pole for 2 m from anywhere in the inventory, and a swing takes the whole run down.
12. A covering goes first onto a rafter piece; the next block is laid by aiming at the side of a covered piece, across the slope only, and only within 1 m of a rafter, so rafters stand every other block.
13. The next block can't be laid from a corner piece, only from a straight one.
14. Hips and valleys need C pressed with the covering in hand first, or the piece goes straight.
15. A covering on a beam makes a ridge cap; two slopes meeting over a bare beam also close the ridge.
16. Sod goes only over bark, and not on a roof whose frame stands on pole uprights.

That is 16 rules for walls, beams and roofs, and C means six different things by what is in hand (panel inset, rafter pitch, roof corners, fitting stones, the paint mark, snuffing a torch).

How a player learns them: the field guide pages "Building basics", "Walls and doors", "Beams and rafters" and "Roofs" state most of them.
In play, the crosshair's right-click line for every building piece says only "Place the wattle panel" (`ItemHints.rmb_place`), even where it will be refused, and the reason comes as a message after the click.
The guide's "Building basics" page says "the box under the crosshair says why a spot won't take it", which the code doesn't do for walls or roofs.
Only beams and rafters show where the piece will go before it is placed.

## 2. Where it is harder than other voxel games

- **Wall panels:** in Vintage Story a wattle fence is 5 sticks for 5 blocks in one craft, and it joins its neighbours by itself; daub is smeared on after (8 raw daub a block) ([wiki](https://wiki.vintagestory.at/Wattle_and_daub)).
  Here one panel is 12 rods, 3 poles and a 48-click weave, and its direction comes from where the player stands.
  Minecraft fences, walls and panes also join whatever is beside them, so the player never turns them.
- **Roofs:** in Vintage Story 2 hay make 4 thatch roofing blocks, and roofing is placed like any block, with its own corner, ridge and tip pieces; nothing has to be under it ([wiki](https://wiki.vintagestory.at/Roofing)).
  Minecraft stairs turn into inner and outer corners by themselves when placed beside each other.
  Here a roof needs a rafter frame first, coverings spread only sideways from it, about 24 reeds a block, and corners only with C.
- **Beams:** Vintage Story has no beams that hold anything up; logs and planks are full blocks placed in one click.
  Here a beam is a two-click run that must line up, with a level set by where on the face the first click lands.
- **Feedback:** Valheim, the best-known building game with real support rules, shows a see-through copy of the piece before it is placed, green or red, snaps it to the piece beside it, and colours placed pieces by how well they are held up.
  Here only beams get a preview.
- **Rooms:** Vintage Story's room is simpler and stricter: any closed space up to 14 by 14 by 14, no gaps at all ([wiki](https://wiki.vintagestory.at/Room)).
  Ours is more forgiving (up to 3 openings, five classes); it isn't what makes building hard, so this review leaves it alone.

## 3. Which complexity is realism Block asked for, and which is accidental

Realism that was decided (keep, unless its decider changes it):

- Freeform building from components, with no blueprints, judged by what was built (Block, 2026-12-16).
- Shelter classes and openings (Block, question 51; a gap of 2 is one opening, question 81); insulation by material, quality and green wood (question 90).
- Placed parts need support and fall without it (Block, question 35).
- Beams and roofs as shapes on the grid (Block, questions 10 and 11); spans by species and condition, up to 8 m (Block, question 96).
- Beams set a roof's angle and peak, "but they are never the only way" to carry a span (Block, M5 plan).
- Two clicks with a preview for a run (Block, question 95); automatic pitch with C to fix it (Block, question 97); a hewn beam or a rafter pole as rafters (question 98).
- Middle or flush panels (Block, question 82).
- Corners only on C, straight by default (Block, question 210; kept by Kyle, question 400, Block agreeing).
- Extra roof layers and weaker grass thatch (Block, questions 105 and 106); 2 coverings a block (Block, question 105).
- Pole uprights carry only light roofs (Block, question 1143); pieces on half steps (Block, 2026-12-20); smoke without a chimney (Block, question 107).
- Wattle and bark panels, hurdle and plank doors and shutters as the first walls (Block, 2026-12-16); weaving as a mechanic (Block, M4.1).

Accidental (chosen by Claude sessions in first drafts; nobody decided them):

- A panel's direction taken from where the player stands, not from the wall it continues (M5 pull request 1).
- "Flush" meaning the far side from the player.
- No preview for panels, doors or coverings, and a right-click line that never says a spot will be refused (it contradicts the field guide).
- A beam's height picked by which third of the face is clicked.
- A fixed rafter pitch silently stopping level beams.
- Coverings that spread only sideways, within 1 m of a rafter, and never from a corner piece (`reach` 1 in `data/items.json`).
- Every wattle panel woven crossing by crossing (the recipe kind chosen when M5 began; weaving itself was Block's, its use for every wall panel wasn't), and 12 rods and 3 poles a panel.
- C carrying six meanings.
- Walls are mostly thin panels because full-block wall materials aren't built yet, though the M5 plan already lists "logs, cut timber, sod, packed earth and rough stone, placed as full blocks or as 0.5 m cells" (decided by Block).

## 4. Three ways to make it simpler

### Option A: placement aids, every rule kept

- A see-through copy of every wall piece, door and covering where it would go, green or red, with the reason in the crosshair box before the click (as beams have now).
- Wall pieces continue the line they're placed beside: direction and middle or flush are copied from the panel, door or post next to them, and where you stand decides only a first lone panel.
- The right-click line says what C will do with the held item, and where the piece will land ("Wattle panel, flush, facing east").
- Roofs: hold right-click and sweep along a row to cover it block by block; a covering beside two rows rising different ways becomes a hip or valley by itself (this changes question 210 and question 400, so it needs Block and Kyle).
- Keeps: every rule in section 3.
- Loses: nothing of the game's rules; some C presses go away.
- Size: two or three small pull requests in `Shapes`, `Roofs`, the player's preview drawing and the hint helpers.

### Option B (recommended): A, plus roofs placed the Vintage Story way

- Everything in A.
- A covering is placed directly as a sloped roof block, like Vintage Story roofing, onto a wall top, post, beam or the roof piece below or beside it, without a rafter under every other block.
  Its slope comes from the roof piece it joins or from C, and corners and ridges from its neighbours.
- Realism stays through support: each covering reaches only so far from what holds it (thatch and bark a little, sod less and only on heavy frames), and a roof still falls when what holds it goes.
- Rafters and beams stay, as the way to carry a roof across a wide room or set a steep pitch, which matches Block's rule that beams are "never the only way" to carry a span.
- Keeps: materials, insulation, layers, sod over bark, spans, gravity, shelter classes.
- Loses: the rule that every roof starts as a rafter frame.

### Option C: B, plus full-block walls and one-click beams

- Everything in B.
- Full-block wall materials from the M5 plan placed like any block, with no direction or inset: wattle-and-daub blocks, wall logs, mud brick, turf; panels stay for doors, shutters, fences, weirs and thin walls.
- A level beam in one click: it runs from the clicked spot in the direction you face to the next thing it can rest on, within its span; two clicks stay for rafters.
- Keeps: everything B keeps.
- Loses: some of the thin-panel look, and the most work of the three (new blocks need their art, and room checks, `BuildingJoins` and saves need care).

### Decision and order of work

Block chose option C (2026-12-22, question 2100).
Planned order, one pull request each:

1. Previews and reasons: a green or red see-through copy of every wall piece, door and covering, with the reason in the crosshair box before the click.
   First draft built and merged (pull request 474; `PlaceGhost`, `Shapes.plan`, `Roofs.plan_lay`): an outline of the piece's boxes rather than a solid see-through model.
   Since the aim outline clean-up (asked for by Block, 2026-12-23; `docs/design/aim-outlines.md`) the preview is one box round the whole piece, not a box round each of its posts and rails.
2. Wall pieces continuing the line beside them, copying the direction and middle or flush of the panel, door or post next to it; where you stand decides only a lone first panel (decided by Block, 2026-12-22, question 2101).
   First draft built and merged with step 1 (pull request 474, `Shapes.line_from_neighbours`).
3. Roofs placed directly, Vintage Story style, with rafters kept for wide rooms and steep pitches; automatic corners, which Block and Kyle both chose (question 2102, Block and Kyle, 2026-12-23; first draft on main (pull request 642): a covering where two rows really meet is a hip or valley by itself, as is the first piece at a hip's ridge end when the hip's end slope runs down from it (Block, question 3540), and a gable's overhang stays straight).
   Pieces go on at any pitch, C picking it (decided by Block, 2026-12-22, question 2106); the temporary Shift+C corner key (question 2108) is gone with pull request 642.
   First draft built and merged (pull request 483; `Roofs.is_wall_top`, `slope_step`, `held`): a covering on a wall top starts a roof rising away from you, the top of a row takes the next piece up, and a piece holds within its covering's reach of a wall, post, beam or rafter.
4. Level beams in one click; two clicks stay for rafters.
   With the pitch on automatic, one right-click with a hewn beam lays it level to the next thing it can rest on; with a pitch fixed by C it is a two-click rafter, and rafter poles stay two clicks (decided by Block, 2026-12-22, question 2107).
   A run ended level with its start is a beam whatever pitch C fixed, and the right-click line ends with what C is set to for the held item, such as "(C: rafter 1:1)" or "(C: flush)" (decided by Block, 2026-12-22, question 2104; built).
   First draft built and merged (pull request 482, `Beams.plan_level`, shown by the place preview).
5. Full-block wall materials (wattle-and-daub blocks, wall logs, mud brick, turf), each with its art, as their own branch after the placement aids (decided by Block, question 2105, 2026-12-23).
   First draft built (recipes decided by Block, 2026-12-22, question 2109 (a); pull request 484): log, wattle-and-daub and mud-brick blocks made in the hands from wall logs, panels and daub, and sun-dried mud bricks, each placed in one click with no facing; turf is the sod block.
   Art approved by Block (2026-12-22; the log block's face is version a of three he was shown).

### Recommendation given before the decision

Option B, built in order: A's previews and wall-line snapping first (the biggest felt change, with no rule changed), then roofing placed directly.
Full-block walls (C's first half) are already in the M5 plan and can follow as their own branch whichever option is picked.
Separately, the 48-click weave for every panel is the largest share of the work before anything is placed (question 2103).
Block chose one weave for 4 panels (2026-12-22, question 2103); it is built.

M6 material recovery follow-up (Block, 2026-12-23): first draft on main (pull request 619), rejecting failed world writes without losing materials or refunding a still-standing roof; review and verify in play.

## 5. Round 2: what was still hard after round 1 (Block's playtest, 2026-12-26)

Block played `playtest-2026-12-26b` and wrote on the Building lines: "walls, roofs (corners included), beams and whole-block walls went up without fighting the game", but "building parts are confusing and hard to place in a way they actually work, needs to be simple for players to have full creativity in builds" (`docs/playtest/results/2026-12-26.md`).
He also saw no player-built shelter by night 3.
This section is the plan for round 2.
**Block chose option B on question 95101 (2026-12-27, on a card); questions 95102 and 95103 are still open (`docs/questions/q95100-building-round-2.md`, numbered from pull request 951).**

### What is still hard, from the code on main (`d875b980`)

1. **A player can't see whether a build will work until it fails.**
   A single piece has a preview with its reason (round 1).
   The whole structure has none: the HUD says only "Open gaps here: N" (`Shelters.next_tier`), not where the gaps are.
   A beam or rafter run is judged only at the click (`Beams.why_not`: spans, bearings, reach), and a swing at a post says nothing about what will fall (`Shapes.settle`, `Beams.settle`, `Roofs.settle`).
2. **There are few things to build with.**
   Only 29 item kinds place as a shape (`places_shape` in `data/items.json` and `data/items/`).
   Split planks (`plank`) place nowhere except as the material of a plank door or shutter, so there are no plank walls, floors, ceilings or lofts.
   There are no stairs or fixed ladders and no cut-stone or fired-brick wall block (stone is slabs, paving and dry-stone cells; fired bricks are paving).
   A second storey can't be made, and the walls a player can make are thin panels, a few full blocks and the ground's own blocks.
3. **Settings are spread over several keys and rules.**
   C still means panel inset, rafter pitch, fitting stones, paint mark and snuffing a torch (corners left C in pull request 642), shown in the right-click line since question 2104.
   A beam is one click or two by C's pitch, a roof piece holds by reach from a rafter, wall, post or beam, and each covering has its own reach.
   A roof is still laid one block per right-click.
4. **The first shelter is costly.**
   One wattle weave is 48 rods and 12 poles for 4 panels, and thatch is about 12 reeds a bundle.
   The cheap kinds (brush walls and bough roofs, `docs/design/early-building.md`) exist, but nothing points a new player at them.
   This one is about materials and hints, not placing, so it is raised as its own question.

### Three ways to go

- **Option A, see it work (small; no rule changes).** Mark the open gaps of the room you stand in or look at in the world and on the HUD; colour a beam or rafter by how close it is to its span or bearing limit; and say what would fall before a swing at a post, beam or wall.
  Reads `Shelters.room_at`, `Beams.why_not` and the settle checks; nothing it shows changes a rule.
- **Option B, A plus more parts (medium to large; recommended).** A plank block, a plank floor slab, stairs (wood first, stone after), a cut-stone block and a fired-brick wall block, and a fixed wooden ladder, each placed like any block with its art, recipe, guide page and tests.
  This is what lets a player make a floor, a loft or a second storey, and use planks and cut stone as walls.
- **Option C, B plus fewer gestures (largest).** A build strip that shows and changes every setting of the held piece in one place (replacing C's meanings for building pieces), and a drag to cover a whole roof area in one go with the same reach and material rules.
  It touches the player's input and the hint helpers, so it is the most likely to conflict with other branches.

Planned order if Block picks B or C: A's aids first (one pull request), then the new parts in the order planks and floors, stairs, cut stone and brick, ladder (one pull request per theme, each with its art preview before the art goes in), then C's strip and drag last.
Block's rule that all models and textures use the blocky voxel style applies to every new part.
Mockups for the three options: `previews/building-round-2/` in the project folder (not in the repository).

### Round 2 progress

- **Leak marks and beam readout: first draft on main (pull request 951).**
  Open gaps of the room you stand in are outlined in red (`Shelters.room_at` "gaps", `LeakMarkers`), and a placed beam or rafter says how much of its span it uses (`BuildHints`).
  Checks: `tests/smoke_build_aids.gd`.
- **Cheaper first shelter (question 95103 (b), answered by Block 2026-12-27): first draft on main (pull request 951).**
  The start tip and shelter hints name brush walls and a bough roof, and one wattle weave takes 32 rods and 8 poles instead of 48 and 12.
- **A bough roof rests on brush walls (decided by Block, 2026-12-28, on a card): first draft on main (pull request 1051).**
  The cheap shelter the tips named could not be built: brush walls carried no roof, and boughs on corner pole uprights can't reach the middle.
  The same branch fixes four more early hurdles from the same check (hints during the shelter step, the hafted axe hint, the rain message, the hurdle door in the shelter tip).
- **Plank parts (question 95102 (a), answered by Block 2026-12-27): first draft on main (pull request 978).**
  A plank block, a quarter-height plank floor and wooden stairs, from split planks, in the weathered look Block approved (`docs/report/2026-12-27-plank-parts.md`, `docs/design/planks-stakes-weirs.md`).
- **Bigger stacks for building parts (asked for by Block, 2026-12-27: "we need more than one stack of a single part just to make a simple structure"): first draft on branch `claude/project-thread-rs0fif`.**
  Wall parts (panels, wall logs, plank and log blocks, poles, rafters) stack 32 so one stack covers a small hut, small building stock 64, and the weight of a full stack of heavy blocks is the limit that remains (`docs/design/inventory.md`, `docs/report/2026-12-27-stack-sizes.md`).
- **Cut-stone block, fired-brick block and wooden ladder (question 95101 option B, art approved by Block 2026-12-27): first draft on main (pull request 985).**
  Whole wall blocks like the plank block, and a wooden ladder on the rope ladder's system (`docs/report/2026-12-27-stone-brick-ladder.md`, `docs/design/early-building.md`, `docs/design/rope-works.md`).
- **What would fall, and beam load colours (option A's last two aids; the coordinator passed on that they were in the B Block picked, 2026-12-27): first draft on main (pull request 992); Block looked at the colours and said they look good (2026-12-27).**
  `WhatIf.fall_if_removed` predicts the settling wave of a take-down without touching the world (a read-only overlay, `WhatIfWorld`, runs the real support rules: `Shapes.supported`, `Beams.bears`, `Roofs.held`), and the crosshair box of a post, wall, beam, rafter or laid earth block adds "Taking it down also brings down: ..." (`BuildHints.fall_line`, kept for each piece and world edit).
  `LoadMarkers` outlines a beam or rafter run you aim at, and every run within 14 blocks while you hold a beam or rafter pole: the "can" colour well within its span, amber from 80% of it, red (drawn twice in the colour-blind sets) past it.
  Not predicted: the creak and cave-in of a mined earth roof (`Mining`, which has its own warning) and loose ground slumping.
  Checks: `tests/smoke_what_if.gd`.
- **Open idea, not decided (suggested by the coordinator, 2026-12-27): a ladder leaned up a wall from the ground.**
  The wooden ladder now hangs down from a ledge like the rope ladder; one stood on the ground and leant against a wall would need its own placing rule (a lean angle, what holds its foot and top).
  Nobody has chosen it, and it was not in option B; it stays here until Block or Kyle ask for it.

## 6. Round 3: understandable first, then free (Block, 2026-12-28)

Block's words: "building mechanics need to be more easily understood, and they need to allow a large amount of player creativity and still function", and "i have done very little with the building because it's hard to know what you need when most other games you can just pick up blocks and make house".
So the order is the first house from what a player can pick up in the first day or two, then a test of varied houses (L-shape, two storeys, round hut, overhang, mixed materials, odd roofs).
Block picked option C on a card ("A, then test varied houses first") and then wrote "optionb a + parts?", read as option A plus rough direct parts, with the varied-house test after.

What a probe of main found (2026-12-28, not committed):
- A ring of sod or dirt blocks two high with a roof of the same, cut with a wooden spade, is already a Solid shelter, with no recipe and no door (a doorway counts as an opening; `openings_max` is 3).
  Nothing in the tips or the guide said so.
  The first-night tip sent players to brush walls: for a 2 m room about 60 boughs, 16 stakes, 32 sticks and eight wall crafts, and boughs could not rest on them.
- Cut-stone, log and plank blocks cannot roof even a 1 m gap on their own ("needs solid ground or a post under it"), while earth blocks floated anywhere until question 105602 (see the earth span item below).
- Cut-stone blocks refuse to place on tall grass.

### Round 3 progress

- **The quickest first house (part A): first draft on main (pull request 1056).**
  A guide page `earth_house`, first in the building chapter; a crafted block aimed at a gap says to lay a hewn beam across; a building block's right-click line says what it is for (`place_hint` in its item).
  The start tip and shelter hints are written in pull request 1051 (agreed between the two threads): sod or dirt blocks first, brush walls and a bough roof second.
  Checks: `tests/smoke_earth_house.gd`.
- **Rough direct parts (option B's "parts"; decided by Block, question 105601: both): first draft on main (pull request 1056; Block approved the rough log look, 2026-12-28: "that looks better we can go with that").**
  The rough log block: three raw timbers laid together in the hands, no tool, bark on; a whole block that seals and holds a roof but keeps little heat in (0.3, against 0.55 for the hewn log block).
  Its shape `rough_log_stack` is nine stepped round logs along x, so the wall shows grooves and bulging logs instead of a flat face (Block: "they look to flat").
  The brush wall is now six boughs laid together in the hands, with no stakes or sticks, and still holds a bough roof.
  Checks: `tests/smoke_rough_parts.gd`.
- **Wood type on building blocks (asked for by Block, 2026-12-28: "all wood building materials should have color and texture to match the tree they come from"; picked "Tint per wood, all wood blocks"): first draft on main (pull request 1124; Block looked at the colours, 2026-12-28: "Those look good"; he will improve the overall textures later, once the game plays well).**
  The log, rough log, plank, floor and stair blocks have one state per wood (a `wood` property), taken from the stack they were placed from and kept when taken down; each wood has its own colour, and a rough log shows the tree's own bark.
  The timber house's three framed walls (pull request 1074) take their wood too: the frame, braces and pegs are recoloured and the daub filling stays.
  Not yet: item icons, ground models and held models by wood, other wooden parts (doors, beams, posts, ladders), and a different grain pattern per wood.
  Checks: `tests/smoke_wood_blocks.gd`.
- **Varied-house test and its fixes, on main (pull request 1147; questions 114701 and 114702, answered by Block 2026-12-28 and built).**
  Block's answer to the results (2026-12-28): "Those notes need to be used to improve the building system. Realism is a main goal, but we still want creative building and freedom."
  Built: a crafted block may sit past what holds it by a reach that depends on the material (wood and planks two blocks, stone and brick one; question 114701, "Reach two blocks"), and the room check ignores a porch or overhang outside the walls (question 114702); see `docs/design/early-building.md` and `tests/smoke_house_varied.gd`.
  The list below is what the test found before those fixes.
  Each house was built through the real placing rules (`request_place`, one block at a time, in any order a player could use), on main after pull request 1124.
  Pictures: `previews/varied-houses/` (earth and mixed, beams and thatch, refused stone).
  What worked:
  - Earth blocks (sod, dirt) make any shape a Solid shelter with no recipe: an L-shape, a round hut with a stepped-in dome and a flat lid, because they float beside any block.
  - A mixed house (stone, log and plank courses with a sod lid) is a shelter, apart from one plank block at the lid's edge.
  - A crafted-block room 5 x 3 is a shelter once three hewn beams run across it and the lid goes on top; a thatch gable roof laid straight on log walls is a shelter too.
  What was refused (stone, log, plank and rough log blocks, and plank floors, all the same):
  - A lid, an upper floor, an overhang or a stepped-in dome has nothing under it, so every block that is not directly over a wall is refused ("needs a wall, a post or solid ground under it"): 5 lid blocks on a small L-shape, 12 on the round dome, 20 on a one-block overhang, the whole upper floor of a two-storey house.
  - A block over an open doorway is refused until the door is hung; then it goes on. The message says to lay a hewn beam, which is not the fix.
  - A roof that sticks out past the walls makes the room check count the open space under it, so the house reads "partial" even with every wall up.
  - A single-slope thatch roof leaves the room only partly covered (needs both slopes and a ridge).
  - A tall wall of crafted blocks needs its lintel beam or door in before the next course.
  Not tried: hip and valley roofs, gable roofs on an L-shape, ladders against a wall, stairs between two real floors.
- **See-through piece preview, first draft on main (pull request 1181; asked for by Block, 2026-12-28; he named it among the quickest wins, then asked for it "more translucent").**
  The place preview was one wireframe box; it now also draws a tinted copy of the piece's own boxes inside it (a door's panel, a stair's steps, a roof's slope), green when it can go and red when it can't, at about 4.5% alpha with a frame at about a fifth of its old strength (`PlaceGhost.fill`, `docs/design/aim-outlines.md`).
  The other two items of Block's list already existed: the shelter panel counts open gaps and outlines them in red (`LeakMarkers`), and a swing at a placed piece takes it down and gives it back whole (`Shapes.take_down`); a tip says so.
- **Bough roofs on an earth hut, and a flat bough roof (asked for by Block, 2026-12-29: "should be able to make flat bough roof over sod hut", then "the bough roofs and walls didnt connect to eachother or to the sod hut i built"): built, merged as pull request 1291.**
  Cause: a covering (boughs, thatch, bark) could only be laid on a wall top that carries (`Roofs.is_wall_top`), and laid sod and dirt blocks were not counted, so aiming boughs at a sod wall did nothing and the boughs went down as a brush pile instead.
  Built: laid sod and dirt blocks are wall tops, so every covering lies on them like on any wall.
  Built: boughs also lie flat (`roof_cover` `flat`: block `bough_flat`, 5/16 of a block thick, three boughs a piece): C cycles the pitch to "flat" for boughs, and a right-click on a wall top lays a level piece in the block above it.
  A flat piece beside a flat piece lays the next one level; it hangs one block past a wall or post (`hang_reach` in `data/survival.json`, like any crafted floor), so a ring one block wide closes with no beam and a wider room still wants a hewn beam.
  A flat piece seals and covers (a sod ring with a doorway and a flat bough roof reads as a Solid shelter), burns like a bough roof, comes down in one swing and gives its three boughs back, and falls as boughs when its wall goes.
  Other coverings ignore "flat" and lay their sloped roof.
  Open (questions 129101 and 129102): thatch and bark flat too, a sod layer over flat boughs, and what else "building mechanics need to mesh better" means (Block was asked; a short spec comes first for anything bigger).
  Checks: `tests/smoke_flat_bough_roof.gd`.
- **Earth roofs need a beam past about 4 m clear (Block, question 105602, 2026-12-29: "Beam past about 3 m"; reach two blocks chosen on the follow-up card): first draft on branch `claude/project-thread-1owzwu` (pull request 1308).**
  Sod and dirt blocks used to float over any gap while stone, log and plank blocks needed a wall, post or beam.
  Now a sod or dirt block set over open air needs a block that stands within two blocks along its row (`hang_reach` `cut_sod` and `cut_dirt` in `data/survival.json`, checked in `Digging.place_block`): a gap up to four blocks clear roofs with earth alone from both walls, a wider one needs a hewn beam or post.
  Only the placing is checked, so an earth roof already in a saved world and ground dug out from under earth never fall, and nothing is checked on natural ground, a wall top or over water (dam walls).
  Like log blocks, the outer lid blocks of a one block overhang that no standing block holds along their row are refused now.
  Draft pull request 1314 (the coordinator's pick, not Block's or Kyle's; question 130802): holding earth and aiming at an empty cell over open air shows the cell in the see-through preview, green, or red with the reach line in the right-click line (`PlaceGhost._earth`); earth aimed at ground, a wall, a block or water still shows nothing, as before.
  Checks: `tests/smoke_earth_span.gd`, `tests/smoke_house_varied.gd`.
