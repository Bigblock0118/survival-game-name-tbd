class_name Smithing
extends RefCounted
## Forging by hand (Block, 2026-12-28: "forging also needs actual in world
## crafting not just click through steps"; "Real smithing moves" on a card;
## docs/design/forge.md). Hot-forged recipes (data/smithing.json "recipes")
## are not a list of steps: the piece has a shape (SmithShape) that every
## move changes, and it is made when it has the goal's.
##
## - The heat is the piece's own. It is laid in a fire's coals (lay_in_fire),
##   where it comes toward the fire's heat (step), and cools out of it.
## - Hot, it is lifted with tongs (lift) and carried as the item PIECE, the
##   whole workpiece in the stack's "smith"; laid back it is the same piece.
## - On an anvil a metal hammer or a chisel strikes the part aimed at
##   (strike); R stands it on end or hangs it over the edge (turn).
## Everything goes through requests there already were: request_craft_strike,
## request_craft_orient, request_place and request_take_up.
##
## On the workpiece: "shape", "bend", "post" (SmithShape), "blow" [cell, tool,
## blows], "heat" and "heat_at" (IronHeat), "in_fire" (the fire's id),
## "yaw", "glow_s" (the glow last drawn).

const PIECE := "forge_work"
const FIRE_SURFACE := "fire"
const STEP_MS := 500
const PER_FIRE := 2        # pieces that lie in one fire
const IN_COALS_M := 0.075  # how far apart
const CARRIED := ["type", "pos", "id", "in_fire", "surface", "yaw", "glow_s", "blow", "by", "post", "coal_h"]   # left behind when lifted ("by" is kept apart)

static var _last_ms := -100000


static func cfg() -> Dictionary:
	return GameData.smithing()


static func heat_cfg() -> Dictionary:
	return cfg()["heat"]


static func recipe_cfg(rid: String) -> Dictionary:
	return (cfg().get("recipes", {}) as Dictionary).get(rid, {})


static func is_piece(item: String) -> bool:
	return item == PIECE


## Metal stock that is forged hot, so it can be heated and shaped.
static func is_stock(item: String) -> bool:
	return (cfg().get("stocks", {}) as Dictionary).has(item)


## Whether this workpiece is being shaped now (a hot-forged recipe is chosen
## and its shape isn't finished).
static func handles(e: Dictionary) -> bool:
	var rc := recipe_cfg(str(e.get("recipe", "")))
	if rc.is_empty():
		return false
	var s := int(e.get("stage", 0))
	return s >= int(rc["from"]) and s <= int(rc["to"])


## Whether it is lifted and carried as it is (a right click, or hold E):
## anything being shaped, lying in a fire, or metal with nothing chosen yet.
static func lifts(e: Dictionary) -> bool:
	if e.get("type", "") != "workpiece":
		return false
	return handles(e) or e.has("in_fire") or (str(e.get("recipe", "")) == "" and is_stock(str((e.get("src", {}) as Dictionary).get("item", ""))))


## Whether it is drawn as a shaped piece (SmithModels) rather than as its stock.
static func shaped(e: Dictionary) -> bool:
	return lifts(e) or e.has("shape")


# --- its shape ------------------------------------------------------------

## The piece's shape, bends and posture; its stock's before the first blow.
static func state_of(e: Dictionary) -> Dictionary:
	if e.has("shape"):
		return {"shape": e["shape"], "bend": e.get("bend", [0, 0]), "post": int(e.get("post", 0))}
	var rc := recipe_cfg(str(e.get("recipe", "")))
	var stock: Array = rc["stock"] if rc.has("stock") else (cfg()["stocks"] as Dictionary).get(str(e["src"]["item"]), [[2, 2]])
	return {"shape": SmithShape.copy(stock), "bend": [0, 0], "post": int(e.get("post", 0))}


static func goal_of(e: Dictionary) -> Array:
	return SmithShape.copy(recipe_cfg(str(e.get("recipe", ""))).get("shape", []))


## Metal in the coals or being shaped, which the target box keeps clear of
## (HUD.target_bottom): its glow and its outline are what is worked by.
static func on_show(e: Dictionary) -> bool:
	return e.has("in_fire") or handles(e)


static func bends_of(e: Dictionary) -> int:
	return int(recipe_cfg(str(e.get("recipe", ""))).get("bend", 0))


static func next_move(e: Dictionary) -> Dictionary:
	return SmithShape.next_move(state_of(e), goal_of(e), bends_of(e)) if handles(e) else {}


