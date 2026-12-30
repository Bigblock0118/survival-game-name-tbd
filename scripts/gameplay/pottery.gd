class_name Pottery
extends RefCounted
## Clay firing and pottery (asked for by Block, 2026-12-17; first draft). Pots
## are coil-built from clay (Coiling) into greenware: an unfired pot, bowl or
## jar (items with "greenware" in data/items.json). Greenware dries over game
## time, then is pit-fired: set into a bare fire pit, packed with cut grass if
## you have it, and a fire laid and burned over it. Once it has had enough
## heat and the pit has cooled, E takes it out fired, or cracked into
## potsherds, which grind in the mortar into grog: the best temper, and later
## the grog in fireclay (M8). Numbers in data/fire.json "pottery".
##
## Greenware stack keys: "dry" (0 to 1), "stress" (from drying it fast by a
## fire), "seams" (weak seams from coils never smoothed in), "soak" (rain it
## has taken), "burnish_n" (strokes of the fine burnish) and the flags
## "temper_<kind>", "burnished" and "burnished_fine" (carried onto the fired
## piece, with "fire_soft" or "fire_hard" from the firing heat).
## A fire's pieces live in e["firing"]: [{"stack", "heat_h", "cool_h",
## "packed", "level_h" (heat level x hours), "fired": "" | "fired" | "cracked"}].
##
## Block's answers of 2026-12-18: burnishing both ways (Q240: the light
## burnish on finishing, and a better timed one with a smooth stone on
## leather-hard greenware), rain and water slump greenware back into clay
## (Q241), the fuel sets the firing heat (Q242: species and dryness; charcoal
## hottest, Q287), fired pots never break (Q243), and more pottery (Q244:
## lamps, tube hives, lids, water jars, spindle whorls, loom weights).
##
## Fireclay and the crucible (Block, question 282 and 244): fireclay is clay
## kneaded with grog at a fixed 2 to 1 (a steps recipe). Coil-built pieces
## made of it are tempered already (`PRE_TEMPERED`), and slump back into
## fireclay, not clay (`body_of`). The fired crucible waits for M9 smelting.


static func cfg() -> Dictionary:
	return Fires.cfg().get("pottery", {})


static func gdef(item_id: String) -> Dictionary:
	return GameData.item(item_id).get("greenware", {})


static func is_greenware(item_id: String) -> bool:
	return not gdef(item_id).is_empty()


## Greenware that is fired in a pit or kiln (greenware.fires_into). Mud
## bricks only dry (greenware.dries_into): they never go into a fire.
static func fires(item_id: String) -> bool:
	return gdef(item_id).has("fires_into")


static func dryness(st: Dictionary) -> float:
	return clampf(float(st.get("dry", 0.0)), 0.0, 1.0)


# --- making it (Coiling calls these) ------------------------------------------

## The first coil: knead the best temper carried into the clay (grog, then
## crushed shell, sand, chopped grass). It is kept in the workpiece's "taken"
## so abandoning the pot gives it back.
static func knead_temper(a: GameAuthority, pid: int, e: Dictionary) -> void:
	var flag := str(PRE_TEMPERED.get(str(Crafting.recipe_of(e).get("input", "")), ""))
	if flag != "":
		var fl0: Array = e.get("flags", [])
		fl0.append(flag)
		e["flags"] = fl0
		a.feedback.emit(pid, "The crushed pottery is already kneaded through the fireclay: it needs no other filler.")
		return
	var inv := a.inventory(pid)
	for t in cfg().get("tempers", []):
		var item := str(t["item"])
		if Inventory.count_item(inv, item) < int(t["count"]):
			continue
		var got: Array = Inventory.take_item(inv, item, int(t["count"]))
		var taken: Dictionary = e.get("taken", {})
		taken["temper"] = got
		e["taken"] = taken
		Workpieces.note_taken_by(e, "temper", pid, got.size())
		var fl: Array = e.get("flags", [])
		fl.append(str(t["flag"]))
		e["flags"] = fl
		a.inventory_changed.emit(pid)
		a.feedback.emit(pid, "You knead %s into the clay as filler, so it stands the heat of the firing better." % temper_name(str(t["flag"])))
		return
	a.feedback.emit(pid, "You have no filler (crushed pottery, a mussel shell, sand or cut grass): clay without filler often cracks in the firing.")


