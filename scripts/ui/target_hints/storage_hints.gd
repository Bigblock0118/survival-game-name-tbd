class_name StorageHints
extends RefCounted
## Target box lines for placed storage, and the right-click lines for putting things
## in it, lining a storage pit and setting a container down.


static func fill(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	var sl := Storage.describe(e)
	b.title = sl[0].get_slice(":", 0)
	b.info = sl[0].get_slice(": ", 1)
	var cargo := Lifting.cargo_line(e)   # baskets and boxes riding on it (Lifting)
	if Canoes.is_canoe(e):
		b.info = Canoes.describe(c.authority, e)
		b.acts.append(["E", "Open it (Get in to paddle, Hitch up to drag it)", true])
		b.acts.append(["Hold E", "Get in to paddle", true])
		b.acts.append(_drag_act(c, e))
		if cargo != "":
			b.info += "\n" + cargo
		return
	if Haulers.is_hauler(e):
		b.info = Haulers.describe(c.authority, e)
		if cargo != "":
			b.info += "\n" + cargo
	else:
		var sl_snow := ColdStores.line(c.authority, e)   # packed snow (question 4303)
		if sl_snow != "":
			b.info += "\n" + sl_snow
		var sr := StoreRooms.storage_line(c.authority, e)   # store rooms (Kyle, 2026-12-24)
		if sr != "":
			b.info += "\n" + sr
		var dl := Storage.damp_line(c.authority, e)   # damp or rained on (question 4301)
		if dl != "":
			b.info += "\n" + dl
	if SpinningWheels.is_wheel(e):
		var wc := SpinningWheels.cfg(e)
		if SpinningWheels.is_treadle(e):
			b.info += "\nFoot-driven with an iron flyer: spins %d turns at %.2f s each" % [SpinningWheels.strokes_needed(e, false), float(wc.get("stroke_s", 0.3))]
		else:
			b.info += "\nHand-turned: spins %d turns at %.2f s each" % [SpinningWheels.strokes_needed(e, false), float(wc.get("stroke_s", 0.45))]
		b.info += "\nLet go for a moment at the mark, or the thread is uneven"
		b.acts.append(["Hold RMB", "Spin fibre or ply two threads (empty hand)", c.held() == null])
		b.acts.append(["E", "Open the distaff", true])
		return
	if StoreCheck.has_food(e):
		b.acts.append(["I", "Judge how long the food will last", true])
	b.acts.append(["E", "Open it (Hitch up to drag it)" if Haulers.is_hauler(e) and not Carts.is_cart(e) else "Open it", true])
	if Haulers.is_hauler(e):
		b.acts.append(_drag_act(c, e))
	elif Lifting.liftable(e):
		b.acts.append(_lift_act(c, e))


## Shift+E lifts a full basket, box or jar whole into both hands (Lifting;
## Block, question 95505 (a)), or says why not.
static func _lift_act(_c: HintCtx, e: Dictionary) -> Array:
	var kg := Lifting.kg_of(e)
	if kg > Lifting.max_kg():
		return ["Shift+E", "Too heavy to lift full (%s, at most %s)" % [Units.mass(kg), Units.mass(Lifting.max_kg(), 0)], false]
	return ["Shift+E", "Lift it whole, with what's in it (%s)" % Units.mass(kg), true]


## Right click while carrying a basket or box in both hands: where it goes
## down, or why not ([] when nothing is carried).
static func rmb_lifted(c: HintCtx, t: Dictionary) -> Array:
	if c.authority == null or not Lifting.is_lifting(c.authority, c.pid):
		return []
	var h := Lifting.held(c.authority, c.pid)
	var nm := Lifting.name_of(h)
	if c.entity_type(t) == "storage":
		var e: Dictionary = c.entities.get_entity(int(t["id"]))
		if Haulers.is_hauler(e):
			var lw := Lifting.load_refusal(c.authority, c.pid, e)
			return ["RMB", "Set the %s on it" % nm if lw == "" else lw, lw == ""]
	elif c.entity_type(t) == "animal" and Husbandry.is_kept(c.entities.get_entity(int(t["id"]))):
		var pw := Packs.load_refusal(c.authority, c.pid, c.entities.get_entity(int(t["id"])))
		return ["RMB", "Tie the %s onto its saddle" % nm if pw == "" else pw, pw == ""]
	var why := Storage.placement_refusal(c.authority, c.pid, str(h["item"]["item"]), t)
	return ["RMB", "Set the %s down here" % nm if why == "" else why, why == ""]


## Shift+E drags a hauler or boat with no panel open (Kyle, 2026-12-26).
static func _drag_act(c: HintCtx, e: Dictionary) -> Array:
	if int(e.get("hitched", -1)) == c.pid:
		return ["Shift+E", "Let go of it", true]
	if e.has("ox"):
		return ["Shift+E", "Unhitch the ox", true]
	if not Draft.team_for(c.authority, c.pid, e).is_empty():
		return ["Shift+E", "Hitch the ox to it", not Carts.is_cart(e) or Carts.is_whole(e)]
	if Carts.is_cart(e):
		return ["Shift+E", "Lead a yoked ox up to pull it" if Carts.is_whole(e) else "Needs both wheels on first", false]
	return ["Shift+E", "Drag it", true]


## Right click with bare hands or a spade while snow lies: pack a load in
## (ColdStores, question 4303). `st` is the held stack, or null.
static func rmb_snow(c: HintCtx, t: Dictionary, st: Variant) -> Array:
	if c.authority == null or not ColdStores.wants(c.authority, c.pid, st, t):
		return []
	var e: Dictionary = c.entities.get_entity(int(t["id"]))
	var verb := "Pack snow in" if Storage.is_pit(e) else "Pack snow round it"
	return ["RMB", "%s (%s of %s)" % [verb, Units.mass(ColdStores.snow_kg(e), 0), Units.mass(float(ColdStores.cfg()["max_kg"]), 0)], true]


## Line a pit with the held item to store food in it.
static func rmb_pit(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	if Storage.wants_pit(c.authority, c.pid, item, t):
		return ["RMB", "Line the pit with %d %s to store food" % [Storage.lining_count(item), name], true]
	return null


## Right-click brine onto a storage jar: pour it in to salt meat and fish (question 2012).
static func rmb_brine(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	if c.entity_type(t) != "storage" or not Salt.holds_brine(st):
		return null
	var e: Dictionary = c.entities.get_entity(int(t["id"]))
	if not BrineJars.wants_pour(st, e):
		return null
	return ["RMB", "Pour the brine in: raw meat and fish salt in it with the lid on", Pickling.vinegar_l(e) <= 0.0001]


## Right-click onto placed storage: put the held item in.
static func rmb_put(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	if c.entity_type(t) == "storage":
		if Carts.wants(c.authority, item, t):
			return ["RMB", "Put the wheel on it", true]
		var se: Dictionary = c.entities.get_entity(int(t["id"]))
		if SpinningWheels.is_wheel(se):
			var acc: Dictionary = Storage.cdef(str(se.get("item", {}).get("item", ""))).get("accepts", {})
			var ref := Storage.refuse_item(acc, item)
			if ref != "":
				return ["RMB", ref, false]
			return ["RMB", "Put the %s on the distaff" % name, true]
		return ["RMB", "Put the %s in" % name, true]
	return null


## Set the held container down as storage.
static func rmb_set_down(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	if Storage.is_placeable(item):
		var why := Storage.placement_refusal(c.authority, c.pid, item, t)
		return ["RMB", "Set the %s down here as storage" % name if why == "" else why, why == ""]
	return null
