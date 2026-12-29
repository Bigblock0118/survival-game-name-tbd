extends RefCounted
## Smoke checks for settlements, first test version (Block, 2026-12-23:
## Stone Age bands, people near players, a trade window with a balance bar,
## goodwill, seasonal goods;
## Settlements, SettlementSites). Own file so parallel branches don't collide
## in smoke_test.gd; run from there with `t` = the smoke test. Sets up all it
## needs itself.


static func run(t) -> void:
	print("-- Settlements: band camps, people, goods, goodwill and trade")
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_hours := a.clock.hours
	var saved_set: Dictionary = a.settlements.duplicate(true)
	a.survival_frozen = true
	_data(t)
	_trade_selection(t)
	_goodwill_loops(t)
	var s := _sites(t, a)
	if s.is_empty():
		return
	a.settlements = {}
	_records(t, a, s)
	_worth(t, a, s)
	_trade(t, a, s)
	_people(t, a, s)
	_fire(t, a, s)
	_theft(t, a, s)
	_season_turn(t, a, s)
	_bark_map(t, a, s)
	_save_and_coop(t, a)
	_views(t)
	_smoke(t, s)
	for e in a.entities.typed(Settlements.TYPE):
		a.entities.remove(int(e["id"]))
	t._clear_inv()
	a.settlements = saved_set
	a.clock.hours = saved_hours
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false


static func _data(t) -> void:
	var bad: Array = []
	for e in GameData.errors():
		if str(e).begins_with("trade.json"):
			bad.append(e)
	t.check(bad.is_empty(), "data/trade.json names only real items and kinds (%s)" % str(bad))
	t.check(Settlements.entry("fish_dried")[0] == "food" and Settlements.entry("stick").is_empty(),
		"dried fish is food to the people; a stick is no use to them")
	t.check(Systems.owns(Settlements.TYPE) and Systems.hook(Settlements.TYPE, "interact").is_valid(),
		"people are a registered type with their own E")
	t.check(not bool(Systems.of(Settlements.TYPE).get("spot", true)), "people take no spot on the ground from things set down")


## World generation made band camps: the first near the start, each with
## two whole lean-tos round a fire pit.
static func _sites(t, a: GameAuthority) -> Dictionary:
	var sites := SettlementSites.sites_of(a.world)
	t.check(not sites.is_empty(), "the test world has band camps (%d)" % sites.size())
	if sites.is_empty():
		return {}
	var first: Dictionary = {}
	for s in sites:
		if s.get("first", false):
			first = s
	t.check(not first.is_empty(), "the start region has its first band camp")
	if first.is_empty():
		first = sites[0]
	var c := SettlementSites.cfg()
	var near: Array = c["first_near"]
	var anchor := Vector2(float(near[0]), float(near[1]))
	var old := _first_old_camp(t)
	if not old.is_empty():
		anchor = Vector2((old["pos"] as Vector3).x, (old["pos"] as Vector3).z)
	var fm: Array = c["first_m"]
	var d := Vector2((first["pos"] as Vector3).x - anchor.x, (first["pos"] as Vector3).z - anchor.y).length()
	t.check(d >= float(fm[0]) - 1.0 and d <= float(fm[1]) + 1.0, "the first band camps a short walk from the first old camp (%.0f m)" % d)
	# Each band camp keeps clear of its own region's old camps and old work
	# sites (only its own region counts, so generation order doesn't matter).
	var others: Array = Camps.sites_of(t.world) + OldSites.sites_of(t.world)
	var near_other := 0
	for s in sites:
		var p: Vector3 = s["pos"]
		var rp := Vector2i(floori(p.x / Camps.REGION_M), floori(p.z / Camps.REGION_M))
		for o in others:
			var q: Vector3 = o["pos"]
			if Vector2i(floori(q.x / Camps.REGION_M), floori(q.z / Camps.REGION_M)) == rp \
					and Vector2(p.x - q.x, p.z - q.z).length() < float(c["spacing_m"]) - 0.01:
				near_other += 1
	t.check(near_other == 0, "band camps keep clear of their region's old camps and old work sites (%d too near)" % near_other)
	var posts := 0
	var want := 0
	for lean in SettlementSites.lean_tos(first):
		for piece in Camps.whole_blocks(lean):
			if str(piece[1]) == "post":
				want += 1
				var b: Vector3i = piece[0]
				if a.world.get_block(b.x, b.y, b.z) == int(piece[2]):
					posts += 1
	t.check(want == 8 and posts == want, "both lean-tos stand whole at the first band camp (%d of %d posts)" % [posts, want])
	var pits := a.entities.within_xz(first["pos"], 0.6, ["fire"])
	t.check(not pits.is_empty(), "a fire pit lies between them")
	return first


