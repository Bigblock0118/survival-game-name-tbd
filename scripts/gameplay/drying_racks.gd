class_name DryingRacks
extends RefCounted
## Drying racks (Milestone 4, decided by Block): bark dries only hung on a
## rack, and the same rack dries food now that spoilage exists (decided by
## Block). Food portions hang one by one with "dry" (game hours done). Called through GameAuthority, so every change still goes through it.
##
## A rack is an entity {"type": "rack", "pos", "rack": the rack item's stack,
## "stacks": [stack]}, each stack an ordinary inventory stack (item, count, q,
## state, cure). Right-click a drying rack onto the ground to set it up;
## right-click bark (data/fire.json rack_items) onto it to hang it; E takes
## back the driest piece, then the empty rack. Numbers in data/fire.json
## (_rack_about). Rain doesn't exist yet: when weather comes, a rack has to be
## out of the rain to dry.


static func cfg() -> Dictionary:
	return GameData.fire_cfg()


static func is_rack_item(item_id: String) -> bool:
	return item_id == "drying_rack" or FishFrames.is_frame_item(item_id)   # fish frames are big racks (Kyle, 2026-12-24)


static func hangs(item_id: String) -> bool:
	return (cfg().get("rack_items", []) as Array).has(item_id) or dries(item_id) or Smoking.smokes(item_id) or Clothing.holds_wet(item_id) or Mushrooms.is_raw(item_id)


## Hangs one by one and is stepped by dry_food (food, hides): each piece
## keeps its own drying, smoking and spoiling.
static func _single(item_id: String) -> bool:
	return dries(item_id) or Smoking.smokes(item_id) or Spoilage.perishable(item_id) or Clothing.holds_wet(item_id)


## Food that dries on the rack (M4: items.json dries_into).
static func dries(item_id: String) -> bool:
	return GameData.item(item_id).has("dries_into")


## Young cheese can hang unsalted for smoking, but must be salted to harden (Q2052).
static func needs_salt(st: Dictionary) -> bool:
	return str(st.get("item", "")) == "young_cheese" and not Salting.is_salted(st)


## Pieces a rack holds; a cord hung from a beam (Smokehouses) holds fewer.
static func max_pieces(e := {}) -> int:
	if FishFrames.is_frame(e):
		return FishFrames.max_pieces(e)
	if bool(e.get("hung", false)):
		return int(Smokehouses.cfg()["hang_max"])
	return int(cfg()["rack_max"])


static func piece_count(e: Dictionary) -> int:
	var n := 0
	for st in e["stacks"]:
		n += int(st["count"])
	return n


## Right-click a drying rack on top of the ground: set it up there.
static func set_up(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	if target.get("kind", "") != "voxel" or target.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0):
		return a._fail(pid, "Set the rack up on top of the ground.")
	var mc: Vector3i = target["micro"]
	var inv0 := a.inventory(pid)
	var frame_item := str((Inventory.get_slot(inv0, addr) as Dictionary).get("item", "")) if Inventory.get_slot(inv0, addr) != null else ""
	if FishFrames.is_frame_item(frame_item):
		return _set_up_frame(a, pid, addr, mc)
	for dy in [1, 2]:
		var above := mc + Vector3i(0, dy, 0)
		if a.world.get_micro(above.x, above.y, above.z) != VoxelDefs.AIR:
			return a._fail(pid, "No room: the rack needs about %s of clear space above." % Units.length(1.0, 0))
	if a.world.get_micro(mc.x, mc.y, mc.z) == VoxelDefs.WATER:
		return a._fail(pid, "Not in the water.")
	var c := GameAuthority.micro_center(mc)
	var pos := Vector3(c.x, (mc.y + 1) * VoxelDefs.MICRO_SIZE, c.z)
	if not a._in_reach(pid, pos):
		return a._fail(pid, "Too far away.")
	if not PlacedThings.is_free(a, pos, 0.7):   # one list for every placed thing (Block, question 1651)
		return a._fail(pid, "There's something there already.")
	var inv := a.inventory(pid)
	var st := Inventory.remove(inv, addr, 1)
	a.inventory_changed.emit(pid)
	var id := a.entities.add({"type": "rack", "pos": pos, "rack": st, "stacks": []}, true)
	a.feedback.emit(pid, "You set up the drying rack. Right-click birch bark onto it to hang it to dry.")
	return {"ok": true, "action": "set_up_rack", "id": id, "position": pos}


