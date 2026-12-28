extends RefCounted
## Smoke checks for the copper village smith (Block, 2026-12-28: "a smith
## casts and mends your tools"; Smithies, SmithySites). Found and run by
## itself (smoke_NAME.gd).


static func run(t) -> void:
	print("-- The copper smith: which camp, the smithy, casting, mending, pieces kept safe")
	var a: GameAuthority = t.authority
	var sites := SettlementSites.sites_of(a.world)
	t.check(not sites.is_empty(), "the test world has band camps for a smith")
	if sites.is_empty():
		return
	var s: Dictionary = sites[0]
	for x in sites:
		if x.get("first", false):
			s = x
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_hours := a.clock.hours
	var saved_set: Dictionary = a.settlements.duplicate(true)
	a.survival_frozen = true
	a.settlements = {}
	t._clear_inv()
	_people_in(a)
	_where(t, a, sites)
	var e := _smithy(t, a, s)
	if not e.is_empty():
		_cast(t, a, s, e)
		_mend(t, a, s, e)
		_arsenical(t, a, s, e)
		_window(t, a, s, e)
		_kept(t, a, s, e)
	_people_in(a)
	Settlements.put_out(a, s)
	t._clear_inv()
	a.settlements = saved_set
	a.clock.hours = saved_hours
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false


static func _people_in(a: GameAuthority) -> void:
	for type in [Traders.TYPE, Settlements.TYPE]:
		for e in a.entities.typed(type).duplicate():
			a.entities.remove(int(e["id"]))


static func _tick(a: GameAuthority) -> void:
	Settlements.step(a, float(Settlements.cfg("people")["check_s"]) + 0.01)


## The first smith's camp lies the asked distance from where copper was known.
static func _where(t, a: GameAuthority, sites: Array) -> void:
	var others: Dictionary = a.players   # earlier steps leave castings in a journal or a pack
	var me: Dictionary = others[1]
	var j: Array = me.get("journal", [])
	me["journal"] = []
	a.players = {1: me}
	Smithies.settle_first(a)
	t.check(not a.settlements.has(Smithies.FIRST), "no smith before anyone has smelted copper")
	a.players = others
	me["journal"] = j
	a.settlements["copper"] = true
	var g: Vector3 = sites[0]["pos"]
	var span: Array = Smithies.cfg()["from_m"]
	a.settlements[Smithies.FROM] = g + Vector3(float(span[0]) + 40.0, 0, 0)
	Smithies.settle_first(a)
	var sid := str(a.settlements.get(Smithies.FIRST, ""))
	var at := SettlementSites.site(a.world, sid)
	var d := 0.0
	if not at.is_empty():
		d = Vector2(at["pos"].x - g.x - float(span[0]) - 40.0, at["pos"].z - g.z).length()
	t.check(d >= float(span[0]) and d <= float(span[1]), "the first smith's camp is %.0f m from the first copper" % d)
	for x in sites:
		if str(x["id"]) != sid:
			var said := Smithies.news(a, str(x["id"]))
			t.check(said.contains("copper smith works at"), "another camp's people say where: %s" % said)
			break
	a.settlements[Smithies.FROM] = g
	a.settlements.erase(Smithies.FIRST)
	a.set_meta("smith_sites", -1)


