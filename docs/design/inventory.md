# Inventory, off-hand and carrying (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- A right click on a thing lying on the ground picks it up (`RightClick.picks_up`, Block, 2026-12-26: "right click should be the pickup item key bind"); Shift+right click is the old right click, which throws, lays or places.
  When what is in hand works on that very thing (`RightClick.works_on`: a hammerstone on leather-hard clay, lime putty on a hide, paint on a tool of another colour, ears on a hide to thresh), a plain right click does that instead, and E picks it up; the target box shows which (Block, 2026-12-28).
- **Eating is held (Block, 2026-12-28).** Right click held for `eat_hold_s` with food in hand, or with a remedy that has something to do, eats one, wherever it is aimed; the hand starts for the mouth at `eat_cue_s`, and held on it eats another every `eat_next_s` until the stomach is full (`EatHold`, `scripts/player/eat_hold.gd`; numbers in `data/survival.json` "nutrition").
  Let go sooner it was a tap, and `Player.tap_right_click` does what a right click does with anything else in hand: food is put in, hung or cooked where it is aimed, or laid down for the recipes that start from it, without Shift.
  A tap never eats, also not through `request_place`.
  E still picks up as before (question 92802).
- Picking up set-down things (asked for by Block after the 2026-12-19 playtest; Block chose hold E on a card): **hold E** (`TakeUp.HOLD_S`, 0.4 s) on a placed thing picks it up whole with what is in or on it (`request_take_up`, `TakeUp`).
  It works on piles of things on the ground (more than one thing), laid workpieces, unlit fires (their tinder and wood), woodpiles, placed storage, drying racks, tubs, mortars, compost bins, traps, empty hives, sluices and set-down lights.
  What is inside comes into the inventory first, as far as it fits, and the thing itself last, so nothing is dropped: a big basket is emptied into your slots and then picked up, a small one comes up full, a rack's bark comes off and then the rack.
  It never takes a burning fire, a charcoal mound, a hive with bees, a hitched hauler or an animal, and never throws away a half-knapped or half-carved workpiece (that stays a choice in its panel).
  On these, a tap of E acts when E comes up (so the hold can be told apart); looking away cancels; the HUD's work bar fills while E is held, and the target box shows "Hold E".