## A band's record comes from the seed; its goods come by season, and copper
## only with the walking traders (smoke_traders).
static func _records(t, a: GameAuthority, s: Dictionary) -> void:
	var sid := str(s["id"])
	var r1 := Settlements.make_record(a.world.world_seed, sid)
	var r2 := Settlements.make_record(a.world.world_seed, sid)
	t.check(JSON.stringify(r1) == JSON.stringify(r2), "the same band from the same seed (co-op and saves agree)")
	var pr: Array = Settlements.cfg("band")["people"]
	t.check((r1["people"] as Array).size() >= int(pr[0]) and (r1["people"] as Array).size() <= int(pr[1]) and r1["people"][0]["role"] == "elder",
		"a band of %d, its elder first" % (r1["people"] as Array).size())
	# Most men of the bands have facial hair (Block, 2026-12-28), and no woman.
	var men := {}
	var women := 0
	for k in 200:
		for p: Dictionary in Settlements.make_record(k, sid)["people"]:
			var beard := str(p["look"]["beard"])
			if str(p["body"]) == "male":
				men[beard] = int(men.get(beard, 0)) + 1
			else:
				women += 0 if beard == "none" else 1
	var count := 0
	for k: String in men:
		count += int(men[k])
	var bare := int(men.get("none", 0)) + int(men.get("stubble", 0))
	t.check(count > 200 and bare * 3 < count and men.size() == PlayerLook.BEARDS.size() and women == 0,
		"most men of the bands have a beard or a moustache, of every kind (%s of %d)" % [str(men), count])
	var rec := Settlements.record(a, sid)
	t.check(not rec.is_empty() and (rec["stores"] as Array).is_empty(), "a band's record is made when first needed, with no goods yet")
	t.check(Settlements.catch_up(a, rec) and not (rec["stores"] as Array).is_empty(), "catching up gives the season's goods")
	var had := JSON.stringify(rec["stores"])
	t.check(not Settlements.catch_up(a, rec) and JSON.stringify(rec["stores"]) == had, "the same season changes nothing")
	a.settlements["copper"] = false
	t.check(not _has_copper(rec), "no copper before anyone has smelted it")
	a.clock.hours += Calendar.season_days() * 24.0
	a.settlements["copper"] = true
	t.check(Settlements.catch_up(a, rec), "a new season brings new goods")
	var any_copper := _has_copper(rec)
	for k in 8:
		if _has_copper({"stores": Settlements.season_goods(a.world.world_seed, sid, 100 + k, "summer")}):
			any_copper = true
	t.check(not any_copper, "bands have no copper of their own: it comes with the walking traders (question 3424)")
	a.settlements["copper"] = false
	var j_key := str((Settlements.cfg("band")["copper_journal"] as Array)[0])
	Journal.note(a, 1, j_key)
	t.check(Settlements.copper_known(a) and bool(a.settlements["copper"]), "a player's smelted copper in the journal makes it known, for good")
	(a.players[1]["journal"] as Array).pop_back()


static func _has_copper(rec: Dictionary) -> bool:
	for st in rec.get("stores", []):
		if Settlements.kind_of(str(st["item"])) == "metal":
			return true
	return false


## Worth by work, quality and need; their goods cost a little more.
static func _worth(t, a: GameAuthority, s: Dictionary) -> void:
	var rec := Settlements.record(a, str(s["id"]))
	var fish := Quality.make_stack("fish_dried", 1)
	t.check(Settlements.unit_worth(fish) > 0.0 and Settlements.unit_worth(Quality.make_stack("stick", 1)) == 0.0, "worth comes from data")
	var hi := Quality.make_stack("stone_knife", 1)
	hi["q"] = 90.0
	var lo := Quality.make_stack("stone_knife", 1)
	lo["q"] = 20.0
	t.check(Settlements.unit_worth(hi) > Settlements.unit_worth(lo), "a better made knife is worth more")
	var empty := {"stores": []}
	var full := {"stores": [Quality.make_stack("fish_dried", 40)]}
	t.check(Settlements.need(full, "food", a.clock.hours) < Settlements.need(empty, "food", a.clock.hours),
		"a band with food in store wants less of it")
	var winter_h := (Calendar.year(a.clock.hours) - 1) * Calendar.year_days() * 24.0 + 3.5 * Calendar.season_days() * 24.0
	var summer_h := winter_h - 2.0 * Calendar.season_days() * 24.0
	t.check(Settlements.need(empty, "fuel", winter_h) > Settlements.need(empty, "fuel", summer_h), "they want fuel more in winter")
	var st := Quality.make_stack("fish_dried", 4)
	t.check(Settlements.ask_value([st]) > Settlements.unit_worth(st) * 4.0 - 0.0001, "they ask a little more for their own goods")
	var b := Settlements.balance(rec, 1, [], [st], a.clock.hours)
	t.check(not b["ok"] and float(b["ratio"]) < 1.0, "asking for goods with nothing in return is refused (%s)" % b["words"])
	var gift := Settlements.balance(rec, 1, [st], [], a.clock.hours)
	t.check(gift["ok"] and float(gift["ratio"]) >= 1.25, "a gift pleases them")


