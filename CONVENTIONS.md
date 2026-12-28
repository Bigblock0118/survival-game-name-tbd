# Short rules for local AI models

A short copy of the rules in `CLAUDE.md`, sized for a small local model (for
example Claude Code running on Ollama with gemma4:12b; setup in
`docs/local_ai.md`). `CLAUDE.md` and `ROADMAP.md` are the full rules and plan:
when this file and they disagree, they win. Keep this file in step with them
(asked for by Block).

## How to work (small models)

- Do one small, specific task at a time. Read the files it touches before
  editing them; find code with `git grep -n "func name" -- scripts`.
- `ROADMAP.md` is a short index (split up on 2026-12-18). Read only the
  file for your part of the game: the plan in `docs/roadmap/<part>.md`, how
  the system works now in `docs/design/<system>.md`, open questions in
  `docs/questions/`. `docs/MOVED.md` says where old sections went.
- After each change run the smoke test (below). If it fails, fix that before
  doing anything else. Never weaken a check to make it pass.
- Ask before committing, pushing or opening a pull request.
- Small, local tasks suit a small model. If a task spans several systems,
  co-op, the authority or architecture, say so and suggest a Claude session
  instead (see "Model routing" in `CLAUDE.md`).

## The project

- Stone and Embers: a hardcore, realism-focused survival crafting game. Godot 4.8 stable only,
  GDScript for the game's own code: no C# and no engine modules. A plugin (an add-on or a
  GDExtension) is allowed only when it is necessary (Block, 2026-12-24), and only after Block or
  Kyle has agreed to that plugin: never add one on your own. A native library of our own is
  allowed only after a measured need on the Minimum hardware tier, proposed first (Block, 2026-12-27). Godot `.gdshader` files are allowed.
  A shader's `global uniform` (wind, rain wetness) must also be listed in
  `project.godot` [shader_globals].
- Two developers, Block and Kyle, with equal say. `ROADMAP.md` is the plan:
  build what it lists, the way it describes. Don't invent features or answer
  its open questions; ask the person you're working with.
- Record any decision you're given in the `docs/roadmap/` file for that part
  of the game as "(decided by Block)" or "(decided by Kyle)".
- New open questions go in a new file, `docs/questions/q<NNN>-<topic>.md`.
  Number them from your pull request's number times 100: open the draft pull
  request first, and pull request 812's questions are 81201, 81202... in
  `docs/questions/q81200-<topic>.md` (parallel branches collided before).
- A question that only asks about a number (how long, how much, how often,
  where the mechanic itself is decided) is not asked on a card: write it in
  the question file, end it with the line
  `**As built until a playtest (Block's rule, 2026-12-24).**` and keep the
  value built. Anything else is still asked.

## Architecture (never break these)

- Every world or inventory change goes through `GameAuthority.request_*`
  (`scripts/gameplay/game_authority.gd`). UI and player code never edit the
  world or inventory directly. Co-op clients send these requests to the host.
- New logic goes in a small static helper file in `scripts/gameplay/` (like
  `Traps`, `Belt`, `Clothing`) that the authority forwards to. Keep
  `game_authority.gd`, `main.gd` and `data/items.json` edits small.
- Crosshair box lines (what you look at, what the keys do) go in the system's
  helper in `scripts/ui/target_hints/` (see `docs/design/target-hints.md`),
  never in `main.gd`.
