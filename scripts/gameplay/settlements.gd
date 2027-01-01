class_name Settlements
extends RefCounted
## Settlements and trade, first test version (Block, 2026-12-23: "a simple
## test version of settlements for the Stone Age into copper, add more and
## refine as the next ages come in"; design in docs/design/settlements.md and
## docs/roadmap/settlements-and-trade.md).
##
## Stone Age bands camp where world generation put them (SettlementSites).
## Each band is a small record on the host (`a.settlements["bands"][sid]`):
## its people (name, role, look), the goods it holds to trade, and each
## player's standing (goodwill). The record moves on only when it is looked
## at: when a player comes near or trades, it catches up to the season, and a
## new season brings new goods (`catch_up`). Nothing ticks while everyone is
## far away.
##
## People are drawn only near players, like animals: entities of type
## "person" made when a player comes within spawn_m of their camp and taken
## away when everyone is beyond despawn_m. They walk between work spots round
## the fire; each walk is one entity change (from, to, start and end hour),
## and every machine works out where they are on the way from the clock, so
## co-op sends little.
##
## Trade (Block, questions 2263 and 2267): E on any of a band's people opens
## the trade window (TradePanel) with both sides and a balance bar; the host
## runs the trade (`trade`, GameAuthority.request_trade). Things are worth
## hours of work times quality, and what a band offers for a thing is its
## worth times how much they need that kind now (by season and what they
## hold); their own goods cost their worth a little marked up. Giving more
## than you take builds goodwill, which can stand in for part of a later
## trade; taking more on credit uses it up. Other players get a share of each
## change (question 2266). Copper comes with the walking traders (Traders,
## question 3424). Numbers in data/trade.json.

const TYPE := "person"
const FILE := "res://data/trade.json"
const META := "settlements_trade_data"
const SALT := 9242
const FT_STEP := "tick: people: camps near players"
## Inventory areas a player can trade from (not what they wear, the basket on
## their back itself, the map slot or an open store).
const TRADE_AREAS := ["hotbar", "pack", "pouch", "offhand"]


# --- data ----------------------------------------------------------------------

## data/trade.json (sites, band, item worths, needs, goodwill, people).
static func data() -> Dictionary:
	if not Engine.has_meta(META):
		var f := FileAccess.get_file_as_string(FILE)
		var parsed = JSON.parse_string(f) if f != "" else null
		Engine.set_meta(META, parsed if parsed is Dictionary else {})
	return Engine.get_meta(META)


static func cfg(section: String) -> Dictionary:
	return data().get(section, {})


## Hours of day the people keep to the fire (night): "night" in data/trade.json.
static func night_from() -> float:
	return float(cfg("night").get("from", 21.0))


static func night_to() -> float:
	return float(cfg("night").get("to", 6.0))


## Checked at startup by GameData: every item named exists, every kind is known.
static func validate(errors: Array[String]) -> void:
	if Engine.has_meta(META):
		Engine.remove_meta(META)
	var d := data()
	if d.is_empty():
		errors.append("trade.json is missing or not an object")
		return
	var night: Dictionary = d.get("night", {})
	if float(night.get("from", -1.0)) < 0.0 or float(night.get("from", 25.0)) >= 24.0:
		errors.append("trade.json night.from must be between 0 and 24")
	if float(night.get("to", -1.0)) < 0.0 or float(night.get("to", 25.0)) >= 24.0:
		errors.append("trade.json night.to must be between 0 and 24")
	var kinds: Dictionary = cfg("needs").get("kinds", {})
	for id in cfg("items"):
		var en: Array = cfg("items")[id]
		if GameData.item(str(id)).is_empty():
			errors.append("trade.json items: unknown item '%s'" % id)
		if en.size() != 2 or not kinds.has(str(en[0])) or float(en[1]) <= 0.0:
			errors.append("trade.json items: '%s' needs [kind from needs.kinds, hours above 0]" % id)
	BandLooks.validate(errors)
	var band := cfg("band")
	for list_key in ["goods"]:
		for g in band.get(list_key, []):
			var gid := str((g as Dictionary).get("item", ""))
			if GameData.item(gid).is_empty():
				errors.append("trade.json band %s: unknown item '%s'" % [list_key, gid])
			elif not cfg("items").has(gid):
				errors.append("trade.json band %s: '%s' has no worth in items" % [list_key, gid])
			if ((g as Dictionary).get("count", []) as Array).size() != 2:
				errors.append("trade.json band %s: '%s' count needs [lo, hi]" % [list_key, gid])
	if (band.get("people", []) as Array).size() != 2 or (band.get("roles", []) as Array).is_empty():
		errors.append("trade.json band: people needs [lo, hi] and roles at least one")
	if (cfg("people").get("rest_s", []) as Array).size() != 2:
		errors.append("trade.json people: rest_s needs [lo, hi]")
	TradeWorth.validate(errors)
	Traders.validate(errors)
	BronzeTrade.validate(errors)
	Smithies.validate(errors)
	AutumnGathering.validate(errors)
	Villages.validate(errors)
	CampLife.validate(errors)
	var sg: Dictionary = cfg("growth").get("specialist_goods", {})
	for role in sg:
		for g in sg[role]:
			var gid := str((g as Dictionary).get("item", ""))
			if GameData.item(gid).is_empty():
				errors.append("trade.json growth specialist_goods %s: unknown item '%s'" % [role, gid])
			elif not cfg("items").has(gid):
				errors.append("trade.json growth specialist_goods %s: '%s' has no worth in items" % [role, gid])
			if ((g as Dictionary).get("count", []) as Array).size() != 2:
				errors.append("trade.json growth specialist_goods %s: '%s' count needs [lo, hi]" % [role, gid])


# --- worth ---------------------------------------------------------------------

## [kind, hours] of an item to the people, [] when it is no use to them.
static func entry(item_id: String) -> Array:
	return cfg("items").get(item_id, [])


static func kind_of(item_id: String) -> String:
	var en := entry(item_id)
	return str(en[0]) if en.size() == 2 else ""


## A stack's kind: its item's, or its material's where that has one of its
## own (bronze; BronzeTrade).
static func kind_of_stack(st: Dictionary) -> String:
	var k := kind_of(str(st.get("item", "")))
	return str(BronzeTrade.material(st).get("kind", k)) if k != "" else ""


