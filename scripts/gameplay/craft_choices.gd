class_name CraftChoices
extends RefCounted
## What a workpiece offers to make, and in what order (asked for by Block,
## 2026-12-19, "make crafting choices quicker"). One place for every list
## that picks a recipe (the crafting panel, the in-world pick list), so they
## all agree:
## - the held tool and the stock narrow the list: with a cutting tool in hand
##   a stick offers what starts with carving (and what needs only hands); the
##   rest is one "show all" away (`visible_entries`);
## - what can be made right now comes first; what lacks parts, a tool, the
##   right surface or dry wood comes last, greyed, saying what is missing;
## - each of the two runs earliest first: in order of when it can be made, by
##   the making steps from bare hands (`CraftOrder`; Block, 2026-12-25);
## - the last thing the player chose from this stock is remembered (player
##   dict "craft_last", by stock item id) and comes first, and laying the same
##   stock again chooses it straight away (Workpieces.place);
## - a long list opens on goal tiles (Tools, Hunting and traps, ...) and shows a
##   short list inside the goal picked (`goal_tiles`; Block, 2026-12-26);
## - long lists get headings for those runs ("Can make now", "Missing
##   something"), and a few typed letters filter them by name or group
##   (data/recipes.json "choices");
## - `likely` names the craft the crosshair suggests for stock in hand or an
##   unchosen workpiece.
## Static and UI-free: it reads the authority, never changes it, except
## `remember`, which Workpieces calls after a choice went through.

const LAST_KEY := "craft_last"
const MISSING_GROUP := "Missing something"
const CHOSEN_GROUP := "Making now"
const LAST_GROUP := "Last time"
const READY_GROUP := "Can make now"


static func cfg() -> Dictionary:
	return GameData.craft_choices()


## The heading a recipe is listed under: an override in the data, otherwise
## worked out from what it makes.
static func group_of(rid: String) -> String:
	var over: Dictionary = cfg().get("group_of", {})
	if over.has(rid):
		return str(over[rid])
	var r := GameData.recipe(rid)
	if r.get("kind", "") == "repair":
		return "Repair"
	var oid := str(r.get("output", ""))
	var it := GameData.item(oid)
	var tool: Dictionary = it.get("tool", {})
	if it.has("greenware"):
		return "Pottery"
	if it.has("tinder") or it.has("light") or tool.has("ignite") or bool(r.get("dry_wood", false)):
		return "Fire and light"
	if it.has("places_shape") or it.has("roof_cover"):
		return "Building"
	if Traps.is_trap_item(oid) or str(it.get("category", "")) == "ammo" or tool.has("shoot") or tool.has("throw") \
			or str(it.get("form", "")) == "spear_thrower":
		return "Hunting and traps"
	match str(it.get("category", "")):
		"tool":
			return "Tools"
		"container":
			return "Containers"
		"clothing":
			return "Clothing"
	if it.has("holds_water_l") or it.has("vessel") or it.has("bowl") or it.has("pouch") or it.has("container"):
		return "Containers"
	if it.has("wear"):
		return "Clothing"
	if str(it.get("category", "")) == "part":
		return "Parts"
	return "Materials"


static func _group_rank(g: String) -> int:
	var order: Array = cfg().get("groups", [])
	var i := order.find(g)
	return i if i >= 0 else order.size()


## The work that starts a recipe: the pattern itself, or its first stage.
static func first_work(r: Dictionary) -> Dictionary:
	if r.is_empty():
		return {}
	if not Crafting.is_steps(r):
		return r
	var ss := Crafting.stages(r)
	return ss[0] if not ss.is_empty() else {}


## Does the held tool start this recipe? Work by hand fits anything held.
static func fits_held(r: Dictionary, tool_id: String) -> bool:
	var fw := first_work(r)
	if str(fw.get("tool", "")) == "":
		return true
	return tool_id != ToolDefs.HAND and Crafting.tool_ok(fw, tool_id)


## Every crafting action the recipe needs a tool for (optional stages left
## out): [work dict, ...], one per distinct action and form.
static func tools_needed(r: Dictionary) -> Array:
	var out := []
	var seen := {}
	var works: Array = Crafting.stages(r) if Crafting.is_steps(r) else [r]
	for sg in works:
		if bool(sg.get("optional", false)) or str(sg.get("tool", "")) == "":
			continue
		var k := str(sg["tool"]) + "/" + str(sg.get("form", "")) + "/" + str(sg.get("edge", ""))
		if not seen.has(k):
			seen[k] = true
			out.append(sg)
	return out


## What the player carries, counted once per list: item id -> count (the
## inventory's own count, which leaves the off-hand out).
static func carried(a: GameAuthority, pid: int) -> Dictionary:
	var out := {}
	for pair in Inventory.stacks(a.inventory(pid)):
		var k := str(pair[1]["item"])
		out[k] = int(out.get(k, 0)) + int(pair[1]["count"])
	return out


