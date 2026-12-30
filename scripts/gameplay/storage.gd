class_name Storage
extends RefCounted
## Storage containers (asked for by Block): baskets and boxes set down in the
## world as placed storage, each a grid of slots like Minecraft and Vintage
## Story (decided by Block). Called through GameAuthority, so every change
## still goes through it.
##
## A container is any item with a "container" block in data/items.json:
## slots, grid [columns, rows], placeable, carry_full, and wear "back" if it
## can be worn. The container stack keeps its own "contents" array, so a
## basket set down and picked up again keeps what is in it.
##
## Placed storage is an entity {"type": "storage", "pos", "item": the
## container's stack with its "contents"}, or for a lined storage pit
## {"type": "storage", "pos", "pit": the lining item, "contents": slots}.
## E opens it; while it is open the player's moves see its slots as
## "store:N" (see view()). Which storage a player has open is transient
## ("open_store" on the player), not saved.
##
## Food spoils inside at the container's spoil_mult (sealed_mult once sealed
## with pitch; the M4 lidded bark box, decided by Block), out of the sun; a
## pit's lining sets its rate and the ground keeps it cooler. Numbers in
## data/items.json and data/survival.json spoilage.store.



static func cdef(item_id: String) -> Dictionary:
	return GameData.item(item_id).get("container", {})


static func is_placeable(item_id: String) -> bool:
	return bool(cdef(item_id).get("placeable", false))


static func carry_full(item_id: String) -> bool:
	return bool(cdef(item_id).get("carry_full", true))


## Columns and rows of a container's slot grid; a container without a grid
## is one row of its slots.
static func grid(item_id: String) -> Vector2i:
	var c := cdef(item_id)
	var g: Array = c.get("grid", [])
	if g.size() == 2:
		return Vector2i(int(g[0]), int(g[1]))
	return Vector2i(maxi(1, int(c.get("slots", 1))), 1)


## Racks (asked for by Block): a container whose "accepts" names the item
## categories that go in (clothing on the clothes rack; tools, weapons and
## ammunition on the tool rack). Everything else takes anything.
static func accepts_cfg(item_id: String) -> Dictionary:
	return cdef(item_id).get("accepts", {})


## Why `item` can't go into a container whose accepts block is `acc`, or "".
static func refuse_item(acc: Dictionary, item: String) -> String:
	if acc.is_empty():
		return ""
	if str(GameData.item(item).get("category", "")) in (acc.get("categories", []) as Array):
		return ""
	if item in (acc.get("items", []) as Array):   # named extras (pouches and baskets on the clothes rack)
		return ""
	return str(acc.get("say", "That doesn't go in there."))


## "clothes" or "tools" for a rack set down as storage, else "".
static func rack_of(e: Dictionary) -> String:
	if is_pit(e):
		return ""
	return str(cdef(str(e.get("item", {}).get("item", ""))).get("rack", ""))


static func pit_cfg() -> Dictionary:
	return Spoilage.cfg().get("store", {})


static func is_pit(e: Dictionary) -> bool:
	return e.has("pit")


static func contents(e: Dictionary) -> Array:
	if is_pit(e):
		return e["contents"]
	return e["item"].get("contents", [])


static func used(e: Dictionary) -> int:
	var n := 0
	for c in contents(e):
		if c != null:
			n += 1
	return n


## Columns and rows of placed storage (a pit's from spoilage.store.pit_grid).
static func grid_of(e: Dictionary) -> Vector2i:
	if is_pit(e):
		var g: Array = pit_cfg().get("pit_grid", [4, 3])
		return Vector2i(int(g[0]), int(g[1]))
	if Canoes.is_canoe(e):
		var n := Canoes.load_slots(e)   # two rows, as long as the log allows
		return Vector2i(ceili(float(n) / 2.0), mini(n, 2))
	return grid(e["item"]["item"])


static func name_of(e: Dictionary) -> String:
	if is_pit(e):
		return "Storage pit lined with %s" % ItemDefs.item_name(e["pit"]).to_lower()
	var st: Dictionary = e["item"]
	return ("Sealed " + ItemDefs.item_name(st["item"]).to_lower()) if bool(st.get("sealed", false)) else ItemDefs.item_name(st["item"])


