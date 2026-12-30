class_name SoakingJars
extends RefCounted
## The lidded soaking jar (Block, 2026-12-23, question 3534 (b): the first
## soaking vessel is a lidded clay jar, the kind pickling uses). A big
## wide-mouthed jar, coiled and fired like the storage jar, set down as a
## vessel (HotStones.set_down) and closed with the same clay pot lid
## (Pottery.close_jar). Static helpers called from PlaceUses (right-clicks),
## Interactions and TakeUp (E), HotStones.step_all (game time) and the hints.
##
## Oak-bark tanning: oak bark (peeled from oaks, Gathering.strip) stirred into
## the jar's water (bark_per_l a litre, at least one) turns it to tan liquor,
## which steeps for steep_h game hours ("steep_h" on the jar's stack) before
## it tans. A hide right-clicked into it soaks (l_per_hide of liquor each):
## a dehaired hide becomes leather, a scraped pelt tanned fur, in the numbers
## its brain_tan_* recipe makes, with no brains and no smoking. Hides tan only
## while the lid is on and the liquor has steeped; after tan_h game hours E
## lifts one out tanned (quality times q_mult, "oak_tanned" on the stack),
## taking l_taken litres with it. Lifted out sooner, a hide keeps its hours
## ("tan_h") and can go back in.
## State on the vessel entity: v["tanning"] = [{"stack", "h"}].
##
## Lime: the jar is a vessel, so limewater dehairing (Liming) works in it as
## in a tub. Brining stays in the storage jar (BrineJars).
## While the lid is on nothing goes in or comes out: E lifts the lid off first.
## Numbers in data/survival.json "soaking_jars".

const LIQUOR := "tan_liquor"
const KEY_STEEP := "steep_h"   # on the jar's stack: hours the bark has steeped
const KEY_DONE := "oak_tanned"   # on a tanned stack
const KEY_H := "tan_h"   # on a hide lifted out early: its hours so far


static func cfg() -> Dictionary:
	return GameData.survival_cfg("soaking_jars")


static func is_jar_item(item_id: String) -> bool:
	return (cfg()["jar_items"] as Array).has(item_id)


## A set-down soaking jar.
static func is_jar(v: Dictionary) -> bool:
	return v.get("type", "") == "vessel" and v.has("stack") and is_jar_item(str(v["stack"].get("item", "")))


static func lidded(v: Dictionary) -> bool:
	return is_jar(v) and (v["stack"] as Dictionary).has("lid")


static func oak_tanned(st: Variant) -> bool:
	return st is Dictionary and bool((st as Dictionary).get(KEY_DONE, false))


## "Leather (oak-tanned)", "Oak-tanned wolf fur".
static func stack_name(st: Dictionary) -> String:
	var n := ItemDefs.item_name(str(st.get("item", "")))
	if n.contains("brain-tanned"):
		return n.replace("brain-tanned", "oak-tanned")
	if n.begins_with("Tanned "):
		return "Oak-tanned " + n.trim_prefix("Tanned ")
	return n + " (oak-tanned)"


## What a hide tans into in the jar: {"item", "count"} from its brain_tan_*
## recipe and that recipe's smoked result, or {} for anything else.
static func tans_into(item_id: String) -> Dictionary:
	var key := "soaking_jar_tans"
	if not Engine.has_meta(key):
		var m := {}
		for rid in GameData.recipes():
			if not str(rid).begins_with("brain_tan"):
				continue
			var r := GameData.recipe(str(rid))
			var brained := str(r.get("output", ""))
			var to := str(GameData.item(brained).get("smokes_into", ""))
			if to != "":
				m[str(r.get("input", ""))] = {"item": to, "count": int(r.get("count", 1))}
		Engine.set_meta(key, m)
	return (Engine.get_meta(key) as Dictionary).get(item_id, {})


static func tanning(v: Dictionary) -> Array:
	return v.get("tanning", [])


static func holds_liquor(v: Dictionary) -> bool:
	return is_jar(v) and Liquids.kind(v["stack"]) == LIQUOR and Liquids.amount(v["stack"]) > 0.0001


