class_name Kiln
extends RefCounted
## The updraft kiln (asked for by Block, 2026-12-22; ROADMAP M8 "Updraft
## kiln", question 331). Built brick by brick on a cold fire pit (question
## 2030): fired fireclay bricks right-clicked onto the pit raise, in turn,
## the firebox walls with their stoke hole, the pierced floor, the chamber
## walls with a loading hole, and the dome with its flue; then lumps of
## fireclay daubed into the joints seal it. The fire pit stays the firebox:
## wood is laid, lit and fed in it as in any fire. Pots and limestone are
## set in the chamber above, where the heat rises through the floor, so pots
## fire hotter and crack far less than in a pit, and limestone burns into
## quicklime once the fire is hot enough (good dry wood or charcoal).
##
## State on the fire entity: e["kiln"] = {"bricks": laid, "seal": lumps
## daubed in, "chamber": [pieces], "fired_n": firings it has had}. A piece is
## a pit firing piece (Pottery: "stack", "heat_h", "cool_h", "level_h",
## "dry_at", "fired") or, for limestone, the same with "lime": true and
## "fired" "lime" once burned. Numbers in data/fire.json "kiln".

const STAGE_NAMES := ["the firebox walls", "the pierced floor", "the chamber walls", "the dome and flue"]


static func cfg() -> Dictionary:
	return Fires.cfg()["kiln"]


static func of(e: Dictionary) -> Dictionary:
	return e.get("kiln", {})


static func built(e: Dictionary) -> bool:
	return e.has("kiln")


static func bricks(e: Dictionary) -> int:
	return int(of(e).get("bricks", 0))


static func walls_done(e: Dictionary) -> bool:
	return built(e) and bricks(e) >= int(cfg()["bricks"])


## Bricks laid and joints sealed: ready to fire.
static func complete(e: Dictionary) -> bool:
	return walls_done(e) and int(of(e).get("seal", 0)) >= int(cfg()["seal"])


## How far the walls have risen: 0 none, 1 firebox, 2 floor, 3 chamber, 4 dome.
static func stage(e: Dictionary) -> int:
	var n := bricks(e)
	var st: Array = cfg()["stages"]
	var s := 0
	for i in st.size():
		if n >= int(st[i]):
			s = i + 1
	return s


static func chamber(e: Dictionary) -> Array:
	return of(e).get("chamber", [])


static func is_lime(item_id: String) -> bool:
	return item_id == str(cfg()["lime_item"]) or bool(GameData.item(item_id).get("burns_to_lime", false))   # (chalk rubble burns to lime as limestone does)


static func _hot(e: Dictionary) -> bool:
	return str(e.get("stage", "out")) in Fires.BURNING or str(e.get("stage", "out")) == "embers"


## Game hours of hot fire a piece in the chamber needs.
static func piece_hours(p: Dictionary) -> float:
	if p.has("bakes"):
		return CoalFuel.coke_hours()
	return float(cfg()["lime_hours"]) if bool(p.get("lime", false)) else float(cfg()["fire_hours"])


## Whether a right-click of this item on this fire is kiln work.
static func wants(item_id: String, e: Dictionary) -> bool:
	if e.get("type", "") != "fire":
		return false
	var c := cfg()
	if item_id == str(c["brick_item"]):
		return not walls_done(e)
	if not built(e):
		return false
	if item_id == str(c["seal_item"]):
		return walls_done(e) and not complete(e)
	if CoalFuel.bakes_to(item_id) != "":
		return complete(e) and not _hot(e)   # coal set in the cold chamber bakes to coke; on a lit kiln it feeds the fire
	return complete(e) and (Pottery.fires(item_id) or is_lime(item_id))