## How fast food spoils in this storage, against food left out in the shade.
static func spoil_mult(e: Dictionary) -> float:
	if is_pit(e):
		return float(GameData.item(e["pit"])["pit_lining"]["spoil_mult"])
	var pickle := Pickling.jar_mult(e)
	if pickle >= 0.0:
		return pickle   # food under vinegar in a lidded jar (Block, question 612)
	var brine := BrineJars.jar_mult(e)
	if brine >= 0.0:
		return brine   # meat and fish under brine in a lidded jar (Block, question 2012)
	var st: Dictionary = e["item"]
	var c := cdef(st["item"])
	if bool(st.get("sealed", false)) and c.has("sealed_mult"):
		return float(c["sealed_mult"])
	return float(c.get("spoil_mult", 1.0))


static func is_lining(item_id: String) -> bool:
	return GameData.item(item_id).has("pit_lining")


static func lining_count(item_id: String) -> int:
	return int(GameData.item(item_id).get("pit_lining", {}).get("count", 0))


## Nothing else placed on this spot (one list for every placed thing: Block,
## question 1651; PlacedThings).
static func free_spot(a: GameAuthority, pos: Vector3) -> bool:
	return PlacedThings.is_free(a, pos, 0.5)


## Placed storage within half a metre of `pos` (where something else is
## about to be set down: a fire, a trap, a workpiece), or {}.
static func at(a: GameAuthority, pos: Vector3) -> Dictionary:
	for e in a.entities.near(pos, 0.5, "storage"):
		return e
	return {}


## Placed storage resting inside `box` (a block or cell about to be filled),
## or {}. A pit's floor is inside its hole, so filling the hole is refused too.
static func inside(a: GameAuthority, box: AABB) -> Dictionary:
	for e in a.entities.near(box.get_center(), 1.5, "storage"):
		if box.grow(0.001).has_point((e["pos"] as Vector3) + Vector3(0, 0.05, 0)):
			return e
	return {}


## Storage resting near an edit drops onto whatever is below it now (dug
## out from under, it doesn't hang in the air; Settling.items).
static func settle(a: GameAuthority, near: Vector3) -> void:
	for e in a.entities.near(near, 2.5, "storage"):
		var p: Vector3 = e["pos"]
		var y := a.world.ground_height_at(p.x, p.z, p.y + 0.1)
		if Canoes.is_canoe(e):
			y = Canoes.rest_y(a.world, p)   # a canoe on the water stays afloat
		if absf(y - p.y) > 0.001:
			e["pos"] = Vector3(p.x, y, p.z)
			a.entities.changed(int(e["id"]))


static func _top_pos(mc: Vector3i) -> Vector3:
	var c := GameAuthority.micro_center(mc)
	return Vector3(c.x, (mc.y + 1) * VoxelDefs.MICRO_SIZE, c.z)


## Same validation for the authority, the held-container hint and the back-slot
## action. A failed set-down does not touch the container or its contents.
static func placement_refusal(a: GameAuthority, pid: int, item: String, target: Dictionary) -> String:
	if not is_placeable(item):
		return "This container cannot be set down as storage."
	if target.get("kind", "") != "voxel" or target.get("normal", Vector3i.ZERO) != Vector3i.UP or not target.get("micro") is Vector3i:
		return "Set it down on top of the ground."
	var mc: Vector3i = target["micro"]
	var pos := _top_pos(mc)
	if not a._in_reach(pid, pos):
		return "Too far away."
	if TallGrass.placing_blocked(a, item, target):
		return "Tall grass grows here: pull or cut it first."
	var above := mc + Vector3i.UP
	if a.world.get_micro(above.x, above.y, above.z) != VoxelDefs.AIR:
		return "No room above."
	var ground := a.world.get_micro(mc.x, mc.y, mc.z)
	if ground == VoxelDefs.WATER:
		return "Not in the water."
	if ground == VoxelDefs.AIR:
		return "Set it down on top of the ground."
	if not free_spot(a, pos):
		return "There's something there already."
	return ""