## Is there a carried item (anywhere in the inventory) that does this work?
static func carries_tool(a: GameAuthority, pid: int, work: Dictionary, have := {}) -> bool:
	if have.is_empty():
		have = carried(a, pid)
	for k in have:
		if Crafting.tool_ok(work, str(k)):
			return true
	return false


## The parts `uses` lacks from what is carried, worded like
## Workpieces.missing ("1 more cordage").
static func _parts_missing(uses: Dictionary, have: Dictionary) -> String:
	var miss := PackedStringArray()
	for k in uses:
		var n := int(have.get(k, 0))
		if n < int(uses[k]):
			miss.append("%d more %s" % [int(uses[k]) - n, ItemDefs.item_name(str(k)).to_lower()])
	return ", ".join(miss)


## What stops this recipe being made from this workpiece now, or "": the
## surface, dry wood, a sharp edge to re-edge, parts and tools not carried.
## `have`: carried(), when a whole list is being worked out.
static func missing_text(a: GameAuthority, pid: int, e: Dictionary, rid: String, have := {}) -> String:
	if have.is_empty():
		have = carried(a, pid)
	var r := GameData.recipe(rid)
	var src: Dictionary = e["src"]
	var surf := str(e.get("surface", ""))
	var bits := PackedStringArray()
	if surf != "" and not (r.get("surfaces", {}) as Dictionary).has(surf):
		var where := PackedStringArray()
		for s in r.get("surfaces", {}):
			where.append(str(GameData.surfaces().get(s, s)).to_lower())
		return "made on %s" % " or ".join(where)
	if HandAssembly.hands_only(r):
		return HandAssembly.ground_short(r)   # joined in the hands (Block, 2026-12-26)
	var soft := Crafting.stone_refusal(r, src)
	if soft != "":
		return soft.trim_suffix(".").to_lower()   # too soft a stone (Block, 2026-12-25)
	if r.get("kind", "") == "repair" and Durability.fraction(src) >= 0.999:
		return "still sharp: nothing to re-edge"
	var dry := bool(r.get("dry_wood", false))
	if dry and not Fires.stack_dry(src):
		bits.append("dry %s" % ItemDefs.item_name(str(src["item"])).to_lower())
	var uses := Crafting.all_uses(r, Workpieces.glue_carried(a, pid, r))   # glued, a flake's handle needs no binding (Block, 2026-12-25)
	var parts := Workpieces.missing(a, pid, uses, dry) if dry else _parts_missing(uses, have)
	if parts != "":
		bits.append(parts)
	for w in tools_needed(r):
		if not carries_tool(a, pid, w, have):
			bits.append(Crafting.tool_word(w).get_slice(" (", 0))
	return ", ".join(bits)


## Can the recipe be chosen for this piece at all (Crafting.choose's own
## rules: not once other work started, the right surface, a worn edge to
## re-edge, dry wood)? Missing parts and tools don't stop a choice: they can
## be fetched while the piece waits (open question 831).
static func choosable(e: Dictionary, rid: String) -> bool:
	var r := GameData.recipe(rid)
	if Crafting.started(e) and str(e.get("recipe", "")) != rid:
		return false
	if HandAssembly.hands_only(r):
		return false   # joined in the hands (Block, 2026-12-26)
	if not (r.get("surfaces", {}) as Dictionary).has(str(e.get("surface", ""))):
		return false
	if r.get("kind", "") == "repair" and Durability.fraction(e["src"]) >= 0.999:
		return false
	return not (bool(r.get("dry_wood", false)) and not Fires.stack_dry(e["src"]))


## The recipe last chosen from this stock item, or "".
static func last_pick(a: GameAuthority, pid: int, item_id: String) -> String:
	var lp: Dictionary = a.players.get(pid, {}).get(LAST_KEY, {})
	return str(lp.get(item_id, ""))


## Remember a choice (Workpieces.choose calls this once it went through).
static func remember(a: GameAuthority, pid: int, item_id: String, rid: String) -> void:
	if not a.players.has(pid):
		return
	var p: Dictionary = a.players[pid]
	if not p.has(LAST_KEY):
		p[LAST_KEY] = {}
	(p[LAST_KEY] as Dictionary)[item_id] = rid


