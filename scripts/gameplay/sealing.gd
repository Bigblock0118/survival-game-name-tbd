class_name Sealing
extends RefCounted
## Sealing bark containers with spruce pitch (Milestone 4, decided by Block:
## unsealed ones slowly leak). Stitched birch-bark containers lose water
## through their seams at the item's leak_l_per_hour of game time; an optional
## last crafting stage ("seal": true) works spruce pitch into the seams, and
## the finished container is marked "sealed" and holds water indefinitely.
## Leaking depends on how a container is made (decided by Block): its item's
## leak_l_per_hour, 0 for watertight builds (folded bark, hide, carved wood).
## A leaky one leaks until sealed: carried, lying on the ground, a tub set
## down, or a pot on the fire. Leaking runs on
## the curing pass. A container can be sealed at any time (decided by Block):
## right-click with spruce pitch selected. Called through the authority.


static func leak_rate(item_id: String) -> float:
	return float(GameData.item(item_id).get("leak_l_per_hour", 0.0))


static func leaks(st: Dictionary) -> bool:
	return not bool(st.get("sealed", false)) and leak_rate(st.get("item", "")) > 0.0


## Let `hours` of leaking happen to one container stack. True if it changed.
static func leak(st: Dictionary, hours: float) -> bool:
	if hours <= 0.0 or not leaks(st) or float(st.get("water_l", 0.0)) <= 0.0:
		return false
	var rate := leak_rate(st["item"])
	rate *= Pottery.leak_mult(st)   # burnished clay seeps less, soft-fired more
	var before := Liquids.amount(st)
	var left := before - rate * hours
	if left <= 0.0001:
		Liquids.empty(st)   # no stale salt, calories or fermentation keys
	else:
		# A leak spills liquid, not just water vapour: dissolved amounts go with it.
		for key in Liquids.SHARED_KEYS:
			if st.has(key):
				st[key] = float(st[key]) * left / before
		st["water_l"] = left
	return true


## Carried containers leak here; ones on the ground, tubs set down and pots
## on a fire leak in Gathering.cure_all's one pass over the entities.
static func leak_carried(a: GameAuthority, hours: float) -> void:
	if hours <= 0.0:
		return
	for pid in a.players:
		var changed := false
		for st in CarriedStacks.all(a.inventory(pid)):
			if leak(st, hours):
				changed = true
		if changed:
			a.inventory_changed.emit(pid)


# --- sealing at any time (decided by Block) ------------------------------------

static func is_pitch(item_id: String) -> bool:
	return item_id == "spruce_pitch" or bool(GameData.item(item_id).get("sealant", false))


static func pitch_needed(item_id: String) -> int:
	return maxi(1, int(GameData.item(item_id).get("seal_pitch", 1)))


## Does a right-click with pitch at this target mean sealing? Yes on a leaky
## tub or pot; otherwise only when you carry a leaky container and aren't
## aiming at the ground or a block (so pitch can still be laid as stock).
static func wants(a: GameAuthority, pid: int, target: Dictionary) -> bool:
	if target.get("kind", "") == "entity":
		var e := a.entities.get_entity(int(target["id"]))
		if e.get("type", "") == "vessel" and leaks(e["stack"]):
			return true
		if e.get("type", "") == "fire" and Boiling.has_pot(e) and leaks(e["pot"]["stack"]):
			return true
	if target.get("kind", "") == "voxel":
		return false
	for pair in Inventory.stacks(a.inventory(pid)):
		if leaks(pair[1]):
			return true
	return false


## Right-click with spruce pitch selected: seal a tub set down or a pot on the
## fire you aim at, otherwise the first unsealed container you carry.
static func seal(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var inv := a.inventory(pid)
	var st: Dictionary = {}
	var where := "the %s you carry"
	var id := -1
	if target.get("kind", "") == "entity":
		var e := a.entities.get_entity(int(target["id"]))
		if e.get("type", "") == "vessel" and leaks(e["stack"]):
			st = e["stack"]
			id = int(target["id"])
		elif e.get("type", "") == "fire" and Boiling.has_pot(e) and leaks(e["pot"]["stack"]):
			st = e["pot"]["stack"]
			id = int(target["id"])
		if id >= 0:
			if not a._in_reach(pid, e["pos"]):
				return a._fail(pid, "Too far away.")
			where = "the %s"
	if st.is_empty():
		for pair in Inventory.stacks(inv):
			if leaks(pair[1]):
				st = pair[1]
				break
	if st.is_empty():
		return a._fail(pid, "Nothing to seal: spruce pitch seals the seams of bark containers (and they're all sealed).")
	var need := pitch_needed(st["item"])
	var held = Inventory.get_slot(inv, addr)
	var sealant: String = str(held["item"]) if held != null and is_pitch(str(held["item"])) else "spruce_pitch"
	if a.count_item(pid, sealant) < need:
		return a._fail(pid, "Sealing the %s takes %d %s." % [ItemDefs.item_name(st["item"]).to_lower(), need, ItemDefs.item_name(sealant).to_lower()])
	Inventory.take_item(inv, sealant, need)
	st["sealed"] = true
	a.inventory_changed.emit(pid)
	if id >= 0:
		a.entities.changed(id)
	a.feedback.emit(pid, "You work %s into the seams of %s: it won't leak now." % [ItemDefs.item_name(sealant).to_lower(), where % ItemDefs.item_name(st["item"]).to_lower()])
	return {"ok": true, "action": "seal", "item": st["item"]}


# --- right click (RmbTable) ----------------------------------------------


static func rmb_seal() -> RmbRow:
	return RmbRow.make("pitch.seal",
		func(c: RmbClick) -> bool: return Sealing.is_pitch(c.item) and Sealing.wants(c.a, c.pid, c.target),
		func(c: RmbClick) -> Dictionary: return Sealing.seal(c.a, c.pid, c.addr, c.target)).sent()
