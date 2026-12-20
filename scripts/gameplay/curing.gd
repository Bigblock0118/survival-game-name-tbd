class_name Curing
extends RefCounted
## Raw stock changes condition over game time: green wood seasons, fresh
## fibre rets (data/materials.json "curing"). Progress is stored on the stack
## as "cure" (game hours done), so it pauses when the rule's place isn't met
## (retting only happens lying on the ground, seasoning only in a woodpile)
## and averages when stacks merge.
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
	# An item can cure somewhere else than its material's rule says: birch
	# bark is fibre, but dries only on a drying rack (decided by Block).
	var d := GameData.item(st["item"])
	if d.has("cure_where") or d.has("cure_verb"):
		r = r.duplicate()
		r["where"] = d.get("cure_where", r["where"])
		r["verb"] = d.get("cure_verb", r["verb"])
		r["to_name"] = d.get("cure_to_name", r["to"])
	return r


## Where a stack is while it cures: carried, lying on the ground, or stacked
## in a woodpile (M4: wood dries only there, decided by Block).
const CARRIED := "carried"
const GROUND := "ground"
const WOODPILE := "woodpile"
const RACK := "rack"


## Does the rule's place match where the stack is?
static func place_ok(r: Dictionary, place: String) -> bool:
	return r["where"] == "any" or r["where"] == place


## How fast this item cures (data/items.json cure_speed, default 1): split
## firewood and kindling season faster than whole raw timber.
static func speed(item_id: String) -> float:
	return maxf(0.01, float(GameData.item(item_id).get("cure_speed", 1.0)))


## Advance by `hours` of game time at `place`. Progress ("cure") is kept in
## the rule's hours, so it carries over when timber is split into firewood.
## Returns true if the stack changed condition.
static func advance(st: Dictionary, hours: float, place: String) -> bool:
	var r := rule_for(st)
	if r.is_empty() or hours <= 0.0 or not place_ok(r, place):
		return false
	st["cure"] = float(st.get("cure", 0.0)) + hours * speed(st["item"])
	if float(st["cure"]) < float(r["hours"]):
		return false
	var p: Dictionary = st["state"]["parts"][0]
	var tally := Bundles.kinds(st) if Bundles.is_bundle(st) else {}
	var fresh := Quality.make_stack(st["item"], int(st["count"]), [{"material": p["material"], "condition": r["to"]}])
	for k in st.keys():
		if not k in GroundSpots.ENTITY_KEYS:
			st.erase(k)
	for k in fresh:
		st[k] = fresh[k]
	if tally.size() > 1:
		Bundles.apply(st, Bundles.recondition(tally, r["to"]))   # every stick in a bundle seasons
	return true


## A log entity (condition stored on the entity).
## Logs lie out on the ground, so they only season if the wood rule allows
## any place (since M4 it doesn't: wood dries only in a woodpile).
static func advance_log(e: Dictionary, hours: float) -> bool:
	var r := GameData.curing("wood")
	if r.is_empty() or e.get("condition", "") != r["from"] or not place_ok(r, GROUND):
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
	var left := maxf(0.0, float(r["hours"]) - done) / speed(st["item"])
	var where: String = {"any": "anywhere", "ground": "only while it lies on the ground",
		"woodpile": "only while stacked in a woodpile", "rack": "only while hung on a drying rack"}.get(r["where"], r["where"])
	return "%s %d%% (about %d game hours left, %s); becomes %s" % [r["verb"], int(100.0 * done / float(r["hours"])),
		ceili(left), where, r.get("to_name", r["to"])]
