extends RefCounted
## Smoke checks for the walking traders (Block, 2026-12-28: "traders bring
## copper and salt"; Traders). Found and run by itself (smoke_NAME.gd).


static func run(t) -> void:
	print("-- Walking traders: the round, the pack, coming and going, trade")
	var a: GameAuthority = t.authority
	var sites := SettlementSites.sites_of(a.world)
	t.check(not sites.is_empty(), "the test world has band camps for a trader to visit")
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
	_round(t, a)
	_visit(t, a, s)
	_trade(t, a, s)
	_save(t, a)
	for type in [Traders.TYPE, Settlements.TYPE]:
		for e in a.entities.typed(type).duplicate():
			a.entities.remove(int(e["id"]))
	Settlements.put_out(a, s)
	t._clear_inv()
	a.settlements = saved_set
	a.clock.hours = saved_hours
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false


## One trader, one camp at a time, every camp of the round visited in turn.
static func _round(t, a: GameAuthority) -> void:
	var sd := a.world.world_seed
	var n := Traders._side()
	var tid := Traders.tid_of("-1,-1,0")
	t.check(tid == Traders.tid_of("%d,%d,0" % [-n, -n]) and tid != Traders.tid_of("0,0,0"), "regions left of zero have a round of their own (%s)" % tid)
	var most := 0
	var seen := {}
	for q in int(Traders._round_h()):
		var here := 0
		for i in n * n:
			var sid := "%d,%d,0" % [i % n, i / n]
			if Traders.stop(sd, sid, q + 0.5)["here"]:
				here += 1
				seen[sid] = true
		most = maxi(most, here)
	t.check(most == 1 and seen.size() == n * n, "over a round the trader is at each of %d camps, never at two at once (%d, %d)" % [n * n, seen.size(), most])
	var st := Traders.stop(sd, "0,0,0", 5.0)
	var later := Traders.stop(sd, "0,0,0", 5.0 + float(st["next_h"]) + 0.01)
	t.check(later["here"], "the hours until the next visit are right")


static func _go_to(t, a: GameAuthority, s: Dictionary) -> void:
	var g: Vector3 = s["pos"]
	t._stand(Vector3(g.x + 1.0, a.world.ground_height_at(g.x + 1.0, g.z, g.y + 2.0), g.z))


## Settlements' step for one check.
static func _tick(a: GameAuthority) -> void:
	Settlements.step(a, float(Settlements.cfg("people")["check_s"]) + 0.01)


static func _visit(t, a: GameAuthority, s: Dictionary) -> void:
	var sid := str(s["id"])
	var sd := a.world.world_seed
	_go_to(t, a, s)
	var st := Traders.stop(sd, sid, a.clock.hours)
	if st["here"]:   # start from before a visit
		a.clock.hours += float(st["leaves_h"]) + 1.0
		st = Traders.stop(sd, sid, a.clock.hours)
	a.settlements["copper"] = false
	var j: Array = a.players[1].get("journal", [])
	a.players[1]["journal"] = []
	t._clear_inv()
	t.check(Traders.news(a, sid) == "", "no word of a trader before anyone has smelted copper")
	a.clock.hours += float(st["next_h"]) + 0.05
	_tick(a)
	t.check(a.entities.typed(Traders.TYPE).is_empty(), "no trader comes before anyone has smelted copper (question 2260)")
	a.players[1]["journal"] = j
	a.settlements["copper"] = true
	var band := Settlements.record(a, sid)
	band["abandoned"] = true
	_tick(a)
	t.check(a.entities.typed(Traders.TYPE).is_empty(), "no trader stops at a camp its band has left")
	band.erase("abandoned")
	_tick(a)
	var out: Array = a.entities.typed(Traders.TYPE)
	t.check(out.size() == 1, "once copper is known the trader comes into camp (%d)" % out.size())
	if out.is_empty():
		return
	var e: Dictionary = out[0]
	t.check(Settlements.walking(e, a.clock.hours) and (e["pos"] as Vector3).distance_to(e["to"]) > 4.0, "arriving, the trader walks in (%.0f m)" % (e["pos"] as Vector3).distance_to(e["to"]))
	t.check(str((e["worn"] as Dictionary).get("back", "")) == "pack_frame", "with a pack frame on their back")
	t.check(Traders.news(a, sid).contains("is here"), "the band says the trader is here (%s)" % Traders.news(a, sid))
	_tick(a)
	t.check(a.entities.typed(Traders.TYPE).size() == 1, "one trader, not one a second")
	a.clock.hours += float(Traders.stop(sd, sid, a.clock.hours)["leaves_h"]) + 0.01
	_tick(a)
	_tick(a)
	t.check(e.has("leaving") and not Traders.interact(a, 1, int(e["id"]), e).get("ok", false), "when the stop ends the trader walks off and no longer trades")
	a.clock.hours = maxf(a.clock.hours, float(e["t1"])) + 0.01
	_tick(a)
	t.check(a.entities.typed(Traders.TYPE).is_empty(), "and is gone")
	t.check(Traders.news(a, sid).contains("days"), "the band says when to expect the next visit (%s)" % Traders.news(a, sid))


