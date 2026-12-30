class_name Pounding
extends RefCounted
## Threshing floors and crushing stones (asked for by Block, 2026-12-21: "lets
## add juicing, threshing and crushing systems next"): places on the ground
## where things are worked by swinging the held thing at them, like the
## mortar but for heaps and heavy work. Called through the authority
## (request_place, request_swing, request_interact), so every change still
## goes through it.
##
## Two kinds, numbers in data/survival.json "pounding":
## - threshing floor (Block, question 1480: beat, then winnow): cereal ears
##   right-clicked onto packed earth, a trail, bare rock, or a rawhide or reed
##   mat lying on the ground make a floor there. Beaten with a stick or club
##   (`threshes_into`) they come apart into husked grain and straw; the husked
##   grain tossed in a winnowing basket (`winnows_into`) gives clean grain and
##   chaff, faster in a breeze (Wind) and slowly in still air.
## - crushing stone (Block, question 1485): a flat stone set down like the
##   mortar. Ore, bones, shells and rubble right-clicked onto it are crushed
##   with a maul or hammerstone (`crushes_into`).
##
## A place is an entity {"type": "pounding", "kind", "pos", "stack": the
## hide, mat or stone it lies on ({} for bare ground), "heap": [stacks lying
## on it], "work": {step: work done on the current portion}}. An item's entry
## for a step, e.g. "threshes_into": {"item", "count", "takes", "work",
## "also": {item: count}}, says what `takes` portions become after `work`.
## A mill's trip hammer could drive a step later through `work_step`
## (question 1473 on the mills branch, and the mechanical power thread), with no player.

const TYPE := "pounding"
const FLOOR := "threshing_floor"
const STONE := "crushing_stone"
const QUERN := "saddle_quern"


static func cfg() -> Dictionary:
	return Survival.cfg("pounding")


static func kind_cfg(kind: String) -> Dictionary:
	return cfg().get(kind, {})


static func steps_of(kind: String) -> Dictionary:
	return kind_cfg(kind).get("steps", {})


static func kinds() -> Array:
	return [FLOOR, STONE, QUERN]


## An item's entry for a step key ("threshes_into"...), or {}.
static func how(item_id: String, key: String) -> Dictionary:
	var v = GameData.item(item_id).get(key, {})
	return v if v is Dictionary else {}


## The step of `kind` that works `item_id` ("" if none).
static func step_of_item(kind: String, item_id: String) -> String:
	var steps := steps_of(kind)
	for s in steps:
		if not how(item_id, str(steps[s]["key"])).is_empty():
			return str(s)
	return ""


static func works(kind: String, item_id: String) -> bool:
	return step_of_item(kind, item_id) != ""


## The step the held item does on `kind` ("" if it does none).
static func step_of_tool(kind: String, held: String) -> String:
	var steps := steps_of(kind)
	for s in steps:
		if (steps[s]["tools"] as Dictionary).has(held):
			return str(s)
	return ""


static func held_item(a: GameAuthority, pid: int) -> String:
	var st = Inventory.held(a.inventory(pid))
	return "" if st == null else str(st["item"])


## A hide or mat that a threshing floor can be laid on.
static func is_floor_base(item_id: String) -> bool:
	var k := kind_cfg(FLOOR)
	if item_id in (k.get("bases", []) as Array):
		return true
	for suf in k.get("base_suffixes", []):
		if item_id.ends_with(str(suf)):
			return true
	return false


## The kind of place a stone item is set down as (the crushing stone, the
## saddle quern), or "".
static func stone_kind_of(item_id: String) -> String:
	for k in [STONE, QUERN]:
		if item_id == str(kind_cfg(k).get("item", "")):
			return k
	return ""


static func is_stone_item(item_id: String) -> bool:
	return stone_kind_of(item_id) != ""


## True for the kinds that are a stone lying on the ground (not a floor).
static func is_stone_kind(kind: String) -> bool:
	return kind == STONE or kind == QUERN


