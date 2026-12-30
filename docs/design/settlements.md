# Settlements and trade (current design)

Part of "Current design" in `CLAUDE.md`.
This is how the game works right now: an early draft that may change.
When a branch changes this system, it updates this file in the same pull request.
The plan, the decisions and what is left are in `docs/roadmap/settlements-and-trade.md`; its questions 3420 to 3425 are in `docs/questions/q3420-settlements-test.md` (all answered by Block, 2026-12-23).

First built as a simple test version (Block, 2026-12-23: "a simple test version of settlements for the Stone Age into copper, add more and refine as the next ages come in"; he chose the slice on a card the same day).
What its people do beyond trade (lessons, what they lack, their fire and beds, visits) is in [camp people](camp-people.md).
Numbers are in `data/trade.json`, including `night.from` and `night.to` for band activity hours, read and checked by `Settlements` (`Settlements.validate`, called by `GameData`).

## Band camps (`SettlementSites`, `scripts/world/settlement_sites.gd`)

- World generation finds at most `per_region` band camps in each 512 m region, each with its `chance`, as it makes the region (`SettlementSites.place_region`, from `WorldGenerator._finish_job` after the old camps and cave camps; their fire pits are the last generated entities of the region).
- A band camp uses an old camp's site rules (`Camps._site`: open, nearly flat grass or dirt, 8 to 60 m from water, clear of trees) and needs room for a whole lean-to on both sides of the fire (`Camps.lean_to_fits`), `spacing_m` from the old camps and old work sites of its own region (only its own region counts, so a region comes out the same whichever regions were made before it; band camps come after old work sites in each region).
- The start region's first band lies `first_m` (120 to 230 m) from the start region's first old camp (`first_near`, the spawn search centre, in a world without one), so the old bark map found there marks it (Block, question 3420: `first_m` stays under half the smallest bark page, 256 m).
- Each camp is a fire pit marked with its band (`"band"`: the site id) with two whole camp lean-tos facing each other across it (`SettlementSites.lean_tos`): the old camps' lean-to with its leaf bed, stamped by `VoxelWorld._finish_fill` through `SettlementSites.stamp`, which shares `Camps.stamp_lean_to` and Camps' index of sites by chunk column (`Camps._sites_near` with the band metas).
- Sites are kept in the world's meta (`band_sites`, `band_lean_tos`), from the seed and the terrain, so co-op and saves agree. Each has an id `"rx,rz,i"`.
- `SettlementSites.work_spots` are the six spots round the fire where people stand and walk.

## Records (`Settlements`, `scripts/gameplay/settlements.gd`)

- `GameAuthority.settlements` is `{"bands": {sid: record}, "copper": bool}`, saved with the authority (`Settlements.to_save`, `from_save`) and sent to co-op clients as the shared state key `"settlements"` (`NetSync`, every second when it changes; `Settlements.mirror`).
- A record is made from the world seed and the site id the first time it is needed (`Settlements.record`, `make_record`): its people (3 to 5, the first an elder; each with a made-up name, a role, a body and a look for `PlayerLook` (`BandLooks.pick`), and a fur for winter), the band's name ("Alan's band"), no goods, no goodwill.
  Most men have facial hair (Block, 2026-12-28): `data/trade.json` `band.beards` holds how often each beard comes up (question 118001).
  People already met in a saved world keep the look they have.
- A record moves on only when looked at: when its people come out near a player, on E and on a trade (`Settlements.catch_up`).
  A new season since the last catch-up gives the band that season's goods (`season_goods`, from the seed, the site and the season number: each entry of `band.goods` with its chance and count range, some only in some seasons); of what players brought it, food and fuel (`camp.used_kinds`) have been used up and it keeps `camp.keep_share` (half, rounded up) of everything else beside the new goods (Block, question 3421; `Settlements.kept_at_turn`).
  The record's `brought` counts by item what players brought (`Settlements.trade` adds to it), so only players' goods are kept, never the band's own last-season goods; what is kept stays in `brought`, so it halves again at the next turn.
- Copper: bands have none of their own; it comes with the walking traders (Block, question 3424; see below).
  `Settlements.copper_known` turns true for good once any player's journal holds a key starting with one of `band.copper_journal` (smelted or cast copper picked up, a copper thing made) or a player carries an item starting with one of `band.copper_carried`, and the traders set out then.

## Worth, need and goodwill

- Each item the people have a use for is listed in `items` as `[kind, hours of work]`; anything else is no use to them and can't be traded to them.
  The kinds are food, salt, hides, stone, tools, pots, fuel, cloth, ornaments, metal and bronze.
