class_name Crafting
extends RefCounted
## Crafting rules (M2, deepened in M3.1). Recipes, blanks and settings come
## from data/recipes.json. Everything here is static and works on plain data,
## so GameAuthority stays the only thing that changes the world.
##
## A workpiece is an entity lying in the world: the one unit of stock it was
## made from ("src"), the surface it lies on, the chosen recipe and its
## progress. Progress is stored on it, so walking away keeps the work.
##   pattern recipes: "grid" is the blank, row-major: '#' present, '.' removed,
##                    ' ' never part of the blank. A strike removes one cell
##                    on the edge (a cell with a removed or missing neighbour).
##                    "flaws" are blank cells with a visible flaw. Before the
##                    first strike the outline can be placed: shifted
##                    ("ox", "oy"), turned ("rot") and flipped ("fx", "fy").
##   steps recipes:   ordered stages; "stage" is the current one and "hits"
##                    the swings done in it. Items a stage uses are taken when
##                    it is done and kept in "taken" for the finished piece.
##   repair recipes:  steps on a worn tool; it comes back sharp, a bit worse.
## Knapping can take off an extra neighbouring cell depending on the stone's
## fracture trait and nearby flaws; randomness is seeded from the workpiece id
## and strike count, so a co-op host computes the same result.
##
## Recipes describe the target (shape, stages); how a cell comes off is code.
## Moving to action-based crafting later changes the input, not the data.

const NEIGHBOURS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const ORIENT_OPS := ["left", "right", "up", "down", "turn", "flip", "flip_v"]
## Outline moves made on the piece in the world (knapping and carving where it
## lies; Block, 2026-12-19): "turn_fit" and "flip_fit" turn or mirror the
## outline about its middle and slide it to the nearest place it fits;
## "at:X,Y" puts its middle on grid cell (X, Y), or as near as it fits.
const WORLD_OPS := ["turn_fit", "flip_fit"]


static func make_workpiece(src: Dictionary, pos: Vector3, surface: String) -> Dictionary:
	var one := src.duplicate(true)
	one["count"] = 1
	return {"type": "workpiece", "pos": pos, "surface": surface, "src": one, "recipe": "",
		"grid": "", "w": 0, "h": 0, "mistakes": 0, "hits": 0, "strikes": 0,
		"flaws": [], "ox": 0, "oy": 0, "rot": 0, "fx": false, "fy": false,
		"stage": 0, "taken": {}, "stage_tq": []}


static func recipe_of(wp: Dictionary) -> Dictionary:
	return GameData.recipe(wp.get("recipe", ""))


static func started(wp: Dictionary) -> bool:
	return int(wp.get("hits", 0)) > 0 or int(wp.get("strikes", 0)) > 0 or int(wp.get("stage", 0)) > 0


## Worked by holding LMB in the world (steps and repair), not on a grid.
static func is_steps(r: Dictionary) -> bool:
	return not r.is_empty() and r["kind"] != "pattern" and r["kind"] != "weave" and r["kind"] != "coil"


## True when every recipe for this item is a repair (a tool, not stock).
static func repair_only(item_id: String) -> bool:
	var rs := GameData.recipes_for_input(item_id)
	if rs.is_empty():
		return false
	for rid in rs:
		if GameData.recipe(rid)["kind"] != "repair":
			return false
	return true


## Why this stack can't be laid down to work on, or "".
static func refuse_lay(st: Dictionary) -> String:
	if repair_only(st["item"]) and Durability.fraction(st) >= 0.999:
		return "The %s is still sharp: there's nothing to re-edge yet." % ItemDefs.item_name(st["item"]).to_lower()
	return ""


## True unless the recipe takes only some metals ("metals") and the stock is
## another: the saw is cut from bronze sheet, not copper (question 3469). A
## recipe's "not_metals" turns those away: the copper smith's cold work is
## not offered for an iron bar, which has hot-forged recipes of its own (the
## bloomery, 2026-12-27).
static func metal_ok(r: Dictionary, st: Dictionary) -> bool:
	var never: Array = r.get("not_metals", [])
	if not never.is_empty():
		for p in ColdWork.metal_parts(st):
			if never.has(str(p.get("material", ""))):
				return false
	var only: Array = r.get("metals", [])
	if only.is_empty():
		return true
	for p in ColdWork.metal_parts(st):
		return only.has(str(p["material"]))
	return false


## Why metal_ok turned the stock away.
static func metal_refusal(r: Dictionary) -> String:
	if r.has("refuse"):
		return str(r["refuse"])
	var only: Array = r.get("metals", [])
	if not only.is_empty():
		return "That needs %s." % ", ".join(only)
	return "Iron is worked hot: make that from it at a fire with a metal hammer."


## "" when the recipe takes this stock's stone, else why not: a recipe that
## lists "stones" takes only those (a hammerstone is struck only from a hard
## cobble, granite, quartzite or basalt; Block, 2026-12-25). It shows in
## the pick list as a choice that can't be made, with the reason, unlike
## "metals", which hides the choice.
static func stone_refusal(r: Dictionary, st: Dictionary) -> String:
	var only: Array = r.get("stones", [])
	if only.is_empty():
		return ""
	for p in st.get("state", {}).get("parts", []):
		var m := str(p.get("material", ""))
		if str(GameData.material(m).get("category", "")) == "stone":
			if only.has(m):
				return ""
			return str(r.get("refuse", "That needs %s." % " or ".join(only)))
	return ""


