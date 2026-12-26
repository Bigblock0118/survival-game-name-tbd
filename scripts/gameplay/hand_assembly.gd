class_name HandAssembly
extends RefCounted
## Assembling in your two hands (asked for by Block, 2026-12-19): hold one
## part in the main hand and the other in the off-hand (a stone axe head and
## a haft, a pole and a spear point, a stick and a sharp flake) and hold R.
## The steps recipe that joins them is worked stage by stage without laying
## anything down or choosing from a list.
## - A recipe fits when one hand holds its stock (`input`) and the other a
##   part one of its stages uses. When several fit, the one chosen last time
##   from that stock (CraftChoices) wins, then the first that can be made.
## - Work a braced job needs (knapping, hewing, driving wedges: Hands), cold
##   hammering and sealing stay on a workpiece. A stage that needs a fire
##   needs one beside the player.
## - Tool stages use the best carried tool for the action (a knife on the
##   belt carves the socket), which wears as if held. Optional stages (glue)
##   run when their items are carried, as on a workpiece.
## - Nothing is taken until the last swing: the parts, the off-hand's first,
##   come out of the inventory then and the piece goes into it. Letting go of
##   R keeps the swings done; changing what either hand holds starts over.
## - Quality is worked out as on a workpiece, with the recipe's lowest surface
##   factor (no bench to brace it on: open question 832).
## Progress lives in the player dict ("hand_job": {rid, hits}).
## Called through the authority (request_hand_work).

const JOB := "hand_job"
const INDEX_META := "hand_assembly_index"


## Recipes that suit the hands, by stock item id -> {rid: {part id: true}}.
## Built once and kept in Engine metadata (shared tables rule): the hint box
## asks every frame while the off-hand holds something.
static func _index() -> Dictionary:
	if Engine.has_meta(INDEX_META):
		return Engine.get_meta(INDEX_META)
	var idx := {}
	var rs := GameData.recipes()
	for rid in rs:
		var r: Dictionary = rs[rid]
		if not suits(r):
			continue
		var by: Dictionary = idx.get(str(r["input"]), {})
		by[rid] = _uses_any(r)
		idx[str(r["input"])] = by
	Engine.set_meta(INDEX_META, idx)
	return idx


## The off-hand stack, or null.
static func _off(a: GameAuthority, pid: int) -> Variant:
	return Inventory.get_slot(a.inventory(pid), Hands.OFFHAND)


## Can this recipe be done in the hands at all (whatever is carried)?
static func suits(r: Dictionary) -> bool:
	if r.is_empty() or r.get("kind", "") != "steps":
		return false
	for sg in Crafting.stages(r):
		if bool(sg.get("work", false)) or bool(sg.get("seal", false)) or str(sg.get("tool", "")) in Hands.TWO_HAND_CRAFT:
			return false
	return true


## The recipe the two hands' parts make together, or "".
static func match_recipe(a: GameAuthority, pid: int) -> String:
	var inv := a.inventory(pid)
	var main = Inventory.held(inv)
	var off = _off(a, pid)
	if main == null or off == null:
		return ""
	var fits: Array[String] = []
	var idx := _index()
	# A container of liquid honey is the part "honey" as well as itself (Q1332).
	var main_part := LiquidUses.part_of(main)
	var off_part := LiquidUses.part_of(off)
	for pair in [[str(main["item"]), str(off["item"]), off_part], [str(off["item"]), str(main["item"]), main_part]]:
		var by: Dictionary = idx.get(pair[0], {})
		for rid in by:
			if ((by[rid] as Dictionary).has(pair[1]) or (pair[2] != "" and (by[rid] as Dictionary).has(pair[2]))) and not fits.has(rid):
				fits.append(str(rid))
	if fits.is_empty():
		return ""
	for rid in fits:
		if CraftChoices.last_pick(a, pid, str(GameData.recipe(rid)["input"])) == rid:
			return rid
	for rid in fits:
		if bool(plan(a, pid, rid).get("ok", false)):
			return rid
	return fits[0]


## Every item any stage uses (optional ones and alternatives too).
static func _uses_any(r: Dictionary) -> Dictionary:
	var out := {}
	for sg in Crafting.stages(r):
		for k in sg.get("uses", {}):
			out[k] = true
		for alt in sg.get("alt", []):
			for k in alt.get("uses", {}):
				out[k] = true
	return out


## The address holding the recipe's stock: the main hand or the off-hand.
static func input_addr(a: GameAuthority, pid: int, r: Dictionary) -> String:
	var inv := a.inventory(pid)
	var main = Inventory.held(inv)
	if main != null and str(main["item"]) == str(r["input"]):
		return Inventory.selected_addr(inv)
	return Hands.OFFHAND