## A fish frame set up across the player's view: its posts and bars need
## clear air the frame's width across and its height up.
static func _set_up_frame(a: GameAuthority, pid: int, addr: String, mc: Vector3i) -> Dictionary:
	if a.world.get_micro(mc.x, mc.y, mc.z) == VoxelDefs.WATER:
		return a._fail(pid, "Not in the water.")
	var c := GameAuthority.micro_center(mc)
	var pos := Vector3(c.x, (mc.y + 1) * VoxelDefs.MICRO_SIZE, c.z)
	if not a._in_reach(pid, pos):
		return a._fail(pid, "Too far away.")
	var eye := a._eye(pid)
	var yaw := atan2(eye.x - pos.x, eye.z - pos.z)   # its fish face the player
	var inv := a.inventory(pid)
	var item := str((Inventory.get_slot(inv, addr) as Dictionary)["item"])
	var d: Dictionary = FishFrames.frames()[item]
	var half := float(d.get("half_m", 1.5))
	var high := float(d.get("height_m", 2.0))
	var along := Vector3(cos(yaw), 0.0, -sin(yaw))
	for k in range(-2, 3):
		var p := pos + along * (half * k / 2.0)
		var h := 0.25
		while h < high:
			if a.world.get_micro(floori(p.x * 2.0), floori((p.y + h) * 2.0), floori(p.z * 2.0)) != VoxelDefs.AIR:
				return a._fail(pid, "No room: the frame needs %s clear across and %s up." % [Units.length(half * 2.0, 0), Units.length(high, 1)])
			h += 0.5
	if not PlacedThings.is_free(a, pos, half * 0.6):
		return a._fail(pid, "There's something there already.")
	var st := Inventory.remove(inv, addr, 1)
	a.inventory_changed.emit(pid)
	var id := a.entities.add({"type": "rack", "pos": pos, "rack": st, "stacks": [], "yaw": yaw}, true)
	a.feedback.emit(pid, "You set up the %s. Right-click raw fish onto it to hang them: %d fit." % [ItemDefs.item_name(item).to_lower(), int(d.get("max", 40))])
	return {"ok": true, "action": "set_up_rack", "id": id, "position": pos}


