class_name Smithies
extends RefCounted
## The copper village smith (Block, 2026-12-28: "a smith casts and mends your
## tools"; docs/roadmap/traders-and-smiths.md, questions 107001 to 107003).
## They work arsenical copper too (Block, question 107904): the two metals are
## never mixed, and a piece keeps its arsenic.
##
## A band has a smith when one of its people has the role "smith": the first
## one joins the nearest camp from_m away from where copper was first smelted
## (`settle_first`), later ones join bands that players keep fed (settlement
## growth). The smithy (SmithySites) goes up between two visits.
##
## An order: a player brings the copper for a new tool, or a worn or poor
## copper tool, and pays for the hours of work in goods on the trade window's
## balance bar, where good standing counts as in any trade. The piece is ready
## some hours later and waits for that player: rec["orders"][pid] =
## {"kind": "cast" or "mend", "out": the finished stack, "ready_h": hour}, one
## at a time for each player. If the smith is gone when they come back, it
## lies at the camp (`leave_behind`), so nothing handed over is ever lost.
## Numbers in data/trade.json "smith".

const ROLE := "smith"
const FIRST := "first_smith"       # a.settlements: the first smith's band id
const FROM := "smith_from"         # a.settlements: where copper was first known


static func cfg() -> Dictionary:
	return Settlements.cfg("smith")


static func casts() -> Dictionary:
	return cfg().get("casts", {})


static func validate(errors: Array[String]) -> void:
	var c := cfg()
	if c.is_empty():
		return
	if (c.get("from_m", []) as Array).size() != 2:
		errors.append("trade.json smith: from_m needs [nearest, farthest]")
	for id in casts():
		if not GameData.has_item(str(id)) or (GameData.item(str(id)).get("parts", []) as Array).is_empty():
			errors.append("trade.json smith casts: '%s' is no item with parts" % id)
		var d: Dictionary = casts()[id]
		if float(d.get("kg", 0.0)) <= 0.0 or float(d.get("work_h", 0.0)) <= 0.0:
			errors.append("trade.json smith casts: '%s' needs kg and work_h above 0" % id)
	for id in c.get("metal", {}):
		if not GameData.has_item(str(id)) or float(c["metal"][id]) <= 0.0:
			errors.append("trade.json smith metal: '%s' needs to be an item with kg above 0" % id)
	for slot in c.get("wear", {}):
		if not GameData.has_item(str(c["wear"][slot])):
			errors.append("trade.json smith wear: unknown item '%s'" % c["wear"][slot])


# --- who has a smith ---------------------------------------------------------------

static func has_smith(rec: Dictionary) -> bool:
	for p in rec.get("people", []):
		if str((p as Dictionary).get("role", "")) == ROLE:
			return true
	return false


static func is_smith(e: Dictionary) -> bool:
	return str(e.get("type", "")) == Settlements.TYPE and str(e.get("role", "")) == ROLE


## Once copper is known, choose the first smith's camp (host, once a second
## until there is one): the nearest known camp from_m away from the player who
## had the copper. While none is known yet, it is asked again as land is made.
static func settle_first(a: GameAuthority) -> void:
	if cfg().is_empty() or a.settlements.has(FIRST) or not Settlements.copper_known(a):
		return
	if not a.settlements.has(FROM):
		if a.players.is_empty():
			return
		a.settlements[FROM] = a.players[a.players.keys().min()]["pos"]
	var sites := SettlementSites.sites_of(a.world)
	if int(a.get_meta("smith_sites", -1)) == sites.size():
		return
	a.set_meta("smith_sites", sites.size())
	var from: Vector3 = a.settlements[FROM]
	var span: Array = cfg().get("from_m", [500.0, 1000.0])
	var best := ""
	var least := INF
	for s in sites:
		if SettlementGrowth.is_abandoned(Settlements.bands(a).get(str(s["id"]), {})):
			continue
		var g: Vector3 = s["pos"]
		var d := Vector2(g.x - from.x, g.z - from.z).length()
		if d >= float(span[0]) and d <= float(span[1]) and d < least:
			least = d
			best = str(s["id"])
	if best == "":
		return
	a.settlements[FIRST] = best
	a.remove_meta("smith_sites")


## The first smith joins their band, as its people are about to come out.
static func _join(a: GameAuthority, rec: Dictionary) -> void:
	if str(a.settlements.get(FIRST, "")) != str(rec["sid"]) or bool(rec.get("smith_came", false)):
		return
	rec["smith_came"] = true
	if has_smith(rec):
		return
	var one: Dictionary = Settlements.make_record(a.world.world_seed, "smith:%s" % rec["sid"])["people"][0]
	one["role"] = ROLE
	(rec["people"] as Array).insert(mini(1, (rec["people"] as Array).size()), one)   # after the one the band is named for, so always among those drawn


