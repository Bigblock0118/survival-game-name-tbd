# Settlements and trade (current design)

Part of "Current design" in `CLAUDE.md`.
This is how the game works right now: an early draft that may change.
When a branch changes this system, it updates this file in the same pull request.
The plan, the decisions and what is left are in `docs/roadmap/settlements-and-trade.md`; open questions 3420 to 3424 are in `docs/questions/q3420-settlements-test.md`.

First built as a simple test version (Block, 2026-12-23: "a simple test version of settlements for the Stone Age into copper, add more and refine as the next ages come in"; he chose the slice on a card the same day).
Numbers are in `data/trade.json`, read and checked by `Settlements` (`Settlements.validate`, called by `GameData`).

## Band camps (`SettlementSites`, `scripts/world/settlement_sites.gd`)

- World generation finds at most `per_region` band camps in each 512 m region, each with its `chance`, as it makes the region (`SettlementSites.place_region`, from `WorldGenerator._finish_job` after the old camps and cave camps; their fire pits are the last generated entities of the region).
- A band camp uses an old camp's site rules (`Camps._site`: open, nearly flat grass or dirt, 8 to 60 m from water, clear of trees) and needs room for a whole lean-to on both sides of the fire (`Camps.lean_to_fits`), `spacing_m` from the old camps and old work sites of its own region (only its own region counts, so a region comes out the same whichever regions were made before it; band camps come after old work sites in each region).
- The start region's first band lies `first_m` (130 to 320 m) from `first_near` (the spawn search centre), so a new player can find it.
- Each camp is a cold fire pit with two whole camp lean-tos facing each other across it (`SettlementSites.lean_tos`): the old camps' lean-to with its leaf bed, stamped by `VoxelWorld._finish_fill` through `SettlementSites.stamp`, which shares `Camps.stamp_lean_to` and Camps' index of sites by chunk column (`Camps._sites_near` with the band metas).
- Sites are kept in the world's meta (`band_sites`, `band_lean_tos`), from the seed and the terrain, so co-op and saves agree. Each has an id `"rx,rz,i"`.
- `SettlementSites.work_spots` are the six spots round the fire where people stand and walk.

## Records (`Settlements`, `scripts/gameplay/settlements.gd`)

- `GameAuthority.settlements` is `{"bands": {sid: record}, "copper": bool}`, saved with the authority (`Settlements.to_save`, `from_save`) and sent to co-op clients as the shared state key `"settlements"` (`NetSync`, every second when it changes; `Settlements.mirror`).
- A record is made from the world seed and the site id the first time it is needed (`Settlements.record`, `make_record`): its people (3 to 5, the first an elder; each with a made-up name, a role, a body and a look for `PlayerLook`, and a fur for winter), the band's name ("Alan's band"), no goods, no goodwill.
- A record moves on only when looked at: when its people come out near a player, on E and on a trade (`Settlements.catch_up`).
  A new season since the last catch-up gives the band that season's goods (`season_goods`, from the seed, the site and the season number: each entry of `band.goods` with its chance and count range, some only in some seasons); what players brought it has been used or traded on by then (question 3421 asks about keeping some).
- Copper: once any player's journal holds a key starting with one of `band.copper_journal` (smelted or cast copper picked up, a copper thing made) or a player carries an item starting with one of `band.copper_carried`, `copper` is set for good and `band.copper_goods` join each season's goods (a stand-in for walking traders, question 3424).

## Worth, need and goodwill

- Each item the people have a use for is listed in `items` as `[kind, hours of work]`; anything else is no use to them and can't be traded to them.
  The kinds are food, salt, hides, stone, tools, pots, fuel, cloth and metal.
