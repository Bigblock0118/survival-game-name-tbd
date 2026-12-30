class_name Workpieces
extends RefCounted
## The crafting side of GameAuthority (Milestone 2, deepened in M3.1).
## GameAuthority's request_* functions forward here; these helpers validate
## and change state only through the authority they are given, so the
## one-gateway rule holds. Rules live in Crafting (static, data-driven).

const MIN_GAP := 0.45   # metres between two workpieces
const APPLY := "apply"  # request_craft_orient's op for doing the optional step a piece waits at (`asks`)
const SKIP_S := 0.5     # seconds a stroke of leaving an optional step out takes
const SKIP_N := 2       # strokes held to leave it out, so a stray click doesn't


## Right-click with craftable stock selected: lay one unit on the aimed
## surface as a workpiece.
## Right click with `item`: lay it down to craft with? An item that also
## places a block or cell (clay, rubble) is laid only with Shift held
## (target "lay"); a plain right click places it.
## After loading a save: a workpiece whose recipe this game no longer has
## (crushing copper ore moved from a recipe to the crushing stone, Block,
## question 1485) goes back to the stack it was laid from, lying where it was.
static func drop_unknown(a: GameAuthority) -> int:
	var n := 0
	for e in a.entities.typed("workpiece"):
		var rid := str(e.get("recipe", ""))
		if rid == "" or not GameData.recipe(rid).is_empty() or not e.has("src"):
			continue
		a.entities.remove(int(e["id"]))
		a._spawn_item((e["src"] as Dictionary).duplicate(true), e["pos"])
		for st in _taken_stacks(e):
			a._spawn_item(st, e["pos"])   # and the parts already put in (Block, 2026-12-28)
		n += 1
	return n


static func wants(item: String, target: Dictionary) -> bool:
	if Smithing.is_piece(item):
		return true   # a piece being forged goes back on the anvil (Smithing)
	if GameData.recipes_for_input(item).is_empty():
		return false
	return not ItemDefs.placeable(item) or bool(target.get("lay", false))


## Shift+right click (target "lay") with stock in hand lays it down to craft
## with, whatever else the item could do there: a beam, slab or chute isn't
## built, a spear isn't thrown, and grass and soft ground don't stop it.
## A vessel with something in it is poured out instead.
static func lays(st: Variant, target: Dictionary) -> bool:
	if st == null or not bool(target.get("lay", false)) or not wants(str(st["item"]), target):
		return false
	return not WaterContainers.holds_water(str(st["item"])) or (target.get("kind", "") != "water" and WaterContainers.water_l(st) <= 0.0)


