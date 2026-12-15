class_name Crafting
extends RefCounted
## Crafting rules (Milestone 2). Recipes, blanks and settings come from
## data/recipes.json. Everything here is static and works on plain data, so
## GameAuthority stays the only thing that changes the world.
##
## A workpiece is an entity lying in the world: the one unit of stock it was
## made from ("src"), the surface it lies on, the chosen recipe and its
## progress. Progress is stored on it, so walking away keeps the work.
##   pattern recipes: "grid" is the blank, row-major: '#' present, '.' removed,
##                    ' ' never part of the blank. A strike removes one cell
##                    on the edge (a cell with a removed or missing neighbour).
##   steps recipes:   "hits" swings done.
## Knapping can take off an extra neighbouring cell depending on the stone's
## fracture trait; randomness is seeded from the workpiece id and strike
## count, so a co-op host computes the same result.

const NEIGHBOURS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


static func make_workpiece(src: Dictionary, pos: Vector3, surface: String) -> Dictionary:
	var one := src.duplicate(true)
	one["count"] = 1
	return {"type": "workpiece", "pos": pos, "surface": surface, "src": one, "recipe": "",
		"grid": "", "w": 0, "h": 0, "mistakes": 0, "hits": 0, "strikes": 0}


static func recipe_of(wp: Dictionary) -> Dictionary:
	return GameData.recipe(wp.get("recipe", ""))


static func started(wp: Dictionary) -> bool:
	return int(wp.get("hits", 0)) > 0 or int(wp.get("strikes", 0)) > 0


## Choose (or change, before any work) what to make. "" or the reason not.
static func choose(wp: Dictionary, rid: String) -> String:
	var r := GameData.recipe(rid)
	if r.is_empty() or r["input"] != wp["src"]["item"]:
		return "That can't be made from this."
	if started(wp) and wp["recipe"] != rid:
		return "Work has started on it; finish it or abandon it."
	if not r["surfaces"].has(wp["surface"]):
		return "%s can't be made on %s." % [r["name"], GameData.surfaces().get(wp["surface"], wp["surface"]).to_lower()]
	wp["recipe"] = rid
	if r["kind"] == "pattern" and not started(wp):
		var rows: Array = GameData.blank(r["blank"])["rows"]
		wp["h"] = rows.size()
		wp["w"] = (rows[0] as String).length()
		var g := ""
		for row in rows:
			g += (row as String).replace(".", " ")
		wp["grid"] = g
	return ""


static func tool_ok(r: Dictionary, tool_id: String) -> bool:
	var need: String = r.get("tool", "")
	return need == "" or ToolDefs.tool_data(tool_id).has(need)


static func tool_word(r: Dictionary) -> String:
	match r.get("tool", ""):
		"knap":
			return "a hammerstone"
		"carve":
			return "a cutting tool (sharp flake or hand axe)"
	return "your hands"


## Seconds per strike or swing with this tool (quality q).
static func strike_seconds(r: Dictionary, tool_id: String, q: float) -> float:
	var speed := 1.0
	var need: String = r.get("tool", "")
	if need != "":
		speed = float(ToolDefs.tool_data(tool_id).get(need, {}).get("speed", 1.0)) * Quality.tool_speed(q)
	return float(r["seconds"]) / maxf(speed, 0.05)


# --- pattern grid ------------------------------------------------------------

static func cell(wp: Dictionary, x: int, y: int) -> String:
	if x < 0 or y < 0 or x >= int(wp["w"]) or y >= int(wp["h"]):
		return " "
	return (wp["grid"] as String)[y * int(wp["w"]) + x]


## '#' (keep) or '.' (remove) in the recipe outline.
static func outline(r: Dictionary, x: int, y: int) -> String:
	return (r["pattern"][y] as String)[x]


static func on_edge(wp: Dictionary, x: int, y: int) -> bool:
	for n in NEIGHBOURS:
		if cell(wp, x + n.x, y + n.y) != "#":
			return true
	return false


## Why cell i can't be struck now, or "".
static func refuse_strike(wp: Dictionary, i: int) -> String:
	var r := recipe_of(wp)
	if r.is_empty():
		return "Choose what to make first (E)."
	if r["kind"] != "pattern":
		return "This is worked by holding LMB on it."
	if i < 0 or i >= (wp["grid"] as String).length() or (wp["grid"] as String)[i] != "#":
		return "Nothing left there."
	if not on_edge(wp, i % int(wp["w"]), i / int(wp["w"])):
		return "Work from the edge inwards."
	return ""


static func _remove(wp: Dictionary, x: int, y: int) -> bool:
	var i := y * int(wp["w"]) + x
	var g: String = wp["grid"]
	wp["grid"] = g.substr(0, i) + "." + g.substr(i + 1)
	return outline(recipe_of(wp), x, y) == "#"


## Strike cell i (already checked with refuse_strike). Returns
## {"mistake": int (0-2), "extra": cell index or -1, "done", "ruined"}.
static func strike(wp: Dictionary, i: int, tool_q: float) -> Dictionary:
	var r := recipe_of(wp)
	var w := int(wp["w"])
	var x := i % w
	var y := i / w
	var mistakes := 0
	if _remove(wp, x, y):
		mistakes += 1
	var extra := -1
	if r["tool"] == "knap":
		var rng := RandomNumberGenerator.new()
		rng.seed = int(wp.get("id", 0)) * 92821 + int(wp["strikes"]) * 31 + 7
		if rng.randf() < fracture_chance(wp, tool_q):
			var opts := []
			for n in NEIGHBOURS:
				if cell(wp, x + n.x, y + n.y) == "#":
					opts.append(Vector2i(x + n.x, y + n.y))
			if not opts.is_empty():
				var c: Vector2i = opts[rng.randi() % opts.size()]
				extra = c.y * w + c.x
				if _remove(wp, c.x, c.y):
					mistakes += 1
	wp["strikes"] = int(wp["strikes"]) + 1
	wp["mistakes"] = int(wp["mistakes"]) + mistakes
	var ruined := int(wp["mistakes"]) > int(r.get("max_mistakes", 3))
	return {"mistake": mistakes, "extra": extra, "done": not ruined and remaining(wp) == 0, "ruined": ruined}


