class_name WaterContainers
extends RefCounted
## Water containers (Milestone 4, decided by Block): birch bark stitched with
## spruce-root lashing. Called through GameAuthority. A container is an
## ordinary stack (stack size 1) whose "water_l" says how much it holds, up
## to its item's holds_water_l. Right-click water with it to fill it;
## right-click anywhere else to drink a sip from it. One sip is
## survival.json hydration litres_per_sip and gives sip_amount water, the
## same as a sip at the stream.


static func holds_water(item_id: String) -> bool:
	return float(GameData.item(item_id).get("holds_water_l", 0.0)) > 0.0


static func capacity(item_id: String) -> float:
	return float(GameData.item(item_id).get("holds_water_l", 0.0))


static func water_l(st: Dictionary) -> float:
	return float(st.get("water_l", 0.0))


static func sip_l() -> float:
	return float(Survival.cfg("hydration")["litres_per_sip"])


## "Full", "Half full (0.5 l)" etc. through Units for the amount.
static func level_text(st: Dictionary) -> String:
	var w := water_l(st)
	if w <= 0.0001:
		return "empty"
	return "%s of %s%s" % [Units.volume(w), Liquids.name_of(st), Dairy.tag(st) if Liquids.kind(st) == FoodLiquids.BROTH else ""]