## A trade window stays open while other players and the world change stock.
## Use a small isolated authority, also runnable without generating terrain.
static func _trade_selection(t) -> void:
	var a := GameAuthority.new()
	a.entities = EntityManager.new()
	a.clock = GameClock.new()
	a.add_child(a.entities)
	a.add_child(a.clock)
	a.add_player(1, Vector3.ZERO)
	a.add_player(2, Vector3.ZERO)
	var inv := a.inventory(1)
	var other := a.inventory(2)
	var meat := Quality.make_stack("meat_dried", 4)
	var fish := Quality.make_stack("fish_dried", 1)
	var flint := Quality.make_stack("chert_nodule", 1, [{"material": "flint", "condition": "sound"}])
	Inventory._put(inv, "hotbar:0", meat.duplicate(true))
	var rec := {"sid": "test", "name": "Test band", "season": Settlements.season_no(a.clock.hours),
		"stores": [flint.duplicate(true), fish.duplicate(true)], "goodwill": {}, "brought": {}}
	a.settlements = {"bands": {"test": rec}}
	var id := a.entities.add({"type": Settlements.TYPE, "sid": "test", "name": "Test", "role": "elder", "pos": Vector3.ZERO})
	var hud := Control.new()
	t.get_root().add_child(hud)
	var panel := TradePanel.new()
	hud.add_child(panel)
	panel.setup(a)
	panel.open_on(id)
	_trade_plus(panel._mine)
	_trade_plus(panel._theirs)
	t.check(not panel._give.is_empty() and not panel._take.is_empty(), "the trade mat holds both selected rows")
	# Changing unselected stock doesn't need to wipe a valid offer.
	rec["stores"].append(Quality.make_stack("meat_dried", 1))
	panel.refresh()
	t.check(not panel._give.is_empty() and not panel._take.is_empty(), "unrelated stock changes leave a valid offer in place")
	# The first stock entry vanishes; the item at that index is now fish.
	rec["stores"].remove_at(0)
	panel.refresh()
	t.check(panel._give.is_empty() and panel._take.is_empty() and panel._trade_btn.disabled,
		"a shifted store row clears the whole offer rather than substituting fish or giving a gift")
	# A player's own slot changes without becoming empty.
	rec["stores"] = [flint.duplicate(true), fish.duplicate(true)]
	panel.open_on(id)
	_trade_plus(panel._mine)
	_trade_plus(panel._theirs)
	Inventory._put(inv, "hotbar:0", Quality.make_stack("fish_dried", 4))
	panel.refresh()
	t.check(panel._give.is_empty() and panel._take.is_empty() and panel._trade_btn.disabled,
		"a replaced inventory slot clears both sides, even at the same count")
	# The same item ID and count can be a different material.
	Inventory._put(inv, "hotbar:0", meat.duplicate(true))
	panel.open_on(id)
	_trade_plus(panel._mine)
	_trade_plus(panel._theirs)
	rec["stores"][0] = Quality.make_stack("chert_nodule", 1, [{"material": "quartzite", "condition": "sound"}])
	panel.refresh()
	t.check(panel._give.is_empty() and panel._take.is_empty() and panel._trade_btn.disabled,
		"a same-count stock row of a different material invalidates the offer")
	# A displayed button can become stale before the next refresh, too.
	rec["stores"] = [fish.duplicate(true), flint.duplicate(true)]
	panel.open_on(id)
	_trade_plus(panel._mine)
	var old_btn := panel._theirs.get_child(0).find_children("*", "Button", true, false)[0] as Button
	rec["stores"].remove_at(0)
	old_btn.pressed.emit()
	t.check(panel._give.is_empty() and panel._take.is_empty() and panel._words.text.contains("Choose"),
		"clicking a stale row before refresh clears the offer with a reason")
	# Confirm a fresh, fair trade through the actual button.
	rec["stores"] = [fish.duplicate(true)]
	panel.open_on(id)
	_trade_plus(panel._mine, "All")
	_trade_plus(panel._theirs)
	t.check(not panel._trade_btn.disabled, "a fresh fair offer enables Trade")
	panel._trade_btn.pressed.emit()
	t.check(a.count_item(1, "meat_dried") == 0 and a.count_item(1, "fish_dried") == 1
		and panel._give.is_empty() and panel._take.is_empty(), "the Trade button sends the snapshots and exchanges the selected goods")
	panel.close()
	hud.free()
	Inventory._put(inv, "hotbar:0", meat.duplicate(true))
	# A stale network request may arrive before the next UI refresh.
	rec["stores"] = [fish.duplicate(true), flint.duplicate(true)]
	Inventory._put(other, "hotbar:0", meat.duplicate(true))
	var give := [["hotbar:0", 4, Storage.selection_key(Inventory.get_slot(inv, "hotbar:0"))]]
	var take := [[0, 1, Storage.selection_key(rec["stores"][0])]]
	var res := a.request_trade(2, id, [["hotbar:0", 4, Storage.selection_key(Inventory.get_slot(other, "hotbar:0"))]], take)
	t.check(res.get("ok", false) and a.count_item(2, "fish_dried") == 1, "the first player can trade using a matching row snapshot")
	var before := rec.duplicate(true)
	res = a.request_trade(1, id, give, take)
	t.check(not res.get("ok", false) and before == rec and a.count_item(1, "meat_dried") == 4,
		"a second player's stale stock request changes neither player inventory, band goods nor goodwill")
	res = a.request_trade(1, id, [["hotbar:0", 4]], [])
	t.check(not res.get("ok", false) and before == rec and a.count_item(1, "meat_dried") == 4,
		"unguarded legacy requests cannot bypass trade snapshot validation")
	# The same stale packet can name a replaced player inventory slot.
	Inventory._put(inv, "hotbar:0", Quality.make_stack("fish_dried", 4))
	res = a.request_trade(1, id, give, [])
	t.check(not res.get("ok", false) and before == rec and a.count_item(1, "fish_dried") == 4,
		"the authority also refuses a stale offered inventory row")
	# Giving another piece of the same kind must not change the quality of
	# the one the band offered, even within the same quality tier.
	var offered := flint.duplicate(true)
	var asked := flint.duplicate(true)
	offered["q"] = 56.0
	asked["q"] = 54.0
	Inventory._put(inv, "hotbar:0", offered)
	Inventory._put(inv, "hotbar:1", meat.duplicate(true))
	rec["stores"] = [asked]
	var got := a.request_trade(1, id, [["hotbar:0", 1, Storage.selection_key(offered)],
		["hotbar:1", 4, Storage.selection_key(Inventory.get_slot(inv, "hotbar:1"))]], [[0, 1, Storage.selection_key(asked)]])
	var pieces := Inventory.stacks(inv).filter(func(x): return x[1]["item"] == "chert_nodule")
	t.check(Inventory.same_kind(offered, asked) and got.get("ok", false) and pieces.size() == 1 and is_equal_approx(float(pieces[0][1]["q"]), 54.0),
		"a same-kind gift doesn't alter the quality of the quoted goods")
	a.free()


