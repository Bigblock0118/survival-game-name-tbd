class_name Salvage
extends RefCounted
## What survives when things break (answered by Block, 2026-12-17):
## - Q1: breaking chert in the ground sometimes gives a knappable nodule
##   (item "quarried": {"from": block type, "chance"}), rubble otherwise.
## - Q4: a hafted tool that breaks leaves the part that survived (item
##   "breaks_leave": [{"part": index, "item", "chance"}], rolled once; the
##   chances add up to at most 1). The worn-out part is lost; one-piece tools
##   leave nothing.
## Rolls are seeded from the cell or the tool and the game time, so a replay
## of the same save gives the same result.


## Stone at cell `mc` (block state `m`) was just broken in place: maybe give
## player pid a quarried item. Each item's "quarried" entry (or list of
## entries, one per block type: the knapping stone comes away as flint from
## limestone, quartz from granite and so on) is rolled once; the first that
## comes up is given. Returns its id or "".
static func quarry(a: GameAuthority, pid: int, mc: Vector3i, m: int) -> String:
	var tn := BlockRegistry.type_name(m)
	if tn == "weathered_limestone":
		tn = "limestone"
	for iid in GameData.items():
		for qd: Dictionary in quarry_entries(GameData.item(iid)):
			if str(qd.get("from", "")) != tn:
				continue
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([mc.x, mc.y, mc.z, iid, int(a.clock.hours * 60.0)])
			if rng.randf() >= float(qd.get("chance", 0.0)):
				continue
			var n := int(qd.get("count", 1))
			var st := Quality.make_stack(iid, n, [{"material": str(qd["material"]), "condition": "sound"}]) if qd.has("material") \
				else Quality.make_stack(iid, n)
			var got := a.give_stack(pid, st)
			if got < n:
				st["count"] = n - got
				a._spawn_item(st, GameAuthority.micro_center(mc) + Vector3(0, 0.3, 0))
			if qd.has("say"):
				a.feedback.emit(pid, str(qd["say"]))   # picked out of loose ground (sling stones)
				return iid
			a.feedback.emit(pid, "A sound %s comes away whole from the broken %s." % [
				ItemDefs.stack_name(st).to_lower(), VoxelDefs.material_name(m).to_lower()])
			return iid
	return ""


## An item's "quarried" entries as a list (one entry or several).
static func quarry_entries(d: Dictionary) -> Array:
	var q = d.get("quarried", [])
	if q is Dictionary:
		return [q]
	return q if q is Array else []


## The stack that survives when tool stack `st` breaks, or {} for nothing.
static func broken_tool(a: GameAuthority, st: Dictionary) -> Dictionary:
	var d := GameData.item(st.get("item", ""))
	var leave: Array = d.get("breaks_leave", [])
	if leave.is_empty():
		return {}
	var parts: Array = (st.get("state", {}) as Dictionary).get("parts", [])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([st["item"], float(st.get("q", 0.0)), int(a.clock.hours * 600.0)])
	var roll := rng.randf()
	for opt in leave:
		roll -= float(opt["chance"])
		if roll >= 0.0:
			continue
		var pi := int(opt["part"])
		var out_id := str(opt["item"])
		if pi >= parts.size():
			return Quality.make_stack(out_id, 1)
		var p: Dictionary = parts[pi]
		var ch := {"material": p["material"], "condition": p["condition"]}
		var defs: Array = GameData.item(out_id).get("parts", [])
		if not defs.is_empty() and str(defs[0]["role"]) == str(p["role"]):
			ch["q"] = float(p["q"])   # the same part, still as good as it was made
		return Quality.make_stack(out_id, 1, [ch])
	return {}
