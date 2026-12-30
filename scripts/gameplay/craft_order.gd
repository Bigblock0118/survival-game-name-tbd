class_name CraftOrder
extends RefCounted
## How far along the game each item and recipe comes: the number of making
## steps between bare hands and it, along its longest chain of tools and
## parts (asked for by Block, 2026-12-25: "the crafting choices should be
## visual and in order of when it can be made"). The pick list on a laid piece
## (CraftChoices) lists what it offers earliest first, so a stick shows its
## digging stick and fire drill before its loom and mill parts.
##
## Worked out once from the data and kept in `Engine` metadata:
## - an item that nothing in the data makes is found in the world: step 0;
## - a recipe is one step past the latest of its stock, every item its stages
##   use, and, for each tool action it needs, the earliest item that does it;
##   its output (and `also`) comes at that step, or earlier by another recipe;
## - an item made from another by a process field (dried, boiled, ground,
##   fired greenware, cast in a mould, ...) comes one step after it; a cast
##   also waits for what holds the melt (data "choices" "casting_after");
## - items the game's code gives (the shaft furnace's ingots) wait for the
##   items in data "choices" "given_after".
## It is a guide to order a list by, not a rule: nothing is refused by it.

const META := "craft_order_steps"
const FAR := 99   # an item no chain reaches (a loop in the data)
## Item fields whose value names what the item becomes (as the progression
## check reads them, tools/progression/progression_check.py).
const PROCESS_FIELDS := ["boils_into", "dries_into", "cooks_into", "grinds_into", "smokes_into", "bakes_into",
	"leaches_into", "crushes_into", "strains_into", "rubs_into", "draws_into", "threshes_into", "winnows_into",
	"saws_into", "greenware", "mould", "spoil", "stand_dry"]
const TARGET_KEYS := ["item", "fires_into", "casts", "ripens_into", "into"]
const PASSES := 40


## The making steps from bare hands to this item (0: found in the world).
static func item_step(item_id: String) -> int:
	return int((_table()["items"] as Dictionary).get(item_id, 0))


## The making steps from bare hands to having made this recipe once.
static func recipe_step(rid: String) -> int:
	return int((_table()["recipes"] as Dictionary).get(rid, FAR))


## The item's quality stage as a rank for ties: improvised 0, basic and raw
## material 1, refined 2 (data/items.json "stages").
static func stage_rank(item_id: String) -> int:
	match str(GameData.item(item_id).get("stage", "")):
		"improvised":
			return 0
		"refined":
			return 2
	return 1


## Work the table out now (behind the loading screen), so the first pick
## list doesn't wait for it.
static func warm() -> void:
	_table()


static func _table() -> Dictionary:
	var sig := GameData.items().size() * 10000 + GameData.recipes().size()
	if Engine.has_meta(META):
		var t: Dictionary = Engine.get_meta(META)
		if int(t.get("sig", -1)) == sig:
			return t
	var built := build()
	built["sig"] = sig
	Engine.set_meta(META, built)
	return built


## What a process field's value names: a string, or a dict's target keys.
static func _targets(v: Variant) -> Array[String]:
	var out: Array[String] = []
	if v is String:
		out.append(v)
	elif v is Dictionary:
		for k in TARGET_KEYS:
			if (v as Dictionary).get(k) is String:
				out.append(str(v[k]))
	elif v is Array:
		for x in v:
			out.append_array(_targets(x))
	return out


## {"items": {id: step}, "recipes": {rid: step}}.
static func build() -> Dictionary:
	var items := GameData.items()
	var recipes := GameData.recipes()
	var cfg := GameData.craft_choices()
	var casting_after: Array = cfg.get("casting_after", [])
	var given_after: Dictionary = cfg.get("given_after", {})
	# Every way to come by an item: {"needs": [item ids], "works": [tool work dicts], "rid": recipe or ""}.
	var ways := {}
	for rid in recipes:
		var r: Dictionary = recipes[rid]
		if str(r.get("kind", "")) == "repair":
			continue
		var needs: Array = [str(r.get("input", ""))]
		for k in Crafting.all_uses(r):
			needs.append(str(k))
		var way := {"needs": needs, "works": RecipeRequirements.tools(r), "rid": rid}
		var outs: Array = [str(r.get("output", ""))]
		for o in r.get("also", []):
			outs.append(str(o.get("item", "")) if o is Dictionary else str(o))
		for o in outs:
			if items.has(o):
				if not ways.has(o):
					ways[o] = []
				(ways[o] as Array).append(way)
	for id in items:
		var it: Dictionary = items[id]
		for f in PROCESS_FIELDS:
			if not it.has(f):
				continue
			var needs: Array = [id]
			if f == "mould":
				needs.append_array(casting_after)
			for t in _targets(it[f]):
				if items.has(t) and t != id:
					if not ways.has(t):
						ways[t] = []
					(ways[t] as Array).append({"needs": needs, "works": [], "rid": ""})
	for id in given_after:
		if items.has(id) and not str(id).begins_with("_"):
			if not ways.has(id):
				ways[id] = []
			(ways[id] as Array).append({"needs": given_after[id], "works": [], "rid": ""})
	# Tool items, for "the earliest item that does this work".
	var tools: Array[String] = [ToolDefs.HAND]
	for id in items:
		if not ToolDefs.tool_data(str(id)).is_empty():
			tools.append(str(id))
	var step := {}
	for id in items:
		step[id] = FAR if ways.has(id) else 0
	step[ToolDefs.HAND] = 0
	var rstep := {}
	for _pass in PASSES:
		var changed := false
		var work_step := {}
		for id in ways:
			for way in ways[id]:
				var s := _way_step(way, step, tools, work_step)
				if str(way["rid"]) != "":
					rstep[way["rid"]] = s
				if s < int(step[id]):
					step[id] = s
					changed = true
		if not changed:
			break
	return {"items": step, "recipes": rstep}


static func _way_step(way: Dictionary, step: Dictionary, tools: Array[String], work_step: Dictionary) -> int:
	var worst := 0
	for n in way["needs"]:
		worst = maxi(worst, int(step.get(n, 0)))
	for w in way["works"]:
		var k := str(w.get("tool", "")) + "/" + str(w.get("form", "")) + "/" + str(w.get("edge", ""))
		if not work_step.has(k):
			var best := FAR
			for t in tools:
				if int(step.get(t, FAR)) < best and Crafting.tool_ok(w, t):
					best = int(step[t])
			work_step[k] = best
		worst = maxi(worst, int(work_step[k]))
	return mini(FAR, worst + 1)
