class_name Oven
extends RefCounted
## The clay bread oven (Block, question 2213, 2026-12-22: a domed clay oven,
## heated by burning wood inside it, then baking on its hot floor, and
## sourdough bread that keeps longer than flatbread). First draft; the open
## choices are questions 2250 to 2259 (docs/questions/q2250-clay-oven-bread.md).
##
## Built on a cold fire pit, like the updraft kiln (Kiln): cob right-clicked
## onto the pit raises, in turn, the thick floor rim, the walls with their
## door and the dome. The pit stays the oven's floor and hearth: wood is
## laid, lit and fed in it as in any fire, so lighting, fuel and ash use the
## fire code. Fresh cob walls are damp: they dry over a day (faster with a
## fire inside), and until then they steam the heat away.
##
## A fire burning inside heats the oven's walls and floor (oven "heat", 0 to
## 1 of `full_c`), as fast as its wood allows (Pottery.heat_level). Once the
## flames are down to embers or out, the walls give the heat back slowly:
## risen dough set on the hot floor bakes while the oven is at least
## `bake_min` hot, and a loaf left in while flames burn chars. Meat and fish
## roast on the floor too, and flour makes flatbread there (Block, question
## 2255). The dome of a complete oven keeps rain off its fire (Block,
## question 2253), and a hot oven's walls warm the air round it while they
## cool after the fire is out (Block, question 2256).
##
## State on the fire entity: e["oven"] = {"cob": laid, "dry": 0..1,
## "heat": 0..1, "loaves": [{"stack", "bake_h", "over_h", "baked",
## "charred"}], "fired_n": bakes it has done}. Numbers in data/fire.json
## "oven".

const STAGE_NAMES := ["the floor rim", "the walls and door", "the dome"]


static func cfg() -> Dictionary:
	return Fires.cfg()["oven"]


static func of(e: Dictionary) -> Dictionary:
	return e.get("oven", {})


static func built(e: Dictionary) -> bool:
	return e.has("oven")


static func cob(e: Dictionary) -> int:
	return int(of(e).get("cob", 0))


## Every course laid: the oven stands.
static func complete(e: Dictionary) -> bool:
	return built(e) and cob(e) >= int(cfg()["cob"])


## How far the walls have risen: 0 none, 1 rim, 2 walls, 3 dome.
static func stage(e: Dictionary) -> int:
	if not built(e):
		return 0
	var n := cob(e)
	var st: Array = cfg()["stages"]
	var s := 0
	for i in st.size():
		if n >= int(st[i]):
			s = i + 1
	return maxi(s, 1) if n > 0 else 0


static func dryness(e: Dictionary) -> float:
	return clampf(float(of(e).get("dry", 0.0)), 0.0, 1.0)


static func is_dry(e: Dictionary) -> bool:
	return dryness(e) >= 0.999


static func heat(e: Dictionary) -> float:
	return clampf(float(of(e).get("heat", 0.0)), 0.0, 1.0)


## The oven floor's temperature (°C) for its heat: the air's warmth (taken as
## the spoilage reference) at 0, `full_c` at 1.
static func temp_c(e: Dictionary) -> float:
	var base := float(Spoilage.cfg()["ref_c"])
	return base + (float(cfg()["full_c"]) - base) * heat(e)


static func loaves(e: Dictionary) -> Array:
	return of(e).get("loaves", [])


static func hot_enough(e: Dictionary) -> bool:
	return heat(e) >= float(cfg()["bake_min"]) - 0.0001


static func _flames(e: Dictionary) -> bool:
	return str(e.get("stage", "out")) in Fires.FLAMING or str(e.get("stage", "out")) == "tinder"


static func _hot_pit(e: Dictionary) -> bool:
	return str(e.get("stage", "out")) in Fires.LIT


## What a stack bakes into in the oven ("" if it doesn't).
static func bakes_into(item_id: String) -> String:
	return str(GameData.item(item_id).get("bakes_into", ""))


## Dough that still has to rise before it can bake (its spoil.ripens_into
## names risen dough that bakes).
static func still_rising(item_id: String) -> bool:
	var into := str(Spoilage.def_of(item_id).get("ripens_into", ""))
	return into != "" and bakes_into(into) != ""


## What a raw food cooks into on an open fire ("" if it doesn't cook).
static func cooks_into(item_id: String) -> String:
	return str(GameData.item(item_id).get("cooks_into", ""))


## Meat or fish that roasts on the oven's floor (Block, question 2255).
static func is_roast_item(item_id: String) -> bool:
	return item_id in (cfg().get("roast_items", []) as Array) and cooks_into(item_id) != ""


