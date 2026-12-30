class_name HotStones
extends RefCounted
## Hot-stone boiling (Milestone 4, decided by Block), called through the
## authority (and from Fires for stones lying in a fire). Numbers in
## data/fire.json (_stones_about).
##
## - Stones heat in a fire: e["stones"] = [{"stack", "heat_h", "hot"}]. Each
##   heating can crack a stone (granite best, limestone fair, chert worst;
##   weathered and flawed stones crack sooner).
## - Tongs carry one stone: the tongs stack's "holding" = {"stack",
##   "hot_until"} (game hours).
## - A bark tub of water set down on the ground is a vessel entity:
##   {"type": "vessel", "pos", "stack": the tub (water_l), "heat": 0..1 of
##   the way to boiling, "boil_h": game hours of boiling left, "food":
##   [{"item", "done_h", ["boiled"]}], "stones": [spent stone stacks]}.


static func cfg() -> Dictionary:
	return GameData.fire_cfg()


static func is_stone(item_id: String) -> bool:
	return (cfg().get("stone_items", []) as Array).has(item_id)


static func is_vessel_item(item_id: String) -> bool:
	return bool(GameData.item(item_id).get("vessel", false))


static func can_tong(tool_id: String) -> bool:
	return ToolDefs.tool_data(tool_id).has("tongs")


static func tong_seconds(tool_id: String, q: float) -> float:
	return float(ToolDefs.tool_data(tool_id).get("tongs", {}).get("swing", 0.7)) / Quality.tool_speed(q)


static func _part(st: Dictionary) -> Dictionary:
	var parts: Array = st.get("state", {}).get("parts", [])
	return {} if parts.is_empty() else parts[0]


## Chance this stone cracks on its next heating.
static func crack_chance(st: Dictionary) -> float:
	var p := _part(st)
	var cr: Array = cfg().get("crack", {}).get(p.get("material", ""), [0.5, 0.2])
	var mult := float(cfg().get("crack_condition", {}).get(p.get("condition", "sound"), 1.0))
	return clampf((float(cr[0]) + float(cr[1]) * int(st.get("heatings", 0))) * mult, 0.0, 1.0)


# --- stones in the fire ------------------------------------------------------

## Right-click a stone onto a fire: it lies in the fire to heat.
static func put_in_fire(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "")
	return _stone_into_fire(a, pid, id, e, Inventory.remove(inv, addr, 1), true)


static func _stone_into_fire(a: GameAuthority, pid: int, id: int, e: Dictionary, stone: Dictionary, from_inv: bool) -> Dictionary:
	var stones: Array = e.get("stones", [])
	if stones.size() >= int(cfg()["max_stones"]):
		if from_inv:
			a.give_stack(pid, stone)
		return a._fail(pid, "There's no room for more stones in the fire (%d)." % int(cfg()["max_stones"]))
	stone.erase("hot_until")
	stones.append({"stack": stone, "heat_h": 0.0, "hot": false})
	e["stones"] = stones
	if from_inv:
		a.inventory_changed.emit(pid)
	a.entities.changed(id)
	var when := "" if e["stage"] in ["kindling", "fuel", "embers"] else "  It heats once the fire is going."
	a.feedback.emit(pid, "You lay the %s in the fire to heat (about %d game minutes; %d%% chance it cracks).%s" % [
		ItemDefs.stack_name(stone).to_lower(), roundi(float(cfg()["stone_heat_minutes"])), roundi(100.0 * crack_chance(stone)), when])
	return {"ok": true, "action": "heat_stone", "id": id, "position": e["pos"]}