## The best carried tool for a stage's work: {"addr", "item", "q", "edge"} or {}.
## The two parts in the hands don't count.
static func best_tool(a: GameAuthority, pid: int, sg: Dictionary) -> Dictionary:
	var inv := a.inventory(pid)
	var skip := [Inventory.selected_addr(inv), Hands.OFFHAND]
	var best := {}
	for pair in Inventory.stacks(inv):
		if skip.has(str(pair[0])):
			continue
		var st: Dictionary = pair[1]
		if Crafting.tool_ok(sg, str(st["item"])) and (best.is_empty() or float(st.get("q", 0.0)) > float(best["q"])):
			best = {"addr": str(pair[0]), "item": str(st["item"]), "q": float(st.get("q", 0.0)), "edge": ToolDefs.cut_speed(st)}
	return best


## What doing `rid` in the hands takes now: {"ok", "why", "stages": [{"sg",
## "tool"}], "total"}. `stages` are the ones that will be worked (optional
## ones without their items left out), `total` their swings.
static func plan(a: GameAuthority, pid: int, rid: String) -> Dictionary:
	var r := GameData.recipe(rid)
	if not suits(r):
		return {"ok": false, "why": "That has to be laid down to work."}
	var inv := a.inventory(pid)
	var main = Inventory.held(inv)
	var off = _off(a, pid)
	if main == null or off == null:
		return {"ok": false, "why": "Hold one part in your hand and the other in your off-hand (F)."}
	var in_main := str(main["item"]) == str(r["input"])
	var in_st: Dictionary = main if in_main else off
	if str(in_st["item"]) != str(r["input"]):
		return {"ok": false, "why": "Neither hand holds the %s." % ItemDefs.item_name(str(r["input"])).to_lower()}
	var dry := bool(r.get("dry_wood", false))
	if dry and not Fires.stack_dry(in_st):
		return {"ok": false, "why": "The %s must be dry (seasoned or deadwood)." % ItemDefs.item_name(str(in_st["item"])).to_lower()}
	var pos: Vector3 = a.players[pid]["pos"]
	var out := []
	var total := 0
	var need := {}   # every item the worked stages use, to check together
	var stages := Crafting.stages(r)
	var glued := false
	var unbound := false
	for i in stages.size():
		var sg := Workpieces.stage_variant(a, pid, stages[i])
		var opt := Crafting.optional_now({"glued": 1.0} if glued else {}, sg)
		if opt and Workpieces.optional_unmet(a, pid, sg) != "":
			unbound = unbound or (glued and bool(sg.get("unless_glued", false)) and not bool(sg.get("optional", false)))
			continue
		var tool := {}
		if str(sg.get("tool", "")) != "":
			tool = best_tool(a, pid, sg)
			if tool.is_empty():
				if opt:
					continue
				return {"ok": false, "why": "You need %s on you to %s." % [Crafting.tool_word(sg), str(sg["verb"]).to_lower()]}
		if bool(sg.get("fire", false)) and not Resin.fire_near(a, pos):
			if opt:
				continue
			return {"ok": false, "why": "To %s you need a burning fire or embers beside you." % str(sg["verb"]).to_lower()}
		for k in sg.get("uses", {}):
			need[k] = int(need.get(k, 0)) + int(sg["uses"][k])
		if sg.has("glue"):
			glued = true
		out.append({"sg": sg, "tool": tool, "index": i})
		total += int(sg["hits"])
	# The stock in the main hand is taken as the stock, so a part of the same
	# kind (a drying rack's other sticks) must be carried besides it. What
	# the off-hand holds counts towards its part (the inventory's counts
	# leave the off-hand out).
	if need.has(str(r["input"])) and in_main:
		need[str(r["input"])] = int(need[str(r["input"])]) + 1
	if in_main and need.has(str(off["item"])) and (not dry or Fires.stack_dry(off)):
		need[str(off["item"])] = maxi(0, int(need[str(off["item"])]) - int(off["count"]))
	var miss := Workpieces.missing(a, pid, need, dry)
	if miss != "":
		return {"ok": false, "why": "You need %s for the %s." % [miss, ItemDefs.item_name(str(r["output"])).to_lower()]}
	return {"ok": true, "why": "", "stages": out, "total": total, "unbound": unbound}


## The job in progress if it is still this recipe, else a fresh one.
static func _job(a: GameAuthority, pid: int, rid: String) -> Dictionary:
	var j: Dictionary = a.players[pid].get(JOB, {})
	if str(j.get("rid", "")) != rid or str(j.get("hands", "")) != _hands_key(a, pid):
		j = {"rid": rid, "hits": 0, "hands": _hands_key(a, pid)}
		a.players[pid][JOB] = j
	return j


