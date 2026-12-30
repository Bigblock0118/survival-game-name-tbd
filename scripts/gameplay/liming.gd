class_name Liming
extends RefCounted
## Dehairing hides in limewater (Block, 2026-12-22; question 2033: soak in
## limewater). Lime putty stirred into a set-down tub or trough of water
## (putty_per_l a litre, at least one) turns it into limewater. A scraped hide
## right-clicked into it soaks there (l_per_hide of limewater each); after
## soak_h game hours the hair slips, and E lifts it out with the hair pushed
## off by hand: the dehaired hide, its grain unhurt (q_mult on its quality),
## with no scraping. Taken out sooner, it comes back still haired and keeps
## the hours it had ("lime_h"), so it can go back in.
## State on the vessel entity: v["liming"] = [{"stack", "h"}].
##
## Block chose both ways (question 2033): lime putty right-clicked onto a
## scraped hide lying on the ground smears it on the flesh side and rolls the
## hide up ("lime_paste_h" on the item, its hours so far); after paste_h
## game hours lying there the hair has slipped and it lies dehaired, without
## a vessel. Picked up sooner, it keeps its hours, and goes on once it is set
## down again. Numbers in data/survival.json "liming".

const LIQUID := "limewater"
const PUTTY := "lime_putty"


static func cfg() -> Dictionary:
	return GameData.survival_cfg("liming")


## The dehaired hide a scraped hide becomes (from its dehair_* recipe), or "".
static func dehaired(item_id: String) -> String:
	var key := "liming_dehaired"
	if not Engine.has_meta(key):
		var m := {}
		for rid in GameData.recipes():
			var r := GameData.recipe(str(rid))
			if str(rid).begins_with("dehair_"):
				m[str(r.get("input", ""))] = str(r.get("output", ""))
		Engine.set_meta(key, m)
	return str((Engine.get_meta(key) as Dictionary).get(item_id, ""))


static func soaking(v: Dictionary) -> Array:
	return v.get("liming", [])


static func is_limewater(v: Dictionary) -> bool:
	return v.get("type", "") == "vessel" and Liquids.kind(v.get("stack", {})) == LIQUID


static func putty_needed(v: Dictionary) -> int:
	return maxi(1, ceili(Liquids.amount(v["stack"]) * float(cfg()["putty_per_l"]) - 0.0001))


## Lime putty right-clicked onto a tub of plain water.
static func wants_stir(item_id: String, v: Dictionary) -> bool:
	return item_id == PUTTY and v.get("type", "") == "vessel" and Liquids.kind(v.get("stack", {})) == Liquids.WATER


## A scraped hide right-clicked onto a tub of limewater.
static func wants_soak(item_id: String, v: Dictionary) -> bool:
	return dehaired(item_id) != "" and is_limewater(v)


## Lime putty right-clicked onto a scraped hide lying on the ground.
static func wants_paste(item_id: String, e: Dictionary) -> bool:
	return item_id == PUTTY and e.get("type", "") == "item" and dehaired(str(e.get("item", ""))) != "" \
		and int(e.get("count", 1)) == 1 and not e.has("lime_paste_h")


static func paste(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	Inventory.remove(a.inventory(pid), addr, 1)
	e["lime_paste_h"] = 0.0
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You smear lime putty over the flesh side and roll the hide up, hair outward. Leave it lying about %s and the hair will slip off." % Fires.game_time(float(cfg()["paste_h"])))
	return {"ok": true, "action": "lime_paste", "id": id}


## A pasted hide lying on the ground, stepped by `hours`. True when it changed.
static func step_paste(e: Dictionary, hours: float) -> bool:
	if not e.has("lime_paste_h") or hours <= 0.0:
		return false
	e["lime_paste_h"] = float(e["lime_paste_h"]) + hours
	if float(e["lime_paste_h"]) < float(cfg()["paste_h"]):
		return false
	var to := dehaired(str(e["item"]))
	if to == "":
		e.erase("lime_paste_h")
		return true
	e["item"] = to
	e.erase("lime_paste_h")
	if float(e.get("q", -1.0)) >= 0.0:
		e["q"] = clampf(float(e["q"]) * float(cfg()["q_mult"]), 0.0, 100.0)
	e["limed"] = true
	return true


static func room(v: Dictionary) -> int:
	return floori(Liquids.amount(v["stack"]) / float(cfg()["l_per_hide"]) + 0.0001) - soaking(v).size()


static func stir(a: GameAuthority, pid: int, id: int, v: Dictionary, _addr: String) -> Dictionary:
	if not a._in_reach(pid, v["pos"]):
		return a._fail(pid, "Too far away.")
	var vs: Dictionary = v["stack"]
	var need := putty_needed(v)
	var inv := a.inventory(pid)
	if Inventory.count_item(inv, PUTTY) < need:
		return a._fail(pid, "%s of water takes %d lime putty to make limewater." % [Units.volume(Liquids.amount(vs)), need])
	Inventory.take_item(inv, PUTTY, need)
	vs["liquid"] = LIQUID
	vs.erase("unsafe")
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You stir %d lime putty into the water: milky limewater. Scraped hides soaked in it for about %s lose their hair with no scraping." % [
		need, Fires.game_time(float(cfg()["soak_h"]))])
	return {"ok": true, "action": "make_limewater", "id": id}