## One unit's worth in hours of work: its quality, wear and freshness
## included (TradeWorth; 0 when no use).
static func unit_worth(st: Dictionary) -> float:
	var en := entry(str(st.get("item", "")))
	if en.size() != 2:
		return 0.0
	var w := float(en[1]) * float(BronzeTrade.material(st).get("mult", 1.0))
	var q := float(st.get("q", -1.0))
	if q >= 0.0:
		var qm: Array = data().get("quality_mult", [1.0, 1.0])
		w *= lerpf(float(qm[0]), float(qm[1]), clampf(q / 100.0, 0.0, 1.0))
	return w * TradeWorth.mult(st)


## How much band `rec` wants a kind now: its base want, times the season's,
## less as it already holds more of it (half at full_h hours held).
static func need(rec: Dictionary, kind: String, hours: float) -> float:
	return base_need(kind, hours) / (1.0 + held_h(rec, kind) / full_h())


## How much a band wants a kind now with none of it held: the kind's base
## want times the season's.
static func base_need(kind: String, hours: float) -> float:
	var nd := cfg("needs")
	var base := float((nd.get("kinds", {}) as Dictionary).get(kind, 0.0))
	var sea: Dictionary = (nd.get("seasons", {}) as Dictionary).get(Calendar.season(hours), {})
	return base * float(sea.get(kind, 1.0))


## Hours of work of a kind band `rec` holds.
static func held_h(rec: Dictionary, kind: String) -> float:
	var held := 0.0
	for st in rec.get("stores", []):
		if kind_of_stack(st) == kind:
			held += unit_worth(st) * int(st["count"])
	return held


## The hours held at which a band wants a kind half as much.
static func full_h() -> float:
	return maxf(1.0, float(cfg("needs").get("full_h", 20.0)))


## A band's mean want for a kind while what it holds of it moves between h0
## and h1 hours (either way): `need` averaged over the change. Pricing a
## trade over the change makes its price the same however it is split, and
## a round of trades that leaves the stores where they were can never gain
## goodwill (the goodwill loop found by the first-band walk, vault T-0105).
static func mean_need(base: float, h0: float, h1: float) -> float:
	var full := full_h()
	var lo := maxf(0.0, minf(h0, h1))
	var hi := maxf(0.0, maxf(h0, h1))
	if hi - lo < 0.0001:
		return base / (1.0 + lo / full)
	return base * full * log((full + hi) / (full + lo)) / (hi - lo)


## Hours of work by kind in `stacks` (kinds the people have no use for left out).
static func _hours_by_kind(stacks: Array) -> Dictionary:
	var out := {}
	for st in stacks:
		var k := kind_of_stack(st)
		if k != "":
			out[k] = float(out.get(k, 0.0)) + unit_worth(st) * int(st["count"])
	return out


## What band `rec` offers for `give` and asks for `take` in one trade:
## {"offer", "ask"}. As Settlements.trade does it, what they hand over comes
## out of their stores first and what they're given goes in after. Each kind
## is priced over that change in what they hold (`mean_need`): what they're
## given at their mean want, their own goods at their_mult times their mean
## want, and never under their_mult times its worth. So they never give more
## for a thing than they would ask for it back, and no round of trades that
## leaves their stores as they were can raise anyone's goodwill.
static func prices(rec: Dictionary, give: Array, take: Array, hours: float) -> Dictionary:
	var m := float(rec.get("their_mult", cfg("needs").get("their_mult", 1.0)))   # the gathering asks less
	var given := _hours_by_kind(give)
	var taken := _hours_by_kind(take)
	var offer := 0.0
	var ask := 0.0
	for k in taken:
		var h := held_h(rec, str(k))
		var t := float(taken[k])
		ask += m * t * maxf(1.0, mean_need(base_need(str(k), hours), h - t, h))
	for k in given:
		var h := held_h(rec, str(k)) - float(taken.get(k, 0.0))
		var g := float(given[k])
		offer += g * mean_need(base_need(str(k), hours), h, h + g)
	return {"offer": offer, "ask": ask}


## What `stacks` (with their counts) are worth to band `rec` offered by a
## player at today's want, one unit as good as the next (trades are priced by
## `prices`).
static func offer_value(rec: Dictionary, stacks: Array, hours: float) -> float:
	var v := 0.0
	for st in stacks:
		v += unit_worth(st) * int(st["count"]) * need(rec, kind_of_stack(st), hours)
	return v


## The least the band asks for `stacks` of its own goods: their worth times
## their_mult (`prices` asks more for what they are short of).
static func ask_value(stacks: Array) -> float:
	var v := 0.0
	var m := float(cfg("needs").get("their_mult", 1.0))
	for st in stacks:
		v += unit_worth(st) * int(st["count"]) * m
	return v


## Player pid's standing with band `rec` (hours of work they owe the player).
static func goodwill(rec: Dictionary, pid: int) -> float:
	return float((rec.get("goodwill", {}) as Dictionary).get(str(pid), 0.0))


## How the band sees a proposed trade: {"offer", "ask", "credit", "ratio",
## "ok", "words"}, offer and ask from `prices`. ratio 1 is fair; goodwill stands in for up to
## credit_share of the ask (and a debt counts against the offer).
## `work_h` is work asked for besides goods (a smith's order, Smithies).
static func balance(rec: Dictionary, pid: int, give: Array, take: Array, hours: float, work_h := 0.0) -> Dictionary:
	var pr := prices(rec, give, take, hours)
	var offer := float(pr["offer"])
	var ask := float(pr["ask"]) + work_h
	var gw := cfg("goodwill")
	var g := goodwill(rec, pid)
	var credit := minf(g, ask * float(gw.get("credit_share", 0.5))) if g > 0.0 else g
	var ratio := (offer + credit) / ask if ask > 0.0001 else (2.0 if offer > 0.0 else 1.0)
	var ok := (not give.is_empty() or not take.is_empty() or work_h > 0.0) and offer + credit >= ask - 0.0001
	return {"offer": offer, "ask": ask, "credit": credit, "ratio": maxf(0.0, ratio), "ok": ok, "words": words_for(ratio)}


static func words_for(ratio: float) -> String:
	for w in data().get("balance_words", []):
		if ratio >= float(w["at"]):
			return str(w["text"])
	return ""


## How band `rec` feels about player pid, in words.
static func standing_words(rec: Dictionary, pid: int) -> String:
	if TraderAnger.is_angry(rec, pid):
		return TraderAnger.words()   # they saw their camp taken apart (Block, 2026-12-28)
	var g := goodwill(rec, pid)
	for w in cfg("goodwill").get("words", []):
		if g >= float(w["at"]):
			return str(w["text"])
	return ""


