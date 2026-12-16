class_name Gathering
extends RefCounted
## Gathering (Milestone 2), called through GameAuthority:
##   - nettle patches: E gathers the stalks by hand (fresh fibre);
##   - birch bark: hold LMB on a birch tree or log with a sharp flake;
##   - raw timber (item ID "billet"): hold LMB on a felled log with an axe to
##     cut a 0.5 m length;
##   - a felled tree drops green sticks from its crown;
##   - curing: green wood seasons (only in a woodpile) and fresh fibre rets
##     (only on the ground) over game time.
## Fallen sticks, stones and chert nodules lying in the world are ordinary
## item entities (picked up with E).

const BARK_ON_TREE := 4
const BARK_ON_LOG := 6
const BILLET_LENGTH := 0.5
const NETTLE_STALKS := 4
const CURE_INTERVAL := 5.0     # real seconds between curing updates


static func stack_of(item: String, material: String, condition: String, count := 1) -> Dictionary:
	return Quality.make_stack(item, count, [{"material": material, "condition": condition}])


# --- plants ------------------------------------------------------------------

static func make_nettle(pos: Vector3) -> Dictionary:
	return {"type": "plant", "species": "nettle", "pos": pos, "stalks": NETTLE_STALKS}


static func gather_plant(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var st := stack_of("nettle_stalks", "nettle", "fresh", int(e.get("stalks", NETTLE_STALKS)))
	var n := a.give_stack(pid, st)
	if n <= 0:
		return a._fail(pid, a._room_for(pid, "nettle_stalks"))
	if n < int(st["count"]):
		e["stalks"] = int(st["count"]) - n
		a.entities.changed(id)
	else:
		a.entities.remove(id)
	a.feedback.emit(pid, "Gathered %d nettle stalks (fresh). Spread them on the ground for a day to ret before twisting cordage." % n)
	return {"ok": true, "action": "gather", "count": n}


# --- bark --------------------------------------------------------------------

static func can_strip(tool_id: String) -> bool:
	return ToolDefs.tool_data(tool_id).has("strip")


static func strip_seconds(tool_id: String, q: float) -> float:
	return float(ToolDefs.tool_data(tool_id)["strip"]["swing"]) / Quality.tool_speed(q)


static func bark_left(e: Dictionary) -> int:
	return int(e.get("bark", BARK_ON_TREE if e["type"] == "tree" else BARK_ON_LOG))


static func strip(a: GameAuthority, pid: int, id: int, e: Dictionary, tool_id: String, q: float) -> Dictionary:
	if e["species"] != "birch":
		return a._fail(pid, "Only birch bark peels off in usable sheets.")
	if bark_left(e) <= 0:
		return a._fail(pid, "No good bark left on it.")
	var why := a._room_for(pid, "birch_bark")
	if why != "":
		return a._fail(pid, why)
	if not a._rate_ok(pid, strip_seconds(tool_id, q)):
		return {"ok": false, "reason": "rate"}
	var need := int(ToolDefs.tool_data(tool_id)["strip"].get("swings", 3))
	e["bark_work"] = int(e.get("bark_work", 0)) + 1
	var res := {"ok": true, "action": "strip", "progress": float(e["bark_work"]) / need}
	if int(e["bark_work"]) >= need:
		e["bark_work"] = 0
		e["bark"] = bark_left(e) - 1
		a.give_stack(pid, stack_of("birch_bark", "birch_bark", "fresh"))
		res["completed"] = true
		a.feedback.emit(pid, "Peeled a sheet of birch bark (%d left on it)." % int(e["bark"]))
	a.entities.changed(id)
	a._wear_held(pid, tool_id, -1, res)
	return res


# --- roots -------------------------------------------------------------------

## Loosening soil near a standing tree whose species an item digs up (the
## item's "dig" entry, e.g. spruce root near spruce) turns up one, up to
## per_tree from each tree. Returns the item given, or "".
static func dig_root(a: GameAuthority, pid: int, mc: Vector3i, m: int) -> String:
	if m != VoxelDefs.DIRT and m != VoxelDefs.GRASS:
		return ""
	var at := GameAuthority.micro_center(mc)
	for iid in GameData.items():
		var dg: Dictionary = GameData.item(iid).get("dig", {})
		if dg.is_empty():
			continue
		var r: float = float(dg["radius_m"])
		for t in a.entities.near(at, r + 1.0, "tree"):
			if t["species"] != dg["near"] or Vector2(at.x - t["pos"].x, at.z - t["pos"].z).length() > r:
				continue
			if absf(at.y - float(t["pos"].y)) > 2.5:
				continue
			var key: String = "roots_" + str(iid)
			var left := int(t.get(key, int(dg["per_tree"])))
			if left <= 0:
				continue
			var part: Dictionary = GameData.item(iid)["parts"][0]
			var st := stack_of(iid, part["default"], part["default_condition"])
			if a.give_stack(pid, st) == 0:
				a._spawn_item(st, at + Vector3(0, 0.3, 0))
			t[key] = left - 1
			a.entities.changed(int(t["id"]))
			a.feedback.emit(pid, "You turn up a %s (%d more near this tree)." % [ItemDefs.item_name(iid).to_lower(), left - 1])
			return iid
	return ""


# --- logs --------------------------------------------------------------------

static func buck_needed(e: Dictionary) -> int:
	return int(ceil(4.0 + float(e["radius"]) * 40.0))


## One axe swing on a felled log. Every buck_needed swings cut off a length of
## raw timber (item ID "billet").
static func buck(a: GameAuthority, pid: int, id: int, e: Dictionary, tool_id: String, q: float) -> Dictionary:
	var why := a._room_for(pid, "billet")
	if not a._rate_ok(pid, ToolDefs.chop_time(tool_id, q)):
		return {"ok": false, "reason": "rate"}
	e["buck"] = int(e.get("buck", 0)) + 1
	var need := buck_needed(e)
	var res := {"ok": true, "action": "buck", "progress": float(e["buck"]) / need}
	if int(e["buck"]) >= need:
		e["buck"] = 0
		var st := stack_of("billet", e["species"], e.get("condition", "green"))
		if e.has("cure"):
			st["cure"] = e["cure"]
		var length := float(e["length"]) - BILLET_LENGTH
		var end: Vector3 = (e["pos"] as Vector3) + (e["dir"] as Vector3) * length
		if why != "" or a.give_stack(pid, st) == 0:
			end.y = a.world.ground_height_at(end.x, end.z, end.y + 1.0)
			res["item_entity"] = a._spawn_item(st, end)
		res["completed"] = true
		if length < BILLET_LENGTH * 0.5:
			a.entities.remove(id)
			res["log_used_up"] = true
			a.feedback.emit(pid, "Cut the last length of raw timber from the log.")
		else:
			e["length"] = length
			a.feedback.emit(pid, "Cut off a length of %s raw timber (%s of log left)." % [TreeLogic.SPECIES[e["species"]]["name"].to_lower(), Units.length(length)])
	if not res.get("log_used_up", false):
		a.entities.changed(id)
	a._wear_held(pid, tool_id, -1, res)
	return res


## Green sticks from the crown of a tree that has just fallen along `dir`.
static func crown_sticks(tree: Dictionary, dir: Vector3, length: float) -> Array:
	var out := []
	var n := 2 + int(float(tree["radius"]) * 10.0)
	var base: Vector3 = tree["pos"]
	var side := Vector3(-dir.z, 0, dir.x)
	for k in n:
		var t := 0.6 + 0.35 * float(k) / maxf(1.0, n - 1.0)
		var off := side * (0.6 if k % 2 == 0 else -0.6)
		var st := stack_of("stick", tree["species"], "green", 2)
		st["pos"] = base + dir * length * t + off
		out.append(st)
	return out


# --- curing ------------------------------------------------------------------

## Advance curing on every inventory and on items, workpiece stock and logs
## in the world by `hours` of game time.
static func cure_all(a: GameAuthority, hours: float) -> void:
	if hours <= 0.0:
		return
	for pid in a.players:
		var inv := a.inventory(pid)
		var changed := false
		for pair in Inventory.stacks(inv):
			if Curing.advance(pair[1], hours, Curing.CARRIED):
				changed = true
		if changed:
			a.inventory_changed.emit(pid)
	for id in a.entities.entities.keys():
		var e: Dictionary = a.entities.entities[id]
		match e["type"]:
			"item":
				if Curing.advance(e, hours, Curing.GROUND):
					a.entities.changed(id)
			"log":
				if Curing.advance_log(e, hours):
					a.entities.changed(id)
			"workpiece":
				if Curing.advance(e["src"], hours, Curing.GROUND):
					a.entities.changed(id)
			"woodpile":
				if Woodpiles.cure(e, hours):
					a.entities.changed(id)
			"rack":
				if DryingRacks.cure(e, hours):
					a.entities.changed(id)