- Setting things down (asked for by Block, 2026-12-20: "being able to place/store items on the ground"; Block chose aimed, tidy spots where piles grow, on a card): Q sets one of the held thing down where you aim, Ctrl+Q all of it you carry (`request_drop`, `GroundSpots`, `Player.set_down_at`).
  Q is a loose item drop, including stock used in loose-item crafting (e.g. splitting timber, retting nettles). RMB is contextual use, including laying recipe workpieces or placing equipment; read the aimed action. Shift+RMB lays dual-use clay/rubble as workpieces instead of building. A wearable container can instead be placed from Back in Tab (see [storage](storage.md)).
  The live crosshair box adds a Q row alongside the contextual RMB and E actions when holding building stock, recipe stock, fuel or a placeable container; it distinguishes loose drops from workpieces and openable storage and uses the same spot fit as the authority (InteractionHints, GroundSpots.refusal).
  On a workpiece-laying action it shows the authority refusal before the click; a dual-use placement line explicitly identifies Shift+RMB when offered by the context.
  Right click in Tab splits a stack into a free slot on its own side: what you carry stays with you, and what is in the open store stays in it (`InventoryPanel._free_slot`, Block, 2026-12-28).
  Shift+RMB always lays stock down, before anything else the item could do on the ground (`Workpieces.lays`, `RightClick.lays`; Block, 2026-12-28): a hewn beam, slab or chute isn't built, a copper spear isn't thrown where it can lie, and tall grass or soft ground doesn't stop it.
  Aimed at a store, woodpile or fire it still goes in or on, and a vessel with something in it is poured out.
  The box adds a Shift+RMB line whenever the plain click does something else with stock (`InteractionHints._add_lay`), and the item's own text says "Shift+right-click it onto a surface to craft" (`Quality.describe`).
  Ctrl+Q pulls from the inventory (asked for by Block, 2026-12-20: "bulk placing items should pull from inventory"): it sets down the held stack and then every other stack like it (`Inventory.same_kind`) in the hotbar, the worn basket and belt pouches (`GroundSpots.PULL_AREAS`, `like_slots`, count `GroundSpots.ALL_CARRIED`), until the block is full.
  Nothing is set down on a lit fire (Block, 2026-12-24, finding 26 of the Stone Age playtest: a fire hidden under dropped items burned the player): aimed at a lit campfire, Q sets the thing down just past the fire's edge on the player's side, a ground spot within `drop_clear_m` of a lit fire is never offered, and when no spot beside it fits the refusal says "Not on the lit fire" (`FireClear`, `GroundSpots._fit`).
  Ctrl+Q aimed at a pile of something you carry adds all of it you carry to that pile, whatever you hold (question 1162); with none of it on you, it sets down what you hold as usual.
  Dragging a stack out of the inventory still sets down that one stack.
  Aimed at a block top it goes there (up on a block too), at a block's side on the ground before it, at a pile onto the pile, at nothing 1 m ahead; dragging out of the inventory also goes 1 m ahead.
  Every block top has 4 spots, one per 0.5 m cell: a thing sits in the middle of its spot, square to the way the setter faced (`yaw`, a multiple of 90 degrees).
  Like things (`Inventory.same_kind`) set on one spot join one pile, up to `pile_stacks` inventory stacks (`data/ground_spots.json`, 4; question 970), and the rest starts a pile on the next free spot of the block; a different thing takes another spot of the block, and with all 4 taken nothing more goes there.
  Long or wide things take 2 spots in a line, or the whole block top, lying along the way the setter faced (`footprints` in `data/ground_spots.json`, written from the ground models by `tools/ground/write_ground_spots.gd`; the smoke test fails while it is out of date).
  A pile is an item entity with `spot` and `yaw` (`GroundSpots.ENTITY_KEYS`, never part of its stack); items other systems drop lie loose and take the spot they lie in.
  It is drawn growing: copies in rows across its spots, a little overlapped, each layer above one smaller (`EntityViews._pile_xfs`, at most 3 layers and `max_shown` copies; the rows and layers are `GroundSpots.pile_grid` and `pile_layers`).
  Aiming at things on the ground (asked for by Kyle, 2026-12-23: "the hit box to pick up some items are very weird and hard to find"): an item is aimed at by a box the size of its ground model as drawn, not a fixed 0.3 m box (`ItemPick`).
  A loose thing's box is its model's bounds turned with it (`GroundLook.turn`, by its id), at least `ItemPick.MIN` round its middle, so the ends of a thatch bundle, a woven mat's corners and a torch or door drawn from one end out are hit and the look line no longer passes through them to the ground.
  A pile (set down on spots, or loose with more than one) is aimed at by its spots, any model end lying past them, and its height as heaped.
  The models' bounds are the `boxes` of `data/ground_spots.json`, one item a line, for every item whose model reaches out of `ItemPick.MIN`, written by `tools/ground/write_ground_spots.gd` with the footprints; the smoke test fails while they are out of date, so a new or changed ground model means running that tool.
  The same box is the item's `EntityManager.aabb_of` (the host's reach check), its target outline, and what `EntityManager.raycast` tests, so what is aimed at, reached and outlined agree.
  Picking piles up (asked for by Block, 2026-12-20: "all placed item piles should allow single item pickup and bulk item pickup"): a tap of E takes one thing off any pile or loose stack on the ground, and hold E takes the whole pile, as much as fits (`Interactions` passes 1 to `GameAuthority._pickup`; `TakeUp` takes the rest; questions 1160 and 1161).
  Shift+E on a pile takes one inventory stack's worth of it, `Inventory.stack_limit` (asked for by Block, 2026-12-21, question 1160): `Player` adds `"stack": true` to the target of the tap, `Interactions.take_count` turns that into the count `_pickup` takes, and the target is forwarded like any E, so co-op needs nothing new.
  Hold E still takes the whole pile (Block to confirm, question 1394), with Shift down or not.
  One thing alone comes up on the press of E, with no wait; on a pile of more, the tap acts when E comes up, as on other things hold E works on.
  A stick, firewood, kindling or scrap pile keeps its tally of trees right when one is taken (`Inventory.piece_of`, `drop_front`).