## Has the bark steeped long enough to tan? Liquor poured in from elsewhere has.
static func steeped(v: Dictionary) -> bool:
	return holds_liquor(v) and float(v["stack"].get(KEY_STEEP, cfg()["steep_h"])) >= float(cfg()["steep_h"]) - 0.0001


## True while oak bark peels freely: spring and early summer, while the sap
## rises (Block, question 3903 (b)).
static func bark_in_season(hours: float) -> bool:
	var si := Calendar.season_index(hours)
	return si == 0 or (si == 1 and Calendar.season_frac(hours) < float(cfg().get("bark_easy_summer", 0.5)))


## How many swings peeling one slab of oak bark takes: the tool's own count in
## season, bark_slow_mult times it the rest of the year (question 3903 (b)).
static func bark_swings(swings: int, hours: float) -> int:
	if bark_in_season(hours):
		return swings
	return maxi(swings, ceili(float(swings) * float(cfg().get("bark_slow_mult", 2.0)) - 0.0001))


static func bark_needed(v: Dictionary) -> int:
	return maxi(1, ceili(Liquids.amount(v["stack"]) * float(cfg()["bark_per_l"]) - 0.0001))


## The way into the lidded jar is barred: the refusal line, or "".
static func refuse_lidded(v: Dictionary) -> String:
	if not lidded(v):
		return ""
	return "The lid is on the %s: press E on it to lift the lid off first." % ItemDefs.item_name(str(v["stack"]["item"])).to_lower()


## The bark that makes tan liquor: whole oak bark, or bark crushed under the
## edge runner (EdgeRunners; Block, 2026-12-28: "Crushed bark steeps faster").
static func is_bark(item_id: String) -> bool:
	return item_id == str(cfg()["bark"]) or item_id == str(cfg().get("crushed", ""))


## Oak bark (whole or crushed) right-clicked onto a soaking jar of plain water.
static func wants_bark(item_id: String, v: Dictionary) -> bool:
	return is_bark(item_id) and is_jar(v) and not lidded(v) \
		and Liquids.kind(v["stack"]) == Liquids.WATER and Liquids.amount(v["stack"]) > 0.0001


## A hide that tans right-clicked onto a soaking jar of tan liquor.
static func wants_soak(item_id: String, v: Dictionary) -> bool:
	return not tans_into(item_id).is_empty() and holds_liquor(v) and not lidded(v)


static func room(v: Dictionary) -> int:
	return floori(Liquids.amount(v["stack"]) / float(cfg()["l_per_hide"]) + 0.0001) - tanning(v).size()


static func add_bark(a: GameAuthority, pid: int, id: int, v: Dictionary, addr: String) -> Dictionary:
	if not a._in_reach(pid, v["pos"]):
		return a._fail(pid, "Too far away.")
	var vs: Dictionary = v["stack"]
	var need := bark_needed(v)
	var inv := a.inventory(pid)
	var held = Inventory.get_slot(inv, addr)
	var bark := str(cfg()["bark"])
	if held != null and is_bark(str(held["item"])):
		bark = str(held["item"])   # crushed bark when that is what is held
	var crushed := bark == str(cfg().get("crushed", ""))
	if Inventory.count_item(inv, bark) < need:
		return a._fail(pid, "%s of water takes %d %s to make tan liquor." % [
			Units.volume(Liquids.amount(vs)), need, ItemDefs.item_name(bark).to_lower()])
	Inventory.take_item(inv, bark, need)
	vs["liquid"] = LIQUOR
	vs.erase("unsafe")
	var steep_h := float(cfg()["steep_h"])
	var wait_h := steep_h * (float(cfg().get("crushed_share", 0.25)) if crushed else 1.0)
	vs[KEY_STEEP] = steep_h - wait_h   # crushed bark gives up its tannin in a fraction of the time
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You %s %d %s into the water. Left to steep about %s it turns to brown tan liquor; hides soaked in it with the lid on become leather or tanned fur." % [
		"stir" if crushed else "break", need, ItemDefs.item_name(bark).to_lower(), Fires.game_time(wait_h)])
	return {"ok": true, "action": "make_tan_liquor", "id": id, "bark": need}