## Ground hard enough to thresh on bare: packed earth, a trail, bare rock.
static func floor_ground(m: int) -> bool:
	if m == VoxelDefs.AIR:
		return false
	if VoxelDefs.harvest_class(m) == VoxelDefs.CLASS_STONE:
		return true
	return BlockRegistry.type_name(m) in (kind_cfg(FLOOR).get("ground", []) as Array)


## Portions on the place still waiting for some step.
static func unworked(e: Dictionary) -> int:
	var n := 0
	for st in e["heap"]:
		if works(str(e["kind"]), str(st["item"])):
			n += int(st["count"])
	return n


## Right-click something to thresh or winnow onto hard ground or a hide or
## mat lying on the ground: start a threshing floor there.
static func wants_floor(a: GameAuthority, item: String, target: Dictionary) -> bool:
	if not works(FLOOR, item):
		return false
	match str(target.get("kind", "")):
		"voxel":
			if target.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0):
				return false
			var mc: Vector3i = target["micro"]
			return floor_ground(a.world.get_micro(mc.x, mc.y, mc.z))
		"entity":
			var e := a.entities.get_entity(int(target["id"]))
			return str(e.get("type", "")) == "item" and is_floor_base(str(e.get("item", "")))
	return false


static func _clear_here(a: GameAuthority, pos: Vector3, skip := -1) -> bool:
	return PlacedThings.is_free(a, pos, 0.6, skip)   # one list for every placed thing (Block, question 1651)


