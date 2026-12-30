class_name ShaftFurnace
extends RefCounted
## The shaft furnace (M9; Block, 2026-12-18, question 690: both furnaces,
## the bowl furnace first). A fired fireclay shaft stacked on a bowl furnace
## that has a tuyere: ore and native copper go straight in with the charcoal,
## no crucible, and the copper runs down into a cake at the bottom, in
## bigger batches than a crucible holds. The packed shaft chokes the draft,
## so it only reaches smelting heat with the bellows worked through the
## tuyere. Copper collects in whole lots (Block, question 631), and each lot
## comes out as one copper cake, which melts down again in a crucible.
## Numbers in data/metal.json "shaft_furnace".
##
## Tin (Block, question 2515 (b): the shaft furnace only): washed tin stone
## is charged the same way and smelts down into tin cakes, kept for bronze
## (question 2516 (a)). A shaft holds one metal at a time: once copper or tin
## is in it, the other is refused until the shaft is emptied.
##
## State inside the bowl furnace's dict: e["furnace"]["shaft"] =
##   {"st": the shaft stack, "charge": [{"item", "cu", "q", "h"}],
##    "pool", "pool_q" (smelted, short of a lot), "cakes", "cake_q"
##    (whole lots run together at the bottom), "t": degrees C, "fired",
##    "metal": "copper" or "tin", what it holds (missing = copper)}


static func cfg() -> Dictionary:
	return GameData.metal_cfg("shaft_furnace")


static func is_shaft(item_id: String) -> bool:
	return bool(GameData.item(item_id).get("furnace", {}).get("shaft", false))


static func shaft_of(e: Dictionary) -> Dictionary:
	if not Furnace.lined(e):
		return {}
	return e["furnace"].get("shaft", {})


## The tin each charge item gives (kg), by item; {} when none.
static func tin_charge() -> Dictionary:
	return cfg().get("tin", {}).get("charge", {})


## Which metal an item smelts to in the shaft: "tin", "copper" or "".
static func metal_of(item_id: String) -> String:
	if tin_charge().has(item_id):
		return "tin"
	if (Smelting.cfg()["charge"] as Dictionary).has(item_id):
		return "copper"
	return ""


## The metal a shaft holds now: "" when it is empty.
static func metal_in(sh: Dictionary) -> String:
	if (sh.get("charge", []) as Array).is_empty() and int(sh.get("cakes", 0)) == 0 and float(sh.get("pool", 0.0)) <= 0.0001:
		return ""
	return str(sh.get("metal", "copper"))


## The cake item a shaft's metal comes out as.
static func cake_item(metal: String) -> String:
	return str(cfg().get("tin", {}).get("cake", "tin_cake")) if metal == "tin" else "copper_cake"


## "copper ingot(s)" or "tin ingot(s)" for the feedback lines.
static func _ingots(metal: String, n: int) -> String:
	return "%s ingot%s" % ["tin" if metal == "tin" else "copper", "" if n == 1 else "s"]


static func holds_kg(sh: Dictionary) -> float:
	return float(GameData.item(str(sh["st"]["item"])).get("furnace", {}).get("holds_kg", 5.0))


static func charge_kg(sh: Dictionary) -> float:
	var kg := float(sh.get("pool", 0.0)) + float(sh.get("cakes", 0)) * Smelting.lot_kg()
	for c in sh.get("charge", []):
		kg += float(c["cu"])
	return kg


## Whether a right-click of this item on this fire is shaft furnace work.
static func wants(item_id: String, e: Dictionary) -> bool:
	if e.get("type", "") != "fire":
		return false
	if is_shaft(item_id):
		return true
	if shaft_of(e).is_empty():
		return false
	var sc := Smelting.cfg()
	return metal_of(item_id) != "" or (sc["refuse"] as Dictionary).has(item_id)