- A thing's main material can change both (`materials`; `BronzeTrade.material`, `Settlements.kind_of_stack`): things cast in bronze share the copper ones' ids, count as the kind `bronze`, wanted a little more than copper, and are worth 1.6 times the same thing in copper.
- A unit's worth is its hours times a quality factor (`quality_mult`, 0.6 at quality 0 to 1.4 at 100; things without quality count 1).
- **Wear and freshness (`TradeWorth`, `scripts/gameplay/trade_worth.gd`; Block, 2026-12-28: "scale trader value by remaining tool durability and food freshness (and spoil band stores)"):** the worth is then multiplied by what is left of the thing (`data/trade.json` "condition", as built until a playtest).
  A tool goes from its full worth unworn to a share of it when it is about to break: half for copper and bronze, which can be cast again, 15% for the rest.
  Food goes from its full worth to 70% when it starts to spoil, and from there to nothing when it is rotten.
  Both sides of the mat use the same worth, so buying a worn tool back costs no more than it fetched, beyond `their_mult`.
  The trade window says "worn", "not fresh" or "spoiling, worth less" on a row that has lost more than a fifth.
- **Their food spoils:** `catch_up` ages the food in a band's stores, or a trader's pack, by the hours since it was last looked at (`TradeWorth.age`, `aged_h` on the record), at the air of their camp and `keep_mult` (0.7) of the usual rate; rotten food is thrown out.
  It starts afresh when a season's goods come in, and moves on at most once a game hour, so clients aren't sent the stores more often.
- A band's want for a kind (`Settlements.need`) is the kind's base want (`needs.kinds`) times the season's (`needs.seasons`: food and fuel most in winter, hides in autumn and winter), divided by 1 + what they already hold of that kind over `full_h` hours (half as much at 20 hours held).
- A trade is priced over the change it makes to what the band holds (`Settlements.prices`, since the goodwill loop fix, pull request 800): what they hand over comes out of their stores first, then what they're given goes in, and each kind is priced at their want averaged over that change (`mean_need`, the exact average of the want curve between the two amounts held).
  What they offer for a player's goods is worth times that mean want; what they ask for their own is worth times `their_mult` (1.15) times the mean want, and never less than worth times `their_mult`, so they charge more for what they are short of.
  So a band never gives more for a thing than it would ask for it back, a sale fetches the same whole or split, and no round of trades that leaves its stores as they were raises goodwill.
  Before the fix, giving one salt and taking the band's salt back in the same trade was fair while the band was short of salt, and added about a quarter hour of goodwill each time (14 hours in 60 swaps); swapping salt for thread and back did the same (found by the first-band walk, vault task T-0105).
  How a band prices what it is short of is question 5040, answered by Block (2026-12-24): keep it as built.
- `Settlements.balance` gives how they see an offer: offer, ask, the credit from goodwill (a player's positive standing covers up to `credit_share`, half, of the ask; a debt counts against the offer), the ratio (offer plus credit over ask), whether they accept (offer plus credit at least the ask) and words for it (`balance_words`).
- Goodwill is hours of work per player per band (`goodwill` in the record, keyed by player id as a string), within `cap`: a trade adds offer less ask (a gift or a generous trade raises it, taking on credit lowers it), and every other player gets `share` (a quarter) of each change (Block, question 2266).
  `standing_words` turns it into how they greet you.

## Trade (`request_trade`)

- E on one of a band's people (`Settlements.interact`, the registry's `interact`) catches the band up, says who they are and how they feel about you, and returns `{"action": "open_trade", "id"}`; `Player` emits `trade_opened` (a co-op client opens it from the host's answer in `main._on_net_result`), and `main._open_trade` opens the `TradePanel`.
- `TradePanel` (`scripts/ui/trade_panel.gd`, made in `WorldStart.panels`) lists what the player carries that the band wants (hotbar, basket, pouches and off-hand: `Settlements.TRADE_AREAS`; not what they wear, the basket itself, the map slot or an open store), with "they need this" or "they have plenty", and the band's goods; +1 and All put things on the mat in the middle, - takes them off.
  The balance bar is half full at a fair trade, fuller as the player gives more, green when they accept and red when not, with the words under it; Trade is lit only when they accept.
  It refreshes twice a second and on inventory changes, and closes on E, Esc, or when the person goes or the player walks off.
  It opens the size of what it holds, in the middle of the window (`TradePanel._fit`, again once laid out); its wrapping hint line is given the box's width up front, since a wrapping label measured before its first layout is one word a line and opened the window thousands of pixels tall with every row off screen (Kyle, 2026-12-23: "trade window is empty").
- `GameAuthority.request_trade(pid, id, give, take)` (forwarded from co-op clients, `ReplicaAuthority.FORWARDED`) runs `Settlements.trade` on the host: the person must be there and within reach, every given slot must hold what is offered and be of use to them, every asked store entry must still hold it, the band must accept, and what comes back must fit once what goes is gone (tried on a copy of the inventory).
  Then the asked ones come out of the band's stores and into the inventory, in the order the trial tried them, and only after that do the given things go into the stores (merged with the same kind, so a gift can't change the quality of what was agreed), and goodwill moves.
  Since pull request 655 (Codex), every selected row carries the shared storage snapshot key (`Storage.selection_key`) alongside its address or index and count, captured from what the player saw.
  If a selected row changes, the window clears the whole offer with a reason, and the host refuses stale or unguarded requests after catching the band up but before changing the inventory, traded goods or goodwill.
  Normal curing and within-stage spoilage progress use the existing storage snapshot convention; item, quantity, materials, quality and wear changes invalidate the offer.
  The requested goods are removed before merging what the player gives into the band stores, and the agreed pieces enter the inventory in the order checked by the room trial, so a same-kind gift cannot alter the quoted goods.
  Buttons in rebuilt rows are detached and queued for freeing so a click never frees its emitting button.
  The guarded trade row format requires co-op protocol 6 (matching builds), not a save version change.