## Right-click water with a container selected: fill it.
static func fill(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null or not holds_water(st["item"]):
		return a._fail(pid, "")
	var mc: Vector3i = target.get("micro", Vector3i.ZERO)
	if a.world.get_micro(mc.x, mc.y, mc.z) != VoxelDefs.WATER:
		return a._fail(pid, "There's no water there.")
	if not Sea.water_left(a.world, mc.x, mc.y, mc.z):
		return a._fail(pid, "The tide has gone out there.")
	if not a._in_reach(pid, GameAuthority.micro_center(mc)):
		return a._fail(pid, "Too far away.")
	if JarLids.has_lid(st):
		return a._fail(pid, JarLids.refuse(st))
	var iced := Ice.fill_refuse(a, pid, mc)
	if iced != "":
		return a._fail(pid, iced)
	if not bool(GameData.item(st["item"]).get("lift_full", true)):
		return a._fail(pid, "Set the %s down and fill it from a bucket or skin." % ItemDefs.item_name(st["item"]).to_lower())
	if HotSprings.hot_water_at(a.world, mc.x >> 1, mc.z >> 1):
		return a._fail(pid, HotSprings.refuse_water())   # a hot spring's pool is for soaking only (question 98303)
	var held := Liquids.kind(st)
	if Salt.is_brine_water(a.world, mc.x >> 1, mc.z >> 1):
		return _fill_brine(a, pid, st, target)   # a salt spring (question 2010) or the sea (question 2452)
	if held != "" and held != Liquids.WATER and held != Liquids.MEAD:
		return a._fail(pid, "It holds %s: pour it out first (Shift+right-click)." % Liquids.name_of(st))
	var cap := capacity(st["item"])
	if water_l(st) >= cap - 0.0001:
		return a._fail(pid, "It's already full.")
	UnsafeWater.on_fill(st, UnsafeWater.is_unsafe(a.world, mc.x >> 1, mc.z >> 1))
	Bees.clear_brew(st)
	st["water_l"] = cap
	a.inventory_changed.emit(pid)
	a.feedback.emit(pid, "You fill the %s (%s). Right-click it anywhere to drink." % [ItemDefs.item_name(st["item"]).to_lower(), Units.volume(cap)])
	return {"ok": true, "action": "fill", "position": target.get("position", Vector3.ZERO)}


## Fill a container at a salt spring or from the sea: it holds brine (Salt),
## weaker from the sea.
static func _fill_brine(a: GameAuthority, pid: int, st: Dictionary, target: Dictionary) -> Dictionary:
	var held := Liquids.kind(st)
	var mc: Vector3i = target.get("micro", Vector3i.ZERO)
	var sea := not SaltSprings.brine_at(a.world, mc.x >> 1, mc.z >> 1)
	if held != "" and held != Salt.BRINE:
		return a._fail(pid, "This is %s and the %s holds %s: pour it out first (Shift+right-click)." % ["sea water" if sea else "a salt spring", ItemDefs.item_name(st["item"]).to_lower(), Liquids.name_of(st)])
	if Liquids.room(st) <= 0.0001:
		return a._fail(pid, "It's already full.")
	Bees.clear_brew(st)
	Salt.fill(st, Salt.strength_at(a.world, mc.x >> 1, mc.z >> 1))
	a.inventory_changed.emit(pid)
	if sea:
		a.feedback.emit(pid, "You fill the %s with sea water (%s): too salty to drink, but boiled down in a clay pot it leaves a little salt." % [ItemDefs.item_name(st["item"]).to_lower(), Units.volume(Liquids.amount(st))])
		return {"ok": true, "action": "fill_brine", "position": target.get("position", Vector3.ZERO)}
	a.feedback.emit(pid, "You fill the %s with brine from the salt spring (%s): too salty to drink, but boiled down in a clay pot it leaves salt." % [ItemDefs.item_name(st["item"]).to_lower(), Units.volume(Liquids.amount(st))])
	return {"ok": true, "action": "fill_brine", "position": target.get("position", Vector3.ZERO)}


## Right-click with a container selected, not at water: drink one sip.
static func drink(a: GameAuthority, pid: int, addr: String) -> Dictionary:
	if not a.players.has(pid) or a._asleep(pid):
		return a._fail(pid, "")
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null or not holds_water(st["item"]):
		return a._fail(pid, "")
	if JarLids.has_lid(st):
		return a._fail(pid, JarLids.refuse(st))   # lift the lid off to drink (Block, question 611)
	if water_l(st) <= 0.0001:
		return a._fail(pid, "It's empty: right-click water with it to fill it.")
	if not Liquids.drinkable(st):
		return a._fail(pid, "You can't drink %s." % Liquids.name_of(st))
	var v := a.vitals(pid)
	if float(v["water"]) >= 99.5:
		return a._fail(pid, "You're not thirsty.")
	var unsafe := bool(st.get("unsafe", false))
	var sip := minf(sip_l(), water_l(st))
	# Honey Meadwort keeps its liquid id while it ferments. Berry
	# Meadwort only gets its final id when the must is ready.
	var kind := Liquids.kind(st)
	var ease := float(Liquids.defs().get(kind, {}).get("eases_h", 0.0))
	var brew := Bees.sip_extra(a, v, st, sip)
	var food := Liquids.sip_kcal(a, v, st, sip)
	var message := brew if brew != "" else food
	if ease > 0.0 and (kind != "meadwort" or Bees.is_mead(a, st)):
		v["eased_h"] = maxf(float(v.get("eased_h", 0.0)), ease)
		message += " The meadowsweet eases your aches."
	st["water_l"] = maxf(0.0, water_l(st) - sip_l())
	if water_l(st) <= 0.0001:
		Liquids.empty(st)
	Survival.drink(v)
	if message != "":
		a.feedback.emit(pid, message)
	UnsafeWater.sip(v, unsafe)   # any sickness shows hours later (question 2024)
	a.inventory_changed.emit(pid)
	return {"ok": true, "action": "drink", "water": float(v["water"]), "left_l": water_l(st), "position": a.players[pid]["pos"]}


# --- right click (RmbTable) ----------------------------------------------


static func rmb_fill() -> RmbRow:
	return RmbRow.make("water.fill",
		func(c: RmbClick) -> bool: return WaterContainers.holds_water(c.item) and c.kind == "water",
		func(c: RmbClick) -> Dictionary: return WaterContainers.fill(c.a, c.pid, c.addr, c.target))


static func rmb_drink() -> RmbRow:
	return RmbRow.make("water.drink",
		func(c: RmbClick) -> bool: return WaterContainers.holds_water(c.item),
		func(c: RmbClick) -> Dictionary: return WaterContainers.drink(c.a, c.pid, c.addr)).sent()