## Choose (or change, before any work) what to make. "" or the reason not.
static func choose(wp: Dictionary, rid: String) -> String:
	var no := RecipeRequirements.stock(rid, wp["src"], str(wp["surface"]))
	if not no.is_empty():
		return str(no["say"])
	var r := GameData.recipe(rid)
	if started(wp) and wp["recipe"] != rid:
		return "Work has started on it; finish it or abandon it."
	wp["recipe"] = rid
	if not started(wp) and str(wp["src"].get("hammered", "")) == rid:
		Machines.start_hammered(wp, rid)   # the trip hammer did its hammer stages (question 1901 (c))
	if Weaving.is_weave(r) and not started(wp):
		Weaving.start(wp, r)
	if Coiling.is_coil(r) and not started(wp):
		Coiling.start(wp, r)
	if r["kind"] == "pattern" and not started(wp):
		var rows: Array = GameData.blank(r["blank"])["rows"]
		wp["h"] = rows.size()
		wp["w"] = (rows[0] as String).length()
		var g := ""
		for row in rows:
			g += (row as String).replace(".", " ")
		wp["grid"] = g
		for k in ["ox", "oy", "rot"]:
			wp[k] = 0
		wp["fx"] = false
		wp["fy"] = false
		if wp.get("flaw_blank", "") != r["blank"]:
			wp["flaws"] = _make_flaws(wp)
			wp["flaw_blank"] = r["blank"]
	return ""


## Visible flaws for a fresh blank: how many depends on the stock's material
## and condition (data), where is random but fixed for this workpiece.
static func _make_flaws(wp: Dictionary) -> Array:
	var parts: Array = wp["src"].get("state", {}).get("parts", [])
	if parts.is_empty():
		return []
	var cat: String = GameData.material(parts[0]["material"]).get("category", "")
	var fr: Array = GameData.flaw_range(cat, parts[0]["condition"])
	# A recipe can name its own flaws: the knots in a bow stave (Block, Q30).
	var rf: Array = recipe_of(wp).get("flaws", [])
	if rf.size() == 2:
		fr = rf
	var rng := RandomNumberGenerator.new()
	rng.seed = int(wp.get("id", 0)) * 7919 + 101
	var n := rng.randi_range(int(fr[0]), int(fr[1]))
	var cells := []
	var g: String = wp["grid"]
	for i in g.length():
		if g[i] == "#":
			cells.append(i)
	var out := []
	while out.size() < n and not cells.is_empty():
		var k := rng.randi() % cells.size()
		out.append(int(cells[k]))
		cells.remove_at(k)
	out.sort()
	return out


static func tool_ok(r: Dictionary, tool_id: String) -> bool:
	var need: String = r.get("tool", "")
	# A stage can also name the tool's form (an adze, not just any hewing tool).
	if str(r.get("form", "")) != "" and ToolDefs.form_of(tool_id) != str(r["form"]):
		return false
	# ... or the edge's material category: "edge": "metal" wants a copper (or
	# later metal) edge, as the mills' axles and gearing do (Block, Q1470).
	if str(r.get("edge", "")) != "" and edge_category(tool_id) != str(r["edge"]):
		return false
	return need == "" or ToolDefs.tool_data(tool_id).has(need)


## Does the recipe, or one of its steps, ask for a tool that this item is?
static func uses_tool(r: Dictionary, tool_id: String) -> bool:
	if str(r.get("tool", "")) != "" and tool_ok(r, tool_id):
		return true
	for sg: Dictionary in r.get("stages", []):
		if str(sg.get("tool", "")) != "" and tool_ok(sg, tool_id):
			return true
	return false


## The material category ("stone", "metal", ...) of a tool's cutting edge as
## the item is made (its cutting or chopping edge part's default), or "" without one.
static func edge_category(tool_id: String) -> String:
	for p in GameData.item(tool_id).get("parts", []):
		if ToolDefs.is_edge_role(str(p.get("role", ""))):
			return str(GameData.material(str(p.get("default", ""))).get("category", ""))
	return ""


static func tool_word(r: Dictionary) -> String:
	if r.has("tool_metals"):
		return IronGate.hammer_word()   # beating a bloom (IronGate)
	if str(r.get("edge", "")) == "metal":
		if str(r.get("form", "")) == "chisel":
			return "a copper chisel"   # the timber frame's joints
		if str(r.get("tool", "")) == "carve":
			return "a copper knife or chisel"   # the juice press's screw thread
		return "a copper adze" if str(r.get("form", "")) == "adze" else "a copper adze or axe"
	if str(r.get("form", "")) == "adze":
		return "an adze"
	match r.get("tool", ""):
		"knap":
			return "a hammerstone or antler hammer"
		"carve":
			return "a cutting tool (sharp flake, stone knife or hand axe)"
		"drive":
			return "a wooden mallet"
		"chop":
			return "an axe (hand axe or hafted axe)"
		"hew":
			return "an axe or adze"
		"scrape":
			return "a stone scraper"
		"brush":
			return "a grass brush"
		"stitch":
			return "a bone needle or awl"
		"flake":
			return "a pressure flaker"
		"groove":
			return "a burin"
		"crush":
			return "a stone maul or hammerstone"
		"hammer":
			return "a hammerstone or metal hammer"
		"forge":
			return "a metal hammer"
		"saw":
			return "a saw"
	return "your hands"