## Bodies that carry their own temper: a piece coiled from one gets the flag
## at once, and nothing more is kneaded in.
const PRE_TEMPERED := {"fireclay": "temper_grog"}


## The rim is smoothed in: a hammerstone carried burnishes the surface.
static func burnish_on_finish(a: GameAuthority, pid: int, e: Dictionary) -> void:
	if Inventory.count_item(a.inventory(pid), str(cfg().get("burnish_tool", "hammerstone"))) <= 0:
		return
	var fl: Array = e.get("flags", [])
	fl.append("burnished")
	e["flags"] = fl
	a.feedback.emit(pid, "You rub the leather-hard surface smooth and glossy with your hammerstone: burnished, it will seep less.")


## Q240: right-click the burnishing stone onto greenware lying on the ground.
static func wants_burnish(a: GameAuthority, item: String, target: Dictionary) -> bool:
	if item != str(cfg().get("burnish_tool", "hammerstone")) or target.get("kind", "") != "entity":
		return false
	var e := a.entities.get_entity(int(target["id"]))
	return str(e.get("type", "")) == "item" and is_greenware(str(e.get("item", "")))


## Why greenware `e` can't take the fine burnish now ("" when it can).
static func burnish_refusal(e: Dictionary) -> String:
	var c := cfg()
	var nm := ItemDefs.item_name(str(e["item"])).to_lower()
	if bool(e.get("burnished_fine", false)):
		return "The %s is already burnished to a gloss." % nm
	var d := dryness(e)
	if d < float(c["leather_min"]):
		return "The clay is still too soft: the stone drags and smears it. Let the %s dry to leather-hard first." % nm
	if d > float(c["leather_max"]):
		return "The %s is too dry to burnish: the stone only scratches it. Burnish while it is leather-hard, before it pales." % nm
	return ""