## Place a container on the ground, directly from the back or from the hand.
static func set_down(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var held = Inventory.get_slot(a.inventory(pid), addr)
	if held == null:
		return a._fail(pid, "Nothing selected to place.")
	var why := placement_refusal(a, pid, str(held["item"]), target)
	if why != "":
		return a._fail(pid, why)
	var pos := _top_pos(target["micro"])
	var st := Inventory.remove(a.inventory(pid), addr, 1)
	if not st.has("contents"):
		var slots := []
		slots.resize(int(cdef(st["item"]).get("slots", 1)))
		st["contents"] = slots
	a.inventory_changed.emit(pid)
	var ent := {"type": "storage", "pos": pos, "item": st, "by": pid}
	if cdef(st["item"]).has("rack"):
		# A rack stands with its open side toward whoever set it up.
		var pp: Vector3 = a.players[pid]["pos"]
		ent["yaw"] = atan2(pp.x - pos.x, pp.z - pos.z)
	var id := a.entities.add(ent, true)
	if cdef(st["item"]).has("rack"):
		if rack_of(a.entities.get_entity(id)) == "wheel":
			a.feedback.emit(pid, "You set the spinning wheel up. Right-click fibre onto it to load its distaff (the fibre holder), then hold right click at it with an empty hand to spin.")
			return {"ok": true, "action": "set_down_storage", "id": id, "position": pos}
		if rack_of(a.entities.get_entity(id)) == "treadle_wheel":
			a.feedback.emit(pid, "You set the treadle spinning wheel up. Right-click fibre onto it to load its distaff, then hold right click at it with an empty hand to spin.")
			return {"ok": true, "action": "set_down_storage", "id": id, "position": pos}
		if rack_of(a.entities.get_entity(id)) == "loom":
			a.feedback.emit(pid, "You set the loom up. Right-click spun thread onto it to hang the warp (the threads that hang down) and weave cloth.")
			return {"ok": true, "action": "set_down_storage", "id": id, "position": pos}
		a.feedback.emit(pid, "You set the %s up. Right-click %s onto it to hang them there; E opens it." % [
			ItemDefs.item_name(st["item"]).to_lower(), "clothing" if rack_of(a.entities.get_entity(id)) == "clothes" else "tools, weapons or arrows"])
		return {"ok": true, "action": "set_down_storage", "id": id, "position": pos}
	var keep := ""
	if spoil_mult(a.entities.get_entity(id)) < 1.0:
		keep = "  Food keeps longer in it" + ("; its sealed seams keep it much longer." if bool(st.get("sealed", false)) else (
			"; sealing the seams with pitch would keep it longer." if cdef(st["item"]).has("sealed_mult") else "."))
	a.feedback.emit(pid, "You set the %s down. Press E on it to open it.%s" % [ItemDefs.item_name(st["item"]).to_lower(), keep])
	return {"ok": true, "action": "set_down_storage", "id": id, "position": pos}


## A pit floor: the top of a solid cell, with the cell above it open and
## walled in on all four sides (a hole at least one cell deep).
static func is_pit_floor(a: GameAuthority, mc: Vector3i) -> bool:
	var above := mc + Vector3i(0, 1, 0)
	if a.world.get_micro(above.x, above.y, above.z) != VoxelDefs.AIR:
		return false
	for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
		var w: Vector3i = above + d
		if not a.world.is_solid_micro(w.x, w.y, w.z):
			return false
	return true


## Would right-clicking this item here line a storage pit?
static func wants_pit(a: GameAuthority, pid: int, item: String, target: Dictionary) -> bool:
	return is_lining(item) and target.get("kind", "") == "voxel" and target.get("normal", Vector3i.ZERO) == Vector3i(0, 1, 0) \
		and is_pit_floor(a, target["micro"]) and a.count_item(pid, item) >= lining_count(item)


## Right-click lining (birch bark or cut grass, pit_lining in items.json)
## onto the floor of a dug hole: it becomes a storage pit.
static func line_pit(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "")
	var item: String = st["item"]
	var need := lining_count(item)
	if target.get("kind", "") != "voxel" or target.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0) or not is_pit_floor(a, target["micro"]):
		return a._fail(pid, "Line a storage pit on the floor of a hole at least half a block deep, walled in on every side.")
	var pos := _top_pos(target["micro"])
	if not a._in_reach(pid, pos):
		return a._fail(pid, "Too far away.")
	if not free_spot(a, pos):
		return a._fail(pid, "There's something there already.")
	if a.count_item(pid, item) < need:
		return a._fail(pid, "Lining a pit takes %d %s." % [need, ItemDefs.item_name(item).to_lower()])
	Inventory.take_item(inv, item, need)
	a.inventory_changed.emit(pid)
	var g: Array = pit_cfg().get("pit_grid", [4, 3])
	var slots := []
	slots.resize(int(g[0]) * int(g[1]))
	var id := a.entities.add({"type": "storage", "pos": pos, "pit": item, "contents": slots, "by": pid}, true)
	a.feedback.emit(pid, "You line the pit with %s. Press E on it to open it: the cool ground keeps food longer." % ItemDefs.item_name(item).to_lower())
	return {"ok": true, "action": "line_pit", "id": id, "position": pos}