## Tip help (off unless the player switches it on): the next blow in words, ""
## when the shape is right.
static func next_words(e: Dictionary) -> String:
	var mv := next_move(e)
	if mv.is_empty():
		return ""
	var turned := int(mv["post"]) == SmithShape.FLAT and int(e.get("post", 0)) != SmithShape.FLAT
	return ("press R to lay it flat, then " if turned else "") + SmithShape.say(mv, state_of(e))


## Tip help: the place that blow lands, -1 while the piece must be turned first.
static func next_cell(e: Dictionary) -> int:
	var mv := next_move(e)
	return int(mv["cell"]) if not mv.is_empty() and int(mv["post"]) == int(e.get("post", 0)) else -1


static func progress(e: Dictionary) -> float:
	return SmithShape.progress(state_of(e), goal_of(e), bends_of(e))


## Never touched: not a blow, no burn.
static func _untouched(e: Dictionary) -> bool:
	return not e.has("shape") and not Crafting.started(e) and int(e.get("burnt", 0)) == 0 and int(e.get("cold_flaws", 0)) == 0


## Whether it was hammered hot, or burnt or cracked: taken back, it is the piece
## as it is now and never the fresh bar it began as (Block, 2026-12-28; bad work
## isn't undone, nor is the piece lost, question 109103).
static func worked(e: Dictionary) -> bool:
	if int(e.get("burnt", 0)) > 0 or int(e.get("cold_flaws", 0)) > 0:
		return true
	return e.has("shape") or (Crafting.started(e) and not recipe_cfg(str(e.get("recipe", ""))).is_empty())


## Whether taking it back lifts it as it is, with tongs if need be: worked, or
## too hot to put away.
static func keeps(a: GameAuthority, e: Dictionary) -> bool:
	return worked(e) or lifts(e) and now_c(a, e) > float(heat_cfg()["tongs_c"])


## What the shaping takes besides the stock: the uses of the stages it stands for.
static func uses_of(rid: String) -> Dictionary:
	var rc := recipe_cfg(rid)
	var out := {}
	var ss := Crafting.stages(GameData.recipe(rid))
	for i in range(int(rc["from"]), int(rc["to"]) + 1):
		var u: Dictionary = (ss[i] as Dictionary).get("uses", {})
		for k in u:
			out[k] = int(out.get(k, 0)) + int(u[k])
	return out


## The first hammering stage the shaping stands for: it says which hammer the
## recipe asks for (a bloom's names its "tool_metals", IronGate).
static func hammer_stage(rid: String) -> Dictionary:
	var rc := recipe_cfg(rid)
	var ss := Crafting.stages(GameData.recipe(rid))
	for i in range(int(rc["from"]), int(rc["to"]) + 1):
		if str((ss[i] as Dictionary).get("tool", "")) == "forge":
			return ss[i]
	return {"tool": "forge"}


## Why the held tool can't shape this piece, or "": a bloom takes a bronze or
## iron hammer (Block, question 107101).
static func tool_refusal(e: Dictionary, st: Variant) -> String:
	var sg := hammer_stage(str(e["recipe"]))
	var kind := tool_kind(ToolDefs.HAND if st == null else str((st as Dictionary)["item"]))
	if kind == "" and not sg.has("tool_metals"):
		return "Hold %s to shape it, or a copper or bronze chisel to punch and cut it." % Crafting.tool_word(sg)
	if kind == "" or kind == SmithShape.HAMMER and not IronGate.tool_ok(sg, st):
		return "Hold %s to beat it: a copper one is too soft for a bloom." % Crafting.tool_word(sg)
	return ""


# --- its heat -------------------------------------------------------------

static func is_iron(e: Dictionary) -> bool:
	return IronHeat.is_iron(e)


## The piece's heat now (degrees C): cooling in the air, or what the last
## step in the fire brought it to.
static func now_c(a: GameAuthority, e: Dictionary) -> float:
	if e.has("in_fire"):
		return float(e.get("heat", Smelting.cfg()["ambient_c"]))
	return IronHeat.now_c(a, e)


## The least heat it can be worked at.
static func work_c(e: Dictionary) -> float:
	return float(IronHeat.cfg()["work_c"]) if is_iron(e) else float(heat_cfg()["copper_work_c"])


## The heat a piece of this metal comes toward in fire `fe`. Iron stays below
## its working heat without a blown forge (question 99802).
static func fire_c(a: GameAuthority, e: Dictionary, fe: Dictionary) -> float:
	var fc := FireHeat.temp_c(a, fe)
	if not is_iron(e):
		return minf(fc, float(heat_cfg()["max_c"]))
	if Forge.built(fe) and Forge.blown(a, fe):
		return fc
	return minf(fc, float(IronHeat.cfg()["work_c"]) - float(heat_cfg()["unblown_under_c"]))


