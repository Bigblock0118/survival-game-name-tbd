# Storage and carrying containers (asked for by Block, 2026-12-16)

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

## Status

- **Storage** (moved from the status table in `ROADMAP.md`, 2026-12-18): Grid storage, set-down baskets, woven grass basket, coiled storage basket, wedges, mallet, split planks, plank box and pack frame: first draft built

## M6 storage usability pass (Block, 2026-12-22; first draft on main, pull request 510)

Block reports that storing collected items during early progression is difficult and ground storage is messy; in actual play baskets are currently used as player inventory storage.
**Decided by Block:** the early camp should use a combination of containers and organized material piles/racks, not rely solely on loose ground storage.

Repository baseline (main, 2026-12-22; not a new playtest):
- GroundSpots already has four spots per block, four inventory stacks per pile, visible growing piles and Q / Ctrl+Q deposit, E / Shift+E / hold E pickup.
- The existing Storage code and item data support placing bark and woven grass baskets (6 slots each), a coiled grass storage basket (16 slots) and a split-plank box (20 slots), but Block's reported use differs from this intended behaviour.
  Verify the actual worn-to-placed and placed-only basket paths, including hotbar transfer, reach, placement and the hints, rather than assuming that the first draft is usable.
  The 6-slot grass basket costs 10 cut grass and 3 twine; the 16-slot coiled basket costs 24 cut grass and 6 twine plus a carving step; these are existing recipes, not new targets.
- Woodpiles already store mixed wood up to 36 kg and season it; their selection list supports Take 1 / Take all, but (before this pass) Woodpiles.add deposited one piece per action.
- Tool and clothes pole racks already exist as category-filtered Storage, along with a drying rack for bark and food.
  Do not add competing rack types for the same purpose.

Storage follow-up and playtest (the first improvements merged in PR 510):
1. Reproduce Block's basket experience in a fresh co-op camp as host and guest; establish whether the obstacle is crafting, equipping, setting down, accessing contents or discoverability.
   Make a practical placed container available during early progression, with clear placement and access feedback, without making players rely on dropping everything on the ground.
2. Make organized bulk material storage practical alongside containers.
   Review existing piles and woodpiles first, measuring clicks, capacity, footprint, visual clutter and how easily a player can retrieve needed materials.
   Shift+right-click bulk deposits addressed the one-piece woodpile bottleneck in PR 510; keep the established pickup and wood-seasoning rules.
3. Check which early materials still lack convenient bulk storage after the above (stones, sticks, poles, clay and similar resources are candidates), then decide whether existing piles suffice or dedicated stockpiles/racks are warranted.
   Keep small varied items in containers and tools on the existing tool rack; preserve the current category filters and food risks.
4. Playtest a new camp with two players: collect materials, unload, locate and retrieve crafting stock, refill the fire, then save/reload and rejoin.
   Compare time, number of repeated inputs, ground clutter, and whether both players understand where their stock is.
   Check full stores, partial transfers, preservation of item metadata, simultaneous access and no loss or duplication through host authority.

Claude Code's repository handover (PR 499, `docs/handover/storage-for-codex.md`) identifies the back-slot/hotbar transfer, Q drop, tall-grass refusal with a misleading hint, and incomplete help text as concrete causes to investigate.
**Decided by Block (2026-12-22, [questions 2310 to 2317](../questions/q2310-m6-storage.md)):** promote the existing 6-slot bark box; add Set it down to the back slot; keep Q for item drops with placement feedback; fix target hints, first-equip tip and help/guide.
Improve existing piles and woodpiles before adding stockpiles; keep four stacks per pile and 36 kg per woodpile; use Shift+right-click for bulk woodpile deposits.
Codex started this pass (PRs 497 and 502); Block asked Claude Code to take over what Codex left unfinished (2026-12-22), and the combined pass with bulk woodpile deposits merged in PR 510.
Block also asked to make the differences between Q drops, right-click placement and crafting less confusing; audit current interactions and improve explanations before proposing broader control remapping.
See [M6 playtest](m6-stone-age-playtest.md) and [early-game easing](m6-early-game-easing.md) for the related survival work.

## Plan