## One stroke of the fine burnish. Leather-hard only: wet clay smears, dry
## clay only scratches. burnish_strokes strokes make it burnished_fine.
static func burnish(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var c := cfg()
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	var why := burnish_refusal(e)
	if why != "":
		return a._fail(pid, why)
	var nm := ItemDefs.item_name(str(e["item"])).to_lower()
	var n := int(e.get("burnish_n", 0)) + 1
	var need := int(c["burnish_strokes"])
	if n >= need:
		e.erase("burnish_n")
		e["burnished_fine"] = true
		e["burnished"] = true
		a.feedback.emit(pid, "You rub the leather-hard %s with the smooth stone until it shines: burnished like this it will hardly seep, and it fires a little better." % nm)
	else:
		e["burnish_n"] = n
		a.feedback.emit(pid, "You rub the stone over the leather-hard clay (%d of %d)." % [n, need])
	a.entities.changed(id)
	return {"ok": true, "action": "burnish", "id": id, "done": n >= need}


## How much a fired clay stack seeps, from its finish and its firing (Sealing).
static func leak_mult(st: Dictionary) -> float:
	var c := cfg()
	var h: Dictionary = c.get("heat", {})
	var m := 1.0
	if bool(st.get("burnished_fine", false)):
		m *= float(c.get("fine_leak_mult", 1.0))
	elif bool(st.get("burnished", false)):
		m *= float(c.get("burnish_leak_mult", 1.0))
	if bool(st.get("fire_soft", false)):
		m *= float(h.get("soft_leak_mult", 1.0))
	elif bool(st.get("fire_hard", false)):
		m *= float(h.get("hard_leak_mult", 1.0))
	return m


static func temper_of(st: Dictionary) -> Dictionary:
	for t in cfg().get("tempers", []):
		if bool(st.get(str(t["flag"]), false)):
			return t
	return {}


static func temper_name(flag: String) -> String:
	return {"temper_grog": "crushed pottery", "temper_shell": "crushed mussel shell", "temper_sand": "sand", "temper_grass": "chopped grass",
		"temper_chaff": "chaff", "temper_straw": "chopped straw"}.get(flag, "temper")


# --- drying -----------------------------------------------------------------------

## Dry one greenware stack by `hours`. by_fire: within fire_dry_m of a
## burning fire (faster, but it stresses the clay). True if it changed.
static func dry_stack(st: Dictionary, hours: float, by_fire := false, heat := 1.0) -> bool:
	var g := gdef(str(st.get("item", "")))
	if g.is_empty() or hours <= 0.0 or dryness(st) >= 1.0:
		return false
	var c := cfg()
	var rate := heat / maxf(0.1, float(g.get("dry_h", 30.0)))   # heat: summer heat's drying speed (SummerHeat.dry_mult)
	if by_fire:
		rate *= float(c["fire_dry_mult"])
		st["stress"] = minf(float(c["max_stress"]), float(st.get("stress", 0.0)) + float(c["fire_stress_per_h"]) * hours)
	st["dry"] = minf(1.0, dryness(st) + rate * hours)
	if dryness(st) >= 1.0 and g.has("dries_into"):
		# Sun-dried, it is its own item (a wet mud brick becomes a mud brick).
		ItemDefs.retype(st, str(g["dries_into"]))
		for k in ["dry", "stress", "soak"]:
			st.erase(k)
	return true


## Carried greenware dries too (the curing pass, Gathering.cure_all).
static func dry_carried(a: GameAuthority, hours: float) -> void:
	for pid in a.players:
		var changed := false
		if slump_carried(a, pid):
			changed = true
		for st in CarriedStacks.all(a.inventory(pid)):
			if dry_stack(st, hours):
				changed = true
		if changed:
			a.inventory_changed.emit(pid)


## Greenware carried into water deep enough to soak you (carried_soak_m)
## slumps back into its clay (Block, question 444). True when any did.
static func slump_carried(a: GameAuthority, pid: int) -> bool:
	if not a.players[pid].has("pos") or PlayerSurvival.water_depth(a, pid) < float(cfg().get("carried_soak_m", 1.0)):
		return false
	var inv := a.inventory(pid)
	var back := {}   # body item -> lumps' worth (summed before rounding down)
	for s in CarriedStacks.slots(inv):   # wherever it is: the water reaches it all
		var st: Dictionary = s[0][s[1]]
		if not is_greenware(str(st.get("item", ""))):
			continue
		var body := body_of(str(st["item"]))
		back[body] = float(back.get(body, 0.0)) + slump_share(str(st["item"])) * int(st.get("count", 1))
		s[0][s[1]] = null
	if back.is_empty():
		return false
	for body in back:
		var n := _whole(float(back[body]))
		if n > 0:
			Panning.give_or_drop(a, pid, str(body), n, a.players[pid]["pos"])
	a.feedback.emit(pid, "The water soaks through: the unfired clay you carried slumps back into lumps of clay.")
	return true


## Greenware lying on the ground: faster beside a burning fire.
static func dry_item(a: GameAuthority, e: Dictionary, hours: float) -> bool:
	if not is_greenware(str(e.get("item", ""))):
		return false
	var c := cfg()
	# Rain soaks it (Q241); it dries off again slowly.
	var rain := hours * Weather.wet_share(a.world, e["pos"], a.clock.hours - hours, a.clock.hours)
	var soak := float(e.get("soak", 0.0))
	var was := soak
	soak = maxf(0.0, soak + rain - float(c.get("dry_soak_per_h", 0.5)) * (hours - rain))
	if soak > 0.0:
		e["soak"] = soak
	else:
		e.erase("soak")
	if rain > 0.0:
		return true
	if dryness(e) >= 1.0:
		return soak != was
	var by_fire := not Fires.fire_near(a.entities, e["pos"], float(cfg()["fire_dry_m"]), Fires.FLAMING).is_empty()
	return dry_stack(e, hours, by_fire, SummerHeat.dry_over(a.world, e["pos"], a.clock.hours - hours, a.clock.hours))   # summer heat dries it faster (question 3533)


# --- rain and water (Q241) --------------------------------------------------------

## Lumps of clay (or fireclay) the recipe that makes a greenware item takes:
## its input, its extras of the same body and any its steps use. A recipe that
## makes several from them (`count`) shares these out: see `slump_share`.
static func clay_of(item_id: String) -> int:
	var r := _made_by(item_id)
	if r.is_empty():
		return 1
	var body := str(r["input"])
	var n := 1 + int((r.get("extras", {}) as Dictionary).get(body, 0))
	for stage in r.get("stages", []):
		n += int(((stage as Dictionary).get("uses", {}) as Dictionary).get(body, 0))
	return n


## Lumps' worth of clay one greenware item gives back when it slumps: the clay
## its recipe took, shared among the pieces it makes, times slump_clay. Three
## clay cores rolled from one lump are a third of a lump each, so no number of
## slumps gives back more clay than went in (no free items, Kyle, 2026-12-23).
static func slump_share(item_id: String) -> float:
	var r := _made_by(item_id)
	var made := 1 if r.is_empty() else maxi(1, int(r.get("count", 1)))
	return clay_of(item_id) * float(cfg().get("slump_clay", 1.0)) / made


## Whole lumps in a share, rounded down (a hair over, so 3 x 1/3 is 1).
static func _whole(share: float) -> int:
	return floori(share + 0.0001)


## What a greenware item slumps back into: its recipe's input, raw clay
## or fireclay.
static func body_of(item_id: String) -> String:
	var r := _made_by(item_id)
	return "clay" if r.is_empty() else str(r["input"])


## The recipe that makes a greenware item: its coil recipe if it has one,
## else any recipe with it as the output (moulds, cores, bricks).
static func _made_by(item_id: String) -> Dictionary:
	var other := {}
	for rid in GameData.recipes():
		var r: Dictionary = GameData.recipe(rid)
		if str(r.get("output", "")) != item_id:
			continue
		if str(r.get("kind", "")) == "coil":
			return r
		if other.is_empty():
			other = r
	return other


## Greenware on the ground that lies in water, or has soaked up slump_rain_h
## of rain, slumps back into raw clay. True when it slumped (the entity is
## replaced by the clay).
static func slumps(a: GameAuthority, id: int, e: Dictionary) -> bool:
	if not is_greenware(str(e.get("item", ""))):
		return false
	var p: Vector3 = e["pos"]
	var wet := a.world.get_micro(floori(p.x / VoxelDefs.MICRO_SIZE), floori((p.y + 0.05) / VoxelDefs.MICRO_SIZE), floori(p.z / VoxelDefs.MICRO_SIZE)) == VoxelDefs.WATER
	if not wet and float(e.get("soak", 0.0)) < float(cfg().get("slump_rain_h", 1.5)):
		return false
	var n := _whole(slump_share(str(e["item"])) * int(e.get("count", 1)))
	a.entities.remove(id)
	if n > 0:
		a._spawn_item(Quality.make_stack(body_of(str(e["item"])), n), p)
	return true


# --- lids (Q244) --------------------------------------------------------------------

static func lid_def(item_id: String) -> Dictionary:
	return GameData.item(item_id).get("pot_lid", {})


## A lid right-clicked onto a fire with an unlidded pot on it.
static func wants_lid(e: Dictionary, item_id: String) -> bool:
	return not lid_def(item_id).is_empty() and Boiling.has_pot(e) and not (e["pot"] as Dictionary).has("lid")


static func put_lid(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var piece := Inventory.remove(a.inventory(pid), addr, 1)
	e["pot"]["lid"] = piece
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You set the lid on the %s: it comes to the boil sooner and boils away less." % ItemDefs.item_name(e["pot"]["stack"]["item"]).to_lower())
	return {"ok": true, "action": "lid", "id": id, "position": e["pos"]}


## Jars a lid closes (Block, question 445): pot_lid "closes" on the lid item.
static func closes(lid_item: String, jar_item: String) -> bool:
	return jar_item in (lid_def(lid_item).get("closes", []) as Array)


## The jar a lid right-clicked at `target` would close: a placed storage jar
## aimed at ({"entity": e}), else the first unsealed jar carried ({"stack": st}).
static func jar_for_lid(a: GameAuthority, pid: int, item_id: String, target: Dictionary) -> Dictionary:
	if lid_def(item_id).get("closes", []).is_empty():
		return {}
	var kind := str(target.get("kind", ""))
	if kind == "entity":
		var e := a.entities.get_entity(int(target["id"]))
		if e.get("type", "") == "storage" and e.has("item") and closes(item_id, str(e["item"].get("item", ""))) \
				and not e["item"].has("lid"):
			return {"entity": e}
		if SoakingJars.is_jar(e) and closes(item_id, str(e["stack"].get("item", ""))) and not e["stack"].has("lid"):
			return {"entity": e, "vessel": true}   # a set-down soaking jar (question 3534 (b))
		return {}
	if kind != "":
		return {}
	for pair in Inventory.stacks(a.inventory(pid)):
		var st: Dictionary = pair[1]
		if closes(item_id, str(st.get("item", ""))) and not st.has("lid"):
			return {"stack": st}   # a jar with pitched seams still takes a lid (question 611)
	return {}


static func wants_close(a: GameAuthority, pid: int, item_id: String, target: Dictionary) -> bool:
	return not jar_for_lid(a, pid, item_id, target).is_empty()


## Close a jar with the held lid: it is sealed like pitch round the lid
## (the jar stack keeps the lid under "lid"): water no longer seeps, and food
## in a placed jar spoils at its sealed_mult (Block, question 445).
static func close_jar(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var got := jar_for_lid(a, pid, str(Inventory.get_slot(a.inventory(pid), addr)["item"]), target)
	if got.is_empty():
		return a._fail(pid, "No open jar here for the lid.")
	var st: Dictionary
	if got.has("entity"):
		var e: Dictionary = got["entity"]
		if not a._in_reach(pid, e["pos"]):
			return a._fail(pid, "Too far away.")
		st = e["stack"] if got.has("vessel") else e["item"]
	else:
		st = got["stack"]
	JarLids.on_close(st)
	st["lid"] = Inventory.remove(a.inventory(pid), addr, 1)
	st["sealed"] = true
	a.inventory_changed.emit(pid)
	if got.has("entity"):
		a.entities.changed(int(target["id"]))
	if got.has("vessel"):
		a.feedback.emit(pid, "You set the lid on the %s. Under it, hides in steeped tan liquor tan; E lifts the lid off again." % ItemDefs.item_name(st["item"]).to_lower())
	else:
		a.feedback.emit(pid, "You press the lid onto the %s and seal it round: it keeps what's inside far longer." % ItemDefs.item_name(st["item"]).to_lower())
	return {"ok": true, "action": "lid"}


## Multiplier a pot's lid puts on `key` ("heat_mult", "boil_off_mult").
static func lid_mult(pot: Dictionary, key: String) -> float:
	if not pot.has("lid"):
		return 1.0
	return float(lid_def(str(pot["lid"].get("item", ""))).get(key, 1.0))


# --- pit firing ---------------------------------------------------------------------

static func pieces(e: Dictionary) -> Array:
	return e.get("firing", [])


static func _pit_bare(e: Dictionary) -> bool:
	return e["stage"] in ["laid", "out"] and (e["lay"] as Array).is_empty() and (e.get("tinder", {}) as Dictionary).is_empty()


static func would_set(e: Dictionary, item_id: String) -> bool:
	return fires(item_id) and _pit_bare(e) and not Kiln.built(e)   # a kiln's pots go in its chamber


static func would_pack(e: Dictionary, item_id: String) -> bool:
	if item_id != str(cfg().get("pack_item", "cut_grass")) or not _pit_bare(e):
		return false
	for p in pieces(e):
		if not bool(p.get("packed", false)) and str(p.get("fired", "")) == "":
			return true
	return false


## Right-click greenware onto a bare fire pit: set it in to be fired.
static func set_in(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "")
	var list := pieces(e)
	if list.size() >= int(cfg()["max_in_pit"]):
		return a._fail(pid, "There's no room for more pots in this pit (%d)." % int(cfg()["max_in_pit"]))
	var piece := Inventory.remove(inv, addr, 1)
	var entry := {"stack": piece, "heat_h": 0.0, "cool_h": 0.0, "packed": false, "fired": ""}
	if Classes.mult(a, pid, "firing_crack") != 1.0:
		entry["crack_mult"] = Classes.mult(a, pid, "firing_crack")   # set in by a potter (Classes)
	list.append(entry)
	e["firing"] = list
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	var warn := ""
	if dryness(piece) < 0.999:
		warn = "  It is still %d%% damp: damp clay bursts in the fire, so let it dry first." % roundi(100.0 * (1.0 - dryness(piece)))
	a.feedback.emit(pid, "You set the %s in the pit. Pack it round with cut grass if you have it, then lay a fire over it and keep it burning about %s.%s" % [
		ItemDefs.item_name(piece["item"]).to_lower(), Fires.game_time(float(cfg()["fire_hours"])), warn])
	return {"ok": true, "action": "set_firing", "id": id, "position": e["pos"]}


## Right-click cut grass onto a pit with pots in it: pack them round.
static func pack(a: GameAuthority, pid: int, id: int, e: Dictionary, _addr: String) -> Dictionary:
	var c := cfg()
	var item := str(c["pack_item"])
	var n := int(c["pack_count"])
	var inv := a.inventory(pid)
	if Inventory.count_item(inv, item) < n:
		return a._fail(pid, "You need %d %s to pack the pots." % [n, ItemDefs.item_name(item).to_lower()])
	Inventory.take_item(inv, item, n)
	for p in pieces(e):
		p["packed"] = true
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You pack grass round the pots: it burns quickly and evens out the heat, so they are less likely to crack.")
	return {"ok": true, "action": "pack_firing", "id": id, "position": e["pos"]}


## The chance one piece cracks in the firing.
static func crack_chance(p: Dictionary) -> float:
	var c := cfg()
	var st: Dictionary = p["stack"]
	var t := temper_of(st)
	var tm := float(t.get("crack_mult", c["untempered"]["crack_mult"]))
	var ch := float(c["crack_base"]) * tm + float(c["damp_crack"]) * (1.0 - float(p.get("dry_at", dryness(st)))) \
		+ float(c["seam_crack"]) * int(st.get("seams", 0)) + float(st.get("stress", 0.0))
	if bool(p.get("packed", false)):
		ch *= float(c["packed_mult"])
	ch *= BrickHearths.crack_mult(p)
	ch *= float(p.get("crack_mult", 1.0))   # set in by a potter (Classes)
	ch *= 1.0 - float(c["quality_cut"]) * clampf(float(st.get("q", 50.0)), 0.0, 100.0) / 100.0
	return clampf(ch, float(c["min_crack"]), float(c["max_crack"]))


## How hot a fire burns for firing pots (Q242): its wood's heat value over
## the reference, so species and dryness count and charcoal is hottest. A
## fire with no wood recorded counts as the reference.
static func heat_level(e: Dictionary) -> float:
	var hv := float(e.get("heat_v", 0.0))
	if hv <= 0.0:
		return 1.0
	return clampf(hv / float(Fires.cfg()["ref_heat_value"]), 0.1, float(cfg().get("heat", {}).get("max_level", 1.6)))


## The mean heat level a piece in the pit has had (1 when it has had none).
static func piece_level(p: Dictionary) -> float:
	var h := float(p.get("heat_h", 0.0))
	return float(p.get("level_h", h)) / h if h > 0.0 else 1.0


## "soft", "hard" or "" for a firing at heat level `level`.
static func firing_kind(level: float) -> String:
	var h: Dictionary = cfg().get("heat", {})
	if level < float(h.get("soft_below", 0.0)):
		return "soft"
	if level >= float(h.get("hard_from", 99.0)):
		return "hard"
	return ""


## The fired piece (or potsherds) a fired greenware stack becomes, at the
## firing's mean heat level.
static func fired_stacks(st: Dictionary, cracked: bool, level := 1.0) -> Array:
	var g := gdef(str(st["item"]))
	if cracked:
		var sherds := int(g.get("sherds", 2))
		return [Quality.make_stack("potsherd", sherds)] if sherds > 0 else []   # a small core only crumbles
	var c := cfg()
	var t := temper_of(st)
	var q := float(st.get("q", 50.0)) * float(t.get("q_mult", c["untempered"]["q_mult"]))
	if bool(st.get("burnished_fine", false)):
		q *= float(c.get("fine_q_mult", 1.0))
	var kind := firing_kind(level)
	if kind != "":
		q *= float(c.get("heat", {}).get(kind + "_q_mult", 1.0))
	var out := Quality.make_stack(str(g["fires_into"]), 1, [{"material": "clay", "condition": "normal", "q": clampf(q, 1.0, 100.0)}])
	for k in st:
		if str(k).begins_with("temper_") or str(k).begins_with("burnished"):
			out[k] = st[k]
	out.erase("burnish_n")
	if kind != "":
		out["fire_" + kind] = true
	return [out]


## Step one fire's pieces by dt game hours. Returns event texts.
static func step(e: Dictionary, dt: float) -> Array:
	var out := []
	var list := pieces(e)
	if list.is_empty():
		return out
	var heat := 0.0
	if e["stage"] in ["kindling", "fuel"]:
		heat = 1.0
	elif e["stage"] == "embers":
		heat = float(cfg()["embers_mult"])
	var level := BrickHearths.firing_level(e, heat_level(e))   # hotter on fireclay bricks (question 633)
	var need := float(cfg()["fire_hours"])
	var told := false
	for i in list.size():
		var p: Dictionary = list[i]
		if heat <= 0.0:
			if float(p["heat_h"]) > 0.0:
				p["cool_h"] = float(p["cool_h"]) + dt
			continue
		p["cool_h"] = 0.0
		if bool(e.get("brick_hearth", false)):
			p["brick"] = true
		if not p.has("dry_at"):
			p["dry_at"] = dryness(p["stack"])   # how damp it was when the heat reached it
		if str(p.get("fired", "")) != "":
			continue
		p["heat_h"] = float(p["heat_h"]) + heat * dt
		p["level_h"] = float(p.get("level_h", 0.0)) + level * heat * dt
		if float(p["heat_h"]) < need:
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = int(e.get("id", 0)) * 7919 + i * 131 + int(float(p["heat_h"]) * 1000.0)
		p["fired"] = "cracked" if rng.randf() < crack_chance(p) else "fired"
		if not told:
			out.append("The pots in the pit have had their firing: let the fire die and the pit cool before you take them out.")
			told = true
	return out


static func cool(p: Dictionary) -> bool:
	return float(p["heat_h"]) <= 0.0 or float(p["cool_h"]) >= float(cfg()["cool_hours"])


## Give what came out of a firing to player pid: as much as fits, the rest at
## their feet. False, with nothing changed, when none of it fits.
static func hand_over(a: GameAuthority, pid: int, st: Dictionary) -> bool:
	var n := a.give_stack(pid, st.duplicate(true))
	if n <= 0:
		return false
	if n < int(st["count"]):
		var rest := st.duplicate(true)
		Inventory.drop_front(rest, n)
		a._spawn_item(rest, a.players[pid]["pos"])
		a.feedback.emit(pid, "You can't carry all of it: the rest lies at your feet.")
	return true


## E on a bare pit with pieces in it: take the last one out once cool.
## Returns {} when the pit holds none.
static func take_out(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var list := pieces(e)
	if list.is_empty():
		return {}
	var p: Dictionary = list[list.size() - 1]
	if not cool(p):
		return a._fail(pid, "The pit is still hot: let it cool slowly (about %s more), or the pots will crack in the cold air." % Fires.game_time(float(cfg()["cool_hours"]) - float(p["cool_h"])))
	var st: Dictionary = p["stack"]
	var fired := str(p.get("fired", ""))
	var got: Array = [st.duplicate(true)] if fired == "" else fired_stacks(st, fired == "cracked", piece_level(p))
	for g in got:
		if not hand_over(a, pid, g):
			return a._fail(pid, a._room_for(pid, g["item"]))
	list.remove_at(list.size() - 1)
	if list.is_empty():
		e.erase("firing")
	a.entities.changed(id)
	a.inventory_changed.emit(pid)
	var nm := ItemDefs.item_name(st["item"]).to_lower()
	var text := ""
	match fired:
		"fired":
			text = "You lift out the %s: it rings when tapped." % ItemDefs.item_name(got[0]["item"]).to_lower()
			if bool(got[0].get("fire_soft", false)):
				text = "You lift out the %s, but it only thuds when tapped: the fire was too cool, so it is soft-fired and weak. Hotter, drier wood or charcoal fires harder." % ItemDefs.item_name(got[0]["item"]).to_lower()
			elif bool(got[0].get("fire_hard", false)):
				text = "You lift out the %s: it rings clear when tapped, fired hard in a hot fire." % ItemDefs.item_name(got[0]["item"]).to_lower()
			Journal.made(a, pid, str(got[0]["item"]))
		"cracked":
			text = "The %s cracked in the fire: you pick out %d potsherds. Ground in a mortar they make crushed pottery, the best filler." % [nm, int(got[0]["count"])] if not got.is_empty() \
				else "The %s cracked in the fire and falls to crumbs in your hand." % nm
		_:
			text = "You take the %s back out, unfired." % nm if float(p["heat_h"]) <= 0.0 else \
				"You take the %s out half-fired: set it back in and give it a longer fire." % nm
	a.feedback.emit(pid, text)
	return {"ok": true, "action": "take_firing", "fired": fired, "items": got}


static func describe(e: Dictionary) -> String:
	var list := pieces(e)
	if list.is_empty():
		return ""
	var p: Dictionary = list[0]
	var need := float(cfg()["fire_hours"])
	var state := "fired" if str(p.get("fired", "")) != "" else ("heated %s of %s" % [Fires.game_time(float(p["heat_h"])), Fires.game_time(need)]
		if float(p["heat_h"]) > 0.0 else "not yet fired")
	if not e["stage"] in ["kindling", "fuel", "embers"] and float(p["heat_h"]) > 0.0:
		state += ", cooling" if not cool(p) else ", cool"
	if e["stage"] in ["kindling", "fuel", "embers"]:
		match firing_kind(heat_level(e)):
			"soft":
				state += "; the fire burns too cool to fire them hard"
			"hard":
				state += "; the fire burns hot"
	var packed := " packed in grass" if bool(p.get("packed", false)) else ""
	return "%d pot%s in the pit%s (%s)." % [list.size(), "" if list.size() == 1 else "s", packed, state]


## A line for the item details: how dry greenware is, its temper and finish.
static func describe_line(st: Dictionary) -> String:
	var item := str(st.get("item", ""))
	var bits := PackedStringArray()
	if is_greenware(item):
		var d := dryness(st)
		if d >= 1.0:
			bits.append("Bone dry: ready to fire in a pit")
		else:
			var left := (1.0 - d) * float(gdef(item).get("dry_h", 30.0))
			bits.append("Drying %d%% (about %d game hours left; faster beside a fire, but that strains it)" % [roundi(100.0 * d), ceili(left)])
		if float(st.get("stress", 0.0)) > 0.0:
			bits.append("strained by drying fast")
		if int(st.get("seams", 0)) > 0:
			bits.append("%d weak seam%s" % [int(st["seams"]), "" if int(st["seams"]) == 1 else "s"])
		if d >= float(cfg()["leather_min"]) and d <= float(cfg()["leather_max"]) and not bool(st.get("burnished_fine", false)):
			bits.append("leather-hard: right-click it with a hammerstone where it lies to burnish it")
		if float(st.get("soak", 0.0)) > 0.0:
			bits.append("rain-soaked and softening: get it under cover")
	elif GameData.item(item).get("parts", []).size() > 0 and str(GameData.item(item)["parts"][0].get("role", "")) == "clay_body":
		bits.append("Fired clay")
	else:
		return ""
	var t := temper_of(st)
	bits.append("mixed with %s" % temper_name(str(t["flag"])) if not t.is_empty() else "no filler")
	if bool(st.get("burnished_fine", false)):
		bits.append("finely burnished")
	elif bool(st.get("burnished", false)):
		bits.append("burnished")
	if bool(st.get("fire_soft", false)):
		bits.append("soft-fired (the fire was too cool)")
	elif bool(st.get("fire_hard", false)):
		bits.append("hard-fired")
	return ", ".join(bits)


# --- right click (RmbTable) ----------------------------------------------


static func rmb_burnish() -> RmbRow:
	return RmbRow.make("pottery.burnish",
		func(c: RmbClick) -> bool: return Pottery.wants_burnish(c.a, c.item, c.target),
		func(c: RmbClick) -> Dictionary: return Pottery.burnish(c.a, c.pid, int(c.target["id"]), c.a.entities.get_entity(int(c.target["id"])))).sent()


static func rmb_close() -> RmbRow:
	return RmbRow.make("pottery.close",
		func(c: RmbClick) -> bool: return Pottery.wants_close(c.a, c.pid, c.item, c.target),
		func(c: RmbClick) -> Dictionary: return Pottery.close_jar(c.a, c.pid, c.addr, c.target)).sent()