## No round of trades that leaves a band's stores as they were raises
## goodwill (the first-band walk, vault T-0105: giving one salt and taking
## it back in the same trade added a quarter of an hour of goodwill every
## time, about 14 hours over 60 swaps, and swapping salt for thread and back
## did the same). Prices follow the band's want over the change in what it
## holds (Settlements.prices). Runs on a small authority of its own, through
## the real request_trade.
static func _goodwill_loops(t) -> void:
	var a := GameAuthority.new()
	a.entities = EntityManager.new()
	a.clock = GameClock.new()
	a.add_child(a.entities)
	a.add_child(a.clock)
	a.add_player(1, Vector3.ZERO)
	var spring_h := (Calendar.year(a.clock.hours) - 1) * Calendar.year_days() * 24.0 + 0.3 * Calendar.season_days() * 24.0
	a.clock.hours = maxf(a.clock.hours, spring_h)
	var inv := a.inventory(1)
	var rec := {"sid": "loop", "name": "Loop band", "season": Settlements.season_no(a.clock.hours),
		"stores": [Quality.make_stack("salt", 1)], "goodwill": {}, "brought": {}}
	a.settlements = {"bands": {"loop": rec}}
	var id := a.entities.add({"type": Settlements.TYPE, "sid": "loop", "name": "Test", "role": "elder", "pos": Vector3.ZERO})
	t.check(Settlements.need(rec, "salt", a.clock.hours) > float(Settlements.cfg("needs")["their_mult"]),
		"the test band is short of salt: it wants it more than it marks its own goods up")
	# The same thing given and taken back, 60 times.
	Inventory._put(inv, "hotbar:0", Quality.make_stack("salt", 1))
	var done := 0
	for i in 60:
		var at := _addr_of(inv, "salt")
		var res := a.request_trade(1, id, [[at, 1, Storage.selection_key(Inventory.get_slot(inv, at))]],
			[[0, 1, Storage.selection_key(rec["stores"][0])]])
		if res.get("ok", false):
			done += 1
	t.check(Settlements.goodwill(rec, 1) <= 0.0001 and a.count_item(1, "salt") == 1,
		"60 trades of a salt for their salt raise no goodwill (%.2f h, %d done)" % [Settlements.goodwill(rec, 1), done])
	# Two things they are short of, swapped one for the other and back.
	rec["stores"] = [Quality.make_stack("salt", 1), Quality.make_stack("thread", 1)]
	rec["goodwill"] = {}
	Inventory._put(inv, "hotbar:0", Quality.make_stack("salt", 1))
	var first := -1.0
	for i in 60:
		var mine := "salt" if a.count_item(1, "salt") > 0 else "thread"
		var theirs := "thread" if mine == "salt" else "salt"
		var at := _addr_of(inv, mine)
		var si := -1
		for j in (rec["stores"] as Array).size():
			if rec["stores"][j]["item"] == theirs:
				si = j
		if at == "" or si < 0:
			break
		a.request_trade(1, id, [[at, 1, Storage.selection_key(Inventory.get_slot(inv, at))]],
			[[si, 1, Storage.selection_key(rec["stores"][si])]])
		if i == 0:
			first = Settlements.goodwill(rec, 1)
	t.check(Settlements.goodwill(rec, 1) <= maxf(first, 0.0) + 0.0001,
		"swapping salt for thread and back never adds to the goodwill of the first trade (%.2f h, first %.2f h)" % [Settlements.goodwill(rec, 1), first])
	# A sale is worth the same whole or one piece at a time.
	rec["stores"] = []
	var whole := float(Settlements.prices(rec, [Quality.make_stack("fish_dried", 4)], [], a.clock.hours)["offer"])
	var parts := 0.0
	for i in 4:
		parts += float(Settlements.prices(rec, [Quality.make_stack("fish_dried", 1)], [], a.clock.hours)["offer"])
		Settlements._store_add(rec["stores"], Quality.make_stack("fish_dried", 1))
	t.check(t._approx(whole, parts, 0.001), "four dried fish fetch the same in one trade or four (%.3f, %.3f)" % [whole, parts])
	t.check(float(Settlements.prices({"stores": []}, [], [Quality.make_stack("salt", 1)], a.clock.hours)["ask"])
		> Settlements.ask_value([Quality.make_stack("salt", 1)]) + 0.0001, "they ask more for what they are short of")
	a.free()