## E on placed storage: open it (the inventory panel shows its grid).
static func open(a: GameAuthority, pid: int, id: int, _e: Dictionary) -> Dictionary:
	a.players[pid]["open_store"] = id
	return {"ok": true, "action": "open_storage", "id": id}


static func close(a: GameAuthority, pid: int) -> void:
	a.players[pid].erase("open_store")


## The storage entity `pid` has open, or {} (and it is closed) if it is gone
## or out of reach.
static func open_entity(a: GameAuthority, pid: int) -> Dictionary:
	var id := int(a.players[pid].get("open_store", -1))
	if id < 0:
		return {}
	var e := a.entities.get_entity(id)
	if e.get("type", "") != "storage" or (a.players[pid]["pos"] as Vector3).distance_to(e["pos"]) > ToolDefs.reach_m():
		close(a, pid)
		return {}
	return e


static func open_id(a: GameAuthority, pid: int) -> int:
	return int(open_entity(a, pid).get("id", -1))


## The player's inventory as Inventory sees it during a move: the same
## arrays (so changes land in the real inventory and the real storage), plus
## the open storage's slots under "store".
static func view(a: GameAuthority, pid: int) -> Dictionary:
	var inv := a.inventory(pid)
	var e := open_entity(a, pid)
	if e.is_empty():
		return inv
	var v := inv.duplicate(false)
	v["store"] = contents(e)
	if not is_pit(e):
		v["store_accepts"] = accepts_cfg(e["item"]["item"])
	return v

## A snapshot of the selected stack, not just its slot number.
## Ordinary spoilage and curing progress may advance while a packet is in
## flight; a change of item, spoilage stage, count, material or tool wear
## must still invalidate the selection.
static func selection_key(st: Variant) -> String:
	if st == null:
		return ""
	var row: Dictionary = st.duplicate(true)
	row.erase("cure")
	if Spoilage.perishable(str(row["item"])):
		row["spoil"] = Spoilage.is_spoiling(row)
	return JSON.stringify(row, "", true, true).sha256_text()


## Capture the container and any explicit source/destination from the view.
## Shift-click has no chosen destination: the host finds space as usual.
static func move_selection(a: GameAuthority, pid: int, from: String, to := "") -> Dictionary:
	var store := open_id(a, pid)
	var v := view(a, pid)
	return {"store": store, "target_store": store, "from": selection_key(Inventory.get_slot(v, from)),
		"to": selection_key(Inventory.get_slot(v, to)) if not to.is_empty() else ""}


static func selection_valid(selection: Dictionary) -> bool:
	return typeof(selection.get("store")) == TYPE_INT and typeof(selection.get("target_store")) == TYPE_INT \
		and typeof(selection.get("from")) == TYPE_STRING and typeof(selection.get("to")) == TYPE_STRING


## Run on the host before any stack mutation or notification. An empty
## selection is for direct, synchronous authority callers (not network RPC).
static func move_refusal(a: GameAuthority, pid: int, from: String, to: String, selection: Dictionary) -> String:
	if selection.is_empty():
		return ""
	var current := open_id(a, pid)
	if not selection_valid(selection) or int(selection["store"]) != current or int(selection["target_store"]) != current:
		return "The open storage changed. Choose the items again."
	if current < 0:
		return ""
	var v := view(a, pid)
	if selection_key(Inventory.get_slot(v, from)) != str(selection["from"]) \
			or (not to.is_empty() and selection_key(Inventory.get_slot(v, to)) != str(selection["to"])):
		return "The storage selection changed. Choose the items again."
	return ""


## A slot move changed the open storage: let the views redraw it. `took` is
## what peek_take saw before the move: the owner is told what was taken out
## (Q530).
static func touched(a: GameAuthority, pid: int, from: String, to: String, took: Dictionary = {}) -> void:
	if Inventory.area_of(from) == "store" or Inventory.area_of(to) == "store":
		var id := int(a.players[pid].get("open_store", -1))
		if id >= 0:
			a.entities.changed(id)
			_tell_taken(a, pid, a.entities.get_entity(id), from, took)


