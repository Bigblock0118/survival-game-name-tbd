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
	var left := float(st["water_l"]) - leak_rate(st["item"]) * hours
	if left <= 0.0001:
		st.erase("water_l")
	else:
		st["water_l"] = left
	return true


static func leak_all(a: GameAuthority, hours: float) -> void:
	if hours <= 0.0:
		return
	for pid in a.players:
		var changed := false
		for pair in Inventory.stacks(a.inventory(pid)):
			if leak(pair[1], hours):
				changed = true
		if changed:
			a.inventory_changed.emit(pid)
	for id in a.entities.entities.keys():
		var e: Dictionary = a.entities.entities[id]
		var hit := false
		match e["type"]:
			"item":
				hit = leak(e, hours)
			"vessel":
				hit = leak(e["stack"], hours)
			"fire":
				hit = Boiling.has_pot(e) and leak(e["pot"]["stack"], hours)
		if hit:
			a.entities.changed(id)


# --- sealing at any time (decided by Block) ------------------------------------

static func is_pitch(item_id: String) -> bool:
	return item_id == "spruce_pitch"


static func pitch_needed(item_id: String) -> int:
	return maxi(1, int(GameData.item(item_id).get("seal_pitch", 1)))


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
	if a.count_item(pid, "spruce_pitch") < need:
		return a._fail(pid, "Sealing the %s takes %d spruce pitch." % [ItemDefs.item_name(st["item"]).to_lower(), need])
	Inventory.take_item(inv, "spruce_pitch", need)
	st["sealed"] = true
	a.inventory_changed.emit(pid)
	if id >= 0:
		a.entities.changed(id)
	a.feedback.emit(pid, "You work spruce pitch into the seams of %s: it won't leak now." % (where % ItemDefs.item_name(st["item"]).to_lower()))
	return {"ok": true, "action": "seal", "item": st["item"]}