## Seconds per strike or swing with this tool (quality q; `edge`: its cut
## speed, ToolDefs.cut_speed). `r` is a recipe or a stage: anything with
## "seconds" and "tool".
static func strike_seconds(r: Dictionary, tool_id: String, q: float, edge := 1.0) -> float:
	var speed := 1.0
	var need: String = r.get("tool", "")
	if need != "":
		speed = float(ToolDefs.tool_data(tool_id).get(need, {}).get("speed", 1.0)) * Quality.tool_speed(q)
		if need in ToolDefs.CUT_ACTIONS:
			speed *= edge   # an obsidian edge cuts faster (question 1040)
	return float(r["seconds"]) / maxf(speed, 0.05)


# --- stages (steps and repair) ----------------------------------------------------

## The ordered stages of a steps or repair recipe. A recipe without "stages"
## is one stage, and its "extras" are used when it is done.
static func stages(r: Dictionary) -> Array:
	if r.is_empty() or r["kind"] == "pattern" or r["kind"] == "weave" or r["kind"] == "coil":
		return []
	if r.has("stages"):
		return r["stages"]
	return [{"verb": r.get("verb", "Work it"), "tool": r.get("tool", ""), "hits": int(r.get("hits", 1)),
		"seconds": float(r["seconds"]), "uses": r.get("extras", {})}]


## Can this stage be left out on this piece: an optional one, or one marked
## "unless_glued" once an earlier stage glued it (a flake glued into its
## handle needs no binding: glue or cordage, either holds; Block, 2026-12-25).
static func optional_now(wp: Dictionary, sg: Dictionary) -> bool:
	return bool(sg.get("optional", false)) or (bool(sg.get("unless_glued", false)) and wp.has("glued"))


## The quality modifier for a glued piece whose binding was left out: glue
## alone holds, glue and binding together hold best (Block, 2026-12-25).
const GLUE_ALONE := ["Glued, not bound", 0.95]


static func current_stage(wp: Dictionary) -> Dictionary:
	var ss := stages(recipe_of(wp))
	var i := int(wp.get("stage", 0))
	return ss[i] if i < ss.size() else {}


## Every item the recipe takes from the inventory, over all stages. glued:
## the piece is or will be glued, so a stage needed only unless glued is left
## out (the stone knife's binding; Block, 2026-12-25).
static func all_uses(r: Dictionary, glued := false) -> Dictionary:
	if r.get("kind", "") == "pattern" or r.get("kind", "") == "weave" or r.get("kind", "") == "coil":
		return r.get("extras", {})
	var out := {}
	for sg in stages(r):
		if bool(sg.get("optional", false)) or (glued and bool(sg.get("unless_glued", false))):
			continue
		for k in sg.get("uses", {}):
			out[k] = int(out.get(k, 0)) + int(sg["uses"][k])
	return out


# --- pattern grid ------------------------------------------------------------

static func cell(wp: Dictionary, x: int, y: int) -> String:
	if x < 0 or y < 0 or x >= int(wp["w"]) or y >= int(wp["h"]):
		return " "
	return (wp["grid"] as String)[y * int(wp["w"]) + x]


## Grid cell (x, y) -> the recipe pattern's cell under the current placement.
static func _pattern_xy(wp: Dictionary, r: Dictionary, x: int, y: int, ox: int, oy: int, rot: int, fx: bool, fy: bool) -> Vector2i:
	var pat: Array = r["pattern"]
	var ph := pat.size()
	var pw := (pat[0] as String).length()
	var rw := pw if rot % 2 == 0 else ph
	var rh := ph if rot % 2 == 0 else pw
	var u := x - ox
	var v := y - oy
	if fx:
		u = rw - 1 - u
	if fy:
		v = rh - 1 - v
	match rot % 4:
		1:
			return Vector2i(v, ph - 1 - u)
		2:
			return Vector2i(pw - 1 - u, ph - 1 - v)
		3:
			return Vector2i(pw - 1 - v, u)
	return Vector2i(u, v)


static func _pattern_char(r: Dictionary, p: Vector2i) -> String:
	var pat: Array = r["pattern"]
	if p.y < 0 or p.y >= pat.size() or p.x < 0 or p.x >= (pat[p.y] as String).length():
		return "."
	return (pat[p.y] as String)[p.x]


## '#' (keep) or '.' (remove) at grid cell (x, y), with the outline placed
## where the player put it.
static func outline(wp: Dictionary, x: int, y: int) -> String:
	var r := recipe_of(wp)
	return _pattern_char(r, _pattern_xy(wp, r, x, y, int(wp.get("ox", 0)), int(wp.get("oy", 0)),
		int(wp.get("rot", 0)), bool(wp.get("fx", false)), bool(wp.get("fy", false))))


## Does the whole outline lie on the stock with this placement?
static func _fits(wp: Dictionary, r: Dictionary, ox: int, oy: int, rot: int, fx: bool, fy: bool) -> bool:
	var pat: Array = r["pattern"]
	var need := 0
	for row in pat:
		need += (row as String).count("#")
	var got := 0
	for y in int(wp["h"]):
		for x in int(wp["w"]):
			if _pattern_char(r, _pattern_xy(wp, r, x, y, ox, oy, rot, fx, fy)) == "#":
				if cell(wp, x, y) != "#":
					return false
				got += 1
	return got == need