static func soak(a: GameAuthority, pid: int, id: int, v: Dictionary, addr: String) -> Dictionary:
	if not a._in_reach(pid, v["pos"]):
		return a._fail(pid, "Too far away.")
	if room(v) <= 0:
		return a._fail(pid, "There isn't enough tan liquor to cover another hide (%s a hide)." % Units.volume(float(cfg()["l_per_hide"])))
	var st := Inventory.remove(a.inventory(pid), addr, 1)
	var list := tanning(v)
	var h := float(st.get(KEY_H, 0.0))
	st.erase(KEY_H)
	list.append({"stack": st, "h": h})
	v["tanning"] = list
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You push the %s down into the tan liquor. Put the lid on: under it the hide tans in about %s." % [
		ItemDefs.item_name(st["item"]).to_lower(), Fires.game_time(maxf(0.0, float(cfg()["tan_h"]) - h))])
	return {"ok": true, "action": "soak_tan", "id": id}


## Step one set-down jar by dt game hours: the bark steeps, and under the lid
## steeped liquor tans its hides. True when a hide has just come ready.
static func step(v: Dictionary, dt: float) -> bool:
	if dt <= 0.0 or not is_jar(v):
		return false
	var vs: Dictionary = v["stack"]
	var steep_h := float(cfg()["steep_h"])
	if holds_liquor(v) and vs.has(KEY_STEEP) and float(vs[KEY_STEEP]) < steep_h:
		var short := steep_h - float(vs[KEY_STEEP])
		vs[KEY_STEEP] = minf(steep_h, float(vs[KEY_STEEP]) + dt)
		dt -= short   # the hides wait for the liquor; what is left of the step tans them
		if dt <= 0.0:
			return false
	var list := tanning(v)
	if list.is_empty() or not lidded(v) or not steeped(v):
		return false
	var need := float(cfg()["tan_h"])
	var ready := false
	for s in list:
		var was := float(s["h"]) >= need
		s["h"] = float(s["h"]) + dt
		if not was and float(s["h"]) >= need:
			ready = true
	return ready


## E on a lidded jar: the lid comes off into the inventory. {} with no lid.
static func lift_lid(a: GameAuthority, pid: int, id: int, v: Dictionary) -> Dictionary:
	if not lidded(v):
		return {}
	if not a._in_reach(pid, v["pos"]):
		return a._fail(pid, "Too far away.")
	var vs: Dictionary = v["stack"]
	var lid: Dictionary = vs["lid"]
	if a.give_stack(pid, lid.duplicate(true)) == 0:
		return a._fail(pid, a._room_for(pid, str(lid["item"])))
	vs.erase("lid")
	vs["sealed"] = bool(vs.get(JarLids.SEAL_WAS, false))
	vs.erase(JarLids.SEAL_WAS)
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	var tail := "."
	if not tanning(v).is_empty():
		tail = ": the hides in it stop tanning until it goes back on."
	a.feedback.emit(pid, "You lift the lid off the %s%s" % [ItemDefs.item_name(str(vs["item"])).to_lower(), tail])
	return {"ok": true, "action": "lift_lid", "id": id}