## Heat the stones in a fire by dt. Returns event texts.
static func step_fire(e: Dictionary, dt: float) -> Array:
	var out := []
	var stones: Array = e.get("stones", [])
	if stones.is_empty():
		return out
	if not e["stage"] in ["kindling", "fuel", "embers"]:
		for s in stones:   # a dead fire: the stones cool and start over
			s["hot"] = false
			s["heat_h"] = 0.0
		return out
	for i in range(stones.size() - 1, -1, -1):
		var s: Dictionary = stones[i]
		if bool(s["hot"]):
			continue
		s["heat_h"] = float(s["heat_h"]) + dt
		if float(s["heat_h"]) * 60.0 < float(cfg()["stone_heat_minutes"]):
			continue
		var st: Dictionary = s["stack"]
		var rng := RandomNumberGenerator.new()
		rng.seed = int(e.get("id", 0)) * 7919 + int(st.get("heatings", 0)) * 131 + i * 17 + int(e.get("stone_n", 0)) * 3
		e["stone_n"] = int(e.get("stone_n", 0)) + 1
		var nm := ItemDefs.item_name(st["item"]).to_lower()
		if rng.randf() < crack_chance(st):
			stones.remove_at(i)
			out.append("Crack! The %s split apart in the heat." % nm)
			continue
		st["heatings"] = int(st.get("heatings", 0)) + 1
		s["hot"] = true
		out.append("A %s in the fire is hot: take it out with tongs." % nm)
	return out