static func set_heat(a: GameAuthority, e: Dictionary, t: float) -> void:
	e["heat"] = snappedf(t, 0.1)
	e["heat_at"] = a.clock.hours


## Twice a second: pieces lying in fires come toward the fire's heat (iron
## left past burn_c burns), and a piece whose glow has changed is redrawn.
static func step(a: GameAuthority) -> void:
	var now: int = a.now_ms.call()
	if now >= _last_ms and now - _last_ms < STEP_MS:
		return
	_last_ms = now
	for e: Dictionary in a.entities.typed_shared("workpiece"):
		if e.has("heat") or e.has("in_fire"):
			_step_one(a, e)


static func _step_one(a: GameAuthority, e: Dictionary) -> void:
	var id := int(e["id"])
	if e.has("in_fire"):
		var fe := a.entities.get_entity(int(e["in_fire"]))
		if str(fe.get("type", "")) != "fire":
			e.erase("in_fire")   # the fire is gone from under it
			e["surface"] = "ground"
			a.entities.changed(id)
			return
		var dt := maxf(0.0, a.clock.hours - float(e.get("heat_at", a.clock.hours)))
		var goal := fire_c(a, e, fe)
		var from := now_c(a, e)
		var tau := maxf(float(heat_cfg()["fire_tau_h"]), 0.001)
		var t := goal + (from - goal) * exp(-dt / tau)
		set_heat(a, e, t)
		if is_iron(e) and t > float(IronHeat.cfg()["burn_c"]):
			# One burn for every tau it lay hotter than it bears, however long
			# this step was (time runs many times faster while everyone sleeps).
			e["coal_h"] = float(e.get("coal_h", 0.0)) + burning_h(from, goal, dt, tau)
			var burns := floori(float(e["coal_h"]) / tau)
			if burns > 0:
				e["coal_h"] = float(e["coal_h"]) - burns * tau
				e["burnt"] = int(e.get("burnt", 0)) + burns
				a.feedback.emit(int(e.get("by", 1)), "White sparks fly from the iron: it is burning away in the fire. Lift it out.")
				a.entities.changed(id)
	var s := glow_step(now_c(a, e))
	if s != int(e.get("glow_s", 0)):
		if not e.has("in_fire"):
			set_heat(a, e, now_c(a, e))   # clients draw the heat it was last sent with
		e["glow_s"] = s
		a.entities.changed(id)


## Of `dt` hours in a fire at `goal`, how many iron that began at `from` was
## hotter than it bears.
static func burning_h(from: float, goal: float, dt: float, tau: float) -> float:
	var burn := float(IronHeat.cfg()["burn_c"])
	if goal <= burn:
		return dt if from > burn else 0.0
	return dt if from >= burn else maxf(0.0, dt - tau * log((goal - from) / (goal - burn)))


## The step it glows at, 0 (dark) to IronGlow.STEPS.
static func glow_step(t: float) -> int:
	return IronGlow.step_of(clampf((t - 550.0) / 750.0, 0.0, 1.0))


# --- in the fire and out --------------------------------------------------

## A right click that lays metal in a fire's coals: a piece being forged, or
## stock to forge. Hard-hammered copper is annealed there instead (ColdWork).
static func wants_fire(st: Dictionary, fe: Dictionary) -> bool:
	if str(fe.get("type", "")) != "fire" or Kiln.built(fe) or Oven.built(fe) or Bloomery.built(fe):
		return false
	var item := str(st.get("item", ""))
	if is_piece(item):
		return true
	if not is_stock(item) or not Smelting.crucible_of(fe).is_empty():
		return false   # with a crucible on the fire, copper goes in it to melt
	if Bloomery.is_iron(st):
		return true
	return not st.has("work") and str(ColdWork.metal_part(st).get("condition", "")) in ["annealed", "cast", ""]


static func _in_fire(a: GameAuthority, id: int) -> Array:
	var out := []
	for e: Dictionary in a.entities.typed_shared("workpiece"):
		if int(e.get("in_fire", -1)) == id:
			out.append(e)
	return out


## Where a piece lies in this fire's coals.
static func coals_pos(fe: Dictionary, slot: int, parts := 4) -> Vector3:
	var up := ForgeModels.COALS_M if Forge.built(fe) else 0.1
	if Forge.built(fe) and float(parts) * float(cfg()["look"]["part_m"]) > ForgeModels.BOWL * 2.0:
		up = ForgeModels.TOP   # too long for the bowl: it lies across its rim, its middle in the fire
	return (fe["pos"] as Vector3) + Vector3(0.0, up, IN_COALS_M * (float(slot) * 2.0 - 1.0))