## People near players

- `GameAuthority.tick` calls `Settlements.step` (host only; `GameAuthority.people`, switched off in the smoke test's setup) every `people.check_s` (1 s).
- A band whose camp is within `spawn_m` (96 m) of a player, and whose camp column is filled, comes out: its record caught up, up to `max_near` (6) people in all made as entities of type `"person"` at the work spots, and a greeting the first time each player meets it (`met` in the record).
  When every player is beyond `despawn_m` (140 m) its people are removed. Only their record lasts.
- A person entity carries what draws it (name, role, body, look, worn clothes from `band.wear`: hide tunic, leggings and moccasins, a fur cloak and hat in autumn and winter) and its walk: `pos` (from), `to`, `t0` and `t1` (game hours), `rest_h`, `yaw` (the way it walks), `face` (toward the fire, once there) and `fire`.
  When a walk has ended `pos` becomes `to` (one change), and when it has rested (`people.rest_s` real seconds) it picks another work spot (at night, 21:00 to 6:00, only the two by the fire) and walks there at `walk_mps`: one change for the whole walk.
  `Settlements.pos_at(e, hours)` gives where it is on the way, so every machine eases it along from the clock without updates each frame.
- The reach and aiming box (`Settlements.aabb_of`) covers where it stands, or the whole walk while it walks.
- `PeopleViews` (`scripts/entities/people_views.gd`, a registered system view) builds the player body (`PlayerModel`) for each person near the camera and each frame sets its place from the clock, turns it, and poses it with `PlayerRig` (walking, standing, or sitting when resting by the fire).
- `PeopleLife` (`scripts/entities/people_life.gd`; asked for by Block, 2026-12-28) gives them small signs of life, all view only (nothing saved or sent); numbers in `data/motions.json` "camp_life".
  Each person's breath starts at its own point (from their entity id), and they blink every 3 to 6 s (`PlayerFace.set_blink` shuts the painted eyes).
  Their head turns to any player's eyes within 5 m (this screen's camera and the other players' bodies), and else glances at the fire, a neighbour or ahead.
  By role they carry a spear or leister (hunter, fisher) or a basket (gatherer), and within 2.2 m of the fire may sit with it laid by, stir a pot or tend the fire with a stick; the pick changes with each walk (`t0`), so every screen shows the same.
  Someone turned from the fire (an angry band) does no fire work, and the smith and the walking trader are left as they were.
  The props are drawn only and can't be taken.
  A faint round shadow (one shared mesh and material) lies under each pair of feet.
- The target box (`PeopleHints`) shows the name and role, the band and how it feels about you, and E to trade.
- People can't be struck or hurt yet; fighting and raids are later steps (questions 2265, 2270 to 2275).

## The camp: its fire, smoke, theft and mending (Block, 2026-12-23)

- **Fire (question 3423):** while a band's people are out (`Settlements.step`, after they walk) the band keeps its fire pit burning (`Settlements.keep_fire`): lit to `fuel` with `camp.keep_h` (3) game hours of `camp.wood` (seasoned birch), topped up to that whenever under `camp.top_up_h`, so it never burns low and uses no one's fuel.
  Rain or water put it out like any fire; the band lights it again at most every `camp.relight_h` (`band_lit_h` on the fire).
  When its people go in it goes cold (`Settlements.put_out`): `out`, no wood, no heat, as world generation left it, so it is idle again (`Fires.IDLE_KEYS` know `band` and `band_lit_h`).
  It is the fire's own entity, so its light, warmth, smoke and sparks are the ordinary fire's, and a player may cook on it.
- **Smoke from far off (question 3420):** `BandSmoke` (`scripts/world/band_smoke.gd`, made in `WorldStart.surroundings`, drawn on every machine from the world's band sites) puts a tall, slow column of grey puffs over each band camp within `smoke.show_m` (640 m) of the player, the nearest `smoke.max_shown` (4), rising about `smoke.height_m` (32 m) and leaning downwind (`Wind.at`).
  Within `smoke.hide_near_m` (70 m) the column stops puffing and the camp's own fire draws its smoke (its people are out within 96 m).
  A band lives there the whole time, so the column shows whether or not its people are drawn near a player.
  One shared puff mesh and material for all columns (the fire smoke's puff sheet).
  The material keeps the particles' scale (`billboard_keep_scale`), because the engine hides a dead puff by scaling it to nothing; without it the dead puffs of a stopped column hung over the camp's fire as one big ball (Kyle, 2026-12-28).
  The smoke is unshaded, so it is dimmed with the sky (`BandSmoke.tint`, from `FallMist.daylight`) and doesn't glow at night.
- **The old bark map (question 3420):** when the old bark map found at an old camp is first carried (`Maps.fill_found`), the nearest band camp's fire is marked on its page as a fire sign named `sites.map_sign` ("Band camp"), when it lies on the page.
- **Theft (question 3422):** taking down a piece of a band's lean-tos (`GameAuthority.request_swing` → `Shapes.take_down`, then `Settlements.took_piece`) is theft when the block is one of the band's (`SettlementSites.piece_blocks`: its lean-tos' pieces and beds): the player's goodwill with that band falls by the piece's worth (its `items` hours, at least `camp.theft_min_h`), shared with other players as any change is, and they are told.
- **Anger (pull request 1035, Block, 2026-12-28: "taken down traders shacks should make them angry"; `TraderAnger`):** a theft also makes the band angry with that player for `camp.anger.hours` (48 game hours, as built until a playtest; question 103501), kept as `anger` (player id → hour it passes) on the record.
  Every other lean-to piece that is gone and not yet held against anyone is charged too (`charged` in the record, cleared per piece when the band mends it), including pieces that fall a moment later because a post or beam was taken down (`thief`, `camp.anger.settle_h`).
  While angry, E on one of their people and a trade both refuse with a line, the trade window's standing line and the crosshair show "They are furious", and people who are standing turn to face the player (within `people.spawn_m`) instead of walking their rounds.
  Only the thief is angered; other players get the usual quarter share of the standing loss.
  Putting the pieces back calms them at once (question 103502, Block, 2026-12-28): each second the band looks over its lean-tos (`TraderAnger.tick`), a piece that stands again can be held against someone again, and when every piece stands the anger ends.
  While angry the band does not mend its camp itself, so it is the player's to put right.
- **Mending (question 3422):** when a band's people come out, before they appear, the band puts back every missing piece of its lean-tos where nothing else stands, and the leaf beds, in columns already made (`Settlements.mend`), at most `camp.mend_per_season` times a season (`mend_season`, `mends` in the record), so a camp can't be stripped for thatch and posts again and again (Block, question 3425).
  Mended pieces are player-edit blocks (kept in saves), not generator output.

## The autumn gathering (`AutumnGathering`, `scripts/gameplay/autumn_gathering.gd`)

People from several camps meet once a year in mid autumn at one place, with their own record and the trade window: see [the first winter design](first-winter.md).

## Walking traders (`Traders`, `scripts/gameplay/traders.gd`)

- Asked for by Block (2026-12-28: "traders bring copper and salt"); the plan is `docs/roadmap/traders-and-smiths.md`, the numbers are `data/trade.json` "traders" (question 107004, as built until a playtest).
- One trader walks a round of `block_regions` by `block_regions` neighbouring regions and stops `stay_days` at each region's band camp, there from `arrive_h` to `leave_h` hours into the stop.
  Where a trader is follows from the world seed and the clock alone (`Traders.stop`), so nothing ticks far from players and every machine agrees; a region with no band camp, or one whose band has moved away (`SettlementGrowth`), is an empty stop.
- A trader is an entity of type `trader` with a person's fields, drawn by `PeopleViews`, made only when a player is near the camp: walking in from up to `from_m` away when the stop has just begun, already in camp when it began a while ago, and walking out when it ends (`leaving`: no trade then).
  A walk is one straight line, so it goes only as far as nearly level dry ground reaches (`Traders._edge`).
- The pack and each player's standing are a record like a band's in `a.settlements["traders"]`, saved and sent to clients with the bands'; the trade window, prices and goodwill are the bands' own (`Settlements.trades`, `record_of_person`).
  A new round brings a fresh pack; what players traded in has been traded on.
- A band's people say when the trader comes by or leaves, on E (`Settlements.says`, the one place where a person tells a player news).
- Tests: `tests/smoke_traders.gd`.

## Bronze and villages (`BronzeTrade`, `scripts/gameplay/bronze_trade.gd`)

- Bronze is the trade good that makes villages grow (Block, 2026-12-28; it lets a fed camp become a village, question 107504, answered by Block; numbers are question 107505, as built until a playtest; `data/trade.json` "materials" and "growth" "bronze").
- Each trade, and each payment to its smith, adds the bronze a band gained, in hours of work, to `bronze_h` on its record, and takes off what was bought back from it (`BronzeTrade.record`).
- Food takes a band to `growth.max_people` (8) and no further.
  A band that size, fed through the winter, grows by one more for each `person_h` (30) hours of bronze it holds, which that uses up, to `max_people` (14); bronze alone, in a hungry winter, does nothing.
- Past 8 people it is a village (`is_village`): the first visit after says so, and it raises up to 4 extra shelters instead of 2.
- When food alone won't make them more, its people say on E that bronze would bring others, or, with enough in hand, that there will be more of them in spring (`BronzeTrade.wish`, from `Settlements.says`).
- Only bands count it: what a walking trader takes in is traded on.
- Tests: `tests/smoke_bronze_trade.gd`.

## The copper smith (`Smithies`, `scripts/gameplay/smithies.gd`; `SmithySites`, `scripts/world/smithy_sites.gd`)

- Asked for by Block (2026-12-28: "a smith casts and mends your tools"; questions 107001 to 107003); the plan is `docs/roadmap/traders-and-smiths.md`, the numbers are `data/trade.json` "smith" (question 107005, as built until a playtest).
- A band has a smith when one of its people has the role `smith`.
  The first one is chosen once copper is known (`settle_first`): the nearest known camp `from_m` away from the player who had the copper, asked again as more land is made while none is that far.
  Later ones come with settlement growth, whose specialists include a smith.
  Other camps' people say where the first smith works (`Smithies.news`, through `Settlements.says`).
- The smith joins and the smithy goes up between two visits, just before the people come out (`ready_camp`): a thatched shed of the lean-tos' own pieces, open at the front, its thatch coming down over the posts with no gap under the eaves, with a furnace and bellows before it, a stone anvil and a basket of charcoal.
  `SmithySites.find_place` picks the flattest ground to one side of the fire and takes none with more than a block of slope, water, trees, or anything a player built or set down; with no room the smith works by the fire and looks again next visit.
  The record keeps only where it stands (`rec["smithy"]`: `o`, `r`, `f`); its pieces, spots and things follow from that.
- Taking a piece of the shed down is theft like a lean-to's, and the band puts missing pieces back at most once a season.
  The furnace, bellows, anvil and basket carry `smithy` (the band's id) and can't be used, lifted or taken while the smith is there (`hands_off`); once the smith has moved on they are anyone's.
- An order (`request_smith_order`, forwarded from co-op clients): a new copper tool for the metal it takes, or a worn or poor copper tool mended, paid for in goods on the trade window's balance bar (`Settlements.balance` with `work_h`), where goodwill counts as in any trade.
  Copper, tool and goods are taken together or not at all, and an ingot offered as payment can't also be the metal.
- A cast piece is new and of the smith's own `quality`; mending brings the wear back to new and lifts every part poorer than that to it, never lowering a better one (`mended_piece`).
  The smith anneals the piece too: its hammer blows are forgotten and brittle copper comes back sound (2026-12-28).
  Copper and arsenical copper (question 107904), never mixed; bronze and iron are left alone.
  Arsenical tools are offered only to a player carrying arsenical ingots or bars, and the order's `key` names the metal.
  The piece keeps the weighted share of arsenic of what was handed over, and its metal part is the smith's `quality` times `Arsenic.quality_mult` of that share, so badly mixed metal casts worse.
- One order at a time for each player, kept on the band's record (`rec["orders"][pid]`) with the finished stack and the hour it is ready; E on the smith hands it over.
  If the smith or the whole band is gone when the player comes back (`SettlementGrowth`), the finished piece lies where the anvil stood and the shed stands empty (`leave_behind`, `rec["old_smithy"]`); it doesn't keep a new band from moving in.
- Tests: `tests/smoke_smith.gd`.

## Registry

`Settlements` is registered in `Systems._list()` with the type `"person"`: `aabb`, `interact`, `hint`, `mesh` (`PeopleViews.mesh_for`), `spot: false` (people take no spot from things set down), and the view `PeopleViews`.

## Fighting and raids

- Since the bandits pack (first draft on main, pull request 1034; Block's answers to questions 2265 and 2270 to 2275), a band's people can be struck, fight back and flee, a person killed stays dead (`dead` in the record), and a band raids a player's stores after a warning: `docs/design/fighting-and-bandits.md`.
- A person in a fight (`fight` set) is moved by `Fighters`, not `_walk_on`, and won't trade; raiders (`raid` set) are left out of the camp's own people in `Settlements.step` and `_come_out`.

## Growth, shrinking and abandonment (`SettlementGrowth`, `scripts/gameplay/settlement_growth.gd`)

- Event-driven between visits (Block, question 2269 (a)): nothing ticks for distant camps. Numbers in `data/trade.json` "growth" (as built until a playtest, Block's rule, 2026-12-24).
- Supply: `Settlements.trade` records the worth in hours of `supply_kinds` (food, fuel) given by players into `rec["supplied_h"]`.
- When `Settlements.catch_up` advances across one or more winter turns (`sn % 4 == 0`), each completed winter consumes `supplied_h` (subsequent skipped winters see 0):
  - At or above `supply_goal_h`: resets `short_winters`, increments `good_winters`; every `grow_winters`, adds a new person (up to `max_people`, drawn count still capped at `people.max_near = 6`), unlocking specialists (`potter`, `weaver`, and `smith` once copper is known) who add `specialist_goods` each season, and queuing an extra lean-to shelter every `people_per_shelter` added people (up to `max_extra_shelters`).
  - Below `supply_goal_h`: resets `good_winters`, increments `short_winters`; at `shrink_winters` removes a non-elder person, and at `abandon_winters` (or below `min_people`) marks the band `abandoned` and empties its people and stores.
- Camp changes stamped on approach (`SettlementGrowth.apply_camp_changes`, host only): queues extra lean-tos around the fire (`extra_shelters`, stored as JSON-safe dicts so saves and co-op agree; covered by `Settlements.mend` and `took_piece`), or decays an abandoned camp's roofs, walls and beds leaving cold ashes and bare posts (`BandSmoke` stops puffing for abandoned bands).
- Resettling (Block, question 102602 (b)): an abandoned camp counts `empty_winters` across winter turns; once it reaches `resettle_winters` and no player has structures, lit fires, paint, storage or tilled ground within `resettle_clear_m`, a fresh small band (`resettle_people`, bumped `band_gen`, cleared goodwill/met/brought/raids) moves in, restores the base lean-tos and beds, relights the fire (`Settlements.keep_fire`), and brings smoke back (`BandSmoke`).
- Raids hook: `SettlementGrowth.mark_raided(a, sid, severity)` (host only) halves stores, removes people, and abandons the camp if below `min_people`; nothing calls it yet: the raids built so far are a band's raids on a player's stores (`BandRaids`, under "Fighting and raids"), not raids on a band.
- A person a player killed stays in `people` marked `dead`, so they still count in the band's size for growth and shrinking (question 103409, open).
- Where an extra lean-to goes (`SettlementGrowth.shelter_spots`, clear of the smithy): one on each side of the fire, facing it like the two that were there, then behind those, facing the open ground, then further out all round, facing in; only on bare, dry, level grass or dirt with no tree or player's thing on it.
  Before pull request 1075 the first two stood with their backs a block from the fire, over the people's work spots.
  Camps already grown keep the shelters they have.
- Tests: `tests/smoke_settlement_growth.gd` (step `smoke_settlement_growth`).