- A unit's worth is its hours times a quality factor (`quality_mult`, 0.6 at quality 0 to 1.4 at 100; things without quality count 1).
- What a band offers for a player's goods is worth times its need for that kind (`Settlements.need`): the kind's base want (`needs.kinds`) times the season's (`needs.seasons`: food and fuel most in winter, hides in autumn and winter), divided by 1 + what they already hold of that kind over `full_h` hours (half as much at 20 hours held).
- What they ask for their own goods is worth times `their_mult` (1.15).
- `Settlements.balance` gives how they see an offer: offer, ask, the credit from goodwill (a player's positive standing covers up to `credit_share`, half, of the ask; a debt counts against the offer), the ratio (offer plus credit over ask), whether they accept (offer plus credit at least the ask) and words for it (`balance_words`).
- Goodwill is hours of work per player per band (`goodwill` in the record, keyed by player id as a string), within `cap`: a trade adds offer less ask (a gift or a generous trade raises it, taking on credit lowers it), and every other player gets `share` (a quarter) of each change (Block, question 2266).
  `standing_words` turns it into how they greet you.

## Trade (`request_trade`)

- E on one of a band's people (`Settlements.interact`, the registry's `interact`) catches the band up, says who they are and how they feel about you, and returns `{"action": "open_trade", "id"}`; `Player` emits `trade_opened` (a co-op client opens it from the host's answer in `main._on_net_result`), and `main._open_trade` opens the `TradePanel`.
- `TradePanel` (`scripts/ui/trade_panel.gd`, made in `WorldStart.panels`) lists what the player carries that the band wants (hotbar, basket, pouches and off-hand: `Settlements.TRADE_AREAS`; not what they wear, the basket itself, the map slot or an open store), with "they need this" or "they have plenty", and the band's goods; +1 and All put things on the mat in the middle, - takes them off.
  The balance bar is half full at a fair trade, fuller as the player gives more, green when they accept and red when not, with the words under it; Trade is lit only when they accept.
  It refreshes twice a second and on inventory changes, and closes on E, Esc, or when the person goes or the player walks off.
- `GameAuthority.request_trade(pid, id, give, take)` (forwarded from co-op clients, `ReplicaAuthority.FORWARDED`) runs `Settlements.trade` on the host: the person must be there and within reach, every given slot must hold what is offered and be of use to them, every asked store entry must still hold it, the band must accept, and what comes back must fit once what goes is gone (tried on a copy of the inventory).
  Then the given things go into the band's stores (merged with the same kind), the asked ones into the inventory, and goodwill moves.

## People near players

- `GameAuthority.tick` calls `Settlements.step` (host only; `GameAuthority.people`, switched off in the smoke test's setup) every `people.check_s` (1 s).
- A band whose camp is within `spawn_m` (96 m) of a player, and whose camp column is filled, comes out: its record caught up, up to `max_near` (6) people in all made as entities of type `"person"` at the work spots, and a greeting the first time each player meets it (`met` in the record).
  When every player is beyond `despawn_m` (140 m) its people are removed. Only their record lasts.
- A person entity carries what draws it (name, role, body, look, worn clothes from `band.wear`: hide tunic, leggings and moccasins, a fur cloak and hat in autumn and winter) and its walk: `pos` (from), `to`, `t0` and `t1` (game hours), `rest_h`, `yaw` (the way it walks), `face` (toward the fire, once there) and `fire`.
  When a walk has ended `pos` becomes `to` (one change), and when it has rested (`people.rest_s` real seconds) it picks another work spot (at night, 21:00 to 6:00, only the two by the fire) and walks there at `walk_mps`: one change for the whole walk.
  `Settlements.pos_at(e, hours)` gives where it is on the way, so every machine eases it along from the clock without updates each frame.
- The reach and aiming box (`Settlements.aabb_of`) covers where it stands, or the whole walk while it walks.
- `PeopleViews` (`scripts/entities/people_views.gd`, a registered system view) builds the player body (`PlayerModel`) for each person near the camera and each frame sets its place from the clock, turns it, and poses it with `PlayerRig` (walking, standing, or sitting when resting by the fire).
- The target box (`PeopleHints`) shows the name and role, the band and how it feels about you, and E to trade.
- People can't be struck or hurt yet; fighting and raids are later steps (questions 2265, 2270 to 2275).

## Registry

`Settlements` is registered in `Systems._list()` with the type `"person"`: `aabb`, `interact`, `hint`, `mesh` (`PeopleViews.mesh_for`), `spot: false` (people take no spot from things set down), and the view `PeopleViews`.
