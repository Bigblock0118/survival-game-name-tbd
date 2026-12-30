class_name RowHints
extends RefCounted
## Crosshair words for the right-click uses no system's helper had words for
## (Block, 2026-12-30). Each shows only when RmbTable would give the click to
## that row, so the words never promise what the click won't do.

const ROWS: Array[String] = ["pitch.seal", "log.hollow", "mending.clothes", "hauler.lash", "loom.warp"]


## ["RMB", text, possible], or [] when none of these would take the click.
static func rmb(c: HintCtx, t: Dictionary, st: Dictionary) -> Array:
	var addr := Inventory.selected_addr(c.authority.inventory(c.pid))
	var click := RmbClick.make(c.authority, c.pid, addr, st, str(st["item"]), t)
	match RmbTable.taker(click, ROWS):
		"pitch.seal":
			return _seal(click)
		"log.hollow":
			return _hollow(click)
		"mending.clothes":
			return _mend(click)
		"hauler.lash":
			return _lash(click)
		"loom.warp":
			return ["RMB", "Warp the loom", true]
	return []


## Only at the leaking tub or pot itself, not for one carried.
static func _seal(c: RmbClick) -> Array:
	var vessel: Dictionary = {}
	if c.type == "vessel":
		vessel = c.e["stack"]
	elif c.type == "fire" and Boiling.has_pot(c.e):
		vessel = c.e["pot"]["stack"]
	if vessel.is_empty() or not Sealing.leaks(vessel):
		return []
	var need := Sealing.pitch_needed(str(vessel["item"]))
	if c.a.count_item(c.pid, c.item) >= need:
		return ["RMB", "Seal the leak", true]
	return ["RMB", "Seal the leak (takes %d %s)" % [need, ItemDefs.item_name(c.item).to_lower()], false]


static func _hollow(c: RmbClick) -> Array:
	var why := Hollowing.why_not(c.e)
	if why == "" and (Embers.is_ember(c.item) or Lights.is_torch(c.item)):
		if c.e.has("char_h") and int(c.e.get("char_left", 0)) > 0:
			why = "It's charred already"
		elif Lights.is_torch(c.item) and not Lights.is_lit(c.a, c.st):
			why = "Light the torch first"
	elif why == "" and not Hollowing.is_adze(c.item) and not Hollowing.charred(c.a, c.e):
		why = "The wood is still charring"
	if why == "":
		return ["RMB", "Hollow the log", true]
	# The refusal's first clause, so the box stays short.
	why = why.get_slice(" (", 0).get_slice(":", 0).trim_suffix(".").trim_prefix("This log is ")
	return ["RMB", "Hollow the log (%s)" % (why.left(1).to_lower() + why.substr(1)), false]


static func _mend(c: RmbClick) -> Array:
	var inv := c.a.inventory(c.pid)
	var addr := Mending.find_target(inv)
	var garment: Dictionary = Inventory.get_slot(inv, addr)
	var thread := Mending.find_item(inv, Mending.THREADS, {}, addr)
	if thread == "":
		return ["RMB", "Mend your clothes (needs sinew, cordage, thread or twine)", false]
	if Mending.find_item(inv, Mending.patch_candidates(garment), {thread: Mending.THREAD_COUNT}, addr) == "":
		return ["RMB", "Mend your clothes (needs %s)" % Mending.patch_label(garment), false]
	return ["RMB", "Mend your clothes", true]


## The log beside a hitched hauler; a loaded hauler's own box already names it.
static func _lash(c: RmbClick) -> Array:
	if c.type != "log":
		return []
	var hauler := Haulers.hitched_to(c.a, c.pid)
	if hauler.has("log"):
		return ["RMB", "Lash the log on (there's one on it already)", false]
	var max_m := float(Haulers.haul_cfg(str(hauler["item"]["item"])).get("log_max_m", 0.0)) * Cords.lash_log_mult(c.item)
	if float(c.e.get("length", 0.0)) > max_m + 0.001:
		return ["RMB", "Lash the log on (too long: cut it to %s)" % Units.length(max_m, 1), false]
	return ["RMB", "Lash the log on", true]