static func _trade_plus(list: VBoxContainer, label := "+1") -> void:
	for button in list.get_child(0).find_children("*", "Button", true, false):
		if button.text == label:
			button.pressed.emit()
			return


## A trade through the authority: refused when unfair, done when fair, and
## the difference becomes goodwill, a share of it to the other players.
static func _trade(t, a: GameAuthority, s: Dictionary) -> void:
	var rec := Settlements.record(a, str(s["id"]))
	Settlements.catch_up(a, rec)
	rec["goodwill"] = {}
	rec["stores"] = [Quality.make_stack("chert_nodule", 3, [{"material": "flint", "condition": "sound"}]), Quality.make_stack("fish_dried", 6)]
	var g: Vector3 = s["pos"]
	var gy := a.world.ground_height_at(g.x + 1.0, g.z, g.y + 2.0)
	var at := Vector3(g.x + 1.0, gy, g.z)
	t._stand(at)
	var id := a.entities.add({"type": Settlements.TYPE, "sid": str(s["id"]), "n": 0, "name": "Test", "role": "elder",
		"body": "male", "look": {}, "worn": {}, "pos": at + Vector3(0.8, 0, 0), "to": at + Vector3(0.8, 0, 0), "t0": 0.0, "t1": 0.0,
		"rest_h": a.clock.hours + 99.0, "yaw": 0.0})
	t._clear_inv()
	a.debug_give_stack(1, Quality.make_stack("meat_dried", 4))
	a.debug_give_stack(1, Quality.make_stack("stick", 2))
	var inv := a.inventory(1)
	var meat_at := _addr_of(inv, "meat_dried")
	var stick_at := _addr_of(inv, "stick")
	var res := a.request_interact(1, {"kind": "entity", "id": id})
	t.check(res.get("action", "") == "open_trade" and int(res["id"]) == id, "E on one of the band opens the trade window (%s)" % str(res))
	_window(t, a, id)
	res = a.request_trade(1, id, [[stick_at, 1, Storage.selection_key(Inventory.get_slot(inv, stick_at))]], [])
	t.check(not res.get("ok", false), "they won't take what is no use to them")
	res = a.request_trade(1, id, [[meat_at, 1, Storage.selection_key(Inventory.get_slot(inv, meat_at))]], [[1, 6, Storage.selection_key(rec["stores"][1])]])
	t.check(not res.get("ok", false) and a.count_item(1, "meat_dried") == 4, "one dried meat for six dried fish is refused, nothing moves")
	res = a.request_trade(1, id, [["worn:0", 1, Storage.selection_key(Inventory.get_slot(inv, "worn:0"))]], [])
	t.check(not res.get("ok", false), "what you wear isn't on offer")
	var flint_before := a.count_item(1, "chert_nodule")
	res = a.request_trade(1, id, [[meat_at, 4, Storage.selection_key(Inventory.get_slot(inv, meat_at))]], [[0, 1, Storage.selection_key(rec["stores"][0])]])
	t.check(res.get("ok", false) and a.count_item(1, "meat_dried") == 0 and a.count_item(1, "chert_nodule") == flint_before + 1,
		"four dried meat for a flint nodule is done (%s)" % str(res))
	var got := Inventory.stacks(inv).filter(func(x): return x[1]["item"] == "chert_nodule")
	t.check(not got.is_empty() and str(((got[0][1]["state"] as Dictionary)["parts"] as Array)[0]["material"]) == "flint", "the nodule is flint, as they held it")
	var stores: Array = rec["stores"]
	t.check(int(stores[0]["count"]) == 2 and stores.any(func(x): return x["item"] == "meat_dried" and int(x["count"]) == 4),
		"their stores lose the flint and gain the meat")
	var gw := Settlements.goodwill(rec, 1)
	t.check(gw > 0.0, "giving more than they asked built goodwill (%.2f h)" % gw)
	t.check(int((rec.get("brought", {}) as Dictionary).get("meat_dried", 0)) == 4, "the band notes what players brought it")
	# Goodwill stands in for part of a later trade.
	var fish_i := -1
	for i in stores.size():
		if stores[i]["item"] == "fish_dried":
			fish_i = i
	var credit := Settlements.balance(rec, 1, [], [Inventory.piece_of(stores[fish_i], 1)], a.clock.hours)
	t.check(float(credit["credit"]) > 0.0, "standing counts toward what they ask")
	# Another player gets a share of each change (question 2266).
	a.add_player(2, at + Vector3(0, 0, 1))
	Settlements._goodwill_change(a, rec, 1, 4.0)
	var share := float(Settlements.cfg("goodwill")["share"])
	t.check(t._approx(Settlements.goodwill(rec, 2), 4.0 * share, 0.001), "another player gets a share of the goodwill")
	a.players.erase(2)
	a.entities.remove(id)
	res = a.request_trade(1, id, [], [[0, 1, Storage.selection_key(stores[0])]])
	t.check(not res.get("ok", false), "no trade once the person has gone")
	t._clear_inv()


