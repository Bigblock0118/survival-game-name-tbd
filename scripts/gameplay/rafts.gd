class_name Rafts
extends RefCounted
## Log rafts (Kyle, 2026-12-24: a log raft first, then a hide boat): felled
## logs lashed side by side with rope where they lie, at the water's edge,
## then pushed in and poled or paddled. Slow, but it carries two and a big
## load and never rolls over; storm waves wash over it and soak whoever is on
## it. Numbers live on the `log_raft` item's `raft` block (data/items.json);
## once it floats it is a boat like the canoe (Canoes, its `boat` block).
##
## - Hold rope and right-click a felled log `log_len_m` long and
##   `log_radius_m` thick: the first log starts a raft where it lies (it also
##   takes `start_uses`, the two cross poles), each next one within `join_m`
##   of the raft is lashed on beside it (`rope_per_log`). The log is used up
##   into the raft.
## - It can be got into once it has `min_logs`; it takes up to `max_logs`,
##   each carrying `load_per_log_kg` more.
## - Entity keys: "logs" (how many), "length" and "radius" (its shortest log
##   and its logs' mean thickness), "yaw" along the logs.

const ITEM := "log_raft"


static func cfg() -> Dictionary:
	return GameData.item(ITEM).get("raft", {})


static func is_raft(e: Dictionary) -> bool:
	return str(e.get("type", "")) == "storage" and Canoes.item_of(e) == ITEM and e.has("logs")


static func _log_at(a: GameAuthority, target: Dictionary) -> Dictionary:
	if target.get("kind", "") != "entity":
		return {}
	var e := a.entities.get_entity(int(target["id"]))
	return e if str(e.get("type", "")) == "log" else {}


## Does right-clicking `item` at `target` lash a log into a raft?
static func wants(a: GameAuthority, item: String, target: Dictionary) -> bool:
	return item == "rope" and not _log_at(a, target).is_empty()


## Why log `e` can't go into a raft ("" when it can).
static func why_not(e: Dictionary) -> String:
	var c := cfg()
	var lr: Array = c.get("log_len_m", [2.0, 3.5])
	var rr: Array = c.get("log_radius_m", [0.1, 0.25])
	var l := float(e.get("length", 0.0))
	var r := float(e.get("radius", 0.0))
	if l < float(lr[0]) - 0.001 or l > float(lr[1]) + 0.001:
		return "A raft is lashed from logs %s to %s long: cut this one to length first." % [Units.length(float(lr[0]), 1), Units.length(float(lr[1]), 1)]
	if r < float(rr[0]) - 0.001 or r > float(rr[1]) + 0.001:
		return "A raft is lashed from logs %s to %s across." % [Units.length(float(rr[0]) * 2.0, 1), Units.length(float(rr[1]) * 2.0, 1)]
	return ""


## The unfinished or growing raft within join_m of `p`, or {}.
static func raft_near(a: GameAuthority, p: Vector3) -> Dictionary:
	var best := {}
	var best_d := float(cfg().get("join_m", 4.0))
	for e in a.entities.within_xz(p, best_d, ["storage"]):
		if not is_raft(e) or Canoes.manned(a, e):
			continue
		if int(e["logs"]) >= int(cfg().get("max_logs", 6)):
			continue
		var d := Vector2(p.x - (e["pos"] as Vector3).x, p.z - (e["pos"] as Vector3).z).length()
		if d <= best_d:
			best_d = d
			best = e
	return best


static func _have_all(a: GameAuthority, pid: int, uses: Dictionary) -> bool:
	var inv := a.inventory(pid)
	for k in uses:
		if Inventory.count_item(inv, str(k)) < int(uses[k]):
			return false
	return true


static func _take_all(a: GameAuthority, pid: int, uses: Dictionary) -> void:
	var inv := a.inventory(pid)
	for k in uses:
		Inventory.take_item(inv, str(k), int(uses[k]))


