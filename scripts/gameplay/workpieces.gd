class_name Workpieces
extends RefCounted
## The crafting side of GameAuthority (Milestone 2). GameAuthority's
## request_* functions forward here; these helpers validate and change state
## only through the authority they are given, so the one-gateway rule holds.
## Rules live in Crafting (static, data-driven).

const MIN_GAP := 0.45   # metres between two workpieces


## Right-click with craftable stock selected: lay one unit on the aimed
## surface as a workpiece.
static func place(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	var spot := surface_at(a, target)
	if spot.has("error"):
		return a._fail(pid, spot["error"])
	var pos: Vector3 = spot["pos"]
	if not a._in_reach(pid, pos):
		return a._fail(pid, "Too far away.")
	for e in a.entities.of_type("workpiece"):
		if (e["pos"] as Vector3).distance_to(pos) < MIN_GAP:
			return a._fail(pid, "There's already a workpiece there.")
	var piece := Inventory.remove(inv, addr, 1)
	a.inventory_changed.emit(pid)
	var id := a.entities.add(Crafting.make_workpiece(piece, pos, spot["surface"]), true)
	var choices := GameData.recipes_for_input(piece["item"])
	if choices.size() == 1:
		choose(a, pid, id, choices[0])
	a.feedback.emit(pid, next_step_text(piece["item"], spot.get("where", "down"), choices))
	return {"ok": true, "action": "workpiece", "id": id, "position": pos, "surface": spot["surface"]}


## The message after laying stock down: what it is on ("on the stump") and
## what to do next.
static func next_step_text(item: String, where: String, choices: Array) -> String:
	var head := "Laid the %s %s." % [ItemDefs.item_name(item).to_lower(), where]
	if choices.size() != 1:
		return head + " Press E on it to choose what to make."
	var r := GameData.recipe(choices[0])
	var made: String = r["name"]
	if r["kind"] == "pattern":
		return head + " Press E on it to work it into: %s." % made
	var hand := "with an empty hand or any tool" if r.get("tool", "") == "" else "with %s selected" % Crafting.tool_word(r)
	return head + " Hold left mouse on it %s to make: %s. E on it shows the details." % [hand, made]


## Where a workpiece would lie: {"pos", "surface"} or {"error"}.
static func surface_at(a: GameAuthority, target: Dictionary) -> Dictionary:
	match target.get("kind", ""):
		"voxel":
			var n: Vector3i = target["normal"]
			if n != Vector3i(0, 1, 0):
				return {"error": "Lay it on top of something: the ground, a rock, a stump or a log."}
			var mc: Vector3i = target["micro"]
			var above := mc + Vector3i(0, 1, 0)
			if a.world.get_micro(above.x, above.y, above.z) != VoxelDefs.AIR:
				return {"error": "No room on top."}
			var m := a.world.get_micro(mc.x, mc.y, mc.z)
			var surf := "stone" if VoxelDefs.HARVEST_CLASS[m] == VoxelDefs.CLASS_STONE else "ground"
			var hit: Vector3 = target.get("position", GameAuthority.micro_center(mc))
			var c := GameAuthority.micro_center(mc)
			return {"pos": Vector3(clampf(hit.x, c.x - 0.2, c.x + 0.2), (mc.y + 1) * VoxelDefs.MICRO_SIZE,
				clampf(hit.z, c.z - 0.2, c.z + 0.2)), "surface": surf,
				"where": "on the rock" if surf == "stone" else "on the ground"}
		"entity":
			var e := a.entities.get_entity(int(target["id"]))
			match e.get("type", ""):
				"stump":
					return {"pos": (e["pos"] as Vector3) + Vector3(0, float(e["height"]), 0), "surface": "wood", "where": "on the stump"}
				"log":
					var hit: Vector3 = target.get("position", e["pos"])
					return {"pos": Vector3(hit.x, float((e["pos"] as Vector3).y) + float(e["radius"]), hit.z), "surface": "wood", "where": "on the log"}
	return {"error": "Lay it on the ground, a rock, a stump or a log."}


static func _reach_wp(a: GameAuthority, pid: int, id: int) -> Dictionary:
	var e := a.entities.get_entity(id)
	if e.get("type", "") != "workpiece":
		return {}
	if not a._in_reach(pid, e["pos"]):
		a._fail(pid, "Too far away.")
		return {}
	return e


static func choose(a: GameAuthority, pid: int, id: int, rid: String) -> Dictionary:
	var e := _reach_wp(a, pid, id)
	if e.is_empty():
		return a._fail(pid, "")
	var why := Crafting.choose(e, rid)
	if why != "":
		return a._fail(pid, why)
	a.entities.changed(id)
	var r := Crafting.recipe_of(e)
	var miss := _missing_extras(a, pid, r)
	if miss != "":
		a.feedback.emit(pid, "%s also needs %s from your inventory when it's finished." % [r["name"], miss])
	return {"ok": true, "action": "choose", "recipe": rid}


## Pattern work: knock or carve away one cell with the held tool.
static func strike(a: GameAuthority, pid: int, id: int, cell: int) -> Dictionary:
	var e := _reach_wp(a, pid, id)
	if e.is_empty():
		return a._fail(pid, "")
	var why := Crafting.refuse_strike(e, cell)
	if why != "":
		return a._fail(pid, why)
	var r := Crafting.recipe_of(e)
	var ht := a.held_tool(pid)
	if not Crafting.tool_ok(r, ht[0]):
		return a._fail(pid, "Hold %s on the hotbar to do this." % Crafting.tool_word(r))
	if not a._rate_ok(pid, Crafting.strike_seconds(r, ht[0], ht[1])):
		return {"ok": false, "reason": "rate"}
	var res := Crafting.strike(e, cell, ht[1])
	var out := {"ok": true, "action": "strike", "mistake": res["mistake"], "extra": res["extra"],
		"progress": Crafting.progress(e)}
	if int(res["mistake"]) > 0:
		a.feedback.emit(pid, "That took off part of the outline (mistakes %d of %d allowed)." % [int(e["mistakes"]), int(r.get("max_mistakes", 3))])
	a._wear_held(pid, ht[0], -1, out)
	if res["ruined"]:
		a.entities.remove(id)
		a.feedback.emit(pid, "Too many mistakes: the %s is ruined." % ItemDefs.item_name(e["src"]["item"]).to_lower())
		out["ruined"] = true
		return out
	if res["done"]:
		return _finish(a, pid, id, e, ht, out)
	a.entities.changed(id)
	return out


## Steps work: one swing (hold LMB on the workpiece).
static func swing(a: GameAuthority, pid: int, id: int) -> Dictionary:
	var e := _reach_wp(a, pid, id)
	if e.is_empty():
		return a._fail(pid, "")
	var r := Crafting.recipe_of(e)
	if r.is_empty():
		return a._fail(pid, "Press E to choose what to make from it.")
	if r["kind"] == "pattern":
		return a._fail(pid, "Press E to work it.")
	var ht := a.held_tool(pid)
	if not Crafting.tool_ok(r, ht[0]):
		return a._fail(pid, "Hold %s on the hotbar to do this." % Crafting.tool_word(r))
	var miss := _missing_extras(a, pid, r)
	if miss != "" and int(e["hits"]) + 1 >= int(r["hits"]):
		return a._fail(pid, "You need %s to finish it." % miss)
	if not a._rate_ok(pid, Crafting.strike_seconds(r, ht[0], ht[1])):
		return {"ok": false, "reason": "rate"}
	e["hits"] = int(e["hits"]) + 1
	var out := {"ok": true, "action": "craft", "progress": Crafting.progress(e)}
	if r["tool"] != "":
		a._wear_held(pid, ht[0], -1, out)
	if int(e["hits"]) >= int(r["hits"]):
		return _finish(a, pid, id, e, ht, out)
	a.entities.changed(id)
	return out


## Seconds between swings or strikes on this workpiece with the held tool.
static func swing_seconds(a: GameAuthority, pid: int, e: Dictionary) -> float:
	var r := Crafting.recipe_of(e)
	if r.is_empty():
		return 0.0
	var ht := a.held_tool(pid)
	if not Crafting.tool_ok(r, ht[0]):
		return 0.0
	return Crafting.strike_seconds(r, ht[0], ht[1])


## Pick an untouched workpiece back up, or abandon a started one.
static func take_back(a: GameAuthority, pid: int, id: int) -> Dictionary:
	var e := _reach_wp(a, pid, id)
	if e.is_empty():
		return a._fail(pid, "")
	if Crafting.started(e):
		a.entities.remove(id)
		a.feedback.emit(pid, "You abandon the half-worked %s." % ItemDefs.item_name(e["src"]["item"]).to_lower())
		return {"ok": true, "action": "abandon"}
	if a.give_stack(pid, e["src"]) == 0:
		return a._fail(pid, a._room_for(pid, e["src"]["item"]))
	a.entities.remove(id)
	return {"ok": true, "action": "take"}


static func _missing_extras(a: GameAuthority, pid: int, r: Dictionary) -> String:
	var miss := PackedStringArray()
	var ex: Dictionary = r.get("extras", {})
	for k in ex:
		var have := a.count_item(pid, k)
		if have < int(ex[k]):
			miss.append("%d more %s" % [int(ex[k]) - have, ItemDefs.item_name(k).to_lower()])
	return ", ".join(miss)


static func _finish(a: GameAuthority, pid: int, id: int, e: Dictionary, ht: Array, out: Dictionary) -> Dictionary:
	var r := Crafting.recipe_of(e)
	var miss := _missing_extras(a, pid, r)
	if miss != "":
		a.entities.changed(id)
		return a._fail(pid, "You need %s to finish it." % miss)
	var extras := {}
	var ex: Dictionary = r.get("extras", {})
	for k in ex:
		extras[k] = Inventory.take_item(a.inventory(pid), k, int(ex[k]))
	var st := Crafting.output_stack(e, extras, ht[0], ht[1], a.craft_mods(pid))
	a.entities.remove(id)
	out["completed"] = true
	out["output"] = st
	var n := a.give_stack(pid, st)
	if n < int(st["count"]):
		var rest := st.duplicate(true)
		rest["count"] = int(st["count"]) - n
		out["item_entity"] = a._spawn_item(rest, e["pos"])
	a.inventory_changed.emit(pid)
	a.feedback.emit(pid, "Made: %s.%s" % [Inventory.label(st), "" if n == int(st["count"]) else "  No room: left where you worked."])
	return out