## Right-click bark onto a rack: one piece is hung.
static func add(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	var item: String = st["item"]
	if FishFrames.is_frame(e) and not FishFrames.hangs(item):
		return a._fail(pid, "Only fish hang on a fish frame: raw fish, whole or split.")
	if not hangs(item):
		return a._fail(pid, "That doesn't go on a rack. Birch bark, scraped or brain-tanned hides, wet fur or leather clothing and raw fish, meat, cattail roots, nettle tops or some mushrooms do.")
	var why := Mushrooms.rack_refusal(a, pid, item)   # only some mushrooms dry, once you know them (question 2025)
	if why != "":
		return a._fail(pid, why)
	if piece_count(e) >= max_pieces(e):
		return a._fail(pid, "%s is full (%d pieces)." % ["The cord" if bool(e.get("hung", false)) else "The rack", max_pieces(e)])
	var piece := Inventory.remove(inv, addr, 1)
	a.inventory_changed.emit(pid)
	if _single(item):
		(e["stacks"] as Array).append(piece)   # each portion dries on its own
	else:
		Woodpiles._put(e, piece)
	a.entities.changed(id)
	var line := food_line(piece) if dries(item) else Curing.describe_line(piece)
	if not dries(item) and Smoking.smokes(item):
		line = "It needs smoke to finish: keep a fire going right beside the rack (green grass on it makes a smudge)"
	a.feedback.emit(pid, "You hang the %s on the %s (%d of %d).%s" % [ItemDefs.item_name(item).to_lower(), "cord" if bool(e.get("hung", false)) else "rack", piece_count(e), max_pieces(e),
		"  %s." % line if line != "" else "  It's already dry."])
	return {"ok": true, "action": "hang", "id": id, "position": e["pos"]}


const DONE := 48.0   # `_driest`'s measure of a stack that is just done


## How far along a stack on the rack is: DONE once the rack has nothing more to
## do for it. Fur and leather hung up wet count by how dry they are; a thing
## that both dries and smokes counts by whichever is further along.
static func _along(st: Dictionary) -> float:
	var id := str(st["item"])
	if Clothing.holds_wet(id) and float(st.get("wet", 0.0)) > 0.0:
		return DONE * (1.0 - clampf(float(st["wet"]) / 100.0, 0.0, 1.0))
	var v := -1.0
	if dries(id):
		v = float(st.get("dry", 0.0)) / need_hours(st) * DONE
	if Smoking.smokes(id):
		v = maxf(v, float(st.get("smoke", 0.0)) / Smoking.smoke_hours(id) * DONE)
	if v >= 0.0:
		return v
	return 1000.0 if Curing.rule_for(st).is_empty() else float(st.get("cure", 0.0))


## Index of the driest stack: one that is done first, then the furthest along.
static func _driest(e: Dictionary) -> int:
	var best := -1
	var best_v := -1.0
	var stacks: Array = e["stacks"]
	for i in stacks.size():
		var v := _along(stacks[i])
		if v > best_v:
			best_v = v
			best = i
	return best


## E on a rack: take back one piece of the driest bark; an empty rack is
## taken down and picked up.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var i := _driest(e)
	if i < 0:
		var rk: Dictionary = e["rack"]
		if a.give_stack(pid, rk.duplicate(true)) == 0:
			return a._fail(pid, a._room_for(pid, rk["item"]))
		a.entities.remove(id)
		return {"ok": true, "action": "take_down_rack"}
	var st: Dictionary = e["stacks"][i]
	var one := st.duplicate(true)
	one["count"] = 1
	FishFrames.taken_off(one)   # dried or smoked fish stack with any other
	if a.give_stack(pid, one) == 0:
		return a._fail(pid, a._room_for(pid, st["item"]))
	st["count"] = int(st["count"]) - 1
	if int(st["count"]) <= 0:
		(e["stacks"] as Array).remove_at(i)
	a.entities.changed(id)
	return {"ok": true, "action": "take", "item": one["item"]}


## Dry everything on the rack by `hours`. True if anything changed condition.
static func cure(e: Dictionary, hours: float) -> bool:
	var changed := false
	for st in e["stacks"]:
		if Curing.advance(st, hours, Curing.RACK):
			changed = true
	if changed:
		var old: Array = e["stacks"]
		e["stacks"] = []
		for st in old:
			if _single(st["item"]):
				(e["stacks"] as Array).append(st)
			else:
				Woodpiles._put(e, st)
	return changed


# --- food -------------------------------------------------------------------------

static func dry_hours(item_id: String) -> float:
	return maxf(0.01, float(GameData.item(item_id).get("dry_h", 24.0)))


## Hours this portion needs: split fish dry faster (FishFrames).
static func need_hours(st: Dictionary) -> float:
	return dry_hours(str(st["item"])) * FishFrames.dry_mult(st)


## Dry and spoil the food on a rack by `hours` ending at `now_h`. Drying is
## faster in daylight under open sky and by a fire; it still spoils, more
## slowly (sunlight doesn't add to spoiling on a rack: it dries). True if anything finished drying or rotted.
static func dry_food(a: GameAuthority, e: Dictionary, hours: float, now_h: float) -> bool:
	# Wet fur and leather garments (M4.1 leftovers) dry fastest here.
	var garments_dried := false
	if hours > 0.0:
		var near_fire := Fires.warmth_near(a.entities, e["pos"]) > 0.0
		garments_dried = Clothing.rack_dry(e, hours * SummerHeat.dry_over(a.world, e["pos"], now_h - hours, now_h), near_fire)   # summer heat (question 3533)
	var food := []
	for st in e["stacks"]:
		if dries(st["item"]) or Spoilage.perishable(st["item"]):
			food.append(st)
	if food.is_empty() or hours <= 0.0:
		return garments_dried
	var c := cfg()
	var pos: Vector3 = e["pos"]
	var warm := Fires.warmth_near(a.entities, pos)
	var fire := warm > 0.0
	# A working smokehouse smokes from its firebox, faster (Smokehouses).
	var house := Smokehouses.smoke_at(a, pos, bool(e.get("hung", false)))
	var smoke_f: Dictionary = house["fire"] if not house.is_empty() else Smoking.fire_at(a, pos)
	var house_m := float(house.get("mult", 1.0))
	var smoke_q := Smoking.smoke_quality(smoke_f) if not smoke_f.is_empty() else 0.0
	var open_sky := a.world == null or a.world.ground_height_at(pos.x, pos.z, VoxelWorld.ceiling_y()) <= pos.y + 1.5
	var rained_on := Weather.exposed(a.world, pos)
	var where := Weather.place(a.world, pos)
	var rain_stop := maxf(0.01, float(Weather.fx()["rain_dry_stop"]))
	var frame := FishFrames.is_frame(e)
	var slices := maxi(1, ceili(hours / Spoilage.STEP_H))
	var dt := hours / slices
	var changed := false
	for i in slices:
		var t := now_h - hours + (i + 0.5) * dt
		var sunny := open_sky and Spoilage.daylight(t, where)
		var dry_m := (float(c["rack_food_sun_mult"]) if sunny else 1.0) * (float(c["rack_food_fire_mult"]) if fire else 1.0)
		dry_m *= SummerHeat.dry_mult(t, where, open_sky)   # warm air and the summer sun dry it faster (question 3533)
		if rained_on:   # rain on an open rack stops the drying (Weather)
			dry_m *= 1.0 - clampf(Weather.precip(t, where) / rain_stop, 0.0, 1.0)
		# On a rack the sun dries food rather than spoiling it.
		var air := Survival.air_c(t, float(where["lat"]), float(where["cool"]))
		var spoil_m := Spoilage.temp_mult(air + warm) * float(c["rack_food_spoil_mult"])
		# On a fish frame in cold air just above freezing the fish dry slowly
		# in the wind into stockfish (FishFrames; Kyle, 2026-12-24).
		var cold := frame and not fire and FishFrames.stockfish_air(air)
		if cold:
			dry_m *= FishFrames.cold_dry_mult(float(Wind.at(t, where)["strength"]))
		for st in food:
			var in_smoke := not smoke_f.is_empty() and Smoking.smokes(st["item"])
			if Spoilage.advance(st, dt, spoil_m * (float(Smoking.cfg()["spoil_mult"]) if in_smoke else 1.0)):
				changed = true
				continue
			if in_smoke:
				var sm := Smudge.active(smoke_f, t)
				if Smoking.advance(st, dt * house_m * (Smudge.rate_mult() if sm else 1.0), maxf(smoke_q, Smudge.quality()) if sm else smoke_q):
					changed = true
				continue
			if dries(st["item"]) and not needs_salt(st):
				st["dry"] = float(st.get("dry", 0.0)) + dt * dry_m
				if frame:
					FishFrames.note_drying(st, dt, cold)
				if float(st["dry"]) >= need_hours(st):
					_finish_drying(st, FishFrames.stockfish_item(st) if frame else "")
					changed = true
	return changed


## A portion that has dried: it becomes its dried item. Still fresh, it comes
## off fresh; already spoiling, it stays spoiled (drying doesn't save it).
static func _finish_drying(st: Dictionary, into := "") -> void:
	var f := Spoilage.frac(st)
	ItemDefs.retype(st, into if into != "" else str(GameData.item(st["item"])["dries_into"]))
	st.erase("dry")
	st.erase("cold_h")
	st.erase("warm_h")
	st.erase("spoil")
	if f >= 1.0:
		st["spoil"] = f


## "Drying 40% (about 18 game hours left in cool shade, faster in sun, warm weather or by a fire)"
static func food_line(st: Dictionary) -> String:
	if needs_salt(st):
		return "Needs salt to harden: take it back and rub in salt, or smoke it beside a fire"
	if not dries(st["item"]):
		return ""
	var done := float(st.get("dry", 0.0))
	var need := need_hours(st)
	return "Drying %d%% (about %d game hours left in cool shade, faster in sun, warm weather or by a fire); becomes %s" % [
		int(100.0 * done / need), ceili(maxf(0.0, need - done)), ItemDefs.item_name(GameData.item(st["item"])["dries_into"]).to_lower()]


## Player-facing lines: what hangs on the rack and how dry it is.
static func describe(e: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var title := "Cord hung from a beam" if bool(e.get("hung", false)) else "Drying rack"
	if FishFrames.is_frame(e):
		title = ItemDefs.item_name(str(e["rack"]["item"]))
	out.append("%s: %d of %d pieces." % [title, piece_count(e), max_pieces(e)])
	for st in e["stacks"]:
		var line := Smoking.line(st)
		if line == "" and Smoking.smokes(st["item"]) and not dries(st["item"]):
			line = "needs smoke: keep a fire going right beside the rack"
		if line == "":
			line = food_line(st) if dries(st["item"]) else Curing.describe_line(st)
		if line == "" and Spoilage.perishable(st["item"]):
			out.append("%d %s (dried)" % [int(st["count"]), Inventory.label(st).to_lower()])
			continue
		out.append("%d %s%s" % [int(st["count"]), Inventory.label(st).to_lower(), (": " + line) if line != "" else " (dry)"])
	return out


# --- right click (RmbTable) ----------------------------------------------


static func rmb_add() -> RmbRow:
	return RmbRow.make("rack.hang",
		func(_c: RmbClick) -> bool: return true,
		func(c: RmbClick) -> Dictionary: return DryingRacks.add(c.a, c.pid, c.id, c.e, c.addr)).at("rack")


static func rmb_set_up() -> RmbRow:
	return RmbRow.make("rack.set_up",
		func(c: RmbClick) -> bool: return DryingRacks.is_rack_item(c.item),
		func(c: RmbClick) -> Dictionary: return DryingRacks.set_up(c.a, c.pid, c.addr, c.target)).sent()
