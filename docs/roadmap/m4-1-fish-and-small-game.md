# M4.1: Fish and small game (decided by Block)

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

## Status

- **M4.1** (moved from the status table in `ROADMAP.md`, 2026-12-18): All five planned batches and weaving: first draft built, on main. Leftovers (antler, tusks, castoreum, down, mats, withy basket, wet fur, hide-lined pit, drive fences) on main (PR 111); the last small items (hide glue, bladder and stomach containers, incisor chisel, bird eggs, down bedroll) on main (PR 124). Animal AI pass (steering, stalking, herds and wolf packs, wounds and blood trails): first draft on main (PR 159); its rest (sneaking, lone wolves, bedding down, predators, walk-ins, tiring, blood decal, stuck fix) first draft in PR 190. Beaver dams: first draft built in world generation phase 2 (`BeaverDams`, PR 196)

## Plan

Split out of M4 and numbered like M3.1, so no other milestone moves. Much bigger than plant foraging: it needs the first animals and their AI.

- **How it's being built (agreed with Block, 2026-12-16):** five batches, each its own pull request to main.
  (1) animals and their AI, hunting with the club, throwing stick and spear, butchery and the scraper; (2) snares, deadfall, fish trap, leister, gorge, withies, inner-bark, sinew and rawhide cordage, weaving; (3) hide work, hide containers, fur clothing, grass uses; (4) the Stage 2 tools; (5) the rest of the species, food caches and raiders, rendering fat and marrow.
  Hand-gathered shore food and wild bees are built by the tall grass thread.
- **Trap catches (decided by Block, 2026-12-16; answers question 28):** snares and fish traps roll a catch each game hour from the animals and habitat nearby.
  Real animals walking into traps through the animal AI can come later.
- **Built, batch 1 (first draft, `Animals`, `Hunting`, `Butchery`, data in `data/animals.json`):** hares (open ground, active dusk to morning, run at 10 m), grouse (forest, sit tight until 4 m), brown trout (river, streams and ponds) and wolves (some nights from day 2; they close in and bite, keep out of firelight, and give up after two hits or half their health).
  Animals are kept near each player and leave the world when every player is far away.
  Left click strikes with a club, throwing stick or wooden spear; right click throws the throwing stick or spear, which lands on the ground (sure close in, chancier at range and at a running animal).
  **Spear thrust (asked for by Block, 2026-12-19: "Spears need a melee attack"; first draft built on main):** left click with a spear, leister or harpoon jabs along the look line, about a metre further than a club reaches, and a thrust just beside a moving animal still lands; a thrust at the air is still a swing.
  Its numbers and what could follow are questions 910 to 912.
  **Decided (Block, 2026-12-20, Q910):** a thrust reaches 4.5 m from the eye for spears and 4.3 m for the leister and harpoon, and catches an animal within 0.3 m of its line (as built).
  **Decided (Block, 2026-12-20, Q911):** a thrust made while sprinting hits harder (about 1.3 times) but takes longer to recover from; built on main (1.3 times the damage, 1.6 times the recovery; numbers open as question 1011).
  **Decided (Block, 2026-12-20, Q912):** every strike (club, throwing stick, bare hands) gets the same small aim slack as the thrust and swings at the air when nothing is in reach; built on main (whether the slack should spare kept animals is question 1010).
  **Decided (Block, 2026-12-21, Q1010):** kept animals (penned goats, dogs, kept fowl) get no aim slack: a near miss never hits them, only the look line on the animal does; built on main (`Thrust.find`).
  Tool quality scales damage.
  A kill leaves a carcass, skinned, gutted and jointed with a butcher tool (sharp flake, stone knife, scraper, hand axe) into pelts, feathers, raw meat or fish, bone, sinew and fat; it spoils like raw meat.
  The spear can be fire-hardened like the digging sticks.
  Every number is a first draft.