## The smith joins camp `s` and the smithy goes up. Returns the smith.
static func _smithy(t, a: GameAuthority, s: Dictionary) -> Dictionary:
	var sid := str(s["id"])
	var g: Vector3 = s["pos"]
	a.settlements[Smithies.FIRST] = sid
	var before := (Settlements.record(a, sid)["people"] as Array).size()
	t._stand(Vector3(g.x + 1.0, a.world.ground_height_at(g.x + 1.0, g.z, g.y + 2.0), g.z))
	_tick(a)
	var rec := Settlements.record(a, sid)
	t.check((rec["people"] as Array).size() == before + 1 and Smithies.has_smith(rec), "the smith joins the band (%d people)" % (before + 1))
	var e := {}
	for x in a.entities.typed(Settlements.TYPE):
		if Smithies.is_smith(x):
			e = x
	t.check(not e.is_empty() and str((e["worn"] as Dictionary)["shirt"]) == "smith_tunic", "and is out in the leather apron")
	t.check(rec.has("smithy"), "a smithy stands at the camp")
	if e.is_empty() or not rec.has("smithy"):
		return {}
	var sm: Dictionary = rec["smithy"]
	var missing := 0
	var loose := 0
	for piece in SmithySites.pieces(sm):
		var b: Vector3i = piece[0]
		var st := a.world.get_block(b.x, b.y, b.z)
		if st != int(piece[2]):
			missing += 1
		elif str(piece[1]) == "roof" and BlockRegistry.type_name(st) == "thatch_roof" and not Roofs.held(a.world, b, st, Vector3i(0, -1, 0)):
			loose += 1
	t.check(missing == 0 and loose == 0, "every piece of the shed stands and is held (%d missing, %d loose)" % [missing, loose])
	var fu := Smithies.furnace_of(a, rec)
	t.check(not fu.is_empty() and Furnace.has_tuyere(fu) and str(fu["stage"]) in Fires.BURNING, "the furnace burns")
	var n := 0
	for x in a.entities.within_xz(SmithySites.at(sm, 0.0, 1.0), 6.0, ["fire", "anvil", "storage", PotBellows.TYPE]):
		if x.has("smithy"):
			n += 1
			t._stand((x["pos"] as Vector3) + Vector3(0.9, 0, 0))
			var tg := {"kind": "entity", "id": int(x["id"])}
			t.check(not a.request_interact(1, tg).get("ok", false) and not a.request_take_up(1, tg).get("ok", false), "the smith's %s can't be carried off" % x["type"])
	t.check(n == 4, "furnace, bellows, anvil and charcoal (%d)" % n)
	_tick(a)
	t.check(a.entities.typed(Settlements.TYPE).size() <= before + 1, "one smith, not one a second")
	return e


static func _stand_by(t, a: GameAuthority, e: Dictionary) -> void:
	t._stand(Settlements.pos_at(e, a.clock.hours) + Vector3(0.6, 0, 0))


## Everything the player holds that the band wants, as an offer.
static func _all_goods(a: GameAuthority, item: String) -> Array:
	var out: Array = []
	var inv := a.inventory(1)
	for addr in Inventory.addresses(inv):
		var st = Inventory.get_slot(inv, addr)
		if st != null and str(st["item"]) == item:
			out.append([addr, int(st["count"]), Storage.selection_key(st)])
	return out


static func _cast(t, a: GameAuthority, s: Dictionary, e: Dictionary) -> void:
	var id := int(e["id"])
	var rec := Settlements.record(a, str(s["id"]))
	_stand_by(t, a, e)
	t._clear_inv()
	a.debug_give_stack(1, Quality.make_stack("wolf_fur", 12))
	var res := a.request_smith_order(1, id, "cast", "copper_axe", "", _all_goods(a, "wolf_fur"))
	t.check(not res.get("ok", false), "no copper, no axe")
	a.debug_give_stack(1, Quality.make_stack("copper_cake", 2))
	res = a.request_smith_order(1, id, "cast", "copper_axe", "", [])
	t.check(not res.get("ok", false) and a.count_item(1, "copper_cake") == 2, "copper alone doesn't pay for the work, and is kept")
	res = a.request_smith_order(1, id, "cast", "bronze_sickle", "", _all_goods(a, "wolf_fur"))
	t.check(not res.get("ok", false), "the smith casts only copper tools")
	res = a.request_smith_order(1, id, "cast", "copper_axe", "", _all_goods(a, "wolf_fur"))
	t.check(res.get("ok", false) and a.count_item(1, "copper_cake") == 1 and a.count_item(1, "wolf_fur") == 0, "an ingot and furs order an axe (%s)" % str(res))
	t.check(Settlements.goodwill(rec, 1) > 0.0, "furs beyond the price are remembered")
	res = a.request_smith_order(1, id, "cast", "copper_axe", "", [])
	t.check(not res.get("ok", false) and a.count_item(1, "copper_cake") == 1, "one piece at a time")
	a.request_interact(1, {"kind": "entity", "id": id})
	t.check(a.count_item(1, "copper_axe") == 0, "it isn't ready at once")
	a.clock.hours += float(Smithies.cfg()["wait_h"]["cast"]) + 0.1
	_stand_by(t, a, e)
	res = a.request_interact(1, {"kind": "entity", "id": id})
	t.check(a.count_item(1, "copper_axe") == 1 and res.get("action", "") == "open_trade", "later E on the smith hands it over")
	a.request_interact(1, {"kind": "entity", "id": id})
	t.check(a.count_item(1, "copper_axe") == 1, "once")
	var axe := {}
	for pair in Inventory.stacks(a.inventory(1)):
		if str(pair[1]["item"]) == "copper_axe":
			axe = pair[1]
	t.check(absf(float(axe["q"]) - float(Smithies.cfg()["quality"])) < 1.0 and Durability.fraction(axe) > 0.99, "of the smith's own quality, new (%.0f)" % float(axe["q"]))