static func _first_old_camp(t) -> Dictionary:
	for o in Camps.sites_of(t.world):
		var p: Vector3 = o["pos"]
		if bool(o.get("first", false)) and Vector2i(floori(p.x / Camps.REGION_M), floori(p.z / Camps.REGION_M)) == Vector2i.ZERO:
			return o
	return {}


## The band keeps its fire burning while its people are out, fed by them,
## and leaves it cold when they go in (Block, question 3423).
static func _fire(t, a: GameAuthority, s: Dictionary) -> void:
	for e in a.entities.typed(Settlements.TYPE):
		a.entities.remove(int(e["id"]))
	var g: Vector3 = s["pos"]
	t._stand(g + Vector3(400, 0, 0))
	Settlements.step(a, 2.0)
	var pit := Settlements.band_fire(a, s)
	t.check(not pit.is_empty() and str(pit["stage"]) == "out", "the band's fire pit is cold while no one is near (%s)" % str(pit.get("stage", "none")))
	if pit.is_empty():
		return
	var keep := float(Settlements.cfg("camp")["keep_h"])
	t._stand(g + Vector3(30, 0, 0))
	Settlements.step(a, 2.0)
	t.check(str(pit["stage"]) == "fuel" and t._approx(float(pit["burn_h"]), keep, 0.001) and float(pit["heat_v"]) > 0.0,
		"its people come out and their fire burns (%s, %.2f h of wood)" % [str(pit["stage"]), float(pit["burn_h"])])
	var wood_before := a.count_item(1, "firewood")
	pit["burn_h"] = 0.3
	Settlements.step(a, 2.0)
	t.check(t._approx(float(pit["burn_h"]), keep, 0.001) and a.count_item(1, "firewood") == wood_before, "they feed it themselves: no one's wood is used")
	pit["stage"] = "out"   # rain put it out
	pit["burn_h"] = 0.0
	Settlements.step(a, 2.0)
	t.check(str(pit["stage"]) == "out", "put out, it isn't lit again at once")
	a.clock.hours += float(Settlements.cfg("camp")["relight_h"]) + 0.01
	Settlements.step(a, 2.0)
	t.check(str(pit["stage"]) == "fuel", "but is lit again a while later")
	t._stand(g + Vector3(400, 0, 0))
	Settlements.step(a, 2.0)
	t.check(str(pit["stage"]) == "out" and float(pit["burn_h"]) == 0.0 and float(pit["heat_v"]) == 0.0, "when they go in, their fire goes cold")
	t.check(Fires.idle(pit), "and the cold pit costs nothing each minute again")


## Taking down a piece of a band's lean-to is theft: standing falls by its
## worth; the band puts the camp right when it next comes out, once a
## season (Block, question 3422).
static func _theft(t, a: GameAuthority, s: Dictionary) -> void:
	var rec := Settlements.record(a, str(s["id"]))
	rec["goodwill"] = {}
	var lean: Dictionary = SettlementSites.lean_tos(s)[0]
	var wall: Array = []
	for piece in Camps.whole_blocks(lean):
		if str(piece[1]) == "wall":
			wall = piece
			break
	var b: Vector3i = wall[0]
	t.check(a.world.get_block(b.x, b.y, b.z) == int(wall[2]), "the band's lean-to has its wattle wall")
	t.check(b in SettlementSites.piece_blocks(s), "and it counts as one of the band's pieces")
	t._clear_inv()
	t._stand(Vector3(b) + Vector3(0.5, 0, 0.5) - Vector3((lean["fwd"] as Vector3i)) * 1.6)
	a.players[1]["last_swing"] = -100000   # no swing left over from an earlier step in the shard
	var r := a.request_swing(1, {"kind": "voxel", "micro": b * 2, "normal": Vector3i(0, 1, 0)})
	t.check(r.get("ok", false) and a.world.get_block(b.x, b.y, b.z) == VoxelDefs.AIR, "a player can take the wall down (%s)" % str(r))
	var lost := Settlements.goodwill(rec, 1)
	t.check(lost <= -float(Settlements.cfg("camp")["theft_min_h"]) + 0.0001, "and the band holds it against them (%.2f h)" % lost)
	# A piece of a player's own, away from every band, is no one's business.
	var none := Settlements.took_piece(a, 1, b + Vector3i(500, 0, 0), {"ok": true, "item": "wattle_panel"})
	t.check(none.is_empty() and t._approx(Settlements.goodwill(rec, 1), lost, 0.0001), "taking down a piece far from any band costs nothing")
	rec.erase("mend_season")
	rec.erase("mends")
	var n := Settlements.mend(a, s, rec)
	t.check(n >= 1 and a.world.get_block(b.x, b.y, b.z) == int(wall[2]), "coming out, the band puts its camp right (%d piece)" % n)
	a.world.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	t.check(Settlements.mend(a, s, rec) == 0, "but only once a season, so a camp can't be stripped again and again")
	a.clock.hours += Calendar.season_days() * 24.0
	t.check(Settlements.mend(a, s, rec) >= 1 and a.world.get_block(b.x, b.y, b.z) == int(wall[2]), "a new season, it is put right again")
	rec["goodwill"] = {}
	t._clear_inv()