## Move, turn or flip the outline before the first strike: "" or why not.
static func orient(wp: Dictionary, op: String) -> String:
	var r := recipe_of(wp)
	if r.is_empty() or r["kind"] != "pattern":
		return "Choose a tool to make first."
	if started(wp):
		return "The outline is fixed once you start striking."
	var ox := int(wp.get("ox", 0))
	var oy := int(wp.get("oy", 0))
	var rot := int(wp.get("rot", 0))
	var fx := bool(wp.get("fx", false))
	var fy := bool(wp.get("fy", false))
	if op in WORLD_OPS or op.begins_with("at:"):
		return _orient_fit(wp, r, op)
	match op:
		"left":
			ox -= 1
		"right":
			ox += 1
		"up":
			oy -= 1
		"down":
			oy += 1
		"turn":
			rot = (rot + 1) % 4
		"flip":
			fx = not fx
		"flip_v":
			fy = not fy
		_:
			return "Unknown move."
	if not _fits(wp, r, ox, oy, rot, fx, fy):
		return "The outline doesn't fit on the material that way."
	wp["ox"] = ox
	wp["oy"] = oy
	wp["rot"] = rot
	wp["fx"] = fx
	wp["fy"] = fy
	return ""


## The world moves (WORLD_OPS, "at:X,Y"): the new turn or mirror, then the
## fitting place nearest the wanted middle. "" or why not.
static func _orient_fit(wp: Dictionary, r: Dictionary, op: String) -> String:
	var rot := int(wp.get("rot", 0))
	var fx := bool(wp.get("fx", false))
	var fy := bool(wp.get("fy", false))
	var mid := outline_middle(wp)
	if op == "turn_fit":
		rot = (rot + 1) % 4
	elif op == "flip_fit":
		fx = not fx
	else:
		var xy := op.substr(3).split(",")
		if xy.size() != 2 or not xy[0].is_valid_int() or not xy[1].is_valid_int():
			return "Unknown move."
		mid = Vector2(int(xy[0]), int(xy[1]))
	var at = _nearest_fit(wp, r, mid, rot, fx, fy)
	if at == null:
		return "The outline doesn't fit on the material that way."
	var o: Vector2i = at
	if o == Vector2i(int(wp.get("ox", 0)), int(wp.get("oy", 0))) and rot == int(wp.get("rot", 0)) and fx == bool(wp.get("fx", false)):
		return "The outline can't go any nearer there."
	wp["ox"] = o.x
	wp["oy"] = o.y
	wp["rot"] = rot
	wp["fx"] = fx
	return ""


## The outline's size on the grid for a turn (rotated width, height).
static func _outline_size(r: Dictionary, rot: int) -> Vector2i:
	var pat: Array = r["pattern"]
	var pw := (pat[0] as String).length()
	var ph := pat.size()
	return Vector2i(pw, ph) if rot % 2 == 0 else Vector2i(ph, pw)


## The middle of the placed outline, in grid cells.
static func outline_middle(wp: Dictionary) -> Vector2:
	var sz := _outline_size(recipe_of(wp), int(wp.get("rot", 0)))
	return Vector2(int(wp.get("ox", 0)) + (sz.x - 1) * 0.5, int(wp.get("oy", 0)) + (sz.y - 1) * 0.5)


## The offset that fits the outline (this turn and mirror) with its middle
## nearest `mid`, or null when it fits nowhere.
static func _nearest_fit(wp: Dictionary, r: Dictionary, mid: Vector2, rot: int, fx: bool, fy: bool) -> Variant:
	var sz := _outline_size(r, rot)
	var best = null
	var best_d := INF
	for oy in range(-sz.y, int(wp["h"]) + 1):
		for ox in range(-sz.x, int(wp["w"]) + 1):
			var d := (Vector2(ox + (sz.x - 1) * 0.5, oy + (sz.y - 1) * 0.5) - mid).length_squared()
			if d < best_d and _fits(wp, r, ox, oy, rot, fx, fy):
				best_d = d
				best = Vector2i(ox, oy)
	return best


static func can_orient(wp: Dictionary, op: String) -> bool:
	var copy := wp.duplicate(true)
	return orient(copy, op) == ""


static func on_edge(wp: Dictionary, x: int, y: int) -> bool:
	for n in NEIGHBOURS:
		if cell(wp, x + n.x, y + n.y) != "#":
			return true
	return false


## Flaws still in the stock (a flaw goes when its cell is struck off).
static func flaws_present(wp: Dictionary) -> Array:
	var out := []
	var g: String = wp.get("grid", "")
	for i in wp.get("flaws", []):
		if int(i) < g.length() and g[int(i)] == "#":
			out.append(int(i))
	return out


static func is_flaw(wp: Dictionary, i: int) -> bool:
	return flaws_present(wp).has(i)


## Flaws that would end up inside the finished tool.
static func flaws_in_outline(wp: Dictionary) -> int:
	var n := 0
	var w := int(wp.get("w", 0))
	for i in flaws_present(wp):
		if outline(wp, i % w, i / w) == "#":
			n += 1
	return n