# --- records -------------------------------------------------------------------

## The bands' records on the host (and mirrored on co-op clients).
static func bands(a: GameAuthority) -> Dictionary:
	if not a.settlements.has("bands"):
		a.settlements["bands"] = {}
	return a.settlements["bands"]


## Band `sid`'s record, made from the seed the first time (host), or {}.
static func record(a: GameAuthority, sid: String) -> Dictionary:
	var b := bands(a)
	if b.has(sid):
		return b[sid]
	var s := SettlementSites.site(a.world, sid)
	if s.is_empty():
		return {}
	var rec := make_record(a.world.world_seed, sid)
	b[sid] = rec
	return rec


## A new band from the seed: its people with names, roles and looks; no
## goods until it first catches up.
static func make_record(world_seed: int, sid: String) -> Dictionary:
	var band := cfg("band")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, sid, SALT])
	var pr: Array = band.get("people", [3, 5])
	var n := rng.randi_range(int(pr[0]), int(pr[1]))
	var roles: Array = band.get("roles", ["hunter"])
	var furs: Array = (band.get("wear", {}) as Dictionary).get("furs", ["wolf_hide"])
	var people: Array = []
	for i in n:
		var role := "elder" if i == 0 and roles.has("elder") else str(roles[rng.randi() % roles.size()])
		var body := "female" if rng.randf() < 0.5 else "male"
		var look := BandLooks.pick(rng, body)
		people.append({"name": _name(rng), "role": role, "body": body, "look": look, "fur": str(furs[rng.randi() % furs.size()])})
	return {"sid": sid, "name": "%s's band" % str(people[0]["name"]), "start_people": people.size(),
		"people": people, "stores": [], "season": -1, "goodwill": {}, "met": {}}


static func _name(rng: RandomNumberGenerator) -> String:
	var parts: Array = cfg("band").get("name_parts", [["Ar"], ["a"]])
	var out := ""
	for p in parts:
		out += str((p as Array)[rng.randi() % (p as Array).size()])
	return out


## The season count since the world began (year * 4 + season).
static func season_no(hours: float) -> int:
	return (Calendar.year(hours) - 1) * 4 + Calendar.season_index(hours)


## True once a player has smelted or cast copper (or carries some): walking
## traders are then on the road (Traders). Remembered for good.
static func copper_known(a: GameAuthority) -> bool:
	if bool(a.settlements.get("copper", false)):
		return true
	var band := cfg("band")
	var keys: Array = band.get("copper_journal", [])
	var carried: Array = band.get("copper_carried", [])
	for pid in a.players:
		for en in Journal.entries(a, pid):
			for k in keys:
				if str(en["k"]).begins_with(str(k)):
					a.settlements["copper"] = true
					return true
		for pair in Inventory.stacks(a.inventory(pid)):
			for k in carried:
				if str(pair[1]["item"]).begins_with(str(k)):
					a.settlements["copper"] = true
					return true
	return false


## Bring band `rec` up to now (host): a new season since it was last looked
## at brings that season's goods. Of what players brought it, food and fuel
## have been used up and it keeps half of the rest (Block, question 3421).
## True when it changed.
static func catch_up(a: GameAuthority, rec: Dictionary) -> bool:
	var sn := season_no(a.clock.hours)
	var prev_sn := int(rec.get("season", -1))
	if prev_sn == sn:
		return TradeWorth.age(a, rec)   # their food spoils too (Block, 2026-12-28)
	TradeWorth.restart(a, rec)
	var copper := copper_known(a)
	SettlementGrowth.on_season_advance(a, rec, prev_sn, sn, copper)
	rec["season"] = sn
	if SettlementGrowth.is_abandoned(rec):
		rec["stores"] = []
		rec["brought"] = {}
		return true
	var kept := kept_at_turn(rec)
	rec["stores"] = season_goods(a.world.world_seed, str(rec["sid"]), sn, Calendar.season(a.clock.hours))
	for sst in SettlementGrowth.specialist_goods(a.world.world_seed, str(rec["sid"]), sn, rec):
		_store_add(rec["stores"], sst)
	var brought := {}
	for st in kept:
		_store_add(rec["stores"], st)
		brought[str(st["item"])] = int(brought.get(str(st["item"]), 0)) + int(st["count"])
	rec["brought"] = brought   # still the players' goods: half again at the next turn
	return true


## What band `rec` keeps of the goods players brought it when the season
## turns: keep_share (rounded up) of each that isn't used_kinds, taken from
## its stores up to the count players brought (`rec["brought"]` by item).
static func kept_at_turn(rec: Dictionary) -> Array:
	var c := cfg("camp")
	var used: Array = c.get("used_kinds", ["food", "fuel"])
	var share := float(c.get("keep_share", 0.5))
	var left: Dictionary = (rec.get("brought", {}) as Dictionary).duplicate()
	var out: Array = []
	for st in rec.get("stores", []):
		var item := str(st["item"])
		var n := mini(int(left.get(item, 0)), int(st["count"]))
		if n <= 0 or kind_of(item) in used:
			continue
		left[item] = int(left[item]) - n
		var keep := ceili(n * share)
		if keep > 0:
			out.append(Inventory.piece_of(st, keep))
	return out


## The goods a band holds at the start of season `sn` (from the seed).
static func season_goods(world_seed: int, sid: String, sn: int, season: String) -> Array:
	return goods_from(cfg("band").get("goods", []), hash([world_seed, sid, sn, SALT + 1]), season)


## Stacks rolled from a goods list ("item", "count" [lo, hi], "chance",
## "seasons", "material") with `rng_seed`.
static func goods_from(list: Array, rng_seed: int, season: String) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var out: Array = []
	for g in list:
		var gd: Dictionary = g
		var roll := rng.randf()
		var cr: Array = gd.get("count", [1, 1])
		var n := rng.randi_range(int(cr[0]), int(cr[1]))
		if roll >= float(gd.get("chance", 1.0)):
			continue
		if gd.has("seasons") and not (gd["seasons"] as Array).has(season):
			continue
		var st: Dictionary
		if gd.has("material"):
			st = Quality.make_stack(str(gd["item"]), n, [{"material": str(gd["material"]), "condition": str(gd.get("condition", "sound"))}])
		else:
			st = Quality.make_stack(str(gd["item"]), n)
		_store_add(out, st)
	return out