## Flour or meal that makes flatbread (its cooks_into ends in "flatbread").
static func is_flatbread_source(item_id: String) -> bool:
	return cooks_into(item_id).ends_with("flatbread")


## What kind of portion an item is on the oven's floor: "loaf" (risen dough
## that bakes), "roast" (Block, question 2255) or "flatbread" (flour patted
## flat), or "" when the oven takes nothing of it.
static func kind_of(item_id: String) -> String:
	if bakes_into(item_id) != "":
		return "loaf"
	if is_flatbread_source(item_id):
		return "flatbread"
	if is_roast_item(item_id):
		return "roast"
	return ""


## What a portion becomes on the oven's hot floor ("" if it doesn't).
static func oven_into(item_id: String) -> String:
	var k := kind_of(item_id)
	if k == "loaf":
		return bakes_into(item_id)
	if k == "flatbread" or k == "roast":
		return cooks_into(item_id)
	return ""


## Game hours a portion of this kind needs on the hot floor.
static func bake_hours_for(kind: String) -> float:
	var c := cfg()
	match kind:
		"roast":
			return float(c["roast_hours"])
		"flatbread":
			return float(c["flatbread_hours"])
	return float(c["bake_hours"])


## The noun for a portion of this kind ("loaf" when unknown).
static func kind_noun(kind: String) -> String:
	match kind:
		"roast":
			return "roast"
		"flatbread":
			return "flatbread"
	return "loaf"


## Degrees C this oven's hot walls add to the air at `pos` (Block, question
## 2256): warmth_c at full heat, full within warmth_full_m and falling to 0
## at warmth_radius_m across the ground, scaled by the oven's heat, so a
## cooling oven warms a room or anyone beside it after its fire is out.
static func warmth_at(e: Dictionary, pos: Vector3) -> float:
	if not complete(e):
		return 0.0
	var h := heat(e)
	if h <= 0.0:
		return 0.0
	var p: Vector3 = e["pos"]
	var d := Vector2(pos.x - p.x, pos.z - p.z).length()
	if absf(pos.y - p.y) > 3.0:
		return 0.0
	var c := cfg()
	var full := float(c["warmth_full_m"])
	var r := float(c["warmth_radius_m"])
	if d >= r:
		return 0.0
	var fall := 1.0 if d <= full else 1.0 - (d - full) / (r - full)
	return float(c["warmth_c"]) * h * fall


## Whether a right-click of this item on this fire is oven work.
static func wants(item_id: String, e: Dictionary) -> bool:
	if e.get("type", "") != "fire":
		return false
	if item_id == str(cfg()["cob_item"]):
		return not complete(e) and not Kiln.built(e)
	if not complete(e):
		return false
	return oven_into(item_id) != "" or still_rising(item_id)


## Why the first course of cob can't go down here, or "": the oven needs the
## pit bare and cold, open ground round it and headroom above.
static func refusal(a: GameAuthority, id: int, e: Dictionary) -> String:
	if _hot_pit(e):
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
	if a.world != null:
		for mx in range(floori((p.x - r) / 0.5), floori((p.x + r - 0.001) / 0.5) + 1):
			for mz in range(floori((p.z - r) / 0.5), floori((p.z + r - 0.001) / 0.5) + 1):
				for my in range(y0, y1 + 1):
					if VoxelDefs.solid(a.world.get_micro(mx, my, mz)):
						return "An oven needs open ground round the pit and %s of headroom." % Units.length(float(c["clear_h"]))
	if not PlacedThings.is_free(a, p, r + 0.3, id):
		return "Something stands too close to the pit for an oven to go round it."
	return ""