static func lay_in_fire(a: GameAuthority, pid: int, addr: String, id: int, fe: Dictionary) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	if not a._in_reach(pid, a._closest_on(pid, EntityManager.aabb_of(fe))):
		return a._fail(pid, "Too far away.")
	if not str(fe.get("stage", "")) in Fires.WORKING:
		return a._fail(pid, "The fire is out: light it, then lay the metal in its coals.")
	var here := _in_fire(a, id)
	if here.size() >= PER_FIRE:
		return a._fail(pid, "There's no room in the coals for another piece.")
	var slot := 0
	if not here.is_empty() and (here[0]["pos"] as Vector3).z < (fe["pos"] as Vector3).z:
		slot = 1
	var e := _set_down(a, pid, addr, Vector3.ZERO, FIRE_SURFACE)
	e["pos"] = coals_pos(fe, slot, (state_of(e)["shape"] as Array).size())
	e["in_fire"] = id
	e["yaw"] = 0.0
	set_heat(a, e, IronHeat.now_c(a, e))
	var new_id := a.entities.add(e, true)
	var said := "You lay the %s in the coals." % name_of(e)
	if is_iron(e) and not (Forge.built(fe) and Forge.blown(a, fe)):
		said += " %s" % ("The forge needs its blower going to bring iron to a working heat." if Forge.built(fe) else "Iron needs a forge with a blower going to come to a working heat.")
	else:
		said += " Watch it glow, then lift it out with tongs (right click)."
	a.feedback.emit(pid, said)
	return {"ok": true, "action": "lay_in_fire", "id": new_id, "position": e["pos"]}


## The workpiece a stack becomes when it is laid at `pos` (not added yet);
## the stack is taken from `addr`, and what was in hand before a lift is in
## hand again.
static func _set_down(a: GameAuthority, pid: int, addr: String, pos: Vector3, surface: String) -> Dictionary:
	var inv := a.inventory(pid)
	var one := Inventory.remove(inv, addr, 1)
	var e := {}
	if one.has("smith"):
		var sm: Dictionary = one["smith"]
		e = (sm["wp"] as Dictionary).duplicate(true)
		e["type"] = "workpiece"
		e["pos"] = pos
		e["surface"] = surface
		var back := int(sm.get("back", -1))
		if back >= 0 and back < Inventory.hotbar_size(inv) and addr == Inventory.selected_addr(inv):
			inv["sel"] = back
	else:
		e = Crafting.make_workpiece(one, pos, surface)
	e["by"] = pid
	a.inventory_changed.emit(pid)
	return e


## Which way a piece lies: across the player's view.
static func yaw_for(a: GameAuthority, pid: int, pos: Vector3) -> float:
	var look: Vector3 = pos - (a.players[pid]["pos"] as Vector3)
	return snappedf(atan2(look.x, look.z), PI / 12.0)