## What the two hands hold, so a swap starts the job over.
static func _hands_key(a: GameAuthority, pid: int) -> String:
	var inv := a.inventory(pid)
	var main = Inventory.held(inv)
	var off = _off(a, pid)
	return ("" if main == null else str(main["item"])) + "|" + ("" if off == null else str(off["item"]))


## The stage a swing count falls in: index into plan["stages"].
static func _stage_at(p: Dictionary, hits: int) -> int:
	var n := 0
	var ss: Array = p["stages"]
	for i in ss.size():
		n += int(ss[i]["sg"]["hits"])
		if hits < n:
			return i
	return ss.size() - 1


## Seconds until the next swing (for the hold R loop), 0 when nothing fits.
static func swing_seconds(a: GameAuthority, pid: int) -> float:
	var rid := match_recipe(a, pid)
	if rid == "":
		return 0.0
	var p := plan(a, pid, rid)
	if not bool(p["ok"]) or (p["stages"] as Array).is_empty():
		return 0.0
	var j: Dictionary = a.players[pid].get(JOB, {})
	var hits := int(j.get("hits", 0)) if str(j.get("rid", "")) == rid else 0
	var st: Dictionary = p["stages"][_stage_at(p, hits)]
	var tool: Dictionary = st["tool"]
	return Crafting.strike_seconds(st["sg"], str(tool.get("item", ToolDefs.HAND)), float(tool.get("q", -1.0)), float(tool.get("edge", 1.0)))


## 0-1 through the job in the hands (the HUD's work bar), 0 when none.
static func progress(a: GameAuthority, pid: int) -> float:
	var j: Dictionary = a.players.get(pid, {}).get(JOB, {})
	if j.is_empty() or str(j.get("hands", "")) != _hands_key(a, pid):
		return 0.0
	return clampf(float(j.get("hits", 0)) / maxf(1.0, float(j.get("total", 1))), 0.0, 1.0)


## A line for the hint box: what holding R would make now, or "".
static func hint_text(a: GameAuthority, pid: int) -> String:
	var rid := match_recipe(a, pid)
	if rid == "":
		return ""
	var p := plan(a, pid, rid)
	var name := str(GameData.recipe(rid)["name"]).get_slice(" (", 0).to_lower()
	if not bool(p["ok"]):
		return "Hold R to make a %s in your hands: %s" % [name, str(p["why"]).to_lower()]
	return "Hold R to make a %s in your hands." % name


## One swing of the job in the hands (hold R).
static func work(a: GameAuthority, pid: int) -> Dictionary:
	if bool(a.vitals(pid).get("asleep", false)):
		return a._fail(pid, "")
	var rid := match_recipe(a, pid)
	if rid == "":
		return a._fail(pid, "Hold the two parts to join, one in each hand (F swaps the off-hand).")
	var p := plan(a, pid, rid)
	if not bool(p["ok"]):
		return a._fail(pid, str(p["why"]))
	var ss: Array = p["stages"]
	if ss.is_empty():
		return a._fail(pid, "")
	var j := _job(a, pid, rid)
	var hits := int(j["hits"])
	var cur: Dictionary = ss[_stage_at(p, hits)]
	var tool: Dictionary = cur["tool"]
	var tool_id := str(tool.get("item", ToolDefs.HAND))
	if not a._rate_ok(pid, Crafting.strike_seconds(cur["sg"], tool_id, float(tool.get("q", -1.0)), float(tool.get("edge", 1.0)))):
		return {"ok": false, "reason": "rate"}
	if hits == 0:
		a.feedback.emit(pid, "Working in your hands: %s." % str(GameData.recipe(rid)["name"]).get_slice(" (", 0).to_lower())
	hits += 1
	j["hits"] = hits
	j["total"] = int(p["total"])
	var out := {"ok": true, "action": "hand_craft", "recipe": rid, "progress": float(hits) / float(p["total"])}
	if not tool.is_empty():
		_wear_carried(a, pid, str(tool["addr"]), out)
	Workpieces._practice(a, pid, Skills.kind_of(cur["sg"]), float(Skills.cfg()["xp_per_action"]))
	var nxt := _stage_at(p, hits)
	if hits < int(p["total"]) and nxt != _stage_at(p, hits - 1):
		a.feedback.emit(pid, "Done: %s. Next: %s." % [str(cur["sg"]["verb"]).to_lower(), str(ss[nxt]["sg"]["verb"]).to_lower()])
	if hits >= int(p["total"]):
		return _finish(a, pid, rid, p, out)
	return out


