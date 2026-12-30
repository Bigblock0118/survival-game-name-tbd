# HUD and equipment screen (asked for by Block, 2026-12-16)

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

## Status

- **HUD and equipment** (moved from the status table in `ROADMAP.md`, 2026-12-18): HUD pass, player model, wear slots, equipment screen, clothing totals, belts with hang points and quick-draw, HUD size, structure class on the HUD and a Surroundings panel: first draft built, all on main. The Surroundings panel and the HUD structure line read real weather, seasons, regions and M5 room evaluation (first draft on main)

## Plan

Block asked for a better HUD and a player inventory and equipment screen that shows the player model with its worn clothes, bags and belts.
The plan below is a proposal in three steps; what Block hasn't confirmed is listed under "Open questions" (40–43).

- **Smaller popups (asked for by Block, 2026-12-28; first draft on main (pull request 1160); Block OK'd the look from before and after pictures).**
  The crosshair prompt hugs its text on a see-through pill with one or two actions on a line and a short work bar.
  Pickups become small icon lines, refusals get a coloured edge, and thoughts sit unboxed above the hotbar.
  The step and tip card moves to the bottom right and shows one tip at a time.
  The health, food and water bars always show, not just their pictures (Block, 2026-12-29: "the health bar is still intended to show top left not just the icons").
- **HUD pass (first draft built).** Every exact number first stayed on the meters (Kyle, question 5); Block and Kyle agreed to the simpler meters below (question 113001, 2026-12-28).
  A meter at its normal stage fades back; one that reaches a stage lights up.
  Status badges under the meters show what is acting on you now (`HudStatus`): losing heat or warming up, each warmth source with its degrees, a heavy load, a low nutrient group, asleep.
  A day bar under the clock.
  The held item's name and use fade out a few seconds after it changes.
  Food in a slot shows a freshness bar.
  A repeated message stacks ("x3").
  F1 help is split into pages by topic (F1 steps through them, then closes).
- **Simpler HUD (asked for by Block, 2026-12-28; first draft on main (pull request 1130)).**
  "Overall should be simplified, health hunger/thirst. body temp, wet, and exhaustion should be indicated but it doesn't need a full bar", with exact data on an inventory screen (pull request 1129).
  Meters top left, the date and time box moved to bottom left, bars keep their numbers in less bright colours, hunger as a percentage with calories and nutrition in a menu.
  Block OK'd the look on a mock-up before it was built.
- **Date box beside the hotbar (asked for by Block, 2026-12-29; first draft on main (pull request 1195); Block OK'd the look).**
  "The box on the bottom left should land next to the hotbar not above it", said of a 1280×720 picture.
- **Smaller health box (asked for by Block, 2026-12-29; first draft on main (pull request 1195); Block OK'd the look).**
  "Health bar box should take up less of the screen."
- **Hotbar parts (asked for by Block, 2026-12-29; first draft on main (pull request 1195); Block OK'd the look).**
  "Basket and off hand switching sides and all item boxes of the hotbar be seperate part then the tooltip whats in your hand messssage".
  The off-hand stands left of the numbered slots and the basket right, and the held-item message has its own box above them.
- **Minimap and block coordinates (asked for by Block, 2026-12-28).** "We need to also improve the mini map display, and add a toggle for block coordinates."
  Block picked "Build it as drawn" on the mock-up (birch bark map): colour washes for water, woods and rock, compass points, a scale bar and the facing, with coordinates off until N or Options switch them on.
  First draft on main (pull request 1130).
  The X, Y and Z letters are yellow and the numbers white (Block, 2026-12-28).
- **Players and waypoints on the maps (asked for by Block, 2026-12-28; first draft on main (pull request 1130)).**
  "Mini map and map screen also should show co-op players, and when a player travels off the map should show the marker on the side they traveled so they can still find there way back, as well as a system for markers that show the waypoint the same way off which edge it is."
  A sign ticked "Show the way to it" is the waypoint (`docs/design/maps.md`).
  Others show live only on live maps and not while PvP is on (question 113002, Block, 2026-12-28).
- **Getting hurt effects (asked for by Kyle, 2026-12-20; first draft built on `claude/project-thread-69mqow`).** Losing health shows and sounds like being hurt, whatever hurt you (a bite, a goring, a burn, a cave-in, a sting).
  A hit flashes the screen rim red, harder for a bigger hit, the view jolts and tilts for a moment and a dull thud plays.
  Below a quarter of your health the rim stays dark red and beats with a heartbeat that quickens as health falls.
  Slow harm (hunger, cold, bad water, smoke) never flashes, nor does harm taken while asleep.
  - **Knockback (asked for by Kyle, 2026-12-20, first draft built on the same branch):** getting hurt throws you a little away from what hurt you: a bite or goring pushes you back from the animal and a burn pushes you out of the fire, harder for a bigger hit, with a small hop.
    Harm with no side to it (hunger, a cave-in from above, a bee sting) doesn't push.
  - **Where a hit came from (asked for by Block, 2026-12-21, question 1112; built, first draft on `claude/project-thread-27kcd0`):** a red mark at the screen edge toward the animal or fire that threw you, for about a second (`HitMarks`); stings and arrows don't push, so show none (question 1393).
  Decided by Block (2026-12-21): keep the hit flash and jolt as built (1110), no option to turn off the jolt (1111), keep the dark rim and heartbeat only at low health (1113), and bites and burns push but stings and arrows don't (1114).
- **Wear slots and equipment screen (first draft built).** The wear slots (see "Hide work", `GameData.WEAR_SLOTS`) are a `worn` area of the inventory: nine slots in `Inventory.WORN_SLOTS` order (hat, face, shirt, jacket, belt, pants, gloves, shoes, neck), addresses `worn:N`; the back slot stays `back:0` (save VERSION 16).
  Worn items are never counted, taken or auto-picked up for crafting (`worn` is not in `Inventory.AREAS`).
  A slot refuses an item whose `wear` is another slot; shift-click puts clothing on its empty slot and takes it off into the basket or hotbar.
  Survival passes the worn stacks to `Survival.comfort_c` through `Clothing.comfort_shift` (M4.1's fur cloak, foot wraps and mitts now keep you warmer when worn), and so do the HUD's "need" temperature and status badges.
  Tab shows a "Worn" column (`EquipmentView`): the slots around a turnable `PlayerModel` of what you wear, beside the basket grid and hotbar.
  - Starting clothes: `rough_fibre_tunic`, `rough_fibre_leggings`, `rough_fibre_wraps` (items with `"starting": {"q": 5}`, Poor quality, not craftable, Block's Q63, first numbered 47).
    They give a very small amount of warmth (Block, Q61: about 1 degree together at their Poor quality); `survival.json`'s `body.comfort_c` is now the comfort temperature with nothing on, raised by the same amount, so play in the starting clothes is unchanged.
    They never wear out.
  - Death (Block, Q60): worn clothes never drop; you respawn wearing them. Carried starting clothes go back on if their slot is free.
  - Clothing condition and mobility (Block, Q57, first draft, `GearWear` and `Clothing`): worn clothing with a `durability` counts game hours of wear at quality 50 (fur cloak 720, mitts 360, foot wraps 240); work, walking and being wet wear it faster.
    It keeps less warmth as it wears thin (down to half) and falls apart at 0.
    `clothing.mobility` slows you (fur cloak x0.97), multiplied into `speed_factor`.
    The equipment screen shows clothing warmth, the temperature you need and mobility under the body, and hovering a piece shows its warmth now, mobility and condition.
    Wetness protection beyond `wet_keep` waits for rain (Weather).
    Mending worn clothes (Block, 2026-12-28, question 107801): first draft on main (pull request 1078, `Mending`, `GameAuthority.request_mend`). With a bone, antler or copper awl, sinew or cordage (or spun thread/twine) and a matching patch, worn or carried clothes regain 75% of lost condition and lose 5% of their best condition (`max_cond`, floor 25%, no save version bump). Fur garments and the bark rain cape lack dedicated scrap items, so they use a tanned fur piece or birch bark for now.
  - Female body (Block, Q62): the body picker under the model chooses a male or female body (`players[pid].body`, `GameAuthority.request_set_body`, `PlayerModel.build(worn, mat, body)`).
    The female body is about 1.65 m with narrower shoulders, wider hips, a chest, long hair and a fibre bra worn under everything as well as the loincloth.
    Preview: /mnt/project-files/previews/player_female_v1.png.
  - Character customization (asked for by Block, 2026-12-23): first draft on main (pull request 536), design in `docs/design/character-look.md`.
    Built: 6 skin tones, 6 hair colours, 8 hair styles, 7 beards (the long shaggy beard too, asked for by Block), 4 eye colours, 5 heights and 3 builds beside the body, shown to others in co-op and in your first-person hands.
    Chosen once per world on a character creator, then locked (decided by Block, questions 3200 b and 3201 b); the creator is laid out as labelled buttons and colour swatches in the leather style (asked for by Block).
    Since pull request 691 (Codex, Q3451), queued land advances behind the paused solo creator.
    Next step: classes on the creator, below.
  - Classes (asked for by Block, 2026-12-23): first draft on main (pull request 568), design in `docs/design/classes.md`; next step Block's look at it and questions 3211 to 3213.
    Ten classes chosen on the creator with the look and locked with it: Wanderer, Hunter, Forager, Toolmaker, Firekeeper, Herder and Potter (decided by Block, question 3210), and Smith, Miller and Carpenter, open from the start (decided by Block, question 3212).
    Each starts two kinds of work about a third of the way up, has one or two small strengths and one small weakness (10 to 15%), and its own rough tunic and face paint; nothing is locked and the hands start empty (decided by Block).
    A forager's poisonings are rarer, not milder (Block, question 3211); herders only make herd animals take fright later (Block, question 3213).
    Height and build change play a little (decided by Block, question 3203): reach, eye height, hunger and carrying, on main (pull request 568).
    Face shapes (chosen by Block, question 3202): four brows, noses and jaws on the creator, on the same branch.
  - Art: body and clothing surfaces come from `body.py`, the starting-clothes icons from `icons_clothes.py` (Python generators kept outside the repo, like the other art).
    New worn items need a `PlayerModel` builder for their slot (`MODELS`; the smoke test checks every back-wear item has one).
  - Belts (Block, Q41-42, first draft, `Belt`): a cord belt (2 loops, 1.5 kg) and a leather belt (3 loops, 2 kg) go in the belt wear slot; each loop holds one tool (`belt:N` inventory addresses, shown under the body on the Tab screen).
    X (quick-draw) swaps the held item with the next hung tool, or hangs what you hold when nothing is hung.
    Hung tools show on the player model at the hips, weigh as carried, drop on death (the belt stays on) and spill if the belt wears out.
    Belt pouches (Block, question 45; built on main): a bark pouch and a woven grass pouch (2 slots each, grass wears out soonest) come before the leather pouch (4 slots); a pouch hangs on a loop, its slots are the `pouch:N` addresses (every hung pouch's slots in loop order, `Belt.pouch_slots`), it holds only small items (unit weight up to `pouch.max_item_kg`, no containers), counts as carried for crafting and pick-up, wears while hung and spills when it breaks (`GearWear`), and is drawn at the hip.
    X never draws a pouch.
    Item-loss audit (asked for by Block, 2026-12-23): first draft on main (pull request 611); refuse moves between a worn belt and its own loops or pouch slots, reject malformed addresses and nonpositive counts other than the whole-stack sentinel, and preserve ordinary unequip and re-equip with the contents intact.
    Next: independent review and green CI, then check these moves in the Stone Age playtest.
    Slot counts and wear are first-draft tuning.
    Icons from `icons_pouches.py`.
    Icons from `icons_belts.py`.
  - Load bar (answered by Block, 2026-12-17, question 2: a bar with the number): the bar right of the hotbar fills toward the heaviest load and its label reads the exact weight against it, "Load 12.4 kg / 30 kg (light)", through `Units`.
    **First draft built** on `claude/answers-load-bar` (`HUD.load_text`).
  - HUD size (Block, Q43): the "HUD size" button steps through 75-150% (`UiScale`, saved in `user://settings.cfg` like units).
    It moved from the Esc menu into Esc → Options... → Accessibility with the options menu (2026-12-17).
  - Text size (asked for by Block, 2026-12-19: "a text size slider to go along with gui scale"): a Text size slider just below HUD size, 75-150%, which scales only the text, so words can grow without the panels taking more of the screen (`TextSize`).
    **First draft built** on `claude/project-thread-49w5td`.
    Decided by Kyle (2026-12-19): keep 75-150% (question 810), and the text inside fixed boxes follows HUD size only (811).
  - Wide and big screens (asked for by Block, 2026-12-19: "is there anything we can do to make the game display better on widescreen?"; Block plays on a 21:9 screen of 5160×2161): the interface grows with the screen's height above 1080 pixels (on by default, can be turned off), a HUD width option (Full screen, 21:9, 16:9) keeps the edge panels near the middle, the field of view row shows how wide the view is, and a first windowed start grows the window on a big screen.
    **First draft built** on `claude/project-thread-qtobof` (report `docs/report/2026-12-19-widescreen.md`).
    Open choices: questions 880 to 883.
    **Decided (Block, 2026-12-20, Q880):** the interface grows from a screen height of 1080 pixels (as built).
    **Decided (Block, 2026-12-20, Q881):** the HUD width defaults to full width, with 21:9 and 16:9 as choices (as built).
    **Decided (Block, 2026-12-20, Q882):** the first start stays windowed, grown on big screens (as built).
    **Decided (Block, 2026-12-20, Q883):** the field of view slider stays the vertical angle with the width shown beside it (as built).
  - Structure status and Surroundings (Block's shelter decisions, "Player feedback", recorded with question 51): the HUD shows the structure class where you stand under the air temperature, and the Tab screen has a Surroundings panel with weather, temperature, day and time, season, region and biome, the structure class and what the next tier (and a cellar or smokehouse) needs.
    First draft, display only: `Shelters.evaluate` is a quick scan for a roof (within 12 m) and walls on each side, so it can tell open air, covered and partial apart; Shelter and Solid shelter need M5's sealed-room evaluation, which should replace `Shelters.evaluate` and keep its result keys.
    Weather, the date, the season (month) and sunrise and sunset come from `Weather` and `Calendar` (seasons and weather, first draft); the region is named by latitude (`Surroundings.region_name`); the biome is read from the generator's masks (`WorldGenerator.biome_at`).
    The class doesn't change warmth yet.
  - Hotbar size (decided by Block, 2026-12-24: "give the player 8 hotbar slots"): the hotbar has 8 slots, chosen with keys 1-8 or the mouse wheel, up from 6; saves from before get the two new slots empty when they load (`Inventory.ensure_areas`, no save version bump).
    First draft on main (pull request 713).
  - The off-hand slot (`offhand:0`, added by the maps work) shows beside the back slot in the inventory panel; worn clothes never drop on death, but the off-hand item does.
  - **Inventory screen polish (Block, 2026-12-28: "I like the current style, it just needs polishing, the tech tree needs a lot more polishing then the inventory system, and the main HUD health bars etc... needs improvement").**
    The inventory screen keeps today's style: it now fits the window (nothing on it scrolls, see below), the item details stand the full height on the right, headings and the item's name use the heading font, and slots show their icon without a cut-off name (first draft on main, pull request 1129).
  - **Inventory layout (Block, 2026-12-28: "Can we make it so the hotbar is at the bottom of the menu, the inventory items directly above it, and the text at the top. The on screen text needs to be somewhat simplified and clearer to read and follow, possibly small pictures to make things like temperature, season, time etc... easy to tell at a glance as well as the exact data for when it's needed").**
    Built that way in pull request 1129, with the pictures shared with the HUD (`GlanceIcons`).
  - **Figure, slots and dropping (Block, 2026-12-28: "Move player model up, and make the inventory section the main focus on the center, the right side works as is. The drop items should be drag off inventory screen or a designated drop square that's easier than the thin bar, probably 1.5-2x the size of an inventory slot and labeled drop item.").**
    Built in pull request 1129: figure top left, bigger slots in the middle, a "Drop item" square, and dragging off the screen drops.
    Larger packs are planned for later in the game (Block, 2026-12-28: "This looks good, as long as it will still work with larger packs, as we intend more later game additions"), so the screen takes a pack of any size.
  - **No scrolling (Block, 2026-12-28: "inventory menu should never require scrolling").**
    A screen bigger than the window is drawn smaller until all of it shows, and long item details shrink inside their column (first draft on main, pull request 1333).
  - **Exact figures on the inventory screen (Block, 2026-12-28: "more precise data can be on an inventory screen", and "hunger should be percentage and not calories on the hud, calories and nutrition should be in a menu").**
    The inventory screen lists them (pull request 1129); the HUD's side of this is pull request 1130.
    The tech tree and the main HUD parts of that direction are being done separately.
- **Equipment depth (decided by Block, 2026-12-16, from his features document):** clothing and equipment change the survival meters in clear, readable ways, with the same quality and condition rules as tools.
  - The Tab equipment screen shows the player model with worn items (Block's document lists hat, shirt, jacket or cloak, belt, pants, gloves, shoes or boots and backpack; the decided nine slots also have face or scarf, question 56).
  - Material, condition and quality of clothing change warmth, wetness protection and mobility.
    Untreated fur loses more warmth when wet; treated materials shed water better (as in "Wet fur" under "Hide work").
  - The effects show in the survival meters and when inspecting the clothing.
  - The weight slowdown and the container system stay as they are; the new layer is how worn items change the meters.
    Clothing condition (wear) and mobility come now, with the equipment screen (Block, question 57).
- **Player model (first draft built, decided by Block that this thread builds it).** `PlayerModel.build(worn)` builds a realistic adult of about 1.75 m from joined primitives in real metres, textured with `surface.skin`, `surface.hair` and `surface.hide`, with joint pivots (neck, shoulders, elbows, hips, knees) for posing later.
  It wears rough fibre starting clothes (decided by Block: not craftable, and lower quality than anything a player can make; they become worn items with the wear slots) and draws worn baskets, the pack frame and the worn belt with its hung tools.
  The M4.1 fur clothing ships with its own models in `PlayerModel` (Block's rule).
  Front, three-quarter and back previews went to Block first.

## Craft key strip (first draft on branch `claude/project-thread-x5qw64`)

- **One strip for craft keys (look OK'd by Block, 2026-12-28: "that looks good"; mock-ups from vault task T-0251).**
  Every key that works a piece shows in a strip above the item boxes ([craft key strip](../design/craft-key-strip.md)).
- Decided by Block on cards, 2026-12-28: a see-through dark pill, not leather; keys that lock after the first knapping strike are hidden at once, with a gold flash on strike; the join cue moves into the strip; every craft's status box sits just above the strip; knapping's mirror key is hidden on a gamepad until the controller work reaches custom buttons.
- Next step: Block's look at pictures, then the merge.

## Jewellery (first draft on branch)

- A copper bead necklace fits the neck slot. Shell beads remain trade goods pending an answer to question 4958.
- Plan, following the recommendation of question 4958 (not yet confirmed by Kyle): one jewellery slot later for every ornament, shell and copper beads alike, drawn on the player with no stats, instead of a neck slot for shell beads alone.
