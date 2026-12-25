class_name Firewood
extends RefCounted
## Firewood and kindling (Milestone 4, decided by Block), called through
## GameAuthority. Both are swings at a piece lying on the ground, the way
## bark is stripped, not recipes in the craft panel:
##   - split: an axe on raw timber (item ID "billet") gives firewood, plus
##     offcuts (kindling and wood scraps) for the share that isn't firewood.
##     The axe's split.yield sets that share (hand axe 0.6, hafted axe 0.8;
##     a wooden mallet driving a carried wooden wedge 0.9, M5: its "needs"),
##     moved a little by its quality;
##   - kindle: an axe (splitting) or a sharp flake (shaving) on firewood or a
##     stick gives kindling and scraps.
## Every piece keeps the wood's species, condition and seasoning progress.
## Numbers live in data/fire.json and the tools' "split" / "kindle" entries
## in data/items.json.


static func cfg() -> Dictionary:
	return GameData.fire_cfg()


static func can_split(tool_id: String) -> bool:
	return ToolDefs.tool_data(tool_id).has("split")


static func can_kindle(tool_id: String) -> bool:
	return ToolDefs.tool_data(tool_id).has("kindle")


## Items a kindle swing works on (firewood, sticks).
static func kindles(item_id: String) -> bool:
	return (cfg().get("kindle_out", {}) as Dictionary).has(item_id)


## What a swing with this tool would do to this lying item: "split",
## "kindle" or "".
static func action_for(tool_id: String, item_id: String) -> String:
	if item_id == "billet" and can_split(tool_id):
		return "split"
	if kindles(item_id) and can_kindle(tool_id):
		return "kindle"
	return ""


static func _spec(tool_id: String, action: String) -> Dictionary:
	return ToolDefs.tool_data(tool_id).get(action, {})


static func swing_seconds(tool_id: String, action: String, q: float) -> float:
	return float(_spec(tool_id, action).get("swing", 0.0)) / Quality.tool_speed(q)


static func swings_needed(tool_id: String, action: String) -> int:
	return maxi(1, int(_spec(tool_id, action).get("swings", 1)))


## Share of one raw timber that comes out as firewood with this axe:
## its yield, moved by up to quality_spread either way with tool quality.
static func yield_share(tool_id: String, q: float) -> float:
	var base := float(_spec(tool_id, "split").get("yield", 0.0))
	var qq := 50.0 if q < 0.0 else q
	return clampf(base + float(cfg()["quality_spread"]) * (qq - 50.0) / 50.0, 0.0, 1.0)


## How many firewood pieces one raw timber gives with this axe.
static func firewood_count(tool_id: String, q: float) -> int:
	var n := int(cfg()["pieces_per_billet"])
	return clampi(int(floor(n * yield_share(tool_id, q) + 0.5)), 0, n)


## {item: count} that one split or kindle produces.
static func outputs(tool_id: String, q: float, action: String, item_id: String) -> Dictionary:
	var out := {}
	if action == "split":
		var n := int(cfg()["pieces_per_billet"])
		var fw := firewood_count(tool_id, q)
		if fw > 0:
			out["firewood"] = fw
		var off: Dictionary = cfg().get("offcut", {})
		for k in off:
			if n - fw > 0:
				out[k] = int(out.get(k, 0)) + int(off[k]) * (n - fw)
	elif action == "kindle":
		var ko: Dictionary = cfg().get("kindle_out", {}).get(item_id, {})
		for k in ko:
			out[k] = int(ko[k])
	return out


## Short player text for the outputs: "5 firewood, 3 kindling, 3 wood scraps".
static func outputs_text(out: Dictionary) -> String:
	var parts := PackedStringArray()
	for k in out:
		parts.append("%d %s" % [int(out[k]), ItemDefs.item_name(k).to_lower()])
	return ", ".join(parts)


## One swing at a lying item entity with a split or kindle tool. Every
## swings_needed swings use up one piece of it.
static func swing(a: GameAuthority, pid: int, id: int, e: Dictionary, tool_id: String, q: float) -> Dictionary:
	var item: String = e.get("item", "")
	var action := action_for(tool_id, item)
	if action == "":
		if item == "billet":
			return a._fail_stop(pid, "Split raw timber with an axe (stone hand axe or hafted stone axe).")
		if kindles(item):
			return a._fail_stop(pid, "Make kindling with an axe (split it) or a sharp flake (shave it).")
		return a._fail_stop(pid, "Nothing to do with that here (press E to pick it up).")
	var needs := str(_spec(tool_id, action).get("needs", ""))
	if needs != "" and a.count_item(pid, needs) <= 0:
		return a._fail_stop(pid, "Splitting with the %s needs a %s carried to drive into the grain." % [ItemDefs.item_name(tool_id).to_lower(), ItemDefs.item_name(needs).to_lower()])
	if not a._rate_ok(pid, swing_seconds(tool_id, action, q)):
		return {"ok": false, "reason": "rate"}
	var need := swings_needed(tool_id, action)
	e["split_work"] = int(e.get("split_work", 0)) + 1
	var res := {"ok": true, "action": action, "progress": float(e["split_work"]) / need}
	if int(e["split_work"]) < need:
		a.entities.changed(id)
		a._wear_held(pid, tool_id, -1, res)
		return res
	e["split_work"] = 0
	var src := Inventory.piece_of(GameAuthority.entity_stack(e), 1)
	var parts: Array = src.get("state", {}).get("parts", [])
	var material: String = parts[0]["material"] if not parts.is_empty() else "birch"
	var condition: String = parts[0]["condition"] if not parts.is_empty() else "seasoned"
	var out := outputs(tool_id, q, action, item)
	var dropped := 0
	for k in out:
		var st := Gathering.stack_of(k, material, condition, int(out[k]))
		if src.has("cure") and not Curing.rule_for(st).is_empty():
			st["cure"] = float(src["cure"])
		var got := a.give_stack(pid, st)
		if got < int(st["count"]):
			var rest := st.duplicate(true)
			Inventory.drop_front(rest, got)
			a._spawn_item(rest, e["pos"])
			dropped += 1
	if int(e.get("count", 1)) > 1:
		Inventory.drop_front(e, 1)
		a.entities.changed(id)
	else:
		a.entities.remove(id)
		res["used_up"] = true
	res["completed"] = true
	res["outputs"] = out
	var verb := "Split the raw timber into" if action == "split" else ("Split it into" if can_split(tool_id) else "Shaved it into")
	a.feedback.emit(pid, "%s %s.%s" % [verb, outputs_text(out), "  What didn't fit is on the ground." if dropped > 0 else ""])
	a._wear_held(pid, tool_id, -1, res)
	return res