## E on an open jar with hides in the liquor: lift the last one out. {} when none.
static func take_out(a: GameAuthority, pid: int, id: int, v: Dictionary) -> Dictionary:
	var list := tanning(v)
	if list.is_empty():
		return {}
	var s: Dictionary = list[list.size() - 1]
	var st: Dictionary = (s["stack"] as Dictionary).duplicate(true)
	var done := float(s["h"]) >= float(cfg()["tan_h"]) - 0.0001
	var out := st
	if done:
		var to := tans_into(str(st["item"]))
		out = st.duplicate(true)
		out["item"] = str(to.get("item", st["item"]))
		out["count"] = int(to.get("count", 1))
		if float(out.get("q", -1.0)) >= 0.0:
			out["q"] = clampf(float(out["q"]) * float(cfg()["q_mult"]), 0.0, 100.0)
		out[KEY_DONE] = true
	else:
		st[KEY_H] = float(s["h"])
	# The whole yield must fit before any of it is given (a red deer hide is 3 leather).
	var trial: Dictionary = a.inventory(pid).duplicate(true)
	if Inventory.add(trial, out.duplicate(true)) < int(out["count"]):
		return a._fail(pid, "No room for %s: hotbar and basket are full." % stack_name(out).to_lower())
	a.give_stack(pid, out)
	list.remove_at(list.size() - 1)
	if list.is_empty():
		v.erase("tanning")
	var vs: Dictionary = v["stack"]
	if done:   # the hide takes some of the liquor with it
		vs["water_l"] = maxf(0.0, Liquids.amount(vs) - float(cfg()["l_taken"]))
		if Liquids.amount(vs) <= 0.0001:
			Liquids.empty(vs)
			vs.erase(KEY_STEEP)
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	if done:
		a.feedback.emit(pid, "You lift the hide out of the tan liquor, stiff and brown through: %s." % stack_name(out).to_lower())
	else:
		a.feedback.emit(pid, "You lift the hide out early: it isn't tanned through yet (soaked %s of %s)." % [
			Fires.game_time(float(s["h"])), Fires.game_time(float(cfg()["tan_h"]))])
	return {"ok": true, "action": "take_tanned", "done": done, "item": out["item"], "count": int(out["count"])}


## Lines for the jar's target box ("" for anything but a soaking jar).
static func describe(v: Dictionary) -> String:
	if not is_jar(v):
		return ""
	var parts := PackedStringArray()
	if lidded(v):
		parts.append("The lid is on.")
	if holds_liquor(v):
		if not steeped(v):
			parts.append("The oak bark is steeping (%s of %s)." % [
				Fires.game_time(float(v["stack"].get(KEY_STEEP, 0.0))), Fires.game_time(float(cfg()["steep_h"]))])
		else:
			parts.append("Tan liquor, ready to tan.")
	var list := tanning(v)
	if not list.is_empty():
		var ready := 0
		for s in list:
			if float(s["h"]) >= float(cfg()["tan_h"]) - 0.0001:
				ready += 1
		var line := "%d hide%s in the tan liquor (%d tanned)." % [list.size(), "" if list.size() == 1 else "s", ready]
		if not lidded(v) and ready < list.size():
			line += " Put the lid on to tan them."
		parts.append(line)
	return " ".join(parts)


## The colour of what the jar holds, for its model.
static func liquid_colour(st: Dictionary) -> Color:
	match Liquids.kind(st):
		LIQUOR:
			return Color(0.52, 0.29, 0.13)
		Liming.LIQUID:
			return Color(0.89, 0.89, 0.84)
	return Color(0.16, 0.38, 0.48)


# --- right click (RmbTable) ----------------------------------------------


static func rmb_lidded() -> RmbRow:
	# The lid is on (question 3534 (b)).
	return RmbRow.make("jar.lidded",
		func(c: RmbClick) -> bool: return SoakingJars.lidded(c.e),
		func(c: RmbClick) -> Dictionary: return c.a._fail(c.pid, SoakingJars.refuse_lidded(c.e))).at("vessel")


static func rmb_bark() -> RmbRow:
	# Oak bark steeped into tan liquor.
	return RmbRow.make("jar.bark",
		func(c: RmbClick) -> bool: return SoakingJars.wants_bark(c.item, c.e),
		func(c: RmbClick) -> Dictionary: return SoakingJars.add_bark(c.a, c.pid, c.id, c.e, c.addr)).at("vessel")


static func rmb_soak() -> RmbRow:
	# A hide put in to tan.
	return RmbRow.make("jar.tan",
		func(c: RmbClick) -> bool: return SoakingJars.wants_soak(c.item, c.e),
		func(c: RmbClick) -> Dictionary: return SoakingJars.soak(c.a, c.pid, c.id, c.e, c.addr)).at("vessel")