## Before band `rec`'s people come out (host, Settlements.step): the smith
## joins, and the smithy is put up or put right.
static func ready_camp(a: GameAuthority, s: Dictionary, rec: Dictionary) -> void:
	if cfg().is_empty():
		return
	_join(a, rec)
	if not has_smith(rec):
		leave_behind(a, s, rec)
		return
	if rec.has("smithy"):
		var sn := Settlements.season_no(a.clock.hours)
		if int(rec.get("smithy_mended", -1)) != sn and not rec.has("anger") and SmithySites.put_back(a, rec["smithy"]) > 0:
			rec["smithy_mended"] = sn   # as their lean-tos: at most once a season (question 3422)
		return
	var sm := SmithySites.find_place(a, s)
	if sm.is_empty():
		return   # no room this time: the smith works by the fire, and looks again next visit
	SmithySites.build(a, s, sm)
	rec["smithy"] = sm


## A smith comes out in the apron and keeps to the bench (Settlements._come_out).
static func dress(rec: Dictionary, e: Dictionary) -> void:
	if not is_smith(e):
		return
	(e["worn"] as Dictionary).merge(cfg().get("wear", {}), true)
	if rec.has("smithy"):
		e["spots"] = SmithySites.bench(rec["smithy"])
		var first: Array = e["spots"][0]
		e["pos"] = first[0]
		e["to"] = first[0]
		e["face"] = Settlements._face(first[0], first[1])
		e["yaw"] = e["face"]
		e["fire"] = Vector3.INF   # works standing, not sitting by the furnace


## The furnace burns while the band is out (host, once a second) and goes cold
## when they have gone in.
static func furnace_of(a: GameAuthority, rec: Dictionary) -> Dictionary:
	if not rec.has("smithy"):
		return {}
	for e in a.entities.within_xz(SmithySites.at(rec["smithy"], 1.0, -float(SmithySites.FURNACE)), 0.8, ["fire"]):
		if str(e.get("smithy", "")) == str(rec["sid"]):
			return e
	return {}


## Is `e` part of a smithy still in use? Then it stays where it is: a refusal
## for player pid, else {}.
static func hands_off(a: GameAuthority, pid: int, e: Dictionary) -> Dictionary:
	if not e.has("smithy"):
		return {}
	if not a is ReplicaAuthority:
		var rec: Dictionary = Settlements.bands(a).get(str(e["smithy"]), {})
		if not has_smith(rec) or not rec.has("smithy") or SmithySites.at(rec["smithy"], 0.0, 1.0).distance_to(e["pos"]) > 8.0:
			return {}   # the smith has moved on: what is left is anyone's
	return a._fail(pid, "That is the smith's, and in use. Press E by the smith to have a tool cast or mended.")


## What a band's people say of the smith to a player at camp `sid`.
static func news(a: GameAuthority, sid: String) -> String:
	var at := str(a.settlements.get(FIRST, ""))
	if at == "":
		return ""
	var here := SettlementSites.site(a.world, sid)
	var there := SettlementSites.site(a.world, at)
	if at == sid or here.is_empty() or there.is_empty():
		return ""
	var d: Vector3 = there["pos"] - (here["pos"] as Vector3)
	var rec := Settlements.record(a, at)
	return "A copper smith works at %s's camp, about %s to the %s." % [str(rec["name"]).trim_suffix("'s band"),
		Units.length(snappedf(Vector2(d.x, d.z).length(), 50.0), 0), ProgressHints.direction_word(here["pos"], Vector2(there["pos"].x, there["pos"].z))]


# --- what the smith does -----------------------------------------------------------

## The metal of a tool's or ingot's working part ("" for anything else).
static func _metal(st: Dictionary) -> String:
	var parts: Array = (st.get("state", {}) as Dictionary).get("parts", [])
	if parts.is_empty():
		return str(cfg().get("plain_metal", "copper"))   # nuggets have no parts
	return str((parts[0] as Dictionary).get("material", ""))


## The metals the smith works: plain copper and arsenical copper. Tin bronze
## and iron are left alone.
static func works(metal: String) -> bool:
	return metal == "copper" or metal == Arsenic.metal()


## Kilos of `metal` in one of `st` the smith can melt, 0 for anything else.
static func copper_kg(st: Dictionary, metal := "copper") -> float:
	var kg := float((cfg().get("metal", {}) as Dictionary).get(str(st["item"]), 0.0))
	return kg if kg > 0.0 and _metal(st) == metal else 0.0