## Why the first brick can't go down here, or "": the kiln needs the pit
## bare and cold, open ground round it and headroom above.
static func refusal(a: GameAuthority, id: int, e: Dictionary) -> String:
	if _hot(e):
		return "Let the fire die and the pit cool before you build round it."
	if built(e):
		return ""
	var there := FireStations.build_refusal(e)
	if there != "":
		return there
	var c := cfg()
	var p: Vector3 = e["pos"]
	var r := float(c["clear_m"])
	var y0 := floori((p.y + 0.01) / 0.5)
	var y1 := floori((p.y + float(c["clear_h"]) - 0.01) / 0.5)
	for mx in range(floori((p.x - r) / 0.5), floori((p.x + r - 0.001) / 0.5) + 1):
		for mz in range(floori((p.z - r) / 0.5), floori((p.z + r - 0.001) / 0.5) + 1):
			for my in range(y0, y1 + 1):
				if VoxelDefs.solid(a.world.get_micro(mx, my, mz)):
					return "A kiln needs open ground round the pit and %s of headroom." % Units.length(float(c["clear_h"]))
	if not PlacedThings.is_free(a, p, r + 0.3, id):
		return "Something stands too close to the pit for a kiln to go round it."
	return ""


static func use(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	if not a._in_reach(pid, a._closest_on(pid, EntityManager.aabb_of(e))):
		return a._fail(pid, "Too far away.")
	var item: String = st["item"]
	var c := cfg()
	if item == str(c["brick_item"]):
		return _lay_brick(a, pid, id, e, addr)
	if item == str(c["seal_item"]):
		if _hot(e):
			return a._fail(pid, "Let the kiln cool before you daub its joints.")
		Inventory.remove(inv, addr, 1)
		var k := of(e)
		k["seal"] = int(k.get("seal", 0)) + 1
		a.inventory_changed.emit(pid)
		a.entities.changed(id)
		if complete(e):
			a.feedback.emit(pid, "You daub the last joints shut with fireclay: the kiln is ready. Set pots or limestone in the chamber through the loading hole, then lay and light a fire in the firebox below and keep it fed.")
			Journal.note(a, pid, "kiln")
		else:
			a.feedback.emit(pid, "You daub fireclay into the joints between the bricks (%d of %d lumps)." % [int(k["seal"]), int(c["seal"])])
		return {"ok": true, "action": "seal_kiln", "id": id}
	return _set_in(a, pid, id, e, addr)


static func _lay_brick(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var why := refusal(a, id, e)
	if why != "":
		return a._fail(pid, why)
	var c := cfg()
	var before := stage(e)
	Inventory.remove(a.inventory(pid), addr, 1)
	if not built(e):
		e["kiln"] = {"bricks": 0, "seal": 0, "chamber": [], "fired_n": 0}
	var k := of(e)
	k["bricks"] = int(k["bricks"]) + 1
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	var n := int(k["bricks"])
	var need := int(c["bricks"])
	var text := ""
	if n == 1:
		text = "You set the first brick beside the fire pit: an updraft kiln goes up round it, the pit its firebox. It takes %d bricks, then %d lumps of fireclay to seal the joints." % [need, int(c["seal"])]
	elif stage(e) > before:
		text = "You finish %s (%d of %d bricks)." % [STAGE_NAMES[stage(e) - 1], n, need]
		if n >= need:
			text += "  Now daub %d lumps of fireclay into the joints to seal it." % int(c["seal"])
	else:
		text = "You lay another brick on %s (%d of %d)." % [STAGE_NAMES[mini(stage(e), STAGE_NAMES.size() - 1)], n, need]
	a.feedback.emit(pid, text)
	return {"ok": true, "action": "lay_kiln_brick", "id": id, "bricks": n}


## Greenware or limestone set in the chamber.
static func _set_in(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	if _hot(e):
		return a._fail(pid, "The kiln is hot: load the chamber before you light the fire, or wait for it to cool.")
	var list := chamber(e)
	if list.size() >= int(cfg()["chamber_max"]):
		return a._fail(pid, "The chamber is full (%d pieces)." % int(cfg()["chamber_max"]))
	for p in list:
		if float(p.get("heat_h", 0.0)) > 0.0:
			return a._fail(pid, "Take out what was fired last time before you load the chamber again.")
	var piece := Inventory.remove(a.inventory(pid), addr, 1)
	var lime := is_lime(str(piece["item"]))
	var bakes := CoalFuel.bakes_to(str(piece["item"]))
	var entry := {"stack": piece, "heat_h": 0.0, "cool_h": 0.0, "fired": ""}
	if bakes != "":
		entry["bakes"] = bakes   # coal to coke (question 100603)
		lime = true   # told and stacked like the limestone below, without the pots' damp warning
	elif lime:
		entry["lime"] = true
	elif Classes.mult(a, pid, "firing_crack") != 1.0:
		entry["crack_mult"] = Classes.mult(a, pid, "firing_crack")   # set in by a potter (Classes)
	list.append(entry)
	of(e)["chamber"] = list
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	var warn := ""
	if not lime and Pottery.dryness(piece) < 0.999:
		warn = "  It is still %d%% damp: damp clay bursts in the fire, so let it dry first." % roundi(100.0 * (1.0 - Pottery.dryness(piece)))
	if bakes != "":
		a.feedback.emit(pid, "You stack the %s in the chamber (%d of %d). Baked about %s in a hot fire it turns to %s." % [
			ItemDefs.item_name(piece["item"]).to_lower(), list.size(), int(cfg()["chamber_max"]), Fires.game_time(CoalFuel.coke_hours()), ItemDefs.item_name(bakes).to_lower()])
	elif lime:
		a.feedback.emit(pid, "You stack the limestone in the chamber (%d of %d). It burns to quicklime in about %s of a hot fire: good dry wood or charcoal." % [
			list.size(), int(cfg()["chamber_max"]), Fires.game_time(float(cfg()["lime_hours"]))])
	else:
		a.feedback.emit(pid, "You set the %s in the chamber (%d of %d). Fire the kiln about %s, then let it cool slowly.%s" % [
			ItemDefs.item_name(piece["item"]).to_lower(), list.size(), int(cfg()["chamber_max"]), Fires.game_time(float(cfg()["fire_hours"])), warn])
	return {"ok": true, "action": "set_kiln", "id": id, "position": e["pos"]}


## The firing heat level in the chamber: the fire's own (Pottery.heat_level),
## raised by the kiln's walls and draught.
static func level(e: Dictionary) -> float:
	var mx := float(Pottery.cfg().get("heat", {}).get("max_level", 1.6))
	return minf(Pottery.heat_level(e) + float(cfg()["level_add"]), mx + float(cfg()["level_add"]))


## How fast the kiln's fire eats its fuel (its draught draws hard): 1 for a plain fire.
static func burn_mult(e: Dictionary) -> float:
	return float(cfg()["burn_mult"]) if complete(e) else 1.0


## The chance a pot cracks in the kiln.
static func crack_chance(p: Dictionary) -> float:
	return clampf(Pottery.crack_chance(p) * float(cfg()["crack_mult"]), 0.0, 1.0)


## Step one fire's kiln by dt game hours. Returns event texts.
static func step(e: Dictionary, dt: float) -> Array:
	var out := []
	if not complete(e):
		return out
	var list := chamber(e)
	if list.is_empty():
		return out
	var c := cfg()
	var heat := 0.0
	if e["stage"] in ["kindling", "fuel"]:
		heat = 1.0
	elif e["stage"] == "embers":
		heat = float(c["embers_mult"])
	var lv := level(e)
	var told := false
	var told_lime := false
	var lime_ok := lv >= float(c["lime_level"]) - 0.0001
	for i in list.size():
		var p: Dictionary = list[i]
		if heat <= 0.0:
			if float(p["heat_h"]) > 0.0:
				p["cool_h"] = float(p["cool_h"]) + dt
			continue
		p["cool_h"] = 0.0
		if str(p.get("fired", "")) != "":
			continue
		if p.has("bakes"):
			if lv < CoalFuel.coke_level() - 0.0001:
				continue   # too cool to drive the smoke out of the coal
			p["heat_h"] = float(p["heat_h"]) + heat * dt
			if float(p["heat_h"]) >= CoalFuel.coke_hours():
				p["fired"] = "baked"
				if not told_lime:
					out.append("The coal in the kiln has baked through to coke: let the fire die and the kiln cool before you take it out.")
					told_lime = true
			continue
		if bool(p.get("lime", false)):
			if not lime_ok:
				continue   # too cool: limestone needs a red heat throughout
			p["heat_h"] = float(p["heat_h"]) + heat * dt
			if float(p["heat_h"]) >= float(c["lime_hours"]):
				p["fired"] = "lime"
				if not told_lime:
					out.append("The limestone in the kiln has burned through to quicklime: let the fire die and the kiln cool before you take it out.")
					told_lime = true
			continue
		if not p.has("dry_at"):
			p["dry_at"] = Pottery.dryness(p["stack"])
		p["heat_h"] = float(p["heat_h"]) + heat * dt
		p["level_h"] = float(p.get("level_h", 0.0)) + lv * heat * dt
		if float(p["heat_h"]) < float(c["fire_hours"]):
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = int(e.get("id", 0)) * 7919 + i * 131 + int(float(p["heat_h"]) * 1000.0) + 17
		p["fired"] = "cracked" if rng.randf() < crack_chance(p) else "fired"
		if not told:
			out.append("The pots in the kiln have had their firing: let the fire die and the kiln cool slowly before you take them out.")
			told = true
	if (told or told_lime):
		of(e)["fired_n"] = int(of(e).get("fired_n", 0)) + 1
	return out


static func _cool(p: Dictionary) -> bool:
	return float(p["heat_h"]) <= 0.0 or float(p["cool_h"]) >= float(cfg()["cool_hours"])


## E on a kiln with something in its chamber: take the last piece out once
## cool. {} when the chamber is empty (so E falls through to the fire).
static func take_out(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var list := chamber(e)
	if list.is_empty():
		return {}
	var p: Dictionary = list[list.size() - 1]
	if _hot(e) and float(p["heat_h"]) > 0.0:
		return a._fail(pid, "The kiln is still firing: let the fire die and the kiln cool first.")
	if not _cool(p):
		return a._fail(pid, "The kiln is still hot: let it cool slowly (about %s more), or what's in it will crack in the cold air." % Fires.game_time(float(cfg()["cool_hours"]) - float(p["cool_h"])))
	var st: Dictionary = p["stack"]
	var fired := str(p.get("fired", ""))
	var got: Array = []
	if fired == "lime":
		got = [Quality.make_stack(str(cfg()["lime_makes"]), int(cfg()["lime_per_rubble"]))]
	elif fired == "baked":
		got = [Quality.make_stack(str(p["bakes"]), CoalFuel.coke_per_coal())]
	elif fired == "fired" or fired == "cracked":
		got = Pottery.fired_stacks(st, fired == "cracked", Pottery.piece_level(p))
	else:
		got = [st.duplicate(true)]
	for g in got:
		if not Pottery.hand_over(a, pid, g):
			return a._fail(pid, a._room_for(pid, g["item"]))
	list.remove_at(list.size() - 1)
	a.entities.changed(id)
	a.inventory_changed.emit(pid)
	var nm := ItemDefs.item_name(st["item"]).to_lower()
	var text := ""
	match fired:
		"baked":
			text = "You lift out the %s: light, grey and full of pores, the smoke and sulphur baked out of the coal." % ItemDefs.item_name(got[0]["item"]).to_lower()
			Journal.made(a, pid, str(got[0]["item"]))
		"lime":
			text = "You lift out a lump of quicklime: white, light and crumbly. Keep it dry; stirred into water it bubbles hot into lime putty."
			Journal.made(a, pid, str(cfg()["lime_makes"]))
		"fired":
			text = "You lift the %s out of the kiln: it rings when tapped." % ItemDefs.item_name(got[0]["item"]).to_lower()
			if bool(got[0].get("fire_hard", false)):
				text = "You lift the %s out of the kiln: it rings clear, fired hard." % ItemDefs.item_name(got[0]["item"]).to_lower()
			elif bool(got[0].get("fire_soft", false)):
				text = "You lift the %s out of the kiln, but it only thuds when tapped: the fire was too cool. Use drier wood or charcoal." % ItemDefs.item_name(got[0]["item"]).to_lower()
			Journal.made(a, pid, str(got[0]["item"]))
		"cracked":
			text = "The %s cracked in the kiln: you pick out %d potsherds." % [nm, int(got[0]["count"])] if not got.is_empty() \
				else "The %s cracked in the kiln and falls to crumbs in your hand." % nm
		_:
			if float(p["heat_h"]) <= 0.0:
				text = "You take the %s back out, unfired." % nm
			elif p.has("bakes"):
				text = "You take the %s out only part baked: it needs a hotter, longer fire." % nm
			elif bool(p.get("lime", false)):
				text = "You take the limestone out only part burned: it needs a hotter, longer fire (good dry wood or charcoal)."
			else:
				text = "You take the %s out half-fired: set it back in and fire the kiln longer." % nm
	a.feedback.emit(pid, text)
	return {"ok": true, "action": "take_kiln", "fired": fired, "items": got}


## Hold E on a cold kiln with an empty chamber and nothing laid in the
## firebox: take it down. The bricks come back; the sealing clay is lost.
static func take_down(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if not built(e):
		return {}
	if _hot(e):
		return a._fail(pid, "Not while the kiln is hot.")
	if not chamber(e).is_empty():
		return a._fail(pid, "Take everything out of the chamber first (E).")
	if not ((e["lay"] as Array).is_empty() and (e["tinder"] as Dictionary).is_empty()):
		return a._fail(pid, "Take the wood out of the firebox first (E).")
	var n := bricks(e)
	var st := Quality.make_stack(str(cfg()["brick_item"]), n)
	var given := a.give_stack(pid, st)
	if given < n:
		var rest := Quality.make_stack(str(cfg()["brick_item"]), n - given)
		a._spawn_item(rest, (e["pos"] as Vector3) + Vector3(0.0, 0.05, 0.75))
	e.erase("kiln")
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You take the kiln down brick by brick (%d bricks; the sealing clay crumbles away)." % n)
	return {"ok": true, "action": "take_down_kiln", "id": id}


## The box the crosshair, reach and the mover use: the kiln as far as it has risen.
static func aabb(e: Dictionary) -> AABB:
	var p: Vector3 = e["pos"]
	var r := 0.6
	var h: float = [0.3, 0.5, 0.58, 1.2, 1.5][stage(e)]
	return AABB(p - Vector3(r, 0, r), Vector3(2.0 * r, h, 2.0 * r))


## A line for the fire's inspect text.
static func describe(e: Dictionary) -> String:
	if not built(e):
		return ""
	var c := cfg()
	if not walls_done(e):
		return "An updraft kiln going up round the pit: %d of %d bricks laid." % [bricks(e), int(c["bricks"])]
	if not complete(e):
		return "An updraft kiln, its bricks laid: daub %d more lump%s of fireclay into the joints to seal it." % [
			int(c["seal"]) - int(of(e).get("seal", 0)), "" if int(c["seal"]) - int(of(e).get("seal", 0)) == 1 else "s"]
	var list := chamber(e)
	if list.is_empty():
		return "An updraft kiln: its chamber is empty (room for %d pots or lumps of limestone)." % int(c["chamber_max"])
	var pots := 0
	var lime := 0
	var coal := 0
	var done := 0
	var hottest := 0.0
	for p in list:
		if p.has("bakes"):
			coal += 1
		elif bool(p.get("lime", false)):
			lime += 1
		else:
			pots += 1
		if str(p.get("fired", "")) != "":
			done += 1
		hottest = maxf(hottest, float(p["heat_h"]))
	var what := PackedStringArray()
	if pots > 0:
		what.append("%d pot%s" % [pots, "" if pots == 1 else "s"])
	if lime > 0:
		what.append("%d limestone" % lime)
	if coal > 0:
		what.append("%d coal" % coal)
	var state := "not yet fired"
	if done == list.size():
		state = "fired"
	elif hottest > 0.0:
		state = "firing" if _hot(e) else "part fired"
	if hottest > 0.0 and not _hot(e):
		state += ", cool" if _cool(list[0]) else ", cooling"
	if _hot(e) and e["stage"] in ["kindling", "fuel"]:
		if lime > 0 and level(e) < float(c["lime_level"]) - 0.0001:
			state += "; too cool to burn lime: use good dry wood or charcoal"
		elif pots > 0 and Pottery.firing_kind(level(e)) == "hard":
			state += "; the chamber is glowing hot"
	return "An updraft kiln with %s in the chamber (%s)." % [" and ".join(what), state]


# --- right click (RmbTable) ----------------------------------------------


static func rmb_use() -> RmbRow:
	# Updraft kiln: bricks, sealing clay, pots and limestone (2026-12-22).
	return RmbRow.make("kiln.use",
		func(c: RmbClick) -> bool: return Kiln.wants(c.item, c.e),
		func(c: RmbClick) -> Dictionary: return Kiln.use(c.a, c.pid, c.id, c.e, c.addr)).at("fire")