static func _trade(t, a: GameAuthority, s: Dictionary) -> void:
	var sid := str(s["id"])
	var tid := Traders.tid_of(sid)
	a.clock.hours += float(Traders.stop(a.world.world_seed, sid, a.clock.hours)["next_h"]) + 5.0
	_go_to(t, a, s)
	_tick(a)
	var out: Array = a.entities.typed(Traders.TYPE)
	t.check(out.size() == 1 and not Settlements.walking(out[0], a.clock.hours), "well into the stop the trader is already in camp")
	if out.is_empty():
		return
	var e: Dictionary = out[0]
	var rec := Traders.record(a, tid)
	var stores: Array = rec["stores"]
	t.check(_count(stores, "copper_cake") >= 2 and _count(stores, "salt") >= 6, "the pack holds copper and salt (%d, %d)" % [_count(stores, "copper_cake"), _count(stores, "salt")])
	t._stand((e["to"] as Vector3) + Vector3(0.8, 0, 0))
	t._clear_inv()
	a.debug_give_stack(1, Quality.make_stack("wolf_fur", 12))
	var res := a.request_interact(1, {"kind": "entity", "id": int(e["id"])})
	t.check(res.get("action", "") == "open_trade", "E on the trader opens the trade window (%s)" % str(res))
	var panel := TradePanel.new()
	t.get_root().add_child(panel)
	panel.setup(a)
	panel.open_on(int(e["id"]))
	t.check(panel.visible and panel._theirs.get_child_count() == stores.size(), "the window lists the pack")
	panel.close()
	panel.free()
	var ci := -1
	for i in stores.size():
		if str(stores[i]["item"]) == "copper_cake":
			ci = i
	var had := _count(stores, "copper_cake")
	var inv := a.inventory(1)
	var furs: Array = []
	for addr in Inventory.addresses(inv):
		var st = Inventory.get_slot(inv, addr)
		if st != null and str(st["item"]) == "wolf_fur":
			furs.append([addr, int(st["count"]), Storage.selection_key(st)])
	res = a.request_trade(1, int(e["id"]), [], [[ci, 1, Storage.selection_key(stores[ci])]])
	t.check(not res.get("ok", false), "an ingot for nothing is refused")
	# The fewest furs that buy one, as the balance bar would show it.
	var need_n := 0
	var offer: Array = []
	for k in range(1, a.count_item(1, "wolf_fur") + 1):
		offer = []
		var left := k
		for f in furs:
			var n := mini(left, int(f[1]))
			if n > 0:
				offer.append([f[0], n, f[2]])
				left -= n
		var pieces: Array = offer.map(func(f): return Inventory.piece_of(Inventory.get_slot(inv, f[0]), f[1]))
		if Settlements.balance(rec, 1, pieces, [Inventory.piece_of(stores[ci], 1)], a.clock.hours)["ok"]:
			need_n = k
			break
	furs = offer
	res = a.request_trade(1, int(e["id"]), furs, [[ci, 1, Storage.selection_key(stores[ci])]])
	t.check(res.get("ok", false) and a.count_item(1, "copper_cake") == 1 and _count(rec["stores"], "copper_cake") == had - 1,
		"%d wolf furs buy a copper ingot (%s)" % [need_n, str(res)])
	t.check((rec["goodwill"] as Dictionary).has("1") and not Settlements.record(a, sid).get("goodwill", {}).has("1"), "standing with the trader is the trader's own, not the band's")
	a.clock.hours += Traders._round_h()
	t.check(Traders.catch_up(a, rec) and _count(rec["stores"], "wolf_fur") == 0 and (rec["goodwill"] as Dictionary).has("1"),
		"a new round brings a fresh pack; the trader remembers you")


static func _save(t, a: GameAuthority) -> void:
	var was := JSON.stringify(a.settlements["traders"])
	var kept := Settlements.to_save(a)
	a.settlements = {}
	Settlements.from_save(a, kept)
	t.check(JSON.stringify(a.settlements.get("traders", {})) == was, "traders are saved and sent to clients with the bands' records")


static func _count(stores: Array, item: String) -> int:
	var n := 0
	for st in stores:
		if str(st["item"]) == item:
			n += int(st["count"])
	return n