static func fracture_chance(wp: Dictionary, tool_q: float) -> float:
	var p: Dictionary = wp["src"]["state"]["parts"][0]
	var fr := Quality.trait_value(p["material"], p["condition"], "fracture")
	var c := float(GameData.craft_cfg()["fracture_chance"]) * (1.0 - fr / 100.0) * (1.2 - 0.4 * clampf(tool_q, 0.0, 100.0) / 100.0)
	return clampf(c, 0.0, 0.9)


## Cells that still have to go.
static func remaining(wp: Dictionary) -> int:
	var r := recipe_of(wp)
	if r.is_empty() or r["kind"] != "pattern":
		return 0
	var n := 0
	for y in int(wp["h"]):
		for x in int(wp["w"]):
			if cell(wp, x, y) == "#" and outline(r, x, y) == ".":
				n += 1
	return n


static func total_to_remove(r: Dictionary) -> int:
	var n := 0
	var rows: Array = GameData.blank(r["blank"])["rows"]
	for y in rows.size():
		for x in (rows[y] as String).length():
			if (rows[y] as String)[x] == "#" and outline(r, x, y) == ".":
				n += 1
	return n


## 0..1 progress for the HUD.
static func progress(wp: Dictionary) -> float:
	var r := recipe_of(wp)
	if r.is_empty():
		return 0.0
	if r["kind"] == "steps":
		return float(wp["hits"]) / float(r["hits"])
	var total := total_to_remove(r)
	return float(total - remaining(wp)) / float(maxi(total, 1))


# --- result ------------------------------------------------------------------

## Process modifiers for the finished piece.
static func mods_for(wp: Dictionary, tool_id: String, tool_q: float) -> Array:
	var r := recipe_of(wp)
	var cfg := GameData.craft_cfg()
	var mods := [float(r["surfaces"].get(wp["surface"], 1.0))]
	if int(wp["mistakes"]) > 0:
		mods.append(1.0 - float(cfg["mistake_penalty"]) * int(wp["mistakes"]))
	if r["tool"] != "" and tool_q >= 0.0 and tool_id != ToolDefs.HAND and tool_ok(r, tool_id):
		mods.append(lerpf(float(cfg["tool_q0"]), float(cfg["tool_q100"]), clampf(tool_q, 0.0, 100.0) / 100.0))
	return mods


## The finished stack. extras: item id -> Array of the stacks taken.
## body_mods: the crafter's state (fatigue, cold...) from GameAuthority.craft_mods.
static func output_stack(wp: Dictionary, extras: Dictionary, tool_id: String, tool_q: float, body_mods: Array = []) -> Dictionary:
	var r := recipe_of(wp)
	var choices := []
	for p in r["parts"]:
		var src: String = p["from"]
		var st: Dictionary = wp["src"] if src == "input" else (extras.get(src, [{}]) as Array)[0]
		choices.append(_choice(st, src == "input", extras.get(src, [])))
	return Quality.make_stack(r["output"], int(r.get("count", 1)), choices, mods_for(wp, tool_id, tool_q) + body_mods)


static func _choice(st: Dictionary, _is_input: bool, pieces: Array) -> Dictionary:
	var parts: Array = st.get("state", {}).get("parts", [])
	if parts.is_empty():
		return {}
	var ch := {"material": parts[0]["material"], "condition": parts[0]["condition"]}
	# A finished component (not raw stock) keeps its own quality.
	if GameData.item(st["item"]).get("stage", "") != "raw" and float(st.get("q", -1.0)) >= 0.0:
		var total := 0.0
		var n := 0
		for pc in pieces:
			total += float(pc["q"]) * int(pc["count"])
			n += int(pc["count"])
		ch["q"] = total / n if n > 0 else float(st["q"])
	return ch


## Player-facing lines for the panel and inspect.
static func describe(wp: Dictionary) -> PackedStringArray:
	var lines := PackedStringArray()
	lines.append("%s on %s" % [Inventory.label(wp["src"]), GameData.surfaces().get(wp["surface"], wp["surface"]).to_lower()])
	var r := recipe_of(wp)
	if r.is_empty():
		lines.append("Nothing chosen yet.")
		return lines
	lines.append("Making: %s" % r["name"])
	if r["kind"] == "pattern":
		lines.append("%d of %d cells left to remove.  Mistakes %d (more than %d ruins it)." % [remaining(wp), total_to_remove(r),
			int(wp["mistakes"]), int(r.get("max_mistakes", 3))])
	else:
		lines.append("%s: %d / %d" % [r.get("verb", "Work"), int(wp["hits"]), int(r["hits"])])
	lines.append("Needs %s.  Surface x%.2f." % [tool_word(r), float(r["surfaces"].get(wp["surface"], 1.0))])
	var ex: Dictionary = r.get("extras", {})
	if not ex.is_empty():
		var parts := PackedStringArray()
		for k in ex:
			parts.append("%d %s" % [int(ex[k]), ItemDefs.item_name(k).to_lower()])
		lines.append("Also uses from your inventory when finished: %s." % ", ".join(parts))
	return lines