## Why cell i can't be struck now, or "".
static func refuse_strike(wp: Dictionary, i: int) -> String:
	var r := recipe_of(wp)
	if r.is_empty():
		return "Choose what to make first (E)."
	if r["kind"] != "pattern":
		return "This is worked by holding left click on it."
	if i < 0 or i >= (wp["grid"] as String).length() or (wp["grid"] as String)[i] != "#":
		return "Nothing left there."
	if not on_edge(wp, i % int(wp["w"]), i / int(wp["w"])):
		return "Work from the edge inwards."
	return ""


static func _remove(wp: Dictionary, x: int, y: int) -> bool:
	var i := y * int(wp["w"]) + x
	var g: String = wp["grid"]
	wp["grid"] = g.substr(0, i) + "." + g.substr(i + 1)
	return outline(wp, x, y) == "#"


static func _present_neighbours(wp: Dictionary, x: int, y: int) -> Array:
	var out := []
	for n in NEIGHBOURS:
		if cell(wp, x + n.x, y + n.y) == "#":
			out.append(Vector2i(x + n.x, y + n.y))
	return out


## Neighbours a fracture from (x, y) can take off: flawed ones if there are
## any (the break runs into the flaw), otherwise any present neighbour.
static func _break_pool(wp: Dictionary, x: int, y: int) -> Array:
	var nb := _present_neighbours(wp, x, y)
	var w := int(wp["w"])
	var flawed := nb.filter(func(c: Vector2i): return is_flaw(wp, c.y * w + c.x))
	return flawed if not flawed.is_empty() else nb


## Chance that striking (x, y) also breaks off a neighbouring cell. tool_id:
## the striker; a soft hammer (an antler hammer) names knap.fracture_mult.
static func fracture_at(wp: Dictionary, x: int, y: int, tool_q: float, skill := 0.0, tool_id := "") -> float:
	var r := recipe_of(wp)
	if r.get("tool", "") != "knap" or _present_neighbours(wp, x, y).is_empty():
		return 0.0
	var w := int(wp["w"])
	var near := 1 if is_flaw(wp, y * w + x) else 0
	for c in _present_neighbours(wp, x, y):
		if is_flaw(wp, (c as Vector2i).y * w + (c as Vector2i).x):
			near += 1
	var p := fracture_chance(wp, tool_q) + float(GameData.craft_cfg()["flaw_fracture"]) * near
	return clampf(p * Skills.fracture_mult(skill) * striker_mult(tool_id), 0.0, 0.9)


## The striker's share of the fracture chance: 1 for a hammerstone, less for
## a soft hammer (M4.1 leftovers, Block: antler knaps cleaner flakes).
static func striker_mult(tool_id: String) -> float:
	if tool_id == "":
		return 1.0
	return float(ToolDefs.tool_data(tool_id).get("knap", {}).get("fracture_mult", 1.0))


## What a strike on cell i risks: {"fracture": chance a neighbour breaks off,
## "outline": chance that costs part of the tool, "mistake": the cell itself
## is part of the outline}.
static func strike_risk(wp: Dictionary, i: int, tool_q: float, skill := 0.0, tool_id := "") -> Dictionary:
	var w := int(wp["w"])
	var x := i % w
	var y := i / w
	var p := fracture_at(wp, x, y, tool_q, skill, tool_id)
	var pool := _break_pool(wp, x, y)
	var bad := 0
	for c in pool:
		if outline(wp, (c as Vector2i).x, (c as Vector2i).y) == "#":
			bad += 1
	var frac := float(bad) / float(pool.size()) if not pool.is_empty() else 0.0
	return {"fracture": p, "outline": p * frac, "mistake": outline(wp, x, y) == "#"}


## Strike cell i (already checked with refuse_strike). Returns
## {"mistake": int (0-2), "extra": cell index or -1, "loose": cells of waste
## that fell away with it (see drop_loose), "done", "ruined"}.
static func strike(wp: Dictionary, i: int, tool_q: float, skill := 0.0, tool_id := "") -> Dictionary:
	var r := recipe_of(wp)
	var w := int(wp["w"])
	var x := i % w
	var y := i / w
	var p := fracture_at(wp, x, y, tool_q, skill, tool_id)
	var pool := _break_pool(wp, x, y)
	var mistakes := 0
	if _remove(wp, x, y):
		mistakes += 1
	var extra := -1
	if p > 0.0:
		var rng := RandomNumberGenerator.new()
		rng.seed = int(wp.get("id", 0)) * 92821 + int(wp["strikes"]) * 31 + 7
		if rng.randf() < p:
			pool = pool.filter(func(c: Vector2i): return cell(wp, c.x, c.y) == "#")
			if not pool.is_empty():
				var c: Vector2i = pool[rng.randi() % pool.size()]
				extra = c.y * w + c.x
				if _remove(wp, c.x, c.y):
					mistakes += 1
	var loose := drop_loose(wp)
	wp["strikes"] = int(wp["strikes"]) + 1
	wp["mistakes"] = int(wp["mistakes"]) + mistakes
	var ruined := int(wp["mistakes"]) > int(r.get("max_mistakes", 3))
	return {"mistake": mistakes, "extra": extra, "loose": loose,
		"done": not ruined and remaining(wp) == 0, "ruined": ruined}