## Add a stack to a band's stores, merging with one of the same kind.
static func _store_add(stores: Array, st: Dictionary) -> void:
	for cur in stores:
		if Inventory.same_kind(cur, st):
			Inventory.merge_stack(cur, st, int(st["count"]))
			return
	stores.append(st)


# --- trade ---------------------------------------------------------------------

## True for anyone the trade window opens on: a band's people and traders.
static func trades(e: Dictionary) -> bool:
	return str(e.get("type", "")) in [TYPE, Traders.TYPE, AutumnGathering.TYPE]


## The band a person entity belongs to, or a walking trader's own record.
static func record_of_person(a: GameAuthority, e: Dictionary) -> Dictionary:
	if str(e.get("type", "")) == Traders.TYPE:
		return Traders.record_of(a, e)
	if str(e.get("type", "")) == AutumnGathering.TYPE:
		return a.settlements.get(AutumnGathering.ID, {})
	if e.has("village"):
		return (a.settlements.get("villages", {}) as Dictionary).get(str(e["village"]), {})
	return bands(a).get(str(e.get("sid", "")), {})


## E on one of a band's people (host): catch the band up and open the trade
## window for this player.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if e.has("village"):
		return Villages.interact(a, pid, id, e)
	var rec := record(a, str(e.get("sid", "")))
	if rec.is_empty():
		return a._fail(pid, "")
	if Fighters.in_fight(e):
		return a._fail(pid, "%s won't trade with you now." % str(e.get("name", "They")))
	if CampVisits.is_visitor(e):
		return CampVisits.interact(a, pid, id, e)   # come to ask for food (Block, 2026-12-29)
	catch_up(a, rec)
	TraderAnger.expire(a, rec)
	var angry := TraderAnger.refusal(rec, pid, e)
	if angry != "":
		return a._fail(pid, angry)   # no trade window while they are angry
	a.feedback.emit(pid, "%s, %s of %s. %s" % [str(e.get("name", "")), str(e.get("role", "")), str(rec["name"]), standing_words(rec, pid)])
	TinWord.hear(a, pid, e, rec)   # an elder who likes a copper caster says where the tin is
	for said: String in [CampNeeds.says(a, rec), CampWelcome.warn(a, pid, rec), says(a, rec)]:
		if said != "":
			a.feedback.emit(pid, said)
	Smithies.hand_over(a, pid, rec, e)
	return {"ok": true, "action": "open_trade", "id": id}


# --- fighting (Block, questions 2265 and 2271; Fighters) ------------------------

## Player `pid` struck person `e`: the band holds it against them
## (standing_hit_h off their goodwill, theirs alone), and every one of its
## people out near the camp turns on them. Those already running keep running.
static func struck(a: GameAuthority, pid: int, e: Dictionary) -> void:
	var rec := record_of_person(a, e)
	if not rec.is_empty():
		_standing_drop(rec, pid, float(Fighters.cfg("band").get("standing_hit_h", 12.0)))
	for o in a.entities.typed(TYPE):
		if str(o.get("sid", "")) != str(e.get("sid", "")) or o == e:
			continue
		if str(o.get("fight", "")) == "flee" or (str(o.get("fight", "")) == "fight" and int(o.get("foe", -1)) == pid):
			continue
		Fighters.start(a, o, "fight", pid)


## Player `pid` killed person `e`: they stay dead (their band won't bring
## them out again) and the band's standing with the killer falls to the lowest.
static func killed(a: GameAuthority, pid: int, e: Dictionary) -> void:
	var rec := record_of_person(a, e)
	if rec.is_empty():
		return
	var n := int(e.get("n", -1))
	var people: Array = rec.get("people", [])
	if n >= 0 and n < people.size():
		(people[n] as Dictionary)["dead"] = true
	_standing_drop(rec, pid, 2.0 * float(cfg("goodwill").get("cap", 40.0)))
	struck(a, pid, e)


static func _standing_drop(rec: Dictionary, pid: int, hours: float) -> void:
	var cap := float(cfg("goodwill").get("cap", 40.0))
	if not rec.has("goodwill"):
		rec["goodwill"] = {}
	var g: Dictionary = rec["goodwill"]
	g[str(pid)] = clampf(float(g.get(str(pid), 0.0)) - hours, -cap, cap)


## Whether person `e` will still chase a foe at `foe_pos`: only within
## chase_m of their own fire.
static func may_chase(a: GameAuthority, e: Dictionary, foe_pos: Vector3) -> bool:
	var sid := str(e.get("sid", ""))
	var s := VillageSites.site(a.world, sid) if e.has("village") else SettlementSites.site(a.world, sid)
	if s.is_empty():
		return false
	var f: Vector3 = s["pos"]
	return Vector2(foe_pos.x - f.x, foe_pos.z - f.z).length() <= float(Fighters.cfg("band").get("chase_m", 45.0))
## What a band's people tell a player who comes to trade, beyond their
## greeting: when the copper trader comes by, and what they want for growing.
## News of the land goes here too.
static func says(a: GameAuthority, rec: Dictionary) -> String:
	var lines := PackedStringArray()
	for line: String in [Traders.news(a, str(rec["sid"])), Smithies.news(a, str(rec["sid"])), BronzeTrade.wish(rec), WinterSigns.camp_talk(a.clock.hours), AutumnGathering.news(a, str(rec["sid"])), Villages.news(a, str(rec["sid"]))]:
		if line != "":
			lines.append(line)
	return " ".join(lines)