- What starting a world builds (the world, the player, the views round the
  player, the HUD's panels) is in `WorldStart`
  (`scripts/core/world_start.gd`): a new world view goes in
  `WorldStart.surroundings`, a new HUD panel in `WorldStart.panels`, not in
  `main.gd`.
- A new placed thing (its own entity type) plugs in through the registry:
  a `system_hooks()` in its own helper and one line in `Systems._list()`
  (`scripts/gameplay/systems.gd`, `docs/design/system-registry.md`),
  instead of lines in E, hold E, right-click, curing, the target box and
  the views. Its set-down asks `PlacedThings.is_free(a, pos, radius)`
  for "something there already" (one shared list, question 1651).
- State is keyed by id; entity ids are stable; timing uses game time
  (`a.clock.hours`), never real time; the save file is the truth.
- Change the save format → bump `SaveSystem.VERSION`.
- Co-op: a new `request_*` also needs its override in `ReplicaAuthority`
  (`scripts/net/replica_authority.gd`) and an entry in its `FORWARDED`, or
  clients can't use it. UI and player code use the local player's id
  (`main.local_pid`, a panel's `pid`), never a literal `1`.
  Trail columns change only through `Trails.put` / `Trails.drop`, or
  clients never get the change.
- Read keys through `KeyBinds` (`KeyBinds.held("use")`, `KeyBinds.hit(event, "use")`),
  never `KEY_E`: the player can change them. Hints still write the default key.
- Numbers shown to the player go through `Units` (`Units.temp`, `mass`,
  `length`, `small`, `volume`), never a hard-coded "°C", "kg" or "m".
- UI colours and fonts come from `UiStyle` (leather HUD, parchment guide);
  new panels use `HUD.panel_style()`. Never keep a Theme or Font in `Engine`
  metadata (crashes at exit). Set font sizes with the Theme or
  `add_theme_font_size_override` so the text size option (`TextSize`) scales them.
- Things the world has many of (logs, stumps, items, pieces) share one material
  per kind, cached on the view; what differs per thing goes in an `instance
  uniform` or MultiMesh instance data. A material per entity used up the
  graphics card's descriptor heap on long runs (trees and water vanished).
- Keep draw calls down: things the world has many of share a mesh per size
  or shape too (the renderer instances the same mesh and material), and
  MultiMeshes and the ground's middle-distance chunks are joined over wide
  areas (`TileBatches`, `LogBatches`, `GroundGroups`), never one per small
  group: the engine's draw step grows with draws, not triangles.
- Mind video memory (6 GB cards): don't keep a whole copy of a mesh per
  variant on the graphics card; vary it in the shader by an instance
  parameter (tree trunk steps, `TreeGirth`). Build many small meshes indexed
  and packed (`VoxelItems.PACKED`). Keep CPU-only data in main memory.
- A texture array stays within Direct3D 12's 4096 layers x mip levels
  (`BlockTextures.MAX_SUBRESOURCES`, at most 585 layers of 64 px art), or
  Windows crashes; the smoke test checks it. Split an array that nears it.
  Entity textures come in pages of 512 layers: a shader reads them through
  `entity_pages.gdshaderinc` (`ent_tex`, `ent_tex_grad`), and a material gets
  them from `BlockTextures.bind_entity_pages`.
- Game numbers live in `data/*.json`, validated at startup by `GameData`
  (`scripts/data/game_data.gd`). Renaming a key, item id or recipe id means
  updating every use and the validation in the same change.
  Never use a key twice in one JSON object (Godot keeps the last without a
  word): CI checks it, and so does `python3 .github/scripts/data_keys.py`.
- A link from one `.md` file to another file or heading must exist: CI
  checks it, and so does `python3 .github/scripts/doc_links.py`. Run it
  after renaming, moving or deleting a `.md` file.
- A feature's new items, guide pages and art go in its own small file:
  `data/items/<feature>.json` (`{"items": {...}}`), `data/guide/<feature>.json`
  (`chapters`, `sources`, `search_words`) and `data/textures/<feature>.json`
  (`blocks`, `entities`, `models`, `items`), merged into the big files at
  startup (`DataParts`). Edit `data/items.json`, `data/guide.json` or
  `data/textures.json` only to change what is already there. An id defined
  twice fails at startup and in CI.
- If you change what the world generates (terrain, water, rock, where plants,
  trees or items are placed, a new generated species), the smoke step
  `smoke_gen_fingerprint` fails: bump `SaveSystem.VERSION`, then write
  `tests/golden/generation.txt` again with
  `-- --only=smoke_gen_fingerprint --write-generation-golden` and commit it.
  Do the same after any other `SaveSystem.VERSION` bump.
  Don't reserve a number: write main's next one (`const VERSION := N`, a bare
  number) in your last merge of main before the PR is ready, and say why in
  your report file. CI fails a bump that isn't exactly main's number plus one.

## Keep frames short (no hitches)

- Per-frame work must be tiny or run a little each frame against a time
  budget (see `FLOW_BUDGET_US`, `SCAN_BUDGET_US`, `TILE_BUDGET_US`).
  A long job keeps its place and goes on next frame (`Caves.water_some`,
  `Carvings.place_some`, `GeneratedEntities.join_some`); checking the
  clock only between big pieces is not enough.
- Background work shares one budget a frame: `FrameBudget.take(cap)`
  before the loop, `FrameBudget.spend(t0)` after it.
- Work for land far from every player (a background region) never waits
  in one frame: its entities join over frames, its caves are cut in steps.
- A new system with real work every frame marks it with `FrameTimes.add`
  or `lap`, so the F10 report shows its time.
- Read generator column data with `VoxelWorld.column(cc)` (or gen_height,
  wdist...), never `world.columns[cc]`: far columns are kept packed.
- Far from every player the host lets go of untouched generated trees,
  plants, items and logs (`FarEntities`): don't keep a generated id to look
  up far away later.
- Further out a region is stowed whole (`FarLand`): a slot of
  `world.generated_entities` may hold an int id, a column or placement cache
  entry `FarLand.STOWED`; read them via `column`, `FarLand.cached` or
  `FarLand.ensure_entity`, which bring the region back.
- Reading an unfilled chunk column fills it on the spot (5-20 ms): check
  `VoxelWorld.filled` / generator data first, or `prefill` an area on all
  threads (while playing: `prefill_start`, then `prefill_poll` later,
  so the frame never waits on workers). Non-player ground changes go through `Trails.lay_generated`.
- The world is 384 blocks (24 chunks) tall, mostly sky: loop over a
  column's chunks up to `VoxelWorld.levels(cx, cz)`, not `size_chunks.y`.
- Never loop over every entity near the player: use an index
  (`item_ids_in_square`, `typed`, `within_xz`). Ask "is a fire near"
  through `Fires.fire_near` / `warmth_near` / `light_within`
  (docs/design/near-checks.md).

## GDScript pitfalls that have broken the build

- `:=` can't infer from a Dictionary or untyped Array read: write
  `var x: int = d["k"]` or `int(d["k"])`.
- A ternary of typed arrays gives an untyped Array: assign, then reassign in
  an `if`.
- Inventory slots can be `null`: use `var st = ...` (Variant), not `:=`.
- Don't name a static function after a `Script`/`Object` method (`is_tool`,
  `_get`, `_set`, `_init`, ...).
- `get_meta(key, null)` still errors on a missing key: use
  `get_meta(key) if has_meta(key) else null` or a non-null default.
- Shared tables live in `Engine` metadata behind accessors (see `GameData`),
  not in static vars.
- A node's `global_position` is where it is drawn, not where it is in the
  world (the drawn world is kept centred on the camera): read a place with
  `WorldOrigin.world_of(node)`, set one with `WorldOrigin.place(node, pos)`.
  A node's own `position` under `main` is still its world position.
- Worker-thread code (mesher, generator) calls only static functions and
  touches only locals and packed arrays.
- Never add to a Dictionary or Array that running workers read: it can
  crash the game. Wait for them first (`VoxelWorld.prefill_poll(true)`).
- Tabs for indentation, as in every existing file.

## Workflow

- Never commit to `main`, push to `main`, or merge into it. One system per
  branch, merged by pull request after review. The git hooks in `.githooks`
  refuse these; never get round them (`--no-verify`, `git -c`, changing
  `core.hooksPath`) and never change `git config --global`.
- Claude Code, Codex, Copilot and Gemini work here (`AGENTS.md`; branches
  `claude/`, `codex/`, `copilot/`, `gemini/`; Copilot's and Gemini's pull
  requests wait for a Claude Code review like Codex's). Before starting, list
  the open pull requests: they are the list of who is working on what. Don't
  touch another agent's open branch or its lines. Call something built only
  once it is on `main`; a branch is "partly built" with its next step.
- One project thread ("Combine PRs that belong together") joins pull requests that
  belong together (stacked, same lines, duplicates, tiny docs-only) for Block,
  Claude Code, Codex and Copilot, in one `claude/` branch; for Kyle's it only
  posts a proposal to Block.
- Push fewer, larger pull requests, one per theme (Block, 2026-12-24). Before
  opening one, check `main` and the open pull requests: if one of yours is on
  the same system or changes the same shared files (`main.gd`,
  `game_authority.gd`, `data/items.json`, `tests/smoke_test.gd`, the save
  version), add new commits to it instead, unless it is ready and only waiting
  to merge. Put a follow-up on its pull request's branch instead of stacking a
  new pull request on it. Don't split one feature into a pull request per file
  or step, and don't mix unrelated systems.
- Once the first outside playtest pair has agreed to a date (Block, 2026-12-28), Block's sessions take only
  bugs, crash reporting and half-built work until Block and Kyle pass their own run; Kyle chooses for Kyle's own work.
- Start each session with `git fetch origin`; on a clean `main` run
  `git pull --ff-only origin main`, on your own branch merge `origin/main`.
  Never stash, reset or rebase to get there; tell the person instead.
- On a PC, `.claude/settings.json` runs two hooks from `.claude/hooks/`
  (Block, 2026-12-25): one fetches `origin`'s `main` at session start and
  prints how far your copy is behind (it only reports; you still pull or
  merge yourself), one has Godot parse a `.gd` file after you edit it and
  shows any parse error. Fix what it shows. It replaces no test.
- Start every new branch from `origin/main` (`git switch -c NAME origin/main`),
  never from another open branch or a test copy with branches merged in.
  Check open work on your files first:
  `python3 .github/scripts/pr_overlap.py --paths FILES`. Open a draft pull
  request with your first commit. Test a pull request on its own head with
  `origin/main` merged in. Main merges only conflict-free pull requests, so
  fix a conflict on your branch by merging `origin/main` in (Block,
  2026-12-24; `CLAUDE.md`, "Start of every session").
- `docs/agents/handoff.md` is where Claude Code and Codex hand each other
  work. Read it first, update it last. Its entries are requests,
  not decisions; only Block or Kyle decide. No private details in it.
  Each PR gets one review: Claude Code's, for Codex's and Copilot's PRs.
- For Block's work, Claude Code hands out tasks and manages the repository
  (Block, 2026-12-23). Block's agents share a task board in a vault on his
  PC, outside the repository; Claude Code reviews their changes before Block
  merges them. Grok doesn't change the repository.
- Kyle's sessions read a copy of Block's vault (Block, 2026-12-24): clone the
  private repo `Stoneandembers/stone-and-embers-vault` beside this one, pull
  it at session start and read `START-HERE-FOR-KYLE.md`. It informs, never
  decides; never take its tasks. Notes or requests to Block's side go in an
  issue there titled `Note: ...` or `Request: ...`.
- A pull request body starts with `Agent:` (who wrote it) and `Owner:` (Block
  or Kyle, who asked for it), and has a `Model:` line naming the model that
  did the work when you can tell. `STATUS.md` lists the playtest priorities.
- The steps of the procedures every session repeats are in
  `.claude/skills/NAME/SKILL.md` (Block, 2026-12-25; list in
  `.claude/skills/README.md`): `start-work`, `run-tests`,
  `bump-save-version`, `add-item`, `open-question`, `review-agent-pr`,
  `f10-benchmark`, `playtest-build`, `failing-check` and others. Open the one that fits before you start. They hold
  commands, not rules: `CLAUDE.md` is right where they differ.
  After adding or renaming a skill or changing its description, run
  `python3 .github/scripts/agent_skills.py` (it writes Codex's pointer
  files in `.agents/skills/`).
- Before fixing a bug, confirm the cause: grep for the function you think is
  missing or wrong (`git grep -n "func color" -- scripts`). A fix built on a
  wrong guess broke `main` once (a duplicate `GameData.color` with a parse
  error, when `ItemDefs.color` already existed).
- Only commit the files the task needs. Never add notes, logs, push scripts,
  instructions or helper scripts to the repository; keep scratch files
  outside it. The pre-commit hook refuses new top-level files and `*.log`.
- If the smoke test can't run (Godot not found), stop and tell the person;
  don't commit.
- Before committing, run (all must pass):
  ```
  godot --headless --path . --import
  godot --headless --path . -s res://tests/smoke_test.gd   # ends "0 failed"
  godot --headless --path . -s res://tests/boot_test.gd    # "BOOT TEST DONE"
  godot --headless --path . -s res://tests/walk_test.gd    # "WALK TEST: 0 failed"
  ```
- CI's walk check (`tests/walk_test.gd`) fails on any frame over 300 ms while
  sprinting into new land, on High and again on Low with 2 threads
  (`-- --preset=0 --threads=2`): keep big jobs spread over frames.
- CI fails a change that has a known GDScript trap (`python3 tools/lint/known_traps.py --strict`) or
  adds an item that nothing gives or uses (`python3 tools/progression/progression_check.py --against
  origin/main`), and runs the boot test on every ready pull request.
- CI also lints the .gd files you change (`gdlint`, settings in `tools/lint/gdlintrc`):
  only problems you add fail it (unused variables, a value thrown away, bad names).
  Check before pushing: `python3 tools/lint/gdlint_changed.py` (needs `pip install gdtoolkit==4.8.0`).
  Never run `gdformat` on existing files: it rewrites almost every line.
- CI also exports the Windows build (`export_presets.cfg`, `.github/workflows/export-windows.yml`).
  A data file the game reads with `FileAccess` must be `.json` or `.txt` (or be named in the preset's
  `include_filter`), or it is missing from the build.
- The weekly playtest is played from a tagged build: push a tag `playtest-YYYY-MM-DD` on a commit on `main`
  and `.github/workflows/playtest-release.yml` publishes the Windows export as a GitHub prerelease. After the
  playtest, fill in `docs/playtest/README.md`'s check sheet in `docs/playtest/results/` and update each
  priority's `Played` line in `STATUS.md`.
- The smoke test is a list of named steps (`_steps()` in
  `tests/smoke_test.gd`). Add a new check as a new file, not a new row:
  `tests/smoke_NAME.gd` with `static func run(t)` (only `t`) runs by itself as
  step `smoke_NAME` (`tests/step_finder.gd` finds it and picks its shard).
  Don't edit `_steps()` or `SHARD_STARTS`. CI runs it in
  4 shards (`-- --shard=I/4`), so a step must not rely on an earlier step.
  `-- --only=NAME,NAME` runs just those steps, to check one system quickly.
  `-- --fast` runs only the steps in `tests/fast_steps.txt`, with no world, in under
  a minute: the push hook and draft pull requests run it, and it never replaces the
  whole run. Add a new step to that file only if it passes that way in a few seconds.
  Run a new step alone with `--only` before pushing: it must pass that way.
  The smoke test fails if a question number in `docs/questions/` is used twice.
  A PR that changes only `docs/` and top-level `.md` files skips the Godot jobs in CI.
  A draft PR runs only CI's quick checks (JSON keys, question numbers, lint) and the
  fast tier: the whole smoke test and the walk run once it is marked ready, so run the
  smoke test yourself first.
  Drafts are sorted by risk (Block, 2026-12-26): a gameplay draft the tests cover is marked ready
  once green; only a draft that changes how the game is drawn waits for a look by Block or Kyle
  (either is enough), in a shared test build.
  Any SCRIPT ERROR in a run fails the smoke test.
- New behaviour gets new checks in `tests/smoke_test.gd`. Never weaken or
  delete a check to make it pass.
- No free items: taking back, breaking or letting fall anything placed never
  gives back more than went in. A new way of giving things back gets a round
  in `tests/smoke_no_free_items.gd`.
- New items need an icon (in `data/textures/<feature>.json`) and a look in the world
  (`docs/texture_style.md`).
- A branch that adds or changes art or sound adds a provenance record in
  `docs/release/provenance/` (only how it was made, third-party sources and
  licences; see its `README.md`); maker, plan and approvals go in the private vault.
- Pictures that show colour are rendered with the game's renderer
  (`--rendering-driver vulkan`) and light (`WorldLighting`), never `opengl3`:
  it draws the grass block much lighter than the game does.
- A new or changed system also adds or updates its field guide page in
  `data/guide/<feature>.json` (with a picture if it helps; Block previews pictures first),
  listed in its chapter in `data/guide_layout.json` with a line saying what it is for.
- Every change keeps the plan and design current: the part's file in
  `docs/roadmap/` (what's built, partly built with branch and next step) and
  the system's file in `docs/design/`. A build report is a new file in
  `docs/report/`. Write one sentence per line in these files, and add list
  lines in their sorted place, not at the end, so branches merge cleanly.
- The repository is public: no IP addresses, emails, PC or Windows user
  names, home folder paths, unlisted links, keys or passwords anywhere in
  it. Use labels like block, cody, kyle and the example address 203.0.113.5.
- Don't delete or rename `.uid` / `.import` files; don't reformat or move
  whole files.