static func place(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	if Smithing.is_piece(str(st["item"])):
		return Smithing.lay(a, pid, addr, target)
	var spot := surface_at(a, target)
	var why := lay_refusal(a, pid, st, spot)
	if why != "":
		return a._fail(pid, why)
	a.players[pid].erase(BuildSites.PLAN)   # laid down for something else than the big thing chosen
	var piece := take_one(inv, addr)
	a.inventory_changed.emit(pid)
	return offer(a, pid, lay(a, pid, piece, spot), piece, spot)


## One unit of the stack at `addr` to lay down. From a bundle of sticks, the
## one best for carving is laid (Bundles).
static func take_one(inv: Dictionary, addr: String) -> Dictionary:
	var st = Inventory.get_slot(inv, addr)
	var best := Bundles.best_for_crafting(st)
	if best != "":
		Bundles.pick(st, best)
	return Inventory.remove(inv, addr, 1)


## Put a piece of stock down at `spot` (surface_at) as a workpiece: its id.
static func lay(a: GameAuthority, pid: int, piece: Dictionary, spot: Dictionary) -> int:
	var pos: Vector3 = spot["pos"]
	var wp := Crafting.make_workpiece(piece, pos, spot["surface"])
	wp["by"] = pid   # who laid it: an abandoned or unpicked piece goes back to them
	if spot.has("loom"):
		wp["loom"] = int(spot["loom"])   # cloth on a loom (Looms)
		wp["loom_yaw"] = float(spot.get("loom_yaw", 0.0))   # woven on its upright web, facing the way it does
	if spot.has("lathe"):
		wp["lathe"] = int(spot["lathe"])   # turned on a pole lathe (PoleLathes)
		wp["lathe_yaw"] = float(spot.get("lathe_yaw", 0.0))   # lying along its axis
	if Smithing.is_stock(str(piece["item"])):
		wp["yaw"] = Smithing.yaw_for(a, pid, pos)
	return a.entities.add(wp, true)


## A piece just laid down with nothing chosen: take the only recipe or last
## time's, or say to choose one.
static func offer(a: GameAuthority, pid: int, id: int, piece: Dictionary, spot: Dictionary) -> Dictionary:
	var pos: Vector3 = spot["pos"]
	var nm := ItemDefs.stack_name(piece)
	var choices: Array = GameData.recipes_for_input(piece["item"])
	# Only what can be made on this surface (a grinding recipe needs a sandstone slab).
	var surf := str(spot["surface"])
	choices = choices.filter(func(rid: String): return (GameData.recipe(rid).get("surfaces", {}) as Dictionary).is_empty() or GameData.recipe(rid)["surfaces"].has(surf))
	if Durability.fraction(piece) >= 0.999:
		choices = choices.filter(func(rid: String): return GameData.recipe(rid)["kind"] != "repair")
	choices = choices.filter(func(rid: String): return Crafting.metal_ok(GameData.recipe(rid), piece))   # bronze-only work (question 3469)
	choices = choices.filter(func(rid: String): return not HandAssembly.hands_only(GameData.recipe(rid)))   # joined in the hands (Block, 2026-12-26)
	choices = choices.filter(func(rid: String): return not StoneStriking.is_struck(rid))   # struck in the hand on rock (Block, 2026-12-28)
	# The same stock as last time: choose what was made from it then, so a
	# run of spear shafts takes one choice (Block, 2026-12-19; CraftChoices).
	# Nothing is started, so E still changes it.
	var last := CraftChoices.last_pick(a, pid, str(piece["item"]))
	if choices.size() > 1 and choices.has(last) and (BuildSites.on_bench(last) or not BuildSites.is_big(last)) and Crafting.choose(a.entities.get_entity(id), last) == "":
		if BuildSites.on_bench(last):
			BuildSites.open_bench(a, pid, a.entities.get_entity(id))
		a.entities.changed(id)
		a.feedback.emit(pid, again_text(piece["item"], spot.get("where", "down"), last, nm))
		return {"ok": true, "action": "workpiece", "id": id, "position": pos, "surface": spot["surface"], "recipe": last}
	if choices.size() == 1:
		var only := choose(a, pid, id, choices[0])
		if str(only.get("action", "")) == "plan":
			return only   # a big thing: it goes where its outline is set (BuildSites)
	a.feedback.emit(pid, next_step_text(piece["item"], spot.get("where", "down"), choices, nm))
	return {"ok": true, "action": "workpiece", "id": id, "position": pos, "surface": spot["surface"]}


## The same read-only refusal used by the action and the crosshair hint.
static func lay_refusal(a: GameAuthority, pid: int, st: Dictionary, spot: Dictionary) -> String:
	var why := Crafting.refuse_lay(st)
	if why != "":
		return why
	if StackState.filled(st):
		return full_refusal(st)
	if spot.has("error"):
		return str(spot["error"])
	if Looms.loom_only(str(st["item"])) and str(spot["surface"]) != Looms.SURFACE:
		return "Spun thread is woven on a loom: right-click it onto a warp-weighted loom."
	if st.has("prepared"):
		return "It's ready to haft: hold it in your off-hand (F) and the handle in your hand, then hold R."
	var hands := HandAssembly.lay_refusal(str(st["item"]), str(spot.get("surface", "")))
	if hands != "":
		return hands   # all it makes here is joined in the hands (Block, 2026-12-26)
	var pos: Vector3 = spot["pos"]
	if not a._in_reach(pid, pos):
		return "Too far away."
	for e in a.entities.within_xz(pos, MIN_GAP, ["workpiece"]):
		if (e["pos"] as Vector3).distance_to(pos) < MIN_GAP:
			return "There's already a workpiece there."
	return ""


## Why a vessel with something in it is no part and no stock.
static func full_refusal(st: Dictionary) -> String:
	return "Empty the %s first: what is in it would be lost." % ItemDefs.stack_name(st).to_lower()


## The message after laying stock down: what it is on ("on the stump") and
## what to do next.
static func next_step_text(item: String, where: String, choices: Array, called := "") -> String:
	var head := "Laid the %s %s." % [(called if called != "" else ItemDefs.item_name(item)).to_lower(), where]
	if choices.size() != 1:
		return head + " Press E on it to choose what to make."
	var r := GameData.recipe(choices[0])
	var made: String = r["name"]
	if r["kind"] == "pattern":
		return head + " Strike off the material outside the gold outline on it (left click, from the rim in) to make: %s. R turns the outline, right click moves it." % made
	if Twisting.is_twist(r):
		return head + " Twist it into %s where it lies: left click twists each turn, right click wraps it over the next strand." % made
	if r["kind"] == "weave":
		return head + " Press E on it to weave it into: %s (left click over, right click under)." % made
	if r["kind"] == "coil":
		return head + " Press E on it to build it into: %s (left click lays each coil, right click smooths it in)." % made
	if not Smithing.recipe_cfg(str(choices[0])).is_empty():
		return "%s %s" % [head, FORGE_NEXT % made.get_slice(" (", 0)]
	var first: Dictionary = Crafting.stages(r)[0]
	var hand := "with an empty hand or any tool" if first.get("tool", "") == "" else "with %s selected" % Crafting.tool_word(first)
	return head + " Hold left mouse on it %s: %s. E on it shows every step." % [hand, str(first["verb"]).to_lower()]


## The message after laying stock that was set to last time's recipe.
const FORGE_NEXT := "Heat it in the coals (right click lifts it, right click on the fire lays it in), then hammer it to the gold outline: %s."


static func again_text(item: String, where: String, rid: String, called := "") -> String:
	var r := GameData.recipe(rid)
	var head := "Laid the %s %s, set to make %s again (E to choose something else)." % [(called if called != "" else ItemDefs.item_name(item)).to_lower(), where, str(r["name"]).get_slice(" (", 0).to_lower()]
	if not Crafting.is_steps(r):
		return head
	if not Smithing.recipe_cfg(rid).is_empty():
		return "%s Heat it in the coals, then hammer it to the gold outline." % head
	var first: Dictionary = Crafting.stages(r)[0]
	var hand := "with an empty hand or any tool" if first.get("tool", "") == "" else "with %s selected" % Crafting.tool_word(first)
	return head + " Hold left mouse on it %s: %s." % [hand, str(first["verb"]).to_lower()]


## Where a workpiece would lie: {"pos", "surface"} or {"error"}.
static func surface_at(a: GameAuthority, target: Dictionary) -> Dictionary:
	match target.get("kind", ""):
		"voxel":
			var n: Vector3i = target["normal"]
			if n != Vector3i(0, 1, 0):
				return {"error": "Aim at the top of the ground, a rock, a stump or a log to lay it there, not at a side."}
			var mc: Vector3i = target["micro"]
			var slab := GroundStone.slab_spot(a, mc, target)
			if not slab.is_empty():
				return slab   # a sandstone grinding slab (M5 leftovers)
			var above := mc + Vector3i(0, 1, 0)
			if a.world.get_micro(above.x, above.y, above.z) != VoxelDefs.AIR:
				return {"error": "No room on top."}
			var m := a.world.get_micro(mc.x, mc.y, mc.z)
			var surf := "stone" if VoxelDefs.harvest_class(m) == VoxelDefs.CLASS_STONE else "ground"
			var hit: Vector3 = target.get("position", GameAuthority.micro_center(mc))
			var c := GameAuthority.micro_center(mc)
			return {"pos": Vector3(clampf(hit.x, c.x - 0.2, c.x + 0.2), (mc.y + 1) * VoxelDefs.MICRO_SIZE,
				clampf(hit.z, c.z - 0.2, c.z + 0.2)), "surface": surf,
				"where": "on the rock" if surf == "stone" else "on the ground"}
		"entity":
			var e := a.entities.get_entity(int(target["id"]))
			if Looms.is_loom(e):
				return Looms.spot(a, int(target["id"]), e)   # spun thread warps a loom (Looms)
			if Anvils.is_anvil(e):
				return Anvils.spot(e)   # hot work on an anvil's face (question 99803)
			if PoleLathes.is_lathe(e):
				return PoleLathes.spot(a, int(target["id"]), e)   # stock between a pole lathe's centres (docs/design/lathes.md)
			match e.get("type", ""):
				"stump":
					return {"pos": (e["pos"] as Vector3) + Vector3(0, float(e["height"]), 0), "surface": "wood", "where": "on the stump"}
				"log":
					var hit: Vector3 = target.get("position", e["pos"])
					return {"pos": Vector3(hit.x, float((e["pos"] as Vector3).y) + float(e["radius"]), hit.z), "surface": "wood", "where": "on the log"}
	return {"error": "Lay it on the ground, a rock, a stump or a log."}


static func _reach_wp(a: GameAuthority, pid: int, id: int) -> Dictionary:
	var e := a.entities.get_entity(id)
	if e.get("type", "") != "workpiece":
		return {}
	if not a._in_reach(pid, a._closest_on(pid, BuildParts.aabb(e)) if BuildSites.is_site(e) else e["pos"] as Vector3):
		a._fail(pid, "Too far away.")
		return {}
	return e


static func choose(a: GameAuthority, pid: int, id: int, rid: String) -> Dictionary:
	var e := _reach_wp(a, pid, id)
	if e.is_empty():
		return a._fail(pid, "")
	if BuildSites.is_site(e) and str(e["recipe"]) != rid:
		if not BuildSites.untouched(e):
			return a._fail(pid, "Work has started on it; finish it or take it apart.")
		BuildSites.close_bench(e)
	var why := Crafting.choose(e, rid) if not e.has("in_fire") else "Lift it out of the coals and lay it on an anvil to choose what to make."
	if why != "":
		return a._fail(pid, why)
	if BuildSites.is_big(rid) and not BuildSites.is_site(e) and not Crafting.started(e):
		if not BuildSites.on_bench(rid):
			return BuildSites.plan(a, pid, id, e, rid)
		BuildSites.open_bench(a, pid, e)
	ClayForm.face_fire(a, e)
	e.erase("opt")
	a.entities.changed(id)
	CraftChoices.remember(a, pid, str(e["src"]["item"]), rid)
	var r := Crafting.recipe_of(e)
	var miss := missing(a, pid, Crafting.all_uses(r, glue_carried(a, pid, r)), bool(r.get("dry_wood", false)))
	if miss != "":
		a.feedback.emit(pid, "%s also needs %s as you work, carried or in a pile beside you." % [r["name"], miss])
	return {"ok": true, "action": "choose", "recipe": rid}


## Before the first strike: move, turn or flip the outline on the stock; or do
## the optional step it waits at (APPLY).
static func orient(a: GameAuthority, pid: int, id: int, op: String) -> Dictionary:
	var e := _reach_wp(a, pid, id)
	if e.is_empty():
		return a._fail(pid, "")
	if Smithing.handles(e):
		return Smithing.turn(a, pid, id, e, op == "flip_fit")   # stood on end, hung over the edge (Block, 2026-12-28)
	if op == APPLY:
		return _apply_optional(a, pid, id, e)
	var why := Crafting.orient(e, op)
	if why != "":
		return a._fail(pid, why)
	a.entities.changed(id)
	return {"ok": true, "action": "orient", "op": op, "flaws_inside": Crafting.flaws_in_outline(e)}


## Pattern work: knock or carve away one cell with the held tool.
static func strike(a: GameAuthority, pid: int, id: int, cell: int) -> Dictionary:
	var e := _reach_wp(a, pid, id)
	if e.is_empty():
		return a._fail(pid, "")
	if Smithing.handles(e):
		return Smithing.strike(a, pid, id, e, cell)   # hot metal is shaped where it is struck (Block, 2026-12-28)
	var why := Crafting.refuse_strike(e, cell)
	if why != "":
		return a._fail(pid, why)
	var r := Crafting.recipe_of(e)
	var drawn := ToolSwap.draw(a, pid, r)   # the wrong thing in hand: take the best tool out (Block, 2026-12-28)
	if not drawn.is_empty():
		return drawn
	var ht := a.held_tool(pid)
	var busy := Hands.craft_reason(a, pid, ht[0], str(r.get("tool", "")))
	if busy != "":
		return a._fail(pid, busy)
	if not Crafting.tool_ok(r, ht[0]):
		return a._fail(pid, "Hold %s on the hotbar to do this." % Crafting.tool_word(r))
	if not a._rate_ok(pid, Crafting.strike_seconds(r, ht[0], ht[1], ht[2])):
		return {"ok": false, "reason": "rate"}
	var kind := Skills.kind_of(r)
	var lv := a.skill_level(pid, kind)
	var res := Crafting.strike(e, cell, ht[1], lv, ht[0])
	var out := {"ok": true, "action": "strike", "mistake": res["mistake"], "extra": res["extra"],
		"progress": Crafting.progress(e)}
	var parts: Array = ((e["src"] as Dictionary).get("state", {}) as Dictionary).get("parts", [])
	if not parts.is_empty():   # flint rings, limestone thuds (MaterialCues)
		out["stone"] = str((parts[0] as Dictionary).get("material", ""))
	var along := int(res["extra"]) >= 0 and (e.get("flaws", []) as Array).has(int(res["extra"]))
	if int(res["mistake"]) > 0:
		a.feedback.emit(pid, "%s took off part of the outline (mistakes %d of %d allowed)." % [
			"It broke along a flaw and" if along else "That", int(e["mistakes"]), int(r.get("max_mistakes", 3))])
	elif along:
		a.feedback.emit(pid, "It broke along a flaw, but clear of the outline.")
	if int(res["loose"]) > 0:
		out["loose"] = int(res["loose"])
		if not res["done"]:
			a.feedback.emit(pid, "A loose piece of waste falls away.")
	a._wear_held(pid, ht[0], -1, out)
	_practice(a, pid, kind, float(Skills.cfg()["xp_per_action"]))
	if res["ruined"]:
		_ruin(a, pid, id, e, kind, out)
		return out
	if res["done"]:
		return _finish(a, pid, id, e, ht, out)
	a.entities.changed(id)
	return out


## Weaving: pass the weft over (left click) or under (right click) one
## crossing of the row being worked.
static func weave(a: GameAuthority, pid: int, id: int, cell: int, over: bool) -> Dictionary:
	var e := _reach_wp(a, pid, id)
	if e.is_empty():
		return a._fail(pid, "")
	if Coiling.is_coil(Crafting.recipe_of(e)):
		return coil(a, pid, id, e, cell, over)
	if ClayForm.applies(e):
		return ClayForm.work(a, pid, id, e, cell, over)   # clay laid and smoothed as a coil is
	var why := Weaving.refuse(e, cell)
	if why != "":
		return a._fail(pid, why)
	var r := Crafting.recipe_of(e)
	var ht := a.held_tool(pid)
	var busy := Hands.busy_reason(a, pid, ht[0], str(Twisting.words(r)["work"]))
	if busy != "":
		return a._fail(pid, busy)
	# Check the remaining stock before changing a crossing, not after the
	# final crossing is committed: materials may have been spent since starting.
	var miss := missing(a, pid, r.get("extras", {}))
	if miss != "":
		return a._fail(pid, "You need %s to %s this." % [miss, "twist" if Twisting.is_twist(r) else "weave"])
	if not a._rate_ok(pid, Crafting.strike_seconds(r, ht[0], ht[1], ht[2])):
		return {"ok": false, "reason": "rate"}
	var res := Weaving.cross(e, cell, over)
	var out := {"ok": true, "action": "twist" if Twisting.is_twist(r) else "weave", "mistake": res["mistake"], "progress": Weaving.progress(e)}
	var kind := Skills.kind_of(r)
	_practice(a, pid, kind, float(Skills.cfg()["xp_per_action"]))
	if res["mistake"]:
		a.feedback.emit(pid, Twisting.mistake_line(r, over, int(e["mistakes"])))
	if res["ruined"]:
		var nm := ItemDefs.stack_name(e["src"]).to_lower()
		a.entities.remove(id)
		Looms.on_removed(a, e)
		_give_or_drop(a, pid, (e["src"] as Dictionary).duplicate(true), e["pos"])
		a.inventory_changed.emit(pid)
		a.feedback.emit(pid, str(Twisting.words(r)["undo"]) % nm)
		Ownership.tell_owner(a, e, pid, "unpicked your %s weave after too many mistakes; the %s went to them." % [nm, nm])
		out["ruined"] = true
		return out
	if res["done"]:
		var fin := _finish(a, pid, id, e, ht, out)
		Looms.on_removed(a, e)   # the finished cloth leaves the loom bare
		return fin
	a.entities.changed(id)
	Looms.on_removed(a, e)   # the cloth grows on the loom
	return out


## Coil-built pottery (Coiling): lay the coil of the row being built out to
## this cell (left click, lay) or smooth the last coil in (right click). Sent
## as request_craft_weave, whose "over" is the left click.
static func coil(a: GameAuthority, pid: int, id: int, e: Dictionary, cell: int, lay: bool) -> Dictionary:
	var why := Coiling.refuse(e, cell, lay)
	if why != "":
		return a._fail(pid, why)
	var r := Crafting.recipe_of(e)
	var ht := a.held_tool(pid)
	if not a._rate_ok(pid, Crafting.strike_seconds(r, ht[0], ht[1], ht[2])):
		return {"ok": false, "reason": "rate"}
	var miss := missing(a, pid, r.get("extras", {}))
	if miss != "":
		return a._fail(pid, "You need %s to build this pot." % miss)
	if Coiling.laid_count(e) == 0 and lay:
		Pottery.knead_temper(a, pid, e)
	var res := Coiling.work(e, cell, lay)
	var out := {"ok": true, "action": "coil", "mistake": int(res["mistake"]) > 0, "progress": Coiling.progress(e)}
	_practice(a, pid, Skills.kind_of(r), float(Skills.cfg()["xp_per_action"]))
	if int(res["mistake"]) > 0:
		a.feedback.emit(pid, "%s (mistakes %d of %d allowed)." % [
			"The wall sags out over the coil below" if bool(res["sag"]) else "That coil makes the wall uneven",
			int(e["mistakes"]), int(r.get("max_mistakes", 3))])
	if res["ruined"]:
		var nm := ItemDefs.stack_name(e["src"]).to_lower()
		a.entities.remove(id)
		_give_or_drop(a, pid, (e["src"] as Dictionary).duplicate(true), e["pos"])
		var filler := _taken_stacks(e)   # kneaded in with the first coil and lost with the wall (Coiling)
		a.inventory_changed.emit(pid)
		a.feedback.emit(pid, "Too many mistakes: the wall slumps and the pot collapses. You knead the %s back into a lump%s." % [nm,
			"" if filler.is_empty() else ", but the %s kneaded into it is lost" % ItemDefs.stack_name(filler[0]).to_lower()])
		Ownership.tell_owner(a, e, pid, "let your pot collapse after too many mistakes; the %s went to them." % nm)
		out["ruined"] = true
		return out
	if res["done"]:
		e["seams"] = Coiling.seams(e)
		Pottery.burnish_on_finish(a, pid, e)
		return _finish(a, pid, id, e, ht, out)
	a.entities.changed(id)
	return out


## A recipe's `tool_bonus` ({form, action, name, mult}): a named quality
## bonus when every stage worked with `action` was done with a tool of that
## `form` (posts, beams and planks dressed with the adze; Block, question 187).
static func _note_tool_form(r: Dictionary, sg: Dictionary, tool_id: String, e: Dictionary) -> void:
	var tb: Dictionary = r.get("tool_bonus", {})
	if tb.is_empty() or str(sg.get("tool", "")) != str(tb.get("action", "")):
		return
	if ToolDefs.form_of(tool_id) == str(tb.get("form", "")):
		e["tool_form_n"] = int(e.get("tool_form_n", 0)) + 1
	else:
		e["tool_form_miss"] = true


static func _apply_tool_bonus(r: Dictionary, e: Dictionary) -> void:
	var tb: Dictionary = r.get("tool_bonus", {})
	if tb.is_empty() or int(e.get("tool_form_n", 0)) == 0 or bool(e.get("tool_form_miss", false)):
		return
	var bs: Array = e.get("bonuses", [])
	bs.append([str(tb.get("name", "Well dressed")), float(tb.get("mult", 1.0))])
	e["bonuses"] = bs


## Too many mistakes: the piece is gone, but knapping leaves salvage.
static func _ruin(a: GameAuthority, pid: int, id: int, e: Dictionary, kind: String, out: Dictionary) -> void:
	var salvage := Crafting.salvage_stacks(e)
	a.entities.remove(id)
	_practice(a, pid, kind, float(Skills.cfg()["xp_per_finish"]) * 0.5)
	out["ruined"] = true
	out["salvage"] = salvage
	var nm := ItemDefs.stack_name(e["src"]).to_lower()
	Ownership.tell_owner(a, e, pid, "ruined your half-worked %s." % nm)
	if salvage.is_empty():
		a.feedback.emit(pid, "Too many mistakes: the %s is ruined." % nm)
		return
	var got := PackedStringArray()
	for st in salvage:
		got.append(Inventory.label(st))
		_give_or_drop(a, pid, st, e["pos"])
	a.inventory_changed.emit(pid)
	a.feedback.emit(pid, "Too many mistakes: the %s is ruined. You save %s." % [nm, ", ".join(got)])


## A stroke more on a patch that is done: a warning, then it is worn thin.
static func _worn(a: GameAuthority, pid: int, id: int, e: Dictionary, look: Dictionary, did: Array, spot: int) -> Dictionary:
	var got := HandMoves.wear(e, look, did, spot)
	if got == "warn":
		a.feedback.emit(pid, str(look.get("warn", "That patch is done: go on to the next, or it wears thin.")))
	elif got == "thin":
		a.feedback.emit(pid, str(look.get("worn", "You wore that patch thin: a little less quality.")))
		a.entities.changed(id)
	return {"ok": false, "reason": "spot"} if got == "" else {"ok": true, "action": "craft", "progress": Crafting.progress(e), "stage": int(e.get("stage", 0)), "move": str(look["move"]), "of": ProcessSounds.material_of(e)}


## Steps and repair work: one swing (hold LMB on the workpiece) on the
## current stage. `spot`: the place on the piece it was aimed at (HandMoves),
## -1 for the next one; `over`: staying on a patch that is done (HandMoves.wear).
## `parts`: how many places it finishes when that is known already, and `share`
## of a swing's time it takes (ClayForm's smoothing: half).
static func swing(a: GameAuthority, pid: int, id: int, spot := -1, over := false, parts := 0, share := 1.0) -> Dictionary:
	var e := _reach_wp(a, pid, id)
	if e.is_empty():
		return a._fail(pid, "")
	var r := Crafting.recipe_of(e)
	if r.is_empty():
		return a._fail(pid, "Press E to choose what to make from it." if not e.has("in_fire") else Smithing.strike_refusal(a, e))
	if Smithing.handles(e):
		var no := Smithing.strike_refusal(a, e)
		return a._fail(pid, no if no != "" else "Aim at the part of it you want to strike.")
	if r["kind"] == "pattern" or r["kind"] == "weave" or r["kind"] == "coil":
		return a._fail(pid, "Aim at a cell on its edge to strike it, or press E for the outline." if r["kind"] == "pattern" else "Press E to work it.")
	if HandAssembly.staged(r) and HandAssembly.hands_from(r) > 0 and int(e.get("stage", 0)) == HandAssembly.hands_from(r) and int(e["hits"]) == 0:
		return HandAssembly.prepare(a, pid, id, e, {"ok": true, "action": "craft"})   # a trip hammer did the ground stages (Machines)
	var ht := a.held_tool(pid)
	if asks(a, pid, e):
		return _leave_out(a, pid, id, e, ht)
	var sg := BuildSites.rest(e, stage_variant(a, pid, Crafting.current_stage(e)))
	var unset := BuildSites.stroke_refusal(e, spot) if BuildSites.is_site(e) else ""
	if unset != "":
		return a._fail(pid, unset)
	var iron := IronHeat.applies(e, sg)
	var drawn := {} if iron and ht[0] == ToolDefs.HAND else ToolSwap.draw(a, pid, sg)   # an empty hand reheats iron
	if not drawn.is_empty():
		return drawn
	var busy := Hands.craft_reason(a, pid, ht[0], str(sg.get("tool", "")))
	if busy != "":
		return a._fail(pid, busy)
	if iron:
		var cold := IronHeat.refusal(a, e)   # iron only beside a blown forge hearth (question 99802)
		if cold != "":
			return a._fail(pid, cold)
		if str(sg.get("tool", "")) != "" and ht[0] == ToolDefs.HAND:
			return IronHeat.reheat(a, pid, id, e)   # an empty hand puts it back in the fire (question 99804)
	var unmet := RecipeRequirements.stage_say(a, pid, r, sg, RecipeRequirements.GROUND, e["pos"], ["fire"] if iron else [])
	if unmet != "":
		return a._fail(pid, unmet)
	var uses: Dictionary = sg.get("uses", {})
	var dry := bool(r.get("dry_wood", false))
	var look := HandMoves.stage_look(e)
	var did := HandMoves.done(e, int(e["hits"]), int(sg["hits"]))
	if over and spot >= 0 and did.has(spot) and a._rate_ok(pid, Crafting.strike_seconds(sg, ht[0], ht[1], ht[2])):
		return _worn(a, pid, id, e, look, did, spot)
	if not look.is_empty() and HandMoves.refused(did, int(sg["hits"]), spot):
		return {"ok": false, "reason": "spot"}   # that place is done already
	if not a._rate_ok(pid, Crafting.strike_seconds(sg, ht[0], ht[1], ht[2]) * share):
		return {"ok": false, "reason": "rate"}
	var per := maxi(MetalHammer.per_blow(sg, ht[0]), SmithTongs.per_blow(a, pid, sg))   # smith's tongs hold the hot piece (question 4410)
	per += Anvils.extra_blows(e, sg)   # the iron anvil takes fewer blows (question 99803)
	var step := mini(per, int(sg["hits"]) - int(e["hits"]))   # a metal hammer takes fewer blows (question 3464)
	var worked := 1   # places worked with this swing: each wears the tool and is practice
	var untidy := false   # a place left loose by being worked out of turn
	if not look.is_empty():
		if parts > 0:
			step = mini(parts, int(sg["hits"]) - int(e["hits"]))
		elif spot >= 0:
			step = mini(maxi(step, HandMoves.pace(a.skill_level(pid, Skills.kind_of(sg)))), int(sg["hits"]) - int(e["hits"]))
		worked = maxi(1, step)
		var at_site := BuildSites.stroke(e, did, spot, worked) if BuildSites.is_site(e) else []
		if not at_site.is_empty():
			step = int(at_site[0])
			worked = step
		var loose := int(at_site[1]) if not at_site.is_empty() else HandMoves.stroke(did, int(sg["hits"]), spot, worked, bool(look.get("order", false)))
		untidy = loose > 0
		e["spots"] = did
		e.erase("over")
		e.erase("lay")
		if loose > 0:
			e["rough"] = int(e.get("rough", 0)) + loose
	e["hits"] = int(e["hits"]) + maxi(1, step)
	ColdWork.hit(e, sg, maxi(1, step))
	if e.has("lathe"):
		PoleLathes.stroked(a, e)   # its treadle goes down and the pole pulls it back
	if iron:
		IronHeat.after_hit(a, pid, e, sg, maxi(1, step))   # the piece heats in the fire or cools under the hammer (question 99804)
	var out := {"ok": true, "action": "craft", "progress": Crafting.progress(e), "stage": int(e.get("stage", 0)), "of": ProcessSounds.material_of(e)}
	if not look.is_empty():
		out["move"] = str(look["move"])   # its sound and chips
		out["untidy" if untidy else "tidy"] = true
	if sg.get("tool", "") != "":
		a._wear_held(pid, ht[0], -1, out, float(worked))
	_practice(a, pid, Skills.kind_of(sg), float(Skills.cfg()["xp_per_action"]) * worked)
	if int(e["hits"]) < int(sg["hits"]):
		a.entities.changed(id)
		return out
	# The stage is done: take what it uses, then move on or finish.
	var taken: Dictionary = e.get("taken", {})
	var used := []
	for k in uses:
		var got: Array = taken.get(k, [])
		var now: Array = _take(a, pid, k, int(uses[k]), dry)
		got.append_array(now)
		taken[k] = got
		note_taken_by(e, k, pid, now.size())
		used.append([k, now.size()])
	e["taken"] = taken
	if not uses.is_empty():
		a.inventory_changed.emit(pid)
	if sg.has("glue"):
		var glued_by: Array = []
		for k in uses:
			glued_by.append_array(taken.get(k, []))
		e["glued"] = PoorBatch.glue(float(sg["glue"]), glued_by)
		e["glued_with"] = (sg["uses"] as Dictionary).keys()[0] if not (sg.get("uses", {}) as Dictionary).is_empty() else ""
	if bool(sg.get("seal", false)):
		e["sealed"] = true
	if sg.has("bonus"):
		# An optional step that improves the piece (brushing a pelt clean).
		var bs: Array = e.get("bonuses", [])
		bs.append([str(sg["bonus"][0]), float(sg["bonus"][1])])
		e["bonuses"] = bs
	if sg.has("flag"):
		var fl: Array = e.get("flags", [])
		fl.append(str(sg["flag"]))   # carried onto the finished stack (stuffed with grass)
		e["flags"] = fl
	_note_tool_form(r, sg, ht[0], e)
	MetalHammer.note_stage(sg, ht[0], e)
	var ss := Crafting.stages(r)
	if int(e.get("stage", 0)) + 1 >= ss.size():
		return _finish(a, pid, id, e, ht, out)
	if sg.get("tool", "") != "":
		var tq: Array = e.get("stage_tq", [])
		tq.append(float(ht[1]))
		e["stage_tq"] = tq
	_next_stage(e)
	if BuildSites.is_site(e):
		BuildSites.next_stage(e, used)
		a.feedback.emit(pid, "Done: %s. %s" % [str(sg["verb"]).to_lower(), BuildSites.next_words(e)])
		out["stage_done"] = true
		a.entities.changed(id)
		return out
	if HandAssembly.staged(r) and int(e["stage"]) == HandAssembly.hands_from(r):
		return HandAssembly.prepare(a, pid, id, e, out)   # the rest is hafted in the hands (Block, 2026-12-26)
	_say_next(a, pid, e, "Done: %s." % str(sg["verb"]).to_lower(), out)
	out["stage_done"] = true
	a.entities.changed(id)
	return out


static func _next_stage(e: Dictionary) -> void:
	e["stage"] = int(e.get("stage", 0)) + 1
	e["hits"] = 0
	for k in ["spots", "thin", "over", "opt"]:
		e.erase(k)
	ClayForm.clear(e)


## Say what comes after a step that was done or left out. At an optional one
## the held click pauses (HeldStop, until it is let go), so holding on never
## runs past the question.
static func _say_next(a: GameAuthority, pid: int, e: Dictionary, head: String, out: Dictionary) -> void:
	var nxt := Crafting.current_stage(e)
	if asks(a, pid, e):
		out["stop"] = true
		out["release"] = true
		a.feedback.emit(pid, "%s The next step is optional: right click to %s, or hold left click to leave it out." % [head, lower_first(optional_words(a, pid, e))])
		return
	var need := "" if (nxt.get("uses", {}) as Dictionary).is_empty() else " (uses %s)" % Crafting._uses_text(stage_variant(a, pid, nxt)["uses"])
	var tool_txt := "" if nxt.get("tool", "") == "" else ", with %s" % Crafting.tool_word(nxt)
	a.feedback.emit(pid, "%s Next: %s%s%s." % [head, str(nxt["verb"]).to_lower(), tool_txt, need])


static func lower_first(t: String) -> String:
	return t.left(1).to_lower() + t.substr(1)


# --- optional steps (Block, 2026-12-28) --------------------------------------
# "Optional glue/pitch stages: pause with a clear prompt (Apply glue/pitch
# [RMB] for higher quality, or hold [LMB] / skip), never auto-skip." The piece
# keeps the answer in e["opt"]: {"s": stage, "do": right clicked to do it,
# "n": strokes held to leave it out}.

## Does this piece wait at an optional step for the player to say whether to
## do it? Not once it is under way, nor when a step that only takes a tool
## (brushing, stitching) has that tool held to it.
static func asks(a: GameAuthority, pid: int, e: Dictionary) -> bool:
	var r := Crafting.recipe_of(e)
	if r.is_empty() or str(r["kind"]) != "steps" or int(e.get("hits", 0)) > 0 or Smithing.handles(e):
		return false
	var sg := Crafting.current_stage(e)
	if sg.is_empty() or not Crafting.optional_now(e, sg):
		return false
	if not Crafting.tool_ok(sg, a.held_tool(pid)[0]):
		return true
	if (sg.get("uses", {}) as Dictionary).is_empty():
		return false
	var opt: Dictionary = e.get("opt", {})
	if int(opt.get("s", -1)) != int(e.get("stage", 0)) or not bool(opt.get("do", false)):
		return true
	return missing(a, pid, stage_variant(a, pid, sg)["uses"], bool(r.get("dry_wood", false))) != ""


## What the optional step does and takes: "Glue the head into the socket with
## warm pitch for higher quality (uses 1 birch tar)".
static func optional_words(a: GameAuthority, pid: int, e: Dictionary) -> String:
	return stage_words(stage_variant(a, pid, Crafting.current_stage(e)))


static func stage_words(sg: Dictionary) -> String:
	var good := ""
	if sg.has("glue") or sg.has("bonus"):
		good = " for higher quality"
	elif str(sg.get("flag", "")) == "stuffed":
		good = " for more warmth"
	var uses: Dictionary = sg.get("uses", {})
	var takes := "uses %s" % Crafting._uses_text(uses) if not uses.is_empty() else "needs %s in hand" % Crafting.tool_word(sg)
	return "%s%s (%s)" % [str(sg["verb"]), good, takes]


## Why the optional step can't be done now, or "".
static func optional_refusal(a: GameAuthority, pid: int, e: Dictionary) -> String:
	return RecipeRequirements.stage_say(a, pid, Crafting.recipe_of(e), stage_variant(a, pid, Crafting.current_stage(e)), RecipeRequirements.GROUND, e["pos"])


## Right click at the question: do it. The click held on goes on to work it
## (Player), as holding left click then does.
static func _apply_optional(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if not asks(a, pid, e):
		return {"ok": false, "reason": ""}
	var why := optional_refusal(a, pid, e)
	if why != "":
		return a._fail(pid, why)
	ToolSwap.draw(a, pid, Crafting.current_stage(e))   # the brush or awl it is done with
	e["opt"] = {"s": int(e.get("stage", 0)), "do": true}
	a.entities.changed(id)
	return {"ok": true, "action": "orient", "op": APPLY}


## Left click held at the question: leave the step out, after SKIP_N strokes.
static func _leave_out(a: GameAuthority, pid: int, id: int, e: Dictionary, ht: Array) -> Dictionary:
	if not a._rate_ok(pid, SKIP_S):
		return {"ok": false, "reason": "rate"}
	var opt: Dictionary = e.get("opt", {})
	var at := int(e.get("stage", 0))
	var n := (int(opt.get("n", 0)) if int(opt.get("s", -1)) == at else 0) + 1
	var out := {"ok": true, "action": "leave_out", "progress": Crafting.progress(e), "stage": at}
	if n < SKIP_N:
		e["opt"] = {"s": at, "do": false, "n": n}
		a.entities.changed(id)
		return out
	var sg := Crafting.current_stage(e)
	_note_unbound(e, sg)
	if at + 1 >= Crafting.stages(Crafting.recipe_of(e)).size():
		e.erase("opt")
		return _finish(a, pid, id, e, ht, out)
	_next_stage(e)
	_say_next(a, pid, e, "Left out: %s." % lower_first(str(sg["verb"])), out)
	out["stage_done"] = true
	a.entities.changed(id)
	return out


## A stage with alternatives ("alt": [{"uses", "glue"}], such as ochre pitch
## instead of plain pitch): the first alternative the player has everything
## for replaces the stage's uses and glue; otherwise the stage as written.
static func stage_variant(a: GameAuthority, pid: int, sg: Dictionary) -> Dictionary:
	for alt in sg.get("alt", []):
		if missing(a, pid, alt.get("uses", {})) == "":
			var v := sg.duplicate()
			v["uses"] = alt["uses"]
			if alt.has("glue"):
				v["glue"] = alt["glue"]
			if alt.has("flag"):
				v["flag"] = alt["flag"]   # stuffed with down instead of grass
			if alt.has("bonus"):
				v["bonus"] = alt["bonus"]   # nailed or wired with copper instead of lashed (question 1905)
			return v
	return sg


## A binding left out because the piece is glued: glue alone holds, a little
## less well than glue and binding (Block, 2026-12-25).
static func _note_unbound(e: Dictionary, sg: Dictionary) -> void:
	if bool(sg.get("unless_glued", false)) and not bool(sg.get("optional", false)) and e.has("glued"):
		var bs: Array = e.get("bonuses", [])
		bs.append(Crafting.GLUE_ALONE.duplicate())
		e["bonuses"] = bs


## Does the player carry what any glue stage of this recipe uses (so a stage
## needed only unless glued can be left out)?
static func glue_carried(a: GameAuthority, pid: int, r: Dictionary) -> bool:
	for sg in Crafting.stages(r):
		if sg.has("glue") or (sg.get("alt", []) as Array).any(func(alt) -> bool: return (alt as Dictionary).has("glue")):
			var v := stage_variant(a, pid, sg)
			if v.has("glue") and missing(a, pid, v.get("uses", {})) == "":
				return true
	return false


## Seconds between swings or strikes on this workpiece with the held tool.
static func swing_seconds(a: GameAuthority, pid: int, e: Dictionary) -> float:
	var r := Crafting.recipe_of(e)
	if r.is_empty():
		return 0.0
	var sg: Dictionary = r if r["kind"] == "pattern" or r["kind"] == "weave" or r["kind"] == "coil" else Crafting.current_stage(e)
	var ht := a.held_tool(pid)
	if Smithing.handles(e):
		return Smithing.blow_seconds(ht) if Smithing.tool_kind(ht[0]) != "" else 0.0
	if asks(a, pid, e):
		return SKIP_S
	if not Crafting.tool_ok(sg, ht[0]):
		return 0.0
	return Crafting.strike_seconds(sg, ht[0], ht[1], ht[2])


## Pick an untouched workpiece back up, or abandon a started one.
static func take_back(a: GameAuthority, pid: int, id: int) -> Dictionary:
	var e := _reach_wp(a, pid, id)
	if e.is_empty():
		return a._fail(pid, "")
	if Smithing.keeps(a, e):
		return Smithing.lift(a, pid, id, e)   # hammered, burnt or hot metal comes back as it is
	if Crafting.started(e) or (BuildSites.is_site(e) and not BuildSites.untouched(e)):
		return _abandon(a, pid, id, e)
	if a.give_stack(pid, e["src"]) == 0:
		return a._fail(pid, a._room_for(pid, e["src"]["item"]))
	a.entities.remove(id)
	Looms.on_removed(a, e)
	Ownership.tell_owner(a, e, pid, "picked up the %s you laid out to work." % ItemDefs.stack_name(e["src"]).to_lower())
	return {"ok": true, "action": "take"}


## Abandon a started workpiece. Assembly, repair and weaving give back every
## part as it went in, the piece it started from and whatever finished steps
## used (Q16, answered by Block 2026-12-17); a knapped or carved piece has
## lost its cells, so it is gone. In co-op everything goes to whoever takes
## it apart, and whoever laid the piece or put parts in is told (Q530,
## answered by Block 2026-12-18).
static func _abandon(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var r := Crafting.recipe_of(e)
	var nm := ItemDefs.stack_name(e["src"]).to_lower()
	a.entities.remove(id)
	Looms.on_removed(a, e)
	if r.is_empty() or r["kind"] == "pattern":
		a.feedback.emit(pid, "You abandon the half-worked %s." % nm)
		Ownership.tell_owner(a, e, pid, "abandoned your half-worked %s." % nm)
		return {"ok": true, "action": "abandon", "returned": []}
	var back: Array = [(e["src"] as Dictionary).duplicate(true)]
	back.append_array(_taken_stacks(e))
	var names := PackedStringArray()
	for st in back:
		_give_or_drop(a, pid, st, e["pos"])
		names.append(Inventory.label(st))
	a.inventory_changed.emit(pid)
	a.feedback.emit(pid, "You take the %s apart and get back %s." % [nm, ", ".join(names)])
	for who in contributors(e):
		if who == Ownership.owner_of(e):
			Ownership.tell(a, who, pid, "took apart your %s and kept the parts." % nm)
		else:
			Ownership.tell(a, who, pid, "took apart the %s you put parts into and kept the parts." % nm)
	return {"ok": true, "action": "abandon", "returned": back}


## Copies of every part put into workpiece `e` so far.
static func _taken_stacks(e: Dictionary) -> Array:
	var out := []
	var taken: Dictionary = e.get("taken", {})
	for k in taken:
		for st in taken[k]:
			out.append((st as Dictionary).duplicate(true))
	return out


## Everyone who laid workpiece `e` or put a part into it, once each, the
## one who laid it first (none for pieces from before co-op recorded it).
static func contributors(e: Dictionary) -> Array:
	var out: Array = []
	if int(e.get("by", 0)) > 0:
		out.append(int(e["by"]))
	var tb: Dictionary = e.get("taken_by", {})
	for k in tb:
		for w in tb[k]:
			if int(w) > 0 and not out.has(int(w)):
				out.append(int(w))
	return out


## Record who put `n` stacks of part `k` into workpiece `e` ("taken_by",
## beside "taken", same order), so they can be told if it is taken apart.
static func note_taken_by(e: Dictionary, k: String, pid: int, n: int) -> void:
	var tb: Dictionary = e.get("taken_by", {})
	var who: Array = tb.get(k, [])
	for i in n:
		who.append(pid)
	tb[k] = who
	e["taken_by"] = tb


## "2 more cordage, 1 more haft" for what the inventory lacks, or "".
## dry: wooden items count only when dry (fire drill recipes, "dry_wood").
## What an optional stage lacks, or "": the items it uses, or (a stage done
## with a tool, such as brushing with a grass brush) any carried tool for it.
static func optional_unmet(a: GameAuthority, pid: int, sg: Dictionary) -> String:
	var uses: Dictionary = sg.get("uses", {})
	if not uses.is_empty():
		var m := missing(a, pid, uses)
		return Crafting._uses_text(uses) if m != "" else ""
	var need := str(sg.get("tool", ""))
	if need == "":
		return ""
	for pair in Inventory.with_belt(a.inventory(pid)):
		if Crafting.tool_ok(sg, str(pair[1]["item"])):
			return ""
	return Crafting.tool_word(sg).trim_prefix("a ").trim_prefix("an ")


static func missing(a: GameAuthority, pid: int, uses: Dictionary, dry := false) -> String:
	var miss := PackedStringArray()
	for k in uses:
		if LiquidUses.is_use(k):
			var drawn := LiquidUses.count(a, pid, k)   # liquid honey in a carried container (Q1332)
			if drawn < int(uses[k]):
				miss.append("%d more %s (poured from a container)" % [int(uses[k]) - drawn, LiquidUses.name_of(k)])
			continue
		var have := _count_dry(a, pid, k) if dry else Inventory.count_free(a.inventory(pid), k)
		if have < int(uses[k]):
			have += NearPiles.count(a, pid, k, dry)   # and what lies beside the player (Block, 2026-12-28)
		if have < int(uses[k]):
			miss.append("%d more %s%s" % [int(uses[k]) - have, "dry " if dry and _is_wood(k) else "", ItemDefs.item_name(k).to_lower()])
	return ", ".join(miss)


static func _is_wood(item_id: String) -> bool:
	var parts: Array = GameData.item(item_id).get("parts", [])
	return not parts.is_empty() and GameData.material(parts[0].get("default", "")).get("category", "") == "wood"


static func _count_dry(a: GameAuthority, pid: int, item_id: String) -> int:
	var n := 0
	for pair in Inventory.stacks(a.inventory(pid)):
		var st: Dictionary = pair[1]
		if st["item"] == item_id and Fires.stack_dry(st):
			n += int(st["count"])
	return n


## Take n of an item from the inventory, and what that lacks from the piles
## beside the player (NearPiles); with dry, only dry stacks.
static func _take(a: GameAuthority, pid: int, item_id: String, n: int, dry: bool) -> Array:
	var out := _take_carried(a, pid, item_id, n, dry)
	if LiquidUses.is_use(item_id):
		return out
	for st in out:
		n -= int(st["count"])
	if n > 0:
		out.append_array(NearPiles.take(a, pid, item_id, n, dry))
	return out


static func _take_carried(a: GameAuthority, pid: int, item_id: String, n: int, dry: bool) -> Array:
	var inv := a.inventory(pid)
	if LiquidUses.is_use(item_id):
		return LiquidUses.take(a, pid, item_id, n)
	if not dry:
		return Inventory.take_item(inv, item_id, n)
	var removed := []
	var addrs := Inventory.addresses(inv)
	addrs.reverse()
	for addr in addrs:
		if n <= 0:
			break
		var st = Inventory.get_slot(inv, addr)
		if st != null and st["item"] == item_id and Fires.stack_dry(st):
			var p := Inventory.remove(inv, addr, n)
			n -= int(p["count"])
			removed.append(p)
	return removed


## Practice: experience for this kind of work, with a note every 5 levels.
static func _practice(a: GameAuthority, pid: int, kind: String, amount: float) -> void:
	if amount <= 0.0 or not a.players.has(pid):
		return
	var before := a.skill_level(pid, kind)
	amount = Teaching.practice_amount(a, pid, kind, amount)   # a more skilled player beside you
	Skills.add(a.players[pid], kind, amount)
	var after := a.skill_level(pid, kind)
	if floori(after / 5.0) > floori(before / 5.0):
		a.feedback.emit(pid, "Your %s is improving (%d)." % [Skills.kind_name(kind).to_lower(), floori(after / 5.0) * 5])


static func _give_or_drop(a: GameAuthority, pid: int, st: Dictionary, pos: Vector3) -> int:
	var n := a.give_stack(pid, st)
	if n < int(st["count"]):
		var rest := st.duplicate(true)
		Inventory.drop_front(rest, n)
		return a._spawn_item(rest, pos)
	return -1


static func _finish(a: GameAuthority, pid: int, id: int, e: Dictionary, ht: Array, out: Dictionary) -> Dictionary:
	var r := Crafting.recipe_of(e)
	var extras := {}
	if r["kind"] == "pattern" or r["kind"] == "weave" or r["kind"] == "coil":
		var ex: Dictionary = r.get("extras", {})
		var miss := missing(a, pid, ex)
		if miss != "":
			a.entities.changed(id)
			return a._fail(pid, "You need %s to finish it." % miss)
		for k in ex:
			extras[k] = _take(a, pid, k, int(ex[k]), false)
	_apply_tool_bonus(r, e)
	ColdWork.before_finish(e)
	var kind := Skills.kind_of(r)
	var st := Crafting.output_stack(e, extras, ht[0], ht[1], a.craft_mods(pid), a.skill_level(pid, kind))
	ColdWork.after_finish(a, pid, e, st)
	IronHeat.after_finish(a, pid, e, st)   # flaws struck too cold, burns in the fire (question 99804)
	if bool(e.get("sealed", false)):
		st["sealed"] = true
	for f in e.get("flags", []):
		st[str(f)] = true
	Sheaves.keep_line(st, [e.get("src", {})] + _taken_stacks(e))
	if int(e.get("seams", 0)) > 0:
		st["seams"] = int(e["seams"])   # weak seams in a coil-built pot (Coiling, Pottery)
	PoorBatch.mark(e, st, a.skill_level(pid, kind))
	a.entities.remove(id)
	_practice(a, pid, kind, float(Skills.cfg()["xp_per_finish"]))
	CraftAgain.note(a, pid, e)
	out["completed"] = true
	out["output"] = st
	var stood := BuildSites.stand(a, pid, e, st.duplicate(true)) if BuildSites.is_site(e) and not BuildSites.on_bench(str(e["recipe"])) else {}   # it stays where it was put up
	var dropped := int(stood.get("item_entity", -1)) if not stood.is_empty() else _give_or_drop(a, pid, st, e["pos"])
	if dropped >= 0:
		out["item_entity"] = dropped
	# What else the work gives (the marrow out of a cracked bone, sawdust from sawing).
	var also: Dictionary = r.get("also", {})
	var src_parts: Array = ((e.get("src", {}) as Dictionary).get("state", {}) as Dictionary).get("parts", [])
	var also_dropped := ""
	for k in also:
		var ap := []
		if _is_wood(str(k)) and not src_parts.is_empty():
			var sp: Dictionary = src_parts[0]
			if GameData.material(str(sp.get("material", ""))).get("category", "") == "wood":
				ap = [{"material": str(sp["material"]), "condition": str(sp.get("condition", "seasoned"))}]
		if _give_or_drop(a, pid, Quality.make_stack(str(k), int(also[k]), ap), e["pos"]) >= 0:
			also_dropped = ItemDefs.item_name(str(k)).to_lower()
	if not also.is_empty():
		out["also"] = also
	a.inventory_changed.emit(pid)
	if r["kind"] != "repair":
		Journal.made(a, pid, str(st["item"]))
	var verb := "Re-edged" if r["kind"] == "repair" else "Made"
	var no_room := "" if dropped < 0 else "  No room: left where you worked."
	if also_dropped != "" and dropped < 0:
		no_room = "  No room for the %s: left where you worked." % also_dropped
	a.feedback.emit(pid, "%s: %s.%s" % [verb, Inventory.label(st), no_room])
	Ownership.tell_owner(a, e, pid, "finished the %s you started and kept it." % ItemDefs.item_name(str(st["item"])).to_lower())
	return out


# --- right click (RmbTable) ----------------------------------------------


static func rmb_lay_onto() -> RmbRow:
	# Onto a stump, a log or an anvil.
	return RmbRow.make("craft.lay_onto",
		func(c: RmbClick) -> bool: return Workpieces.lays(c.st, c.target),
		func(c: RmbClick) -> Dictionary: return Workpieces.place(c.a, c.pid, c.addr, c.target))


static func rmb_lay_down() -> RmbRow:
	# Food too: a tap lays it down, held it is eaten (EatHold; Block, 2026-12-28).
	return RmbRow.make("craft.lay_down",
		func(c: RmbClick) -> bool: return Workpieces.wants(c.item, c.target) and (not EatHold.edible(c.a, c.pid, c.st) or not Workpieces.surface_at(c.a, c.target).has("error")),
		func(c: RmbClick) -> Dictionary: return Workpieces.place(c.a, c.pid, c.addr, c.target))