static func _mend(t, a: GameAuthority, s: Dictionary, e: Dictionary) -> void:
	var id := int(e["id"])
	var rec := Settlements.record(a, str(s["id"]))
	(rec["goodwill"] as Dictionary).clear()
	t._clear_inv()
	var poor := Quality.make_stack("copper_knife", 1, [{"q": 20.0}, {"q": 30.0}, {"q": 30.0}])
	poor["dur"] = 5
	a.debug_give_stack(1, poor)
	t.check(ProgressHints.worn_copper(a.inventory(1)), "the tips know a worn copper tool")
	a.debug_give_stack(1, Quality.make_stack("wolf_fur", 12))
	_stand_by(t, a, e)
	var o: Dictionary = Smithies.offers(a.inventory(1))[0]
	t.check(o["kind"] == "mend" and float(o["work_h"]) > 0.0 and float(o["work_h"]) < Smithies.work_h("cast", "copper_knife"), "a worn poor knife can be mended for less than a new one (%.1f h)" % float(o["work_h"]))
	var res := a.request_smith_order(1, id, "mend", str(o["what"]), "stale", _all_goods(a, "wolf_fur"))
	t.check(not res.get("ok", false) and a.count_item(1, "copper_knife") == 1, "not when the knife isn't the one shown")
	res = a.request_smith_order(1, id, "mend", str(o["what"]), str(o["key"]), _all_goods(a, "wolf_fur"))
	t.check(res.get("ok", false) and a.count_item(1, "copper_knife") == 0, "the smith takes it in (%s)" % str(res))
	a.clock.hours += float(Smithies.cfg()["wait_h"]["mend"]) + 0.1
	_stand_by(t, a, e)
	a.request_interact(1, {"kind": "entity", "id": id})
	var knife := {}
	for pair in Inventory.stacks(a.inventory(1)):
		if str(pair[1]["item"]) == "copper_knife":
			knife = pair[1]
	t.check(not knife.is_empty() and float(knife["q"]) >= float(Smithies.cfg()["quality"]) - 1.0 and Durability.fraction(knife) > 0.99, "it comes back like new and better made (%s)" % str(knife.get("q")))
	t.check(Smithies.mended_piece(knife).is_empty(), "and there is nothing more to do for it")
	var fine := Quality.make_stack("copper_axe", 1, [{"q": 90.0}, {"q": 90.0}, {"q": 90.0}])
	fine["dur"] = 3
	t.check(float(Smithies.mended_piece(fine)["q"]) >= float(fine["q"]) - 0.01, "mending never makes a fine tool poorer")
	var bronze := Quality.make_stack("copper_axe", 1, [{"material": "bronze"}])
	bronze["dur"] = 3
	t.check(Smithies.mended_piece(bronze).is_empty(), "a copper smith doesn't take bronze")