## Player pid trades with person `id`'s band (host): `give` is [[inventory
## address, count, snapshot key], ...], `take` [[store index, count, snapshot
## key], ...]. Both sides must match the rows shown to the player.
## Refused unless the band finds it fair, everything still matches, and
## what comes back fits in the player's inventory.
static func trade(a: GameAuthority, pid: int, id: int, give: Array, take: Array) -> Dictionary:
	if not a.players.has(pid):
		return {"ok": false}
	var e := a.entities.get_entity(id)
	if not trades(e):
		return a._fail(pid, "There is no one to trade with.")
	if Fighters.in_fight(e):
		return a._fail(pid, "%s won't trade with you now." % str(e.get("name", "They")))
	var trader := str(e.get("type", "")) == Traders.TYPE
	if CampVisits.is_visitor(e) and ((e["visit"] as Dictionary).has("leaving") or not take.is_empty()):
		return a._fail(pid, "%s has nothing to trade." % str(e["name"]))
	if e.has("leaving"):
		return a._fail(pid, "%s is on the road again." % str(e.get("name", "The trader")))
	var p_pos: Vector3 = a.players[pid]["pos"]
	if p_pos.distance_to(e["pos"]) > float(cfg("people").get("reach_m", 3.5)) + 3.0:
		return a._fail(pid, "Come closer to trade.")
	var gathering := str(e.get("type", "")) == AutumnGathering.TYPE
	var village := e.has("village")
	var rec := Traders.record(a, str(e.get("tid", ""))) if trader else (AutumnGathering.record(a) if gathering
		else (Villages.record(a, str(e["village"])) if village else record(a, str(e.get("sid", "")))))
	if rec.is_empty():
		return a._fail(pid, "")
	if trader:
		Traders.catch_up(a, rec)
	elif gathering:
		AutumnGathering.catch_up(a, rec)
	elif village:
		Villages.catch_up(a, rec)
	else:
		catch_up(a, rec)
	TraderAnger.expire(a, rec)
	var angry := TraderAnger.refusal(rec, pid, e)
	if angry != "":
		return a._fail(pid, angry)
	var inv := a.inventory(pid)
	var goods := given(a, pid, give)
	if goods.has("why"):
		return a._fail(pid, str(goods["why"]))
	var give_st: Array = goods["stacks"]
	var stores: Array = rec["stores"]
	var take_st: Array = []
	var taken := {}
	for t in take:
		if not t is Array or (t as Array).size() != 3 or typeof(t[0]) != TYPE_INT or typeof(t[1]) != TYPE_INT or typeof(t[2]) != TYPE_STRING:
			return a._fail(pid, "The trade goods changed. Choose your offer again.")
		var i := int(t[0])
		var n := int(t[1])
		if taken.has(i) or i < 0 or i >= stores.size() or n <= 0 or n > int(stores[i]["count"]):
			return a._fail(pid, "They no longer have that.")
		if Storage.selection_key(stores[i]) != t[2]:
			return a._fail(pid, "The trade goods changed. Choose your offer again.")
		taken[i] = true
		take_st.append(Inventory.piece_of(stores[i], n))
	var b := balance(rec, pid, give_st, take_st, a.clock.hours)
	if not b["ok"]:
		return a._fail(pid, str(b["words"]))
	# What comes back must fit once what goes is gone (tried on a copy).
	var trial: Dictionary = inv.duplicate(true)
	for g in give:
		Inventory.remove(trial, str(g[0]), int(g[1]))
	for st in take_st:
		if Inventory.add(trial, st.duplicate(true)) < int(st["count"]):
			return a._fail(pid, "You have no room to carry that.")
	for g in give:
		Inventory.remove(inv, str(g[0]), int(g[1]))
	# Take the agreed goods before merging the player's gifts into the store;
	# otherwise a same-kind gift can change the quality of the agreed goods.
	# Take from the highest index down, so the lower indices stay put.
	var order: Array = take.duplicate()
	order.sort_custom(func(x, y): return int(x[0]) > int(y[0]))
	for t in order:
		var i := int(t[0])
		Inventory.drop_front(stores[i], int(t[1]))
		if int(stores[i]["count"]) <= 0:
			stores.remove_at(i)
	# Insert the same pieces in the same order as the successful trial.
	for st in take_st:
		Inventory.add(inv, st.duplicate(true))
	receive(rec, give_st)
	BronzeTrade.record(rec, [], take_st)   # receive counts what they got
	_goodwill_change(a, rec, pid, float(b["offer"]) - float(b["ask"]))
	var needed := CampNeeds.traded(a, rec, pid, give_st, take_st)
	a.inventory_changed.emit(pid)
	var said := "A gift: they are pleased." if take_st.is_empty() else ("Traded. " + str(b["words"]) if float(b["ratio"]) >= 1.25 else "Traded.")
	a.feedback.emit(pid, said + (" " + str(CampNeeds.cfg().get("thanks", "")) if needed else ""))
	if CampVisits.is_visitor(e):
		CampVisits.given(a, pid, rec, e, give_st)
	return {"ok": true, "action": "traded", "ratio": b["ratio"]}


## The goods player pid offers, checked against what they carry: {"stacks"},
## or {"why": what to tell them}. `give` as in `trade`.
static func given(a: GameAuthority, pid: int, give: Array) -> Dictionary:
	var inv := a.inventory(pid)
	var out: Array = []
	var seen := {}
	for g in give:
		if not g is Array or (g as Array).size() != 3 or typeof(g[0]) != TYPE_STRING or typeof(g[1]) != TYPE_INT or typeof(g[2]) != TYPE_STRING:
			return {"why": "The trade goods changed. Choose your offer again."}
		var addr := str(g[0])
		var n := int(g[1])
		var st = Inventory.get_slot(inv, addr)
		if seen.has(addr) or st == null or n <= 0 or n > int(st["count"]) or not Inventory.area_of(addr) in TRADE_AREAS:
			return {"why": "That is no longer in your hands."}
		if Storage.selection_key(st) != g[2]:
			return {"why": "The trade goods changed. Choose your offer again."}
		seen[addr] = true
		if StackState.filled(st):
			return {"why": "Empty the %s first: they trade for the vessel, not what is in it." % ItemDefs.item_name(str(st["item"])).to_lower()}
		if unit_worth(st) <= 0.0:
			return {"why": "They have no use for %s." % ItemDefs.stack_name(st).to_lower()}
		out.append(Inventory.piece_of(st, n))
	return {"stacks": out}


## The people take `stacks` into their stores, and remember who feeds them
## and who brings them bronze.
static func receive(rec: Dictionary, stacks: Array) -> void:
	if not rec.has("brought"):
		rec["brought"] = {}
	for st in stacks:
		_store_add(rec["stores"], st)
		rec["brought"][str(st["item"])] = int(rec["brought"].get(str(st["item"]), 0)) + int(st["count"])
	SettlementGrowth.record_supply(rec, stacks)
	BronzeTrade.record(rec, stacks, [])


## Standing moves by `delta` hours for pid; every other player gets share of
## it (Block, question 2266). Kept within [-cap, cap].
static func _goodwill_change(a: GameAuthority, rec: Dictionary, pid: int, delta: float) -> void:
	var gw := cfg("goodwill")
	var cap := float(gw.get("cap", 40.0))
	var share := float(gw.get("share", 0.25))
	if not rec.has("goodwill"):
		rec["goodwill"] = {}
	var g: Dictionary = rec["goodwill"]
	for other in a.players:
		var d := delta if int(other) == pid else delta * share
		g[str(other)] = clampf(float(g.get(str(other), 0.0)) + d, -cap, cap)


