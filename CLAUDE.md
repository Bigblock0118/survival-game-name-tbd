# Survival crafting game: rules for Claude Code sessions

A hardcore, realism-focused survival crafting game: Stone Age → copper/bronze/iron → industrial.
Read `REPORT.md` first: it describes the current milestone, what changed and what is still open. Then read `ROADMAP.md`: it has the full plan, with every milestone, feature and open decision discussed so far.

## Deciding what to do next: follow ROADMAP.md

`ROADMAP.md` is the agreed plan for this game. Base every decision about what to build, and how a feature should work, on it. Don't work from a general idea of what a survival game needs.

- **Choose work from the roadmap.** Take the next milestone in its status table, or an item the person you're working with names. Anything the roadmap doesn't list is new scope: propose it before building it.
- **Every game mechanic is an early draft.** Everything built so far (M0 to M3.2 and M4's fire, described under "Current design" below) may be updated as the game progresses. Improve it when the work calls for it, and propose a large rework before starting it. When you change a mechanic, say what changed and why in the pull request, and update "Current design" and `ROADMAP.md` in the same branch.
- **Leave alone only what would break the game or is certain to cause conflicts.** Those things are listed under "Leave alone" below. Change one only after both developers agree.
- **Open questions stay open until someone answers them.** Don't pick an answer for a question listed under "Open questions" in the roadmap. Ask the person you're working with, and offer options with a recommendation. A choice that the roadmap doesn't cover is handled the same way: ask, don't guess.
- **Change the plan only in the open.** Record an answered question, a new decision, a new feature, or a milestone added, moved or split in `ROADMAP.md` in the same pull request. That way both developers see it and review it. Update the roadmap's status table when a milestone ends.
- **Record every plan and direction you're given in `ROADMAP.md`.** When anyone working on the game (either developer, or anyone else contributing) gives you a decision, a plan for a feature, a change of priority or a rule for how something should work, add it to `ROADMAP.md` on the branch you're working on, in the same pull request as any code that follows from it. That way every contributor, and every Claude session, works from the same direction.
  - Put it where it belongs (its milestone or section), mark it decided, and close the open question it answers.
  - Say who it came from, so others know whom to ask about it. In the roadmap the two developers are **Block** and **Kyle**: for example "(decided by Block)" or "(asked for by Kyle)".
  - A pull request description, commit message, chat or `REPORT.md` is not enough on its own: `REPORT.md` says what was built, `ROADMAP.md` says what is intended.
  - Rules for how to work on the project, rather than what the game should be, go in this file instead.
  - Your own suggestions are not direction: list them as open questions until someone agrees to them.
- **Both developers (Block and Kyle) have equal authority.** Each of them can decide how a feature works and how it is implemented, and their decisions count the same. Treat direction from either one alike, whichever of them you're working with.
  - Changing or reversing a decision the other developer made (as recorded in `ROADMAP.md`) needs both to agree. Until they do, record it as an open question with both views, and keep building to the recorded decision.
  - Changes to anything under "Leave alone" already need both to agree (see below).
- **If the code and the plan disagree,** `ROADMAP.md` and this file say what is intended. When the code or `REPORT.md` doesn't match them, point out the mismatch instead of silently picking one.

## Leave alone: what breaks the game or causes conflicts

Everything else is open to change. Don't change these unless both developers agree first:

- **The engine and language:** Godot 4.8 stable and pure GDScript. Another version or language breaks the project for the other developer.
- **The rules under "Engine and code" below.** Each one is there because breaking it caused parse errors, broken shared tables or slow threads.
- **The rules under "Architecture" below.**
  - All changes go through `GameAuthority.request_*`.
  - State is keyed by ID, entity IDs are stable, timing uses game time only, and the save file is the authoritative state.
  - Breaking any of these breaks saves and the path to co-op.
- **Save compatibility.** When the save format changes, bump `SaveSystem.VERSION`, so that old saves are refused instead of loading wrong.
- **The structure of the data files.** Tune numbers in `data/*.json` freely. If you rename or remove a key, item ID or recipe ID that other code or data uses, update every place that uses it, and `GameData`'s validation, in the same branch. Otherwise the game fails at startup.
- **The smoke test and the CI gate.** Keep `tests/smoke_test.gd` and `.github/workflows/smoke-test.yml` working (see "Workflow").
- **The `.uid` and `.import` files.** Godot needs them committed. Don't delete them.
- **Changes certain to cause merge conflicts:**
  - Renaming, moving or reformatting whole files.
  - Changing a function that other systems call without updating every caller in the same branch.
  - Large rewrites of the shared files (`game_authority.gd`, `main.gd`, `data/items.json`). Keep edits there small and focused.
    - `game_authority.gd` was split into focused helpers before the rest of M4 (planned by Block, agreed by Kyle): `Digging`, `Felling`, `Settling` and `PlayerSurvival`, besides `Gathering`, `Workpieces`, `Fires`, `Firewood`, `Woodpiles`, `WaterContainers`, `Boiling`, `HotStones`, `DryingRacks`, `FireHardening`, `Resin`, `Spoilage`, `Mortars`, `Sparks`, `HeatTreating`, `Smoking`, `Bowls`, `Shapes`, `LeafLitter`, `Animals`, `Hunting`, `Butchery`, `Traps` and `Storage` (which took over `FoodStores`). Keep it that way: put a new system's logic in a focused helper that the authority forwards to, and keep only the `request_*` gateway and the wiring in the authority.
  - Working on a system the other developer is already changing. Check the open branches and pull requests first.

## Engine and code

- **Godot 4.8 stable only.** No other version, and no beta builds.
- **Pure GDScript.** No engine modules, GDExtensions, C# or plugins. The voxel world is our own sparse implementation.
- **Declare explicit types where `:=` can't infer them.** Several parse errors came from this. These are the patterns that have broken:
  - A ternary such as `var a: Array[String] = [...] if c else [...]` yields an untyped Array. Assign first, then reassign in an `if`.
  - Values read from a `Dictionary` or an untyped `Array` are Variant. Write `var x: int = d["k"]` or use `int(...)`, not `var x := d["k"]`.
  - `Variant` slots (inventory stacks can be `null`) need `var st = ...` or an explicit `Variant`, never `:=` from a function that returns Variant.
- **Don't name a static function after a built-in `Script` or `Object` method.** For example, `ToolDefs.is_tool()` resolves to `Script.is_tool()` and fails with "Expected 0 arguments". That's why it is `is_tool_item()`. The same goes for `Object` virtuals such as `_get`, `_set` and `_init`: a static `_get(a, b, c)` fails to parse ("signature doesn't match the parent").
- **Static vars on `class_name` scripts can be re-initialised** when another script first touches them. Shared tables live in `Engine` metadata behind accessor functions (see `GameData`).
- **Worker threads** (WorkerThreadPool mesher and generator): call only static functions and touch only locals and packed arrays. Method calls on script objects, or reading another object's properties, from several threads were measured 8–17× slower.
- The Godot debugger (editor F5) serialises worker threads. `WorkerThreads.count()` drops to 1 when it's attached. Take real thread numbers via `run_without_debugger.bat`.
- **Numbers with units shown to the player go through `Units`** (`Units.temp`, `temp_diff`, `mass`, `length`, `small`, `volume`), never a hard-coded "°C", "kg" or "m", so the metric/US setting applies. Guide text in `data/guide.json` writes them as `{c:37}`, `{dc:10}` or `{m:5}`.
- **Game data lives in `data/*.json`** (blocks, materials, curing, items, quality, carrying, durability, test kit, recipes, survival, fire and the field guide text) and is validated at startup by `GameData`. Tune numbers there, not in code.

## Architecture (co-op ready; solo first)

- **All world and inventory changes go through `GameAuthority.request_*`.** UI and player code never edit the world or the inventory directly.
- The tool used is the one in the selected hotbar slot, read by the authority. A client never claims it.
- State is per player and keyed by ID. Entity IDs are stable, timing uses game time only, and the save file is the authoritative state.
- When the save format changes, bump `SaveSystem.VERSION`.

## Current design (early drafts)

This is how the game works right now. All of it may change as the game progresses (see above). When something changes, update this list.

- 1 m blocks split into 2×2×2 cells of 0.5 m.
- Blocks are 16-bit **block states** from `data/blocks.json` (`BlockRegistry`; one state per combination of a type's properties, state 255 reserved). Chunks store 1-byte indices into a per-chunk palette (the first 64 states are every chunk's identity palette, so the generator writes raw bytes); uniform chunks share one array. Read block properties through `VoxelDefs.solid(m)`, `harvest_class(m)` and friends, or a table fetched once in hot loops; worker threads get tables through snapshots. A sparse per-block data layer (`VoxelWorld.set_block_data`) holds values with the game time they were set. Saves store palettes as block names; unknown names load as the `unknown` block. Today's 20 blocks must stay first in `blocks.json`, in `VoxelDefs` order.
- Shapes (M5 step 2, first draft): non-cube block states (`shape` in `data/blocks.json`, boxes in 1/16 m) drawn by the mesher's shape pass, collided with by `VoxelMover` (`VoxelWorld.cell_blocks_box`) and hit by `VoxelRaycast`. A shape is never solid and is placed and taken down as a whole 1 m block (`Shapes`); the item it came from is kept in the block's per-block data. Placed building parts need support (gravity, decided by Block): a solid block top or a post (`carries`) below; when that goes, the part falls as its item in Settling's waves. Natural terrain doesn't fall this way. First shapes: the wooden post (hewn from raw timber with an axe) and leaf-litter bedding (gathered with E under oaks and birches, `LeafLitter`; sleeping on it spares the bare-ground penalty).
- A placed cell is always the harvested form (loose dirt, rubble, cut sod), never the parent block, unless crafting makes a full block.
- Digging takes two steps: loosen or break the material in place, then collect it by hand (hold E) or with a spade. Loose material slumps.
- Digging cell by cell takes the same time as, or slightly longer than, a whole-block cut with an equal-quality tool (currently 1.05–1.13×).
- Trees are felled by technique: cut a notch on the side it should fall toward, then a back cut from the opposite side.
- Felling leaves a log. Cutting the log gives **raw timber**, which replaced the billet (the item ID is still `billet`, so recipes and saves keep working). Raw timber is worked into tools and crafting items, or split into firewood (M4: drop it and swing an axe at it; split firewood seasons faster than whole timber).
- Inventory:
  - A 6-slot hotbar plus a container worn on the back.
  - Full blocks stack to 16, partial blocks (cells) to 64, tools to 1.
  - Container size is the main carrying limit. Weight only slows you down.
- Quality:
  - Weighted mean of the parts, capped at the weakest part + 20.
  - Process modifiers are clamped to 0.6–1.1.
  - Stage ceilings: 40 / 70 / 100.
- Tools wear with use. Durability scales with quality.
- Crafting (M2, deepened in M3.1) is **pattern-based for now**: lay stock on a surface as a workpiece, choose a recipe, knap or carve grid cells off the edge to match the outline. The plan is to move to action-based crafting once the core systems are fleshed out; recipes describe only the target (outline, steps), so that switch changes the input, not the data. Recipes live in `data/recipes.json`.
  - Stone has visible flaws; the outline can be moved, turned or flipped before the first strike. Flaws near a strike raise the fracture chance; flaws left inside cost quality. The grid tints risky cells and the panel breaks the quality down.
  - A ruined knap leaves flakes and possibly a core (salvage).
  - Assembly jobs are ordered steps (hold LMB on the workpiece), each with its own tool and parts. A step can be optional (skipped when you lack what it uses, the last step too; gluing a hafted head with spruce pitch raises quality, and an `alt` lets it use ochre pitch first for more) or need a fire beside the workpiece (warming resin into pitch).
  - Worn stone edges and wooden points can be re-edged: full durability, a bit lower quality each time. A stone knife (a sharp flake in a handle) can instead get a new flake (`replace_part` repair).
  - Knapping, carving and assembly skills grow with practice and are kept through death.
- HUD (pass asked for by Block, first draft): exact numbers on every meter (Kyle, Q5); meters at their normal stage fade back. Status badges under the meters come from `HudStatus.badges` (losing heat, warmth sources, heavy load, low nutrients). F1 help is the `HELP` text split into pages at `## ` lines. An equipment screen with the player model is planned (ROADMAP, "HUD and equipment screen").
- A new game starts with **nothing**; the old tool kit is on the F6 debug panel.
- Survival (M3): meters live per player in the authority and step in fixed game-minute steps; numbers live in `data/survival.json`. Fire and shelter warm players through `GameAuthority.warmth_sources`. Water wets you in proportion to its depth where you stand (soaked at chest height). Death drops everything carried where you died and respawns you at the spawn point. Food comes from foraging (M4: wild plants in `data/plants.json`, gathered with E, regrowing over game days) and from F6.
- Fire (M4, first draft): numbers in `data/fire.json`, rules in `Fires`. Lay a tinder bundle on the ground, add sticks (kindling) and raw timber (fuel), and light it by holding LMB with a fire drill or bow drill. Stages: laid → tinder → kindling → fuel → embers → out. Lighting never fails by chance: damp tinder, a poor drill or cold, tired hands only add strokes. Only dry wood (seasoned or deadwood) catches from tinder or kindling, and green wood can't make a drill; dead fallen logs give dry wood from day 1. Burn time and heat come from the wood's species and condition. A fire warms players through `warmth_sources` and roasts food. Firewood and raw timber are fuel; split kindling and dry wood scraps get it going faster than whole sticks, and dry scraps are tinder. Splitting and kindling are swings at wood lying on the ground (`Firewood`). A digging stick laid on embers fire-hardens (more durability) in about 10 game minutes and chars if left too long (`FireHardening`). Amadou (from horse-hoof fungus on birches) catches an ember from a lit fire and carries it for a few game hours, to light laid tinder without a drill (`Embers`). A pyrite nodule (dug at the foot of the limestone hill) struck with carried flint or chert lights very dry tinder in fewer strokes than a drill, or any tinder when amadou is carried to catch the sparks (`Sparks`). Chert buried under a bare fire pit, with a fire burned over it and left to cool, comes out heat-treated: it knaps more cleanly (`HeatTreating`). A burned-out fire leaves a fire pit; ash builds up and chokes the fire at 2 kg until a wooden spade scoops it out as wood ash.
- Water containers (M4): birch bark stitched with spruce-root lashing (roots are dug near spruces). Right-click water to fill one (1 l); right-click elsewhere to drink a sip from it (`WaterContainers`). Leaking depends on how a container is made (`leak_l_per_hour` per item): stitched bark leaks until sealed with spruce pitch, at any time (right-click with pitch, or an optional last crafting step; `Sealing`). Set a filled one on a fire's embers as a pot to boil raw food into its boiled version; open flame or boiling dry burns it (`Boiling`). Hot-stone boiling (`HotStones`): heat hammerstones or chert in a fire (each heating may crack one), set a 3 l bark tub of water down, and move hot stones into it with wooden tongs until it boils. A full tub right-clicked onto stream water is set in the shallows, where acorns (gathered under oaks) leach into acorn meal over 36 game hours; boiling leaches them in an hour. A stone mortar set on the ground grinds acorns (ground acorns leach faster) and dried cattail roots (flour) when pounded with a hammerstone (`Mortars`); flour and meal bake into flatbread or boil into gruel.
- Spoilage and health (M4): each food has a fresh life and a spoiling time (`spoil` in `data/items.json`); a stack's `spoil` fraction runs 0–1 fresh, 1–2 spoiling, then it becomes rotten food (`Spoilage`, numbers in `data/survival.json`). Warmth speeds it, cold slows it, sunlight speeds food left out. Food auto-stacks only with close freshness; by hand it always merges, averaging. Eating spoiling food unboiled costs health and kcal; boiling makes it safe at lower quality. Health (0–100) recovers while fed, watered, warm and rested; 0 is death. A carried bowl is needed to bake flour or meal into flatbread and to eat gruel (`Bowls`). Food keeps longer in a lidded bark box (more so sealed with pitch) or a bark- or grass-lined storage pit dug in the ground; both are grid storage (`Storage`, with each container's `spoil_mult`).
- Wild foods (M4.1, first draft, asked for by Block): crayfish, mussel beds, snails and bird nests are patches in the plant framework (`data/plants.json` species, with an optional `tip`); raw shellfish and snails cost health when eaten (`raw_risk`). Beetle grubs live in dead fallen logs and wild bees in some oaks; a smouldering ember smokes the bees calm before E takes honeycomb, and eating the comb leaves beeswax (`eat_leaves`; `WildFoods`, `Bees`). Kept hives (log or bark, entity type `beehive`) are set on the ground; a swarm moves in only from a wild bee tree nearby (sooner when baited with beeswax), combs build over game days, and taking the last comb drives a colony out. The animals that move (fish, game, birds, predators) come with M4.1's animal AI.
- Animals (M4.1 batch 1, first draft): numbers in `data/animals.json`. `Animals` keeps hares (open ground), grouse (forest), brown trout (water) and, on some nights, wolves near each player (entity type `animal`, removed when every player is far off); prey runs from a close player, wolves close in, bite, keep out of firelight and give up when hurt. Movement uses the frame's real time; timers use game time. `Hunting`: left click strikes with a club, throwing stick or wooden spear, right click throws a throwing stick or spear (it lands on the ground); damage scales with tool quality. A kill leaves a `carcass` that `Butchery` works in ordered steps (skin or pluck, gut, joint) with a butcher tool into pelts, feathers, meat or fish, bone, sinew and fat; it spoils like raw meat. Smoke tests set `authority.wildlife = false` except in the animal test. Hazel coppice and willow shoots are cut (not pulled) into poles and withies (`dig.with: "cut"`). `Traps`: snares, deadfalls, basket fish traps and baited gorge lines (entity type `trap`) roll a catch each game hour for species that live there and are active; E takes the catch as a carcass.
- Tall grass (asked for by Block, first draft): numbers in `data/plants.json`, rules in `TallGrass`, drawn by `TallGrassView`. It grows on most exposed grass blocks (a seeded share is bare turf) and is not an entity: only pulled stands are saved, in the authority's `grass` state. E on the grass block pulls it by hand into fresh cut grass; a pulled stand grows back over game time. Cut grass makes grass twine (cordage with a grass part) and tinder bundles.
- Storage (asked for by Block): every container is a slot grid like Minecraft and Vintage Story (decided by Block), its shape in `data/items.json` (`container.grid`). A placeable container right-clicked onto the ground becomes placed storage (`Storage`, entity type `storage`) that keeps its contents; E opens its grid above your own, right-click puts the held stack in, and the panel's "Pick it up" takes it back (big storage only when empty). Moves into open storage use the `store:N` slot addresses of `Storage.view`, never saved. Built: the bark basket, a woven grass basket (worn), a coiled grass storage basket (placed only), a split-plank box (placed only) and the pack frame (worn). Planks are split from raw timber with wooden wedges driven by a wooden mallet (the "drive" crafting tool).
- World (world generation phase 1, first draft): a 512 × 128 × 512 map, generated whole at startup (no streaming yet). `WorldGenerator` builds biome layers (lowland forest, open plains, conifer hills with thin soil), a river that steps down from north to south, three streams that join it and ponds in hollows; each has its own water level. Moving water (first draft): the river and streams have a current (`VoxelWorld.water_flow`) that carries swimmers and floating wood or fibre items (`FloatingItems`); you swim with `Swimming` (float, Space up, Ctrl down, pull out at banks), hold your breath under water and can drown; water fills empty blocks the player opens beside or under it (`WaterFlow`), never rising above its level. Placement rules read `VoxelWorld.water_dist` (distance to the nearest water). World details (first draft): every stream starts at a spring pool in the hills (`VoxelWorld.springs`); the river has knee-deep fords with gravel bars and cobbles; reeds, rushes and sphagnum ring the ponds (`where: "marsh"`) and cattails grow in their shallows; cold water cools your core faster the deeper you stand (`water` section of `data/survival.json`); still pond water has a small chance per sip to make you ill for some hours unless boiled (`UnsafeWater`). Generated entities have ids 1..N and saves keep only the ones the player changed or removed (`GeneratedEntities`).
- Textures: every block in the game has 64×64 art per 1 m face in one texture array, mapped by world position so cells show their quarter. `data/textures.json` lists block faces (`top`, `side`, `bottom` or `all`, each a list of variants picked per block) and item icons; `BlockTextures` loads them and the mesher writes a layer per vertex. Standing trees and plants use the same array through `entity_textured.gdshader` (`entities` in `textures.json`: `bark.<species>`, `foliage.<species>`, `plant.<species>` sprites); fallen logs and stumps use `log_textured.gdshader` with `bark.<species>` on the sides and `endgrain.<species>` on the cut faces; built pieces use `surface_textured.gdshader` (`surface.*` and bark layers projected from three sides); items on the ground tint a `detail.*` layer with their colour. Wildlife is built by `AnimalModels` (joined parts with fur, feather and skin `surface.*` layers; `AnimalRig` animates them from their movement). Anything unlisted keeps its flat colour or drawn icon. Style rules: `docs/texture_style.md` (Block's style guide).
- Drying and retting take **game time**. Green wood seasons only stacked in a woodpile (`Woodpiles`): raw timber in 48 game hours, firewood in 24, kindling and scraps in 12. Fibre rets in 24 hours only while lying on the ground; birch bark instead dries in 24 hours only hung on a drying rack (`DryingRacks`; an item's `cure_where` overrides its material's rule). The rack also dries raw fish, meat, cattail roots and nettle tops into dried food that keeps far longer (`dries_into`, `dry_h`; faster in sun and by a fire). Right beside a burning or glowing fire the rack smokes raw fish and meat instead (`smokes_into`, `smoke_h`, `Smoking`): quicker, keeps longer, and hardwood smoke beats resinous softwood. Green or fresh stock works at lower quality. Crafted items keep the quality they were made with.

## Workflow

Two people work on this repository, each possibly with their own Claude session.

- **The smoke test is the gate.** `godot --headless --path . -s res://tests/smoke_test.gd` must exit 0, and end with "0 failed", before anything is merged.
  - `.github/workflows/smoke-test.yml` runs it on Godot 4.8 for every pull request, whoever wrote the change.
  - Never merge a red check. Never weaken or delete a check just to make it pass. When a mechanic changes on purpose, update its checks in the same branch and say so in the pull request.
- **Run it locally before committing** (and the boot test for UI or input changes):
  ```
  godot --headless --path . --import                    # after adding a class_name
  godot --headless --path . -s res://tests/smoke_test.gd  # exit 0, "0 failed"
  godot --headless --path . -s res://tests/boot_test.gd   # prints "BOOT TEST DONE"
  ```
  New behaviour gets new smoke-test checks in the same branch.
- **New items come with their art (decided by Block).** A branch that adds an item, placed piece or world object also adds its textures: an inventory icon in `data/textures.json` (the smoke test checks every item has one) and its look in the world, following `docs/texture_style.md`. Block has the Python generator scripts that made the current art.
- **Pull before starting** (`git pull` on `main`), then branch from it.
- **One system per branch.** For example: inventory UI on one branch, survival meters on another. Don't mix unrelated systems. Shared files such as `game_authority.gd`, `main.gd` and `data/items.json` change in small, focused edits so parallel branches merge cleanly.
- **Merge only through pull requests**, reviewed by the other person (or their Claude) before merging. The PR description says what changed, why, and how it was tested. Don't push to `main` directly.
- **Work in milestones.** At the end of each one:
  - update `REPORT.md` and the status in `ROADMAP.md`;
  - stop for review.
  - If the user asks for a zip, build it in `dist/`, which is git-ignored (exclude `.godot/` and `dist/`).
- **Don't expand scope unasked.** Raise open design decisions with the person you're working with instead of picking for them.
- Ask before rendering screenshots; prefer headless checks.
- Minimum spec target is an RTX 2060 with 16 GB RAM; keep performance in mind.