## A carried tool wears for a swing, as a held one does; a broken one leaves
## what survives (Salvage.broken_tool).
static func _wear_carried(a: GameAuthority, pid: int, addr: String, res: Dictionary) -> void:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return
	var tid := str(st["item"])
	if Durability.wear(st, Durability.wear_cost(tid, -1)):
		var left := Salvage.broken_tool(a, st)
		Inventory.remove(inv, addr, 1)
		var dropped := -1
		if not left.is_empty():
			dropped = Workpieces._give_or_drop(a, pid, left, a.players[pid]["pos"])
		res["broke"] = tid
		a.feedback.emit(pid, "Your %s broke.%s" % [ToolDefs.label(tid).to_lower(),
			" The surviving part fell at your feet." if dropped >= 0 else ""])
	a.inventory_changed.emit(pid)


## The last swing: take the parts (the off-hand's first), work out the piece
## as a workpiece would and put it in the inventory.
static func _finish(a: GameAuthority, pid: int, rid: String, p: Dictionary, out: Dictionary) -> Dictionary:
	var r := GameData.recipe(rid)
	var inv := a.inventory(pid)
	var dry := bool(r.get("dry_wood", false))
	var pos: Vector3 = a.players[pid]["pos"]
	var in_st: Dictionary = Inventory.remove(inv, input_addr(a, pid, r), 1)
	var wp := Crafting.make_workpiece(in_st, pos, _hand_surface(r))
	wp["recipe"] = rid
	wp["by"] = pid
	var taken := {}
	var tqs := []
	for st in p["stages"]:
		var sg: Dictionary = st["sg"]
		var uses: Dictionary = sg.get("uses", {})
		for k in uses:
			var got: Array = taken.get(k, [])
			var n := int(uses[k])
			var off = _off(a, pid)
			if off != null and str(off["item"]) == k and (not dry or Fires.stack_dry(off)):
				var from_off := Inventory.remove(inv, Hands.OFFHAND, mini(n, int(off["count"])))
				if not from_off.is_empty():
					got.append(from_off)
					n -= int(from_off["count"])
			if n > 0:
				got.append_array(Workpieces._take(a, pid, k, n, dry))
			taken[k] = got
		if sg.has("glue"):
			wp["glued"] = float(sg["glue"])
			wp["glued_with"] = uses.keys()[0] if not uses.is_empty() else ""
		if sg.has("bonus"):
			var bs: Array = wp.get("bonuses", [])
			bs.append([str(sg["bonus"][0]), float(sg["bonus"][1])])
			wp["bonuses"] = bs
		if sg.has("flag"):
			var fl: Array = wp.get("flags", [])
			fl.append(str(sg["flag"]))
			wp["flags"] = fl
		var tool: Dictionary = st["tool"]
		if not tool.is_empty():
			tqs.append(float(tool["q"]))
			Workpieces._note_tool_form(r, sg, str(tool["item"]), wp)
	wp["taken"] = taken
	wp["stage_tq"] = tqs
	if bool(p.get("unbound", false)):
		var ub: Array = wp.get("bonuses", [])
		ub.append(Crafting.GLUE_ALONE.duplicate())   # glued, not bound (Block, 2026-12-25)
		wp["bonuses"] = ub
	wp["stage"] = Crafting.stages(r).size()   # every stage done: no current one
	Workpieces._apply_tool_bonus(r, wp)
	var kind := Skills.kind_of(r)
	var made := Crafting.output_stack(wp, {}, ToolDefs.HAND, -1.0, a.craft_mods(pid), a.skill_level(pid, kind))
	for f in wp.get("flags", []):
		made[str(f)] = true
	a.players[pid].erase(JOB)
	Workpieces._practice(a, pid, kind, float(Skills.cfg()["xp_per_finish"]))
	CraftChoices.remember(a, pid, str(r["input"]), rid)
	out["completed"] = true
	out["output"] = made
	var dropped := Workpieces._give_or_drop(a, pid, made, pos)
	if dropped >= 0:
		out["item_entity"] = dropped
	a.inventory_changed.emit(pid)
	Journal.made(a, pid, str(made["item"]))
	a.feedback.emit(pid, "Made: %s.%s" % [Inventory.label(made), "" if dropped < 0 else "  No room: dropped at your feet."])
	return out


## The surface a job in the hands counts as: the recipe's lowest factor.
static func _hand_surface(r: Dictionary) -> String:
	var best := ""
	var low := INF
	for s in r.get("surfaces", {}):
		if float(r["surfaces"][s]) < low:
			low = float(r["surfaces"][s])
			best = str(s)
	return best if best != "" else "ground"