## Every recipe the workpiece's stock can become, as rows in display order:
## {rid, name, group, kind, ready, why, fits_held, last, chosen, locked,
## choosable, step, output}.
## Ready ones first (the remembered pick at the very top), then the rest,
## each earliest first (`step`, CraftOrder). `locked`: work has started on
## another recipe.
static func entries(a: GameAuthority, pid: int, e: Dictionary, ready_only := false) -> Array:
	if e.is_empty():
		return []
	var item := str(e["src"]["item"])
	var tool_id: String = a.held_tool(pid)[0]
	var last := last_pick(a, pid, item)
	var started := Crafting.started(e)
	var cur := str(e.get("recipe", ""))
	var have := carried(a, pid)
	var out := []
	var n := 0
	for rid in GameData.recipes_for_input(item):
		var r := GameData.recipe(rid)
		if not Crafting.metal_ok(r, e["src"]) or StoneStriking.is_struck(rid):
			continue   # copper sheet doesn't offer the bronze saw (question 3469); struck in the hand
		var why := missing_text(a, pid, e, rid, have)
		# The crosshair never shows unavailable rows. Keep their original
		# positions for the data-order tie break without building them.
		if ready_only and why != "":
			n += 1
			continue
		out.append({"rid": rid, "name": str(r["name"]), "group": group_of(rid), "kind": str(r["kind"]),
			"ready": why == "", "why": why, "fits_held": fits_held(r, tool_id), "last": rid == last,
			"chosen": rid == cur, "locked": started and rid != cur, "choosable": choosable(e, rid), "order": n,
			"step": CraftOrder.recipe_step(rid), "stage": CraftOrder.stage_rank(str(r.get("output", ""))),
			"output": str(r.get("output", ""))})
		n += 1
	out.sort_custom(_before)
	return out


## Where a row is listed: what is being made, the remembered pick, "Can
## make now", or "Missing something".
static func shown_group(x: Dictionary) -> String:
	if bool(x["chosen"]):
		return CHOSEN_GROUP
	if not bool(x["ready"]):
		return MISSING_GROUP
	if bool(x["last"]):
		return LAST_GROUP
	return READY_GROUP


static func _rank(x: Dictionary) -> int:
	match shown_group(x):
		CHOSEN_GROUP:
			return -2
		LAST_GROUP:
			return -1
		MISSING_GROUP:
			return 1
	return 0


## In order of when it can be made (Block, 2026-12-25): fewer making steps
## from bare hands first, then the rougher stage (improvised, basic,
## refined), then the group, then the data's own order.
static func _before(x: Dictionary, y: Dictionary) -> bool:
	var rx := _rank(x)
	var ry := _rank(y)
	if rx != ry:
		return rx < ry
	if int(x["step"]) != int(y["step"]):
		return int(x["step"]) < int(y["step"])
	if int(x["stage"]) != int(y["stage"]):
		return int(x["stage"]) < int(y["stage"])
	if _group_rank(str(x["group"])) != _group_rank(str(y["group"])):
		return _group_rank(str(x["group"])) < _group_rank(str(y["group"]))
	return int(x["order"]) < int(y["order"])


## Does a typed filter match this row? Every word must start a word of the
## recipe's name or group ("sp sh" finds "Spear shaft").
static func matches(x: Dictionary, filter: String) -> bool:
	var f := filter.strip_edges().to_lower()
	if f == "":
		return true
	var words := (str(x["name"]) + " " + str(x["group"])).to_lower().replace("(", " ").replace(",", " ").replace("-", " ").split(" ", false)
	for q in f.split(" ", false):
		var hit := false
		for w in words:
			if (w as String).begins_with(q):
				hit = true
				break
		if not hit:
			return false
	return true


## The rows to show: filtered by typed letters, or else by the held tool
## (unless `show_all`, nothing fits, or the hand is empty). Returns
## {"rows": [...], "hidden": n} where rows mix entries with heading rows
## {"heading": name} once the list is long (data "group_min").
static func visible_entries(all: Array, tool_id: String, filter := "", show_all := false) -> Dictionary:
	var shown := []
	var hidden := 0
	var typed := filter.strip_edges() != ""
	var any_fit := false
	for x in all:
		if bool(x["fits_held"]) and bool(x["ready"]):
			any_fit = true
	var narrow := not typed and not show_all and any_fit and tool_id != ToolDefs.HAND
	for x in all:
		if typed and not matches(x, filter):
			continue
		if narrow and not bool(x["fits_held"]) and not bool(x["chosen"]):
			hidden += 1
			continue
		shown.append(x)
	var rows := []
	var headings := shown.size() >= int(cfg().get("group_min", 8))
	var some_ready := shown.any(func(x): return shown_group(x) != MISSING_GROUP)
	var last_group := ""
	for x in shown:
		var g := shown_group(x)
		# Headings on a long list; on a short one only the line above what
		# can't be made yet (and none when nothing can).
		if g != last_group and (headings or (g == MISSING_GROUP and some_ready)):
			rows.append({"heading": g})
		last_group = g
		rows.append(x)
	return {"rows": rows, "hidden": hidden}