## The slots player `inv` would hand over for `kg` of `metal`, big pieces
## first: [[address, count], ...], or [] when they haven't enough.
static func copper_slots(inv: Dictionary, kg: float, metal := "copper") -> Array:
	var have: Array = []
	for addr in Inventory.addresses(inv):
		var st = Inventory.get_slot(inv, addr)
		if st != null and Inventory.area_of(addr) in Settlements.TRADE_AREAS and copper_kg(st, metal) > 0.0:
			have.append([copper_kg(st, metal), addr, int(st["count"])])
	have.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]) if x[0] != y[0] else str(x[1]) < str(y[1]))
	var out: Array = []
	var left := kg
	for h in have:
		if left <= 0.0001:
			break
		var n := mini(int(h[2]), ceili(left / float(h[0]) - 0.0001))
		out.append([h[1], n])
		left -= n * float(h[0])
	return out if left <= 0.0001 else []


## The arsenic share, by weight, of the arsenical copper in `slots`
## (copper_slots' form); 0 for none.
static func arsenic_in(inv: Dictionary, slots: Array) -> float:
	var kg := 0.0
	var ars := 0.0
	for h in slots:
		var st: Dictionary = Inventory.get_slot(inv, str(h[0]))
		var m := copper_kg(st, Arsenic.metal()) * int(h[1])
		kg += m
		ars += m * Arsenic.in_stock(st)
	return 0.0 if kg <= 0.0 else ars / kg


## The quality of the smith's own work in `metal`: arsenical copper casts
## better or worse by its arsenic, as in your own crucible.
static func smith_q(metal := "copper", arsenic := 0.0) -> float:
	var q := float(cfg().get("quality", 65.0))
	return clampf(q * Arsenic.quality_mult(arsenic), 1.0, 100.0) if metal == Arsenic.metal() else q


## A tool as the smith makes it, new and of the smith's own quality, its
## metal part in `metal`.
static func cast_piece(item_id: String, metal := "copper", arsenic := 0.0) -> Dictionary:
	var choices: Array = []
	for pd in GameData.item(item_id).get("parts", []):
		var ch := {"q": float(cfg().get("quality", 65.0))}
		if choices.is_empty() and metal == Arsenic.metal():
			ch = {"q": smith_q(metal, arsenic), "material": metal}
		choices.append(ch)
	var out := Quality.make_stack(item_id, 1, choices)
	if metal == Arsenic.metal():
		out["arsenic"] = arsenic
	return out


## Tool `st` as it comes back from the smith: like new, and no part poorer
## than the smith's own work. {} when it isn't a copper or arsenical copper
## tool the smith knows, or there is nothing to better.
static func mended_piece(st: Dictionary) -> Dictionary:
	var metal := _metal(st)
	if not casts().has(str(st["item"])) or not works(metal):
		return {}
	var out := st.duplicate(true)
	var state: Dictionary = out.get("state", {})
	var calc: Array = []
	for p in state.get("parts", []):
		# The metal part, first, is only as good as the smith can make that metal.
		var least := smith_q(metal, Arsenic.in_stock(st)) if calc.is_empty() else float(cfg().get("quality", 65.0))
		p["q"] = maxf(float(p["q"]), least)
		calc.append({"q": p["q"], "weight": float(p["weight"])})
	var q := float(Quality.compute(calc, state.get("mods", []), str(state.get("stage", GameData.item(str(st["item"]))["stage"])))["final"])
	out["q"] = maxf(float(st.get("q", 0.0)), q)
	out.erase("wear_acc")
	# The smith anneals it and hammers the edge up afresh, so the blows it had
	# taken no longer count toward growing brittle (ColdWork).
	out.erase("work")
	var brittle := false
	for p in state.get("parts", []):
		if str(p.get("condition", "")) == "brittle":
			p["condition"] = "work_hardened"
			brittle = true
	Durability.init(out)
	var worn := int(st.get("dur", 0)) < Durability.max_of(st)
	return out if worn or brittle or float(out["q"]) > float(st.get("q", 0.0)) + 0.5 else {}


## Hours of work in an order. Mending costs more the more worn or the poorer
## the piece is, up to mend_share of casting it anew.
static func work_h(kind: String, item_id: String, st := {}) -> float:
	var full := float((casts().get(item_id, {}) as Dictionary).get("work_h", 0.0))
	if kind == "cast":
		return full
	var better := mended_piece(st)
	if better.is_empty():
		return 0.0
	var wear := 1.0 - Durability.fraction(st)
	var gain := (float(better["q"]) - float(st.get("q", 0.0))) / maxf(1.0, float(cfg().get("quality", 65.0)))
	return full * float(cfg().get("mend_share", 0.6)) * clampf(maxf(wear, gain) + 0.25, 0.0, 1.0)