static func use(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	var item: String = st["item"]
	if is_shaft(item):
		return _stack_on(a, pid, id, e, addr)
	var sc := Smelting.cfg()
	if Bloomery.is_iron(st):
		return a._fail(pid, "Iron won't melt down in a shaft furnace: no fire you can build gets it that hot.")   # the bloomery, 2026-12-27
	var metal := metal_of(item)
	if Arsenic.of_item(item) > 0.0 or Smelting.remelt_metal(st) == Arsenic.metal():
		return a._fail(pid, "The shaft would burn the arsenic off: melt it with the green ore's copper in a crucible instead.")
	if metal == "" and (sc["refuse"] as Dictionary).has(item):
		return a._fail(pid, str(sc["refuse"][item]))
	var sh := shaft_of(e)
	var has := metal_in(sh)
	if has != "" and has != metal:
		return a._fail(pid, "The shaft is smelting %s: a shaft holds one metal at a time. Let it finish and break out the %s first." % [has, _ingots(has, 2)])
	var cu := float(tin_charge()[item]) if metal == "tin" else float(sc["charge"][item])
	if charge_kg(sh) + cu > holds_kg(sh) + 0.0001:
		return a._fail(pid, "The shaft is full: it smelts %s of %s at a time." % [Units.mass(holds_kg(sh)), metal])
	Inventory.remove(inv, addr, 1)
	a.inventory_changed.emit(pid)
	sh["metal"] = metal
	(sh["charge"] as Array).append({"item": item, "cu": cu, "q": Smelting.charge_q(st), "h": 0.0})
	a.entities.changed(id)
	var n := floori((charge_kg(sh) + 0.0001) / Smelting.lot_kg())
	a.feedback.emit(pid, "Into the shaft with the charcoal: %s. Enough for %d %s (%s of %s at most). Work the bellows through the tuyere to bring it to smelting heat." % [
		ItemDefs.item_name(item).to_lower(), n, _ingots(metal, n), Units.mass(holds_kg(sh)), metal])
	return {"ok": true, "action": "charge_shaft", "id": id}


static func _stack_on(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	if not Furnace.lined(e) or not Furnace.has_tuyere(e):
		return a._fail(pid, "A shaft stands on a bowl furnace with a tuyere: line the pit with fireclay and set a tuyere through it first.")
	if not shaft_of(e).is_empty():
		return a._fail(pid, "There's already a shaft on this furnace.")
	if not Smelting.crucible_of(e).is_empty():
		return a._fail(pid, "Lift the crucible out first: in a shaft furnace the ore goes straight in with the charcoal.")
	if str(e.get("stage", "out")) in Fires.BURNING or str(e.get("stage", "out")) == "embers":
		return a._fail(pid, "Let the fire die and cool before you stack a shaft on the furnace.")
	var inv := a.inventory(pid)
	var ss: Dictionary = (Inventory.get_slot(inv, addr) as Dictionary).duplicate(true)
	ss["count"] = 1
	Inventory.remove(inv, addr, 1)
	# Metal left clinging in it from an earlier firing is still in there.
	var pool := float(ss.get("pool", 0.0))
	var pool_q := float(ss.get("pool_q", 50.0))
	ss.erase("pool")
	ss.erase("pool_q")
	var metal := str(ss.get("pool_metal", "copper"))
	ss.erase("pool_metal")
	e["furnace"]["shaft"] = {"st": ss, "charge": [], "pool": pool, "pool_q": pool_q, "cakes": 0, "cake_q": 50.0, "t": float(Smelting.cfg()["ambient_c"])}
	if pool > 0.0:
		e["furnace"]["shaft"]["metal"] = metal
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You stack the fireclay shaft on the bowl furnace. Light charcoal in it, right-click ore or native copper onto it, and work the bellows: the copper runs down into an ingot at the bottom.")
	return {"ok": true, "action": "stack_shaft", "id": id}


## The heat inside the shaft moves toward: the bowl furnace's, less the
## choked draft, which only the bellows through the tuyere make up.
static func target_c(a: GameAuthority, e: Dictionary) -> float:
	var t := Smelting.target_c(a, e)
	if t > float(Smelting.cfg()["ambient_c"]):
		t += float(cfg().get("draft_c", 0.0))
	return t


static func step(a: GameAuthority, e: Dictionary, dt: float) -> Array:
	var out := []
	var sh := shaft_of(e)
	if sh.is_empty() or dt <= 0.0:
		return out
	var sc := Smelting.cfg()
	var tt := target_c(a, e)
	var tau := (float(sc["blast_tau_h"]) if Smelting.blasting(a, e) else float(sc["tau_h"])) * Furnace.tau_mult(e)
	sh["t"] = tt + (float(sh["t"]) - tt) * exp(-dt / maxf(tau, 0.01))
	var melt := float(sc["melt_c"])
	if float(sh["t"]) < float(sc["lift_c"]):
		sh.erase("fired")
	if float(sh["t"]) < melt:
		return out
	if not bool(sh.get("fired", false)):
		sh["fired"] = true
		out.append("The shaft roars at smelting heat: keep it fed with charcoal and the bellows going.")
		var worn := wear_firing(a, e)
		if worn != "":
			out.append(worn)
			return out
	var reducing := float(e.get("coal", 0.0)) >= float(sc["reduce_coal"]) and str(e["stage"]) in ["kindling", "fuel"]
	var charge: Array = sh["charge"]
	for i in range(charge.size() - 1, -1, -1):
		var ch: Dictionary = charge[i]
		if str(ch["item"]) != "native_copper" and not reducing:
			continue
		ch["h"] = float(ch["h"]) + dt
		if float(ch["h"]) < float(sc["smelt_h"]) * float(cfg().get("smelt_mult", 1.0)) * PotBellows.smelt_mult(a, e):   # faster under pot bellows (question 3972)
			continue
		var got := float(ch["cu"])
		var had := float(sh.get("pool", 0.0))
		sh["pool_q"] = (float(sh.get("pool_q", 50.0)) * had + float(ch["q"]) * CoalFuel.sulphur_mult(e) * got) / maxf(had + got, 0.0001)   # (raw coal's sulphur)
		sh["pool"] = had + got
		charge.remove_at(i)
	var lot := Smelting.lot_kg()
	var made := 0
	while float(sh.get("pool", 0.0)) + 0.0001 >= lot:
		var n0 := int(sh.get("cakes", 0))
		sh["cake_q"] = (float(sh.get("cake_q", 50.0)) * n0 + float(sh.get("pool_q", 50.0))) / float(n0 + 1)
		sh["cakes"] = n0 + 1
		sh["pool"] = maxf(0.0, float(sh["pool"]) - lot)
		made += 1
	if made > 0 and charge.is_empty():
		out.append("The load in the shaft has all smelted down: %d %s lie in the bottom. Let it cool, then break it open (E)." % [int(sh["cakes"]), _ingots(metal_in(sh), int(sh["cakes"]))])
	return out


## A firing up to smelting heat wears the shaft; "" unless it crumbles.
static func wear_firing(a: GameAuthority, e: Dictionary) -> String:
	var sh := shaft_of(e)
	if sh.is_empty() or not Durability.wear(sh["st"], float(cfg().get("wear", 1.0))):
		return ""
	var cakes := int(sh.get("cakes", 0))
	var metal := metal_in(sh)
	e["furnace"].erase("shaft")
	for ch in sh["charge"]:   # the ore it was charged with falls out unsmelted
		a._spawn_item(Quality.make_stack(str(ch["item"]), 1), e["pos"] + Vector3(0.0, 0.05, -0.3))
	for i in cakes:
		a._spawn_item(_cake(float(sh.get("cake_q", 50.0)), metal), e["pos"] + Vector3(0.0, 0.05, 0.3))
	return "The shaft has cracked apart after many firings.%s" % (("  The %s fall out into the ashes." % _ingots(metal, cakes)) if cakes > 0 else "")


static func _cake(q: float, metal: String = "copper") -> Dictionary:
	var m := "tin" if metal == "tin" else "copper"
	return Quality.make_stack(cake_item(m), 1, [{"material": m, "condition": "cast", "q": clampf(q, 1.0, 100.0)}])


## E on a shaft furnace: break out the cakes once it has cooled, then lift
## the empty shaft off. {} when there's no shaft.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var sh := shaft_of(e)
	if sh.is_empty():
		return {}
	if float(sh["t"]) >= float(Smelting.cfg()["lift_c"]) or str(e.get("stage", "out")) in Fires.BURNING:
		a.feedback.emit(pid, "The shaft is %s.%s  Let the fire die and the shaft cool before you open it." % [FireHeat.words(float(sh["t"])), _contents(sh)])
		return {"ok": true, "action": "inspect"}
	var cakes := int(sh.get("cakes", 0))
	if cakes > 0:
		var metal := metal_in(sh)
		for i in cakes:
			Smelting._give(a, pid, _cake(float(sh.get("cake_q", 50.0)), metal), e["pos"])
		sh["cakes"] = 0
		Journal.note(a, pid, "casting" if metal != "tin" else "tin_smelted")   # first ingots from a furnace (copper: first metal)
		a.inventory_changed.emit(pid)
		a.entities.changed(id)
		a.feedback.emit(pid, "You break into the bottom of the shaft and pull out %d %s." % [cakes, _ingots(metal, cakes)])
		return {"ok": true, "action": "take_cakes", "id": id, "count": cakes}
	var st: Dictionary = (sh["st"] as Dictionary).duplicate(true)
	if float(sh.get("pool", 0.0)) > 0.0001:
		st["pool"] = sh["pool"]
		st["pool_q"] = sh.get("pool_q", 50.0)
		st["pool_metal"] = metal_in(sh)
	if a.give_stack(pid, st) == 0:
		return a._fail(pid, a._room_for(pid, str(st["item"])))
	for ch in sh["charge"]:
		Smelting._give(a, pid, Quality.make_stack(str(ch["item"]), 1), e["pos"])
	e["furnace"].erase("shaft")
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You lift the shaft off the bowl furnace.")
	return {"ok": true, "action": "take_shaft", "id": id}


static func _contents(sh: Dictionary) -> String:
	var parts := PackedStringArray()
	var n := (sh["charge"] as Array).size()
	if n > 0:
		parts.append("%d piece%s loaded" % [n, "" if n == 1 else "s"])
	if int(sh.get("cakes", 0)) > 0:
		parts.append("%d %s" % [int(sh["cakes"]), _ingots(metal_in(sh), int(sh["cakes"]))])
	if float(sh.get("pool", 0.0)) > 0.0001:
		parts.append("smelted %s for %d%% of the next ingot" % ["tin stone" if metal_in(sh) == "tin" else "ore", roundi(100.0 * float(sh["pool"]) / Smelting.lot_kg())])
	return "" if parts.is_empty() else "  It holds " + " and ".join(parts) + "."


## A line for the fire's inspect text.
static func describe(e: Dictionary) -> String:
	var sh := shaft_of(e)
	if sh.is_empty():
		return ""
	return "A fireclay shaft stands on it, %s.%s" % [FireHeat.words(float(sh["t"])), _contents(sh)]


# --- right click (RmbTable) ----------------------------------------------


static func rmb_use() -> RmbRow:
	# The shaft, ore straight in (M9).
	return RmbRow.make("shaft_furnace.use",
		func(c: RmbClick) -> bool: return ShaftFurnace.wants(c.item, c.e),
		func(c: RmbClick) -> Dictionary: return ShaftFurnace.use(c.a, c.pid, c.id, c.e, c.addr)).at("fire")