## Arsenical copper (question 107904): cast and mended like copper, never
## mixed with it, keeping its arsenic.
static func _arsenical(t, a: GameAuthority, s: Dictionary, e: Dictionary) -> void:
	var id := int(e["id"])
	var rec := Settlements.record(a, str(s["id"]))
	var hard := Arsenic.metal()
	(rec["goodwill"] as Dictionary).clear()
	(rec.get("orders", {}) as Dictionary).clear()
	rec["stores"] = [Quality.make_stack("salt", 3)]   # the furs of the orders before have been used up
	t._clear_inv()
	a.debug_give_stack(1, Quality.make_stack("copper_cake", 1))
	t.check(Smithies.offers(a.inventory(1)).all(func(o: Dictionary) -> bool: return o["key"] == ""), "no arsenical tools are offered to someone with none of it")
	var ingot := Quality.make_stack("copper_cake", 1, [{"material": hard}])
	ingot["arsenic"] = 0.04
	a.debug_give_stack(1, ingot)
	a.debug_give_stack(1, Quality.make_stack("wolf_fur", 12))
	_stand_by(t, a, e)
	var both := Smithies.offers(a.inventory(1)).filter(func(o: Dictionary) -> bool: return o["what"] == "copper_axe")
	t.check(both.size() == 2 and both[1]["key"] == hard and both[1]["ok"] and str(both[1]["note"]).contains("arsenical"), "an arsenical axe is offered beside the plain one (%s)" % str(both.map(func(o: Dictionary) -> String: return str(o["note"]))))
	var res := a.request_smith_order(1, id, "cast", "copper_axe", "bronze", _all_goods(a, "wolf_fur"))
	t.check(not res.get("ok", false), "the smith still casts no bronze")
	res = a.request_smith_order(1, id, "cast", "copper_axe", hard, _all_goods(a, "wolf_fur"))
	var out: Dictionary = Smithies.order_of(rec, 1).get("out", {})
	t.check(res.get("ok", false) and not out.is_empty() and str(out["state"]["parts"][0]["material"]) == hard and absf(float(out.get("arsenic", 0.0)) - 0.04) < 0.0001,
		"an arsenical axe is ordered and keeps its arsenic (%s)" % str(res))
	if out.is_empty():
		return
	var left: Array = []
	for pair in Inventory.stacks(a.inventory(1)):
		if str(pair[1]["item"]) == "copper_cake":
			left.append(str(pair[1]["state"]["parts"][0]["material"]))
	t.check(left == ["copper"], "the arsenical ingot went in, the plain one stays (%s)" % str(left))
	t.check(float(out["state"]["parts"][0]["q"]) > float(Smithies.cfg()["quality"]), "well mixed, it casts a little better than copper")
	t.check(float(Smithies.cast_piece("copper_axe", hard, 0.08)["q"]) < float(Smithies.cast_piece("copper_axe")["q"]), "and brittle with too much arsenic")
	(rec["orders"] as Dictionary).clear()
	t._clear_inv()
	var worn: Dictionary = out.duplicate(true)
	worn["dur"] = 5
	var back := Smithies.mended_piece(worn)
	t.check(not back.is_empty() and str(back["state"]["parts"][0]["material"]) == hard and absf(float(back["arsenic"]) - 0.04) < 0.0001 and Durability.fraction(back) > 0.99,
		"a worn arsenical axe is mended, still arsenical")