- Inventory:
  - An 8-slot hotbar (keys 1-8 or the mouse wheel; 6 slots until Block asked for 8, 2026-12-24: "give the player 8 hotbar slots"; `inventory.hotbar` in `data/items.json`, `Inventory.hotbar_slots`), a container worn on the back, eight wear slots for clothing (see HUD below), and an off-hand slot (`offhand:0`, `Hands`; asked for by Block): F swaps the held item into it.
    A map slot (`map:0`, `Inventory.MAP_SLOT`; asked for by Block, 2026-12-22) holds one map that works as a minimap (birch bark or wooden slab; `live` in `data/maps.json`), and only that: such a map no longer goes in the off-hand, F with one in hand puts it in the map slot, shift-click moves it in and out, and one picked up or made goes in the empty map slot first (`Inventory._auto_order`).
    A save from before the 8-slot hotbar gets the two new slots, empty, when it loads (`Inventory.ensure_areas`; no save version bump).
    The map slot is kept out of `AREAS` (crafting and counting leave it alone), still weighs, and stays with you when you die (`PlayerSurvival.die`).
    Saves from before it get the slot on load (`Inventory.ensure_areas`, called by `GameAuthority.from_save` for players here and away), with a minimap map held in the off-hand moved into it.
    The save version is 47 all the same, because the old bark maps found at abandoned camps are new generated entities (the generation fingerprint, question 2201).
    It holds any item not marked `two_handed` in `data/items.json`, and while it is full, two-handed work (swinging, throwing or shooting a two-handed tool, knapping, hewing, wedges, weaving, felling and splitting, marking or touching up a map) is refused: blocked rather than slowed (decided by Block).
    Carving with a flake or knife and other one-handed work stay open.
    It is not in `Inventory.AREAS`, so crafting and counting skip it; it still weighs and drops on death.
  - Picking up, gathering or crafting fills the hotbar first (asked for by Kyle, 2026-12-20): matching stacks are topped up first (hotbar, then basket, then pouches), and what is left takes the first empty hotbar slot, then the back container, then belt pouches (`Inventory._auto_order`).
    A back container (basket, pack frame) goes on the back first if the back slot is empty.
    Before 2026-12-20 only tools went to the hotbar first, and materials went to the basket first.
    With a basket or pack worn, a player can change that for themselves (`BagRules`, `BagRow`; asked for by Block, 2026-12-28: "Make it a toggle for baskets and packs, possibly an item filter you can select an item like grass to keep filling inventory once a stack is filled even with a open hot bar").
    Both are off to start, so the hotbar fills first as above.
    "Gathered things go here first" sends materials, parts, food, bulk and waste to the basket, then pouches, then the hotbar; tools, pots and skins, ammunition and clothing go to the hotbar as before.
    A kind added to the filter (up to 8; drag a stack onto "Add item", press its picture to take it off) never starts a new hotbar stack while the basket or a pouch has room.
    Stacks already started are topped up first either way.
    The choices are kept on the player's inventory (`bag_first`, `bag_items`), saved with the world and kept through death.
  - Stack sizes (Block, 2026-12-27: "larger stack sizes for most items notably the building items", since it took more than one stack of a single part to make a simple structure): one stack of a wall part covers a small hut, a room 3 blocks across inside with walls two blocks high being about 30 pieces.
    Wall and frame parts stack 32 (wattle and brush panels, wall logs, plank blocks and floors, log, mud brick and wattle-and-daub blocks, poles, rafters, posts), hewn beams, stairs, hurdles and slabs 16, small building stock 64 (planks, bricks, stakes, thatch, daub, mortar, plaster, cob); most other food, material and part stacks are doubled to at most 64.
    Hides and pelts, machine parts (gear boxes, shafts, pulleys, clutches), doughs, teas, traps and the full dirt and sod blocks (16) keep their old sizes.
    Cells (partial blocks) stay at 64 and tools at 1.
    Weight is the other limit: slots and stack sizes decide what fits, and carried weight only slows you (`carry` in `data/items.json`: full speed to 50 kg, half speed at 185 kg, no sprint above 100 kg; Block, 2026-12-27, "a smaller step each": limits up from 40, 150 and 80 kg, and the log, mud-brick, wattle-and-daub and fired-brick blocks lightened to 6 kg each), so a full stack of 32 of those blocks (192 kg) is carried at about half speed or hauled on a sledge.
    Numbers are first-draft (`docs/report/2026-12-27-stack-sizes.md` has every old and new size).
  - Stacks merge when the item, quality tier and every part's material and condition match (`Inventory.same_kind`) and nothing else they carry keeps them apart ([stack-state](stack-state.md)).
  - Bundles (Block, question 820, after the 2026-12-19 playtest): an item marked `"bundle": true` in `data/items.json` (sticks, firewood, kindling and wood scraps; Block, question 821) stacks across trees and quality tiers when its wood is as dry: one stack each for green, dry (dead or seasoned, `Fires.wood_dry`) and punky.
    The stack keeps a tally of its pieces by tree and state (`"mix"`, only while it holds more than one kind) and its one part is always a real piece from the tally (the front one), so fire, drills and crafting read a real tree and state; its quality is the pieces' average (`Bundles`).
    Pieces leave in a fixed order (the front kind, then the most common), and laying a stick down to carve brings the best one for carving to the front (`Bundles.best_for_crafting`).
    A fire or a woodpile first brings the worst one for carving to the front (`Bundles.worst_to_front`, the lowest `craft_values`; decided by Kyle, question 822), so the good wood is kept for crafting.
    A bundle seasoning in a woodpile turns every piece in it seasoned.
    Woodpile withdrawals use the inventory's exact bundle split and subtract only the accepted prefix, preserving the tree and condition tally even with room in several partially filled slots.
    A woodpile list withdrawal sends the selected row's key to the authority; a changed row is refused, never replaced with another stack of the same item.
    Ordinary seasoning progress does not invalidate a row until the wood changes condition.
    Both direct stacking and nearby bare-ground stacking refuse a covered or lit charcoal clamp.
  - Container size is the main carrying limit.
    Weight only slows you down.
    A full storage basket, plank box or storage jar lifted whole in both hands (Shift+E, `Lifting`; see [storage](storage.md)) counts in the carried weight too, slows you further by its own weight and stops sprinting.
    The HUD's load bar shows the exact weight against the heaviest load (`HUD.load_text`; Block, Q2).
