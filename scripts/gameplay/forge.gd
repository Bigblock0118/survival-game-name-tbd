class_name Forge
extends RefCounted
## The smith's forge hearth, Iron Age step 2 (asked for by Block,
## 2026-12-27; docs/roadmap/iron-forge.md, questions 99801 to 99807).
##
## Built on a cold fire pit (question 99801 (b): a raised, waist-high hearth
## of stone or fired brick with a chimney hood, worked standing): a
## cut-stone or fired-brick block is right-clicked onto the pit for each
## course, all of one kind, then a fired tuyere is set through its side for
## the blower, then the hood goes up over the back of it. The pit stays the
## fire: fuel is fed and lit in it as in any fire, and it burns in the bowl at
## the hearth's top.
##
## Iron's hot stages work only beside a forge hearth with a blower going
## (question 99802 (a): `blown_near`); copper and bronze still forge beside a
## plain fire. Any blower that keeps the fire's blast up counts: a hand
## bellows, pot bellows, mill bellows or the wooden fan (Machines "fan").
## How hot the piece gets is the fire's own heat (FireHeat.temp_c): charcoal
## and the blast make it hotter (IronHeat).
##
## State on the fire entity: e["forge"] = {"courses", "mat" ("stone" or
## "brick"), "laid": [block item ids laid, in order], "tuyere" (bool),
## "hood" (bool), "fired" (present once it has burned complete)}.
## Numbers in data/metal.json "forge".

const MATS := ["stone", "brick"]


static func cfg() -> Dictionary:
	return GameData.metal_cfg("forge")


static func of(e: Dictionary) -> Dictionary:
	return e.get("forge", {})


static func built(e: Dictionary) -> bool:
	return e.has("forge")


static func courses(e: Dictionary) -> int:
	return int(of(e).get("courses", 0))


static func walls_done(e: Dictionary) -> bool:
	return built(e) and courses(e) >= int(cfg()["courses"])


## Hearth, tuyere and hood all done: a working forge.
static func complete(e: Dictionary) -> bool:
	return walls_done(e) and bool(of(e).get("tuyere", false)) and bool(of(e).get("hood", false))


## True while the fire in a forge glows white-hot under the blast (its kept
## heat_c, so clients read it too): drawn as a glow in the bowl.
static func hot(e: Dictionary) -> bool:
	return built(e) and _burning(e) and float(e.get("heat_c", 0.0)) >= 1100.0


## "stone" or "brick" for a block item that builds a forge, else "".
static func mat_of(item_id: String) -> String:
	var c := cfg()
	if (c["stone_items"] as Array).has(item_id):
		return "stone"
	if (c["brick_items"] as Array).has(item_id):
		return "brick"
	return ""


static func _hot_pit(e: Dictionary) -> bool:
	return str(e.get("stage", "out")) in Fires.BURNING or str(e.get("stage", "out")) == "embers"


static func _burning(e: Dictionary) -> bool:
	return str(e.get("stage", "out")) in ["kindling", "fuel", "embers"]


## What a pit with a forge on it turns away (another furnace, a kiln, oven or
## bloomery, pots, stones or ore to bury or roast), so those right-clicks
## reach `use` and say why.
static func _blocked(item_id: String) -> bool:
	if Smelting.is_crucible(item_id) or Pottery.fires(item_id) or HeatTreating.buries(item_id) or OreRoasting.into(item_id) != "":
		return true
	var fu: Dictionary = GameData.item(item_id).get("furnace", {})
	if fu.has("lining") or fu.has("shaft"):
		return true
	return item_id == str(Kiln.cfg()["brick_item"]) or item_id == str(Bloomery.cfg()["clay_item"]) or Oven.wants(item_id, {"type": "fire"})


## Whether a right-click of this item on this fire is forge work.
static func wants(item_id: String, e: Dictionary) -> bool:
	if e.get("type", "") != "fire":
		return false
	if mat_of(item_id) != "":
		return not complete(e) and not Bloomery.built(e) and not Kiln.built(e) and not Oven.built(e)
	if not built(e):
		return false
	if item_id == str(cfg()["tuyere_item"]):
		return true
	return _blocked(item_id)