## Before a slot move: the stack in the open storage's slot `from` when it
## is about to leave the storage ({} otherwise).
static func peek_take(a: GameAuthority, pid: int, from: String, to: String) -> Dictionary:
	if Inventory.area_of(from) != "store" or Inventory.area_of(to) == "store":
		return {}
	var e := open_entity(a, pid)
	if e.is_empty() or Ownership.owner_of(e) in [0, pid]:
		return {}
	var st = Inventory.get_slot(view(a, pid), from)
	return {} if st == null else (st as Dictionary).duplicate()


static func _tell_taken(a: GameAuthority, pid: int, e: Dictionary, from: String, took: Dictionary) -> void:
	if took.is_empty() or e.is_empty():
		return
	var left = Inventory.get_slot(view(a, pid), from)
	var n := int(took["count"])
	if left != null and str(left["item"]) == str(took["item"]):
		n -= int(left["count"])
	if n <= 0:
		return
	Ownership.tell_owner(a, e, pid, "took %d %s from your %s." % [n, ItemDefs.item_name(str(took["item"])).to_lower(), name_of(e).to_lower()])


## Right-click an item onto placed storage: put the whole stack in.
static func put(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	if not a._in_reach(pid, Canoes.place_now(e) if Canoes.is_canoe(e) else e["pos"]):
		return a._fail(pid, "Too far away.")
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	if (st as Dictionary).has("contents") and Inventory.used_slots(st) > 0:
		return a._fail(pid, "Empty the %s before you store it." % str(GameData.item(str(st["item"])).get("name", st["item"])).to_lower())
	var v := inv.duplicate(false)
	v["store"] = contents(e)
	if not is_pit(e):
		var why_not := refuse_item(accepts_cfg(e["item"]["item"]), str(st["item"]))
		if why_not != "":
			return a._fail(pid, why_not)
		v["store_accepts"] = accepts_cfg(e["item"]["item"])
	var n := int(st["count"])
	var why := Inventory.quick_move(v, addr)
	var left = Inventory.get_slot(inv, addr)
	var moved := n - (0 if left == null else int(left["count"]))
	if moved <= 0:
		return a._fail(pid, why if why != "" else "The %s is full." % name_of(e).to_lower())
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	return {"ok": true, "action": "store", "id": id, "count": moved}


## Pick the open storage back up. A small basket comes with its contents; a
## big one has to be emptied first.
static func take_up(a: GameAuthority, pid: int) -> Dictionary:
	var e := open_entity(a, pid)
	if e.is_empty():
		return a._fail(pid, "Nothing open to pick up.")
	return take_entity(a, pid, e)


## The panel and hold E have each checked reach before calling this.
## Never temporarily open a store: a failed world pickup must not give
## the player a hidden store view or replace an unrelated open panel.
static func take_entity(a: GameAuthority, pid: int, e: Dictionary) -> Dictionary:
	var why := Haulers.take_up_refusal(e)
	if not why.is_empty():
		return a._fail(pid, why)
	var id := int(e["id"])
	if is_pit(e):
		if used(e) > 0:
			return a._fail(pid, "Empty the pit before you take up its lining.")
		# The lining comes back as one piece; the rest has packed down.
		if a.give_stack(pid, Quality.make_stack(e["pit"], 1)) == 0:
			return a._fail(pid, a._room_for(pid, e["pit"]))
		Ownership.tell_owner(a, e, pid, "took up the lining of your storage pit.")
		if int(a.players[pid].get("open_store", -1)) == id:
			close(a, pid)
		a.entities.remove(id)
		return {"ok": true, "action": "take_up_storage"}
	var st: Dictionary = e["item"]
	var name := ItemDefs.item_name(st["item"]).to_lower()
	if used(e) > 0 and not carry_full(st["item"]):
		return a._fail(pid, "The %s is too big to carry full. Empty it first." % name)
	if a.give_stack(pid, st.duplicate(true)) == 0:
		return a._fail(pid, a._room_for(pid, st["item"]))
	# Only unwind once the frame fits. A partial take leaves the loom usable.
	if Looms.is_loom(e):
		Looms.unwarp(a, pid, id)
	Ownership.tell_owner(a, e, pid, "picked up your %s%s." % [name, " with what was in it" if used(e) > 0 else ""])
	if int(a.players[pid].get("open_store", -1)) == id:
		close(a, pid)
	a.entities.remove(id)
	return {"ok": true, "action": "take_up_storage"}


## Food inside spoils at the storage's rate, out of the sun; a pit is
## cooler. Everything else cures as if carried. True if what shows changed.
static func step(a: GameAuthority, e: Dictionary, hours: float, now_h: float) -> bool:
	if hours <= 0.0 or (used(e) == 0 and Lifting.cargo_of(e).is_empty() and ColdStores.snow_kg(e) <= 0.0):
		return false
	var stacks := []
	for c in contents(e):
		if c != null:
			stacks.append(c)
	stacks.append_array(Lifting.cargo_stacks(e))   # baskets and boxes riding on a hauler or boat (Lifting)
	var changed := false
	for st in stacks:
		if Curing.advance(st, hours, Curing.CARRIED):
			changed = true
	if not is_pit(e) and bool(cdef(e["item"]["item"]).get("dries_garments", false)):
		# Wet fur and leather hung on a clothes rack dry like on a drying rack.
		var fire := Fires.warmth_near(a.entities, e["pos"]) > 0.0
		if Clothing.dry_hung(stacks, hours * SummerHeat.dry_over(a.world, e["pos"], now_h - hours, now_h), fire):   # summer heat (question 3533)
			changed = true
	var place := keep_place(a, e)
	var slices := maxi(1, ceili(hours / Spoilage.STEP_H))
	var dt := hours / slices
	var before := Spoilage._tags(stacks)
	var mult := spoil_mult(e)
	if a.world != null:
		mult *= LimeWash.spoil_mult(a.world, e["pos"])   # a limewashed room keeps food cleaner
	# Snow (ColdStores, question 4303): cold and damp while any is left.
	var pool := float(place.get("snow_kg", 0.0))
	var own := ColdStores.snow_kg(e)
	var shown := ColdStores.shown(own)
	var dry := DampStores.keeps_dry(e)
	# What rides on it keeps food as its own basket, box or jar does (Block, 2026-12-28).
	var own_n := stacks.size() - Lifting.cargo_stacks(e).size()
	var cargo := []   # [stack, the rate in its container, does that keep it dry]
	for c in Lifting.cargo_of(e):
		for st in (c["item"] as Dictionary).get("contents", []):
			if st != null:
				cargo.append([st, spoil_mult(c), DampStores.keeps_dry(c)])
	for i in slices:
		var t := now_h - hours + (i + 0.5) * dt
		var air := open_air_c(place, t)
		var snowy := pool > 0.0
		var m := Spoilage.temp_mult(ColdStores.chill_c(air) if snowy else air) * mult
		var wet := bool(place["damp"]) or (snowy and not dry) or DampStores.rained_on(bool(place["open_sky"]), place["where"], t)
		if snowy:
			var melted := minf(pool, ColdStores.melt_kg(air, dt))
			own -= melted * (own / pool)
			pool -= melted
		for k in own_n:
			var st: Dictionary = stacks[k]
			if Spoilage.advance(st, dt, m * DampStores.mult(str(st["item"]), wet)):   # damp moulds dried food (question 4301)
				changed = true
		for r in cargo:
			if Spoilage.advance(r[0], dt, m * float(r[1]) * DampStores.mult(str(r[0]["item"]), wet and not bool(r[2]))):
				changed = true
	if Pickling.soak(e, hours):
		changed = true
	if BrineJars.soak(e, hours):
		changed = true
	for c in Lifting.cargo_of(e):   # a jar goes on pickling on a cart
		if Pickling.soak(c, hours) or BrineJars.soak(c, hours):
			changed = true
	if ColdStores.snow_kg(e) > 0.0:
		ColdStores.set_snow(e, own)
		changed = changed or ColdStores.shown(ColdStores.snow_kg(e)) != shown
	return changed or Spoilage._tags(stacks) != before


## Where placed storage keeps what is in it, for `keep_air_c`: a pit's cooler
## ground, a cellar's or cave's share of the deep ground, the latitude.
## A store room (StoreRooms; Kyle, 2026-12-24) evens out the day and, sunk
## into the ground, pulls toward the deep ground like a shallow cellar.
static func keep_place(a: GameAuthority, e: Dictionary) -> Dictionary:
	var room := StoreRooms.at(a, e["pos"])   # a cellar's share, or a store room's
	var cave := Caves.air_pull(a.world, e["pos"])
	var cellar := maxf(float(room["earth"]), cave)   # deep in a cave too (question 664)
	# Damp or dry (Kyle, question 4301): rain only reaches what stands open to the sky.
	var open_sky := not DampStores.keeps_dry(e) and not is_pit(e) and Weather.exposed(a.world, e["pos"])
	return {"cool": float(pit_cfg().get("pit_cool_c", 0.0)) if is_pit(e) else 0.0, "cellar": cellar,
		"snow_kg": ColdStores.pool_kg(a, e, room),   # packed snow (question 4303)
		"even": float(room["even"]), "heat_c": float(room.get("heat_c", 0.0)),   # a fire in the room (question 4300)
		"damp": DampStores.damp_place(e, room, cave), "open_sky": open_sky, "where": Weather.place(a.world, e["pos"]),
		"lat": Climate.latitude_at(a.world, e["pos"]), "up_c": Climate.cool_at(a.world, e["pos"])}   # the air and ground where it stands


## The temperature (°C) things in placed storage feel at game hour `t`.
static func keep_air_c(place: Dictionary, t: float) -> float:
	var air := open_air_c(place, t)
	return ColdStores.chill_c(air) if float(place.get("snow_kg", 0.0)) > 0.0 else air


## The same without any packed snow: what melts it (ColdStores).
static func open_air_c(place: Dictionary, t: float) -> float:
	var lat := float(place["lat"])
	var up := float(place.get("up_c", 0.0))   # colder up high (question 3225)
	var air := Survival.air_c(t, lat, up)
	# A cellar holds food near the deep ground's temperature (Cellars); a store
	# room evens out the day and, sunk in, leans toward the ground (StoreRooms).
	air = StoreRooms.keep_c(air, t, float(place["cellar"]), float(place.get("even", 0.0)), lat, up)
	return air - float(place["cool"]) + float(place.get("heat_c", 0.0))


## The damp line for the target box (DampStores, question 4301), or "" when
## the store is dry or holds no food.
static func damp_line(a: GameAuthority, e: Dictionary) -> String:
	if a == null or a.clock == null or Raiders.food_portions(e) == 0:
		return ""
	var place := keep_place(a, e)
	var snowy := float(place.get("snow_kg", 0.0)) > 0.0 and not DampStores.keeps_dry(e)
	return DampStores.line(bool(place["damp"]) or snowy, DampStores.rained_on(bool(place["open_sky"]), place["where"], a.clock.hours))


## Player-facing lines for the HUD.
static func describe(e: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var keep := ""
	if spoil_mult(e) < 1.0:
		keep = " Food keeps about %.1fx as long as left out." % (1.0 / maxf(0.01, spoil_mult(e)))
	out.append("%s: %d of %d slots used.%s" % [name_of(e), used(e), contents(e).size(), keep])
	var r := Raiders.describe(e)
	if r != "":
		out.append(r)
	var pk := Pickling.describe(e)
	if pk != "":
		out.append(pk)
	var bj := BrineJars.describe(e)
	if bj != "":
		out.append(bj)
	return out


# --- right click (RmbTable) ----------------------------------------------


static func rmb_put() -> RmbRow:
	return RmbRow.make("storage.put",
		func(_c: RmbClick) -> bool: return true,
		func(c: RmbClick) -> Dictionary: return Storage.put(c.a, c.pid, c.id, c.e, c.addr)).at("storage")


static func rmb_line_pit() -> RmbRow:
	return RmbRow.make("storage.line_pit",
		func(c: RmbClick) -> bool: return Storage.wants_pit(c.a, c.pid, c.item, c.target),
		func(c: RmbClick) -> Dictionary: return Storage.line_pit(c.a, c.pid, c.addr, c.target)).sent()


static func rmb_set_down() -> RmbRow:
	return RmbRow.make("storage.set_down",
		func(c: RmbClick) -> bool: return Storage.is_placeable(c.item),
		func(c: RmbClick) -> Dictionary: return Storage.set_down(c.a, c.pid, c.addr, c.target)).sent()