# --- people near players --------------------------------------------------------

## Once every check_s (host, from GameAuthority.tick): bands within spawn_m
## of a player come out (their record caught up), bands everyone has left go
## in, and each person drawn starts their next walk when the last is done.
static func step(a: GameAuthority, delta: float) -> void:
	Villages.build_some(a)   # a village going up, a little each frame
	var pc := cfg("people")
	var acc := float(a.get_meta("settle_acc", 0.0)) + delta
	if acc < float(pc.get("check_s", 1.0)):
		a.set_meta("settle_acc", acc)
		return
	a.set_meta("settle_acc", 0.0)
	var t0 := Time.get_ticks_usec()
	var spawn_m := float(pc.get("spawn_m", 96.0))
	var despawn_m := float(pc.get("despawn_m", 140.0))
	var out := {}   # sid -> [person entities]
	for e in a.entities.typed(TYPE):
		if e.has("raid") or e.has("village") or CampVisits.is_visitor(e):
			continue   # a villager (Villages), someone asking at a player's fire (CampVisits), or raiders out at a player's stores: BandRaids and Fighters run them
		var sid := str(e.get("sid", ""))
		if not out.has(sid):
			out[sid] = []
		(out[sid] as Array).append(e)
	for sid in out.keys():
		var s := SettlementSites.site(a.world, sid)
		if s.is_empty() or _nearest_player_m(a, s["pos"]) > despawn_m:
			for e in out[sid]:
				a.entities.remove(int(e["id"]))
			out.erase(sid)
			if not s.is_empty():
				put_out(a, s)   # they've gone in: their fire goes cold
	var drawn := 0
	for sid in out:
		drawn += (out[sid] as Array).size()
	for s in SettlementSites.sites_of(a.world):
		var sid := str(s["id"])
		var near := _nearest_player(a, s["pos"], spawn_m)
		if near < 0 or out.has(sid):
			continue
		var cc := Vector2i(floori((s["pos"] as Vector3).x) >> 4, floori((s["pos"] as Vector3).z) >> 4)
		if not a.world.filled.has(cc):
			continue   # its land isn't made yet: come out once it is
		var rec := record(a, sid)
		if rec.is_empty():
			continue
		catch_up(a, rec)
		SettlementGrowth.apply_camp_changes(a, s, rec)
		if SettlementGrowth.is_abandoned(rec):
			Smithies.leave_behind(a, s, rec)
			SettlementGrowth.announce_change(a, rec, near)
			continue
		if not rec.has("anger"):
			mend(a, s, rec)   # angry, they leave their camp as it is: it is the player's to put right
		Smithies.ready_camp(a, s, rec)
		out[sid] = _come_out(a, s, rec, int(pc.get("max_near", 6)) - drawn)
		drawn += (out[sid] as Array).size()
		_greet(a, rec, near)
		SettlementGrowth.announce_change(a, rec, near)
	for sid in out:
		var s := SettlementSites.site(a.world, sid)
		var brec := record(a, sid)
		if not brec.is_empty():
			TraderAnger.tick(a, s, brec)
		for e in out[sid]:
			if Fighters.in_fight(e):
				continue   # in a fight, Fighters moves them
			if not brec.is_empty() and TraderAnger.watch(a, brec, e):
				continue   # angry: they stand and face the player
			_walk_on(a, s, e)
		if not (out[sid] as Array).is_empty():
			keep_fire(a, s)
	Traders.step(a)
	AutumnGathering.step(a)
	Smithies.settle_first(a)
	out.merge(Villages.step(a))
	CampLife.step(a, out)
	FrameTimes.add(FT_STEP, t0)


static func _nearest_player_m(a: GameAuthority, p: Vector3) -> float:
	var best := INF
	for pid in a.players:
		var q: Vector3 = a.players[pid]["pos"]
		best = minf(best, Vector2(q.x - p.x, q.z - p.z).length())
	return best


## The nearest player within m of p, or -1.
static func _nearest_player(a: GameAuthority, p: Vector3, m: float) -> int:
	var best := -1
	var bd := m
	for pid in a.players:
		var q: Vector3 = a.players[pid]["pos"]
		var d := Vector2(q.x - p.x, q.z - p.z).length()
		if d <= bd:
			bd = d
			best = int(pid)
	return best


## The first time a player comes near a band: a line saying who they are.
static func _greet(a: GameAuthority, rec: Dictionary, pid: int) -> void:
	if not rec.has("met"):
		rec["met"] = {}
	if (rec["met"] as Dictionary).has(str(pid)):
		return
	rec["met"][str(pid)] = true
	a.feedback.emit(pid, "Smoke and voices: %s camps here. Press E by one of them to trade." % str(rec["name"]))


## Draw up to `room` of band `rec`'s people at their work spots.
static func _come_out(a: GameAuthority, s: Dictionary, rec: Dictionary, room: int) -> Array:
	var out: Array = []
	var spots := SettlementSites.work_spots(s)
	var people: Array = rec["people"]
	var cold := Calendar.season(a.clock.hours) in ["autumn", "winter"]
	var raiding := {}
	for o in a.entities.typed(TYPE):
		if (o.has("raid") or CampVisits.is_visitor(o)) and str(o.get("sid", "")) == str(s["id"]):
			raiding[int(o.get("n", -1))] = true
	for i in people.size():
		if out.size() >= room:
			break
		var pd: Dictionary = people[i]
		if bool(pd.get("dead", false)) or raiding.has(i):
			continue   # killed by a player, they stay dead; out raiding, they aren't home (Fighters, BandRaids): the next one comes out instead
		var sp: Vector3 = spots[i % spots.size()]
		var g = Animals.land_spot(a, sp.x, sp.z, (s["pos"] as Vector3).y)
		var at: Vector3 = g if g != null else s["pos"]
		var e := {"type": TYPE, "sid": str(s["id"]), "n": i, "name": str(pd["name"]), "role": str(pd["role"]),
			"body": str(pd["body"]), "look": (pd["look"] as Dictionary).duplicate(), "worn": wear(pd, cold),
			"pos": at, "to": at, "t0": a.clock.hours, "t1": a.clock.hours, "rest_h": a.clock.hours + _rest_h(a, i), "yaw": _face(at, s["pos"]),
			"face": _face(at, s["pos"]), "fire": s["pos"]}
		Smithies.dress(rec, e)
		var id := a.entities.add(e)
		out.append(a.entities.get_entity(id))
	return out