static func soak(a: GameAuthority, pid: int, id: int, v: Dictionary, addr: String) -> Dictionary:
	if not a._in_reach(pid, v["pos"]):
		return a._fail(pid, "Too far away.")
	if room(v) <= 0:
		return a._fail(pid, "There isn't enough limewater to cover another hide (%s a hide)." % Units.volume(float(cfg()["l_per_hide"])))
	var st := Inventory.remove(a.inventory(pid), addr, 1)
	var list := soaking(v)
	list.append({"stack": st, "h": float(st.get("lime_h", 0.0))})
	v["liming"] = list
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You push the %s down into the limewater. Leave it about %s, then lift it out (E)." % [
		ItemDefs.item_name(st["item"]).to_lower(), Fires.game_time(maxf(0.0, float(cfg()["soak_h"]) - float(st.get("lime_h", 0.0))))])
	return {"ok": true, "action": "soak_hide", "id": id}


## Soak hides in one tub by dt game hours. True when one has just come ready.
static func step(v: Dictionary, dt: float) -> bool:
	var list := soaking(v)
	if list.is_empty():
		return false
	var need := float(cfg()["soak_h"])
	var ready := false
	for s in list:
		var was := float(s["h"]) >= need
		s["h"] = float(s["h"]) + dt
		if not was and float(s["h"]) >= need:
			ready = true
	return ready


## E on a tub with hides in it: lift the last one out. {} when there are none.
static func take_out(a: GameAuthority, pid: int, id: int, v: Dictionary) -> Dictionary:
	var list := soaking(v)
	if list.is_empty():
		return {}
	var s: Dictionary = list[list.size() - 1]
	var st: Dictionary = (s["stack"] as Dictionary).duplicate(true)
	var done := float(s["h"]) >= float(cfg()["soak_h"]) - 0.0001
	var out := st
	if done:
		out = st.duplicate(true)
		out["item"] = dehaired(str(st["item"]))
		out.erase("lime_h")
		if float(out.get("q", -1.0)) >= 0.0:
			out["q"] = clampf(float(out["q"]) * float(cfg()["q_mult"]), 0.0, 100.0)
		out["limed"] = true
	else:
		st["lime_h"] = float(s["h"])
	if a.give_stack(pid, out) == 0:
		return a._fail(pid, a._room_for(pid, str(out["item"])))
	list.remove_at(list.size() - 1)
	if list.is_empty():
		v.erase("liming")
	var vs: Dictionary = v["stack"]
	if done:   # the hide takes some of the limewater with it
		vs["water_l"] = maxf(0.0, Liquids.amount(vs) - float(cfg()["l_taken"]))
		if Liquids.amount(vs) <= 0.0001:
			Liquids.empty(vs)
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	if done:
		a.feedback.emit(pid, "You lift the hide out of the limewater and push the loosened hair off with your hands: %s, the grain unscratched." % ItemDefs.item_name(str(out["item"])).to_lower())
	else:
		a.feedback.emit(pid, "You lift the hide out early: the hair still holds (soaked %s of %s)." % [Fires.game_time(float(s["h"])), Fires.game_time(float(cfg()["soak_h"]))])
	return {"ok": true, "action": "take_hide", "done": done, "item": out["item"]}


## A line for the tub's inspect text ("" when nothing soaks).
static func describe(v: Dictionary) -> String:
	var list := soaking(v)
	if list.is_empty():
		return ""
	var ready := 0
	for s in list:
		if float(s["h"]) >= float(cfg()["soak_h"]) - 0.0001:
			ready += 1
	return "%d hide%s soaking in limewater (%d ready to lift out)." % [list.size(), "" if list.size() == 1 else "s", ready]


# --- right click (RmbTable) ----------------------------------------------


static func rmb_paste() -> RmbRow:
	# Lime paste rolled into a scraped hide (question 2033).
	return RmbRow.make("lime.paste",
		func(c: RmbClick) -> bool: return Liming.wants_paste(c.item, c.e),
		func(c: RmbClick) -> Dictionary: return Liming.paste(c.a, c.pid, c.id, c.e, c.addr)).at(RmbRow.ANY_ENTITY)


static func rmb_stir() -> RmbRow:
	# Lime putty into water: limewater.
	return RmbRow.make("lime.stir",
		func(c: RmbClick) -> bool: return Liming.wants_stir(c.item, c.e),
		func(c: RmbClick) -> Dictionary: return Liming.stir(c.a, c.pid, c.id, c.e, c.addr)).at("vessel")


static func rmb_soak() -> RmbRow:
	# A scraped hide soaked to dehair it.
	return RmbRow.make("lime.soak",
		func(c: RmbClick) -> bool: return Liming.wants_soak(c.item, c.e),
		func(c: RmbClick) -> Dictionary: return Liming.soak(c.a, c.pid, c.id, c.e, c.addr)).at("vessel")