## E on a fire that isn't burning: take a cooled stone back by hand.
static func take_cold(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var stones: Array = e.get("stones", [])
	if stones.is_empty() or e["stage"] in ["kindling", "fuel", "embers"]:
		return {}
	var st: Dictionary = stones[stones.size() - 1]["stack"]
	if a.give_stack(pid, st.duplicate(true)) == 0:
		return a._fail(pid, a._room_for(pid, st["item"]))
	stones.pop_back()
	a.entities.changed(id)
	return {"ok": true, "action": "take_stone_hand"}


static func hot_count(e: Dictionary) -> int:
	var n := 0
	for s in e.get("stones", []):
		if bool(s["hot"]):
			n += 1
	return n


# --- tongs -------------------------------------------------------------------

static func _tongs(a: GameAuthority, pid: int) -> Variant:
	var st = Inventory.held(a.inventory(pid))
	if st == null or not can_tong(st["item"]):
		return null
	return st


static func held_stone(tongs: Dictionary) -> Dictionary:
	return tongs.get("holding", {})


static func stone_hot(a: GameAuthority, h: Dictionary) -> bool:
	return not h.is_empty() and a.clock.hours < float(h.get("hot_until", -1.0))


## Hold LMB with tongs on a fire: take a hot stone out, or put the stone the
## tongs hold back in to (re)heat.
static func tongs_fire(a: GameAuthority, pid: int, id: int, e: Dictionary, tool_id: String, q: float) -> Dictionary:
	var tongs = _tongs(a, pid)
	if tongs == null:
		return a._fail(pid, "")
	if not a._rate_ok(pid, tong_seconds(tool_id, q)):
		return {"ok": false, "reason": "rate"}
	var h := held_stone(tongs)
	if not h.is_empty():
		var res := _stone_into_fire(a, pid, id, e, (h["stack"] as Dictionary).duplicate(true), false)
		if res.get("ok", false):
			tongs.erase("holding")
			a.inventory_changed.emit(pid)
		return res
	var stones: Array = e.get("stones", [])
	for i in stones.size():
		if bool(stones[i]["hot"]):
			tongs["holding"] = {"stack": stones[i]["stack"], "hot_until": a.clock.hours + float(cfg()["stone_hot_minutes"]) / 60.0}
			stones.remove_at(i)
			a.entities.changed(id)
			a.inventory_changed.emit(pid)
			var res2 := {"ok": true, "action": "take_stone", "completed": true}
			a._wear_held(pid, tool_id, -1, res2)
			a.feedback.emit(pid, "You lift out a hot stone. Drop it into a bark tub of water (hold left mouse on the tub) before it cools.")
			return res2
	if stones.is_empty():
		return a._fail(pid, "No stones in the fire. Right-click a stone onto it to heat it.")
	return a._fail(pid, "None of the stones is hot yet.")


## Hold LMB with tongs on a set-down tub: drop the held stone in, or with
## empty tongs take a spent stone out.
static func tongs_vessel(a: GameAuthority, pid: int, id: int, v: Dictionary, tool_id: String, q: float) -> Dictionary:
	var tongs = _tongs(a, pid)
	if tongs == null:
		return a._fail(pid, "")
	if SoakingJars.lidded(v):
		return a._fail(pid, SoakingJars.refuse_lidded(v))
	if not a._rate_ok(pid, tong_seconds(tool_id, q)):
		return {"ok": false, "reason": "rate"}
	var h := held_stone(tongs)
	var res := {"ok": true, "completed": true}
	if h.is_empty():
		var stones: Array = v["stones"]
		if stones.is_empty():
			return a._fail(pid, "No stones in the tub.")
		tongs["holding"] = {"stack": stones.pop_back(), "hot_until": -1.0}
		res["action"] = "take_spent"
		a.feedback.emit(pid, "You lift out a spent stone: hold left mouse on the fire to put it back in to heat.")
	else:
		var water := WaterContainers.water_l(v["stack"])
		if water <= 0.0001:
			return a._fail(pid, "The tub is empty: fill it first.")
		var hot := stone_hot(a, h)
		tongs.erase("holding")
		(v["stones"] as Array).append(h["stack"])
		res["action"] = "drop_stone"
		res["hot"] = hot
		if hot:
			add_heat(v)
			a.feedback.emit(pid, "Hiss! %s" % vessel_state(v))
		else:
			a.feedback.emit(pid, "The stone has gone cold: it does nothing. Heat stones in the fire and move them quickly.")
	a.entities.changed(id)
	a.inventory_changed.emit(pid)
	a._wear_held(pid, tool_id, -1, res)
	return res


## One hot stone's worth of heat into the vessel's water.
static func add_heat(v: Dictionary) -> void:
	var water := maxf(0.1, WaterContainers.water_l(v["stack"]))
	var c := cfg()
	if float(v["heat"]) < 1.0:
		v["heat"] = float(v["heat"]) + 1.0 / (float(c["stones_per_l"]) * water)
		if float(v["heat"]) < 1.0:
			return
		v["heat"] = 1.0
	v["boil_h"] = float(v["boil_h"]) + float(c["keep_minutes_l"]) / water / 60.0


static func boiling(v: Dictionary) -> bool:
	return float(v.get("boil_h", 0.0)) > 0.0


static func vessel_state(v: Dictionary) -> String:
	if boiling(v):
		return "It's boiling (about %d more minutes from these stones)." % ceili(float(v["boil_h"]) * 60.0)
	return "The water is warming: %d%% of the way to boiling." % roundi(100.0 * float(v["heat"]))


# --- the tub on the ground -----------------------------------------------------

## Right-click stream water with a full tub: set it down in the stream, on
## the bed, where running water leaches acorns (M4, decided by Block).
static func set_in_stream(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var mc: Vector3i = target.get("micro", Vector3i.ZERO)
	var y := mc.y
	var depth := 0
	while y > 0 and a.world.get_micro(mc.x, y, mc.z) == VoxelDefs.WATER:
		y -= 1
		depth += 1
	if depth > 2 or not VoxelDefs.is_solid(a.world.get_micro(mc.x, y, mc.z)):
		return a._fail(pid, "Too deep here: set it in the shallows (up to %s of water)." % Units.length(1.0, 0))
	var c := GameAuthority.micro_center(Vector3i(mc.x, y, mc.z))
	var pos := Vector3(c.x, (y + 1) * VoxelDefs.MICRO_SIZE, c.z)
	if not a._in_reach(pid, pos):
		return a._fail(pid, "Too far away.")
	if not PlacedThings.is_free(a, pos, 0.6):   # one list for every placed thing (Block, question 1651)
		return a._fail(pid, "There's something there already.")
	var st := Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	var id := a.entities.add({"type": "vessel", "pos": pos, "stack": st, "heat": 0.0, "boil_h": 0.0, "food": [], "stones": [],
		"in_stream": true}, true)
	a.feedback.emit(pid, "You set the %s in the stream. Put acorns in it to leach them in the running water (about %d game hours)." % [
		ItemDefs.item_name(st["item"]).to_lower(), roundi(float(GameData.item("acorns").get("leach_h", 36.0)))])
	return {"ok": true, "action": "set_in_stream", "id": id, "position": pos}


static func in_stream(v: Dictionary) -> bool:
	return bool(v.get("in_stream", false))


static func leaches(item_id: String) -> bool:
	return GameData.item(item_id).has("leaches_into")


## Percent done for food in a tub: leaching in the stream, else boiling.
static func _progress(v: Dictionary, f: Dictionary) -> int:
	if in_stream(v) and leaches(f["item"]):
		return roundi(100.0 * float(f.get("leach_h", 0.0)) / float(GameData.item(f["item"])["leach_h"]))
	return roundi(100.0 * float(f["done_h"]) * 60.0 / Boiling.boil_minutes(f["item"]))


## Right-click a bark tub onto the ground: set it down (with its water).
static func set_down(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var liner := is_pit_liner(str(Inventory.get_slot(a.inventory(pid), addr)["item"]))
	if target.get("kind", "") != "voxel" or target.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0):
		return a._fail(pid, "Peg it over a pit you've dug (right-click the pit's floor)." if liner else "Set it down on top of the ground.")
	var mc: Vector3i = target["micro"]
	if liner:
		var why := Traps.pit_refuse(a, mc, PIT_DEPTH_M)
		if why != "":
			return a._fail(pid, why.replace("Dig the pit deeper and narrower first", "Dig a pit for the liner first"))
	var above := mc + Vector3i(0, 1, 0)
	if a.world.get_micro(above.x, above.y, above.z) != VoxelDefs.AIR:
		return a._fail(pid, "No room on top.")
	var c := GameAuthority.micro_center(mc)
	var pos := Vector3(c.x, (mc.y + 1) * VoxelDefs.MICRO_SIZE, c.z)
	if not a._in_reach(pid, pos):
		return a._fail(pid, "Too far away.")
	if not PlacedThings.is_free(a, pos, 0.6):   # one list for every placed thing (Block, question 1651)
		return a._fail(pid, "There's something there already.")
	var inv := a.inventory(pid)
	var st := Inventory.remove(inv, addr, 1)
	a.inventory_changed.emit(pid)
	var id := a.entities.add({"type": "vessel", "pos": pos, "stack": st, "heat": 0.0, "boil_h": 0.0, "food": [], "stones": []}, true)
	if liner:
		a.feedback.emit(pid, "You peg the %s into the pit. Pour water in from a container (right-click it), add raw food, then drop hot stones in with tongs." % ItemDefs.item_name(st["item"]).to_lower())
	else:
		a.feedback.emit(pid, "You set the %s down (%s). Add raw food, then drop hot stones in with tongs." % [
			ItemDefs.item_name(st["item"]).to_lower(), WaterContainers.level_text(st)])
	return {"ok": true, "action": "set_down", "id": id, "position": pos}


# --- the hide-lined boiling pit (M4.1 leftovers, decided by Block 2026-12-17) ---

const PIT_DEPTH_M := 0.5


static func is_pit_liner(item_id: String) -> bool:
	return bool(GameData.item(item_id).get("pit_liner", false))


## Right-click a container of water onto a set-down vessel: pour it all in
## (Liquids does the pouring and drawing now).
static func pour(a: GameAuthority, pid: int, id: int, v: Dictionary, addr: String) -> Dictionary:
	return Liquids.use_on_vessel(a, pid, id, v, addr, false)


## Right-click raw food onto a set-down tub.
static func add_food(a: GameAuthority, pid: int, id: int, v: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null or not Boiling.boils(st["item"]):
		return a._fail(pid, "Only raw food that can be boiled goes in the tub.")
	if Liquids.kind(v["stack"]) == "spoiled_broth":
		return a._fail(pid, "The broth has gone off: empty the tub before adding food.")
	if in_stream(v) and not leaches(st["item"]):
		return a._fail(pid, "A tub in the stream is for leaching acorns. Set it on dry ground to boil food.")
	var cap := maxi(1, floori(float(cfg()["portions_per_l"]) * WaterContainers.capacity(v["stack"]["item"]) + 0.0001))
	if (v["food"] as Array).size() >= cap:
		return a._fail(pid, "The tub is full (%d portions)." % cap)
	var item: String = st["item"]
	(v["food"] as Array).append(Spoilage.cook_entry(item, st))
	Inventory.remove(inv, addr, 1)
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You put the %s in the tub (%d game minutes of boiling)." % [ItemDefs.item_name(item).to_lower(), roundi(Boiling.boil_minutes(item))])
	return {"ok": true, "action": "boil", "id": id, "position": v["pos"]}


## E on a set-down tub: boiled food first; then the tub itself once it holds
## no food and no stones.
static func interact(a: GameAuthority, pid: int, id: int, v: Dictionary) -> Dictionary:
	var food: Array = v["food"]
	var got := 0
	var left_item := ""
	for i in range(food.size() - 1, -1, -1):
		if not bool(food[i].get("boiled", false)):
			continue
		if a.give_stack(pid, Spoilage.entry_stack(food[i])) > 0:
			food.remove_at(i)
			got += 1
		else:
			left_item = str(food[i]["item"])
	if got > 0:
		a.entities.changed(id)
		a.feedback.emit(pid, "You take %d boiled portion%s out of the tub.%s" % [got, "" if got == 1 else "s", "" if left_item == "" else " No room for the rest: it stays in the tub."])
		return {"ok": true, "action": "take_boiled", "count": got}
	if left_item != "":
		return a._fail(pid, a._room_for(pid, left_item) + " It stays in the tub.")
	if not food.is_empty():
		a.feedback.emit(pid, describe(v))
		return {"ok": true, "action": "inspect"}
	if not (v["stones"] as Array).is_empty():
		return a._fail(pid, "Take the stones out with tongs first (%d in it)." % (v["stones"] as Array).size())
	var st: Dictionary = v["stack"]
	if Liquids.too_heavy(st):
		return a._fail(pid, "The %s is too heavy to lift with %s in it: draw it out first (Shift+right-click it with a container)." % [
			ItemDefs.item_name(st["item"]).to_lower(), Units.volume(Liquids.amount(st))])
	if a.give_stack(pid, st.duplicate(true)) == 0:
		return a._fail(pid, a._room_for(pid, st["item"]))
	a.entities.remove(id)
	return {"ok": true, "action": "pick_up"}


## Step every set-down tub by dt game hours.
static func step_all(a: GameAuthority, dt: float) -> void:
	var c := cfg()
	for v in a.entities.typed("vessel"):
		var before := boiling(v)
		var texts := []
		if Liming.step(v, dt):
			texts.append("The hair has loosened on a hide in the limewater: press E on the tub to lift it out.")
		if SoakingJars.step(v, dt):
			texts.append("A hide in the soaking jar is tanned through: lift the lid and take it out (E).")
		if in_stream(v):
			texts.append_array(_leach(v, dt))
		if boiling(v):
			v["boil_h"] = maxf(0.0, float(v["boil_h"]) - dt)
			var st: Dictionary = v["stack"]
			UnsafeWater.on_boil(st)
			if SapTaps.holds_sap(st):
				SapTaps.boil_down(st, float(c["boil_off_l_per_hour"]) * dt, v["food"], texts)
			else:
				st["water_l"] = maxf(0.0, WaterContainers.water_l(st) - float(c["boil_off_l_per_hour"]) * dt)
			for f in v["food"]:
				if bool(f.get("boiled", false)):
					continue
				f["done_h"] = float(f["done_h"]) + dt
				if float(f["done_h"]) * 60.0 >= Boiling.boil_minutes(f["item"]):
					f["boiled"] = true
					FoodLiquids.on_boiled(st, str(f["item"]))   # broth (Block, question 254)
					f["item"] = GameData.item(f["item"])["boils_into"]
					Spoilage.on_cooked(f, true)
					texts.append("The %s in the tub is boiled: press E on it." % ItemDefs.item_name(f["item"]).to_lower())
			if not boiling(v):
				texts.append("The tub has stopped boiling: add another hot stone.")
		elif float(v["heat"]) > 0.0:
			v["heat"] = maxf(0.0, float(v["heat"]) - float(c["cool_per_hour"]) * dt)
		if before != boiling(v) or not texts.is_empty():
			a.entities.changed(int(v["id"]))
		for t in texts:
			for pid in a.players:
				if (a.players[pid]["pos"] as Vector3).distance_to(v["pos"]) <= 12.0:
					a.feedback.emit(pid, t)


## Acorns in a tub set in the stream leach over game time.
static func _leach(v: Dictionary, dt: float) -> Array:
	var out := []
	for f in v["food"]:
		if bool(f.get("boiled", false)) or not leaches(f["item"]):
			continue
		f["leach_h"] = float(f.get("leach_h", 0.0)) + dt
		if float(f["leach_h"]) >= float(GameData.item(f["item"])["leach_h"]):
			f["boiled"] = true   # ready to take out, like boiled food
			f["item"] = GameData.item(f["item"])["leaches_into"]
			f.erase("leach_h")
			Spoilage.on_cooked(f, false)   # leaching keeps its freshness; it doesn't save spoiled acorns
			out.append("The acorns in the tub are leached: press E on it.")
	return out


static func describe(v: Dictionary) -> String:
	var state := "Cold."
	if in_stream(v):
		state = "Set in the stream: acorns in it leach in the running water."
	elif float(v["heat"]) > 0.0 or boiling(v):
		state = vessel_state(v)
	var line := "%s: %s. %s" % [ItemDefs.item_name(v["stack"]["item"]), WaterContainers.level_text(v["stack"]), state]
	var parts := PackedStringArray()
	for f in v["food"]:
		parts.append(ItemDefs.item_name(f["item"]).to_lower() + (" (ready)" if bool(f.get("boiled", false))
			else " (%d%%)" % _progress(v, f)))
	if not parts.is_empty():
		line += "  In it: %s." % ", ".join(parts)
	if not (v["stones"] as Array).is_empty():
		line += "  %d spent stone%s." % [(v["stones"] as Array).size(), "" if (v["stones"] as Array).size() == 1 else "s"]
	return line


# --- right click (RmbTable) ----------------------------------------------


static func rmb_food() -> RmbRow:
	# Anything else goes in to cook.
	return RmbRow.make("vessel.food",
		func(_c: RmbClick) -> bool: return true,
		func(c: RmbClick) -> Dictionary: return HotStones.add_food(c.a, c.pid, c.id, c.e, c.addr)).at("vessel")


static func rmb_liner() -> RmbRow:
	return RmbRow.make("pit.line",
		func(c: RmbClick) -> bool: return HotStones.is_pit_liner(c.item),
		func(c: RmbClick) -> Dictionary: return HotStones.set_down(c.a, c.pid, c.addr, c.target)).sent()


static func rmb_stream() -> RmbRow:
	return RmbRow.make("water.set_in_stream",
		func(c: RmbClick) -> bool: return c.kind == "water" and HotStones.is_vessel_item(c.item) and WaterContainers.water_l(c.st) >= WaterContainers.capacity(c.item) - 0.001,
		func(c: RmbClick) -> Dictionary: return HotStones.set_in_stream(c.a, c.pid, c.addr, c.target))


static func rmb_vessel() -> RmbRow:
	return RmbRow.make("water.set_down",
		func(c: RmbClick) -> bool: return WaterContainers.holds_water(c.item) and HotStones.is_vessel_item(c.item) and c.kind == "voxel",
		func(c: RmbClick) -> Dictionary: return HotStones.set_down(c.a, c.pid, c.addr, c.target))