## What person `pd` wears (PlayerModel's worn form): hides all year, furs in the cold.
static func wear(pd: Dictionary, cold: bool) -> Dictionary:
	var w: Dictionary = cfg("band").get("wear", {})
	var worn: Dictionary = (w.get("all", {}) as Dictionary).duplicate()
	var mats: Dictionary = (w.get("mats", {}) as Dictionary).duplicate()
	if cold:
		for slot in (w.get("cold", {}) as Dictionary):
			worn[slot] = w["cold"][slot]
			mats[slot] = str(pd.get("fur", "wolf_hide"))
	worn["mats"] = mats
	return worn


static func _rest_h(a: GameAuthority, salt: int) -> float:
	var rs: Array = cfg("people").get("rest_s", [8.0, 24.0])
	var f := WorldGenerator.hash3(salt, int(a.clock.hours * 60.0), 3, SALT)
	return lerpf(float(rs[0]), float(rs[1]), f) * 24.0 / GameClock.REAL_SECONDS_PER_DAY


static func _face(from: Vector3, to: Vector3) -> float:
	var d := to - from
	return atan2(d.x, d.z) if Vector2(d.x, d.z).length() > 0.05 else 0.0


## Where person `e` stands at game hour h: on the way from "pos" to "to".
static func pos_at(e: Dictionary, h: float) -> Vector3:
	var from: Vector3 = e["pos"]
	var to: Vector3 = e.get("to", from)
	var t0 := float(e.get("t0", 0.0))
	var t1 := float(e.get("t1", 0.0))
	if t1 <= t0 + 0.000001:
		return to
	return from.lerp(to, clampf((h - t0) / (t1 - t0), 0.0, 1.0))


## True while person `e` is walking at hour h.
static func walking(e: Dictionary, h: float) -> bool:
	return h < float(e.get("t1", 0.0)) and (e["pos"] as Vector3).distance_to(e.get("to", e["pos"])) > 0.05


## A person who has rested long enough at a spot walks to another: one
## entity change for the whole walk.
static func _walk_on(a: GameAuthority, s: Dictionary, e: Dictionary) -> void:
	var h := a.clock.hours
	if h < float(e.get("t1", 0.0)):
		return
	if (e["pos"] as Vector3).distance_to(e.get("to", e["pos"])) > 0.05:
		e["pos"] = e["to"]   # arrived: stands there now (its box and bucket follow)
		e["yaw"] = float(e.get("face", e.get("yaw", 0.0)))
		a.entities.changed(int(e["id"]))
	if h < float(e.get("rest_h", 0.0)):
		return
	var bench: Array = e.get("spots", [])   # a smith keeps to the smithy (Smithies)
	var spots: Array = SettlementSites.work_spots(s) if bench.is_empty() else bench
	var hod := fposmod(h, 24.0)
	var night := hod >= night_from() or hod < night_to()
	var n := 2 if night else spots.size()   # at night they keep to the fire
	var pick := int(WorldGenerator.hash3(int(e["id"]), int(h * 60.0), 5, SALT) * n) % n
	var sp: Vector3 = spots[pick] if bench.is_empty() else spots[pick][0]
	var look: Vector3 = s["pos"] if bench.is_empty() else spots[pick][1]
	if bench.is_empty():
		var j := WorldGenerator.hash3(int(e["id"]), int(h * 60.0), 6, SALT)
		sp += Vector3(cos(j * TAU), 0, sin(j * TAU)) * 0.6
	var from: Vector3 = e.get("to", e["pos"])
	var g = Animals.land_spot(a, sp.x, sp.z, from.y)
	if g == null:
		e["rest_h"] = h + _rest_h(a, int(e["id"]))
		return
	var to: Vector3 = g
	var dist := Vector2(to.x - from.x, to.z - from.z).length()
	var walk_h := dist / maxf(0.1, float(cfg("people").get("walk_mps", 1.1))) * 24.0 / GameClock.REAL_SECONDS_PER_DAY
	e["pos"] = from
	e["to"] = to
	e["t0"] = h
	e["t1"] = h + walk_h
	e["rest_h"] = h + walk_h + _rest_h(a, int(e["id"]))
	e["yaw"] = _face(from, to)
	e["face"] = _face(to, look)   # toward the fire (or the work) once there
	CampLessons.assign(a, e, pick)   # and there they may take up their work
	a.entities.changed(int(e["id"]))


## The reach box of a person: round where they stand, or round the whole way
## while they walk ("pos" to "to"). They are aimed at where they are on that
## walk (EntityManager.aim_box).
static func aabb_of(e: Dictionary) -> AABB:
	var p: Vector3 = e["pos"]
	var box := body_box(p)
	var to: Vector3 = e.get("to", p)
	if to.distance_to(p) > 0.05:
		box = box.merge(body_box(to))
	return box


## The box of a person standing at `p`, as tall as a player.
static func body_box(p: Vector3) -> AABB:
	return AABB(p - Vector3(0.3, 0.0, 0.3), Vector3(0.6, 1.8, 0.6))


# --- the camp: its fire, theft and mending ---------------------------------------

## Band camp s's fire pit (the generated fire entity marked with its band), or {}.
static func band_fire(a: GameAuthority, s: Dictionary) -> Dictionary:
	for e in a.entities.within_xz(s["pos"], 1.5, ["fire"]):
		if str(e.get("type", "")) == "fire" and str(e.get("band", "")) == str(s["id"]):
			return e
	return {}


## While its people are out the band keeps its fire burning, fed by them so
## it uses no one's fuel (Block, question 3423): lit, topped up when it burns
## low, lit again (at most every relight_h) after rain or water put it out.
static func keep_fire(a: GameAuthority, s: Dictionary) -> void:
	for e in [band_fire(a, s), Smithies.furnace_of(a, bands(a).get(str(s["id"]), {}))]:
		_feed(a, e)


static func _feed(a: GameAuthority, e: Dictionary) -> void:
	if e.is_empty():
		return
	var c := cfg("camp")
	var keep := float(c.get("keep_h", 3.0))
	var h := a.clock.hours
	if str(e["stage"]) in ["kindling", "fuel"]:
		if float(e["burn_h"]) >= float(c.get("top_up_h", 1.0)):
			return
	elif h - float(e.get("band_lit_h", -INF)) < float(c.get("relight_h", 1.0)):
		return
	else:
		e["stage"] = "fuel"
		e["stage_h"] = 0.0
		e["band_lit_h"] = h
		var w: Dictionary = c.get("wood", {"material": "birch", "condition": "seasoned"})
		e["heat_v"] = Quality.trait_value(str(w["material"]), str(w["condition"]), "heat_value")
		e["wood"] = str(w["material"])
	e["burn_h"] = keep
	e.erase("low_told")
	a.entities.changed(int(e["id"]))