static func use(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	if not a._in_reach(pid, a._closest_on(pid, EntityManager.aabb_of(e))):
		return a._fail(pid, "Too far away.")
	var item: String = st["item"]
	if item == str(cfg()["cob_item"]):
		return _lay_cob(a, pid, id, e, addr)
	return _set_in(a, pid, id, e, addr)


static func _lay_cob(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var why := refusal(a, id, e)
	if why != "":
		return a._fail(pid, why)
	var c := cfg()
	var before := stage(e)
	var slow := PoorBatch.hold_up(a, pid, Inventory.get_slot(a.inventory(pid), addr))
	if not slow.is_empty():
		return slow
	Inventory.remove(a.inventory(pid), addr, 1)
	if not built(e):
		e["oven"] = {"cob": 0, "dry": 0.0, "heat": 0.0, "loaves": [], "fired_n": 0}
	var o := of(e)
	o["cob"] = int(o["cob"]) + 1
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	var n := int(o["cob"])
	var need := int(c["cob"])
	var text := ""
	if n == 1:
		text = "You press the first cob round the fire pit: a clay oven goes up over it, the pit its floor. It takes %d cob in all." % need
	elif n >= need:
		text = "You close the dome over the oven (%d of %d cob). Let the walls dry for about %s (a fire inside dries them faster), then fire it hot, let the flames die and bake on its floor." % [
			n, need, Fires.game_time(float(c["dry_hours"]))]
		Journal.note(a, pid, "clay_oven")
	elif stage(e) > before:
		text = "You finish %s (%d of %d cob)." % [STAGE_NAMES[stage(e) - 1], n, need]
	else:
		text = "You press another cob into %s (%d of %d)." % [STAGE_NAMES[mini(stage(e), STAGE_NAMES.size() - 1)], n, need]
	a.feedback.emit(pid, text)
	return {"ok": true, "action": "lay_oven_cob", "id": id, "cob": n}


## A portion set on the oven's hot floor: risen dough to bake, meat or fish
## to roast, or flour to make flatbread (Block, question 2255).
static func _set_in(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var c := cfg()
	var st: Dictionary = Inventory.get_slot(a.inventory(pid), addr)
	var item: String = st["item"]
	if still_rising(item):
		return a._fail(pid, "Let the dough rise first: it needs a few hours somewhere warm.")
	var no_bowl := Bowls.dough_refusal(a, pid, item)
	if no_bowl != "":
		return a._fail(pid, no_bowl)
	if _flames(e):
		return a._fail(pid, "The fire is still burning in the oven: let the flames die down before you set food on its floor, or it burns.")
	var list := loaves(e)
	if list.size() >= int(c["loaves_max"]):
		return a._fail(pid, "The oven's floor is full (%d portions)." % int(c["loaves_max"]))
	var kind := kind_of(item)
	var piece := Inventory.remove(a.inventory(pid), addr, 1)
	list.append({"stack": piece, "bake_h": 0.0, "baked": false, "kind": kind})
	of(e)["loaves"] = list
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	var done_in := "It is done in about %s." % Fires.game_time(bake_hours_for(kind))
	if not is_dry(e):
		done_in = "But the oven's walls are still damp: they won't hold baking heat until they dry."
	elif not hot_enough(e):
		done_in = "But the oven is only about %s: it bakes from about %s. Fire it hot first, then let the flames die." % [
			Units.temp(temp_c(e), 0), Units.temp(_bake_c(), 0)]
	var verb := "set the %s on"
	if kind == "flatbread":
		verb = "pat the %s flat on"
	elif kind == "roast":
		verb = "lay the %s on"
	a.feedback.emit(pid, "You %s the oven's floor (%d of %d). %s" % [
		verb % ItemDefs.item_name(item).to_lower(), list.size(), int(c["loaves_max"]), done_in])
	return {"ok": true, "action": "set_oven", "id": id, "position": e["pos"]}


static func _bake_c() -> float:
	var base := float(Spoilage.cfg()["ref_c"])
	return base + (float(cfg()["full_c"]) - base) * float(cfg()["bake_min"])


## How fast the oven's fire eats its fuel: 1 for a plain fire (an oven's
## small door draws less air than an open pit).
static func burn_mult(e: Dictionary) -> float:
	return float(cfg()["burn_mult"]) if complete(e) else 1.0


## How much faster a finished oven's damp cob dries now: summer heat
## (SummerHeat.dry_mult; Block, question 3533). 1 once it is dry.
static func dry_heat(a: GameAuthority, e: Dictionary) -> float:
	if a.clock == null or not built(e) or not complete(e) or is_dry(e):
		return 1.0
	var pos: Vector3 = e["pos"]
	return SummerHeat.dry_mult(a.clock.hours, SummerHeat.place(a.world, pos), Weather.exposed(a.world, pos + Vector3(0, 1.0, 0)))


## Step one fire's oven by dt game hours. Returns event texts. dry_speed:
## summer heat's drying speed for its damp walls (`dry_heat`).
static func step(e: Dictionary, dt: float, dry_speed := 1.0) -> Array:
	var out := []
	if not built(e) or dt <= 0.0:
		return out
	var c := cfg()
	var o := of(e)
	var flames := _flames(e)
	var burning := str(e.get("stage", "out")) in Fires.BURNING
	if complete(e) and not is_dry(e):
		var was_dry := dryness(e)
		o["dry"] = minf(1.0, was_dry + dt * dry_speed / float(c["dry_hours"]) * (float(c["fire_dry_mult"]) if burning else 1.0))
		if is_dry(e):
			out.append("The clay oven's walls have dried: fire it hot, then bake on its floor.")
	var h := heat(e)
	if flames and complete(e) and is_dry(e):
		var cap := clampf(Pottery.heat_level(e), 0.0, 1.0)
		if h < cap:
			h = minf(cap, h + dt * cap / float(c["heat_hours"]))
	elif str(e.get("stage", "out")) == "embers":
		h = maxf(0.0, h - dt * float(c["embers_cool_mult"]) / float(c["cool_hours"]))
	else:
		h = maxf(0.0, h - dt / float(c["cool_hours"]))
	var was_hot := hot_enough(e)
	o["heat"] = h
	if h > 0.3:
		o["sooted"] = true   # the door's soot streaks (OvenModels)
	var list := loaves(e)
	var baked_name := ""
	var charred_name := ""
	for l: Dictionary in list:
		if bool(l.get("charred", false)):
			continue
		if flames:
			l["over_h"] = float(l.get("over_h", 0.0)) + dt
			if float(l["over_h"]) * 60.0 >= float(Fires.cfg()["char_food_minutes"]):
				_char(l)
				if charred_name == "":
					charred_name = ItemDefs.item_name(str((l["stack"] as Dictionary)["item"])).to_lower()
			continue
		if bool(l.get("baked", false)) or not hot_enough(e):
			continue
		var item0 := str((l["stack"] as Dictionary)["item"])
		var kind0 := str(l.get("kind", kind_of(item0)))
		l["bake_h"] = float(l["bake_h"]) + dt
		if float(l["bake_h"]) >= bake_hours_for(kind0):
			_bake(l)
			if baked_name == "":
				baked_name = ItemDefs.item_name(str((l["stack"] as Dictionary)["item"])).to_lower()
	if baked_name != "":
		o["fired_n"] = int(o.get("fired_n", 0)) + 1
		out.append("The %s in the clay oven is done: take it out (E)." % baked_name)
	if charred_name != "":
		out.append("The %s in the clay oven has burned in the flames." % charred_name)
	if was_hot and not hot_enough(e) and not flames:
		for l: Dictionary in list:
			if not bool(l.get("baked", false)) and float(l["bake_h"]) > 0.0:
				out.append("The clay oven has cooled below baking heat with the bread only part baked: fire it again.")
				break
	return out


## A portion done: its stack becomes what it bakes, roasts or flats into,
## keeping its quality. Freshness carries over like cooking on a fire
## (Spoilage.on_cooked): roasting does not save spoiled food.
static func _bake(l: Dictionary) -> void:
	var st: Dictionary = l["stack"]
	var from := str(st["item"])
	if not l.has("kind"):
		l["kind"] = kind_of(from)
	var into := oven_into(from)
	if into != "":
		var q := float(st.get("q", -1.0))
		var spoil := float(st.get("spoil", 0.0))
		var made := Quality.make_stack(into, int(st.get("count", 1)))
		if q >= 0.0 and float(made.get("q", -1.0)) >= 0.0:
			made["q"] = q
		if spoil >= 1.0:
			made["spoil"] = spoil
		Salting.carry(st, made)   # salted stays salted when roasted (question 4022)
		SeaBlooms.carry(st, made)
		l["stack"] = made
	l["baked"] = true
	l["fired"] = "baked"   # Fires._fired_count: the view redraws it


## A loaf burned by flames in the oven: baked, but black and worth less
## (the fire's charring numbers, question 1292).
static func _char(l: Dictionary) -> void:
	if not bool(l.get("baked", false)):
		_bake(l)
	var st: Dictionary = l["stack"]
	st["q"] = maxf(1.0, float(st.get("q", 100.0)) * float(Fires.cfg()["char_food_q_mult"]))
	l["charred"] = true
	l["fired"] = "charred"
	l.erase("over_h")


## E on an oven with bread in it: take the last loaf out (baked or not).
## {} when there is none (so E falls through to the fire).
static func take_out(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var list := loaves(e)
	if list.is_empty():
		return {}
	var l: Dictionary = list[list.size() - 1]
	var st: Dictionary = (l["stack"] as Dictionary).duplicate(true)
	if a.give_stack(pid, st.duplicate(true)) == 0:
		return a._fail(pid, a._room_for(pid, st["item"]))
	list.remove_at(list.size() - 1)
	a.entities.changed(id)
	a.inventory_changed.emit(pid)
	var nm := ItemDefs.item_name(str(st["item"])).to_lower()
	var text := ""
	if bool(l.get("charred", false)):
		text = "You pull out the %s burned black on the outside: it was in the oven while the fire burned." % nm
	elif bool(l.get("baked", false)):
		match str(l.get("kind", "loaf")):
			"roast":
				text = "You lift out the %s: browned all over and roasted through." % nm
			"flatbread":
				text = "You lift out the %s: puffed and firm, brown in spots." % nm
			_:
				text = "You lift out the %s: brown, crusted, and it sounds hollow when tapped." % nm
		Journal.made(a, pid, str(st["item"]))
	elif float(l["bake_h"]) > 0.0:
		text = "You take the %s out half-baked: back in a hot oven it needs its full time again." % nm
	else:
		text = "You take the %s back out, unbaked." % nm
	a.feedback.emit(pid, text)
	return {"ok": true, "action": "take_oven", "baked": bool(l.get("baked", false)), "item": st["item"]}


## Hold E on a cold, empty oven with nothing laid in it: knock it down.
## Cob not yet dried comes back; dried and fired walls crumble.
static func take_down(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if not built(e):
		return {}
	if _hot_pit(e) or heat(e) > float(cfg()["bake_min"]) * 0.5:
		return a._fail(pid, "Not while the oven is hot.")
	if not loaves(e).is_empty():
		return a._fail(pid, "Take what's in the oven out first (E).")
	if not ((e["lay"] as Array).is_empty() and (e["tinder"] as Dictionary).is_empty()):
		return a._fail(pid, "Take the wood out of the oven first (E).")
	var n := cob(e)
	var back := 0
	if dryness(e) < 0.05 and int(of(e).get("fired_n", 0)) == 0:
		back = n
		var st := Quality.make_stack(str(cfg()["cob_item"]), n)
		var given := a.give_stack(pid, st)
		if given < n:
			a._spawn_item(Quality.make_stack(str(cfg()["cob_item"]), n - given), (e["pos"] as Vector3) + Vector3(0.0, 0.05, 0.75))
	e.erase("oven")
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	if back > 0:
		a.feedback.emit(pid, "You pull the wet cob back off the pit (%d cob)." % back)
	else:
		a.feedback.emit(pid, "You knock the clay oven down: its dried walls crumble to nothing you can use.")
	return {"ok": true, "action": "take_down_oven", "id": id, "cob": back}


## The box the crosshair, reach and the mover use: the oven as far as it has risen.
static func aabb(e: Dictionary) -> AABB:
	var p: Vector3 = e["pos"]
	var r := float(OvenModels.R)
	var h: float = [0.3, OvenModels.RIM_H, OvenModels.WALL_H, OvenModels.TOP_H][stage(e)]
	return AABB(p - Vector3(r, 0, r), Vector3(2.0 * r, h, 2.0 * r))


## A line for the fire's inspect text.
static func describe(e: Dictionary) -> String:
	if not built(e):
		return ""
	var c := cfg()
	if not complete(e):
		return "A clay oven going up over the pit: %d of %d cob laid." % [cob(e), int(c["cob"])]
	if not is_dry(e):
		return "A clay oven, its cob walls still damp (%d%% dry): they won't hold baking heat until they dry." % roundi(100.0 * dryness(e))
	var parts := PackedStringArray()
	var hl := "A clay oven, about %s inside" % Units.temp(temp_c(e), 0)
	if hot_enough(e):
		hl += ": hot enough to bake"
	elif heat(e) > 0.05:
		hl += ": too cool to bake (from about %s)" % Units.temp(_bake_c(), 0)
	parts.append(hl + ".")
	var list := loaves(e)
	if not list.is_empty():
		var done := 0
		var burnt := 0
		for l: Dictionary in list:
			if bool(l.get("charred", false)):
				burnt += 1
			elif bool(l.get("baked", false)):
				done += 1
		var bread := "%d portion%s on its floor" % [list.size(), "" if list.size() == 1 else "s"]
		if done + burnt == list.size():
			bread += " (done)" if burnt == 0 else " (%d burned)" % burnt
		elif hot_enough(e) and not _flames(e):
			bread += " (cooking)"
		parts.append(bread[0].to_upper() + bread.substr(1) + ".")
	if _flames(e) and not list.is_empty():
		parts.append("The flames are burning what's in it!")
	return " ".join(parts)


# --- right click (RmbTable) ----------------------------------------------


static func rmb_use() -> RmbRow:
	# Clay oven: cob, then risen dough on its floor (question 2213).
	return RmbRow.make("oven.use",
		func(c: RmbClick) -> bool: return Oven.wants(c.item, c.e),
		func(c: RmbClick) -> Dictionary: return Oven.use(c.a, c.pid, c.id, c.e, c.addr)).at("fire")