## Stock no longer joined (side to side) to any part of the outline falls
## away by itself (Kyle): once a cut runs right round a corner of waste, it
## comes off whole instead of waiting to be struck cell by cell. Returns how
## many cells fell. Waste still joined to the outline stays.
static func drop_loose(wp: Dictionary) -> int:
	var w := int(wp["w"])
	var h := int(wp["h"])
	var g: String = wp["grid"]
	var seen := PackedByteArray()
	seen.resize(w * h)
	var todo: Array[Vector2i] = []
	for y in h:
		for x in w:
			if g[y * w + x] == "#" and outline(wp, x, y) == "#":
				seen[y * w + x] = 1
				todo.append(Vector2i(x, y))
	if todo.is_empty():
		return 0
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for n in NEIGHBOURS:
			var q: Vector2i = c + n
			if q.x < 0 or q.y < 0 or q.x >= w or q.y >= h:
				continue
			var j := q.y * w + q.x
			if seen[j] == 0 and g[j] == "#":
				seen[j] = 1
				todo.append(q)
	var fell := 0
	for i in g.length():
		if g[i] == "#" and seen[i] == 0:
			g = g.substr(0, i) + "." + g.substr(i + 1)
			fell += 1
	if fell > 0:
		wp["grid"] = g
	return fell


## The stone's own fracture chance per strike, before flaws and skill.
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
			if cell(wp, x, y) == "#" and outline(wp, x, y) == ".":
				n += 1
	return n


static func total_to_remove(r: Dictionary) -> int:
	var n := 0
	var rows: Array = GameData.blank(r["blank"])["rows"]
	for y in rows.size():
		for x in (rows[y] as String).length():
			if (rows[y] as String)[x] == "#" and (r["pattern"][y] as String)[x] == ".":
				n += 1
	return n


## Cells struck off so far (salvage counts these).
static func cells_struck(wp: Dictionary) -> int:
	return (wp.get("grid", "") as String).count(".")


## 0..1 progress for the HUD.
static func progress(wp: Dictionary) -> float:
	var r := recipe_of(wp)
	if r.is_empty():
		return 0.0
	if Weaving.is_weave(r):
		return Weaving.progress(wp)
	if Coiling.is_coil(r):
		return Coiling.progress(wp)
	if Smithing.handles(wp):
		return Smithing.progress(wp)
	if is_steps(r):
		var ss := stages(r)
		var total := 0
		var done := 0
		for i in ss.size():
			total += int(ss[i]["hits"])
			if i < int(wp.get("stage", 0)):
				done += int(ss[i]["hits"])
		return float(done + int(wp["hits"])) / float(maxi(total, 1))
	var t := total_to_remove(r)
	return float(t - remaining(wp)) / float(maxi(t, 1))


# --- result ------------------------------------------------------------------

## Labelled process modifiers for the finished piece: [[label, factor], ...].
## The quality preview shows these; mods_for multiplies the same values.
static func mod_lines(wp: Dictionary, tool_id: String, tool_q: float, skill := 0.0) -> Array:
	var r := recipe_of(wp)
	var cfg := GameData.craft_cfg()
	var out := []
	var sf := float(r["surfaces"].get(wp["surface"], 1.0))
	out.append(["Surface: %s" % GameData.surfaces().get(wp["surface"], wp["surface"]).to_lower(), sf])
	var n := int(wp.get("mistakes", 0))
	if n > 0:
		out.append(["%d mistake%s" % [n, "" if n == 1 else "s"], 1.0 - float(cfg["mistake_penalty"]) * n * Skills.mistake_mult(skill)])
	var loose := HandMoves.quality_line(wp, skill)
	if not loose.is_empty():
		out.append(loose)
	var fl := flaws_in_outline(wp) if r["kind"] == "pattern" else 0
	if fl > 0:
		out.append(["%d flaw%s inside the outline" % [fl, "" if fl == 1 else "s"], pow(1.0 - float(cfg["flaw_penalty"]), fl)])
	var tqs: Array = (wp.get("stage_tq", []) as Array).duplicate()
	if r["kind"] == "pattern":
		tqs = []
		if r["tool"] != "" and tool_q >= 0.0 and tool_id != ToolDefs.HAND and tool_ok(r, tool_id):
			tqs.append(tool_q)
	elif current_stage(wp).get("tool", "") != "" and tool_q >= 0.0 and tool_ok(current_stage(wp), tool_id):
		tqs.append(tool_q)
	if not tqs.is_empty():
		var mean := 0.0
		for q in tqs:
			mean += float(q)
		mean /= tqs.size()
		out.append(["Tool quality (%d)" % roundi(mean), lerpf(float(cfg["tool_q0"]), float(cfg["tool_q100"]), clampf(mean, 0.0, 100.0) / 100.0)])
	if wp.has("glued"):
		var gw: String = wp.get("glued_with", "spruce_pitch")
		out.append(["Glued with %s" % ItemDefs.item_name(gw if gw != "" else "spruce_pitch").to_lower(), float(wp["glued"])])
	for b in wp.get("bonuses", []):
		out.append([str(b[0]), float(b[1])])
	if (wp["src"] as Dictionary).has(ButcheryCuts.CUT):
		out.append(ButcheryCuts.cut_line(float(wp["src"][ButcheryCuts.CUT])))
	if skill >= 0.5:
		out.append(["Your %s skill (%d)" % [Skills.kind_name(Skills.kind_of(r)).to_lower(), roundi(skill)], Skills.quality_mod(skill)])
	return out