- The Tab screen (Block, 2026-12-28, kept in its own style and polished; `InventoryPanel`):
  - Dragging one part of a two-handed join onto the other puts one in each hand and closes the screen ([craft cues](craft-cues.md)).
  - The title and the how-to line stay put, and everything under them is in a `FitScroll` (`scripts/ui/fit_scroll.gd`), which is as large as its content until the window runs out and scrolls after that, so nothing is cut off.
    A pad's D-pad scrolls the slot it moves to into view.
    In a window too small for it, the whole panel is first drawn smaller, down to three quarters size (`PanelFit`, `scripts/ui/panel_fit.gd`), so a 1280×720 window shows the hotbar without scrolling; it was cut off before.
  - Three columns (Block, 2026-12-28): your figure with what you wear at the top left, what you carry in the middle, and the hovered item's details down the whole right side.
  - The middle, from the top:
    `GlanceBar`, small pictures for the time, season, weather, wind, temperature and shelter (the shared `GlanceIcons`, also for the HUD), each with the short answer large and the exact figures small under it;
    `VitalsSheet`, your body in exact figures (health, body heat, water, food as a percentage and calories, hours awake, wet, breath, nutrition), the numbers the HUD only hints at;
    every status badge spelled out;
    then your slots in a frame, bigger (76 px) than the worn ones: back, off-hand and map with the "Drop item" square at the right, the basket and pouches, and the hotbar at the very bottom.
  - Packs of any size fit (Block, 2026-12-28: "it will still work with larger packs, as we intend more later game additions").
    When packs, pouches or an open box make more than two rows of slots, the slots draw at 62 px and the square at 1.75 of one; past 16 slots a grid goes 10 across; an open box takes the place of the words above the slots.
    What still doesn't fit scrolls in the pack's or the box's own list (`InventoryPanel._fit_lists`), and the drop square and the hotbar stay where they are; a controller's D-pad walks and scrolls the lists.
    Measured with three leather pouches as well: a 40 slot pack needs no scrolling at 1920x1080, an 80 slot one scrolls its list.
  - Under your figure: "Shelter and camp" (the next step; "All shelter needs" lists every tier, cellar and smokehouse) and "Current goals".
    `InventoryPanel.surroundings_text()` still gives the whole report in words.
  - Dragging a stack onto the "Drop item" square (128 px), or letting go of it off the inventory screen, drops it (Block, 2026-12-28); a cancelled drag keeps it.
  - An item's details show what it is and does; "How the quality is worked out" opens the parts' figures and how its materials rank (`DetailLines`).
  - A slot on this screen draws its painted icon alone, with no cut-off name; hovering shows the whole name large over the details.
    An item with no painted icon keeps its name, and so do the HUD's slots.
  - An empty wear slot or belt loop says what goes in it in the middle of the slot.
  - State on the slot (Block, 2026-12-28; `SlotMarks`, drawn by `ItemSlot`, so the HUD's hotbar shows it too):
    a green drop in the lower corner is wood or peat too damp to burn well and brown crumbs are rotting wood (dry wood is left clean; materials and parts only);
    a blue-grey bar up the right side is the damp left in unfired clay, or what is left of a soak a piece was taken out of part way (lime, tan liquor, brine, vinegar), and it drains away to nothing when ready;
    on a container the same bar is how full it is, coloured by what is in it (olive for water that must be boiled), with a pale cap for a lid, and on a crucible the copper or bronze set in it.
    A crucible can only be lifted cold, so a carried one never holds molten metal.
  - While a stack is carried (mouse drag or a controller's A), slots that would refuse it go dark, and stacks it tops up and the empty wear, back and map slots made for it light up (`DragHints`, which asks `Inventory.move` without moving, so the marks follow the real rules).
  - Right-click while dragging puts one down and the drag goes on (on the "Drop item" square it drops one); a controller does the same with X.
  - "Put matching away" on an open basket, box or cart sends in every carried stack of an item it already holds (`PutAway`); tools, worn gear and packed containers stay with you, as with Ctrl+Q.
  - Pointing at the load weight lights the three heaviest stacks of at least 1 kg and writes the weight on every stack over 3 kg (`LoadCulprits`).
  - A tool on the worn belt counts as carried wherever a tool is looked for (`Inventory.with_belt`; Block, 2026-12-28): the crafting list, work in the hands, optional steps, tongs for hot metal and the crucible, a spark striker, oiling, breaking ice.
    It wears and breaks where it hangs. Counts of parts and stock (`Inventory.stacks`, `count_item`, `take_item`) leave the belt out, so nothing on it is used up.
    A quick move takes a tool or pouch off the belt into the hotbar or the back container.