## The goal a recipe belongs to: its group, as the goal tiles name it.
static func goal_of(x: Dictionary) -> String:
	return str(x["group"])


## The entries that belong to one goal ("" for everything), order kept.
static func in_goal(all: Array, goal: String) -> Array:
	if goal == "":
		return all
	return all.filter(func(x): return goal_of(x) == goal)


## Goal tiles for a long list (Block, 2026-12-26, card "A: Pick a goal first":
## the pick list "needs a more user friendly way to pick what to craft",
## since any one order only suits one point in progression): one per goal
## that has rows, in the data's group order, then "Everything", as
## [{goal, ready, later, names, out}]. `ready` and `later` count the rows the
## goal's own list would show (the held tool narrows each goal by itself, as
## `visible_entries` does), `names` are the first few things it can make now,
## `out` is the item whose picture stands for the goal (the earliest
## ready one, else the earliest). Empty when a short list needs no tiles
## (under data "goal_min" rows or only one goal), or when work has started
## on one recipe: the whole list is then shown at once, as before.
static func goal_tiles(all: Array, tool_id: String, show_all := false) -> Array:
	var min_rows := int(cfg().get("goal_min", 9))
	if all.size() < min_rows or all.any(func(x): return bool(x["chosen"])):
		return []
	var names := []
	for x in all:
		var g := goal_of(x)
		if not names.has(g):
			names.append(g)
	if names.size() < 2:
		return []
	names.sort_custom(func(a, b): return _group_rank(a) < _group_rank(b))
	var out := []
	for g in names:
		out.append(_tile(in_goal(all, g), g, tool_id, show_all))
	out.append(_tile(all, "", tool_id, show_all))
	return out


static func _tile(part: Array, goal: String, tool_id: String, show_all: bool) -> Dictionary:
	var shown: Array = visible_entries(part, tool_id, "", show_all)["rows"].filter(func(x): return not x.has("heading"))
	var ready := 0
	var first_ready := {}
	var first := {}
	var names := []
	for x in shown:
		if first.is_empty():
			first = x
		if bool(x["ready"]):
			ready += 1
			if first_ready.is_empty():
				first_ready = x
			if names.size() < 3:
				names.append(str(x["name"]))
	var pic: Dictionary = first_ready if not first_ready.is_empty() else first
	return {"goal": goal, "ready": ready, "later": shown.size() - ready, "names": names,
		"out": str(pic.get("output", "")) if not pic.is_empty() else ""}


## The goal tile to highlight when the tiles open: the recipe being worked,
## else the last pick, else the first ready one's goal; "" when nothing is
## offered.
static func start_goal(all: Array) -> String:
	for key in ["chosen", "last"]:
		for x in all:
			if bool(x[key]):
				return goal_of(x)
	for x in all:
		if bool(x["ready"]):
			return goal_of(x)
	return ""


## Should the list offer a typed filter? (A stick's 20-odd recipes do.)
static func wants_filter(all: Array) -> bool:
	return all.size() >= int(cfg().get("filter_min", 12))


## The craft to suggest for this stock (in hand, or an unchosen workpiece):
## the remembered pick if it can be made, otherwise the first ready recipe
## of the field guide's early loop, otherwise the first ready one that makes
## something not already carried and that the held tool starts, otherwise
## the first ready one. "" when nothing can be made now.
static func likely(a: GameAuthority, pid: int, e: Dictionary) -> String:
	if e.is_empty():
		return ""
	# A ready remembered choice always wins. Apply the same input, metal
	# and readiness checks as entries before skipping the rest of the list.
	var item := str(e["src"]["item"])
	var last := last_pick(a, pid, item)
	if last != "" and GameData.recipes_for_input(item).has(last):
		if Crafting.metal_ok(GameData.recipe(last), e["src"]) and missing_text(a, pid, e, last) == "":
			return last
	var ready := entries(a, pid, e, true)
	if ready.is_empty():
		return ""
	var rids := ready.map(func(x): return str(x["rid"]))
	for rid in GuideBook.early_recipes():
		if rids.has(rid) and a.count_item(pid, str(GameData.recipe(rid).get("output", ""))) == 0:
			return rid
	for x in ready:
		if bool(x["fits_held"]) and a.count_item(pid, str(GameData.recipe(str(x["rid"])).get("output", ""))) == 0:
			return str(x["rid"])
	return str(ready[0]["rid"])


## `likely` for a stack in hand, laid where the player aims: a stand-in
## workpiece on that surface ("ground" when it isn't known).
static func likely_for_stack(a: GameAuthority, pid: int, st: Dictionary, surface := "ground") -> String:
	return likely(a, pid, Crafting.make_workpiece(st, Vector3.ZERO, surface))
