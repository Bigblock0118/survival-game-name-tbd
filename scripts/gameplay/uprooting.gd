class_name Uprooting
extends RefCounted
## Pulling a wild plant up by its roots (asked for by Kyle, 2026-12-20: picked
## mullein left a root no one could get rid of, and no wild plant could be
## cleared off the ground). Hold the left mouse button on a wild plant whose
## species has an "uproot" entry in data/plants.json: a few pulls and the
## whole plant comes up and is gone for good, so the ground can be tilled,
## built on or walked clear.
##   - Soft plants (nettle, mullein, reeds...) pull up by hand, whatever is held.
##   - Ones with "with": "loosen" (cattail rhizomes, hazel and willow stools)
##     need a digging tool to grub the roots out, and are first dug or cut as
##     before (Gathering.dig_plant); once they are, the same hold grubs them out.
##   - What the plant still carries (its leaves, stalks, a seed head, what was
##     left on it when the pack was full) comes up with it: into the pack,
##     the rest dropped where it grew.
## Crops on a tilled plot are harvested, never pulled (Farming).
## Called through GameAuthority's swing (request_swing), so it needs no
## request_* of its own and works for co-op clients as any swing does.


static func cfg() -> Dictionary:
	return GameData.plants_cfg("uproot")


static func spec(e: Dictionary) -> Dictionary:
	return GameData.plant(e.get("species", "")).get("uproot", {})


## True if this patch can be pulled up at all.
static func can_uproot(e: Dictionary) -> bool:
	return e.get("type", "") == "plant" and not bool(e.get("crop", false)) and not spec(e).is_empty()


## True if a left-mouse hold on the patch with this tool pulls it up now
## (rather than digging or cutting what it gives first).
static func wants(e: Dictionary, tool_id: String) -> bool:
	if not can_uproot(e):
		return false
	if Gathering.plant_dug(e) and not (Gathering.plant_picked(e) and not e.has("left")):
		return false   # dig or cut it first, as before
	return not needs_tool(e) or has_tool(tool_id)


static func needs_tool(e: Dictionary) -> bool:
	return str(spec(e).get("with", "hand")) == "loosen"


## A digging tool (a digging stick or better); bare hands only scrape at loose dirt.
static func has_tool(tool_id: String) -> bool:
	return tool_id != ToolDefs.HAND and ToolDefs.tool_data(tool_id).has("loosen")


static func pulls_needed(e: Dictionary) -> int:
	return maxi(1, int(spec(e).get("work", 1)))


static func pull_seconds(e: Dictionary, tool_id: String, q: float) -> float:
	if needs_tool(e) and has_tool(tool_id):
		return float(ToolDefs.tool_data(tool_id)["loosen"]["swing"]) / Quality.tool_speed(q)
	return float(cfg().get("pull_s", 0.8))


static func progress(e: Dictionary) -> float:
	return float(e.get("uproot_work", 0)) / pulls_needed(e)


## What a refusal says when the held thing can't pull this plant up.
static func hint(e: Dictionary) -> String:
	return "The roots go deep: grub them out with a digging stick."


## One pull. The last one takes the plant up and removes it.
static func pull(a: GameAuthority, pid: int, id: int, e: Dictionary, tool_id: String, q: float) -> Dictionary:
	if needs_tool(e) and not has_tool(tool_id):
		return a._fail(pid, hint(e))
	if not a._rate_ok(pid, pull_seconds(e, tool_id, q)):
		return {"ok": false, "reason": "rate"}
	e["uproot_work"] = int(e.get("uproot_work", 0)) + 1
	var need := pulls_needed(e)
	var res := {"ok": true, "action": "uproot", "progress": float(e["uproot_work"]) / need}
	if needs_tool(e):
		a._wear_held(pid, tool_id, -1, res)
	if int(e["uproot_work"]) < need:
		a.entities.changed(id)
		return res
	var name := str(GameData.plant(e["species"]).get("name", e["species"]))
	var got := _take_all(a, pid, e)
	a.entities.remove(id)
	res["completed"] = true
	res["count"] = got[0]
	var line := "You pull up the %s, roots and all. The ground is clear." % name.to_lower()
	if str(got[1]) != "":
		line += "  It came up with %s." % got[1]
	a.feedback.emit(pid, line)
	return res


## Everything still on the plant, into the pack; what doesn't fit is dropped
## where it grew. Returns [count taken or dropped, "3 mullein leaves, ..."].
static func _take_all(a: GameAuthority, pid: int, e: Dictionary) -> Array:
	var gives := []
	if e.has("left"):
		gives = e["left"]
	elif not Gathering.plant_picked(e):
		if PlantGrowth.ready(e, a.clock.hours):
			gives = Gathering.plant_gives(e, a.clock.hours)
			var seeds := Farming.wild_seeds(e, a.clock.hours)
			if not seeds.is_empty():
				gives = gives.duplicate()
				gives.append(seeds)
		else:
			gives = GameData.plant(e["species"]).get("young_gives", [])
	# What went into a stand a player set out comes back with it (the
	# stake of a mussel pole, the shells of an oyster bed; ShellfishFarms).
	var back: Array = spec(e).get("gives", [])
	if not back.is_empty():
		gives = gives + back
	var total := 0
	var names := PackedStringArray()
	var pos: Vector3 = e["pos"]
	for g in gives:
		var st := Gathering._give_stack(g)
		var n := int(st["count"])
		var took := a.give_stack(pid, st)
		if took < n:
			var rest := st.duplicate(true)
			rest["count"] = n - took
			a._spawn_item(rest, pos + Vector3(0, 0.1, 0))
		total += n
		names.append("%d %s" % [n, ItemDefs.item_name(str(g["item"])).to_lower()])
	return [total, ", ".join(names)]
