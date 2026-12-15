class_name Curing
extends RefCounted
## Raw stock changes condition over game time: green wood seasons, fresh
## fibre rets (data/materials.json "curing"). Progress is stored on the stack
## as "cure" (game hours done), so it pauses when the rule's place isn't met
## (retting only happens lying on the ground) and averages when stacks merge.
## Crafted items keep the quality they were made with.


## The curing rule that applies to this stack now, or {}.
static func rule_for(st: Dictionary) -> Dictionary:
	if GameData.item(st.get("item", "")).get("stage", "") != "raw":
		return {}
	var parts: Array = st.get("state", {}).get("parts", [])
	if parts.is_empty():
		return {}
	var cat: String = GameData.material(parts[0]["material"]).get("category", "")
	var r := GameData.curing(cat)
	if r.is_empty() or parts[0]["condition"] != r["from"]:
		return {}
	return r


## Advance by `hours`. Returns true if the stack changed condition.
static func advance(st: Dictionary, hours: float, on_ground: bool) -> bool:
	var r := rule_for(st)
	if r.is_empty() or hours <= 0.0:
		return false
	if r["where"] == "ground" and not on_ground:
		return false
	st["cure"] = float(st.get("cure", 0.0)) + hours
	if float(st["cure"]) < float(r["hours"]):
		return false
	var p: Dictionary = st["state"]["parts"][0]
	var fresh := Quality.make_stack(st["item"], int(st["count"]), [{"material": p["material"], "condition": r["to"]}])
	for k in st.keys():
		if not k in ["type", "pos", "id"]:
			st.erase(k)
	for k in fresh:
		st[k] = fresh[k]
	return true


## A log entity (condition stored on the entity).
static func advance_log(e: Dictionary, hours: float) -> bool:
	var r := GameData.curing("wood")
	if r.is_empty() or e.get("condition", "") != r["from"]:
		return false
	e["cure"] = float(e.get("cure", 0.0)) + hours
	if float(e["cure"]) < float(r["hours"]):
		return false
	e["condition"] = r["to"]
	e.erase("cure")
	return true


## "Seasoning 40% (about 29 h left)", or "" if nothing is curing.
static func describe_line(st: Dictionary) -> String:
	var r := rule_for(st)
	if r.is_empty():
		return ""
	var done := float(st.get("cure", 0.0))
	var left := maxf(0.0, float(r["hours"]) - done)
	var where := "anywhere" if r["where"] == "any" else "only while it lies on the ground"
	return "%s %d%% (about %d game hours left, %s); becomes %s" % [r["verb"], int(100.0 * done / float(r["hours"])),
		ceili(left), where, r["to"]]