## Lay a carried piece back on an anvil, a rock or the ground.
static func lay(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null or not (st as Dictionary).has("smith"):
		return a._fail(pid, "Nothing selected.")
	var spot := Workpieces.surface_at(a, target)
	if spot.has("error"):
		return a._fail(pid, str(spot["error"]))
	var pos: Vector3 = spot["pos"]
	if not a._in_reach(pid, pos):
		return a._fail(pid, "Too far away.")
	for o in a.entities.within_xz(pos, Workpieces.MIN_GAP, ["workpiece"]):
		if (o["pos"] as Vector3).distance_to(pos) < Workpieces.MIN_GAP and not (o as Dictionary).has("in_fire"):
			return a._fail(pid, "There's already a workpiece there.")
	var e := _set_down(a, pid, addr, pos, str(spot["surface"]))
	e["yaw"] = yaw_for(a, pid, pos)
	var id := a.entities.add(e, true)
	if str(e.get("recipe", "")) == "":
		Workpieces.offer(a, pid, id, e["src"], spot)
	return {"ok": true, "action": "workpiece", "id": id, "position": pos, "surface": spot["surface"], "recipe": str(e.get("recipe", ""))}


## The tongs the player carries to hold hot metal with, "" without any.
static func tongs(a: GameAuthority, pid: int) -> String:
	var found := ""
	for pair in Inventory.with_belt(a.inventory(pid)):
		var item := str(pair[1]["item"])
		if ToolDefs.tool_data(item).has("tongs"):
			if item == SmithTongs.item_id():
				return item
			found = item
	return found


## What a carried piece is held with in the hand: the tongs, or bare hands.
static func grip(a: GameAuthority, pid: int) -> String:
	var t := tongs(a, pid)
	return t if t != "" else ToolDefs.HAND


## Lift a piece off the anvil or out of the coals into the hand, with tongs
## when it is hot. Stock nothing was done to, gone cold, is just stock again.
static func lift(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if not a._in_reach(pid, a._closest_on(pid, EntityManager.aabb_of(e))):
		return a._fail(pid, "Too far away.")
	var t := now_c(a, e)
	var hot := t > float(heat_cfg()["tongs_c"])
	if hot and tongs(a, pid) == "":
		return a._fail(pid, "It's far too hot to hold. Carry tongs to lift it: wooden tongs will do.")
	if not hot and _untouched(e):
		return Workpieces.take_back(a, pid, id)
	var inv := a.inventory(pid)
	var was := Inventory.selected(inv)
	var at := was if Inventory.held(inv) == null else -1
	for i in Inventory.hotbar_size(inv):
		if at < 0 and inv["hotbar"][i] == null:
			at = i
	if at < 0:
		return a._fail(pid, "Free a place on your hotbar to hold it in.")
	var wp := e.duplicate(true)
	for k in CARRIED:
		wp.erase(k)
	wp["heat"] = snappedf(t, 0.1)
	wp["heat_at"] = a.clock.hours
	var st := Quality.make_stack(PIECE, 1)
	st["q"] = float((e["src"] as Dictionary).get("q", -1.0))
	st["smith"] = {"wp": wp, "back": was if at != was else -1}
	inv["hotbar"][at] = st
	inv["sel"] = at
	a.entities.remove(id)
	a.inventory_changed.emit(pid)
	Ownership.tell_owner(a, e, pid, "picked up the %s you were forging." % name_of(e))
	return {"ok": true, "action": "lift_work", "id": id, "position": e["pos"], "hot": hot}


# --- on the anvil ---------------------------------------------------------

## The blows one move takes for this player at this piece.
static func blows_for(a: GameAuthority, pid: int, e: Dictionary) -> int:
	var c := cfg()
	var n := int(recipe_cfg(str(e.get("recipe", ""))).get("blows", c["blows"]))
	if str(e.get("surface", "")) == "iron_anvil":
		n -= int(c["iron_anvil"])
	if SmithTongs.carried(a, pid):
		n -= int(c["smith_tongs"])
	return maxi(1, n)


## SmithShape's name for the held tool, "" when it does no forging.
static func tool_kind(tool_id: String) -> String:
	if Crafting.tool_ok({"tool": "forge"}, tool_id):
		return SmithShape.HAMMER
	if Crafting.tool_ok({"form": "chisel", "edge": "metal"}, tool_id):
		return SmithShape.CHISEL
	return ""


static func blow_seconds(ht: Array) -> float:
	return Crafting.strike_seconds({"tool": "forge" if tool_kind(str(ht[0])) == SmithShape.HAMMER else "", "seconds": float(cfg()["blow_s"])}, ht[0], ht[1], 1.0)


## Why it can't be worked on what it lies on, or "".
static func surface_refusal(e: Dictionary) -> String:
	if (Crafting.recipe_of(e)["surfaces"] as Dictionary).has(str(e.get("surface", ""))):
		return ""
	return "Lay it on an anvil to hammer it." if is_iron(e) else "Lay it on an anvil or bare rock to hammer it."


## Why it can't be struck as it is (in the fire, too cold), or "".
static func strike_refusal(a: GameAuthority, e: Dictionary) -> String:
	if e.has("in_fire"):
		return "Lift it out of the coals first (right click, with tongs), and lay it on the anvil."
	if surface_refusal(e) != "":
		return surface_refusal(e)
	var t := now_c(a, e)
	var least := float(heat_cfg()["iron_refuse_c"]) if is_iron(e) else work_c(e)
	if t < least:
		return "The %s is too cold to move under the hammer: lift it (right click) and lay it in the %s's coals." % [name_of(e), "forge" if is_iron(e) else "fire"]
	return ""


## Why a blow with this tool on this cell would do nothing, or "".
static func would(e: Dictionary, cell: int, tool_id: String) -> String:
	var kind := tool_kind(tool_id)
	return "Hold a hammer." if kind == "" else str(_outcome(e, cell, kind).get("why", ""))


const BLOW_WORDS := {
	"draw": "Draw the end out: longer and thinner",
	"spread": "Spread it: wider and thinner",
	"thicken": "Narrow it: deeper and thicker",
	"upset": "Drive the end down: shorter and thicker",
	"squeeze": "Squeeze the slag out",
	"close": "Close the hole",
	"punch": "Punch a hole through it",
	"trim": "Cut a strip off its side",
	"bend": "Bend the end over",
	"straighten": "Straighten the end",
}


## What a blow with this tool on this cell would do, as [words, possible].
static func would_words(e: Dictionary, cell: int, tool_id: String) -> Array:
	if cell < 0:
		return ["Aim at the part of it to strike", false]
	var res := _outcome(e, cell, tool_kind(tool_id))
	return [str(res["why"]), false] if res.has("why") else [str(BLOW_WORDS[str(res["move"])]), true]


static func _outcome(e: Dictionary, cell: int, kind: String) -> Dictionary:
	var st := state_of(e)
	var spare := maxi(0, SmithShape.metal(st["shape"]) - SmithShape.metal(goal_of(e)))
	return SmithShape.strike(st, cell, kind, spare, int(cfg()["max_parts"]))


## Why the fire a piece lies in won't bring it to its working heat, or "".
static func blast_line(a: GameAuthority, e: Dictionary) -> String:
	var fe := a.entities.get_entity(int(e.get("in_fire", -1)))
	if fe.is_empty():
		return ""
	if not str(fe.get("stage", "")) in Fires.WORKING:
		return "The fire has gone out: light it again."
	if not is_iron(e):
		return ""
	if not Forge.built(fe):
		return "Iron needs a forge hearth with a blower going."
	if not Forge.blown(a, fe):
		return "No blast: crank the fan or pump the bellows at its tuyere."
	return ""


## One blow on the aimed cell.
static func strike(a: GameAuthority, pid: int, id: int, e: Dictionary, cell: int) -> Dictionary:
	var ht := a.held_tool(pid)
	var kind := tool_kind(str(ht[0]))
	var why := strike_refusal(a, e)
	if why == "" and tool_refusal(e, Inventory.held(a.inventory(pid))) != "":
		var drawn := ToolSwap.draw(a, pid, hammer_stage(str(e["recipe"])))   # the best hammer carried (Block, 2026-12-28)
		if not drawn.is_empty():
			return drawn
		why = tool_refusal(e, Inventory.held(a.inventory(pid)))
	if why == "":
		why = Hands.craft_reason(a, pid, ht[0], "forge")
	if why == "":
		var miss := Workpieces.missing(a, pid, uses_of(str(e["recipe"])))
		if miss != "":
			why = "You also need %s for this." % miss
	if why != "":
		return a._fail(pid, why)
	var st := state_of(e)
	var res := _outcome(e, cell, kind)
	if res.has("why"):
		return a._fail(pid, str(res["why"]))
	if not a._rate_ok(pid, blow_seconds(ht)):
		return {"ok": false, "reason": "rate"}
	_cool(a, pid, e)
	var blow: Array = e.get("blow", [-1, "", 0])
	var n := int(blow[2]) + 1 if int(blow[0]) == cell and str(blow[1]) == kind else 1
	var tq: Array = e.get("smith_q", [0.0, 0])
	e["smith_q"] = [float(tq[0]) + float(ht[1]), int(tq[1]) + 1]
	e["strikes"] = int(e.get("strikes", 0)) + 1
	e["shape"] = st["shape"]
	e["bend"] = st["bend"]
	var out := {"ok": true, "action": "forge", "id": id, "position": e["pos"]}
	a._wear_held(pid, ht[0], -1, out)
	Workpieces._practice(a, pid, "hammer", float(Skills.cfg()["xp_per_action"]))
	if n < blows_for(a, pid, e):
		e["blow"] = [cell, kind, n]
		out["progress"] = progress(e)
		a.entities.changed(id)
		return out
	e.erase("blow")
	e["shape"] = res["shape"]
	e["bend"] = res["bend"]
	out["move"] = str(res["move"])
	_tell_move(a, pid, e, str(res["move"]))
	if SmithShape.done(state_of(e), goal_of(e), bends_of(e)):
		return _done(a, pid, id, e, ht, out)
	out["progress"] = progress(e)
	a.entities.changed(id)
	return out


## What a blow takes off the heat; iron struck below its working heat cracks.
static func _cool(a: GameAuthority, pid: int, e: Dictionary) -> void:
	var t := now_c(a, e)
	if is_iron(e) and t < work_c(e):
		e["cold_flaws"] = int(e.get("cold_flaws", 0)) + 1
		if int(e["cold_flaws"]) % 3 == 1:
			a.feedback.emit(pid, "Too cold: the iron is %s and cracks under the hammer. Back into the coals with it." % IronHeat.glow_words(t))
	set_heat(a, e, t - float(IronHeat.cfg()["blow_c"] if is_iron(e) else heat_cfg()["copper_blow_c"]))


const MOVE_WORDS := {
	"draw": "The end draws out, longer and thinner.",
	"spread": "It spreads, wider and thinner.",
	"thicken": "It thickens, narrower and deeper.",
	"upset": "The end drives down on itself, shorter and thicker.",
	"squeeze": "Slag spurts out as the iron closes up.",
	"close": "The hole closes.",
	"punch": "The chisel goes through: a clean hole.",
	"trim": "A strip comes away along its side.",
	"bend": "The end bends down over the anvil's edge.",
	"straighten": "The end straightens.",
}


## Said the first time a piece is worked with each move.
static func _tell_move(a: GameAuthority, pid: int, e: Dictionary, move: String) -> void:
	var told: Array = e.get("told", [])
	if told.has(move):
		return
	told.append(move)
	e["told"] = told
	a.feedback.emit(pid, str(MOVE_WORDS.get(move, "")))


## The shape is right: take what else goes in, then the recipe's later
## stages (setting a rivet, coiling the wire), or the finished thing.
static func _done(a: GameAuthority, pid: int, id: int, e: Dictionary, ht: Array, out: Dictionary) -> Dictionary:
	var rid := str(e["recipe"])
	var rc := recipe_cfg(rid)
	var uses := uses_of(rid)
	var taken: Dictionary = e.get("taken", {})
	for k in uses:
		var got: Array = taken.get(k, [])
		var now: Array = Workpieces._take(a, pid, k, maxi(0, int(uses[k]) - got.size()), false)   # less what an older save's steps took already
		got.append_array(now)
		taken[k] = got
		Workpieces.note_taken_by(e, k, pid, now.size())
	e["taken"] = taken
	if not uses.is_empty():
		a.inventory_changed.emit(pid)
	e["post"] = SmithShape.FLAT
	var sq: Array = e["smith_q"]
	var mean := float(sq[0]) / maxf(1.0, float(sq[1]))   # the tools it was forged with
	var ss := Crafting.stages(GameData.recipe(rid))
	out["shaped"] = true
	if int(rc["to"]) + 1 >= ss.size():
		return Workpieces._finish(a, pid, id, e, [ht[0], mean, 1.0], out)
	var tq: Array = e.get("stage_tq", [])
	tq.append(mean)
	e["stage_tq"] = tq
	e["stage"] = int(rc["to"]) + 1
	e["hits"] = 0
	var nxt: Dictionary = ss[int(e["stage"])]
	var need := "" if (nxt.get("uses", {}) as Dictionary).is_empty() else " (uses %s)" % Crafting._uses_text(nxt["uses"])
	a.feedback.emit(pid, "The shape is right. Next: %s, %s%s." % [str(nxt["verb"]).to_lower(),
		"with an empty hand or any tool" if str(nxt.get("tool", "")) == "" else "with %s" % Crafting.tool_word(nxt), need])
	out["stage_done"] = true
	out["progress"] = Crafting.progress(e)
	a.entities.changed(id)
	return out


## R: flat, one end up, the other end up, one end over the edge, the other, and round.
static func turn(a: GameAuthority, pid: int, id: int, e: Dictionary, back: bool) -> Dictionary:
	if e.has("in_fire"):
		return a._fail(pid, "Lift it out of the coals first (right click, with tongs).")
	var hot := now_c(a, e) > float(heat_cfg()["tongs_c"])
	if hot and tongs(a, pid) == "":
		return a._fail(pid, "It's far too hot to turn by hand: carry tongs.")
	e["post"] = posmod(int(e.get("post", 0)) + (-1 if back else 1), SmithShape.POSTS)
	e.erase("blow")
	a.entities.changed(id)
	return {"ok": true, "action": "orient", "op": "turn_fit", "post": int(e["post"])}


# --- names and words ------------------------------------------------------

## "iron bar", "iron axe head": what it is, or is becoming.
static func name_of(e: Dictionary) -> String:
	return ItemDefs.stack_name(e["src"]).to_lower()


## "iron bar" for a carried piece.
static func held_name(st: Dictionary) -> String:
	return name_of(st["smith"]["wp"]) if st.has("smith") else "metal"


static func stack_name(st: Dictionary) -> String:
	if not st.has("smith"):
		return ItemDefs.item_name(PIECE)
	var wp: Dictionary = st["smith"]["wp"]
	var r := Crafting.recipe_of(wp)
	var base := ItemDefs.stack_name(wp["src"])
	if r.is_empty():
		return "%s from the fire" % base
	return "%s being forged: %s" % [base, str(r["name"]).get_slice(" (", 0).get_slice(",", 0).to_lower()]


## The look of a piece in lists and lying dropped: its stock's.
static func piece_look(st: Dictionary) -> String:
	return ItemDefs.look_id(st["smith"]["wp"]["src"]) if st.has("smith") else "copper_bar"


## How hot it is and whether that will do, in one short line for the target
## box, whose gauge gives the number (`gauge`).
static func heat_short(a: GameAuthority, e: Dictionary) -> String:
	var t := now_c(a, e)
	var coals := e.has("in_fire")
	if t <= float(heat_cfg()["tongs_c"]):
		return "Still cold" if coals else "Cold: heat it in the coals"
	var glow := FireHeat.colour_words(t)
	glow = glow.left(1).to_upper() + glow.substr(1)
	if t < work_c(e):
		return glow + (": not hot enough to work yet" if coals else ": back in the coals")
	if is_iron(e) and t > float(IronHeat.cfg()["burn_c"]) - 60.0:
		return glow + (", near burning: lift it out now" if coals else ", near burning")
	return glow + (": hot enough, lift it out" if coals else ": hot enough")


## What the target box's heat gauge shows for piece `e` (HeatGauge): its heat,
## the stretch it can be hammered in, and `what` when it isn't what is aimed at.
static func gauge(a: GameAuthority, e: Dictionary, what := "") -> Dictionary:
	var iron := is_iron(e)
	var burn := float(IronHeat.cfg()["burn_c"]) if iron else float(heat_cfg()["max_c"])
	return {"t": roundf(now_c(a, e)), "work": work_c(e), "burn": burn, "top": burn + (100.0 if iron else 0.0), "what": what}


## The gauge for what `pid` works on: the piece aimed at (its id, or -1), else
## a hot one in the tongs; {} for none.
static func gauge_for(a: GameAuthority, pid: int, aimed: int) -> Dictionary:
	var e := a.entities.get_entity(aimed) if aimed >= 0 else {}
	if not e.is_empty() and lifts(e) and (e.has("in_fire") or handles(e) or now_c(a, e) > float(heat_cfg()["tongs_c"])):
		return gauge(a, e)
	var st: Variant = Inventory.held(a.inventory(pid))
	if st is Dictionary and str((st as Dictionary)["item"]) == PIECE:
		var wp: Dictionary = (st as Dictionary)["smith"]["wp"]
		if now_c(a, wp) > float(heat_cfg()["tongs_c"]):
			return gauge(a, wp, "The %s in your tongs" % name_of(wp))
	return {}


const POST_WORDS := ["lying flat", "stood on end", "stood on its other end", "one end over the anvil's edge", "its other end over the anvil's edge"]


## The problems in data/smithing.json.
static func validate(sm: Dictionary, recipes: Dictionary, items: Dictionary, errors: Array[String]) -> void:
	for k in ["blows", "blow_s", "max_parts", "heat", "look", "stocks", "recipes"]:
		if not sm.has(k):
			errors.append("smithing.json: no %s" % k)
			return
	var stocks: Dictionary = sm["stocks"]
	for s in stocks:
		if not items.has(s):
			errors.append("smithing.json stock %s: not an item" % s)
	for rid in sm["recipes"]:
		var rc: Dictionary = sm["recipes"][rid]
		var r: Dictionary = recipes.get(rid, {})
		var ss: Array = r.get("stages", [])
		if r.is_empty() or int(rc.get("from", -1)) < 0 or int(rc.get("to", -1)) >= ss.size() or int(rc["from"]) > int(rc["to"]):
			errors.append("smithing.json %s: not a recipe with those stages" % rid)
			continue
		var stock: Array = rc.get("stock", stocks.get(str(r.get("input", "")), []))
		var shape: Array = rc.get("shape", [])
		if stock.is_empty() or shape.is_empty() or shape.size() > int(sm["max_parts"]):
			errors.append("smithing.json %s: no stock to start from, or no shape to make" % rid)
			continue
		for p: Array in stock + shape:
			if not int(p[0]) in [1, 2, 4] or not int(p[1]) in [1, 2, 4]:
				errors.append("smithing.json %s: a part's width and thickness are 1, 2 or 4" % rid)
		if SmithShape.metal(shape) > SmithShape.metal(stock):
			errors.append("smithing.json %s: the shape has more metal than its stock" % rid)


# --- right click (RmbTable) ----------------------------------------------


static func rmb_lay_in_fire() -> RmbRow:
	# Metal to forge, in the coals (Block, 2026-12-28).
	return RmbRow.make("forge.metal",
		func(c: RmbClick) -> bool: return Smithing.wants_fire(c.st, c.e),
		func(c: RmbClick) -> Dictionary: return Smithing.lay_in_fire(c.a, c.pid, c.addr, c.id, c.e)).at("fire").sent_when(func(c: RmbClick) -> bool: return Smithing.is_piece(c.item))