## The band has gone in: its fire is left cold, as an old camp's, and is lit
## again as soon as they come out.
static func put_out(a: GameAuthority, s: Dictionary) -> void:
	for e in [band_fire(a, s), Smithies.furnace_of(a, bands(a).get(str(s["id"]), {}))]:
		_let_out(a, e)


static func _let_out(a: GameAuthority, e: Dictionary) -> void:
	if e.is_empty() or str(e["stage"]) in ["out", "laid"]:
		return
	e["stage"] = "out"
	e["stage_h"] = 0.0
	e["burn_h"] = 0.0
	e["heat_v"] = 0.0
	for k in ["low_told", "banked", "band_lit_h", "wood", "burn_kg"]:
		e.erase(k)   # cold and empty again, as world generation left it
	a.entities.changed(int(e["id"]))


## Player pid took down a piece at block b (Shapes.take_down; `res` its
## result): when it was part of a band camp's lean-tos it is theft (Block,
## question 3422), and their standing with that band falls by what it was
## worth. Returns the band's record, or {} when it wasn't theirs.
static func took_piece(a: GameAuthority, pid: int, b: Vector3i, res: Dictionary) -> Dictionary:
	if a is ReplicaAuthority or a.world == null:
		return {}
	var gathering := AutumnGathering.took_piece(a, pid, b, res)
	if not gathering.is_empty():
		return gathering
	var village := Villages.took_piece(a, pid, b, res)
	if not village.is_empty():
		return village
	var s := SettlementSites.nearest(a.world, Vector3(b) + Vector3(0.5, 0, 0.5), 20.0)
	if s.is_empty():
		return {}
	var rec := record(a, str(s["id"]))
	if rec.is_empty() or SettlementGrowth.is_abandoned(rec):
		return {}
	var at := [b, res.get("block", b)]
	var smithy: Dictionary = rec.get("smithy", {})
	var theirs := not smithy.is_empty() and SmithySites.is_piece(smithy, at)
	for lean in SettlementGrowth.all_lean_tos(s, rec):
		for piece in Camps.whole_blocks(lean):
			if piece[0] in at:
				theirs = true
				break
		var bed := Camps.bed_block(lean)
		if bed in at or (bed + (lean["fwd"] as Vector3i)) in at:
			theirs = true
		if theirs:
			break
	if not theirs:
		return {}
	var item := str(res.get("item", ""))
	var n := maxi(1, int(res.get("count", 1)))
	var worth := 0.0
	if GameData.has_item(item):
		worth = unit_worth(Quality.make_stack(item, 1)) * n
	worth = maxf(worth, float(cfg("camp").get("theft_min_h", 1.0)))
	_goodwill_change(a, rec, pid, -worth)
	TraderAnger.provoke(a, s, rec, pid, at)   # and they are angry (Block, 2026-12-28)
	a.feedback.emit(pid, "That was part of %s's camp: they will hold it against you. %s" % [str(rec["name"]).trim_suffix("'s band"), standing_words(rec, pid)])
	return rec


## When a band's people come out they put their camp right (Block, question
## 3422): every piece of their lean-tos that is missing, where nothing else
## stands, is put back, at most mend_per_season times a season (so a camp
## can't be farmed for thatch and posts). Only in chunk columns already made.
## Returns how many pieces it put back.
static func mend(a: GameAuthority, s: Dictionary, rec: Dictionary) -> int:
	if SettlementGrowth.is_abandoned(rec):
		return 0
	var sn := season_no(a.clock.hours)
	var per := int(cfg("camp").get("mend_per_season", 1))
	if int(rec.get("mend_season", -1)) == sn and int(rec.get("mends", 0)) >= per:
		return 0
	var w := a.world
	var kinds: Dictionary = Camps.cfg().get("lean_to_pieces", {})
	var n := 0
	for lean in SettlementGrowth.all_lean_tos(s, rec):
		for piece in Camps.whole_blocks(lean):
			var b: Vector3i = piece[0]
			if not w.filled.has(Vector2i(b.x >> 4, b.z >> 4)) or not w.in_bounds_block(b.x, b.y, b.z):
				continue
			if w.get_block(b.x, b.y, b.z) != VoxelDefs.AIR or int(piece[2]) < 0:
				continue
			w.set_block(b.x, b.y, b.z, int(piece[2]))
			TraderAnger.mended(rec, b)
			var d: Dictionary = kinds.get(str(piece[1]), {})
			if not d.is_empty():
				w.set_block_data(b, Shapes.DATA_KEY, Camps._loot(d), 0.0)
			n += 1
		var bed_b := Camps.bed_block(lean)
		if w.filled.has(Vector2i(bed_b.x >> 4, bed_b.z >> 4)) and w.get_block(bed_b.x, bed_b.y, bed_b.z) == VoxelDefs.AIR:
			var bed := str((kinds.get("bed", {}) as Dictionary).get("item", "leaf_litter"))
			if not Shapes.stamp_generated(w, bed_b, bed, Vector3(lean["fwd"]), []).is_empty():
				n += 1
	if n > 0:
		if int(rec.get("mend_season", -1)) != sn:
			rec["mend_season"] = sn
			rec["mends"] = 0
		rec["mends"] = int(rec["mends"]) + 1
	return n


# --- save and co-op ------------------------------------------------------------

static func to_save(a: GameAuthority) -> Dictionary:
	return a.settlements.duplicate(true)


static func from_save(a: GameAuthority, d: Variant) -> void:
	a.settlements = (d as Dictionary).duplicate(true) if d is Dictionary else {}


## Co-op client: the host's records (shared state "settlements").
static func mirror(a: GameAuthority, d: Variant) -> void:
	from_save(a, d)


# --- registry ------------------------------------------------------------------

static func system_hooks() -> Dictionary:
	return {
		"types": {TYPE: {
			"aabb": aabb_of,
			"interact": interact,
			"hint": PeopleHints.fill,
			"mesh": PeopleViews.mesh_for,
			"spot": false,
		}},
		"views": [PeopleViews],
	}