## The trade window offers the smith's work and orders it.
static func _window(t, a: GameAuthority, s: Dictionary, e: Dictionary) -> void:
	var rec := Settlements.record(a, str(s["id"]))
	rec["stores"] = [Quality.make_stack("salt", 3)]   # the furs of the orders before have been used up
	(rec["goodwill"] as Dictionary).clear()
	t._clear_inv()
	a.debug_give_stack(1, Quality.make_stack("copper_cake", 1))
	a.debug_give_stack(1, Quality.make_stack("wolf_fur", 12))
	_stand_by(t, a, e)
	var panel := TradePanel.new()
	t.get_root().add_child(panel)
	panel.setup(a)
	panel.open_on(int(e["id"]))
	t.check(panel.visible and panel._theirs.get_child_count() == Smithies.casts().size() + (rec["stores"] as Array).size() + 1, "the window says how to order, lists what the smith can cast, then their goods (%d)" % panel._theirs.get_child_count())
	for o in Smithies.offers(a.inventory(1)):
		if o["what"] == "copper_pick":
			panel._work = o
	panel.refresh()
	t.check(panel._trade_btn.text == "Order" and panel._trade_btn.disabled, "a pick for nothing is no fair order")
	for g in _all_goods(a, "wolf_fur"):
		panel._choose(panel._give, g[0], g[2], g[1])
	t.check(not panel._trade_btn.disabled, "with furs it is")
	for g in _all_goods(a, "copper_cake"):
		panel._choose(panel._give, g[0], g[2], g[1])
	t.check(panel._work.is_empty(), "the ingot can't pay for the work and be the metal too")
	panel._clear_offer()
	for o in Smithies.offers(a.inventory(1)):
		if o["what"] == "copper_pick":
			panel._work = o
	for g in _all_goods(a, "wolf_fur"):
		panel._choose(panel._give, g[0], g[2], g[1])
	panel._do_trade()
	t.check(str(Smithies.order_of(rec, 1).get("kind", "")) == "cast" and panel._work.is_empty(), "Order leaves the order")
	panel.close()
	panel.free()


## Orders are saved, and a piece outlasts its smith.
static func _kept(t, a: GameAuthority, s: Dictionary, e: Dictionary) -> void:
	var sid := str(s["id"])
	var back: Dictionary = bytes_to_var(var_to_bytes(Settlements.to_save(a)))
	t.check(str(back["bands"][sid]["orders"]["1"]["out"]["item"]) == "copper_pick" and back["bands"][sid]["smithy"]["o"] is Vector3i, "the order and the smithy are saved")
	t.check(ReplicaAuthority.FORWARDED.has("request_smith_order"), "a co-op player's order goes to the host")
	var rec := Settlements.record(a, sid)
	var sm: Dictionary = rec["smithy"]
	var post: Vector3i = SmithySites.pieces(sm)[0][0]
	var was := Settlements.goodwill(rec, 1)
	a.world.set_block(post.x, post.y, post.z, VoxelDefs.AIR)
	Settlements.took_piece(a, 1, post, {"item": "wooden_post", "count": 1})
	t.check(Settlements.goodwill(rec, 1) < was and TraderAnger.is_angry(rec, 1), "taking the smithy apart is theft")
	rec.erase("anger")
	t.check(SmithySites.put_back(a, sm) == 1, "the band puts the piece back")
	for i in range((rec["people"] as Array).size() - 1, -1, -1):
		if str(rec["people"][i]["role"]) == Smithies.ROLE:
			(rec["people"] as Array).remove_at(i)
	a.entities.remove(int(e["id"]))
	Smithies.ready_camp(a, s, rec)
	var lying := 0
	for x in a.entities.within_xz(SmithySites.at(sm, 0.1, 2.0), 1.0, ["item"]):
		if str(x.get("item", "")) == "copper_pick":
			lying += 1
			a.entities.remove(int(x["id"]))
	t.check(lying == 1 and not rec.has("orders"), "the smith gone, the finished pick lies where the anvil stood")
	t.check(rec.has("old_smithy") and SmithySites.near(rec, SmithySites.at(sm, 0.0, 2.0)) and not SmithySites.near(rec, SmithySites.at(sm, 0.0, -12.0)),
		"the empty shed is remembered, so no lean-to goes up through it")
	Settlements.put_out(a, s)
	t.check(not SettlementGrowth._player_occupies(a, s, rec), "what the smith left doesn't count as a player living there")
	for x in a.entities.within_xz(SmithySites.at(sm, 0.0, 1.0), 6.0, ["fire", "anvil", "storage", PotBellows.TYPE]):
		if x.has("smithy"):
			t.check(Smithies.hands_off(a, 1, x).is_empty(), "what is left of the smithy (%s) is anyone's" % x["type"])
			a.entities.remove(int(x["id"]))
	for piece in SmithySites.pieces(sm):
		a.world.set_block(piece[0].x, piece[0].y, piece[0].z, VoxelDefs.AIR)