## At the season's turn, food and fuel players brought are used up and the
## band keeps half of the rest beside the new season's goods (Block,
## question 3421).
static func _season_turn(t, a: GameAuthority, s: Dictionary) -> void:
	var sid := str(s["id"])
	var rec := Settlements.record(a, sid)
	Settlements.catch_up(a, rec)
	rec["stores"] = [Quality.make_stack("meat_dried", 4), Quality.make_stack("chert_nodule", 5, [{"material": "flint", "condition": "sound"}]),
		Quality.make_stack("fish_dried", 6)]
	rec["brought"] = {"meat_dried": 4, "chert_nodule": 3}
	a.clock.hours += Calendar.season_days() * 24.0
	var sn := Settlements.season_no(a.clock.hours)
	var fresh := Settlements.season_goods(a.world.world_seed, sid, sn, Calendar.season(a.clock.hours))
	t.check(Settlements.catch_up(a, rec), "a new season")
	var meat := _count(rec["stores"], "meat_dried") - _count(fresh, "meat_dried")
	var chert := _count(rec["stores"], "chert_nodule") - _count(fresh, "chert_nodule")
	var fish := _count(rec["stores"], "fish_dried") - _count(fresh, "fish_dried")
	t.check(meat == 0 and fish == 0, "food brought or held is used up (%d meat, %d fish left over)" % [meat, fish])
	t.check(chert == 2, "half the flint players brought is kept, rounded up; their own last season's goods are not (%d)" % chert)
	t.check(int((rec["brought"] as Dictionary).get("chert_nodule", 0)) == 2 and not (rec["brought"] as Dictionary).has("meat_dried"),
		"what is kept is still the players' goods, halved again next season")
	Settlements.catch_up(a, rec)


static func _count(stacks: Array, item: String) -> int:
	var n := 0
	for st in stacks:
		if str(st["item"]) == item:
			n += int(st["count"])
	return n


## The old bark map at the first old camp marks the nearest band's fire
## (Block, question 3420).
static func _bark_map(t, a: GameAuthority, s: Dictionary) -> void:
	var old := _first_old_camp(t)
	t.check(not old.is_empty(), "the start region has its first old camp")
	if old.is_empty():
		return
	t._clear_inv()
	var camp_at: Vector3 = old["pos"]
	t._stand(camp_at + Vector3(2, 0, 0))
	var m := Quality.make_stack("map_bark")
	m["found"] = {"x": camp_at.x, "z": camp_at.z, "name": "Old camp"}
	a.give_stack(1, m)
	var got = a.inventory(1)["map"][0]
	var band_sign := {}
	if got != null:
		for sg in Maps.current_page(got).get("signs", []):
			if str(sg["icon"]) == "fire":
				band_sign = sg
	var bp: Vector3 = s["pos"]
	t.check(not band_sign.is_empty() and Vector2(float(band_sign["x"]) - bp.x, float(band_sign["z"]) - bp.z).length() < 0.01,
		"the old bark map marks the nearest band's fire as well as the old camp (%s)" % str(band_sign))
	t._clear_inv()


## Smoke over the band camps, seen from far off; up close the fire's own
## smoke takes over (Block, question 3420).
static func _smoke(t, s: Dictionary) -> void:
	var g: Vector3 = s["pos"]
	var sid := str(s["id"])
	var c := Settlements.cfg("smoke")
	var far := BandSmoke.columns_for(t.world, g + Vector3(float(c["show_m"]) * 0.6, 0, 0))
	t.check(far.any(func(x): return str(x["id"]) == sid and not bool(x["near"])), "a band's smoke shows from far off")
	var close := BandSmoke.columns_for(t.world, g + Vector3(5, 0, 0))
	t.check(close.any(func(x): return str(x["id"]) == sid and bool(x["near"])), "close in, the column stops and the fire's own smoke shows")
	t.check(not BandSmoke.columns_for(t.world, g + Vector3(float(c["show_m"]) + 50.0, 0, 0)).any(func(x): return str(x["id"]) == sid),
		"and not from beyond show_m")
	var col := BandSmoke.column(7, BandSmoke.puff_mesh())
	var rise := (col.initial_velocity_min + col.initial_velocity_max) * 0.5 * col.lifetime
	t.check(t._approx(rise, float(c["height_m"]), 1.0) and col.mesh != null,
		"a column rises about %s" % Units.length(rise))
	col.free()


static func _addr_of(inv: Dictionary, item: String) -> String:
	for addr in Inventory.addresses(inv):
		var st = Inventory.get_slot(inv, addr)
		if st != null and st["item"] == item:
			return addr
	return ""