## Why the first course can't go down here, or "": like the bloomery, the pit
## must be bare and cold with open ground round it and headroom above.
static func refusal(a: GameAuthority, id: int, e: Dictionary) -> String:
	if _hot_pit(e):
		return "Let the fire die and the pit cool before you build round it."
	if built(e):
		return ""
	if Kiln.built(e):
		return "An updraft kiln stands round this pit already."
	if Oven.built(e):
		return "A clay oven stands over this pit already."
	if Bloomery.built(e):
		return "A bloomery stands round this pit already."
	if Furnace.lined(e) or not Smelting.crucible_of(e).is_empty() or not Pottery.pieces(e).is_empty() or Boiling.has_pot(e) \
			or not (e.get("stones", []) as Array).is_empty() or not HeatTreating.buried(e).is_empty() or not OreRoasting.pieces(e).is_empty():
		return "Clear the pit first: take out what is in it (E)."
	var c := cfg()
	var p: Vector3 = e["pos"]
	var r := float(c["clear_m"])
	var y0 := floori((p.y + 0.01) / 0.5)
	var y1 := floori((p.y + float(c["clear_h"]) - 0.01) / 0.5)
	for mx in range(floori((p.x - r) / 0.5), floori((p.x + r - 0.001) / 0.5) + 1):
		for mz in range(floori((p.z - r) / 0.5), floori((p.z + r - 0.001) / 0.5) + 1):
			for my in range(y0, y1 + 1):
				if VoxelDefs.solid(a.world.get_micro(mx, my, mz)):
					return "A forge needs open ground round the pit and %s of headroom for its hood." % Units.length(float(c["clear_h"]))
	if not PlacedThings.is_free(a, p, r + 0.3, id):
		return "Something stands too close to the pit for a forge to go round it."
	return ""


## Why a right-click of this item on this forge would be refused, or "" (the
## target box asks too, so it says the same).
static func use_refusal(a: GameAuthority, id: int, e: Dictionary, item_id: String) -> String:
	var c := cfg()
	var mat := mat_of(item_id)
	if mat != "":
		if complete(e):
			return "The forge is finished."
		var have := str(of(e).get("mat", mat))
		if built(e) and have != mat:
			return "This forge is %s: build it on with %s." % [have, "cut-stone blocks" if have == "stone" else "fired-brick blocks"]
		if walls_done(e) and not bool(of(e).get("tuyere", false)):
			return "Set a fired tuyere through the hearth's side first, then build the hood."
		if _hot_pit(e):
			return "Let the fire die and the pit cool before you build on it."
		return refusal(a, id, e)
	if item_id == str(c["tuyere_item"]):
		if not walls_done(e):
			return "Build the hearth up first (%d of %d courses): the tuyere goes through its side." % [courses(e), int(c["courses"])]
		if bool(of(e).get("tuyere", false)):
			return "The forge has its tuyere already."
		return "Let the forge cool first." if _hot_pit(e) else ""
	return "A forge hearth stands on this pit: it heats iron for the anvil, nothing else. Take it down (hold E, when cold) to use the pit for anything else."