## Process modifiers for the finished piece.
static func mods_for(wp: Dictionary, tool_id: String, tool_q: float, skill := 0.0) -> Array:
	var mods := []
	for l in mod_lines(wp, tool_id, tool_q, skill):
		mods.append(float(l[1]))
	return mods


## The finished stack. extras: item id -> Array of the stacks taken (stages
## record theirs in the workpiece's "taken"). body_mods: the crafter's state
## (fatigue, cold...) from GameAuthority.craft_mods. skill: 0-100.
static func output_stack(wp: Dictionary, extras: Dictionary, tool_id: String, tool_q: float, body_mods: Array = [], skill := 0.0) -> Dictionary:
	var r := recipe_of(wp)
	if r["kind"] == "repair" and r.has("replace_part"):
		var taken_all: Dictionary = (wp.get("taken", {}) as Dictionary).duplicate()
		for k in extras:
			taken_all[k] = extras[k]
		return replaced(wp["src"], str(r["replace_part"]), taken_all, mods_for(wp, tool_id, tool_q, skill) + body_mods)
	if r["kind"] == "repair":
		return repaired(wp["src"], repair_loss(wp, r, skill))
	var have: Dictionary = (wp.get("taken", {}) as Dictionary).duplicate()
	for k in extras:
		have[k] = extras[k]
	var choices := []
	for p in r["parts"]:
		var src: String = p["from"]
		if src != "input" and not have.has(src):
			src = used_instead(r, src, have)
		var st: Dictionary = wp["src"] if src == "input" else (have.get(src, [{}]) as Array)[0]
		var ch: Dictionary = _choice(st, src == "input", have.get(src, []))
		# A recipe can turn its source into another material (willow shoots
		# give willow bast cord).
		if p.has("material"):
			ch["material"] = p["material"]
			ch["condition"] = p.get("condition", ch.get("condition", ""))
		elif p.has("condition"):
			ch["condition"] = p["condition"]   # a scraped pelt is still the same hide
		if src == "input" and wp.has("metal_condition") and GameData.material(str(ch.get("material", ""))).get("category", "") == "metal":
			ch["condition"] = wp["metal_condition"]   # hammered hard, or brittle (ColdWork)
		choices.append(ch)
	var out := Quality.make_stack(r["output"], int(r.get("count", 1)), choices, mods_for(wp, tool_id, tool_q, skill) + body_mods)
	if r.has("state"):
		(out["state"] as Dictionary).merge(r["state"], true)   # a snare tied from twine keeps its plies (Cords)
	if (wp["src"] as Dictionary).has("tin"):
		out["tin"] = wp["src"]["tin"]   # forged bronze keeps its tin share (Smelting.tin_in, question 3467)
	if (wp["src"] as Dictionary).has("arsenic"):
		out["arsenic"] = wp["src"]["arsenic"]
	if (wp["src"] as Dictionary).has(ButcheryCuts.CUT) and ButcheryCuts.keeps_cut(out):
		out[ButcheryCuts.CUT] = wp["src"][ButcheryCuts.CUT]
	return out


## The item that went in for the part `src`, where a stage takes something else
## instead ("alt": copper wire for cordage, elk rawhide for red deer): what
## the piece is made of is what was used. `src` itself when nothing did.
static func used_instead(r: Dictionary, src: String, have: Dictionary) -> String:
	for sg: Dictionary in stages(r):
		var uses: Dictionary = sg.get("uses", {})
		if not uses.has(src):
			continue
		for alt: Dictionary in sg.get("alt", []):
			for k: String in alt.get("uses", {}):
				if not uses.has(k) and not (have.get(k, []) as Array).is_empty():
					return k
	return src


## A tool with one part swapped for a new one (a stone knife's flake): the
## part with that role takes the new stack's material, condition and quality,
## the rest keep theirs; quality is worked out again and durability is full.
static func replaced(st: Dictionary, role: String, taken: Dictionary, mods: Array) -> Dictionary:
	var choices := []
	var parts: Array = st.get("state", {}).get("parts", [])
	for p in parts:
		var ch := {"material": p["material"], "condition": p["condition"], "q": float(p["q"])}
		if p["role"] == role:
			for k in taken:
				var got: Array = taken[k]
				if not got.is_empty():
					ch = _choice(got[0], false, got)
					break
		choices.append(ch)
	var out := Quality.make_stack(st["item"], 1, choices, mods)
	if bool(st.get("hardened", false)):
		out["hardened"] = true
		Durability.init(out)
	return out


## The share of its quality a re-edged tool loses: the recipe's, and a little
## more for each place of the edge left uneven (HandMoves, question 109103).
static func repair_loss(wp: Dictionary, r: Dictionary, skill: float) -> float:
	var rough := HandMoves.quality_line(wp, skill)
	return 1.0 - (1.0 - float(r["quality_loss"])) * (1.0 if rough.is_empty() else float(rough[1]))


