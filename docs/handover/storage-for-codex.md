# Handover: early camp storage, for Codex (2026-12-22)

Block asked Claude Code for this brief on 2026-12-22 ("Pass off storage implementation to codex and I'll have it handle that based on the info you can provide on current systems").
Codex builds the M6 early camp storage pass planned in its draft pull request 497 (`codex/m6-fire-storage-roadmap`); this file says how storage works on `main` today, what is already decided, what isn't, and the rules a storage branch has to follow.
Everything here was checked against the code on `main` at `9e41a1b1` (2026-12-22); file and function names are given so you can check them yourself.
It is a snapshot, not the design: the system's design stays in `docs/design/storage.md` and `docs/design/inventory.md`, and the plan in `docs/roadmap/storage-and-carrying.md`.
Claude Code is not building storage; this is the only storage change from Claude in flight.

## Before you start

- Read `AGENTS.md` (once pull request 491 merges; until then the same rules are in that pull request's `CLAUDE.md` diff), `CLAUDE.md`, `ROADMAP.md` and the files below.
- List the open pull requests first (`gh api 'repos/Bigblock0118/survival-game-name-tbd/pulls?state=open&per_page=100' --jq '.[] | "\(.number) \(.head.ref) \(.title)"'`).
  On 2026-12-22 these touch files a storage branch is likely to touch:
  - 495 (fire upkeep, Claude): `data/fire.json`, `Fires`, `FireModels`, `FireHints`, and a Shift+right-click "whole stack onto a fire" (see "Fire is out of scope" below).
  - 496 (clay oven and bread, Claude): `data/items.json`, `data/recipes.json`, `interactions.gd`, `place_uses.gd`, `take_up.gd`, `tests/smoke_test.gd`.
  - 494 (soil nutrients): `interactions.gd`; 493 (game and fish stocks) and 468: `save_system.gd`; 477 (trail markers): `player.gd`; almost all of them: `tests/smoke_test.gd`.
  Keep your edits to those shared files small, and merge `main` in after each of them lands.
- One system per branch, a `codex/` branch name, `Agent: Codex` in the pull request body, and a draft pull request with your first push.

## Fire is out of scope

Block answered the fire questions 2300 to 2303 on 2026-12-22, and Claude's fire thread is building them on pull request 495 (branch `claude/project-thread-7f3d19`):
- 2300: every piece of wood burns twice as long (`hours_per_kg` 1.0 in `data/fire.json`).
- 2301: embers last 3 game hours, and the wooden spade banks a fire's embers under its ash (8 game hours).
- 2302: the fire shows its fuel (shrinking wood, lower flames and light at the end, a "burning low" warning, fixed target box text).
- 2303: Shift with right-click puts the whole held stack onto a fire; a plain right-click still adds one.

So a storage branch doesn't touch `Fires`, `FireModels`, `FireHints` (`scripts/ui/target_hints/fire_hints.gd`), `FireSpread`, `Charcoal` or the fire keys of `data/fire.json`.
The fire section of pull request 497 (`docs/roadmap/m6-early-game-easing.md`) predates those answers; rewrite it to point at question file `q2300-fire-upkeep.md` (on pull request 495) rather than plan fire work of its own.
Two traps where storage and fire share code:
- Woodpiles are storage, but their numbers live in `data/fire.json` (`woodpile_max_kg` 36, `woodpile_items`, `_woodpile_about`), `Woodpiles.cfg()` reads `GameData.fire_cfg()`, a covered woodpile is a charcoal clamp (`Charcoal.is_clamp`), and fire spread burns woodpiles (`FireSpread`, `embers.sources.woodpile`).
  Change only the woodpile keys of `data/fire.json`, in a separate small edit, after pull request 495's data change has merged.
- A Shift+right-click bulk deposit onto a woodpile would be the same gesture as 2303's onto a fire.
  If Block wants one (it isn't decided), build it the same way the fire thread does, after 495's code merges, so the two don't add two Shift handlers in `player.gd` or `PlaceUses`.

## What exists on main

### One storage system: `Storage` (`scripts/gameplay/storage.gd`)

- A container is any item with a `container` block in `data/items.json`: `slots`, `grid` [columns, rows] (a slot grid like Minecraft and Vintage Story, decided by Block 2026-12-16), `placeable`, `carry_full`, and optionally `spoil_mult`, `sealed_mult`, `raid_mult`, `sealed_raid_mult`, `box`, `shape`, `model`, `rack`, `accepts`, `haul`.
- The container stack keeps its own `contents` array, so a basket set down and picked up again keeps what is in it.
- Placed storage is one entity type, `"storage"`: `{"type": "storage", "pos", "item": <the container's stack with "contents">, "by": pid}` (plus `yaw` for racks), or for a lined pit `{"type": "storage", "pos", "pit": <lining item>, "contents": [...], "by": pid}`.
- Racks, the loom, the spinning wheel, the travois and plank sledge (`Haulers`) and the clay storage jar (pickling and brine: `Pickling`, `BrineJars`) are all `storage` entities with extra keys in their `container` block; any change to `Storage` reaches them too.
- While a player has storage open, the open container's slots appear to that player's moves as `store:N` (`Storage.view`); which storage is open is `open_store` on the player, transient and never saved.
- Food inside spoils at the container's `spoil_mult` (`Storage.spoil_mult`, `Storage.step`); anything else cures as if carried.
- Raiders take food from placed storage scaled by `raid_mult` (`Raiders`, host only); food on the ground is raided first (Block, question 971).
- Placed storage doesn't wear; worn baskets do (`GearWear`, `durability` in hours at quality 50, spilling their contents when they break; Block, question 44).

### Containers in `data/items.json`

| Item id | Name | Slots (grid) | Worn on the back | Picked up full | Recipe (from `data/recipes.json`) |
|---|---|---|---|---|---|
| `bark_basket` | Bark basket | 6 (3 x 2) | yes | yes | "Bark basket (6 bark, 2 cordage)" |
| `grass_basket` | Woven grass basket | 6 (3 x 2) | yes | yes | "Woven grass basket (10 cut grass, 3 twine)" |
| `withy_pack_basket` | Willow-rod pack basket | 8 (4 x 2) | yes | yes | "Willow-rod pack basket (20 willow rods, 3 cordage)", a weave |
| `cloth_sack` | Cloth sack | 8 (4 x 2) | yes | yes | "Cloth sack (2 cloth, 3 thread, 2 cordage, needle or awl)" |
| `pack_frame` | Pack frame | 12 (4 x 3) | yes | yes | "Pack frame (a stick, 2 planks, 6 cordage)" |
| `bark_box` | Lidded bark box | 6 (3 x 2) | no | yes | "Lidded bark box (3 bark, 2 root lashing)"; `spoil_mult` 0.8, 0.5 sealed with pitch |
| `storage_basket` | Coiled grass storage basket | 16 (4 x 4) | no | no (empty first) | "Coiled grass storage basket (24 cut grass, 6 twine)", with a carve step |
| `plank_box` | Split-plank box | 20 (5 x 4) | no | no | "Split-plank box (6 planks, 4 cordage)"; planks from wedges and mallet |
| `raised_cache` | Raised food cache | 9 (3 x 3) | no | no | "Raised food cache (3 poles, 8 willow rods, 4 cordage)"; `raid_mult` 0 |
| `storage_jar` | Clay storage jar | 6 (2 x 3) | no | no | pottery (fired); `spoil_mult` 0.6, 0.35 sealed |
| `clothes_rack` | Clothes rack | 6 (3 x 2) | no | no | "Clothes rack (2 stakes, 1 pole, 2 cordage)"; `accepts` clothing, pouches, empty worn baskets |
| `tool_rack` | Tool rack | 8 (4 x 2) | no | no | "Tool rack (2 stakes, 2 poles, 6 sticks, 3 cordage)"; `accepts` tools and ammo |
| `travois`, `plank_sledge` | Pole drag sled, plank sledge | 12, 24 | no | no | haulers (`Haulers`, "Hitch up" in the panel) |
| `warp_loom`, `spinning_wheel` | | 4 each | no | no | racks that keep only thread or fibre |
| `bark_pouch`, `grass_pouch`, `cloth_pouch`, `leather_pouch` | belt pouches | 2, 2, 3, 4 | on a belt loop | | `placeable` false: never set down as storage |

A lined storage pit is the other kind: right-click 8 cut grass, 8 straw or 4 birch bark (`pit_lining` on the item) onto the floor of a hole at least half a block deep and walled in on all four sides (`Storage.wants_pit`, `line_pit`, `is_pit_floor`); it is a 4 x 3 grid (`spoilage.store.pit_grid` in `data/survival.json`) and the ground keeps it `pit_cool_c` 6 °C cooler.
Sizes 44 to 46 and the rack sizes 492 are Block's decisions; the numbers stay tunable after playtests.

### Setting a container down: right-click only, from the hotbar

- `GameAuthority.request_place(pid, addr, target)` with `addr` "" uses the **selected hotbar slot** (`Inventory.selected_addr`), then `PlaceUses.route` (`scripts/gameplay/place_uses.gd`) decides what happens.
- The player only sends a right-click to the authority when `RightClick.sends` says the authority has a use for it (`scripts/gameplay/right_click.gd`); every `placeable` container is in it (`Storage.is_placeable`).
  This was the 2026-12-17 playtest fix for "storage containers are not placeable" (pull request 115): before it, no container reached the authority at all.
  A new right-click use needs a line in `RightClick.sends` (and, for food, `RightClick.eats`) or the player never sends it.
- In `PlaceUses.route`, a right-click aimed at an entity that takes items goes to it first (storage: `Storage.put`; woodpile, fire, rack, mortar, vessel); on the ground the order is: `TallGrass.placing_blocked` ("Tall grass grows here: pull or cut it first.", Kyle's rule, 2026-12-20), traps, `Storage.wants_pit`, mortars, hives, embers, drying racks, then `Storage.is_placeable` → `Storage.set_down`.
- `Storage.set_down` refuses unless the target is the **top face** of a voxel ("Set it down on top of the ground."), the cell above is air, it isn't water, it is in reach (`GameAuthority._in_reach`) and nothing else is placed there (`PlacedThings.is_free(a, pos, 0.5)`, one shared list for every placed thing: Block, question 1651).
- **Q and Ctrl+Q don't make storage.** `request_drop` → `GroundSpots.set_down` lays any item, a basket included, on the ground as an item pile ("A dropped basket keeps its contents"); E then picks it up rather than opening it.
  `GroundSpots` has no container check, so only right-click makes placed storage.

### Why placed baskets are hard to find in play

Block's report (pull request 497) is that baskets get used only as player inventory; these are the causes visible in the code:
- A container you pick up or craft goes to the back slot first when it is empty and the item is worn on the back (`Inventory._auto_order` puts `back:0` first for category `container`; `Inventory.refuse` lets only `wear: "back"` items in).
  So the bark, grass and withy baskets, the cloth sack and the pack frame land on your back, where right-click can't reach them.
- To set a worn basket down you have to open the inventory (Tab), move it from the back slot to a hotbar slot (drag it, or Shift+click it: `Inventory.quick_move` sends `back` to the hotbar first), select that slot, aim at bare ground and right-click.
  Nothing in the inventory panel offers "Set it down" for the back slot (`scripts/ui/inventory_panel.gd` has "Pick it up" and "Hitch up" buttons only for open storage).
- Most of the first-day ground is tall grass, and a container can't be set down in a stand until the grass is pulled or cut (`TallGrass.placing_blocked`).
  The right-click hint doesn't know this: `StorageHints.rmb_set_down` shows "Set the X down here as storage" as possible for any voxel target, without checking the top face, reach, a free spot or tall grass, so the hint promises what the authority then refuses.
- The controls help (`scripts/ui/hud.gd`, "Storage") names only "a box, storage basket or cache"; the field guide's storage page (`data/guide.json`, entry `storage`) says "Containers you wear go on your back; others are set down", and neither says a worn basket can be set down too.
- The two placed-only early containers cost more than a worn basket: the coiled storage basket takes 24 cut grass, 6 twine and a carve step, and the plank box needs split planks (wedges, mallet, raw timber).

### Using placed storage

- E opens it (`Interactions.route` → `Storage.open`): the inventory panel shows its grid above your own; drag, Ctrl+drag (one), right-click split and Shift+click (`request_quick_move`) work between them.
- Right-click with any item onto it puts the whole held stack in (`Storage.put`; food goes in rather than being eaten, a spear is stored rather than thrown); a container with anything in it can't go into another (`Inventory.refuse`, "Empty the X before you store it.").
- Racks refuse what their `accepts` block doesn't name (`Storage.refuse_item` for right-clicks, `store_accepts` in the view for moves).
- Hold E (0.4 s, `TakeUp.HOLD_S`; Block, question 770) picks it up whole (`TakeUp._storage`): a small one (`carry_full`) with its contents, a big one emptied into your slots first, as far as there is room.
  "Pick it up" in the panel (`request_store_take_up` → `Storage.take_up`) does the same but refuses a big one that isn't empty.
- Placed storage keeps its spot: no tinder, trap, block or cell on or in it (`Storage.at`, `Storage.inside`), and dug out from under it drops (`Storage.settle`, from `Settling.items`).

### Ground piles: `GroundSpots` (`scripts/gameplay/ground_spots.gd`, `data/ground_spots.json`)

- Q sets one of the held thing down where you aim, Ctrl+Q all of it you carry from the hotbar, the worn basket and belt pouches (`PULL_AREAS`, `ALL_CARRIED`); Ctrl+Q aimed at a pile tops that pile up with all you carry like it (Block, question 1162).
- Every block top has 4 spots (0.5 m cells); like things (`Inventory.same_kind`) join one pile up to `pile_stacks` 4 inventory stacks (Block, question 970), the rest starts on the next free spot; long or wide things take 2 spots or the whole top (`footprints`, written by `tools/ground/write_ground_spots.gd`, checked by the smoke test).
- A pile is an ordinary item entity with `spot` and `yaw` (`GroundSpots.ENTITY_KEYS`), drawn growing (`EntityViews._pile_xfs`, `max_shown` 24).
- Tap E takes one, Shift+E one inventory stack's worth (`Interactions.take_count`), hold E the whole aimed pile as far as it fits (Block, questions 1160, 1161, 1394).
- Rain doesn't wet piles (Block, question 972); food on the ground is raided first (971).

### Woodpiles: `Woodpiles` (`scripts/gameplay/woodpiles.gd`)

- Wood seasons only in a woodpile (decided by Block, M4).
- Only firewood starts a pile (`Woodpiles.starts_pile`: right-click firewood onto the top of the ground); raw timber and sticks right-clicked onto bare ground are laid as a workpiece instead.
- Right-click any `woodpile_items` wood (billet, firewood, kindling, wood scraps, stick, plank) onto a pile: **one piece per click** (`Woodpiles.add`), the worst stick for carving first (`Bundles.worst_to_front`; Kyle, question 822), up to `woodpile_max_kg` 36 kg ("The woodpile is full (36 kg). Start another one.", shown through `Units.mass`).
- E takes one piece when the pile holds one kind, or opens the list (Take 1 / Take all, `request_woodpile_take`) when it holds more (Block, question 771); hold E takes the whole pile.

### Other storage-like things already built

- Drying racks (`DryingRacks`, entity type `rack`, not `storage`) for bark and food; smokehouses; cellars (`docs/design/shelters-cellars-smokehouses.md`).
- Belt pouches (`Belt`, `pouch:N` slots, small items only; Block, question 45).
- Stick bundles (`Bundles`: sticks, firewood, kindling and scraps stack by dryness; Block, questions 820 and 821) cut how many slots wood takes.
- Hotbar first on pick-up (Kyle, 2026-12-20): new things fill the hotbar, then the back container, then pouches (`Inventory._auto_order`).

## What Block (and Kyle) already decided

Build to these; changing one needs both developers to agree if the other made it.
- A slot grid per container, its shape in data (Block, 2026-12-16).
- Set down with right-click; hold E (0.4 s) picks a set-down thing up whole (Block, 2026-12-19, question 770).
- Container wear, belt pouches, sizes: questions 44, 45, 46 (Block).
- Racks are free-standing pole frames (Block, 2026-12-18); pouches and empty worn baskets also on the clothes rack, plank wall rack later with M5's house pieces, sizes 6 and 8: questions 490, 491, 492 (Block).
- Ground piles: aimed, tidy spots, piles grow (Block, 2026-12-20); 4 stacks a pile (970), ground food raided first (971), no rain on piles (972).
- Pile keys: tap E one, Shift+E a stack's worth, hold E the aimed pile only, Ctrl+Q at a pile tops it up: questions 1160, 1161, 1162, 1394 (Block).
- Woodpiles: wood seasons only there (Block); E with one kind takes a piece (771, Block); worst stick first (822, Kyle).
- Hotbar first on pick-up, a back container still on the back first (Kyle, 2026-12-20).
- Placing needs tall grass pulled or cut first (Kyle, 2026-12-20).
- Everything in a camp is shared, and the owner is told when someone else takes from their storage (Block, question 530; `Ownership.tell_owner`, `Storage.peek_take` and `touched`).
- One shared "something there already" list for placed things (Block, question 1651, `PlacedThings`).
- Each core placed type (storage, woodpile, rack, fire and the rest) moves into the system registry when a branch next changes it (Block, question 1650; `docs/design/system-registry.md`).
  A storage branch that changes the storage or woodpile lines in the shared dispatchers should move that type into `Systems` (a `system_hooks()` in its helper and one line in `Systems._list()`), or ask Block to put it off; the woodpile's lines sit beside the fire's and the charcoal clamp's, so leave the woodpile until pull request 495's code has merged.
- Pull request 497 records that Block chose a combination of placed containers and organized material piles and racks for the early camp (2026-12-22); that is on a draft branch, not yet on `main`.

The 2026-12-16 storage questions were numbered 36 to 38 on the original branch and renumbered 44 to 46 when they merged; questions 36 to 38 on `main` are about the world and water, not storage.

## Not decided yet: ask Block before building

Pull request 497 lists these as open, and nothing on `main` answers them:
- Which placed container a player can make on day one, its recipe and its size (the existing recipes are first drafts, not targets).
- Whether set-down containers need a new way in: a "Set it down" button on the back slot in the inventory panel, a right-click on the worn basket in the inventory, Q setting a placeable container down as storage instead of as an item pile, or only better hints.
- Whether hint text alone is enough, and what the target box and field guide should say.
- Whether specialized material stockpiles (stones, sticks, poles, clay) are wanted beyond ground piles, woodpiles and racks, and their capacities.
- How bulk deposit onto a woodpile works (Shift+right-click like 2303's fire rule, hold right-click, or a "put all" in the woodpile list), and whether the 36 kg cap changes.
- Whether more slots per pile or per block top are wanted (970 says 4 stacks a pile).
Put each as a numbered question with options and a recommendation in a new `docs/questions/q<NNNN>-<topic>.md`, taking the next free block of ten above every number on `main` and in the open pull requests (pull request 495 holds 2300 to 2309 on 2026-12-22, so the next free block was 2310 then; check again).
Don't pick an answer yourself, and don't treat a pull request description as a decision.

## Discoverability fixes to consider

Suggestions only; each changes how the game plays and needs Block's go-ahead (as questions, above).
1. Make the set-down hint honest: have `StorageHints.rmb_set_down` ask the same checks as `Storage.set_down` (top face, reach, free spot, `TallGrass.placing_blocked`) and show the reason ("Pull the tall grass here first"), as the building ghost does.
2. Offer setting down a worn basket without the hotbar shuffle: a "Set it down" action on the back slot in the inventory panel, sent through a `request_*` like any other move.
3. Let Q (and Ctrl+Q) set a `placeable` container down as placed storage rather than an item pile, or tell the player the difference when they drop one.
4. When a basket goes onto the back, say once how to set it down (a feedback line or an early hint in `scripts/ui/progress_hints.gd`).
5. Fix the controls help line in `scripts/ui/hud.gd` and the field guide's `storage` entry to say that worn baskets can be set down as storage too, and that tall grass has to be cleared first.
6. A cheaper early placed-only container, or let the 6-slot worn baskets stay the day-one store and make setting them down easy (a choice for Block).
7. Bulk deposit onto a woodpile, built after pull request 495 and the same way as its Shift+right-click on fires.

## Rules a storage branch has to follow

### Authority and co-op

- Every world and inventory change goes through a `GameAuthority.request_*`; UI and player code never edit an inventory or entity themselves.
  New storage logic goes in `Storage`, `GroundSpots`, `Woodpiles` or a new focused helper, with only the `request_*` line in `game_authority.gd` (list in `docs/design/authority-helpers.md`).
- A new `request_*` (or an F6 debug call) needs an override in `ReplicaAuthority` (`scripts/net/replica_authority.gd`) and an entry in `ReplicaAuthority.FORWARDED` with its argument types after the player id; the smoke test fails if one is missing.
  The storage requests already there: `request_place`, `request_drop`, `request_move`, `request_quick_move`, `request_interact`, `request_take_up`, `request_store_close`, `request_store_take_up`, `request_woodpile_take`.
- Read the local player as `main.local_pid` or the panel's `pid`, never a literal `1`.
- Placed storage, piles and woodpiles are entities with a `pos`, so `NetInterest` sends their changes to players within `NEAR_M` 448 m and keeps the rest until a player comes near; a new kind of shared state needs its key in `NetSync.shared_state()` (and `NetSync.DELTA_KEYS` if it grows with play).
- `open_store` is dropped when a player leaves (`NetSync.leave_player`); keep it transient.
- `open_store` is kept per player and nothing in `Storage.open` stops a second player opening the same storage; test that moves from both don't duplicate or lose items.
- Things players set record who set them (`by`), and taking from another player's storage tells them (`Ownership.tell_owner`).
- The full checklist is in `docs/design/coop.md` ("Checklist for a new system").

### Saves and the generation fingerprint

- `SaveSystem.VERSION` is 47 on `main` (`scripts/save/save_system.gd`, with its history in the comment beside it).
  Bump it when the save format changes (a new key that old saves lack and the game can't default, a changed entity shape); new optional keys read with a default don't need a bump.
- `tests/golden/generation.txt` holds a fingerprint of the test world's first 1024 m and the save version it was taken at (`tests/smoke_gen_fingerprint.gd`; Block, question 2201).
  Any version bump rewrites it: `godot --headless --path . -s res://tests/smoke_test.gd -- --only=smoke_gen_fingerprint --write-generation-golden`.
  If another branch bumps the version first, merge `main` and write it again rather than picking a side.
  Storage that doesn't change generation (new items and entity keys only) leaves the fingerprint alone apart from that version line.

### Data

- Tune numbers in `data/*.json`, not in code; `GameData` validates the files at startup.
- Renaming or removing an item, recipe or key means updating every use and `GameData`'s validation in the same branch.
- Run `python3 .github/scripts/data_keys.py` before pushing a data change: a key used twice in one JSON object fails CI (two branches adding the same item id merge cleanly but break).
- `data/items.json` and `data/recipes.json` are shared by many branches: keep edits small and in place.

### Numbers shown to the player

Every number with a unit goes through `Units` (`Units.mass`, `length`, `volume`, `temp`...), never a hard-coded "kg" or "m"; guide text writes `{m:5}`, `{c:37}` and so on.
`Woodpiles.add`'s "full" line already does this.

### Art and assets

- A new item, placed piece or world object comes with its art in the same branch: an inventory icon in `data/textures.json` (the smoke test checks every item has one) and its look in the world.
- Item icons and models use Block's chunky voxel style (`VoxelItems`, `assets/models/voxel_items.json`; `docs/design/textures-and-models.md`, `docs/texture_style.md`); new UI art goes in `assets/ui/` through `UiStyle`.
- Before generating or hand-making a sound or texture, check freesound.org, ambientcg.com, polyhaven.com and kenney.nl, use only CC0 or similar public licences, and record each asset's source and licence in the pull request and the docs (Block, 2026-12-22).
  Never upload Vintage Story game files.
- Block sees new art as preview pictures before it goes in.
- A branch that changes a system updates its field guide page (`data/guide.json`).

### Engine and code

- Godot 4.8 stable and pure GDScript only.
- Declare types where `:=` can't infer them (values from a `Dictionary` or untyped `Array`, inventory slots that can be `null`); see "Engine and code" in `CLAUDE.md`.
- A new crosshair or right-click hint goes in its system's helper in `scripts/ui/target_hints/` (here `storage_hints.gd`, `woodpile_hints.gd`, `rack_hints.gd`), not in `main.gd`; `RmbHints._action` asks them in order, first answer wins.
- Keep every frame short: look things up through `EntityManager` indexes (`near`, `within_xz`, `typed`), never by scanning every entity.

### Tests

- The smoke test is the gate: `godot --headless --path . -s res://tests/smoke_test.gd` exits 0 and ends with "0 failed".
  CI runs it in 4 shards (`-- --shard=I/4`, split at `SHARD_STARTS` in `tests/smoke_test.gd`); each must pass alone.
- Storage checks today: `tests/smoke_storage_place.gd` (step `smoke_storage_place`), `tests/smoke_racks.gd` (`smoke_racks`), `tests/smoke_ground_spots.gd` (`smoke_ground_spots`), `tests/smoke_take_up.gd`, `tests/smoke_ground_raids.gd`, and woodpile checks inside `tests/smoke_test.gd`.
  Run one alone: `godot --headless --path . -s res://tests/smoke_test.gd -- --only=smoke_storage_place`.
- New behaviour gets new checks in the same branch, in its own `tests/smoke_<topic>.gd` with one row in `_steps()`, and the step must pass run alone with `--only` (it sets up what it needs; the test player starts each run on the main test site).
- For co-op, add at least a check that a new call is forwarded (see `_test_coop` in `tests/smoke_test.gd` and `tests/smoke_coop_workpieces.gd`).
- Also run the boot test for UI or input changes (`res://tests/boot_test.gd`, prints "BOOT TEST DONE"), and the walk test after anything that runs while playing (`res://tests/walk_test.gd`, "WALK TEST: 0 failed").
- `python3 tools/lint/gdlint_changed.py` (with `pip install gdtoolkit==4.8.0`) fails only on lint problems your branch adds.
- Never weaken or delete a check to make it pass; when a mechanic changes on purpose, change its checks and say so in the pull request.

### Docs in the same pull request

- `docs/design/storage.md` and `docs/design/inventory.md`: how storage works once your branch merges.
- `docs/roadmap/storage-and-carrying.md`: what is built, partly built (branch and next step) and decided, with who decided it; one sentence per line, new lines in their sorted place.
- `docs/questions/`: your new questions, and answers marked in place with who answered and when.
- `docs/report/<yyyy-mm-dd>-<topic>.md`: what you built and how it was tested.
- Status as it is on `main`: "first draft on branch `codex/...` (pull request N)" until it merges.