## What the smith can do for player pid now, for the trade window: [{"kind",
## "what": item id or inventory address, "key": the tool's snapshot, or for
## casting the metal ("" plain copper), "st": how it comes back, "work_h",
## "note", "ok": the metal is there}, ...], tools they could have mended first.
## Arsenical copper tools are offered only while the player carries some.
static func offers(inv: Dictionary) -> Array:
	var out: Array = []
	for addr in Inventory.addresses(inv):
		var st = Inventory.get_slot(inv, addr)
		if st == null or not Inventory.area_of(addr) in Settlements.TRADE_AREAS:
			continue
		var better := mended_piece(st)
		if not better.is_empty():
			var note := "worn: comes back like new" if Durability.fraction(st) < 1.0 else "brittle from hammering: comes back sound"
			if float(better["q"]) > float(st.get("q", 0.0)) + 0.5:
				note = "comes back like new, and better made (%s)" % Quality.tier(float(better["q"])).to_lower()
			out.append({"kind": "mend", "what": addr, "key": Storage.selection_key(st), "st": better, "work_h": work_h("mend", str(st["item"]), st), "note": note, "ok": true})
	var metals: Array[String] = ["copper"]
	if _carries(inv, Arsenic.metal()):
		metals.append(Arsenic.metal())
	for metal in metals:
		var hard := metal == Arsenic.metal()
		var word := "arsenical copper" if hard else "copper"
		for id in casts():
			var kg := float(casts()[id]["kg"])
			var slots := copper_slots(inv, kg, metal)
			var ok := not slots.is_empty()
			var note := "takes %s of your %s" % [Units.mass(kg), word] if ok else "bring %s of %s" % [Units.mass(kg), word]
			var share := arsenic_in(inv, slots) if hard else 0.0
			if hard and ok:
				note += ": " + Arsenic.words(share)
			out.append({"kind": "cast", "what": str(id), "key": metal if hard else "", "st": cast_piece(str(id), metal, share),
				"work_h": work_h("cast", str(id)), "note": note, "ok": ok})
	return out


static func _carries(inv: Dictionary, metal: String) -> bool:
	for addr in Inventory.addresses(inv):
		var st = Inventory.get_slot(inv, addr)
		if st != null and Inventory.area_of(addr) in Settlements.TRADE_AREAS and copper_kg(st, metal) > 0.0:
			return true
	return false


static func order_of(rec: Dictionary, pid: int) -> Dictionary:
	return (rec.get("orders", {}) as Dictionary).get(str(pid), {})


## How player pid's order stands, "" without one.
static func order_words(rec: Dictionary, pid: int, hours: float) -> String:
	var o := order_of(rec, pid)
	if o.is_empty():
		return ""
	var name := ItemDefs.stack_name(o["out"]).to_lower()
	var left := float(o["ready_h"]) - hours
	if left <= 0.0:
		return "Your %s is ready." % name
	return "Your %s will be ready in about %d hour%s." % [name, ceili(left), "" if ceili(left) == 1 else "s"]


