class_name RecipeRequirements
extends RefCounted
## The one check of what a recipe needs (Block, 2026-12-28: "one shared
## RecipeRequirements check"). The pick list, choosing a recipe, a stroke on the
## ground, work in the hands and the box under the crosshair used to work this
## out each in their own way, and disagreed now and then. Three questions:
## - `stock`: can this piece, lying there, become it at all?
## - `parts` and `tools`: what else does the whole recipe take?
## - `stage`: what stops this one step now?
## Read only and UI-free. Each answers with short words for a list and, where
## it stops something, the whole sentence to say.

const GROUND := "ground"   # worked where it lies, with the tool in the main hand
const HANDS := "hands"     # joined in the two hands, with the best tool carried


# --- the piece itself ---------------------------------------------------------

## Why `src` lying on `surface` ("" for not known) can't become `rid`: {} when
## it can, else {"code", "short" (for a list row), "say"}. Codes: "input",
## "hands", "struck", "metal", "stone", "surface", "dry", "sharp".
static func stock(rid: String, src: Dictionary, surface: String) -> Dictionary:
	var r := GameData.recipe(rid)
	if r.is_empty() or str(r["input"]) != str(src["item"]):
		return _no("input", "made from something else", "That can't be made from this.")
	if HandAssembly.hands_only(r):
		return _no("hands", HandAssembly.ground_short(r), HandAssembly.ground_refusal(r))   # joined in the hands, never on the ground (Block, 2026-12-26)
	if StoneStriking.is_struck(rid):
		return _no("struck", "struck in the hand", str(r["refuse"]))   # on rock, never laid (Block, 2026-12-28)
	if not Crafting.metal_ok(r, src):
		return _no("metal", "another metal", Crafting.metal_refusal(r))   # the bronze saw (Block, question 3469)
	var soft := Crafting.stone_refusal(r, src)
	if soft != "":
		return _no("stone", soft.trim_suffix(".").to_lower(), soft)   # limestone won't make a hammerstone (Block, 2026-12-25)
	var on: Dictionary = r.get("surfaces", {})
	if surface != "" and not on.has(surface):
		var where := PackedStringArray()
		for s in on:
			where.append(str(GameData.surfaces().get(s, s)).to_lower())
		return _no("surface", "made on %s" % " or ".join(where), "%s can't be made on %s." % [r["name"], str(GameData.surfaces().get(surface, surface)).to_lower()])
	var name := ItemDefs.item_name(str(src["item"])).to_lower()
	if bool(r.get("dry_wood", false)) and not Fires.stack_dry(src):
		return _no("dry", "dry %s" % name, "Green or rotten wood won't make an ember: the %s for %s must be dry (seasoned or deadwood)." % [name, str(r["name"]).to_lower()])
	if str(r.get("kind", "")) == "repair" and Durability.fraction(src) >= 0.999:
		return _no("sharp", "still sharp: nothing to re-edge", "The %s is still sharp: there's nothing to re-edge yet." % name)
	return {}


static func _no(code: String, short: String, say: String) -> Dictionary:
	return {"code": code, "short": short, "say": say}


# --- the whole recipe ----------------------------------------------------------

## What the player carries, counted once per list: item id -> count (the
## inventory's own count, which leaves the off-hand out). A tool that only
## hangs on the belt is there with a count of 0.
static func carried(a: GameAuthority, pid: int) -> Dictionary:
	var out := {}
	for pair in Inventory.stacks(a.inventory(pid)):
		if StackState.filled(pair[1]):
			continue   # a full pot isn't a part (Inventory.count_free)
		var k := str(pair[1]["item"])
		out[k] = int(out.get(k, 0)) + int(pair[1]["count"])
	for id: String in Belt.hung_ids(a.inventory(pid)):
		if id != "" and not out.has(id):
			out[id] = 0   # a tool on the belt: to work with (carries_tool), not to use up
	return out