- **Built, batch 2 (first draft, `Traps`, coppice in `data/plants.json`):** hazel coppice in the forest and willow shoots on stream and pond banks, cut with an axe or a sharp flake (hold left click), give green **poles** and **withies** and regrow in a few weeks (poles and species added by Block's answers to questions 26 and 39).
  The wooden spear is now carved from a pole.
  Traps: a **snare** (cord on a stake; its cord material sets how often it snaps on a catch, grass worst, sinew best), a **deadfall** (figure-4 trigger, needs a heavy stone kept with it; finished 2026-12-19, see below), a **basket fish trap** (withies bound with root lashing, set in water at least half a metre deep) and a **gorge and line** (baited with raw meat, fish or fat; the bait goes with each catch).
  Each game hour a set trap may catch a species that lives there and is active then (Block's answer to question 28); E takes the catch as a carcass that has been spoiling since it was caught.
  The **leister** (pole split into three prongs and bound) strikes fish three times as hard.
  Withies twist into **inner-bark cord** (willow bast) and sinew into **sinew cord**.
  The fish trap is a steps recipe for now: the weaving pattern system Block placed in M4.1 will replace those steps (the recipe keeps its outputs).
  Rawhide cord waits for hide work (batch 3).
  Every number is a first draft.
  - **Deadfall finished (decided by Block, 2026-12-19: "Full deadfall", after finding it didn't seem fully implemented in play; branch `claude/project-thread-1hscq4`):** the stone falls on a catch and stays down until E props it up again; food right-clicked onto it baits the trigger (greens, roots, acorns and grain draw hares and grouse, meat, fish, fat, eggs and grubs draw foxes and grouse; unbaited or stale bait catches less); any rock's rubble or a sandstone slab is the weight, and only a slab is heavy enough to kill a fox; the look shows the stone propped or fallen, the slab or rubble and the bait.
    Every number is a first draft; questions 800 to 803 are answered.
    - **False springs (decided by Block, 2026-12-19, question 800; built):** a set deadfall has a small chance each game hour it catches nothing (about 1 in 100) of falling with nothing under it, the bait gone, more often with a poor-quality trigger, so checking traps matters.
    - **A log as the weight (decided by Block, 2026-12-19, question 801; built):** setting the trigger right beside a felled log no longer than 3 m, or right-clicking the log with it, takes the log in as the weight; a log is heavy enough for foxes, and it lies back where it was when the trap is taken up.
      How heavy a log counts was not asked: it counts its real weight (`Haulers.log_kg`), tens of kilograms, so like the slab it kills foxes.
    - **Trigger wear (decided by Block, 2026-12-19, question 802; built):** each fall (catch or empty) may crack the trigger's notches, less often with a better-quality trigger; a cracked trigger is spent, and E gives back the stone.
    - **Field guide picture (decided by Block, 2026-12-19, question 803; built):** Block approved the preview of the figure-4 set under a slab and fallen on a hare; it is on the traps page (`assets/guide/deadfall.png`, drawn by `tools/guide/guide_art7.py`).
- **Built, batch 3 (first draft, `Clothing`, `Smudge`, hide data in `data/materials.json` and `data/items.json`):** fresh pelts spoil and are fleshed with the stone scraper (a new `scrape` craft action), with an optional grass-brush step that raises quality (Block's grass broom or brush for cleaning hides).
  Scraped pelts dry on a rack into **rawhide**, which cuts into **rawhide thong** cordage and laces into a **rawhide boiling bag** for hot-stone boiling (the hide container).
  **Brain tanning:** the brains from jointing an animal are worked into a scraped pelt, then smoke beside a fire sets the tan (tanned fur); a dehaired wolf hide gives **leather** the same way.
  **Smudge:** green cut grass on a burning fire smokes racked hides and fish faster (insects to come).
  **Fur clothing:** fur cloak (jacket), fur foot wraps (shoes) and fur mitts (gloves), laced with any cordage (stitching waits for the bone needle in batch 4); wraps and mitts can be stuffed with grass.
  Each lowers the comfort temperature through `Survival.comfort_c` by its quality, and soaked untreated fur keeps less of its warmth.
  Clothing made by the player is always better than the rough-fibre starting clothes (decided by Block in the HUD thread: they are not craftable and their quality is below anything the player can make), which are the base of `comfort_c`.
  Wearing needs the wear slots from the equipment screen (HUD thread); worn models are drawn with its player model.
  Hide-lined boiling pits and the wet-fur drying rule (hung by a fire dries fastest) wait for the worn area too.
  Every number is a first draft.
- **Where M4.1 stands (for picking it up; keep this current):**
  - On main: batch 1 (animals, hunting, butchery), batch 2 (coppice, traps, cords), batch 3 (hide work and clothing) and weaving (`Weaving`, the woven fish trap).
  - Batch 4 is built in steps, each its own PR:
    - Step 1, tool forms, the stone-tipped spear and birch tar: on main (PR 68).
    - Step 2, bone working (bone material, awl, eyed needle for stitched clothing, pressure flaker): on main (PR 73).
    - Step 3, elm and yew, the bow (staves with knot flaws), arrows and darts (a stacking ammunition category), and the spear-thrower (question 31: added by Block): on main (PR 77).
    - Step 4, the net and pit traps: on main (PR 80). Batch 4 is complete.
  - Batch 5: rendering fat, marrow, fur treatment, raiders and the raised food cache are on main (PR 84); the other ten species (pike, perch, eel, mallard, greylag goose, beaver, red and roe deer, boar, fox), their models, hides and trap catches are on main (PR 93).
    Batch 5 is complete: M4.1's planned species and batches are all built, with no M4.1 work left on a branch.
  - **Leftovers (decided by Block, 2026-12-17: build all of them but beaver dams; first draft, branch `claude/m41-leftovers`, one PR to main):**
    - Clothing from the new furs and leather (see "Hides" under "Wild animals").
    - **Antler working:** an antler is sawn into an **antler soft hammer** and two **tines**.
      Groove and splinter (Block's plan of 2026-12-16, built 2026-12-21, branch `claude/project-thread-lro9ls`): a **burin** (a chert flake with a chisel corner, knapped from a sharp flake) grooves bone and antler (new craft action `groove`, Carving skill); two grooves along an antler free **3 antler blanks** and a tine (`antler_blanks`); a blank, or a bone splinter, is carved into 2 **bone fishhooks**, tied to cordage as a **bone hook and line** (a water trap, 1.25 times a gorge, `Traps` kind `bone_hook_line`); a blank also gives 2 **barbed points**.
      Questions 1310 to 1315 (hook catch, awls and needles from blanks, the burin's other uses, blank yield, barbed point value, losing hooks) are open (`docs/questions/q1310-antler-working.md`).
      The soft hammer knaps like a hammerstone with 0.6x the fracture chance (`knap.fracture_mult`, `Crafting.striker_mult`); a tine makes a better **pressure flaker** than bone, or is cut into a **barbed point** that a pole and cordage haft into a **barbed harpoon** (two-handed; strikes fish 4x as hard, more than the leister, and can be thrown).
    - **Boar tusks** (2 from jointing a boar) split into a **tusk scraper** that fleshes hides faster than stone.
    - **Castoreum** (from gutting a beaver) right-clicked onto a set snare or deadfall is a **scent lure** for 3 game days: foxes 3x and wolves 2x as likely, and beavers join the catch (`data/animals.json` "lures", `Traps.lure`).
    - **Down** (plucked from ducks and geese) stuffs fur and leather clothing in place of grass: warmer dry, but it loses more of that warmth wet (`Clothing.warmth`; the stuffing step takes down first).
    - **Woven reed mat** (16 reeds, a twill weave) laid like leaf bedding, and warmer to sleep on (`bedding_c`, read by `Survival.comfort_c` while asleep).
      Bed-sized (asked for by Kyle, 2026-12-20; first draft): the laid mat is 1 m by 2 m, two blocks long away from you, so a person fits on it (`end` property, see `docs/design/shapes.md`).
      E on it (or on any bedding) lies you down on it and sleeps (asked for by Kyle, 2026-12-20); Z still sleeps anywhere.
      Better beds rest you faster (decided by Kyle, 2026-12-20): the reed mat is the first real bed other than the floor, so rest comes back 1.25 times as fast on it, 1.5 times on the down bedroll, and at the usual rate on the bare ground or leaf litter (`bed_rest`; numbers are question 1072).
      Open: questions 1070 and 1072 (reeds for the bigger mat, how much faster).
      Every bed is two blocks long (decided by Block, 2026-12-20, answering question 1071): leaf litter, the cloth blanket and the down bedroll are laid like the mat; built on main (`docs/design/shapes.md`). Open: questions 1250 (litter per bed) and 1251 (growing old one-block beds).
      **Withy pack basket** (20 withies, 3 cordage, woven): a worn back container with 8 slots.
    - **Wet fur and leather (Block's "Wet fur" rule):** each fur or leather garment keeps its own wetness.
      Worn, it soaks with you and dries at half your rate; carried, it dries slowly; hung on a drying rack it dries fast, three times as fast with a fire beside the rack (`Clothing.step_wet`, `Clothing.rack_dry`, numbers in `data/survival.json` "wetness").
      A wet garment keeps less warmth even once you're dry.
    - **Hide-lined boiling pit:** red deer, boar or wolf rawhide laced into a **pit liner**, pegged into a pit dug half a metre deep.
      It holds 20 l, filled by right-clicking a water container onto it (pouring), and boils with hot stones like the bark tub.
    - **Drive fences:** stake-and-brush pieces (2 poles, 8 sticks) placed like wall panels.
      Deer and boar won't step through one and slide along it instead; hares slip through.
      A pit trap with two fence arms meeting at it (3+ pieces each within 10 m, 30-150 degrees apart) catches deer and boar 4x as often (`Traps.drive_arms`, `data/animals.json` "drive_fences").
  - **Last small items (asked for by Block, 2026-12-17; first draft, branch `claude/m41-last-bits`):**
    - **Hide glue:** fish skin (from gutting fish), hooves (4 from jointing a deer or boar) and hide scraps (from skinning a wolf, deer or boar) boil into hide glue.
      Every hafting glue step takes it after birch tar and ochre pitch (x1.1, better than spruce pitch).
    - **Bladders and stomachs** (from gutting deer and boar; they rot within a few days): a bladder ties into a **bladder flask** (2 l water container), a stomach is laced into a **paunch bag** (6 l, boils with hot stones like the rawhide bag).
      A bladder or stomach is made of the hide of the animal it came from (a boar's is boar hide), not always deer (asked for by Kyle, 2026-12-20; `Butchery.hide_choices`).
    - **Beaver incisors** (2 from jointing a beaver) set in a split stick make an **incisor chisel**, a carving tool faster than the stone knife (`chisel` form).
    - **Eggs from live birds:** ducks, geese and grouse lay an egg on the ground about every 1.5 to 2 game days while not fleeing, at most 3 lying in one spot (`lays` in `data/animals.json`, `Animals.lay`).
      Seasonal laying waits for seasons.
    - **Down bedroll** (2 leather, 12 down, 3 cordage): the warmest bedding, laid like the reed mat (`bedding_c` 3).
      Two blocks long with a rolled hood at the head, like every bed (Block, 2026-12-20).
  - Built later, in world generation phase 2:
    - **Beaver dams:** held for world generation phase 2 (decided by Block, 2026-12-17); first draft built there (`BeaverDams`), on main (PR 196).
- **Animal AI pass (asked for in the project thread by Isabelle, 2026-12-17; first draft, branch `claude/project-thread-kwes7l`).** Seven improvements were proposed (A movement, B stalking senses, C herds and packs, D predators hunting prey, E wounds and blood trails, F walk-ins to storage and traps, G resting in cover); the recommended first set, A, B, C and E, is built; D, F and G follow below (Block, question 220).
  Every number is a first draft in `data/animals.json` ("senses", "groups", "wounds", each species' `group`).
  - **A, movement:** a blocked animal steers round what stops it (a step too high, water, a fence), turning the same way it last turned so it follows a wall (`Animals._move`, `_step_spot`).
    A fleeing animal picks the most direct reachable way away from the threat about once a second instead of running straight into a cliff or the river, forest animals preferring trees (`Animals.flee_goal`).
    Drive fences still turn deer and boar: a deer now walks round a lone fence piece instead of stopping at it (the smoke check now says it never steps into one).
  - **B, stalking (`AnimalSenses`):** a prey animal bolts at its flee distance times the player's motion (0.45x standing still, 1x walking, 1.5x sprinting, from the smoothed ground speed) times cover (0.55x behind solid blocks or walls, 0.85x per trunk near the line of sight, 0.8x in tall grass; never below 0.5x).
    Fish only feel motion; wolves hunt by scent and ignore it.
    Between that distance and 1.5x it, an active land animal stops and watches you (state `alert`, "watching you" when aimed at): the cue to freeze.
    The game has no sneak key yet (question 216); scent on the wind waits for weather (question 217).
  - **C, herds and packs (`AnimalGroups`):** red deer (2 to 5), roe deer (1 to 3), boar (1 to 3), mallards (2 to 4), geese (2 to 5) and wolves (2 to 3) spawn in groups, `max_near` now counting individuals.
    Members keep within 7 m of their leader (the lowest id; the next one leads when it dies) and only the leader takes habitual routes.
    When one bolts, its herd, its own kind within 25 m and other prey within 8 m bolt too, from the same threat, and stay scared about 20 s even with no one near.
    A wolf pack takes turns: one wolf closes in to bite while the others circle at 5 m, the turn passing every 5 s; beating off the pack's leader sends the whole pack away.
    Packs make nights harder than one wolf did (question 218).
  - **E, wounds (`Wounds`):** a hit of 2 or more that doesn't kill makes the animal bleed 0.6 health a game hour per point of damage, halving every 1.5 game hours as it clots; it slows as it weakens (to 0.55x) and stays scared twice as long.
    A bleeding land animal drops blood (entity type `blood`, a few dark red splashes drawn in code, never aimed at, gone after a game day) every 2.5 m, so it can be tracked.
    If it bleeds out it drops dead where it is, a carcass to find, and counts as the hunter's kill in the journal.
    A light wound clots and the animal lives.
  - **How a hit and a wound show (asked for by Block, 2026-12-28; first draft on branch `claude/project-thread-ctbj6z`, pull request 1155; `docs/report/2026-12-28-hunting-feedback.md`).** An animal flinches as the blow or spear arrives; under 40% health it limps, cries out now and then and leaves a closer trail; tracks with its blood by them say so; and a drawn spear or bow closes a cue round the crosshair.
    Bows and spear-throwers are now drawn by holding right click (question 115502).
    The blood's look is flat colour so far (question 219).
- **The rest of the animal AI pass (Block's answers to questions 216-220, 2026-12-18; first draft, branch `claude/project-thread-d12qny`).** Block chose all of D, F and G together in one pass, the sneak key with the crouch, sight and motion only (no scent), lone wolves before packs and a blood decal.
  Every number is a first draft in `data/animals.json` ("senses" sneak keys, the wolf's `packs_from_night`, "beds", "predators", "walk_ins").
  - **Sneaking (question 216, decided by Block):** holding Ctrl on land walks at 0.34x the walking pace with the eye at 1.15 m; prey count a sneaking player at no more than 0.55x (nearly as still as standing, 0.45x).
    `request_sneak` (forwarded for co-op clients) keeps `players[pid].sneak`; others see the player crouch (`PlayerRig` stance `sneak`, `data/motions.json` "stances" "sneak").
    `AnimalSenses.player_motion_mult`.
  - **No scent on the wind (question 217, decided by Block):** prey notice a player by sight and motion only.
  - **Lone wolves first (question 218, decided by Block):** before the wolf's `packs_from_night` (5) wolves come singly, at most one near a player (`Animals.lone_night`, `max_near_now`); packs of 2 to 3 after.
  - **G, bedding down (`AnimalBeds`):** outside their active hours hares (in tall grass), grouse, red and roe deer, boar and foxes (among trees) walk to the best cover within 16 m and lie there (state `bed`, drawn lying with the legs folded, `AnimalRig.lying`) until their hours come round.
    Bedded, an animal holds tight (0.8x its resting alarm distance), then flushes: 1.25x its run speed for 2 s and a scare 1.5x as long, setting off its herd.
  - **D, predators (`Predators`):** foxes hunt hares, grouse and ducks; wolves hunt roe and red deer, hares and boar when no player is within their sense distance.
    A predator stalks at a walk to its `rush_m` (or until the prey notices it), then rushes; the prey bolts with its herd.
    Whether the rush ends in a kill is rolled once as it starts (fox on a hare 0.35, wolf on a roe deer 0.35; more for a wounded animal), and the chase speed follows (1.25-1.3x the prey's speed, or 0.85x and given up after 6-12 s), so a miss is seen as a miss.
    A kill leaves the carcass with 40-50% eaten (`yield`, `killed_by`; it says "part eaten by a fox"), and the predator feeds there for 1-2 game hours, then rests 6-8 hours before hunting again; a player can drive it off and scavenge the rest.
  - **F, walk-ins (`WalkIns`; question 28's later step):** alongside the hourly rolls for animals nobody sees, an idle live animal picking its next goal may head for a set trap within 30 m that would catch its kind (chance 0.5x the trap's hourly catch chance, lures counted) and is caught on reaching it (the trap's `catch`, `walked_in`); a fox or wolf in its hours may head for placed storage holding food (0.05 x its raider weight x the container's raid_mult, less by a fire), take a few portions and run off.
    A dog near the storage keeps it off.
  - **Scavenging (Block, question 430):** with no prey about, foxes and wolves also walk to an unattended carcass or meat left on the ground and eat some (`Predators` state `scavenge`, "scavenge").
  - **Blood decal (question 219, decided by Block: a decal texture, preview first):** blood drops use a 2x2 atlas of drop patterns (`assets/textures/fx/blood_drops_blocky_2x2.png`, drawn by `tools/fx/blood_art.py --blocky`; preview at `previews/animals/blood_decal_v1.png` in the project files), turned and picked per drop, darker and browner as it ages.
    Built on `claude/project-thread-s2l6dj` (2026-12-21): the first build drew nothing in the game (its quad faced down and was culled), now fixed; since Block's rule is that every texture is blocky, the decal is also cut as a blocky 32 px atlas (`BloodViews`, shared quads and age materials), and Block chose it over the soft atlas (question 1350, 2026-12-21, decided by Block; the soft file is deleted).
    Open: colour in daylight and rain on old drops (questions 1351, 1352).
  - **Tiring and bleeding (asked for by Block, 2026-12-18: "animals should slow while bleeding and get exhausted from fleeing"; `AnimalStamina`, "stamina"):** running (faster than 1.5x its walk) spends an animal's stamina over its species' seconds of running (hare 25, roe deer 40, red deer 50, wolf 90 ...), 1.6x faster while bleeding; walking or standing it comes back over 60 s (twice as long while bleeding).
    Its speed falls to 0.45x as it runs out, and a predator's catch chance rises with how spent its prey is.
    While still bleeding an animal is a further 0.85x slower (`wounds` `bleeding_mult`).
  - **Stuck on blocks (reported in a playtest, 2026-12-18; on main too):** wander and route goals were picked up cliffs or past walls, and an animal steering at a wall it couldn't get round shuffled there for good.
    Now goals are cut to how far the animal can really walk (`Animals.path_end`, stepping like `_move`), flight picks a way whose path is clear (keeping to its heading, and back past the threat only when cornered), and an animal that gets no nearer its goal for 3 s gives it up (`Animals._progressing`).
    In a 6-site simulation stuck moments fell from 72 to 20 (of about 3,400 samples).
  - Next step for whoever picks it up: Block's answers to blood decal questions 1351 and 1352; tuning the walk-in and scavenging numbers after a playtest (question 431).

- Fish and small game, caught with a fire-hardened spear (moved here from M4, where it had nothing to hunt; decided by Block) or traps.
  The raw and cooked fish and meat items exist since M3.
- The first butchery and all hide work: scraping, rawhide, and leather softened, tanned and smoked over a fire (see "Hide work" under "Tool stages").
- Hide containers for hot-stone boiling, and basic hide and fur clothing with its wear slots (see "Hide work").
- Sinew and rawhide cordage (see "Cordage").
- **Hunting, trapping, fishing and butchering tools (decided by Block):** the fire-hardened spear, a throwing stick, snares (and maybe a deadfall), a basket fish trap, a leister, a gorge on a line, butchery with the flake and hand axe, a scraper, a bone awl, a club and marrow.
  See "Hunting, trapping, fishing and butchering" under "Tool stages".
  Bone comes from butchery here, and antler from red deer, which also arrive in M4.1 (see "Wild animals" below; question 27 answered).
- **Moved in from the "not yet placed" list (placed by Block, 2026-12-16):**
  - **Wildlife,** with a wolf as pressure at night: passive and hostile animals, different activity by day and night, early hazards, and tool quality affecting how safely you deal with them.
    This makes M4.1 the animal milestone, not only fish and small game.
  - The later Stone Age hunting, fishing and hide tools: a stone-tipped spear, refined blades and points (spear points, arrowheads), an eyed bone needle, a pressure flaker, a fishing net, a spear-thrower and darts, the bow and arrows, pit traps and drive fences, and barbed antler points (see "Hunting, trapping, fishing and butchering" under "Tool stages").
  - Simple choppers (Stage 1), for butchery and cracking bones.
  - Birch tar as a hafting glue, after spruce resin (decided by Block), with the better birch-tar methods.
  - Withies (Stage 0 cordage, twisted green willow or hazel shoots) and inner-bark cord (Stage 1, basswood or willow), for fish traps, snares and nets.
  - **Rendering fat (placed by Block, 2026-12-16):** boil bones and marrow (from butchery) to get fat.
    A food (the fat nutrient), fuel for fat lamps, and a possible source for fur treatment (open question 9 stays open).
    - **Built (M4.1 batch 5, first draft):** cracking a bone with a hammerstone gives its **marrow** with the 3 splinters (a recipe's `also` byproducts): a fatty food that spoils in a day or two.
      Animal fat, marrow and whole bones boil (in a bark pot or a hot-stone tub; bones take 3 hours) into **tallow**, rendered fat that keeps for months.
      **Fur treatment** (question 9, Block): right-click tallow or beeswax into the open air to rub one into the first untreated fur garment you wear or carry; soaked, it keeps 80% of its warmth (`Clothing.treat`).
      Fat lamps still to come (with M5 lighting).
  - **Bone and antler working (placed by Block, 2026-12-16):** a knapped burin cuts grooves to split out blanks (the groove-and-splinter technique), carved into awls, needles, hooks and harpoon points.
    Built (first draft, 2026-12-21): the burin, antler blanks, fishhooks, the hook and line and blank barbed points; awls and needles also come from antler blanks, clearly better than the bone-splinter ones (question 1311, answered by Block 2026-12-21: option c; built on main, PR 364). The bone-splinter route stays.
    Antler awl and eyed antler needle: separate names and about 25% faster stitching (questions 1450 and 1451, answered by Block 2026-12-21).
    A carving system for the bone that butchery gives (see "Hunting, trapping, fishing and butchering" under "Tool stages").
  - **Weaving and twining (placed by Block, 2026-12-16):** its own pattern system (over and under on a grid), for mats, baskets and fish traps from withies.
    - **How it plays (decided by Block, 2026-12-16):** click each crossing to match.
      The withies are laid as a workpiece and the grid shows the target weave; the player works it row by row, left click for the weft over a crossing and right click under it.
      A wrong crossing is a mistake that costs quality, like a knapping mistake.
    - **Built (first draft, `Weaving`, recipe kind `weave`):** a recipe lists `weave` rows of X (over) and O (under).
      Weaving is its own skill, and its `extras` are used when it's finished.
      Too many mistakes unpick the work: the stock comes back and nothing is used.
      The basket fish trap is now woven (6 rows of 8, plain weave, up to 4 mistakes) and keeps its outputs.
      Mats and withy baskets have no items yet; they can use the same recipe kind when they're added.
- **Food caches (decided by Block, 2026-12-16):** once wildlife arrives, animals raid stored food.
  Raised caches out of reach and sealed or covered pits protect it; open storage near camp draws animals.
  This adds raiders to the spoilage and storage plan (see "Bowls and food storage" under "Tool stages").
  - **Built (M4.1 batch 5, first draft, `Raiders`, numbers in `data/animals.json` "raiders"):** each whole game hour, placed storage holding food may be raided while no player is within 12 m: an active raider species (the wolf on its night hours; the fox once it is built) takes 1 to 3 portions, and the storage's lines say what got in.
    The chance scales with the container's `raid_mult`: an open basket 1, a split-plank box 0.5, a lidded bark box 0.6 and 0.15 once sealed with pitch, a storage pit 0.5 lined with grass and 0.35 with bark (covered pits).
    A burning fire within 8 m cuts it to 0.4x.
    The **raised food cache** (3 poles, 8 withies, 4 cordage: a pole tripod with a withy platform hung high) is out of reach (`raid_mult` 0), holds a 3 x 3 grid and stays where it is set.
    The numbers, the fire's effect and the tripod form are first drafts (Block decided that raised caches protect food, not their exact form; the hide bag hung from a branch suggested under storage is still open).
    Raiders seen near camp now also walk to the storage as animals (`WalkIns`, the animal AI pass's F; Block, question 220).
    **Decided (Block, 2026-12-21, Q971):** raiders and scavengers take food left lying on the ground first.
    Built on main: an item of food on the ground is raided each game hour like an open basket (`Raiders.step_ground`, `ground_mult` 1), a raid on a store takes unguarded food lying within 12 m of it instead, and a walking-in fox or wolf heads for ground food before storage.
- Husbandry (capturing and penning small animals) moved to M5, after M4.1's animal AI, beside its pens (placed by Block, 2026-12-16).
- **Tanning with oak (decided by Block):** oak galls and oak bark tannin, beside brain tanning (see "More wild plants" under M4).
  Oak bark tanning in the lidded soaking jar is a first draft on main (pull request 672, question 3534 (b)); oak galls are not built for now (Block, question 3904 (a)).
- **Uses of grass (decided by Block):** grass stuffed into clothing and footwear for insulation; a grass broom or brush for cleaning hides; green grass on a fire as a smudge, to smoke hides and fish and keep insects off (see "Tall grass" under M4).
- **Wild animals (decided by Block, 2026-12-16):** the species M4.1 adds, chosen for the oak, birch, pine and spruce setting with its streams, river and ponds.
  Each one supplies something an M4.1 tool or process already needs.
  The details of each (numbers, behaviour, where it lives) are first drafts when built.
  - **Fish and shore:** brown trout in streams; pike and perch in ponds and the river; eel, caught in the weir and eel traps (a Mesolithic staple in Denmark); crayfish and freshwater mussels gathered by hand in the shallows, protein before any tool, with mussel shells as scrapers.
  - **Small game and birds:** hare, for snares; grouse, for the throwing stick; ducks and geese on ponds, for feathers (arrow fletching), down and eggs (spring eggs once seasons exist); beaver, for fur, fat and castoreum, with dams that pond streams.
  - **Large game:** red deer, for antler, hide and sinew, and the target of pit traps and drive fences; roe deer, smaller and easier; wild boar, dangerous when cornered, for tusks, hide and fat.
  - **Predators and raiders:** the wolf (already planned) at night; the fox, for fur and as a raider of food caches.
  - **Built (M4.1 batch 5, first draft; numbers in `data/animals.json`, models in `AnimalModels`):**
    - **Fish:** pike and perch spawn only in wide water (`wide_water`: the ponds and the river, not the narrow streams); trout anywhere; eels anywhere, out at night.
      The fish trap now also catches perch and eels, the net perch and pike, the gorge line pike, perch and eels.
      Gutting gives raw fish (pike 3 and a bone, eel 2 and fat).
    - **River and lake fish (asked for by Kyle, 2026-12-24; he picked all six proposed):** the Atlantic salmon, grayling, roach, bream, tench and burbot, each keeping to the water and months its real counterpart does (`FishWaters`: `current` fast, slow or still, and `months`; the salmon in fresh water only on its late summer to late autumn run, the tench lying up through autumn and winter).
      First draft on main (pull request 688), seen on Kyle's PC (2026-12-24); see `docs/design/river-fish.md`; open questions 3990 to 3993 (`docs/questions/q3990-river-fish.md`).
    - **More river and lake fish (asked for by Kyle, 2026-12-24: "work on more fish with the same rules as the last", "make them follow habits of the real fish"; he picked all eight shown):** the Arctic char (cold lakes only, `cold_c`), chub, dace, minnow, bullhead, barbel, rudd and the Atlantic sturgeon (at sea, up the big rivers in late spring), each with its real water, depth, bed, hours and shoals.
      First draft on main (pull request 762, after pull request 688), seen on Kyle's PC (2026-12-24); see `docs/design/river-fish.md`; open questions 4610 to 4613 (`docs/questions/q4610-more-river-fish.md`).
    - **Chum, fish ponds and stone tidal weirs (asked for by Kyle, 2026-12-24: "maybe fish farms as well", "fish traps", "with chum bait"; built in three pull requests, one per system):**
      Chum: raw fish or fish skins pounded in the mortar bait a basket fish trap or net, drawing every fish it catches 2.5 times as often for a day; first draft on main (pull requests 771, 774 and 782, carried together).
      Fish ponds: a trout, perch, eel, tench, roach, rudd or bream lifted out of a basket trap or net while you carry water comes out alive (dying after 3 game hours out of water), and let into a closed pond (still water cut off from streams and the sea, up to 900 blocks) it is kept, spawning there in its months if it is a carp-family fish or perch, and caught again by a trap set in the pond; first draft on main (pull requests 771, 774 and 782, carried together; built on pull requests 762 and 771); see `docs/design/fish-ponds.md`.
      Stone tidal weirs: dry stone fitted on the bared sea flats at low water, in arms leading to a basket trap or net, multiply its catch on the falling tide (2 times for one arm, 4 for a V) and bring in flounder, herring and young cod; first draft on main (pull requests 771, 774 and 782, carried together).
      Open questions 4620 to 4629 (`docs/questions/q4620-fishing-chum-ponds-weirs.md`).
    - **Shore (`habitat: shore`, dry land within 4 m of water):** mallard and greylag goose (pluck for 10 or 20 feathers, then meat, bone and fat) and the beaver (out from dusk to dawn; pelt, fat, meat).
      Down and castoreum are built (M4.1 leftovers); eggs from the live birds and beaver dams are not.
    - **Large game (forest):** red deer and roe deer run from far off (35 m and 25 m) and fast.
      Skinning gives a hide, jointing gives much meat, bone, sinew, fat and brains; a red deer also gives an **antler** item, worked into a soft hammer, a pick, tines or, with a burin, blanks (see "Antler working" above).
      Pit traps now take both deer and the boar.
      Drive fences are built (M4.1 leftovers); they also drive goats and sheep (question 421, `Herding`).
    - **Wild boar (`charge`):** it turns on a player who hurts it or comes within 5 m, runs at them and gores (14 health a hit) until 3 hits or heavy wounds drive it off.
      Tusks are not an item yet.
    - **Red fox:** night and dawn, forest, for its pelt; snares and deadfalls catch it now and then, and it raids placed food stores (`Raiders`).
    - **Hides:** beaver and fox pelts are fur (scrape, brain-tan and smoke into tanned fur, or dry into rawhide); red deer, roe deer and boar hides are dehaired for leather (a red deer hide gives 3 leather, roe and boar 2) or dried into rawhide; every rawhide cuts into thong.
      **Clothing from them (decided by Block, 2026-12-17: new garments plus fur swaps; built, first draft):** the fur cloak (2 beaver or 4 fox furs), foot wraps and mitts (1 beaver or fox fur each) can be made from the new furs too, and a new **fur hat** (hat slot; 1 beaver or fox fur) is added.
      Deer and boar leather makes a **leather tunic** (shirt; 2 leather, 4 cordage), **leather leggings** (pants; 2 leather, 3 cordage) and **moccasins** (shoes; 1 leather, 2 cordage, can be stuffed with grass).
      Leather is less warm than fur and keeps more of it wet; fat or beeswax treats it like fur.
      A piece's warmth comes from its quality, which the fur's `warmth` trait already raises (beaver is the warmest).
      The player model draws each piece in its own fur or leather colour (`Clothing.worn_materials`, `PlayerModel` `worn["mats"]`).
    - The new models reuse the hare, wolf, grouse and trout fur, feather and skin layers, tinted per species; layers of their own can follow.
  - **Small life:** wild bees in hollow trees, smoked out with a smudge for honey and beeswax (beeswax mixed into resin glue); beetle grubs dug from punky logs; bird eggs and snails; mosquitoes and biting flies near water in warm weather, which the grass smudge keeps off.
- **Later wild animals (decided by Block, 2026-12-16):** brown bear (rare and very dangerous; fat and fur) and lynx, plus elk and aurochs, which need far more room than the phase 1 map.
  They come with world generation phase 2 (chunk streaming and larger maps), after M4.1's animal AI exists.
- **Built (first draft, asked for by Block, 2026-12-16): the wild foods gathered by hand,** outside the animal AI (rules in `WildFoods` and `Bees`, numbers in `data/items.json` and `data/plants.json`).
  Crayfish and mussel beds lie in the shallows, snails in damp grass near water, duck and goose nests near water and grouse nests in the forest: all are patches in the plant framework, gathered with E and coming back after some game days.
  Raw crayfish, mussels and snails cost health when eaten (`raw_risk`); roasted or boiled they are safe.
  Mussel beds also give an empty shell.
  Beetle grubs live in dead fallen logs, mostly punky ones (E breaks the log open; they don't come back).
  About one oak in ten holds wild bees: a smouldering ember right-clicked onto the tree smokes them calm for half a game hour, then E takes a honeycomb; unsmoked bees sting for 15 health, and a robbed hive builds a comb back every 10 game days.
  Eating a honeycomb leaves its beeswax (`eat_leaves`).
  Every number is a first-draft choice, open to change.
- **Beekeeping (asked for by Block, 2026-12-16; first draft built):** hives in the forms people could make with Stone Age tools.
  Honey hunting from wild nests is the oldest form (rock art at the Cuevas de la Araña, Spain, about 8,000 years ago), and Neolithic farmers across Europe used beeswax from about 9,000 years ago ([Roffet-Salque et al. 2015](https://www.nature.com/articles/nature15757)).
  Hollowed log hives and bark hives are the traditional forest forms, known from later history rather than Stone Age finds; fired-clay tube hives (Tel Rehov, about 900 BC) and woven or straw skeps come with later ages.
  - **Built:** wild bee oaks show a dark hollow with comb low on the trunk.
    Two craftable hives: a **log hive** (raw timber charred and scraped hollow beside a fire, an entrance cut, a bark cap lashed on; up to 4 combs, one per 8 game days) and a **bark hive** (birch bark rolled two layers deep and stitched with root lashing, with a bark cap; up to 3 combs, one per 10 days, lighter).
    Set one on the ground; once a game day a swarm may move in from a wild bee tree within 50 m (kept hives must be set within reach of wild bees, decided by Block; a hive with none in range stays empty) (15% or 12% a day, three times that when beeswax is rubbed inside as bait).
    Smoke the bees with a smouldering ember, then E takes a comb; unsmoked they sting.
    **Taking the last comb drives the colony out**, wild or kept: leave one to keep the bees (a wild tree stays empty for 20 game days).
    An empty hive is picked up with E.
    Every number is a first-draft choice, open to change.
  - **Tie-ins (asked for by Block, 2026-12-16: "work on all of them").
    Built:** flowering patches (dandelion, willow, ramps; `bee_forage` in `data/plants.json`) within 30 m of a kept hive speed its combs (4 or more patches: combs 25% faster; none: 50% slower), and patches near an occupied hive regrow 30% faster once picked (pollination).
    Each comb taken also gives **propolis**, which heals a little when eaten (10 health) and seals a bark container like pitch.
    Honeycomb heals 3 health when eaten.
    **Mead:** honeycomb right-clicked into a full watertight container (sealed bark or better) dissolves into honey water (the wax comes back as beeswax) and ferments into mead over 7 game days; sips then give food energy.
    **Honey-preserved food:** cooked meat or fish sealed in honey keeps about 3 months.
    **Honey flatbread:** acorn meal or cattail flour baked with honey.
    Every number is a first-draft choice, open to change.
  - **Tie-ins on the plan, not built yet (asked for by Block):** overwintering (swarming once a year is on main, `BeeForecast`); waxed tinder that resists damp (needs weather and rain); bowstring wax (with bows, Stage 2); wax polish for leather (with hide work); candles and fat lamps (M5) and lost-wax casting (M8) were already planned.
  - **Hive raiders (asked for by Block, 2026-12-16; first draft built on `claude/project-thread-777p0v`, 2026-12-21).** Block chose the badger and the brown bear together (2026-12-21), both as real animals (`HiveRaiders`, numbers in `data/animals.json` "hive_raiders").
    The **badger** (new species: night, forest, flees people) digs at hives on the ground: it eats a comb or two, and the brood with the last of them (the colony leaves), and leaves the hive tipped over; a tipped hive makes no comb until E sets it upright.
    A hive set on a post or wall top, a metre or more above the ground on every side ("raised", worked out when it is set down), is out of a badger's reach.
    The **brown bear** (new species: forest, about on 30% of days from day 4, asleep all winter; charges a player within 6 m or one who hurts it, like the boar, and hits for 30) reaches any hive, raised or not, takes every comb, and claws wild bee nests open too.
    Unseen raids are rolled each game hour on kept hives with nobody within 12 m (less by a burning fire, none with a kept dog near); live raiders near a hive walk to it (`WalkIns`).
    Both are hunted and skinned: badger and bear pelts scrape, dry and tan like the others; a bear fur makes a whole fur cloak, a badger fur a hat or mitts.
    **Bears keep off fire (Block, question 1331, 2026-12-21; built on `claude/project-thread-6kltav`):** a lit fire within 8 m of a hive or wild nest keeps the bear off it entirely, and a lit fire within 6 m of you (or of it) stops a charge, so a camp's fire is safe from bears; badgers are unchanged (a fire only makes them raid less).
    **Liquid honey and mead (Block, question 1332, 2026-12-21; same branch):** liquid honey poured from a container into a set-down container full of water starts mead by measure (up to two combs' worth), and a jar of honey in the off-hand replaces a comb in the honeyed meat, fish and flatbread recipes (hold R; 0.15 L each).
    Open: questions 1330, 1333 to 1336 (`docs/questions/q1330-hive-raiders.md`); 1440 to 1444 (`docs/questions/q1440-bear-honey-pit.md`) are answered as built.
  - **Sting protection (asked for by Block, 2026-12-16; first draft built on `claude/project-thread-777p0v`, 2026-12-21; `Stings`).** Each worn garment's `sting_guard` takes its share off a sting (fur hat 20%, mitts, fur cloak and leather tunic 15%, leather leggings 10%, cloth less), up to 80%: the face stays bare.
    A **green-grass smudge** fire (the existing `Smudge`) within 4 m of a nest calms the bees like a smouldering ember.
    Bees sting while a hollow is cut open (8 health), while comb or brood is taken (15), and harder (x1.5) about a felled bee tree.
  - **Where it stands (for whoever picks it up):** the hand-gathered wild foods and beekeeping plus the tie-ins are all on main (PR #69; the beekeeping PR #70 was merged into it).
    Next step: build the unbuilt tie-ins above as their prerequisites land.
    Rules live in `scripts/gameplay/bees.gd` (`Bees`) and `wild_foods.gd` (`WildFoods`); icon art comes from the generator script `icons_wild.py` (Block has the generator scripts).
  - **Later:** tree beekeeping (a cavity cut into a living tree and closed with a board) with metal tools; clay tube hives with pottery (built, Block's question 244, branch `claude/project-thread-c6touw`); woven skeps with weaving; seasons (swarming in spring, harvesting in late summer) once seasons exist.
  - **Honeycomb plans (asked for by Kyle, 2026-12-20; every recommended answer chosen by Block, 2026-12-21; first draft built on `claude/project-thread-777p0v`, `BeeNests`, `BeeNestViews`):** Kyle asked for plans for honeycomb after seeing a wild bee tree in the game, where the hollow is drawn as a dark box standing off the bark with a flat yellow panel on it (`EntityViews`, the `Bees.has_hive` part of the tree model).
    The plan below is a first proposal; each choice in it is one of questions 1040 to 1045 (`docs/questions/q1040-honeycomb.md`) until Kyle or Block answers it.
    - **The nest opening:** a real wild colony shows only a narrow entrance, a knot hole or crack often darkened with propolis, with bees coming and going; the combs hang out of sight inside the hollow.
      Draw the opening set into the drawn trunk's surface (the pack oak's girth at that height, as question 1030 asks for sap scars), not standing off it, with bees about it like the kept hives (question 1040 for how high up).
    - **Combs inside:** wild combs are parallel wax sheets hanging from the roof of the cavity, about 3.5 cm apart centre to centre, with capped honey at the top and back and brood lower down nearer the entrance.
      Opening the hollow shows them as voxel slabs, one per comb left, so the player sees how many are left before taking the last (question 1041).
    - **The honeycomb item:** a voxel model of a cut piece of comb with its hexagon cells and pale gold capped honey, and an icon to match (following `docs/texture_style.md`, shown to Block before it goes in).
    - **Brood comb** as a food of its own (question 1042), **liquid honey drained from crushed comb** apart from the wax (question 1043), **combs seen in a kept hive** (question 1044) and **felling a bee tree** for its combs (question 1045).
    - Builds on the honeycomb and hive rules in `Bees`; a new item gets its icon and model in the same branch.
    - **Decided (Block, 2026-12-21):** questions 1040 to 1045 all take their recommended option (a).
    - **Built (first draft):** the wild nest is a narrow propolis-dark crack set into the trunk 1.3 m up, with bees about it, and bee oaks are drawn as pack oaks like the rest; right-click an axe or adze onto the tree to cut the entrance wider (stings unless calm), which opens the hollow and shows one comb slab per comb left; only then does E take comb.
      After the last honey comb, E cuts out the **brood comb** (fat and protein, keeps about a day and a half, roasts), which always drives the colony out; an abandoned nest keeps its brood for a day.
      E on a kept hive first **lifts its cap** and shows the combs built (drawn standing in the open top, the cap set beside); E again takes one while the cap is up (half a game hour).
      A **felled bee tree** carries its broken hollow onto the log with its combs less one smashed: E takes them, angry bees sting for 3 game hours unless smoked, and the colony is lost.
      **Honey:** right-click a comb onto a set-down container that doesn't leak: it is crushed in, the wax comes back, and after 6 game hours it has drained into liquid honey (0.15 l a comb, sipped for the comb's energy).
      New voxel models and icons for the honeycomb (capped hexagon cells, honey at the broken edge) and the brood comb (`tools/items/bee_raider_art.py`), pending Block's look (question 1336).
      **Redrawn (asked for by Kyle, 2026-12-23; on main, pull request 539):** the honeycomb's model and icon have true hexagon cells sunk between raised pale wax walls, most capped, some open on darker honey, the cut sides showing the honey-filled cells and the midrib, and honey running from the broken edge; the brood comb (and its roasted form) has the same cells with tan capped brood, white grubs in open cells and a few cells of pollen (`comb_boxes` in `tools/items/bee_raider_art.py`).
      **The nest round the combs (asked for by Kyle, 2026-12-23; first draft on main, pull request 541):** an opened hollow shows the nest itself, propolis lining the hollow, old dark wax at the roof where the combs hang and a lumpy skin of old comb and propolis across the front, broken open wider with each comb taken (Kyle chose drawing it inside the hollow over a nest hanging in the open); it is drawn only, and taking comb is unchanged.
      **Seen from outside (asked for by Kyle, 2026-12-23; pull request 541):** a closed nest has a longer crack with a propolis lip standing out of the bark, comb glimpsed inside, a stain down the bark, and about 28 bees flying in and out of it.
    - **Bee nests foretell the winter's snow (asked for by Kyle, 2026-12-23; first draft on main, pull request 583, `BeeForecast`):** wild colonies move to a new spot each year, and the spot they pick tells how much snow the coming winter will bring: nests set higher up the trunk mean a snowy winter, nests set low mean a light one.
      Kyle gave this as his answer to question 1040; Block's answer to it (nests stay within reach from the ground) stands alongside it, so the height range is question 3011.
      In real life this is weather lore (the same is told of hornets' and wasps' nests) rather than a proven effect; in the game it is a deliberate rule so a careful player can read the coming winter from the bees.
      The game can know the winter ahead because the weather is noise from the world seed (`Weather.at`), so the coming winter's snowfall at the nest's latitude can be summed ahead at a coarse step when the bees pick their spot.
      **Decided (Kyle, 2026-12-23):** the bees move when a colony swarms in late spring, and the swarm's new hollow already reflects the winter ahead (question 3010); nests stay within reach, about 0.8 m up for a light winter to 2 m for a deep one, so Block's answer to question 1040 stands (question 3011).
      **Decided (Kyle, 2026-12-23):** the sign is usually right: nest height follows the real coming snowfall with some scatter, so one nest can mislead but several agree (question 3012); kept hives show it too, sealing their entrance narrower with propolis before a deep winter, shown by the hive's look and the inspect text (question 3013).
      **Decided (Kyle, 2026-12-23):** the field guide's bee page tells the lore ("bees that nest high expect deep snow") and the player judges the height themselves; the inspect text doesn't name the forecast (question 3014).
      All of questions 3010 to 3014 are answered (`docs/questions/q3010-bee-snow-forecast.md`).
      **Built (pull request 583):** each hollow has its own height, 0.8 to 2 m up; the colonies move at the late-spring swarm and take hollows near the height that matches the winter ahead, so most nests agree and one can mislead; kept hives wall their entrance down with propolis from late summer before a deep winter, on the model and in the inspect text; the field guide's bee page tells the lore.
      More oaks have a hollow (a quarter, up from a tenth) since only some hold bees in a year; how it works is in `docs/design/wild-foods-and-bees.md`.
      Not tried on a graphics card yet: the propolis seal on kept hives; next step: Kyle looks at the seal and at nest heights in play.
- **Birch sap and syrup (asked for by Block, 2026-12-17: "sap and birch syrup"; first draft built, `SapTaps`, `SapViews`).** Birch sap tapping is a recorded northern European practice (the Sami, Finns and Balts drank it every spring), and birch bark containers and spouts need nothing past Stone Age tools.
  **Built:** a **sap spout** is carved from a stick (cut, split, hollow a channel, taper the end).
  Right-click it onto a standing birch with an awl, sharp flake or knife carried: it bores the bark and drives the spout in (the tree keeps `tap`, saved with it).
  Right-click an empty container (or one already holding sap) onto the tapped tree to hang it under the spout; sap runs into it at 0.15 l an hour (less from a poorly made spout) until the bore heals over 14 game days after tapping, worked out from the clock when the container is looked at or taken.
  E takes the container down, then pulls the spout out for reuse; felling a tapped birch drops the spout and spills the container.
  The spout and hanging container are drawn on the trunk (`SapViews`, plain colours for now).
  Bores and scars sit on the drawn trunk's surface (Block, 2026-12-21, Q1030; `TreeBark`).
  **Birch syrup:** a pot of sap on a fire (bark pot on embers or a fired pot) or a tub boiled with hot stones boils its water off; once only syrup is left it becomes `birch_syrup` portions (one per 2.5 l of sap, about the real 1% sugar) taken out with E like boiled food, and the pot is left empty and whole.
  More sap can be poured into a pot on the fire to keep boiling it down (a 1 l bark pot alone holds too little sap for a portion).
  Birch syrup is food (90 kcal a portion) that keeps for months.
  Sap is also drunk from the container like water, faintly sweet (35 kcal a litre, liquids `kcal_per_l`, `Liquids.sip_kcal`).
  The sap is the water carriers' `birch_sap` liquid (stack `liquid`, amount in `water_l`), plus `sugar_l` for how much sap's worth of syrup it holds.
  Numbers in `data/items.json` (`sap_spout` "tap", `birch_syrup` "from_sap").
  Every number is a first-draft choice, open to change; Block answered questions 261-265 (2026-12-18): sap ferments into birch wine, the 2.5 l ratio stays, sap runs only in early spring, syrup sweetens flatbread first, and a healed bore leaves a scar.
  - **Where it stands:** built on `claude/project-thread-l15r0f`, stacked on the water carriers branch (PR 163, liquid kinds; `Liquids.transfer` and `empty` carry and clear `sugar_l`).
    Next: seasons (sap only in early spring, question 263) once world generation phase 2's seasons land (`SapTaps.season_mult` is the hook).
  - **Block's 2026-12-18 answers (first draft built on `claude/project-thread-izmrp6`):** sap runs only around the thaw, from late winter into early spring (`tap.season`: days -12 to 16 of the year, easing in and out), weaker on cold nights (`tap.cold`), summed hour by hour (`SapTaps.season_mult`, question 263; a fixed climate always runs).
    Sap left `ferment_hours` in a container that doesn't leak becomes the liquid `birch_wine` (`SapTaps.ferment`, from the curing pass for carried sap, storage and set-down vessels; `sap_h` on the stack is its litre-weighted age; question 261).
    A spout pulled out leaves a healed scar (`tap_scars`, drawn by `SapViews`; the next bore goes `scar_step_deg` further round; question 265).
    Birch syrup is an `alt` on both honey flatbread recipes (question 264).
    Open: question 453.
- **Uses of the wild animals' products (asked for by Block, 2026-12-16):** built where marked; the rest is placed with the work that needs it.
  How each one works is decided when it is built.
  - **Built:** every new food roasts on a fire and boils in a pot (eggs and grubs roast; shellfish and snails roast or boil); honeycomb is a high-energy food that keeps for months; beeswax melted into warm resin makes spruce pitch in place of wood ash (a new recipe), so it seals containers and glues hafts like any pitch; a mussel shell is a tool that scrapes resin and peels bark (slower than a flake) and scoops ash from a fire pit.
  - **M4.1:** grubs, crayfish and snails as bait for the gorge and fish traps; feathers for arrow fletching, down for bedding and stuffing clothing; antler for the pressure flaker, soft-hammer knapping (cleaner flakes) and barbed points; bone for awls, needles, gorges and fish hooks, and fish bones for fine needles; sinew for bowstrings and lashing; beaver incisors as a carving chisel; boar tusks as scrapers; castoreum as a scent lure for traps; fish skin, hooves and hide scraps boiled into glue; bladders and stomachs as water containers; fox, wolf, beaver and hare pelts for clothing; animal fat for food, fat lamps and waterproofing; beeswax rubbed into cordage to waterproof it; honey and smoking to preserve food (see "Spoilage and preservation").
  - **M5:** eggs, fat or plant gum as binders for ochre paint (pigments); down and feathers in bedding; beeswax with fat for lamp and candle fuel.
  - **M8:** beeswax for lost-wax casting of copper.