## A re-edged tool: full durability for its new quality, quality x(1 - loss).
static func repaired(st: Dictionary, loss: float) -> Dictionary:
	var out := st.duplicate(true)
	out["count"] = 1
	out["q"] = maxf(1.0, float(st["q"]) * (1.0 - loss))
	out.erase("wear_acc")
	out.erase("hardened")   # a fresh point is carved past the fire-hardened wood
	out.erase("harden_h")
	Durability.init(out)
	return out


## Quality preview: {"stack", "lines": [[label, factor]], "base", "mod",
## "ceiling", "limited", "final"} as if finished now.
static func preview(wp: Dictionary, tool_id: String, tool_q: float, body_mods: Array = [], skill := 0.0) -> Dictionary:
	var r := recipe_of(wp)
	if r.is_empty():
		return {}
	var st := output_stack(wp, {}, tool_id, tool_q, body_mods, skill)
	if r["kind"] == "repair":
		var rough := HandMoves.quality_line(wp, skill)
		return {"stack": st, "lines": [] if rough.is_empty() else [rough], "base": float(wp["src"]["q"]), "mod": 1.0 - repair_loss(wp, r, skill),
			"ceiling": 100.0, "limited": false, "final": float(st["q"])}
	var parts := []
	for p in st.get("state", {}).get("parts", []):
		parts.append({"q": p["q"], "weight": p["weight"]})
	var lines := mod_lines(wp, tool_id, tool_q, skill)
	for b in body_mods:
		lines.append(["Your state", float(b)])
	var calc := Quality.compute(parts, mods_for(wp, tool_id, tool_q, skill) + body_mods, GameData.item(r["output"]).get("stage", ""))
	return {"stack": st, "lines": lines, "base": calc["base"], "mod": calc["mod"], "ceiling": calc["ceiling"],
		"limited": calc["limited_by_stage"], "final": calc["final"]}


## What a ruined piece leaves: flakes for the work done, and a core if
## enough stone is left (data: recipes.json "salvage").
static func salvage_stacks(wp: Dictionary) -> Array:
	if Weaving.is_weave(recipe_of(wp)) or Coiling.is_coil(recipe_of(wp)):
		return [(wp["src"] as Dictionary).duplicate(true)]   # unpicked, or the clay kneaded back: the stock comes back
	var sv := GameData.salvage(wp["src"]["item"])
	if sv.is_empty():
		return []
	var choice := _choice(wp["src"], true, [])
	var out := []
	var flakes := mini(int(sv.get("max_flakes", 3)), cells_struck(wp) / int(sv["cells_per_flake"]))
	if flakes > 0:
		out.append(Quality.make_stack(sv["flake"], flakes, [choice]))
	if sv.has("core") and (wp.get("grid", "") as String).count("#") >= int(sv.get("core_min_cells", 16)):
		out.append(Quality.make_stack(sv["core"], 1, [choice]))
	return out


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


static func _uses_text(uses: Dictionary) -> String:
	var parts := PackedStringArray()
	for k in uses:
		parts.append("%d %s" % [int(uses[k]), ItemDefs.item_name(k).to_lower()])
	return ", ".join(parts)


## Player-facing lines for the panel and inspect.
static func describe(wp: Dictionary) -> PackedStringArray:
	var lines := PackedStringArray()
	lines.append("%s on %s" % [Inventory.label(wp["src"]), GameData.surfaces().get(wp["surface"], wp["surface"]).to_lower()])
	var r := recipe_of(wp)
	if r.is_empty():
		lines.append("Nothing chosen yet.")
		return lines
	lines.append("Making: %s" % r["name"])
	if Weaving.is_weave(r):
		lines.append(Weaving.describe_line(wp))
	if Coiling.is_coil(r):
		lines.append(Coiling.describe_line(wp))
	if r["kind"] == "pattern":
		lines.append("%d of %d cells left to remove.  Mistakes %d (more than %d ruins it)." % [remaining(wp), total_to_remove(r),
			int(wp["mistakes"]), int(r.get("max_mistakes", 3))])
		var fl := flaws_present(wp).size()
		if fl > 0:
			lines.append("Flaws: %d in the material, %d inside the outline." % [fl, flaws_in_outline(wp)])
		lines.append("Needs %s.  Surface %s." % [tool_word(r), Percent.of(float(r["surfaces"].get(wp["surface"], 1.0)))])
		return lines
	var ss := stages(r)
	var cur := int(wp.get("stage", 0))
	for i in ss.size():
		var sg: Dictionary = ss[i]
		var mark := "done" if i < cur else ("%d / %d" % [int(wp["hits"]), int(sg["hits"])] if i == cur else "")
		var extra := "" if sg.get("uses", {}).is_empty() else ", uses %s" % _uses_text(sg["uses"])
		lines.append("%s%d. %s (%s%s)%s" % ["> " if i == cur else "   ", i + 1, sg["verb"], tool_word(sg), extra,
			"  " + mark if mark != "" else ""])
	if r["kind"] == "repair":
		var st: Dictionary = wp["src"]
		lines.append("Edge now %d%%. Re-edged it comes back at full, quality %d -> %d." % [roundi(100.0 * maxf(Durability.fraction(st), 0.0)),
			roundi(float(st["q"])), roundi(float(st["q"]) * (1.0 - float(r["quality_loss"])))])
	lines.append("Surface %s." % Percent.of(float(r["surfaces"].get(wp["surface"], 1.0))))
	return lines