## Player pid leaves an order with smith `id` (host): `kind` and `what` as in
## `offers` (`key` the tool's snapshot for mending, the metal for casting),
## `give` the goods for the
## work, as Settlements.trade's. The copper, the tool and the goods are taken
## together or not at all.
static func order(a: GameAuthority, pid: int, id: int, kind: String, what: String, key: String, give: Array) -> Dictionary:
	if not a.players.has(pid):
		return {"ok": false}
	var e := a.entities.get_entity(id)
	if not is_smith(e):
		return a._fail(pid, "There is no smith here.")
	if (a.players[pid]["pos"] as Vector3).distance_to(Settlements.pos_at(e, a.clock.hours)) > float(Settlements.cfg("people").get("reach_m", 3.5)) + 3.0:
		return a._fail(pid, "Come closer to talk to the smith.")
	var rec := Settlements.record(a, str(e["sid"]))
	if rec.is_empty():
		return a._fail(pid, "")
	Settlements.catch_up(a, rec)
	TraderAnger.expire(a, rec)
	var angry := TraderAnger.refusal(rec, pid, e)
	if angry != "":
		return a._fail(pid, angry)
	if not order_of(rec, pid).is_empty():
		return a._fail(pid, "The smith is still at your last piece. " + order_words(rec, pid, a.clock.hours))
	var inv := a.inventory(pid)
	var goods := Settlements.given(a, pid, give)
	if goods.has("why"):
		return a._fail(pid, str(goods["why"]))
	var out := {}
	var hand: Array = []   # [[address, count], ...] of copper, or the tool itself
	var trial: Dictionary = inv.duplicate(true)
	for g in give:
		Inventory.remove(trial, str(g[0]), int(g[1]))
	var hours := 0.0
	match kind:
		"cast":
			var metal := "copper" if key == "" else key
			if not casts().has(what) or not works(metal):
				return a._fail(pid, "The smith doesn't make that.")
			hand = copper_slots(trial, float(casts()[what]["kg"]), metal)
			if hand.is_empty():
				return a._fail(pid, "Bring %s of %s for that." % [Units.mass(float(casts()[what]["kg"])), "arsenical copper" if metal == Arsenic.metal() else "copper"])
			out = cast_piece(what, metal, arsenic_in(trial, hand) if metal == Arsenic.metal() else 0.0)
			hours = work_h(kind, what)
		"mend":
			var st = Inventory.get_slot(trial, what) if Inventory.valid_address(trial, what) and Inventory.area_of(what) in Settlements.TRADE_AREAS else null
			if st == null or Storage.selection_key(st) != key:
				return a._fail(pid, "That is no longer in your hands.")
			out = mended_piece(st)
			if out.is_empty():
				return a._fail(pid, "The smith can do nothing for that.")
			hand = [[what, 1]]
			hours = work_h(kind, str(st["item"]), st)
		_:
			return {"ok": false}
	var b := Settlements.balance(rec, pid, goods["stacks"], [], a.clock.hours, hours)
	if not b["ok"]:
		return a._fail(pid, str(b["words"]))
	for g in give:
		Inventory.remove(inv, str(g[0]), int(g[1]))
	for h in hand:
		Inventory.remove(inv, str(h[0]), int(h[1]))
	Settlements.receive(rec, goods["stacks"])
	Settlements._goodwill_change(a, rec, pid, float(b["offer"]) - float(b["ask"]))
	if not rec.has("orders"):
		rec["orders"] = {}
	rec["orders"][str(pid)] = {"kind": kind, "out": out, "ready_h": a.clock.hours + float(cfg().get("wait_h", {}).get(kind, 8.0))}
	a.inventory_changed.emit(pid)
	a.feedback.emit(pid, "%s nods and sets to work. %s" % [str(e.get("name", "The smith")), order_words(rec, pid, a.clock.hours)])
	return {"ok": true, "action": "smith_order", "kind": kind}


## E on the smith: hand player pid's finished piece over, or say how it
## stands (host, before the trade window opens).
static func hand_over(a: GameAuthority, pid: int, rec: Dictionary, e: Dictionary) -> void:
	var o := order_of(rec, pid)
	if o.is_empty() or not is_smith(e):
		return
	if float(o["ready_h"]) > a.clock.hours:
		a.feedback.emit(pid, order_words(rec, pid, a.clock.hours))
		return
	if a.give_stack(pid, (o["out"] as Dictionary).duplicate(true)) == 0:
		a.feedback.emit(pid, "Your %s is ready, but you have no room to carry it." % ItemDefs.stack_name(o["out"]).to_lower())
		return
	(rec["orders"] as Dictionary).erase(str(pid))
	a.feedback.emit(pid, "%s hands you your %s." % [str(e.get("name", "The smith")), ItemDefs.stack_name(o["out"]).to_lower()])


## The smith is gone while pieces wait: they lie finished by the camp's
## fire, or where the anvil stood.
static func leave_behind(a: GameAuthority, s: Dictionary, rec: Dictionary) -> void:
	var orders: Dictionary = rec.get("orders", {})
	if not orders.is_empty():
		var p := SmithySites.at(rec["smithy"], 0.1, 2.0) if rec.has("smithy") else (s["pos"] as Vector3) + Vector3(1.2, 0.0, 0.0)
		p.y = a.world.ground_height_at(p.x, p.z, (s["pos"] as Vector3).y + 1.5)
		for k in orders:
			a._spawn_item((orders[k]["out"] as Dictionary).duplicate(true), p)
		rec.erase("orders")
	if rec.has("smithy"):
		var fu := furnace_of(a, rec)
		if not fu.is_empty():
			Settlements._let_out(a, fu)
		rec["old_smithy"] = rec["smithy"]   # it stands empty; another smith builds anew
		rec.erase("smithy")