Block asked for proper item storage: early backpacks and placed storage such as baskets and chests, made the way each era made them, and asked for them and the systems needed to craft them to be built (2026-12-16).
Design: [proposal](https://claude.ai/artifact/YTaR1eESKiYwuouYjUdsjq).

- **A slot grid like Minecraft and Vintage Story (decided by Block, 2026-12-16):** every container is a grid of slots, one stack per slot, with its shape in data (`container.grid: [columns, rows]`).
  Opening placed storage shows its grid above your backpack and hotbar; drag, split and shift-click work across them.
- **One system (first draft, `Storage`):** a placeable container is set down with right-click and becomes placed storage that keeps its contents; E opens it, right-click with an item puts the stack in, "Pick it up" in the panel takes it back.
  Small baskets are picked up full (`carry_full`); big storage must be emptied first.
  - **Easier pick-up (asked for by Block, playtest 2026-12-19: "need to be able to pick up placed items easier"; built, first draft):** Block chose **hold E** (2026-12-19, on a card): holding E on any set-down thing picks it up whole with what is in it, as far as there is room, and a tap of E keeps doing what it did (`TakeUp`; see `docs/design/inventory.md`).
    The hold is 0.4 s (decided by Block, 2026-12-19, question 770).
  - **Stick bundles (asked for by Block, playtest 2026-12-19: "sticks should have less variables so collecting them doesn't clog the inventory"; built, first draft):** Block chose **bundle by dryness** (2026-12-19, on a card, question 820): sticks of any tree stack together, one stack each for green, dry and punky wood, keeping a tally of each stick's tree and state (`Bundles`; see `docs/design/inventory.md`).
    Kindling, firewood and wood scraps bundle the same way (decided by Block, 2026-12-19, question 821).
    Decided by Kyle (2026-12-19): fires and woodpiles take the worst stick off a bundle first, keeping the good ones for crafting, while laying a stick to carve still brings the best one (question 822; built 2026-12-20, `Bundles.worst_to_front`); punky sticks keep a bundle of their own (823).
  - **Setting things down on the ground (asked for by Block, playtest 2026-12-20: "ground placement of items needs work", "being able to place/store items on the ground"; built, first draft):** Block chose **aimed, tidy spots, piles grow** (2026-12-20, on a card): Q sets a thing where you aim, each block top has 4 spots, like things pile up on a spot, long things take 2 spots and wide ones the whole block, and E takes the pile (`GroundSpots`; see `docs/design/inventory.md`).
    **Decided by Block (2026-12-21, questions 970 to 972):** four inventory stacks per pile, ground food raided first (built), and rain does not wet ground piles for now.
  - **Single and bulk pickup, bulk placing from the inventory (asked for by Block, 2026-12-20: "all placed item piles should allow single item pickup and bulk item pickup, bulk placing items should pull from inventory"; built, first draft):** a tap of E takes one thing off a pile, hold E takes the whole pile, and Ctrl+Q sets down all of the held thing you carry from every slot, or tops up an aimed pile with all you carry like it (see `docs/design/inventory.md`).
    The keys follow hold E to pick placed things up whole (question 770) and Q / Ctrl+Q to set down; they are a first draft (question 1160).
    **Decided by Block (2026-12-21):** tap E takes one thing, Shift+E takes one inventory stack's worth of the pile (built, `Interactions.take_count`), hold E takes the aimed pile only (1161), and Ctrl+Q at a pile tops it up as built (1162).
    **Confirmed by Block (2026-12-21, question 1394):** hold E takes the whole aimed pile as far as it fits.
  - **Hotbar first on pick-up (asked for by Kyle, 2026-12-20: "make the new items you pick appear in the hot bar first till it is filled"; built, first draft):** anything picked up, gathered or crafted that needs a new slot goes to the first empty hotbar slot until the hotbar is full, then to the back container, then to belt pouches (`Inventory._auto_order`; see `docs/design/inventory.md`).
    Before this, only tools went to the hotbar first and materials went to the basket first.
    A basket or other back container still goes on the back first, and a stack already carried is still topped up first wherever it is.
  An empty container can be stored inside another; a full one can't.
  The M4 food stores (the lidded bark box and the lined storage pit) are part of it: each container has its own spoil rate (`container.spoil_mult`, `sealed_mult`; a pit's comes from its lining), food in any set-down container spoils at that rate out of the sun (default 1, the shade rate, for open baskets), and anything else in it cures as if carried.
  Placed storage, fires, racks, woodpiles, tubs and mortars can't share a spot.
- **M6 playtest fix (Block's playtest notes, 2026-12-17: "storage containers are not placeable with general item storage"):** the game side worked, but the player's right-click only reached the authority for blocks, recipe stock and fire items, so no basket, box or cache could be set down from the hotbar, a tool or other item right-clicked onto placed storage was refused, and food right-clicked onto it was eaten.
  `RightClick` (`sends`, `eats`) now decides which right-clicks go to `request_place`: every placeable container, mortar, hive, drying rack, pit liner, carried ember and pitch, and any item aimed at something that takes items (storage, a fire, woodpile, rack, mortar or tub; food goes in rather than being eaten, a spear is stored rather than thrown).
  Placed storage also keeps its spot: it can't share one with a hive or a pushed-in light, tinder and traps can't be laid on it, no block or cell can be built into it, and dug out from under, it drops to the ground below (`Storage.at`, `inside`, `settle`).
  No new request, so co-op forwarding is unchanged.
- **Stone Age, built (first draft):** the bark basket (6 slots, 3 x 2, worn or set down), a woven grass basket (twined from cut grass and grass twine: 6 slots, 3 x 2, half the bark basket's weight; this places Block's "coiled or woven grass baskets") and a coiled grass storage basket (4 x 4, too big to wear).
- **M6 early camp storage access (decided by Block, 2026-12-22, questions 2310 to 2316; first draft on main, pull request 510):** the existing six-slot lidded bark box is the first suggested camp store, alongside wearable baskets and tidy ground piles.
  The field guide explains its 3 bark / 2 root lashing recipe and optional pitch, plus later upgrades.
  A "Set it down" button at the back slot, truthful refusal hints (including tall grass), a first-wear tip and Q-drop feedback make existing storage discoverable.
  Shift with right-click stacks as much of the held wood on a woodpile as fits under its 36 kg, and the rest stays in the hand (question 2316, `Woodpiles.add`).
  No recipe, capacity, load or key binding changes: four stacks per pile, four spots per block and 36 kg per woodpile stay; check pile usability in co-op before changing them.
  Repository review follow-up (Block asked Codex to begin fixing bugs, 2026-12-22): preserve exact mixed-bundle tallies on partial woodpile withdrawal, reject stale co-op list selections instead of taking a different kind, and prevent nearby ground placement from adding wood to a charcoal clamp.
  First draft on main (PR 537, merged 2026-12-23); placed storage contents, pit linings and hauler cargo are kept on pickup too (PR 544, on main).
  Follow-up first draft on main (Block, 2026-12-23; pull request 595): show Q as a loose drop beside RMB and E in the relevant live target box, with the actual ground-spot and workpiece placement refusals.
  Block approved naming the single portion set down for eight common items on 2026-12-29 (question 3023 follow-up), with the targeted actions and refusal rules in place.
  Co-op stale slot transfer follow-up (Block, 2026-12-23): first draft on main (pull request 617), with host checks and live refresh; review and verify in a two-player game.
  Next: Block's co-op playtest (host and guest, save and rejoin with full stores).
- **Stone Age woodworking for storage, built (first draft; brought forward from M5 because Block asked for the containers and the systems to craft them, 2026-12-16):** wooden wedges (4 carved from raw timber) and a wooden mallet (carved from raw timber; a new "drive" crafting tool with its own Splitting skill).
  Split planks: lay raw timber down, tap a wedge into the end grain and drive it down with the mallet (the wedge is used up), then hew the faces: 2 planks, which keep the timber's species and condition and season in a woodpile.
  A split-plank box (6 planks, 4 cordage; 5 x 4, placed only) and the pack frame (a bent stick, 2 planks, 6 cordage, like Ötzi's; worn, 4 x 3).
  Neolithic people split oak planks with wedges for well linings and houses.
- **Container wear (decided by Block, Q44, first draft; may change later):** a worn basket or frame wears with game hours on your back, faster the fuller it is (`GearWear`, item `durability` in hours at quality 50: grass basket 120, bark basket 360, pack frame 1500; hide bags will sit between bark and wood).
  When it breaks, everything in it spills on the ground at your feet.
  Placed storage doesn't wear.
- **Clothes rack and tool rack (asked for by Block, 2026-12-18: "a clothes rack type storage for all the clothing types and variations, while a tool/weapons rack would be a good addition"; first draft):** Block chose **free-standing pole frames** for the Stone Age (2026-12-18, over plank wall pegs).
  Both are placed storage (`Storage`) with an `accepts` block in `data/items.json` that names the item categories that go in, checked for right-clicks, slot moves and shift-clicks alike (`Storage.refuse_item`, the view's `store_accepts`):
  - **Clothes rack** (2 stakes, 1 pole, 2 cordage; 6 slots, 3 x 2): clothing, plus belt pouches and empty worn baskets (bark, woven grass, withy pack basket; **decided by Block, question 490**, listed by id in `accepts.items`).
    Pouches hang on the stake pegs, baskets by their straps from the bar.
    Garments hang over the bar in their worn look (fur by species, leather, rough fibre) and small pieces (hats, mitts, shoes, belts) on pegs on the stakes; wet fur and leather dry there at the drying rack's rate, faster with a fire beside it (`dries_garments`, `Clothing.dry_hung`).
  - **Tool rack** (2 stakes, 2 poles, 6 sticks, 3 cordage; 8 slots, 4 x 2): tools, weapons and ammunition only.
    Long tools lean in their held model with their foot against the pegged low bar, short ones (a flake, a knife) hang from the high bar on a cord, and arrows or darts stand in a bundle.
  - Each stands facing the player who set it up (the entity's `yaw`) and is aimed at across its whole frame.
    Neither can be picked up until emptied.
    `RackModels` draws them (look only).
    Icons from `icons_racks_voxel.py` in Block's voxel item style.
    Open questions 490 to 492.
  - **Sizes stay 6 garments and 8 tools (decided by Block, question 492).** The tool rack stays as built (question 490).
    **A split-plank wall rack with pegs, hung on a wall piece, comes later with M5's later house pieces (decided by Block, question 491; plan only, not built).**
- **Stone Age, with later milestones (suggested, not yet decided):** a hide bag with hide work in M4.1 (the belt pouches are built: question 45); a withy pack basket and large withy storage basket with M4.1's withies and weaving; a hide bag hung from a branch or tripod as the raised food cache.
  The pack frame's lashed load (one log or a stack of full blocks) waits for the sledge and travois.
- **Metal ages and later (suggested):** carved wooden chests with a lid (Copper and Bronze Age, chisel joints), leather satchels, iron-bound chests with a lock (Iron Age; the lock matters for co-op), and crates, barrels and a framed canvas knapsack (industrial).
  Pottery jars stay in M8.