static func use(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	if not a._in_reach(pid, a._closest_on(pid, EntityManager.aabb_of(e))):
		return a._fail(pid, "Too far away.")
	var item: String = st["item"]
	var why := use_refusal(a, id, e, item)
	if why != "":
		return a._fail(pid, why)
	if mat_of(item) != "":
		return _lay(a, pid, id, e, addr)
	return _set_tuyere(a, pid, id, e, addr)


## One block: a course of the hearth, or once the tuyere is in, the hood
## (hood_blocks blocks at once).
static func _lay(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var c := cfg()
	var inv := a.inventory(pid)
	var item := str(Inventory.get_slot(inv, addr)["item"])
	var mat := mat_of(item)
	var hood := walls_done(e)
	var need := int(c["hood_blocks"]) if hood else 1
	if Inventory.count_item(inv, item) < need:
		return a._fail(pid, "The hood takes %d %s." % [need, ItemDefs.item_name(item).to_lower() + "s"])
	Inventory.take_item(inv, item, need)
	if not built(e):
		e["forge"] = {"courses": 0, "mat": mat, "laid": [], "tuyere": false, "hood": false}
	var f := of(e)
	var laid: Array = f["laid"]
	for _i in need:
		laid.append(item)
	var text := ""
	if hood:
		f["hood"] = true
		Journal.note(a, pid, "forge")
		text = "You raise the hood over the back of the hearth and carry its chimney up: the forge is finished. Light charcoal or coal in its bowl, keep a blower going at the tuyere, and work iron on an anvil beside it."
	else:
		f["courses"] = int(f["courses"]) + 1
		var n := int(f["courses"])
		var total := int(c["courses"])
		if n == 1:
			text = "You lay the first course of the forge round the fire pit: a raised hearth goes up round it, the pit its fire. It takes %d courses, then a tuyere through its side, then a hood of %d blocks." % [total, int(c["hood_blocks"])]
		elif n < total:
			text = "You lay course %d of %d of the forge hearth." % [n, total]
		else:
			text = "You lay the last course: the hearth stands waist high round its fire bowl. Now set a fired tuyere through its side for the blower."
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, text)
	return {"ok": true, "action": "build_forge", "id": id, "courses": courses(e), "hood": bool(f["hood"])}


static func _set_tuyere(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	Inventory.remove(a.inventory(pid), addr, 1)
	of(e)["tuyere"] = true
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You set the tuyere through the hearth's side, low, into the fire bowl: set a blower facing it. Now raise the hood over the back (%d blocks)." % int(cfg()["hood_blocks"]))
	return {"ok": true, "action": "set_forge_tuyere", "id": id}


## A complete forge burning with a blower going (`a` may be null: never).
static func blown(a: GameAuthority, e: Dictionary) -> bool:
	return complete(e) and _burning(e) and Smelting.blasting(a, e)


## The hottest blown forge within work_m of `pos`, or {}.
static func blown_near(a: GameAuthority, pos: Vector3, radius := -1.0) -> Dictionary:
	var r := float(cfg()["work_m"]) if radius < 0.0 else radius
	var best := {}
	var best_t := -INF
	for f: Dictionary in a.entities.near(pos, r, "fire"):
		if not blown(a, f):
			continue
		var t := FireHeat.temp_c(a, f)
		if t > best_t:
			best_t = t
			best = f
	return best


## Any complete forge within work_m of `pos`, blown or not, or {} (to say
## what's missing).
static func near(a: GameAuthority, pos: Vector3) -> Dictionary:
	for f: Dictionary in a.entities.near(pos, float(cfg()["work_m"]), "fire"):
		if complete(f):
			return f
	return {}


## The fire pass (Fires.step_all): note that a complete forge has burned, so
## it is drawn sooty from then on.
static func step(e: Dictionary) -> void:
	if complete(e) and _burning(e) and not of(e).has("fired"):
		of(e)["fired"] = true


## Hold E on a cold forge: take it down. Every block and the tuyere come back
## (stone and fired brick don't change in the fire).
static func take_down(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if not built(e):
		return {}
	if _hot_pit(e):
		return a._fail(pid, "Not while the forge is burning.")
	if not ((e["lay"] as Array).is_empty() and (e["tinder"] as Dictionary).is_empty()):
		return a._fail(pid, "Take the fuel out of the hearth first (E).")
	var f := of(e)
	var at := (e["pos"] as Vector3) + Vector3(0.0, 0.05, 0.75)
	var counts := {}
	for it in f.get("laid", []):
		counts[str(it)] = int(counts.get(str(it), 0)) + 1
	for it in counts:
		Smelting._give(a, pid, Quality.make_stack(str(it), int(counts[it])), at)
	var back := " The blocks come away whole."
	if bool(f.get("tuyere", false)):
		Smelting._give(a, pid, Quality.make_stack(str(cfg()["tuyere_item"]), 1), at)
		back += " You save the tuyere."
	e.erase("forge")
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You take the forge down.%s" % back)
	return {"ok": true, "action": "take_down_forge", "id": id}


## What the fire's look depends on here, so the view redraws when it changes
## (Fires.step_all).
static func look_key(e: Dictionary) -> String:
	return ForgeModels.key(e)


## The box the crosshair, reach and the mover use: the hearth as far as it
## has risen, and the hood once it is up.
static func aabb(e: Dictionary) -> AABB:
	var p: Vector3 = e["pos"]
	var h := ForgeModels.COURSE_H * float(maxi(1, courses(e)))
	if bool(of(e).get("hood", false)):
		h = ForgeModels.STACK_TOP
	return AABB(p - Vector3(ForgeModels.HALF, 0, ForgeModels.HALF), Vector3(2.0 * ForgeModels.HALF, h, 2.0 * ForgeModels.HALF))


## A line for the fire's inspect text.
static func describe(e: Dictionary) -> String:
	if not built(e):
		return ""
	var c := cfg()
	var what := "stone" if str(of(e).get("mat", "stone")) == "stone" else "fired-brick"
	if not walls_done(e):
		return "A %s forge hearth going up round the pit: %d of %d courses." % [what, courses(e), int(c["courses"])]
	if not bool(of(e).get("tuyere", false)):
		return "A %s forge hearth, waist high: set a fired tuyere through its side." % what
	if not bool(of(e).get("hood", false)):
		return "A %s forge hearth with its tuyere: raise the hood over it (%d blocks)." % [what, int(c["hood_blocks"])]
	var parts := PackedStringArray()
	parts.append("A %s forge hearth with a hood." % what)
	if _burning(e):
		if float(e.get("heat_c", 0.0)) > float(Smelting.cfg()["charcoal_c"]):
			parts.append("The blast roars in the bowl: hot enough to work iron on an anvil beside it.")
		else:
			parts.append("Iron needs a blower going at the tuyere as well.")
		if float(e.get("coal", 0.0)) < float(Smelting.cfg()["reduce_coal"]):
			parts.append("Charcoal, coal or coke burns hotter than wood here.")
	else:
		parts.append("Light charcoal or coal in its bowl and keep a blower going at the tuyere to work iron.")
	return "  ".join(parts)