## Start a threshing floor where `target` is and put the held stack on it.
static func lay_floor(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var pos: Vector3
	var base := {}
	var from_item := -1
	if str(target.get("kind", "")) == "entity":
		from_item = int(target["id"])
		var ie := a.entities.get_entity(from_item)
		pos = ie["pos"]
		if not a._in_reach(pid, pos):
			return a._fail(pid, "Too far away.")
		if not _clear_here(a, pos, from_item):
			return a._fail(pid, "There's something there already.")
		base = Inventory.piece_of(ie, 1)
		for k in ["type", "pos", "id"]:
			base.erase(k)
		ie["count"] = int(ie.get("count", 1)) - 1
		if int(ie["count"]) <= 0:
			a.entities.remove(from_item)
		else:
			a.entities.changed(from_item)
	else:
		var mc: Vector3i = target["micro"]
		var above := mc + Vector3i(0, 1, 0)
		if a.world.get_micro(above.x, above.y, above.z) != VoxelDefs.AIR:
			return a._fail(pid, "No room on top.")
		var c := GameAuthority.micro_center(mc)
		pos = Vector3(c.x, (mc.y + 1) * VoxelDefs.MICRO_SIZE, c.z)
		if not a._in_reach(pid, pos):
			return a._fail(pid, "Too far away.")
		if not _clear_here(a, pos):
			return a._fail(pid, "There's something there already.")
	var id := a.entities.add({"type": TYPE, "kind": FLOOR, "pos": pos, "stack": base, "heap": [], "work": {},
		"yaw": _yaw_to(a, pid, pos)}, true)
	var e := a.entities.get_entity(id)
	var res := add(a, pid, id, e, addr, true)
	if not res.get("ok", false):
		_drop_if_bare(a, id, e)
		return res
	res["action"] = "lay_floor"
	var item := str(res.get("item", ""))
	var verb := "Beat them with a stick or club (hold the left mouse button) to thresh them" if step_of_item(FLOOR, item) == "beat" \
		else "Hold the left mouse button with a grain-tossing basket to toss them up in the wind"
	a.feedback.emit(pid, "You spread the %s on the %s. %s." % [ItemDefs.item_name(item).to_lower(),
		"ground" if base.is_empty() else ItemDefs.item_name(str(base["item"])).to_lower(), verb])
	return res


static func _yaw_to(a: GameAuthority, pid: int, pos: Vector3) -> float:
	var d := pos - a._eye(pid)
	return snappedf(atan2(d.x, d.z), PI * 0.5)


## Right-click a crushing stone onto the top of the ground: set it down.
static func set_down(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var held = Inventory.get_slot(a.inventory(pid), addr)
	var kind := stone_kind_of("" if held == null else str(held["item"]))
	if kind == "":
		return a._fail(pid, "Nothing to set down.")
	var kc := kind_cfg(kind)
	if target.get("kind", "") != "voxel" or target.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0):
		return a._fail(pid, "Set the %s down on top of the ground." % str(kc.get("name", "stone")).to_lower())
	var mc: Vector3i = target["micro"]
	var above := mc + Vector3i(0, 1, 0)
	if a.world.get_micro(above.x, above.y, above.z) != VoxelDefs.AIR:
		return a._fail(pid, "No room on top.")
	var c := GameAuthority.micro_center(mc)
	var pos := Vector3(c.x, (mc.y + 1) * VoxelDefs.MICRO_SIZE, c.z)
	if not a._in_reach(pid, pos):
		return a._fail(pid, "Too far away.")
	if not _clear_here(a, pos):
		return a._fail(pid, "There's something there already.")
	var st := Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	var id := a.entities.add({"type": TYPE, "kind": kind, "pos": pos, "stack": st, "heap": [], "work": {},
		"yaw": _yaw_to(a, pid, pos)}, true)
	a.feedback.emit(pid, str(kc.get("set_down", "You set it down.")))
	return {"ok": true, "action": "set_down_" + kind, "id": id, "position": pos}


## Right-click onto a place: as much of the held stack as fits goes on it.
static func add(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String, quiet := false) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	var item: String = st["item"]
	var kind := str(e["kind"])
	if not works(kind, item):
		return a._fail(pid, str(kind_cfg(kind).get("refuse", "That isn't worked here.")))
	var room := int(kind_cfg(kind).get("max_load", 12)) - unworked(e)
	if room <= 0:
		return a._fail(pid, "There's no room for more on the %s." % _name(e).to_lower())
	var n := mini(room, int(st["count"]))
	var piece := Inventory.remove(inv, addr, n)
	a.inventory_changed.emit(pid)
	_heap_add(e, piece)
	a.entities.changed(id)
	if not quiet:
		a.feedback.emit(pid, "You put %d %s on the %s." % [n, ItemDefs.item_name(item).to_lower(), _name(e).to_lower()])
	return {"ok": true, "action": "fill_pounding", "id": id, "position": e["pos"], "item": item, "count": n}


static func _heap_add(e: Dictionary, st: Dictionary) -> void:
	for d in e["heap"]:
		if Inventory.same_kind(d, st) and Spoilage.close(d, st):
			Inventory._merge(d, st, int(st["count"]))
			return
	(e["heap"] as Array).append(st)


static func _name(e: Dictionary) -> String:
	return str(kind_cfg(str(e["kind"])).get("name", "Pounding place"))


## Seconds between swings at a place with what pid holds (0: nothing to do).
static func swing_seconds(a: GameAuthority, pid: int, e: Dictionary) -> float:
	var step := step_of_tool(str(e["kind"]), held_item(a, pid))
	if step == "" or _next(e, step).is_empty():
		return 0.0
	return float(steps_of(str(e["kind"]))[step].get("swing_s", 1.0)) * Classes.mult(a, pid, "pound_speed")   # a miller's quicker hands (Classes)


## The first heap stack the step works, or {}.
static func _next(e: Dictionary, step: String) -> Dictionary:
	var key := str(steps_of(str(e["kind"]))[step]["key"])
	for st in e["heap"]:
		if not how(str(st["item"]), key).is_empty():
			return st
	return {}


## How much a toss in the wind at `pos` counts (winnowing): still air slow,
## a breeze best, a gale blowing the grain away with the chaff.
static func wind_mult(a: GameAuthority, pos: Vector3, w: Dictionary) -> float:
	if w.is_empty() or a.clock == null:
		return 1.0
	return wind_mult_at(wind_ms(a, pos), w)


## The wind speed (m/s) a toss at `pos` feels: the place's wind outdoors, none
## inside a closed room.
static func wind_ms(a: GameAuthority, pos: Vector3) -> float:
	if a.clock == null or indoors(a.world, pos):
		return 0.0
	return float(Wind.at(a.clock.hours, Weather.place(a.world, pos)).get("speed_ms", 0.0))


## True when `pos` is inside a closed room (a shelter or solid shelter by
## `Shelters.evaluate`): the air there is still, so no wind helps a toss
## (Block, question 1484).
static func indoors(world: VoxelWorld, pos: Vector3) -> bool:
	var cls := str(Shelters.evaluate(world, pos).get("class", "none"))
	return cls == "shelter" or cls == "solid_shelter"


static func wind_mult_at(ms: float, w: Dictionary) -> float:
	var still := float(w["still"])
	var best := float(w["best"])
	var best_ms := float(w["best_ms"])
	if ms <= best_ms:
		return lerpf(still, best, clampf(ms / best_ms, 0.0, 1.0))
	var gale := float(w["gale_ms"])
	return lerpf(best, still, clampf((ms - best_ms) / maxf(0.1, gale - best_ms), 0.0, 1.0))


## Hold LMB with a beater, winnowing basket or maul on a place: one swing.
## `spot`: the place on the heap it was aimed at, -1 for the next (StationWork).
static func swing(a: GameAuthority, pid: int, id: int, e: Dictionary, tool_id: String, q: float, spot := -1) -> Dictionary:
	var kind := str(e["kind"])
	var held := held_item(a, pid)
	var step := step_of_tool(kind, held)
	if step == "":
		return a._fail(pid, str(kind_cfg(kind).get("tool_hint", "")))
	var sc: Dictionary = steps_of(kind)[step]
	var st := _next(e, step)
	if st.is_empty():
		return a._fail(pid, str(sc.get("nothing", "There's nothing here for that.")))
	var hw := how(str(st["item"]), str(sc["key"]))
	var takes := maxi(1, int(hw.get("takes", 1)))
	if int(st["count"]) < takes:
		return a._fail(pid, "%d %s are worked together: put %d more on." % [takes, ItemDefs.item_name(str(st["item"])).to_lower(), takes - int(st["count"])])
	var by_place := StationWork.step(e) == step
	if by_place and StationWork.refused(e, spot):
		return {"ok": false, "reason": "spot"}   # that place is done already
	if not a._rate_ok(pid, float(sc.get("swing_s", 1.0)) * Classes.mult(a, pid, "pound_speed")):
		return {"ok": false, "reason": "rate"}
	var amount := float((sc["tools"] as Dictionary)[held])
	if q >= 0.0 and tool_id != ToolDefs.HAND:
		amount *= Quality.tool_speed(q)
	if sc.has("wind"):
		amount *= wind_mult(a, e["pos"], sc["wind"]) * WindToss.mult(a, pid, e["pos"], sc)
	var res := StationWork.stroke(a, pid, e, spot, work_step.bind(a, id, e, step, amount)) if by_place else WindToss.pour(a, id, e, step, amount)
	if sc.has("wind"):
		res["drift"] = WindToss.drift(a, e["pos"])
	var share := float(res.get("places", 1))   # each place wears the tool as a swing did
	if by_place:
		a.entities.changed(id)
	if res.get("completed", false):
		a.feedback.emit(pid, str(res["text"]))
	a._wear_held(pid, tool_id, -1, res, share)
	if res.get("ok", false) and kind == STONE:
		wear_stone(a, pid, id, e, share)
	return res


## The rock a crushing stone was pecked from (its percussor part): sandstone
## unless the stack says otherwise.
static func stone_material(base: Dictionary) -> String:
	var parts: Array = (base.get("state", {}) as Dictionary).get("parts", [])
	if not parts.is_empty():
		var m := str((parts[0] as Dictionary).get("material", ""))
		if m != "":
			return m
	return "sandstone"


## One crushing swing wears the stone by its rock's rate (Block, question
## 1486: granite and basalt wear slower than sandstone). A worn-out stone
## crumbles into rubble and what lay on it falls to the ground.
static func wear_stone(a: GameAuthority, pid: int, id: int, e: Dictionary, share := 1.0) -> void:
	var base: Dictionary = e["stack"]
	if base.is_empty() or not base.has("dur"):
		return
	var w: Dictionary = kind_cfg(STONE).get("wear", {})
	var mat := stone_material(base)
	if not Durability.wear(base, float(w.get(mat, 1.0)) * share):
		return
	var rubble := mat + "_rubble"
	var at: Vector3 = e["pos"] + Vector3(0, 0.15, 0)
	for st in e["heap"]:
		a._spawn_item(st, at)
	if GameData.has_item(rubble):
		a._spawn_item(Quality.make_stack(rubble, int(w.get("rubble", 2))), at)
	a.entities.remove(id)
	a.feedback.emit(pid, "The crushing stone cracks through and crumbles into rubble.")


## How worn a crushing stone is, 0 (new) to 1, or -1 when it doesn't wear.
static func stone_wear_frac(e: Dictionary) -> float:
	var f := Durability.fraction(e.get("stack", {}))
	return -1.0 if f < 0.0 else 1.0 - f


## Add `amount` of work to `step` on a place (a player's swing, or later a
## mill). Returns {"ok", "action", "progress", "completed", "text"}.
static func work_step(a: GameAuthority, id: int, e: Dictionary, step: String, amount: float) -> Dictionary:
	var sc: Dictionary = steps_of(str(e["kind"]))[step]
	var st := _next(e, step)
	if st.is_empty():
		return {"ok": false}
	var hw := how(str(st["item"]), str(sc["key"]))
	var takes := maxi(1, int(hw.get("takes", 1)))
	if int(st["count"]) < takes:
		return {"ok": false}
	var need := maxf(0.1, float(hw.get("work", 4)))
	var work: Dictionary = e["work"]
	work[step] = float(work.get(step, 0.0)) + amount
	var res := {"ok": true, "action": str(sc.get("action", step)), "progress": minf(1.0, float(work[step]) / need)}
	if float(work[step]) >= need:
		work[step] = 0.0
		var one := Inventory.piece_of(st, 1)
		Inventory.drop_front(st, takes)
		if int(st["count"]) <= 0:
			(e["heap"] as Array).erase(st)
		var got: Array[String] = []
		var out := Quality.make_stack(str(hw["item"]), int(hw.get("count", 1)))
		if Spoilage.is_spoiling(one):
			out["spoil"] = Spoilage.frac(one)
		Domestication.copy_line(one, out)
		_heap_add(e, out)
		got.append("%d %s" % [int(out["count"]), ItemDefs.item_name(str(out["item"])).to_lower()])
		var also: Dictionary = hw.get("also", {})
		for it in also:
			var ex := Quality.make_stack(str(it), int(also[it]))
			_heap_add(e, ex)
			got.append("%d %s" % [int(ex["count"]), ItemDefs.item_name(str(it)).to_lower()])
		res["completed"] = true
		res["made"] = str(hw["item"])
		res["text"] = "%s: %s. Press E to take it." % [str(sc.get("done", "Done")), ", ".join(got)]
	a.entities.changed(id)
	return res


## E on a place: what is finished first (newest first), then what is left to
## work, then the hide, mat or stone itself. A bare floor goes when its heap does.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var heap: Array = e["heap"]
	var kind := str(e["kind"])
	var pick := -1
	for i in range(heap.size() - 1, -1, -1):
		if not works(kind, str(heap[i]["item"])):
			pick = i
			break
	if pick < 0 and not heap.is_empty():
		pick = heap.size() - 1
	if pick >= 0:
		var st: Dictionary = heap[pick]
		var n := a.give_stack(pid, st)
		if n <= 0:
			return a._fail(pid, a._room_for(pid, str(st["item"])))
		st["count"] = int(st["count"]) - n
		if int(st["count"]) <= 0:
			heap.remove_at(pick)
		if works(kind, str(st["item"])):
			e["work"] = {}
		StationWork.settle(e)
		a.entities.changed(id)
		_drop_if_bare(a, id, e)
		return {"ok": true, "action": "take_pounded", "item": st["item"], "count": n}
	var base: Dictionary = e["stack"]
	if base.is_empty():
		a.entities.remove(id)
		return {"ok": true, "action": "clear_floor"}
	if a.give_stack(pid, base.duplicate(true)) == 0:
		return a._fail(pid, a._room_for(pid, str(base["item"])))
	a.entities.remove(id)
	return {"ok": true, "action": "pick_up_" + kind}


static func _drop_if_bare(a: GameAuthority, id: int, e: Dictionary) -> void:
	if (e["stack"] as Dictionary).is_empty() and (e["heap"] as Array).is_empty():
		a.entities.remove(id)


## Food on a place keeps spoiling like food left in the world.
static func step_food(a: GameAuthority, e: Dictionary, hours: float, now_h: float) -> void:
	for st in e["heap"]:
		if not (st as Dictionary).has("spoil"):
			continue
		var tmp := {"type": "item", "pos": e["pos"]}
		for k in st:
			tmp[k] = st[k]
		Spoilage.step_item(a, tmp, hours, now_h)
		for k in tmp:
			if not k in ["type", "pos"]:
				st[k] = tmp[k]
		if not tmp.has("spoil"):
			st.erase("spoil")


## Player-facing lines: the title, then what lies on it.
static func describe(e: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var kind := str(e["kind"])
	var base: Dictionary = e["stack"]
	var title := _name(e)
	if kind == FLOOR and not base.is_empty():
		title += " (on %s)" % ItemDefs.item_name(str(base["item"])).to_lower()
	elif kind == QUERN and not base.is_empty():
		title += " (%s)" % stone_material(base)
	elif kind == STONE and not base.is_empty():
		var wf := stone_wear_frac(e)
		title += " (%s%s)" % [stone_material(base), ", %s" % ("worn through" if wf >= 0.9 else "worn %d%%" % roundi(wf * 100.0)) if wf >= 0.1 else ""]
	var heap: Array = e["heap"]
	if heap.is_empty():
		out.append(title + ": empty.")
		return out
	var parts: Array[String] = []
	for st in heap:
		parts.append(Inventory.label(st).to_lower())
	out.append(title + ": " + ", ".join(parts) + ".")
	var steps := steps_of(kind)
	for s in steps:
		var w := float((e["work"] as Dictionary).get(s, 0.0))
		var nx := _next(e, str(s))
		if w > 0.0 and not nx.is_empty():
			var need := maxf(0.1, float(how(str(nx["item"]), str(steps[s]["key"])).get("work", 4)))
			out.append("%s %d%%" % [str(steps[s].get("label", s)), roundi(100.0 * w / need)])
	return out


# --- the system registry (Systems; Block, questions 1603 and 1650) --------------

## How threshing floors, crushing stones and querns plug into the shared
## dispatchers (docs/design/system-registry.md).
static func system_hooks() -> Dictionary:
	return {
		"types": {TYPE: {
			"aabb": PoundingVoxels.aabb,
			"interact": interact,
			"take_up": true,
			"takes": true,
			"use_on": _use_on,
			"work_seconds": swing_seconds,
			"work": swing,
			"hint": PoundingHints.fill,
			"mesh": PieceMeshes.pounding_mesh,
			"redraw": true,
		}},
		"place_item": [is_stone_item, set_down],
		"clear_grass": true,   # tall grass pulled or cut first (Kyle, 2026-12-20)
		"place_on": [wants_floor, lay_floor],   # ears spread to thresh (Block, question 1480)
		"rmb_hint": PoundingHints.rmb_load,
		"rmb_set_down": PoundingHints.rmb_set_down,
	}


static func _use_on(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String, _st: Dictionary, _target: Dictionary) -> Dictionary:
	return add(a, pid, id, e, addr)
