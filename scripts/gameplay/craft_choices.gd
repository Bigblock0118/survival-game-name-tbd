class_name CraftChoices
extends RefCounted
## What a workpiece offers to make, and in what order (asked for by Block,
## 2026-12-19, "make crafting choices quicker"). One place for every list
## that picks a recipe (the crafting panel, the in-world pick list), so they
## all agree:
## - everything the stock can become is listed, earliest first, by the making
##   steps from bare hands (`CraftOrder`; Block, 2026-12-25). What can be made
##   right now is marked ready; what lacks parts, a tool, the right surface or
##   dry wood keeps its place, greyed, saying what is missing (Block,
##   2026-12-28: "by CraftOrder progression first (with Ready badges)");
## - what the held tool starts comes to the top and is marked, and nothing is
##   hidden for it (Block, 2026-12-28; before, it hid the rest);
## - the last thing the player chose from this stock is remembered (player
##   dict "craft_last", by stock item id) and comes first, and laying the same
##   stock again chooses it straight away (Workpieces.place);
## - a long list opens on goal tiles (Tools, Hunting and traps, ...) and shows a
##   short list inside the goal picked (`goal_tiles`; Block, 2026-12-26);
## - a few typed letters find a recipe by name or group in a list of more than
##   ten (`filtered`, `wants_filter`; data/recipes.json "choices");
## - `likely` names the craft the crosshair suggests for stock in hand or an
##   unchosen workpiece.
## Static and UI-free: it reads the authority, never changes it, except
## `remember`, which Workpieces calls after a choice went through.

const LAST_KEY := "craft_last"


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


## Does the recipe start with work the held tool is for (not work by hand)?
static func started_by(r: Dictionary, tool_id: String) -> bool:
	return str(first_work(r).get("tool", "")) != "" and fits_held(r, tool_id)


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


## What the recipe takes besides the piece itself, with how many are carried:
## [{"item", "need", "have", "dry", "liquid"}, ...] in the recipe's own order.
## One place for the pick list's "Takes:" strip and `missing_text`, so both
## count as the work itself does: liquid honey in a jar is a part, a recipe
## that needs dry wood counts only dry wood, a stage with alternatives shows
## the one carried, and a binding glue makes needless is left out once glue is
## carried. What lies in piles beside the player counts too, as "near" of
## "have" (NearPiles). `have` and `near`: carried() and NearPiles.tally(),
## when a whole list is being worked out.
static func needs(a: GameAuthority, pid: int, rid: String, have := {}, near: Variant = null) -> Array:
	var r := GameData.recipe(rid)
	if r.is_empty():
		return []
	if have.is_empty():
		have = carried(a, pid)
	var uses := {}
	if Crafting.is_steps(r):
		var glued := Workpieces.glue_carried(a, pid, r)   # glued, a flake's handle needs no binding (Block, 2026-12-25)
		for sg in Crafting.stages(r):
			if bool(sg.get("optional", false)) or (glued and bool(sg.get("unless_glued", false))):
				continue
			var su: Dictionary = Workpieces.stage_variant(a, pid, sg).get("uses", {})
			for k in su:
				uses[k] = int(uses.get(k, 0)) + int(su[k])
	else:
		uses = Crafting.all_uses(r)
	var dry := bool(r.get("dry_wood", false))
	if dry or near == null:
		near = {} if uses.is_empty() else NearPiles.tally(a, pid, dry)
	var out := []
	for k: String in uses:
		var n := int(have.get(k, 0))
		var liquid := LiquidUses.is_use(k)
		if liquid:
			n = LiquidUses.count(a, pid, k)
		elif dry:
			n = Workpieces._count_dry(a, pid, k)
		var by := 0 if liquid else mini(maxi(0, int(uses[k]) - n), int(near.get(k, 0)))   # only what is still lacking comes from a pile
		out.append({"item": k, "need": int(uses[k]), "have": n + by, "near": by, "dry": dry and not liquid and Workpieces._is_wood(k), "liquid": liquid})
	return out


## A part's name as `needs` lists it: "Dry stick", "Honey (poured from a container)".
static func need_name(n: Dictionary) -> String:
	if bool(n["liquid"]):
		var ln := LiquidUses.name_of(str(n["item"]))
		return "%s (poured from a container)" % (ln.left(1).to_upper() + ln.substr(1))
	var nm := ItemDefs.item_name(str(n["item"]))
	return "Dry %s" % nm.to_lower() if bool(n["dry"]) else nm


## The parts lacking from a `needs` list, worded like Workpieces.missing
## ("1 more cordage").
static func _parts_missing(list: Array) -> String:
	var miss := PackedStringArray()
	for n in list:
		if int(n["have"]) < int(n["need"]):
			miss.append("%d more %s" % [int(n["need"]) - int(n["have"]), need_name(n).to_lower()])
	return ", ".join(miss)


## What stops this recipe being made from this workpiece now, or "": the
## surface, dry wood, a sharp edge to re-edge, parts and tools not carried.
## `have` and `near` as for `needs`, when a whole list is being worked out.
static func missing_text(a: GameAuthority, pid: int, e: Dictionary, rid: String, have := {}, near: Variant = null) -> String:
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
	var parts := _parts_missing(needs(a, pid, rid, have, near))
	if parts != "":
		bits.append(parts)
	for w in tools_needed(r):
		if not carries_tool(a, pid, w, have):
			bits.append(Crafting.tool_word(w).get_slice(" (", 0))
	return ", ".join(bits)


