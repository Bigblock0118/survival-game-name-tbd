class_name StorageHints
extends RefCounted
## Target box lines for placed storage, and the right-click lines for putting things
## in it, lining a storage pit and setting a container down.


static func fill(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	var sl := Storage.describe(e)
	b.title = sl[0].get_slice(":", 0)
	b.info = sl[0].get_slice(": ", 1)
	if Canoes.is_canoe(e):
		b.info = Canoes.describe(c.authority, e)
		b.acts.append(["E", "Open it (Get in to paddle, Hitch up to drag it)", true])
		b.acts.append(["Hold E", "Get in to paddle", true])
		b.acts.append(_drag_act(c, e))
		return
	if Haulers.is_hauler(e):
		b.info = Haulers.describe(c.authority, e)
	else:
		var sr := StoreRooms.storage_line(c.authority, e)   # store rooms (Kyle, 2026-12-24)
		if sr != "":
			b.info += "\n" + sr
		var dl := Storage.damp_line(c.authority, e)   # damp or rained on (question 4301)
		if dl != "":
			b.info += "\n" + dl
	b.acts.append(["E", "Open it (Hitch up to drag it)" if Haulers.is_hauler(e) else "Open it", true])
	if Haulers.is_hauler(e):
		b.acts.append(_drag_act(c, e))


## Shift+E drags a hauler or boat with no panel open (Kyle, 2026-12-26).
static func _drag_act(c: HintCtx, e: Dictionary) -> Array:
	if int(e.get("hitched", -1)) == c.pid:
		return ["Shift+E", "Let go of it", true]
	return ["Shift+E", "Drag it", true]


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
		return ["RMB", "Put the %s in" % name, true]
	return null


## Set the held container down as storage.
static func rmb_set_down(c: HintCtx, t: Dictionary, st: Dictionary, item: String, name: String) -> Variant:
	if Storage.is_placeable(item):
		var why := Storage.placement_refusal(c.authority, c.pid, item, t)
		return ["RMB", "Set the %s down here as storage" % name if why == "" else why, why == ""]
	return null