## What the recipe takes besides the piece itself, with how many are carried:
## [{"item", "need", "have", "near", "dry", "liquid"}, ...] in the recipe's own
## order, counted as the work itself does: liquid honey in a jar is a part, a
## recipe that needs dry wood counts only dry wood, a stage with alternatives
## shows the one carried, and a binding glue makes needless is left out once
## glue is carried. What lies in piles beside the player counts too, as "near"
## of "have" (NearPiles). `have` and `near`: carried() and NearPiles.tally(),
## when a whole list is being worked out.
static func parts(a: GameAuthority, pid: int, rid: String, have := {}, near: Variant = null) -> Array:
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


## A part's name as `parts` lists it: "Dry stick", "Honey (poured from a container)".
static func part_name(n: Dictionary) -> String:
	if bool(n["liquid"]):
		var ln := LiquidUses.name_of(str(n["item"]))
		return "%s (poured from a container)" % (ln.left(1).to_upper() + ln.substr(1))
	var nm := ItemDefs.item_name(str(n["item"]))
	return "Dry %s" % nm.to_lower() if bool(n["dry"]) else nm


## The parts lacking from a `parts` list ("1 more cordage"), or "".
static func lacking(list: Array) -> String:
	var miss := PackedStringArray()
	for n in list:
		if int(n["have"]) < int(n["need"]):
			miss.append("%d more %s" % [int(n["need"]) - int(n["have"]), part_name(n).to_lower()])
	return ", ".join(miss)


## Every crafting action the recipe needs a tool for (optional stages left
## out): [work dict, ...], one per distinct action and form.
static func tools(r: Dictionary) -> Array:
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


## Does the recipe have a step worked at a fire (optional ones left out)? What is
## forged is heated in a forge first and carried to the anvil, and says so itself.
static func needs_fire(rid: String) -> bool:
	var r := GameData.recipe(rid)
	return Crafting.is_steps(r) and Smithing.recipe_cfg(rid).is_empty() \
		and Crafting.stages(r).any(func(sg: Dictionary) -> bool: return bool(sg.get("fire", false)) and not bool(sg.get("optional", false)))


## Is there a carried item (anywhere in the inventory) that does this work?
static func carries_tool(a: GameAuthority, pid: int, work: Dictionary, have := {}) -> bool:
	if have.is_empty():
		have = carried(a, pid)
	for k in have:
		if Crafting.tool_ok(work, str(k)):
			return true
	return false


# --- one step -------------------------------------------------------------------

## What stops the step `sg` (its variant: Workpieces.stage_variant) now: {} for
## nothing, else {"code": "tool", "fire" or "parts", "short", "say"}. `how`:
## GROUND or HANDS; `at`: where the piece is. `skip`: codes the caller sees to
## itself (iron's heat, parts counted over several steps).
static func stage(a: GameAuthority, pid: int, r: Dictionary, sg: Dictionary, how: String, at: Vector3, skip: Array = []) -> Dictionary:
	var verb := Workpieces.lower_first(str(sg["verb"]))
	if not "tool" in skip and str(sg.get("tool", "")) != "":
		var word := Crafting.tool_word(sg)
		if how == HANDS:
			if HandAssembly.best_tool(a, pid, sg).is_empty():
				return _no("tool", word, "You need %s on you to %s." % [word, verb])
		elif not ToolSwap.fits(sg, Inventory.held(a.inventory(pid))) and ToolSwap.best(a, pid, sg).is_empty():
			return _no("tool", word, "Hold %s on the hotbar to %s." % [word, verb])
	if not "fire" in skip and bool(sg.get("fire", false)) and not Resin.fire_near(a, at):
		return _no("fire", "a fire right beside it", "To %s you need a burning fire or embers %s." % [verb, "beside you" if how == HANDS else "right beside the workpiece"])
	if not "parts" in skip:
		var miss := Workpieces.missing(a, pid, sg.get("uses", {}), bool(r.get("dry_wood", false)))
		if miss != "":
			return _no("parts", miss, "You need %s to %s." % [miss, verb])
	return {}


## `stage`'s whole sentence, or "".
static func stage_say(a: GameAuthority, pid: int, r: Dictionary, sg: Dictionary, how: String, at: Vector3, skip: Array = []) -> String:
	return str(stage(a, pid, r, sg, how, at, skip).get("say", ""))