## Can the recipe be chosen for this piece at all (Crafting.choose's own
## rules: not once other work started, the right surface, stone hard enough, a
## worn edge to re-edge, dry wood)? Missing parts and tools don't stop a choice: they can
## be fetched while the piece waits (open question 831).
static func choosable(e: Dictionary, rid: String) -> bool:
	var r := GameData.recipe(rid)
	if Crafting.started(e) and str(e.get("recipe", "")) != rid:
		return false
	if HandAssembly.hands_only(r):
		return false   # joined in the hands (Block, 2026-12-26)
	if not (r.get("surfaces", {}) as Dictionary).has(str(e.get("surface", ""))):
		return false
	if Crafting.stone_refusal(r, e["src"]) != "":
		return false   # too soft a stone (Block, 2026-12-25)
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
## {rid, name, group, kind, ready, why, fits_held, by_tool, last, chosen,
## locked, choosable, step, output}. What is being made first, then the
## remembered pick, then what the held tool starts (`by_tool`), then the rest,
## each earliest first (`step`, CraftOrder; Block, 2026-12-28). `locked`: work
## has started on another recipe.
static func entries(a: GameAuthority, pid: int, e: Dictionary, ready_only := false) -> Array:
	if e.is_empty():
		return []
	var item := str(e["src"]["item"])
	var tool_id: String = a.held_tool(pid)[0]
	var last := last_pick(a, pid, item)
	var started := Crafting.started(e)
	var cur := str(e.get("recipe", ""))
	var have := carried(a, pid)
	var near := NearPiles.tally(a, pid)
	var out := []
	var n := 0
	for rid in GameData.recipes_for_input(item):
		var r := GameData.recipe(rid)
		if not Crafting.metal_ok(r, e["src"]) or StoneStriking.is_struck(rid):
			continue   # copper sheet doesn't offer the bronze saw (question 3469); struck in the hand
		var why := missing_text(a, pid, e, rid, have, near)
		# The crosshair never shows unavailable rows. Keep their original
		# positions for the data-order tie break without building them.
		if ready_only and why != "":
			n += 1
			continue
		var can := choosable(e, rid)
		out.append({"rid": rid, "name": str(r["name"]), "group": group_of(rid), "kind": str(r["kind"]),
			"ready": why == "", "why": why, "fits_held": fits_held(r, tool_id), "by_tool": can and started_by(r, tool_id), "last": rid == last,
			"chosen": rid == cur, "locked": started and rid != cur, "choosable": can, "order": n,
			"step": CraftOrder.recipe_step(rid), "stage": CraftOrder.stage_rank(str(r.get("output", ""))),
			"output": str(r.get("output", ""))})
		n += 1
	out.sort_custom(_before)
	return out


## The runs of a list: what is being made, the remembered pick, what the held
## tool starts, the rest.
static func _rank(x: Dictionary) -> int:
	if bool(x["chosen"]):
		return 0
	if bool(x["last"]):
		return 1
	return 2 if bool(x["by_tool"]) else 3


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


## The entries typed letters find, over every goal, order kept (all of them
## when nothing is typed).
static func filtered(all: Array, text: String) -> Array:
	return all.filter(func(x): return matches(x, text))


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
## [{goal, ready, later, names, out}]. `ready` and `later` count the goal's
## rows, `names` are the first few things it can make now, `out` is the item
## whose picture stands for the goal (the first ready one, else the first).
## They stay after a first craft, when laying the stock again has already set
## it to the last pick (Block, 2026-12-28: "Keep Goal Tiles visible after
## first craft"). Empty when a short list needs no tiles (under data
## "goal_min" rows or only one goal), or once work has started on one recipe:
## the whole list is then shown at once.
static func goal_tiles(all: Array) -> Array:
	var min_rows := int(cfg().get("goal_min", 9))
	if all.size() < min_rows or all.any(func(x): return bool(x["locked"])):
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
		out.append(_tile(in_goal(all, g), g))
	out.append(_tile(all, ""))
	return out


static func _tile(part: Array, goal: String) -> Dictionary:
	var ready := 0
	var pic := {}
	var names := []
	for x in part:
		if bool(x["ready"]):
			if ready == 0:
				pic = x
			ready += 1
			if names.size() < 3:
				names.append(str(x["name"]))
	if pic.is_empty() and not part.is_empty():
		pic = part[0]
	return {"goal": goal, "ready": ready, "later": part.size() - ready, "names": names, "out": str(pic.get("output", ""))}


## The remembered pick's own row ({} for none, or none this piece can become):
## the quick pick pinned above the goal tiles (Block, 2026-12-28).
static func last_entry(all: Array) -> Dictionary:
	for x in all:
		if bool(x["last"]):
			return x
	return {}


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


## Should the list offer a search box? Over ten recipes do (Block, 2026-12-28).
static func wants_filter(all: Array) -> bool:
	return all.size() >= int(cfg().get("filter_min", 11))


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
