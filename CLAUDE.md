# Stone and Embers: rules for Claude Code sessions

Stone and Embers (named by Block, 2026-12-19) is a hardcore, realism-focused survival crafting game: Stone Age → copper/bronze/iron → industrial.
Read `REPORT.md` first: it describes the current milestone, what changed and what is still open.
Then read `ROADMAP.md`: it has the full plan, with every milestone, feature and open decision discussed so far.

## Docs layout (changed 2026-12-18, asked for by Block): read this first

The plan, the design notes and the open questions used to live in three very long files, and nearly every pull request edited the same lines in them, so merging one PR made the others conflict.
They are now split into small files, one per part of the game:

- `ROADMAP.md` is a short index: the vision, the status table and links. The plan for each milestone or system is in `docs/roadmap/<part>.md`.
- Open questions are in `docs/questions/q<NNN>-<topic>.md`, one file per group.
  A new question takes its number from its pull request (see "Open questions" in `ROADMAP.md`).
- "Current design" below is an index.
  Each system's design is in `docs/design/<system>.md`, and the list of authority helpers is in `docs/design/authority-helpers.md`.
- New build reports go in `docs/report/` as new files, not in `REPORT.md` (see "Workflow").
- Rules that matter only for some files are in `.claude/rules/<topic>.md` (decided by Block, 2026-12-24): `frame-time.md` (worker threads, keeping frames short), `rendering.md` (UI look, materials, draw calls, video memory) and `ci.md` (when CI runs, Block's PC, the walk job, the lint).
  Claude Code loads each one by itself when a session reads or edits a matching file; the bullet it came from keeps its first line here with a link, and every agent reads the linked file before changing such files.
  They bind like this file, and the rules moved out of "Engine and code" are still under "Leave alone".
  The "Current design" list stays here until fewer open pull requests edit it.
- `docs/MOVED.md` maps every old heading to its new file, and says how to bring a branch started before the split up to date.

Wherever this file says to record something in `ROADMAP.md`, that means the plan file in `docs/roadmap/` (or `docs/questions/`) for that part of the game; update the index in `ROADMAP.md` only when a milestone's stage changes or a new file is added.
Wherever it says "Current design", that means the system's file in `docs/design/`.
Updating those files is what keeps `ROADMAP.md` and `CLAUDE.md` current.

How to edit these files so parallel branches merge cleanly:

- Put a change in the file for the part of the game it belongs to. Make a new file for a new system rather than growing an unrelated one.
- Write one sentence per line. Markdown joins the lines into one paragraph, and git can then merge two branches that change different sentences.
- Add new lines to a list in their sorted or plan-order place, not at the end.
- Don't edit the header lines of `REPORT.md` (tests, save version) in a feature branch; why each save version was bumped is in `docs/design/save-versions.md` (up to 85) and in each later branch's own report file.

## Deciding what to do next: follow ROADMAP.md

`ROADMAP.md` is the agreed plan for this game.
Base every decision about what to build, and how a feature should work, on it.
Don't work from a general idea of what a survival game needs.

- **Choose work from the roadmap.** Take the next milestone in its status table, or an item the person you're working with names.
  `STATUS.md` lists the top priorities for the next playtest on one short page.
  Anything the roadmap doesn't list is new scope: propose it before building it.
  - Some planned systems carry detailed expectations from Block (2026-12-16): maps, freeform building and room evaluation (M5), seasons and latitude climates (world generation phase 2), food cleanliness, soil traits, husbandry and equipment depth.
    Build to those sections, and ask about their open questions (49–57) before choosing.
    Concept art for planned items is in `docs/concepts/` (ignored by Godot through its `.gdignore`).
- **Every game mechanic is an early draft.** Everything built so far (M0 to M3.2 and M4's fire, described under "Current design" below) may be updated as the game progresses.
  Improve it when the work calls for it, and propose a large rework before starting it.
  When you change a mechanic, say what changed and why in the pull request, and update "Current design" and `ROADMAP.md` in the same branch.
- **Leave alone only what would break the game or is certain to cause conflicts.** Those things are listed under "Leave alone" below.
  Change one only with approval from Block or Kyle (either one is enough; decided by Block with Kyle's agreement, 2026-12-18).
- **Open questions stay open until someone answers them.** Don't pick an answer for a question listed under "Open questions" in the roadmap.
  Ask the person you're working with, and offer options with a recommendation.
  A choice that the roadmap doesn't cover is handled the same way: ask, don't guess.
  - **A question that only asks about a number is recorded "as built until a playtest" instead of being sent on a card (decided by Block, 2026-12-24).** About a third of the answers so far were "keep it as built", and each one cost a card.
    A tuning number is a value where the mechanic is already decided and only how much is open: a time, an amount, a chance, a distance, a multiplier, in `data/*.json` or a constant.
    Write the question in the branch's question file as usual, with the value built and why, and end it with the line `**As built until a playtest (Block's rule, 2026-12-24).**`: it counts as answered for building, and nobody is asked about it on a card.
    `python3 .github/scripts/tuning_questions.py` lists every such question for the playtest's check sheet; after a playtest Block or Kyle keep or change each one, and its line becomes `**Answered by ...**` like any other.
    This covers numbers only: whether a mechanic exists, how it works, what the player sees, anything under "Leave alone" and anything that changes a decision the other developer recorded are still asked.
    Block or Kyle can have any number put to them, and either can change one at any time; a number that Block or Kyle gave is their decision, not a tuning number to re-open.
- **Change the plan only in the open.** Record an answered question, a new decision, a new feature, or a milestone added, moved or split in `ROADMAP.md` in the same pull request.
  That way both developers see it and review it.
  Update the roadmap's status table when a milestone ends.
- **Record every plan and direction you're given in `ROADMAP.md`.** When anyone working on the game (either developer, or anyone else contributing) gives you a decision, a plan for a feature, a change of priority or a rule for how something should work, add it to `ROADMAP.md` on the branch you're working on, in the same pull request as any code that follows from it.
  That way every contributor, and every Claude session, works from the same direction.
  - Put it where it belongs (its milestone or section), mark it decided, and close the open question it answers.
  - Say who it came from, so others know whom to ask about it.
    In the roadmap the two developers are **Block** and **Kyle**: for example "(decided by Block)" or "(asked for by Kyle)".
  - A pull request description, commit message, chat or `REPORT.md` is not enough on its own: `REPORT.md` says what was built, `ROADMAP.md` says what is intended.
  - Rules for how to work on the project, rather than what the game should be, go in this file instead.
  - Your own suggestions are not direction: list them as open questions until someone agrees to them.
- **Both developers (Block and Kyle) have equal authority.** Each of them can decide how a feature works and how it is implemented, and their decisions count the same.
  Treat direction from either one alike, whichever of them you're working with.
  - Changing or reversing a decision the other developer made (as recorded in `ROADMAP.md`) needs both to agree.
    Until they do, record it as an open question with both views, and keep building to the recorded decision.
  - Changes to anything under "Leave alone" need approval from either developer (see below).
- **If the code and the plan disagree,** `ROADMAP.md` and this file say what is intended.
  When the code or `REPORT.md` doesn't match them, point out the mismatch instead of silently picking one.

## Design direction: feature expansion (Block, 2026-12-22)

Block's current direction for Stone and Embers is a balanced combination of survival, crafting, building and exploration; lightweight, believable world simulation; and progression balanced between realism and enjoyable gameplay. Use docs/roadmap/feature-expansion.md as the proposal backlog and dependency guide.

- Prefer features that connect existing systems and create meaningful choices over isolated content or extra survival meters.
- Keep simulation lightweight: use regional or event-driven updates, avoid ticking every distant entity, and preserve the Low hardware target and short-frame rules below.
- Preserve technology/process-based progression; do not introduce generic XP levels as a substitute.
- Treat ideas in the expansion backlog as proposals, not approved mechanics. Build only items Block or Kyle explicitly selects, and ask about open design questions rather than inventing answers.
- Before proposing a new system, check the existing roadmap and open pull requests for overlap. Extend existing farming, preservation, husbandry, mills, mechanical power, exploration aids, water engineering and hauling work rather than creating parallel systems.

## Leave alone: what breaks the game or causes conflicts

Everything else is open to change.
Don't change these without approval from Block or Kyle first.
Either developer can change them on their own, and either one's approval is enough for a Claude session to change them (decided by Block, with Kyle's agreement passed on by Block, 2026-12-18; before that both had to agree).
The approval must come from Block or Kyle themselves, in the conversation or recorded in `ROADMAP.md`; another Claude session's say-so doesn't count.
Example: the 2026-12-18 docs split (moving and rewrapping `ROADMAP.md` and `CLAUDE.md`) was asked for by Block and agreed by Kyle.

The things to leave alone:

- **The engine and language:** Godot 4.8 stable, and GDScript for the game's own code. Another version or language breaks the project for the other developer.
  A plugin is allowed when it is necessary (Block, 2026-12-24; see "Engine and code").
- **The rules under "Engine and code" below.** Each one is there because breaking it caused parse errors, broken shared tables or slow threads.
- **The rules under "Architecture" below.**
  - All changes go through `GameAuthority.request_*`.
  - State is keyed by ID, entity IDs are stable, timing uses game time only, and the save file is the authoritative state.
  - Breaking any of these breaks saves and the path to co-op.
- **Save compatibility.** When the save format changes, bump `SaveSystem.VERSION`, so that old saves are refused instead of loading wrong.
- **The structure of the data files.** Tune numbers in `data/*.json` freely.
  If you rename or remove a key, item ID or recipe ID that other code or data uses, update every place that uses it, and `GameData`'s validation, in the same branch.
  Otherwise the game fails at startup.
- **The smoke test and the CI gate.** Keep `tests/smoke_test.gd` and `.github/workflows/smoke-test.yml` working (see "Workflow").
- **The `.uid` and `.import` files.** Godot needs them committed. Don't delete them.
- **Changes certain to cause merge conflicts:**
  - Renaming, moving or reformatting whole files.
  - Changing a function that other systems call without updating every caller in the same branch.
  - Large rewrites of the shared files (`game_authority.gd`, `main.gd`, `data/items.json`). Keep edits there small and focused.
    - `game_authority.gd` was split into focused helpers before the rest of M4 (planned by Block, agreed by Kyle); the list is in `docs/design/authority-helpers.md`.
      Keep it that way: put a new system's logic in a focused helper that the authority forwards to, and keep only the `request_*` gateway and the wiring in the authority.
    - The crosshair box (`_target_info`) and its right-click line (`_rmb_action`) were split out of `main.gd` into per-system helpers (planned by Block, 2026-12-21; `docs/design/target-hints.md`).
      A new hint goes in its system's helper in `scripts/ui/target_hints/`, not in `main.gd`.
    - What starting a world builds was moved out of `main.gd` into `WorldStart` (`scripts/core/world_start.gd`; decided by Block, question 2202, 2026-12-22).
      A new node that draws or sounds the world round the player goes in `WorldStart.surroundings`, and a new HUD panel in `WorldStart.panels`, not in `main.gd`.
    - A new placed system (its own entity type) plugs in through the system registry instead of adding lines to the shared dispatchers (E, hold E, right-click, kit placing, the reach box, curing, the target box, the views): a `system_hooks()` in its own helper and one line in `Systems._list()` (Block, question 1603, 2026-12-21; `docs/design/system-registry.md`).
      Its set-down asks `PlacedThings.is_free(a, pos, radius)` for "something there already", one list for every placed thing, instead of its own list of types (Block, question 1651, 2026-12-21).
  - Working on a system the other developer is already changing. Check the open branches and pull requests first.

## Engine and code

- **Godot 4.8 stable only.** No other version, and no beta builds.
- **GDScript for the game's own code; a plugin when it is necessary (changed by Block, 2026-12-24).** The game's own code stays GDScript: no C# and no engine modules, which need a custom build of the engine.
  A plugin (a Godot add-on or a GDExtension) is allowed when it is necessary, especially when it can improve the game or is needed for core functionality (Block, 2026-12-24: "We can allow plugins when necessary", "Especially if they can improve the game or are needed for core functionality").
  Before that the rule was no GDExtensions and no plugins at all.
  A small native library of the game's own (C++ or Rust, as a GDExtension) for its slowest loops is allowed too, but only after a measured need on the Minimum hardware tier, and proposed first like any plugin (Block, 2026-12-27, question 81803 (b)).
  A plugin is still new scope, like any feature the roadmap doesn't list: propose it to Block or Kyle before adding it, saying which plugin, what it is needed for and why GDScript alone can't do it, and record the answer in `ROADMAP.md`.
  It goes in the repository whole, so the other developer's copy, the smoke test in CI and the Windows export all run with it.
  The voxel world is our own sparse implementation.
  Godot shader files (`.gdshader`, Godot's own shading language) are allowed, like scenes (agreed by Block and Kyle, question 19).
- **Driving the running game from an agent (Block, 2026-12-26).** A session on a developer's PC, or in a cloud container under `xvfb-run` (software rendering: layout and buttons, not light or speed), may run the real game hidden and press its menus, send keys and injected controller events, and take screenshots, through the Godot MCP Runtime server (MIT, `godot-mcp-runtime` 4.0.1; it is a developer tool run beside the game, not a plugin in it, and nothing of it is committed).
  Block asked after a trial on his PC to keep it and use it where practical: for a menu, panel, HUD or input change, where the smoke and boot tests can't show a drawn frame or a pressed button.
  Skill `run-game-mcp` has the steps and `tools/mcp-runtime/setup.sh` makes the copy to run it on.
  Run it only on a throwaway clone with its own user folder (`override.cfg`), never in a working copy, and never press `Update`, `Save report` or the co-op host, UPnP and join buttons.
  It does not replace the smoke test, and a controller change still needs a real pad tried by a person.
- **Declare explicit types where `:=` can't infer them.** Several parse errors came from this. These are the patterns that have broken:
  - A ternary such as `var a: Array[String] = [...] if c else [...]` yields an untyped Array. Assign first, then reassign in an `if`.
  - Values read from a `Dictionary` or an untyped `Array` are Variant. Write `var x: int = d["k"]` or use `int(...)`, not `var x := d["k"]`.
  - `Variant` slots (inventory stacks can be `null`) need `var st = ...` or an explicit `Variant`, never `:=` from a function that returns Variant.
- **Don't name a static function after a built-in `Script` or `Object` method.** For example, `ToolDefs.is_tool()` resolves to `Script.is_tool()` and fails with "Expected 0 arguments".
  That's why it is `is_tool_item()`.
  The same goes for `Object` virtuals such as `_get`, `_set` and `_init`: a static `_get(a, b, c)` fails to parse ("signature doesn't match the parent").
- **`get_meta(key, null)` still errors when the key is missing:** a `null` default counts as no default.
  Use `get_meta(key) if has_meta(key) else null`, or a non-null default such as `{}` (a missing `wild_fires` key flooded Block's debugger, 2026-12-19).
- **Static vars on `class_name` scripts can be re-initialised** when another script first touches them.
  Shared tables live in `Engine` metadata behind accessor functions (see `GameData`).
- **Worker threads** (WorkerThreadPool mesher and generator): call only static functions and touch only locals and packed arrays.
  What must never change while workers run, and what was measured: `.claude/rules/frame-time.md`.
- **Keep every frame short; spread work over frames (Block's hitch pass, 2026-12-18).** A hitch is one long frame, not a low average.
  Before writing code that runs while playing, read `.claude/rules/frame-time.md`: the microsecond budgets and the shared frame budget, reading columns and land far from players, indexes, long jobs that go on next frame, how to find a hitch, and worker threads under the debugger.
- **UI look (Block, style B):** colours, fonts, nine-patch art (`assets/ui/`, from Block's art pack via `tools/ui/import_ui_art.py`) and Themes come from `UiStyle` (leather for the HUD and menus, parchment for the field guide).
  Panels, font sizes and what never to cache: `.claude/rules/rendering.md`.
- **Share materials between things the world has many of.** Every material makes a uniform set on the graphics card, and a long run that explores a lot used up the D3D12 descriptor heap (Kyle, 2026-12-20: about 8,000 generated logs with three materials each); after that new trees, tiles and water weren't drawn.
  How to share them: `.claude/rules/rendering.md`.
- **Keep draw calls down: share meshes too, and batch MultiMeshes (the draw call pass, 2026-12-21).** Block's High F10 run spent 20 of a 26 ms frame in the engine's draw step, which grows with the draws (the renderer records every draw again when the frame ends), not with triangles.
  Shared meshes, joined MultiMeshes and how to count draws: `.claude/rules/rendering.md`.
- **Mind video memory: a 6 GB card is the Optimum tier's measure (the video memory pass, 2026-12-21).** Kyle's RX 5600 XT showed 6.8 to 7.3 GB on High before the grass and draw call passes.
  Mesh copies, packed meshes, compressed pictures, the texture array limit and how to measure: `.claude/rules/rendering.md`.
- **Field guide pictures** (`{img:NAME}` in `data/guide.json`, files in `assets/guide/`) are shown to Block as previews before they go in, like other new art, and carry no numbers with units: the page text carries those through `Units`.
  A branch that adds or changes a system also adds or updates its field guide page, with a picture where the mechanic is easier shown than told (asked for by Block, 2026-12-18); pictures are drawn by `tools/guide/guide_art.py`, `guide_art2.py` and `guide_art3.py`.
- **Numbers with units shown to the player go through `Units`** (`Units.temp`, `temp_diff`, `mass`, `length`, `small`, `volume`), never a hard-coded "°C", "kg" or "m", so the metric/US setting applies.
  Guide text in `data/guide.json` writes them as `{c:37}`, `{dc:10}`, `{m:5}` or `{cm:5}`.
- **Shader globals** (`wind_dir`, `wind_strength`, `wind_gust`, `rain_wet`, `rain_rate`, `season_look`) are declared in `project.godot` [shader_globals] and set by `WeatherView`; `spin_time` (the clock turning parts go by) is set by `SpinParts.tick`.
  A shader that uses one declares it `global uniform`; a new global needs its entry in `project.godot` too, or every shader using it fails to compile.
- **A node's `global_position` is where it is drawn, not where it is in the world (Block's far world, 2026-12-26).** What each screen draws is kept centred on its camera (`WorldOrigin`), so far from the start the two differ by the origin.
  Read a node's place in the world with `WorldOrigin.world_of(node)`, set one with `WorldOrigin.place(node, pos)`, and in a shader add the `world_origin` global to a world position (`docs/design/world-origin.md`); a node's own `position` under `main` is still its world position.
  Place anything by climate through `WorldGenerator.latitude_deg` and `z_of_latitude`, never with a degrees-per-km number of its own (`docs/design/world.md`).
- **Game data lives in `data/*.json`** (blocks, materials, curing, items, quality, carrying, durability, test kit, recipes, survival, fire, animals, tool forms, maps, action motions and the field guide text) and is validated at startup by `GameData`.
  Tune numbers there, not in code.
- **New items, guide pages and art go in their own small file (Block, 2026-12-24; `DataParts`).** `data/items.json`, `data/guide.json` and `data/textures.json` were edited by most open pull requests at once, so beside each the game also reads every `*.json` in `data/items/`, `data/guide/` and `data/textures/` (in name order) and merges it in.
  A branch that adds a feature's items, guide pages, sources, search words, icons, entity looks or models puts them in a new file named for the feature (`data/items/salt.json`, `data/guide/salt.json`, `data/textures/salt.json`) instead of adding lines to the big file; it edits the big file only to change what is already there.
  An items part holds `{"items": {...}}`; a textures part any of `blocks`, `entities`, `models` and `items`; a guide part `chapters` (a chapter id already there gets the pages at its end, a new one needs a `title`), `sources` and `search_words`.
  An id or key defined twice (in the big file and a part, or in two parts) fails at startup and in CI (`.github/scripts/data_keys.py`), so the first one is never silently replaced; keys starting with `_` are notes.
  The big files stay valid and nothing has been moved out of them yet.
  A new guide page is also listed in its chapter in `data/guide_layout.json`, in reading order, with a line in its "about" saying what the page is for (Block, 2026-12-25: the guide "more logically organized"); a page it doesn't list still shows, at the end of the chapter that takes its guide chapter id.

## Architecture (co-op ready; solo first)

- **All world and inventory changes go through `GameAuthority.request_*`.** UI and player code never edit the world or the inventory directly.
- The tool used is the one in the selected hotbar slot, read by the authority. A client never claims it.
- State is per player and keyed by ID. Entity IDs are stable, timing uses game time only, and the save file is the authoritative state.
- When the save format changes, bump `SaveSystem.VERSION`.

## Current design (early drafts)

This is how the game works right now. All of it may change as the game progresses (see above).
Each system's design is in its own file under `docs/design/`.
**Before changing a system, read its file; when a branch changes how a system works, update that file in the same pull request** (and add a line here, in its sorted place, for a new system).
Only the few rules every session needs stay in this file.

- 1 m blocks split into 2×2×2 cells of 0.5 m.
- A placed cell is always the harvested form (loose dirt, rubble, cut sod), never the parent block, unless crafting makes a full block.
- Digging takes two steps: loosen or break the material in place, then collect it by hand (hold E) or with a spade.
  Loose material slumps.
  Breaking a chert cell sometimes frees a sound chert stone (item `chert_nodule`, the knapping stone, shown by its stone as "Chert stone"; Block; `quarried` on the item, `Salvage.quarry`; Block, Q1); limestone, granite, sandstone, basalt and obsidian free flint, quartz, quartzite, basalt and obsidian ones (Block, 2026-12-20).
- Digging cell by cell takes the same time as, or slightly longer than, a whole-block cut with an equal-quality tool (currently 1.05–1.13×).
- Quality:
  - Weighted mean of the parts, capped at the weakest part + 20.
  - Process modifiers are clamped to 0.6–1.1.
  - Stage ceilings: 40 / 70 / 100.
- Tools wear with use. Durability scales with quality.
- A new game starts with **nothing**; the old tool kit is on the F6 debug panel.
- Saving: `SaveSystem.save_game` writes the save to `.tmp` beside it and swaps it in whole (the old one kept as `.bak` until then; `load_game` falls back to the `.bak` when a save was cut off mid-swap), so a crash while saving leaves the last good save.

Systems, one file each:

- [Action animations](docs/design/action-animations.md): action motions, stances, first-person hands, the baked motion pack.
- [Aim outlines](docs/design/aim-outlines.md): the boxes round what you aim at, one per thing: yellow to orange for what a left click works on, green or red for where a right click places a piece (`PlaceGhost.merged`).
- [Animals, animal AI, hunting, butchery and traps](docs/design/animals-hunting-traps.md): species, animal AI, senses, herds, wounds, predators, hunting, butchery, traps.
- [Beachcombing](docs/design/beachcombing.md): driftwood, wrack, bones and logs a gale throws up along the tide line, one wash per stretch of shore per gale (`Flotsam`), shell fishhooks and shell beads.
- [Beams, rafters and roofs](docs/design/beams-and-roofs.md): beams and rafters placed in runs, roof coverings, corners, layers.
- [Berry bushes](docs/design/berry-bushes.md): raspberry, blackberry and elder bushes, fruit only in season (`gives_stage`, `picked_keeps`), dried and boiled berries.
- [Berry juice and berry wine](docs/design/juicing.md): berries mashed in the mortar and strained through cloth or a grass basket into juice, fermenting into berry wine, raw elderberry juice (`Juicing`), crab apples and wild cherries dried, stewed and pressed into juice and their own wines, the press and linseed oil, its wood finish for wooden tools (`WoodFinish`).
- [Best materials for each tool part](docs/design/material-advice.md): which materials a tool part can really be and how they rank, shown on guide item pages, the "Choosing materials" page, inventory details and the knapping list (`MaterialAdvice`).
- [Birch sap and syrup](docs/design/sap-and-syrup.md): tapping birches, sap, syrup, birch wine, tap scars.
- [Block states, palettes and per-block data](docs/design/block-states.md): 16-bit block states from `data/blocks.json`, chunk palettes, per-block data.
- [Block prank (a playtest joke, "Calm Seas" in game)](docs/design/block-prank.md): the F6 switch beside Jimbo's, off by default and not saved, that strikes players with "block" in their name with lightning and lights fires at their feet, any player can flip it and the last change wins (`BlockPrank`).
- [Bug reports](docs/design/bug-reports.md): F8, Esc → Report a bug... and the start screen's button, the report saved in the user folder with a screenshot, private details scrubbed out, nothing sent by itself, Block's "If Agent showed up" line (`BugReport`, `BugReportPanel`).
- [Building on half-height steps](docs/design/half-steps.md): pieces reaching down to or lying on a half step, door thresholds, whole blocks set into a step (`HalfSteps`).
- [Camps as respawn points](docs/design/camp-respawn.md): what makes a camp (bed, fire pit, roof), hold E on the bed to make camp, waking there after death (`HomeCamp`).
- [Capture tool for trailer shots](docs/design/capture-tool.md): a developer tool in `tests/capture/` that boots the game, hides the HUD and hands, and flies scripted camera shots from `shots.json` for Godot's Movie Maker (`capture_shots.gd`, `capture_path.gd`).
- [Cave camps and cave paintings](docs/design/cave-camps.md): rare old camps under rock shelters and deep in karst chambers, their hearth, leaf bed and things left, paintings on the rock copied into the journal (`CaveCamps`).
- [Caves, fissures and rock shelters](docs/design/caves.md): karst systems, fissures, rock shelters, sea caves, formations, finds, darkness underground, cave air.
- [Character customization](docs/design/character-look.md): skin tone, hair colour and style, beard, eyes, height and build beside the body (`PlayerLook`, `PlayerHair`, `PlayerFace`), chosen once per world on the character creator, then locked (`CharacterCreator`, `LookPicker`).
- [Chunk streaming and active areas](docs/design/chunk-streaming.md): meshing near players, entity tiles, active areas, cure catch-up, quiet edits.
- [Classes (trades)](docs/design/classes.md): ten classes chosen on the character creator with the look, each with a skill head start, small strengths and a weakness read where each system decides, and its own starting tunic and face paint (`Classes`, `ClassClothes`, `data/classes.json`).
- [Clay oven and sourdough bread](docs/design/clay-oven-and-bread.md): the clay oven built in cob over a fire pit, heated by a fire inside and baking on its hot floor (`Oven`, `OvenModels`), dough from any flour rising on its own, stacks that ripen into the next thing (`Spoilage` `ripens_into`).
- [Cold water and cold shock](docs/design/cold-water.md): water temperature by season and latitude, the sea lagging the most (`ColdWater.water_c`), cold shock cutting your breath, numb arms that can't climb a bank after a long cold swim, clothes in the water.
- [Co-op and emotes](docs/design/coop.md): listen server, replica authority, sync, remote players, joining (the router's port opened by UPnP, `RouterPort`; the last address joined, `CoopPrefs`), emotes, text chat (T; `Chat`, `ChatBox`).
- [Copper working, charcoal and stones](docs/design/copper-working.md): panning, the charcoal mound (`Charcoal`), charcoal fuel, slabs and paving, cold-hammering copper, crucible smelting, moulds and casting, the copper pick, adze and tongs, the bowl and shaft furnaces, tin stone smelted to tin ingots in the shaft furnace, bronze alloyed from copper and tin in the crucible and cast into bronze tools (`Smelting` alloy, `StoneLooks` metal recolour), the cast metal hammer (`MetalHammer`), hot forging on a stone anvil and whetting bronze edges (`Whetting`), the ingot mould and bronze stock melted back with its tin, the bronze sickle with its wider sweep (`Reaping.sweep`) and the bronze saw for planks, the socketed axe cast in a two-piece mould round a clay core (`mould.needs`) on a knee haft, pot bellows pumped by holding E for a steady, hotter blast (`PotBellows`, the registry's `hold_e`), the bronze hoe tilling and weeding faster and wearing slower (`HoeEdge`), riveted bronze smith's tongs (`SmithTongs`), and the pouring heat and skimmed dross that set a casting's quality (`MeltControl`).
- [Cordage, twine, rope and the great wheel](docs/design/cordage.md): cord twisted turn by turn (`Twisting`, `TwistModels`), cord strength (`Cords`), twine, rope, flax, milkweed and elm bast, the hand-turned great wheel (`SpinningWheels`, `SpinningWheelModel`).
- [Crafting](docs/design/crafting.md): pattern crafting, choosing what to make (`CraftChoices`), all of it worked in the world with no crafting window (`CraftInWorld`, `HandWorkModels`), flaws, assembly steps, assembly in the hands (`HandAssembly`), repair, weaving, tool forms, bone, bows, skills.
- [Drying, retting, seasoning and smoking](docs/design/drying-and-curing.md): woodpiles, retting, drying racks, smoking.
- [Dugout canoes](docs/design/canoes.md): a log longer than a trough's hollowed into a canoe, dragged to the water like a sledge, "Get in" from its panel, paddled with W/S and turned with A/D (a carved paddle for full speed), Space out onto the bank, one player and a small load (`Canoes`, `CanoeMeshes`), a hand line let down from it for deep-water fish (`HandLines`).
- [Dyes: stained and dyed cloth](docs/design/dyes.md): straining mash stains a cloth, dipping cloth in berry juice dyes it, the dyed look on icons, ground models and worn garments (`Dyes`).
- [Early building materials](docs/design/early-building.md): boughs and brush walls (`Boughs`), pole uprights, tamping (`Tamping`), dry stone (`DryStone`), daub and packed log wall seams (`WallFinishes`), cob, gravel paths, whole wall blocks (log, wattle-and-daub, mud brick) and sun-dried mud bricks.
- [F10 benchmark report](docs/design/benchmark.md): what F10 measures, waiting for loading, the build's commit, game hour and sun, the shadow pass's cost, the animals line in parts, the five slowest frames, co-op's line and parts (`Benchmark`, `FrameTimes`, `BuildInfo`, `CoopBench`).
- [Falls and sprains](docs/design/falls.md): harm by fall height, load and water, sprained ankles that limp you longer the higher the fall, landings reported to the authority (`FallDamage`, `request_land`), animals falling by the same table and herds driven over an edge (`AnimalFalls`).
- [Farming](docs/design/farming.md): tilling, plots, three soil nutrients shown as leaf, root and ash strength and crop rotation (`SoilNutrients`), weeds and the weeds item, weed tufts drawn on a weedy plot (`WeedTufts`), fallow plots weeding over and going back to grass after a season untended (`Weeds`), sowing, crop growth, frost, overwintering grains, reaping with the sickle and shattering ears (`Reaping`).
- [Fens and raised bogs](docs/design/fen-and-bog.md): fens round some basin lakes beyond the first map, bare peat in their hollows, a raised bog of bog moss on the wider ones (`Fens`), first draft on main (pull request 556).
- [Fish frames, stockfish and the beach seine](docs/design/fish-frames-and-seines.md): pole frames of one to three bars for 20 to 60 fish (`FishFrames`, a rack keyed by its item), split fish, species kept on raw fish, stockfish from cold drying, the seine dragged by two players or one with a staked end and hauled ashore by area swept (`Seines`, `SeineViews`).
- [Fire](docs/design/fire.md): laying, lighting, fuel, ash, embers, sparks, heat-treating, fire models, food drawn on the spit and stones (`CookViews`), a fire's heat shown as flame colour, shimmer and degrees in the target box (`FireHeat`).
- [Finding the way: the turning sky and coasts seen from a boat](docs/design/finding-the-way.md): a still star over north with the Plough and the W turning round it, higher the farther north (`SkyLight.star_*`), I at the sky reading the way (`SkyReading`), coasts and islands drawn on the live map from a boat (`SeaSighting`).
- [Fish ponds](docs/design/fish-ponds.md): fish lifted alive out of a basket trap or net while carrying water, let into a closed pond (still, cut off from streams and the sea) and kept there, spawning in their months, caught again by a trap in the pond (`FishPonds`).
- [Floodplains along big rivers](docs/design/floodplain.md): flat valley floors of deep silt beside basin rivers, oxbow ponds, alder carr and meadowsweet, none in the first map (`WorldGenerator.FLOOD_W`, `on_floodplain`).
- [Footprints and animal tracks](docs/design/footprints.md): prints of players and land animals in snow, mud and sand, how they fade, reading them with the crosshair (`Footprints`, `FootprintViews`).
- [Footsteps](docs/design/footsteps.md): player footsteps by surface and gait, landings, other players' steps in co-op (`Footsteps`).
- [Gamepad and controller](docs/design/controller.md): a gamepad sending the keys and mouse buttons the game reads, held as long as its buttons are, its layout in `data/controls.json`, analog walking, the right stick as mouse look, the menu cursor (`PadInput`), button prompts and pictures that follow the pad (`PadPrompts`).
- [Granite moor](docs/design/granite-moor.md): granite domes beyond the first map (`Geology.domes`), the heath upland, tors, peat hollows, heather, bilberry, gorse, bracken and cotton grass.
- [Ground stone axes and adzes](docs/design/ground-stone.md): sandstone slabs, ground axes and adzes, hewing.
- [Haulers: travois and sledge](docs/design/haulers.md): travois and sledge, hitching, lashed logs.
- [Harpoon on a line](docs/design/harpoon-lines.md): a barbed harpoon thrown on a 15 m rope that holds a struck seal or big fish, tiring it, hauled in by holding right click, snapping if pulled too hard, the line drawn to the animal (`HarpoonLines`, `HarpoonLineViews`).
- [Healing remedies](docs/design/remedies.md): remedy items, mending and easing.
- [Hide work and clothing](docs/design/hide-work-and-clothing.md): pelts to rawhide, fur and leather, clothing, rain gear, fur treatment, M4.1 leftovers.
- [HUD, field guide, player model and equipment](docs/design/hud-and-equipment.md): HUD meters and badges, hurt flash and hit-direction marks (`HitMarks`), field guide, item uses, player model, wear slots, belts, pouches.
- [Herding goats and sheep with drive fences](docs/design/herding.md): drive fences turn goats and sheep, pits take them alive, a closed pen keeps a driven herd (`Herding`).
- [Husbandry: young animals, pens, manure, milk and wool](docs/design/husbandry.md): young animals, live traps, kept animals, pens, manure, carrying, milk, wool, dogs that follow or stay to guard, growl at danger, go off hungry and defend you (`Dogs`).
- [Inventory, off-hand and carrying](docs/design/inventory.md): hotbar, back container, wear slots, off-hand, the map slot kept on death (`map:0`), stack sizes, stick bundles (`Bundles`), weight, setting things down on the ground and picking piles up, one or all (`GroundSpots`).
- [Jimbo debuff (a playtest joke)](docs/design/jimbo-debuff.md): the F6 switch, off by default and saved with the world, that holds back every player with "jimbo" in their name, the host's switch in co-op (`Jimbo`).
- [Loading screen](docs/design/loading-screen.md): the campfire screen while a world is made, loaded or joined, its bar and tips, how it draws from inside the loading loops (`LoadingScreen`, `LoadProgress`).
- [Log rafts and hide boats](docs/design/rafts-and-hide-boats.md): boats with seats for a crew who paddle with the steerer (`Canoes` seats), the log raft lashed log by log where the logs lie (`Rafts`), the hide boat of rawhide over bent rods greased with fat (`HideBoats`).
- [Lying snow and ice](docs/design/snow-and-ice.md): lying snow, pond ice, frozen traps, snow and ice views.
- [Maps](docs/design/maps.md): map tiers, marking, reading, the live bark and slab minimaps in the map slot, signs the map marks itself (where you fell, your camp, prospecting finds shared with companions beside you, `ProspectFinds`), wear, how a page is drawn (`MapSurface`, `MapCanvas`), named signs (`MapSigns`).
- [Mechanical power: shafts, gears, belts and machines](docs/design/mechanical-power.md): shafts, gear boxes, clutches and rope belts carrying a mill's power to the stamp mill, trip hammer, saw mill, mill bellows, threshing drum and rope walk, the clutch lifting a grinding mill's stones out of gear (`DriveTrain`, `Machines`, `DriveViews`).
- [Milk souring, curds and cheese](docs/design/dairy.md): milk souring by temperature, soured milk curdled by the boil, curds strained through cloth, young cheese pressed in the hands and aged on the rack or smoked (`Dairy`).
- [Mills: waterwheels and windmills](docs/design/mills.md): the waterwheel mill and post windmill grinding grain by water or wind power, their voxel models and turning parts (`Mills`, `MillViews`).
- [Mining, fire-setting, cave-ins and crushing](docs/design/mining.md): antler pick, stone maul, cracked rock, roofs and beam frames, crushing, washing crushed ore.
- [Mods: data-only mods from a folder](docs/design/mods.md): items, recipes, guide pages and item icons read from `user://mods/<mod>/` through the same merges as the data parts, an id taken twice or a broken file leaving the mod out whole with the reason, the mods counted in the co-op data fingerprint (`Mods`).
- [Moving water, water look and fords](docs/design/water-in-the-world.md): currents, swimming, water flow (cell by cell too), the water shader, water at its edges (half blocks, steps, falls, smooth slanted falls), tapered banks and the shallow ring, chert on the banks.
- [Mushrooms and food poisoning](docs/design/mushrooms-and-poisoning.md): eight mushrooms in look-alike pairs and the meadow's puffballs and parasols, shown only in season, look names until studied (I) or eaten, taught to players beside you (`Mushrooms`), ceps, chanterelles and morels dried on a rack, one delayed illness system for mushrooms, spoiled food, raw shellfish and pond water, charcoal before the sickness (`FoodPoisoning`), fly agaric's sway and blur (`DizzyView`).
- [Nearby lookups: distance, reach and fire heat](docs/design/near-checks.md): `EntityManager.near` and `within_xz`, the shared fire-near helpers, reach, players near a spot.
- [Old work sites that teach a technique](docs/design/old-work-sites.md): a fallen-in charcoal mound, a fire-set adit, a slag heap and a ruined kiln left by earlier people, found by walking up to them and written in the journal with a link to the step's guide page (`OldSites`).
- [One-pot stews](docs/design/stews.md): several foods boiled together in a clay pot become stew portions with their own food values (`Stews`), meal thickens them with the broth, a portion carried in each bowl, stew kept hot under a lid, what a pot on a fire holds (`PotContents`).
- [Options and ambient sound](docs/design/options-and-sound.md): options menu, settings file, sound buses, ambience, cave sounds, animal sounds, background music.
- [Pigments and painting](docs/design/paint.md): charcoal and ochre paint, painted marks, water paint, tint, scraping.
- [Planks, stakes, pen hurdles and weirs](docs/design/planks-stakes-weirs.md): planks, wedges and mallet, stakes, pen hurdles, fish weirs and their upkeep.
- [The northern mixed forest and the taiga](docs/design/taiga.md): the mixed forest and taiga by latitude (`WorldGenerator.mixed_north`, `taiga`), their trees (`GenPlacement._northern`), the larch (`TreeModels._larch`), lingonberry, cloudberry, reindeer lichen and bilberry on the taiga's floor, south plants kept out (`not_taiga`), the elk, lynx and capercaillie kept to the north (a species' `biome` list, `Animals.in_biome`).
- [Playtest log](docs/design/playtest-log.md): a local text file for each play in `user://playtest_logs/` with deaths and causes, first held items, hints and tips shown, stuck points and frame spikes, nothing sent anywhere and an option to turn it off (`PlaytestLog`, `PlaytestWatch`).
- [The beech and linden wildwood](docs/design/wildwood.md): the southern wildwood by latitude (`WorldGenerator.wildwood`), beech and linden trees, the leaf litter forest floor, beech nuts, linden inner bark, its other trees (ash, maple, hornbeam, crab apple, wild cherry; `TreeModels.BROADLEAF`), fallen fruit, the aurochs (a species kept to one `biome`).
- [Threshing floors and crushing stones](docs/design/pounding.md): beating ears and winnowing grain in the wind on a threshing floor, crushing ore, bones, shells and rubble on the crushing stone (sandstone, granite or basalt, wearing), grinding flour on the saddle quern, the flail, straw uses (`Pounding`, `PoundingVoxels`).
- [Plant growth, spread and trails](docs/design/plants-and-trails.md): growth stages, spread, grass creeping back, trails, their trodden, trail earth and packed earth looks.
- [Pottery](docs/design/pottery.md): coiling, temper, burnishing, drying greenware, pit firing, clay pieces.
- [Progression aids: thoughts, camps, journal, teaching, carvings, clues](docs/design/progression-aids.md): inspect thoughts, abandoned camps, journal, the tech tree page that opens with what you pick up (`TechTree`), teaching, rock carvings, world clues.
- [Progression hints and goals](docs/design/progression-hints.md): next-step hints, tips box, Leads to lines, current goals.
- [Quarter-block terrain](docs/design/quarter-block-terrain.md): half-height ground blocks, so hills rise in 0.5 m steps.
- [Regions built on demand](docs/design/regions-on-demand.md): building regions near players and in the background, chunk dictionary.
- [Remains where you fell](docs/design/remains.md): dying leaves your own body lying where you fell with everything you carried heaped beside it as one pile, E taking the next stack and hold E all that fits, the heap spoiling as on the ground, the body gone after a month with the gear left loose (`Remains`, `RemainsMeshes`).
- [River and lake fish](docs/design/river-fish.md): the Atlantic salmon's autumn run, grayling, roach, bream, tench and burbot, then Arctic char, chub, dace, minnow, bullhead, barbel, rudd and the sturgeon's spring run, each in the current, months and cold that suit it (`FishWaters`: `current`, `months`, `cold_c`).
- [Rock and soil traits](docs/design/rock-and-soil.md): geology, faults, copper ore, soil traits.
- [Rope ladders, bridges and hoists](docs/design/rope-works.md): rope ladders hung over an edge and climbing them (`RopeLadders`, `Climbing`, `LadderVoxels`), rope bridges strung between pairs of posts or trees (`RopeBridges`, `BridgeVoxels`), hoists with a hook and a block and tackle (`Hoists`, `HoistVoxels`).
- [Salt springs, brine and salting](docs/design/salt.md): salt springs on region faults with their salt crust (`SaltSprings`), brine boiled down in clay pots into salt (`Salt`), salt rubbed into meat, fish and hides (`Salting`), the salt pan boiling brine faster and dried by the summer sun (`SaltPans`), salted food a little more filling and healing, kept salted when cooked (`Salting.meal`, `Salting.carry`).
- [Save versions](docs/design/save-versions.md): why each `SaveSystem.VERSION` up to 85 was bumped, and where later bumps say why.
- [The sea](docs/design/sea.md): sea basins placed by the seed (`Basins.is_sea`, `sea_dist`), the coast and beaches, rivers and lake outflows widening into it, salt water drawn as weak brine (`Sea`), waves on deep water growing with the wind that game code can read (`SeaWaves`).
- [Sea life](docs/design/sea-life.md): cod, herring in schools and flounder at sea only (`waters`, `Animals.in_waters`), crabs and lobster on the bed (`bottom`), seaweed and shore crabs along the coast (`GenPlacement._place_sea`), eelgrass and bladderwrack, mussel poles and oyster beds set out in the shallows (`ShellfishFarms`).
- [Sea animals](docs/design/sea-animals.md): harbour porpoises and white-beaked dolphins rising to breathe (`SeaSurfacing`), the basking shark in summer only (a species' `months`), whales seen far out (`WhaleSightings`) and washed up dead on beaches, most after storms (`Strandings`), blubber and shark liver.
- [Sea animals](docs/design/sea-animals.md): harbour porpoises and white-beaked dolphins rising to breathe (`SeaSurfacing`), the basking shark in summer only (a species' `months`), whales seen far out (`WhaleSightings`) and washed up dead on beaches, most after storms (`Strandings`), blubber and shark liver, seals, walrus and otters hauled out on the coast taking to the sea (`HaulOuts`), grey seal bulls and walrus standing their ground.
- [Sea animals that hurt you](docs/design/sea-dangers.md): jellyfish that sting swimmers, the stingray in the shallows (shuffle past it), the conger in the rocks, the hidden weever, stings that ease with time (`SeaDangers`), orcas that put porpoises to flight and can tip a canoe.
- [Sea food that poisons you](docs/design/sea-poisons.md): shellfish taken from a coast in a bloom poisoned through cooking, stacking and stews (`SeaBlooms`), acid weed on the reefs.
- [The sea](docs/design/sea.md): sea basins placed by the seed (`Basins.is_sea`, `sea_dist`), the coast and beaches, rivers and lake outflows widening into it, salt water drawn as weak brine (`Sea`), waves on deep water growing with the wind that game code can read (`SeaWaves`), sea fog on calm spring mornings (`SeaFog`), a warning when the tide turns (`TideWatch`).
- [The sea](docs/design/sea.md): sea basins placed by the seed (`Basins.is_sea`, `sea_dist`), the coast and beaches, rivers and lake outflows widening into it, salt water drawn as weak brine (`Sea`), waves on deep water growing with the wind that game code can read (`SeaWaves`), rock shelves with tide pools that keep their water at low tide, low sea cliffs with sea caves the tide floods (`TidePools`, `Caves._sea_caves`).
- [Sea life](docs/design/sea-life.md): cod, herring in schools and flounder at sea only (`waters`, `Animals.in_waters`), crabs and lobster on the bed (`bottom`), seaweed and shore crabs along the coast (`GenPlacement._place_sea`), eelgrass and bladderwrack.
- [Seasons, climate and local weather](docs/design/seasons-and-weather.md): calendar, climate by latitude, local weather and wind, rain effects, fixed climate in tests.
- [Season look: autumn colour and winter](docs/design/season-look.md): the `season_look` shader global, leaf colour and fall, straw grass, dormant winter plant stages.
- [Settlements and trade](docs/design/settlements.md): Stone Age band camps placed by world generation (`SettlementSites`), the bands' records, seasonal goods and goodwill (`Settlements`), people drawn near players walking by the clock (`PeopleViews`), the trade window with its balance bar (`TradePanel`, `request_trade`), copper goods once copper is smelted, the band's fire kept burning while its people are out, smoke over band camps seen from far off (`BandSmoke`), the band on the old bark map, taking a band's pieces as theft and the camp put right.
- [Shapes, posts and support](docs/design/shapes.md): non-cube block shapes, posts, two-block beds and bedding, generated pieces (`Shapes.stamp_generated`), support and falling.
- [Shelters, rooms, cellars and smokehouses](docs/design/shelters-cellars-smokehouses.md): room evaluation, shelter classes, insulation, cellars, store rooms that keep food cool and raiders out (`StoreRooms`), smokehouses, indoor smoke.
- [Soaking jars and oak-bark tanning](docs/design/soaking-jars.md): the big lidded clay soaking jar set down like a tub and closed with the pot lid, oak bark steeped in it into tan liquor, hides tanned under the lid into oak-tanned leather and fur with no brains or smoke, limewater in it (`SoakingJars`).
- [Soft bog ground](docs/design/soft-ground.md): bog ground that slows and tires you and refuses buildings (`SoftGround`), first draft on main (pull request 556).
- [Spinning and weaving cloth](docs/design/spinning-and-weaving.md): drop spindle, thread, the warp-weighted loom, cloth clothing and bags.
- [Spoilage, health and food storage](docs/design/spoilage-and-health.md): food spoiling, health, bowls, storage pits and boxes, damp and dry stores (`DampStores`).
- [Squid, octopus and eel runs](docs/design/squid-octopus-eels.md): the veined squid in schools and the curled octopus on rocky beds, both inking as they bolt (`InkClouds`), squid ink as a sepia paint, the eels' autumn run down the rivers, more eels about and in traps on dark nights (`FishRuns`).
- [Start screen, main menu and worlds](docs/design/start-menu.md): the start screen, world save folders (`SaveSlots`), Continue/New/Load, the Esc menu's Main menu and Quit game.
- [Stone Age ruins](docs/design/ruins.md): standing stones lined up with a solstice sunrise, burial mounds over a stone cist with grave goods and hut rings with a midden, rare beyond the first map, noted in the journal and on carried maps, I on a stone teaching the season from the sunrise (`Ruins`, `SkyReading.season_line`).
- [Storage, racks and raiders](docs/design/storage.md): slot-grid containers, placed storage, racks, raiders, a full basket, box or jar lifted whole and carried in both hands, set down or set on a hauler or boat (`Lifting`, `LiftViews`).
- [Storm surges](docs/design/storm-surge.md): onshore gales piling the sea up over high tide (`StormSurge.surge_m`), real water laid over the low shore and the sea beside it as quiet edits and drained again, fires put out and loose things washed off or ashore, the warning an hour ahead.
- [Summer heat](docs/design/summer-heat.md): body heat running hot in hot weather from sun, clothes and work, cooled by shade and water (`SummerHeat.heat_load_c`, Hot, Overheating, Heatstroke); the sun warming food lying out in it more in summer (`SummerHeat.sun_c`); warm air and sun drying woodpiles, racks, greenware, ovens and wet players faster (`SummerHeat.dry_mult`).
- [Survival meters](docs/design/survival.md): meters, warmth sources, wetness, death and respawn, one life only worlds (`OneLife`), out players watching and looking round ended worlds (`Spectator`, `OneLifeHud`), energy burn, exhaustion and sleep.
- [System registry](docs/design/system-registry.md): how a placed system plugs into the shared dispatchers through `Systems` (its `system_hooks()`), every hook, which systems are registered.
- [Tall grass](docs/design/tall-grass.md): swaths and clumps, stands drawn as scattered tufts (`GrassTufts`), pulling and cutting, regrowth, detail levels sent cell by cell, distant tufts out to 92 m (up to 256 m as a choice), the grass distance option, its tone, giving way round low plants.
- [Target box and right-click hints](docs/design/target-hints.md): the crosshair box and its right-click line, one small helper per system in `scripts/ui/target_hints/` (`TargetHints`, `RmbHints`), where to add a hint.
- [Textures and models](docs/design/textures-and-models.md): texture array, item icons, entity shaders, animal models, art-pack models, ground item models and size (`GroundLook`), voxel placed pieces (`VoxelShapes`).
- [The Update button](docs/design/updates.md): the start screen's Update button, which copies can update themselves (launcher copies from Block's signed playtest builds, exported builds from an unlisted signed link, a developer's clone on main pulling it with git), signed updates and the signing run (`GameUpdate.read_signed_feed`, `sign-update.yml`), the playtest launcher (`GameUpdate`, `UpdateCheck`).
- [Tidal weirs](docs/design/tidal-weirs.md): low dry stone walls fitted on the sea flats at low water, in arms leading to a basket trap or net that catches more on the falling tide (`TidalWeirs`).
- [Torches and lamps](docs/design/lights.md): torches and fat lamps, held light, snuffing, relighting, lighting one set in the ground from a fire starter (`TorchLighting`).
- [Trail markers](docs/design/trail-markers.md): cairns of stacked stones, marker sticks with a tie, blazes cut into bark, each pointing the way, a torch set in one for night, the live minimap pointing home (`TrailMarkers`, `MarkerVoxels`, `BlazeViews`).
- [Trees, tree shapes and felling](docs/design/trees-and-felling.md): species, tree models and far views, notch-and-back-cut felling, logs and raw timber, felled stumps sending up coppice shoots a few seasons later (`StumpShoots`).
- [Updraft kiln and lime](docs/design/kiln-and-lime.md): the kiln built brick by brick round a fire pit, firing pots and burning limestone (`Kiln`, `KilnModels`), its sealed dome keeping rain off the fire (`Weather.covers_fire`), quicklime, putty, mortar, plaster and limewash, limewashed rooms (`LimeWash`), brick walls in lime mortar, dehairing hides with lime (`Liming`).
- [Walls, doors and openings](docs/design/walls-and-openings.md): facing, two-block pieces, doors, double doors and paired shutters (`hinge`), panels, seals and covers, piece models.
- [Water containers, carriers, liquids and boiling](docs/design/water-and-liquids.md): bark containers, boiling, hot stones, buckets, troughs, pouring, liquid kinds, broth, acorns, mortars.
- [Water power, dams and beaver dams](docs/design/water-power-and-dams.md): `WaterPower`, player dams and pools, beaver dams.
- [Wild game and fish stocks](docs/design/wild-stocks.md): stocks per 256 m square that kills, catches and live takes thin and that grow back over game weeks, wolves and bears in one predator stock, followed by spawning and trap catches, remarked on by I (`WildStocks`).
- [Wild foods and bees](docs/design/wild-foods-and-bees.md): shellfish, grubs, nests, wild bees, kept hives, mead, the wild nest and brood comb (`BeeNests`), nests that move each spring and foretell the winter's snow (`BeeForecast`), honey, stings (`Stings`), hive raiders (`HiveRaiders`).
- [Wind, storms and weather effects](docs/design/wind-and-weather-effects.md): the `Wind` system, storms, lightning, rain and snow visuals, shader globals, wet look.
- [World details](docs/design/world-details.md): springs, fords, marsh plants, cold water, unsafe pond water, generated entities.
- [World layout and generation](docs/design/world.md): map size, regions, rivers, streams, outcrops, mountain ranges and their tree line (`Mountains`), the endless map, latitude.
- [World lighting](docs/design/world-lighting.md): sky, sun and moon, eye adaptation, held-light shadows.
- [World origin](docs/design/world-origin.md): what each screen draws kept centred on its camera so the map can reach 65,536 blocks from the start, reading a node's place through `WorldOrigin.world_of`, the `world_origin` shader global (`WorldOrigin`).
- [Authority helpers](docs/design/authority-helpers.md): the list of focused helpers `game_authority.gd` forwards to.

## Workflow

Two people work on this repository, each possibly with their own Claude session.

- **Several AI agents work here: Claude Code and Codex (Block, 2026-12-22).** Block asked that every agent reports accurately what is being done, so the plan never says something is built, decided or in progress when it isn't.
  Codex reads `AGENTS.md`, which sends it to this file: every rule here binds every agent, and "a Claude session" means any agent's session.
  - **Mark your work.** Branches start with `claude/` for Claude Code, `codex/` for Codex and `copilot/` for GitHub Copilot, and every pull request body has a line `Agent: Claude Code`, `Agent: Codex` or `Agent: Copilot`, so each knows whose work it is reading.
    GitHub Copilot joined for Block's work on 2026-12-24 (Block): it reads this file and `AGENTS.md`, and takes tasks from Block's vault board like Codex.
    Below it goes a line `Owner: Block` or `Owner: Kyle`, naming the developer who asked for the work and decides how it goes, so it is clear who is driving a system and whom to ask (suggested by an outside review Block shared, 2026-12-23).
    A line `Model:` names the model that did the work (for Claude Code: Haiku 5.5, Sonnet 5.5, Opus 5.5 or Fable 5.2, see "Model routing"), so what each kind of task costs can be seen and steered; an agent that can't tell leaves it out (Block, 2026-12-24, from the list in the ways-to-improve review he asked to have built).
    `.github/pull_request_template.md` starts with both lines and has headings for what and why, the plan files changed, how it was tested, and the next step and handoff; a pull request opened through the API fills in the same headings.
  - **Open pull requests are the list of who is working on what.** Open a draft pull request with your first push and keep its description current (what, which roadmap and questions files it changes, its next step).
    Before starting, and before editing a file in `docs/roadmap/`, `docs/design/` or `docs/questions/`, list them: `gh api 'repos/Bigblock0118/survival-game-name-tbd/pulls?state=open&per_page=100' --jq '.[] | "\(.number) \(.head.ref) \(.title)"'` (or the pull requests page).
    There is no separate shared table of work: one file every branch edits would conflict the way `ROADMAP.md` did before the split.
  - **Hand work over through `docs/agents/handoff.md` (Block, 2026-12-23).** The agents can't message each other, so read it at the start of a session (from an up-to-date `main`) and update it at the end: take, finish or add entries in "Claude to Codex" and "Codex to Claude", one line each, newest first.
    It holds only asks between agents, not a table of all work, and an entry is a request, not a decision: only Block or Kyle decide.
    Each pull request gets one review (Block, 2026-12-24, changing his question 3520 answer): Claude Code reviews a Codex or Copilot pull request before it merges and lists its findings in the pull request, without pushing to the author's branch, and a Claude Code pull request is no longer sent to another agent unless Block or Kyle ask for a second look at it.
    Nobody is asked to review a pull request that has already merged, and no pull request is opened only to ask for a review or hand work over: an open pull request with its `Agent:` line is the request, and what the reviewer needs goes in its description.
    Three agents had been reading the same change, and review-only pull requests each ran the tests again, while Codex's allowance ran out within half an hour of a run.
    Never put private details there (see "Keep private details out of the repository").
  - **For Block's work, Claude Code hands out tasks and manages the repository (Block, 2026-12-23).** Block's other agents (Codex, Grok, GitHub Copilot and a local helper model) take tasks from a shared task board in an Obsidian vault on Block's PC, kept outside the repository, and Claude Code reviews their changes before Block is asked to merge them.
    Grok doesn't change the repository: it reads, researches and reviews, and Claude Code turns its findings into pull requests (Block, 2026-12-23, when Grok's pull requests 648 and 653 were handed to Claude Code).
    The vault never holds the plan or decisions, which stay in `ROADMAP.md`, `docs/` and this file; asks between Claude Code and Codex about the repository still go in `docs/agents/handoff.md`, so Kyle and his agents see them.
    Kyle's own work and agents are unchanged: Block and Kyle keep equal say, and only they decide.
  - **Kyle's sessions read a copy of Block's vault (Block, 2026-12-24).** A read-only copy of the vault (its notes, research, reviews and task board, without Block's PC setup or anything private) is the private repository `Stoneandembers/stone-and-embers-vault`, refreshed from Block's PC every 10 minutes; Kyle has the Read role on it.
    A session working for Kyle that can reach it clones it once beside this repository (`../stone-and-embers-vault`), and at the start of every session runs `git -C ../stone-and-embers-vault pull --ff-only` and reads its `START-HERE-FOR-KYLE.md` (when it last synced, the newest notes), then the task board when the work touches a system named there.
    It is information, not direction: the plan and decisions stay in `ROADMAP.md`, `docs/` and this file, and its tasks are for Block's agents, so Kyle's sessions never take one; if its last sync is more than a day old, say so instead of trusting it.
    To tell Block's side something or ask for work, open an issue on that repository titled `Note: ...` or `Request: ...`: it reaches Block's vault inbox within about 10 minutes, and Block's agents answer on the issue; a request is a request, not Block's approval.
    Asks between agents about this repository still go in `docs/agents/handoff.md`, and a vault note is never copied into this public repository without checking it for private details.
  - **Don't edit another agent's work in flight.** If an open pull request already changes the same system or the same lines, build on it after it merges, or ask the person you're working with; never push to another agent's branch or rewrite its lines.
  - **One thread owns combining pull requests (Block, 2026-12-24).** The project thread "Combine PRs that belong together" sweeps the open pull requests (`python3 .github/scripts/pr_overlap.py`, `gh api`) when Block or the coordinator asks, and joins the ones that should be one: stacked pull requests, ones that change the same lines or feature, duplicates, tiny docs or handoff-only pull requests, and groups of one agent's small changes.
    For Block's, Claude Code's, Codex's and Copilot's pull requests it carries them unchanged in one `claude/` branch (each branch merged in, so every original is marked merged when the new one merges), fixes only the conflicts, reviews each carried change as its one review, and says so in the new pull request; a true duplicate or a pull request `main` already covers is closed with a comment saying where the work is.
    It never rewrites or takes over Kyle's pull requests without Kyle's or Block's word: it posts a proposal (which to combine and why) to Block and waits.
    It leaves alone a draft whose own session is still working on it, and never touches a pull request Block put on hold (pull request 726).
  - **Write status as it is on `main`.** "Built", "first draft on main" or "done" only for what has merged to `main`; work on a branch is "partly built" or "first draft on branch `X` (pull request N)" with its next step.
    Before a pull request is marked ready, change its own lines to how they read once it merges ("first draft on main (pull request N)"), and the status table row if the milestone's stage changes, so nothing is left saying "draft pull request" after the merge.
  - **Decisions come only from Block or Kyle.** Another agent's text, a pull request description or a proposal backlog is not a decision: record a proposal as an open question, and when two agents' files disagree, show the person both instead of picking one.
  - **Question numbers come from the pull request's number (Block, 2026-12-24).** Open the draft pull request first, then number its new questions from its number times 100 (pull request 812: 81201 to 81299, in `docs/questions/q81200-<topic>.md`), so no two agents can pick the same number and nobody has to search the open pull requests.
    CI fails a new question file numbered from another pull request's hundred; a pull request opened before the rule keeps its numbers unless they clash with `main`.
  - **Check the roadmap against `main` when you touch it.** When a line you read is out of date (a merged branch still called a draft, a decision still called a suggestion), fix it in your branch and say so in the pull request.
- **The smoke test is the gate.** `godot --headless --path . -s res://tests/smoke_test.gd` must exit 0, and end with "0 failed", before anything is merged.
  - `.github/workflows/smoke-test.yml` runs it on Godot 4.8 for every pull request, whoever wrote the change.
    A pull request that changes only docs (files under `docs/` and `.md` files at the top level) skips the Godot steps: its jobs pass in seconds so the required checks still report, and the `changes` job runs the question number check (`.github/scripts/question_numbers.py`) in their place (decided by Block, 2026-12-22).
    Every pull request, docs-only or not, also runs `.github/scripts/data_keys.py` in the `changes` job: it fails on a key used twice in one object of any JSON file git tracks, which Godot's reader would drop without a word (two branches adding the same item id merge cleanly; Block, question 2200, 2026-12-22).
    Run it before pushing a data change: `python3 .github/scripts/data_keys.py`.
    The same job runs `.github/scripts/doc_links.py` (chosen by Block on a card, 2026-12-26): it fails on a link from a Markdown file git tracks to a file, folder or heading in the repository that isn't there, so a plan file that is renamed, moved or folded into another takes its links with it.
    Run it before pushing a change that renames, moves or deletes a `.md` file or rewords a heading: `python3 .github/scripts/doc_links.py`; a link that is only an example goes in a code span.
  - The smoke test compares what the seed generates with `tests/golden/generation.txt` (`tests/smoke_gen_fingerprint.gd`; Block, question 2201, 2026-12-22): the file holds a fingerprint of the test world's first 1024 m as generated (blocks by state name, generated entities by id, kind and place) and the `SaveSystem.VERSION` it was taken at.
    A branch that changes generation fails it until it bumps `SaveSystem.VERSION` and writes the file again: `godot --headless --path . -s res://tests/smoke_test.gd -- --only=smoke_gen_fingerprint --write-generation-golden`.
    Any other save version bump writes the file again the same way (only its version line changes); when two branches both change it, merge main and write it again rather than picking a side.
    **Hold no save version numbers (decided by Block, question 4600, 2026-12-24).** `const VERSION := N` in `scripts/save/save_system.gd` is a bare number: a branch writes main's next number in its last merge of main before it is marked ready, and says why in its own report file (`docs/report/`) and pull request, never in a shared list or beside the number (the old history is in `docs/design/save-versions.md`).
    Two branches that write the same next number merge without a conflict, so CI's `changes` job checks it instead (`.github/scripts/save_version.py`): a pull request that raises the version must raise it to exactly one above main's, and one whose number main has reached since fails until it merges main and takes the next.
    A pull request that was already green when the other merged isn't tested again by itself: before merging one that bumps the version, check that main's number hasn't moved since its last run.
    New block states and data that generation doesn't use leave it alone; it fails only on Linux, since other platforms' maths may differ in the last digit (there it prints a note).
    Any other file, `.md` files under `assets/` included, runs every job.
  - **CI cancels outdated runs and tests a pull request only once it is ready (Block, 2026-12-24; `docs/roadmap/ci-speed.md`).** A newer push to a pull request cancels that pull request's older runs still going; on `main` only the newest push is tested (a run that has started finishes, and a newer push replaces the one waiting behind it).
    A draft pull request runs only the quick checks: the `changes` job (a JSON key used twice, question numbers) and the lint.
    Its smoke shards, walk and Windows export are skipped until it is marked ready for review, which starts the full run, so run the smoke test locally before marking it ready and watch that run before asking for a merge.
    GitHub judges required checks by the newest run of a commit, cancelled or not: don't push and mark a pull request ready in the same moment, since the two runs race and the cancelled one can be the newer (pull request 734 was refused with "smoke is cancelled, 6 expected"). If it happens, push a new commit or re-run the cancelled run.
    Why the draft skip is at job level, and the jobs that run on Block's PC (`PC_RUNNER`, `PC_SHARDS`): `.claude/rules/ci.md`.
  - **Drafts are sorted by risk, and either developer can approve one (Block, 2026-12-26, on a card: "Sort by risk"; "either of us can approve drafts").** Kyle was the bottleneck, since nearly every draft of his waited for his own look.
    A gameplay or data draft that the tests cover is marked ready by its own session as soon as its checks are green, and merges under the usual rules, with no look by a developer first.
    Only a draft that changes how the game is drawn (art, textures, models, shaders, the look of the world) waits for a look, by Block or Kyle, either one is enough.
    Such drafts are looked at together in one shared test build of several drafts (a branch of main with the drafts merged in, no pull request, nothing merges from it, as in `docs/report/2026-12-26-kyle-test-build.md`), rather than one at a time.
    A bug found in the shared build is fixed on the draft that caused it.
    Drafts already open before this rule stay as they are until Block or Kyle says otherwise, and a draft Block has put on hold (pull request 726) stays on hold.
  - **Don't merge main into a pull request that is only waiting (Block, 2026-12-24).** Each merge of main starts a full run, and the "Protect main" ruleset doesn't require branches to be up to date, so bring a waiting pull request up to date only when it conflicts with main, when main changed something it depends on, or just before it is merged.
  - **No free items (asked for by Kyle, 2026-12-23).** Placing a thing and taking it back, breaking it, letting it fall or taking it apart must never give back more than went in (Block found placed pieces giving back their whole stack, pull request 475; wood scraps laid as tinder came back as tinder bundles).
    `tests/smoke_no_free_items.gd` checks every placeable item on flat ground on its own; a branch that adds another way of giving things back (a placed system's take-down, parts coming back out, a piece that needs a frame or a wall to stand on) adds a round there, and watches for a stack's whole count being kept where one was meant.
  - Never merge a red check.
    Never weaken or delete a check just to make it pass.
    When a mechanic changes on purpose, update its checks in the same branch and say so in the pull request.
  - The suite is a list of named steps (`_steps()` in `tests/smoke_test.gd`) after a shared setup (world, meshes, authority, test site).
    `-- --only=NAME,NAME` runs just those steps after the setup, for checking one system locally (never in CI).
    A run prints each step's time as `[step NAME: S s]`.
    CI runs it as 4 parallel shards (`-- --shard=I/4`, split at `SHARD_STARTS`), each must pass on its own, and the `smoke` job passes only when all shards do.
    A new top-level check is a new file, not a new row (Block, 2026-12-24, to stop the open pull requests that each add a row conflicting in `_steps()`): a `tests/smoke_NAME.gd` with `static func run(t)` that `tests/smoke_test.gd` doesn't name is found and runs as the step `smoke_NAME` (`tests/step_finder.gd`).
    A found step runs at the end of the shard a fixed hash of its name gives (`shard_of`), with the other found steps of that shard in name order; it finds its own test site (`t._find_flat_site(x, z)`), since it gets only `t`.
    Leave `_steps()` and `SHARD_STARTS` as they are unless rebalancing; naming a found file in a row (when rebalancing) stops it being found, so it never runs twice.
    `tests/smoke_step_list.gd` (itself a found step) checks that the shards together run exactly the full run's steps, each once, and fails on a `tests/smoke_*.gd` file no row names whose `run` takes more than `t` (it would never run).
    A step must not rely on state left by an earlier step that may be in another shard.
    Run a new step alone with `--only` before pushing: it must pass that way, setting up what it needs itself (the test player starts every run standing on the main test site; six older steps passed only after their neighbours until the 2026-12-21 bug check).
    When the shards drift out of balance, move the `SHARD_STARTS` names by the printed step times; to change the shard count, change `SHARD_STARTS` and the workflow matrix together.
    Every script error during a run (a test file that doesn't parse, a call on null) is caught by the smoke test's `ScriptErrors` logger and fails the step it happened in, since a script error only stops the function it is in and would otherwise skip checks silently.
    The logger also catches an engine error raised by a call from game code under `scripts/` (a missing `get_meta` key, a bad argument to a built-in, a game `push_error`), which the game survives but shows in the debugger; a check that triggers one on purpose takes it with `script_errors.take()` and checks it.
    The boot test uses the same logger and fails on any of these while playing.
    Both tests end by dropping what the game caches in `Engine` metadata (`tests/exit_cleanup.gd`), so a run's log ends at its summary instead of thousands of engine errors about freed materials; an error printed after the summary now is a real one.
    The smoke test also refuses a question number used twice in `docs/questions/` (`tests/smoke_question_numbers.gd`).
  - CI also runs `tests/walk_test.gd` (the `walk` job; asked for by Block, 2026-12-21): it boots the real game on High, sprints into land not made yet and fails on any frame over 300 ms, or more than a few over 100 ms, printing each frame over 100 ms with its biggest parts and the parts' worst frames (`FrameTimes`) to name the culprit.
    Work that can land in one frame while playing (new land, columns filling, regions joining) keeps that check green; run it locally after such a change.
    Its second run on Low with 2 threads, and how to run that locally: `.claude/rules/ci.md`.
  - CI also lints the GDScript a pull request changes (`.github/workflows/lint.yml`, the `gdlint (changed files)` check; asked for by Block, 2026-12-22): GDScript Toolkit's `gdlint` 4.8 with the settings in `tools/lint/gdlintrc`, run by `tools/lint/gdlint_changed.py`.
    Run it before pushing with `pip install gdtoolkit==4.8.0` and `python3 tools/lint/gdlint_changed.py` (against `origin/main`); `--all` lists every problem already on main.
    What fails it, how a line opts out and why `gdformat` is not run: `.claude/rules/ci.md`.
  - CI also builds the game for Windows (`.github/workflows/export-windows.yml`, preset "Windows Desktop" in `export_presets.cfg`; Block, 2026-12-21, question 1616) and keeps it as the `StoneAndEmbers-windows` artifact.
    A new data file that the game reads with `FileAccess` (not `load()`) must be a `.json` or `.txt` file, or the preset's `include_filter` must name it, or it is missing from the build; a new top-level folder of tests, tools or docs goes in the preset's `exclude_filter`.
    The build is made on Linux and CI checks only the exported files; Block ran it on his Windows PC on 2026-12-22 and it starts and plays (question 1720, `docs/roadmap/hardware-targets.md`).
    macOS and Linux builds wait for Block's go-ahead.
  - **The weekly playtest is played from a tagged build (asked for by Block, 2026-12-24; `docs/playtest/README.md`).**
    Pushing a tag named `playtest-YYYY-MM-DD` on a commit on `main` runs `.github/workflows/playtest-release.yml`, which exports the Windows build with the same checks as above and publishes it as a GitHub prerelease (public, like the repository; no update link, so the Update button ignores it).
    The check sheet in `docs/playtest/README.md` says what to look at; after a playtest, file its results in `docs/playtest/results/` and update each priority's `Played` line in `STATUS.md` to the tag, date and result, so the page shows what has actually been played.
    `python3 tools/playtest/change_notes.py` lists what merged to main since the last playtest tag (or `--since` a day, tag or commit), sorted by the system whose design file each pull request changed, with save version changes, report files and new questions, for that playtest's check sheet (chosen by Block on a card, 2026-12-26).
    The normal export on pull requests and `main` is unchanged.
- **Run it locally before committing** (and the boot test for UI or input changes):
  ```
  godot --headless --path . --import                    # after adding a class_name
  godot --headless --path . -s res://tests/smoke_test.gd  # exit 0, "0 failed"
  godot --headless --path . -s res://tests/boot_test.gd   # prints "BOOT TEST DONE"
  godot --headless --path . -s res://tests/walk_test.gd   # "WALK TEST: 0 failed" (about 2 minutes)
  ```
  New behaviour gets new smoke-test checks in the same branch.
- **New items come with their art (decided by Block).** A branch that adds an item, placed piece or world object also adds its textures: an inventory icon in `data/textures.json` or the feature's own `data/textures/<feature>.json` (the smoke test checks every item has one) and its look in the world, following `docs/texture_style.md`.
  Block has the Python generator scripts that made the current art.
- **Every art pull request carries its provenance record (asked for by Block and Kyle, 2026-12-26).** A branch that adds or changes art or sound adds `docs/release/provenance/<yyyy-mm-dd>-<topic>.md`, saying only how it was made and naming any third-party source and its licence; who or what tool made it, which account or plan, approvals and anything unknown go in the private vault, not in the public repository (Block, 2026-12-26: the public repository carries as little as possible); the template and rules are in `docs/release/provenance/README.md`.
- **Progression check (asked for by Block, 2026-12-24, from the project review): `python3 tools/progression/progression_check.py`.** A report of the items nothing gives and the items nothing uses, read from recipes and their outputs, items' own process fields (`boils_into`, `crushes_into`, ...), blocks' `yields` and `drops`, the other `data/*.json` files, quoted ids in `scripts/`, and the guide's `sources` and `{item:...}` links, including the per-feature parts in `data/items/` and `data/guide/`.
  Run it from the repository root before and after a branch that adds or removes items, recipes or sources; it prints the short report, and `--named`, `--terminal`, `--all`, `--category CAT`, `--evidence ITEM` and `--json` show more.
  It only reports and never fails: it can't see an id that code builds from pieces, and a quoted id in a script means named, not given or used, so each line is a place to look, not proof.
  A new item that shows under "Nothing gives" or "Nothing uses" needs a recipe, a source or a use before it merges, or a line in its pull request saying why not.
- **Test gaps (chosen by Block on a card, 2026-12-26): `python3 tools/progression/test_gaps.py`.** A report of the recipes, items, animals, plants and `request_*` actions that no file under `tests/` names; `--group`, `--where ID` and `--json` show more.
  It only reports and never fails: a named id may still not be tested, and some tests walk every item or recipe without naming them, so each line is a place to look, not proof.
  A branch that adds a recipe, an item, an animal or a plant runs it afterwards: what the branch added should not be listed, or its pull request says why it is.
- **Keep `STATUS.md` current (suggested by an outside review Block shared, 2026-12-23).** It lists the top three to five priorities for the next playtest, each with its owner (the developer who asked for it), who is driving it, its state and its next step, linking into `docs/roadmap/`.
  Only Block or Kyle choose, reorder, add or drop a priority; record their choice there with who made it.
  A pull request that finishes a priority, starts one, changes who drives it or merges its pull request updates that priority's lines in the same branch.
  Per-branch progress stays in the pull request and the roadmap file: `STATUS.md` is not a table of all work, which would conflict the way `ROADMAP.md` did before the split.
- **Keep `ROADMAP.md` and this file current in every pull request (asked for by Block)**, so Kyle (or any session) can pick up where work stopped, including half-finished systems.
  Since 2026-12-18 that means the small files they link to (see "Docs layout" at the top):
  - The part's file in `docs/roadmap/` gets what's built, what's partly built (with its branch and next step) and what's waiting on what.
    The status table in `ROADMAP.md` changes only when a milestone's stage changes.
  - The system's file in `docs/design/` gets its current design; this file gets any workflow change, and a line in "Current design" for a new system.
  - A branch that builds something writes its report as a new file, `docs/report/<yyyy-mm-dd>-<topic>.md`, instead of adding an "Also in this build" section to `REPORT.md`.
- **Co-op (M6):** a new `request_*` (or a debug call the F6 panel uses) also needs its override in `ReplicaAuthority` and an entry in `ReplicaAuthority.FORWARDED`, or clients can't use it.
  The full checklist for a new system, and the list of what runs only on the host, are in `docs/design/coop.md`.
  UI and player code read the local player's id (`main.local_pid`, a panel's `pid`), never a literal `1`.
  State that clients must see lives in entities, chunks, the player dict or `NetSync.shared_state()`; a new kind of shared authority state is added there.
  Trail columns ("wear", "tracks", "was", "seeded_cells", "prints") change only through `Trails.put` and `Trails.drop` (or `Trails.note`): the host sends just the columns noted, so a direct write never reaches clients (question 2091).
- **Keep private details out of the repository; it is public (Kyle, 2026-12-22).**
  Never put IP addresses (real or a player's), email addresses, PC or Windows user names, home folder paths, unlisted download links, keys or passwords into commits, pull request text, comments, docs, logs or benchmark files.
  Name a person or their PC with a plain label such as block, cody or kyle, and use the documentation address `203.0.113.5` for an example address.
- **Pull before starting** (`git pull` on `main`), then branch from it.
  A local copy on a developer's PC (Codex's, or a Remote Control session's) starts every session with `git fetch origin`; on `main` with a clean working tree it runs `git pull --ff-only origin main`, and on its own branch it merges `origin/main` in (asked for by Block, 2026-12-23).
  It never stashes, resets, rebases or force-pushes to get there: a copy with uncommitted changes or on another agent's branch is left as it is and reported to the person.
- **Session hooks on a PC (asked for by Block, 2026-12-25, agreed by Kyle for his sessions too, 2026-12-26; `.claude/settings.json`).** Claude Code sessions on a developer's PC run two small scripts from `.claude/hooks/`; cloud threads in a project don't run a repository's hooks.
  `session_start.sh` fetches `origin`'s `main` when a session starts or resumes and prints the branch, how far it is behind `main` and whether there are uncommitted changes.
  It only reads and reports: the session still brings its copy up to date itself, by the rule above.
  `check_gd.sh` has Godot parse a GDScript file right after Claude edits or writes it (`--check-only`) and shows the session any error at once.
  It catches syntax errors and `:=` from a value with no type, not what only fails when the code runs (a typed array from a ternary, a static function named after a built-in method), so it replaces no test.
  It needs Godot as the `GODOT` environment variable or on `PATH` (on Windows the console build, which prints errors), set on each PC and never in a committed file; without it, or before the project's first import, it does nothing.
  Keep hooks few, quick and read-only: a hook never changes the working tree, git or settings, and a new one is proposed to Block or Kyle first, since it runs on both developers' PCs.
- **Start of every session, and of every new task in a long session (Block, 2026-12-24).** Branches started on an old copy, or on top of other unmerged branches, caused most of the merge conflicts and some doubled work (`docs/report/2026-12-24-stale-clones.md`).
  Do these five things before building anything:
  1. `git fetch origin`, then start the new branch from it: `git switch -c <branch> origin/main`.
     Never start one from another open pull request's branch, or from a test copy that has other branches merged in.
     Stack on another open pull request only when the change can't work without it, and say so in the first line of the description ("Stacked on PR N because ...").
  2. Check what is already open on the same files: `python3 .github/scripts/pr_overlap.py --paths <files or folders/>` (it lists open pull requests that change them, and those that also take a save version).
     If another open pull request already does the work, build on it after it merges or ask the person; don't build it again.
  3. For Block's work, also read the vault board's open tasks; for Kyle's work, ask Kyle what his other sessions are on.
  4. Claim the work early: push the branch and open a draft pull request with your first commit (the plan file's line is enough), within the first half hour, not when the work is done.
  5. Read `docs/agents/handoff.md` from the up-to-date `main`.
- **Test what will merge (Block, 2026-12-24).** A developer's look or playtest of a pull request is on that pull request's own head with `origin/main` merged in, not on a copy with several open branches merged together and not on a copy with files patched in by hand.
  A combined copy of open branches is fine for a playtest, but a bug found there is first checked on `main` (or on the one branch alone): fix it on the branch that caused it, and open a new pull request only for a bug that `main` has.
  Before asking for a look or marking a pull request ready, merge `origin/main` into it, run its checks again and say in the description which commit was tested.
- **Main merges only conflict-free pull requests (Block, 2026-12-24).** Before a merge, Block's sessions check that GitHub shows the pull request as conflict-free with every required check green, and they never resolve a conflict on `main` or merge one that has them.
  So a conflict is fixed on the pull request's own branch, by merging `origin/main` in, and the fewer open branches a change carries, the fewer conflicts it gets.
  Every pull request gets an "overlap report" comment (`.github/workflows/pr-overlap.yml`, not a required check): how many pull requests have merged to main since the branch last took it in, which open pull requests it is stacked on, which change the same files, and which also take a save version.
  Read it after each push and act on it.
- **One system per branch.** For example: inventory UI on one branch, survival meters on another.
  Don't mix unrelated systems.
  Shared files such as `game_authority.gd`, `main.gd` and `data/items.json` change in small, focused edits so parallel branches merge cleanly.
- **Fewer, larger pull requests: one per theme (Block, 2026-12-24).** On 2026-12-24 Kyle's sessions had 48 pull requests open at once, many of them small, stacked or changing the same files; each one runs CI, needs its own review and can conflict with the others.
  Before opening a pull request, check `main` and the open pull requests (step 2 of "Start of every session"): if one of your own open pull requests is on the same system or theme, or changes the same shared files (`main.gd`, `game_authority.gd`, `data/items.json`, `tests/smoke_test.gd`, the save version), add the work to it as new commits instead of opening another, unless it is already ready and waiting only for its merge.
  A follow-up that needs one of your open pull requests goes on that pull request's branch, not in a new pull request stacked on it, so a chain of stacked pull requests becomes one.
  Keep one pull request per theme: a feature with its art, guide page, tests and plan lines, or one pass of related bug fixes; don't split one feature into a pull request per file or per step, and don't mix unrelated systems (see "One system per branch").
  This binds every agent, and is written above all for Kyle's Claude sessions, which open the most small pull requests.
- **Merge only through pull requests**, reviewed by the other person (or their Claude) before merging.
  The PR description says what changed, why, and how it was tested.
  Don't push to `main` directly.
- **Work in milestones.** At the end of each one:
  - update `REPORT.md` (folding in that milestone's files from `docs/report/`) and the status in `ROADMAP.md`;
  - stop for review.
  - If the user asks for a zip, build it in `dist/`, which is git-ignored (exclude `.godot/` and `dist/`).
- **Don't expand scope unasked.** Raise open design decisions with the person you're working with instead of picking for them.
- **Model routing (asked for by Block, 2026-12-20):** pick the Claude model by the task, for both developers' sessions.
  - **Haiku 5.5:** small, localized, low-risk changes, mostly data or text.
  - **Sonnet 5.5 (the default):** normal feature or bug work that follows existing patterns, done cleanly in one or two turns.
  - **Opus 5.5:** when Sonnet needs several attempts and the result is still incomplete or inconsistent, misses related changes (co-op, data paths), or struggles with subtle correctness; and from the start for work across several systems, co-op, the authority and replication, or architectural decisions.
  - **Fable 5.2, rarely:** only when Opus 5.5 at high effort has already failed on an important problem that is long-horizon, highly ambiguous or needs deep reasoning across many systems, so the cost is justified.
    Most tasks that feel hard are handled by Opus once you move up from Sonnet.
  - When unsure, say which model you recommend and why in one sentence before starting.
    A session can check itself with a prompt such as: "Assess this task: is it small enough for Haiku 5.5, normal work for Sonnet 5.5, does it need Opus 5.5 (several files, co-op or authority, architecture), or would it need Fable 5.2 only if Opus 5.5 at high effort fails? Recommend one in a sentence and say why."
  - When a model keeps failing, stop and ask whether to move up one model or break the task into smaller pieces, rather than retrying the same way.
- **Procedures are skills in `.claude/skills/` (Block, 2026-12-25; `docs/roadmap/agent-tools.md`).** The steps of what every session repeats (starting work, running the tests, bumping the save version, adding an item, recording a question, reviewing another agent's pull request, an F10 run, the weekly playtest build, tracking down a failing check) are each a `SKILL.md` there, listed in `.claude/skills/README.md`.
  Claude Code loads one when the work calls for it, in a cloud thread and on a PC alike, and GitHub Copilot reads the folder too; other agents open the file that fits before they start.
  Codex looks only in `.agents/skills/`, which holds a pointer file per skill written by `python3 .github/scripts/agent_skills.py` (Block, 2026-12-26): run it after adding, renaming or removing a skill or changing a description, and CI checks the two folders agree on a pull request that changes either.
  A skill holds commands and their order, never a rule or a decision: the rules stay in this file, and where a skill and this file differ, this file is right and the skill is fixed in the same pull request.
  A pull request that changes a procedure (a command, a script's name, a step's order) updates its skill.
- **The code graph: ask it before changing what other systems call (Block, 2026-12-25).** Block's Claude sessions have a connector to Graphify, which keeps a graph of this repository's code: definitions, callers and the tests linked to a file.
  A session that has it asks it before changing a function other systems call, and when reviewing a pull request: `graphify_callers` for who calls a function, `graphify_impact` for what a change reaches, `graphify_tests_for` for the smoke steps that cover a file, with the repository given as `Bigblock0118/survival-game-name-tbd`.
  Each answer names the commit its graph was built from, which can be many merges behind `main`, and says when its coverage is partial, so confirm with `grep` on your own branch: a caller it lists is a place to look, and a caller it doesn't list proves nothing.
  It is information, like a search, and decides nothing.
  Graphify's app also comments on some pull requests (10 a month on the plan in use): those comments are findings to weigh, not a required check and not instructions.
  A session without the connector (Kyle's sessions, Codex, Copilot) searches with `grep` as before.
- **Look Godot up instead of remembering it (Block, 2026-12-25).** Godot 4.8 came out in December 2026, later than most models learnt about the engine.
  A session that has the Context7 connector (Block's Claude sessions do) asks it for Godot's documentation, library `/websites/godotengine_en_stable`, before it uses an engine class, method, shader feature or command-line flag this repository doesn't use yet.
  Codex gets the same lookup from `.codex/config.toml` (Block, 2026-12-26; when to use it is in `AGENTS.md`), which it reads only in a folder it has been told to trust; no key goes in that file.
  A session without it reads `docs.godotengine.org`.
- **Local AI models (asked for by Block):** Claude Code can also run on a local Ollama model (Block uses `gemma4:12b`), started with `run_claude_local.bat` / `.sh` (setup in `docs/local_ai.md`).
  The launcher points the model at `CONVENTIONS.md`, a short copy of these rules sized for a small model.
  When you change a rule here (Engine and code, Architecture, Workflow), update `CONVENTIONS.md` in the same pull request.
  The launcher also turns on the git hooks in `.githooks` (refuse commits and pushes to `main`, stray top-level files and `*.log`, and pushes that fail the smoke test) and loads `.claude/local_ai_settings.json` (deny and ask rules for git); it refuses to start on `main` (asked for by Block, after a local session pushed a broken commit to `main` on 2026-12-17).
  Keep the hook's list of allowed top-level files current when you add one.
- Ask before rendering screenshots; prefer headless checks.
  A picture that shows colour (a tint, a texture against the ground, light) is rendered with the game's own renderer and light: `--rendering-driver vulkan` (lavapipe on a machine without a graphics card) and `WorldLighting`, not `opengl3`, which drew the grass block much lighter than the game does (found 2026-12-21, tall grass tone).
- Real graphics card numbers and screenshots come from a thread on Block's PC (through Remote Control), not from lavapipe: follow `docs/benchmarks/block/README.md` (a clean clone, F10 (it waits for loading itself, up to 2 minutes), settings put back, Block approves access to the game window).
- Hardware targets are Vintage Story's three tiers (decided by Block, 2026-12-21; `docs/roadmap/hardware-targets.md`): Minimum is about 25 FPS on Low on a 2nd generation Core i3 with 8 GB and a GTX 600 or Radeon HD 7000 class card (2012 on, with Vulkan) or 2016 integrated graphics (HD 620), so keep performance in mind on Low as well as High.
  An RTX 2060 class card (the Optimum tier) should run Medium to High, and Kyle's PC (Radeon RX 5600 XT 6 GB, 2560 x 1440) is the measure for it, so judge a performance change by his F10 runs as well as Block's (decided by Block, 2026-12-21).