## Lash the log at `target` into a raft (rope from `addr`).
static func use(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var lg := _log_at(a, target)
	if lg.is_empty():
		return {"ok": false}
	var why := why_not(lg)
	if why != "":
		return a._fail(pid, why)
	var c := cfg()
	var length := float(lg["length"])
	var dir: Vector3 = lg.get("dir", Vector3(0, 0, 1))
	var flat := Vector3(dir.x, 0.0, dir.z).normalized()
	if flat.length() < 0.5:
		flat = Vector3(0, 0, 1)
	var mid: Vector3 = (lg["pos"] as Vector3) + flat * length * 0.5
	var raft := raft_near(a, mid)
	var inv := a.inventory(pid)
	var rope := int(c.get("rope_per_log", 1))
	if raft.is_empty():
		var uses: Dictionary = (c.get("start_uses", {"pole": 2}) as Dictionary).duplicate()
		uses["rope"] = int(uses.get("rope", 0)) + rope
		if not _have_all(a, pid, uses):
			return a._fail(pid, "To start a raft on this log you need %s: two poles for the cross pieces and rope to lash it." % Crafting._uses_text(uses))
		_take_all(a, pid, uses)
		a.inventory_changed.emit(pid)
		var st := Gathering.stack_of(ITEM, str(lg["species"]), str(lg.get("condition", "green")))
		var slots := []
		slots.resize(int(Storage.cdef(ITEM).get("slots", 8)))
		st["contents"] = slots
		a.entities.remove(int(lg["id"]))
		var rid := a.entities.add({"type": "storage", "pos": mid, "item": st, "by": pid, "yaw": atan2(flat.x, flat.z),
			"length": length, "radius": float(lg["radius"]), "logs": 1}, true)
		var re := a.entities.get_entity(rid)
		re["pos"] = Vector3(mid.x, Canoes.rest_y(a.world, mid, re), mid.z)
		a.entities.changed(rid)
		a.feedback.emit(pid, "You lay two poles across the log and lash it down: a raft begun. Lash %d more logs beside it (rope on each) before it carries anyone." % (int(c.get("min_logs", 4)) - 1))
		return {"ok": true, "action": "raft", "id": rid, "logs": 1}
	if Inventory.count_item(inv, "rope") < rope:
		return a._fail(pid, "You need rope to lash it on.")
	Inventory.take_item(inv, "rope", rope)
	a.inventory_changed.emit(pid)
	var n := int(raft["logs"]) + 1
	raft["radius"] = (float(raft["radius"]) * (n - 1) + float(lg["radius"])) / n
	raft["length"] = minf(float(raft["length"]), length)
	raft["logs"] = n
	a.entities.remove(int(lg["id"]))
	Canoes.settle(a, raft)
	a.entities.changed(int(raft["id"]))
	var left := int(c.get("min_logs", 4)) - n
	if left > 0:
		a.feedback.emit(pid, "The log is lashed on beside the others: %d logs. %d more and it will carry you." % [n, left])
	elif n >= int(c.get("max_logs", 6)):
		a.feedback.emit(pid, "The last log is lashed on: %d logs, as wide as a raft goes. Push it into deep water (Hitch up) and Get in." % n)
	else:
		a.feedback.emit(pid, "The log is lashed on: %d logs, enough to carry two. More logs carry a bigger load." % n)
	return {"ok": true, "action": "raft", "id": int(raft["id"]), "logs": n}


## Why raft `e` can't be got into yet ("" when it can, or `e` isn't a raft).
static func unready(e: Dictionary) -> String:
	if not is_raft(e):
		return ""
	var need := int(cfg().get("min_logs", 4))
	if int(e["logs"]) < need:
		return "It is only %d logs so far: lash at least %d together (hold rope and right-click felled logs beside it) before it carries anyone." % [int(e["logs"]), need]
	return ""


## The target box line for a raft still being lashed, else "".
static func describe_unready(e: Dictionary) -> String:
	if not is_raft(e) or int(e["logs"]) >= int(cfg().get("min_logs", 4)):
		return ""
	return "A raft begun: %d of %d logs lashed. Hold rope and right-click felled logs %s to %s long beside it." % [
		int(e["logs"]), int(cfg().get("min_logs", 4)), Units.length(float(cfg()["log_len_m"][0]), 1), Units.length(float(cfg()["log_len_m"][1]), 1)]


## The most a raft of `logs` logs carries besides its crew.
static func load_kg(e: Dictionary) -> float:
	return float(cfg().get("load_per_log_kg", 40.0)) * float(e.get("logs", 4))


## Storm waves wash over a raft (it sits too low to shed them): everyone on
## it gets wet, faster the rougher the sea (wash_wet_per_h at roughness 1),
## from roughness wash_from. Called as the raft moves (Canoes.follow).
static func wash(a: GameAuthority, e: Dictionary) -> void:
	if not is_raft(e) or a.clock == null:
		return
	var p: Vector3 = e["pos"]
	var now := a.clock.hours
	var last := float(e.get("wash_t", now))
	e["wash_t"] = now
	var rough := SeaWaves.roughness(a.world, p.x, p.z)
	var from := float(cfg().get("wash_from", 0.35))
	if rough <= from:
		return
	var dt := clampf(now - last, 0.0, 0.25)
	var add := float(cfg().get("wash_wet_per_h", 60.0)) * (rough - from) / maxf(0.01, 1.0 - from) * dt
	if add <= 0.0:
		return
	for pid in Canoes.aboard(e):
		if not a.players.has(int(pid)):
			continue
		var v: Dictionary = a.players[int(pid)]["vitals"]
		var was := float(v["wet"])
		v["wet"] = minf(100.0, was + add)
		if was < 30.0 and float(v["wet"]) >= 30.0:
			a.feedback.emit(int(pid), "The waves wash right over the raft. You're getting soaked.")


# --- right click (RmbTable) ----------------------------------------------


static func rmb_lash() -> RmbRow:
	# Rope lashes a log into a raft (Kyle, 2026-12-24).
	return RmbRow.make("raft.lash",
		func(c: RmbClick) -> bool: return Rafts.wants(c.a, c.item, c.target),
		func(c: RmbClick) -> Dictionary: return Rafts.use(c.a, c.pid, c.addr, c.target)).sent()