## People come out when a player comes near and go when everyone leaves;
## a walk is one change, and where they are on it comes from the clock.
static func _people(t, a: GameAuthority, s: Dictionary) -> void:
	for e in a.entities.typed(Settlements.TYPE):
		a.entities.remove(int(e["id"]))
	var g: Vector3 = s["pos"]
	t._stand(g + Vector3(30, 0, 0))
	Settlements.step(a, 2.0)
	var people := a.entities.typed(Settlements.TYPE)
	var rec := Settlements.record(a, str(s["id"]))
	var max_near := int(Settlements.cfg("people")["max_near"])
	t.check(people.size() > 0 and people.size() == mini((rec["people"] as Array).size(), max_near),
		"the band's people come out when a player comes near (%d)" % people.size())
	var met: Dictionary = rec.get("met", {})
	t.check(met.has("1"), "the band is met once (its greeting said)")
	var e: Dictionary = people[0]
	t.check(e["sid"] == s["id"] and (e["worn"] as Dictionary).has("shirt"), "a person wears hides")
	e["rest_h"] = a.clock.hours - 0.01
	e["t1"] = a.clock.hours - 0.01
	Settlements.step(a, 2.0)
	var from: Vector3 = e["pos"]
	var to: Vector3 = e["to"]
	t.check(float(e["t1"]) > a.clock.hours or from.distance_to(to) <= 0.05, "a rested person sets off for another work spot")
	if float(e["t1"]) > a.clock.hours:
		var mid := (a.clock.hours + float(e["t1"])) * 0.5
		var p := Settlements.pos_at(e, mid)
		t.check(p.distance_to(from) > 0.01 and p.distance_to(to) > 0.01 and Settlements.walking(e, mid), "half way there at half the walk")
		t.check(Settlements.pos_at(e, float(e["t1"]) + 1.0).distance_to(to) < 0.001, "and there at the end")
		var box := Settlements.aabb_of(e)
		t.check(box.has_point(from + Vector3(0, 0.9, 0)) and box.has_point(to + Vector3(0, 0.9, 0)), "the reach box covers the walk")
	t._stand(g + Vector3(400, 0, 0))
	Settlements.step(a, 2.0)
	t.check(a.entities.typed(Settlements.TYPE).is_empty(), "they go in when everyone has left")


## Saved with the world; a co-op client can ask for a trade.
static func _save_and_coop(t, a: GameAuthority) -> void:
	var d := a.to_save()
	t.check(d.has("settlements") and (d["settlements"] as Dictionary).has("bands"), "the bands' records are saved")
	var before: Dictionary = a.settlements.duplicate(true)
	Settlements.from_save(a, JSON.parse_string(JSON.stringify(d["settlements"])))
	var same: bool = (a.settlements["bands"] as Dictionary).keys() == (before["bands"] as Dictionary).keys()
	for sid in before["bands"]:
		var r0: Dictionary = before["bands"][sid]
		var r1: Dictionary = a.settlements["bands"][sid]
		same = same and (r1["stores"] as Array).size() == (r0["stores"] as Array).size() and r1["name"] == r0["name"] \
			and t._approx(Settlements.goodwill(r1, 1), Settlements.goodwill(r0, 1), 0.0001)
	t.check(same, "and come back from the save")
	t.check(ReplicaAuthority.args_ok("request_trade", [5, [["hotbar:0", 1, "key"]], [[0, 1, "key"]]]), "a co-op client's trade goes to the host")
	t.check(not ReplicaAuthority.args_ok("request_trade", [5, "x", []]), "and only in its own form")


## A person is drawn as the player body by the people's view helper.
## The window opens the size of what it holds, its rows in view (Kyle,
## 2026-12-23: it opened thousands of pixels tall, all of it off screen).
static func _window(t, a: GameAuthority, id: int) -> void:
	var hud := Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.get_root().add_child(hud)
	var panel := TradePanel.new()
	hud.add_child(panel)
	panel.setup(a)
	panel.open_on(id)
	t.check(panel.visible and panel.size.y < 900.0,
		"the trade window opens no taller than its rows, so they show on screen (%s)" % str(panel.size))
	t.check(panel._mine.get_child_count() > 0 and panel._theirs.get_child_count() > 0, "and lists both sides")
	panel.close()
	hud.free()


static func _views(t) -> void:
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	t.get_root().add_child(ents)
	t.get_root().add_child(views)
	var clock := GameClock.new()
	views.clock = clock
	var id := ents.add({"type": Settlements.TYPE, "sid": "0,0,0", "n": 0, "name": "Test", "role": "fisher", "body": "female",
		"look": {"hair": 1}, "worn": Settlements.wear({"fur": "fox_hide"}, true), "pos": Vector3(0, 10, 0), "to": Vector3(4, 10, 0),
		"t0": clock.hours, "t1": clock.hours + 0.01, "rest_h": 0.0, "yaw": 0.0}, false)
	var node: Node3D = views._nodes.get(id)
	t.check(node != null and node.has_node("PlayerModel"), "a person is drawn as a body")
	var pv := views.system_view(PeopleViews) as PeopleViews
	t.check(not pv.is_empty(), "and the people's view keeps it to move")
	clock.hours += 0.005
	views._process_system_views(0.1)
	t.check(node.position.x > 0.5 and node.position.x < 3.5, "half way along the walk, it is drawn half way (%.2f)" % node.position.x)
	ents.remove(id)
	t.check(pv.is_empty(), "a person who goes is forgotten by the view")
	views.queue_free()
	ents.queue_free()
	clock.free()
