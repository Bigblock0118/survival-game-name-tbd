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
##   belt carves the socket), which wears as if held.
## - An optional stage that takes items, or a tool that isn't carried, is asked
##   about when the work gets to it (Block, 2026-12-28: "never auto-skip"):
##   the work stops, right click does it and holding R again leaves it out
##   (`asks`; the answers are in the job's "opt"). Joined part by part, the
##   piece says what is optional and the part held next is the answer.
## - Nothing is taken until the last swing: the parts, the off-hand's first,
##   come out of the inventory then and the piece goes into it. Letting go of
##   R keeps the swings done; changing what either hand holds starts over.
## - Quality is worked out as on a workpiece, with the recipe's lowest surface
##   factor (no bench to brace it on: open question 832).
## Progress lives in the player dict ("hand_job": {rid, hits}).
## - What is left of the parts stays in the hands, so holding R makes the next
##   one: arrow shafts are headed one after another, and a later part goes onto
##   every carried piece that waits for it (`_next_piece_addr`; Block, 2026-12-28).
## Called through the authority (request_hand_work).
##
## Joined part by part (Block, 2026-12-26): a recipe marked
## `"in_hands": "joins"` (the hafted stone axe) is put together only in the
## hands, one part at a time, and never on a workpiece. The notched head in the
## off-hand and the haft in the main hand, hold R: the head is seated and the
## two become one unfinished piece (item `hand_piece`, the recipe's state in
## its "piece") in the main hand. Then pitch in the off-hand and hold R glues
## it (optional), and cordage in the off-hand and hold R binds it and makes
## the tool. A new join starts at each stage that uses a part (`joins`); an
## optional join can be passed over by holding a later join's part.

const JOB := "hand_job"
const INDEX_META := "hand_assembly_index"
## How a piece with no recipe is drawn (its icon in data/textures/hand_joins.json too).
const BARE_LOOK := "hafted_stone_axe"
const PIECE := "hand_piece"
const APPLY := -2   # request_hand_work's spot for a right click that does the optional stage asked about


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
		by[rid] = _join_uses(r, 0) if staged(r) else _uses_any(r)
		idx[str(r["input"])] = by
	Engine.set_meta(INDEX_META, idx)
	return idx


## The off-hand stack, or null.
static func _off(a: GameAuthority, pid: int) -> Variant:
	return Inventory.get_slot(a.inventory(pid), Hands.OFFHAND)


## Can this recipe be done in the hands at all (whatever is carried)? Not what
## is forged, nor what is only made on an anvil or bare rock: the hands stand in
## for the ground, never for a station (Block, 2026-12-28). A tool head hafted
## part by part never touches the rock its recipe names.
static func suits(r: Dictionary) -> bool:
	if r.is_empty() or r.get("kind", "") != "steps":
		return false
	var on: Dictionary = r.get("surfaces", {})
	if not staged(r) and not on.is_empty() and not on.has("ground") and not on.has("wood"):
		return false
	var stages := Crafting.stages(r)
	for i in range(hands_from(r) if staged(r) else 0, stages.size()):
		var sg: Dictionary = stages[i]
		if bool(sg.get("work", false)) or bool(sg.get("seal", false)) or sg.has("tool_metals") or str(sg.get("tool", "")) == "forge" \
				or str(sg.get("tool", "")) in Hands.TWO_HAND_CRAFT:
			return false
	return true


## The recipe the two hands' parts make together, or "".
static func match_recipe(a: GameAuthority, pid: int) -> String:
	var inv := a.inventory(pid)
	var main = Inventory.held(inv)
	var off = _off(a, pid)
	if is_piece(main) and off == null:
		var mrid := str(main["piece"]["rid"])
		return mrid if _target_join(a, pid, mrid) >= 0 else ""
	if main == null or off == null:
		return ""
	for pair in [[main, off], [off, main]]:
		if is_piece(pair[0]):
			var prid := str(pair[0]["piece"]["rid"])
			return prid if _target_join(a, pid, prid) >= 0 else ""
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
	# Identical parts. F swaps the pair before the first join.
	if fits.has("arrow") and fits.has("dart"):
		return "arrow" if main["item"] == "arrowhead" else "dart"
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
	for pair in Inventory.with_belt(inv):
		if skip.has(str(pair[0])):
			continue
		var st: Dictionary = pair[1]
		if Crafting.tool_ok(sg, str(st["item"])) and (best.is_empty() or float(st.get("q", 0.0)) > float(best["q"])):
			best = {"addr": str(pair[0]), "item": str(st["item"]), "q": float(st.get("q", 0.0)), "edge": ToolDefs.cut_speed(st)}
	return best


## What doing `rid` in the hands takes now: {"ok", "why", "stages": [{"sg",
## "tool"}], "total"}. `stages` are the ones that will be worked (optional
## ones left out or not answered yet missing), `total` their swings. "ask" is
## the first optional stage with no answer yet (-1 for none) and "ask_at" the
## swings before it. For a recipe joined part by part, only the join the
## hands' parts make now ("join").
static func plan(a: GameAuthority, pid: int, rid: String) -> Dictionary:
	var r := GameData.recipe(rid)
	if not suits(r):
		return {"ok": false, "why": "That has to be laid down to work."}
	var inv := a.inventory(pid)
	var main = Inventory.held(inv)
	var off = _off(a, pid)
	if main == null or (off == null and not is_piece(main)):
		return {"ok": false, "why": "Hold one part in your hand and the other in your off-hand (F)."}
	var stages := Crafting.stages(r)
	var idxs: Array = range(stages.size())
	var join := -1
	var piece = null   # the unfinished piece in a hand (a staged recipe's later joins)
	var other = off    # the hand holding the part
	var glued := false
	if staged(r):
		join = _target_join(a, pid, rid)
		if join < 0:
			return {"ok": false, "why": join_refusal(a, pid, r)}
		if join >= joins(r).size():
			# Only optional parts left and the off-hand empty: finish it as it is.
			return {"ok": true, "why": "", "stages": [], "total": 1, "unbound": false, "join": join}
		idxs = joins(r)[join]
		if is_piece(main):
			piece = main
		elif is_piece(off):
			piece = off
			other = main
		if piece != null:
			glued = (piece["piece"]["wp"] as Dictionary).has("glued")
	var in_main := is_piece(main)
	var dry := bool(r.get("dry_wood", false))
	if piece == null:
		in_main = stock_ok(r, rid, main) if staged(r) else str(main["item"]) == str(r["input"])
		var in_st: Dictionary = main if in_main else off
		other = off if in_main else main
		if str(in_st["item"]) != str(r["input"]):
			return {"ok": false, "why": "Neither hand holds the %s." % ItemDefs.item_name(str(r["input"])).to_lower()}
		for st: Variant in [in_st, other]:
			if st != null and StackState.filled(st) and (is_same(st, in_st) or LiquidUses.part_of(st) == ""):   # a jar of honey is there for its honey
				return {"ok": false, "why": Workpieces.full_refusal(st)}
		if not Crafting.metal_ok(r, in_st):
			return {"ok": false, "why": Crafting.metal_refusal(r)}
		if dry and not Fires.stack_dry(in_st):
			return {"ok": false, "why": "The %s must be dry (seasoned or deadwood)." % ItemDefs.item_name(str(in_st["item"])).to_lower()}
	var pos: Vector3 = a.players[pid]["pos"]
	var out := []
	var total := 0
	var need := {}   # every item the worked stages use, to check together
	var unbound := false
	var ask := -1
	var ask_at := 0
	var said := _answers(a, pid, rid) if join < 0 else {}
	for i in idxs:
		# Joined part by part, the stage takes what the other hand holds
		# (birch tar there, not the spruce pitch in the pack).
		var sg := _variant_for(stages[i], other) if join >= 0 else Workpieces.stage_variant(a, pid, stages[i])
		var opt := Crafting.optional_now({"glued": 1.0} if glued else {}, sg)
		var held_part := join >= 0 and _part_fits(sg.get("uses", {}), other)   # the inventory's counts leave the off-hand out
		if opt and not held_part and Workpieces.optional_unmet(a, pid, sg) != "":
			unbound = unbound or (glued and bool(sg.get("unless_glued", false)) and not bool(sg.get("optional", false)))
			if join < 0 and ask < 0 and said.get(i, true):
				ask = i   # no answer yet, or yes with its items gone since
				ask_at = total
			continue
		if opt and join < 0 and not (said.has(i) and bool(said[i])) and (said.has(i) or not (sg.get("uses", {}) as Dictionary).is_empty()):
			if not said.has(i) and ask < 0:
				ask = i
				ask_at = total
			continue
		var tool := {} if str(sg.get("tool", "")) == "" else best_tool(a, pid, sg)
		var unmet := RecipeRequirements.stage_say(a, pid, r, sg, RecipeRequirements.HANDS, pos, ["parts"])   # the parts are counted together below
		if unmet != "":
			if opt:
				continue
			return {"ok": false, "why": unmet}
		for k in sg.get("uses", {}):
			need[k] = int(need.get(k, 0)) + int(sg["uses"][k])
		if sg.has("glue"):
			glued = true
		out.append({"sg": sg, "tool": tool, "index": i})
		total += int(sg["hits"])
	if out.is_empty() and join >= 0:
		return {"ok": false, "why": join_refusal(a, pid, r)}
	# The stock in the main hand is taken as the stock, so a part of the same
	# kind (a drying rack's other sticks) must be carried besides it. What
	# the off-hand holds counts towards its part (the inventory's counts
	# leave the off-hand out).
	if piece == null and need.has(str(r["input"])) and in_main:
		need[str(r["input"])] = int(need[str(r["input"])]) + 1
	if in_main and off != null and need.has(str(off["item"])) and (not dry or Fires.stack_dry(off)):
		need[str(off["item"])] = maxi(0, int(need[str(off["item"])]) - int(off["count"]))
	var miss := Workpieces.missing(a, pid, need, dry)
	if miss != "":
		return {"ok": false, "why": "You need %s for the %s." % [miss, ItemDefs.item_name(str(r["output"])).to_lower()]}
	return {"ok": true, "why": "", "stages": out, "total": total, "unbound": unbound, "join": join, "ask": ask, "ask_at": ask_at}


# --- optional stages asked about (Block, 2026-12-28) -------------------------

## The player's answers so far for the job in the hands: {stage: do it?}.
static func _answers(a: GameAuthority, pid: int, rid: String) -> Dictionary:
	var j: Dictionary = a.players[pid].get(JOB, {})
	if str(j.get("rid", "")) != rid or str(j.get("hands", "")) != _hands_key(a, pid):
		return {}
	return j.get("opt", {})


## The optional stage (its variant, as Workpieces.stage_variant) the work in
## the hands has stopped at to ask about, or {}.
static func asks(a: GameAuthority, pid: int) -> Dictionary:
	if (a.players.get(pid, {}).get(JOB, {}) as Dictionary).is_empty():
		return {}
	var rid := match_recipe(a, pid)
	if rid == "" or staged(GameData.recipe(rid)):
		return {}
	return _asked(a, pid, rid, plan(a, pid, rid))


static func _asked(a: GameAuthority, pid: int, rid: String, p: Dictionary) -> Dictionary:
	if not bool(p["ok"]) or int(p.get("ask", -1)) < 0:
		return {}
	var j: Dictionary = a.players[pid].get(JOB, {})
	if str(j.get("rid", "")) != rid or str(j.get("hands", "")) != _hands_key(a, pid) or int(j.get("hits", 0)) < int(p["ask_at"]):
		return {}
	return Workpieces.stage_variant(a, pid, Crafting.stages(GameData.recipe(rid))[int(p["ask"])])


## Why the stage asked about can't be done now, or "".
static func ask_refusal(a: GameAuthority, pid: int, sg: Dictionary) -> String:
	return RecipeRequirements.stage_say(a, pid, {}, sg, RecipeRequirements.HANDS, a.players[pid]["pos"])


## The work got to an optional stage: say so and let the held R go.
static func _ask(a: GameAuthority, pid: int, sg: Dictionary, head: String, out: Dictionary) -> Dictionary:
	out["stop"] = true
	out["release"] = true
	a.feedback.emit(pid, "%sThe next step is optional: right click to %s, or hold R again to leave it out." % [head, Workpieces.lower_first(Workpieces.stage_words(sg))])
	return out


## Right click (APPLY) or a held R at the stage asked about.
static func _answer(a: GameAuthority, pid: int, rid: String, p: Dictionary, sg: Dictionary, spot: int) -> Dictionary:
	var j: Dictionary = a.players[pid][JOB]
	var opt: Dictionary = j.get("opt", {})
	var i := int(p["ask"])
	if spot == APPLY:
		var why := ask_refusal(a, pid, sg)
		if why != "":
			return a._fail(pid, why)
		opt[i] = true
		j["opt"] = opt
		a.feedback.emit(pid, "Hold R to %s." % Workpieces.lower_first(str(sg["verb"])))
		return {"ok": true, "action": "hand_apply", "recipe": rid}
	if not a._rate_ok(pid, Workpieces.SKIP_S):
		return {"ok": false, "reason": "rate"}
	var n := int(j.get("skip", 0)) + 1
	var out := {"ok": true, "action": "leave_out", "recipe": rid, "progress": progress(a, pid)}
	if n < Workpieces.SKIP_N:
		j["skip"] = n
		return out
	j.erase("skip")
	opt[i] = false
	j["opt"] = opt
	p = plan(a, pid, rid)
	if not bool(p["ok"]):
		return out
	j["total"] = int(p["total"])
	var head := "Left out: %s. " % Workpieces.lower_first(str(sg["verb"]))
	var nxt := _asked(a, pid, rid, p)
	if not nxt.is_empty():
		return _ask(a, pid, nxt, head, out)
	if int(j["hits"]) >= int(p["total"]):
		return _finish(a, pid, rid, p, out)
	a.feedback.emit(pid, "%sNext: %s." % [head, str(p["stages"][_stage_at(p, int(j["hits"]))]["sg"]["verb"]).to_lower()])
	return out


# --- Joined part by part (Block, 2026-12-26) ---------------------------------

## Put together only in the hands, one part at a time (`"in_hands": "joins"`).
static func staged(r: Dictionary) -> bool:
	return str(r.get("in_hands", "")) == "joins"


## The first stage worked in the hands. 0 when every stage suits the hands;
## for a metal tool (Block, 2026-12-26: "plus metal tool hafting") the first
## stage using a part after the last one that needs the ground (hammering the
## cast edge): what comes before it is worked on a workpiece, which then hands
## the head back ready to haft (`prepare`).
static func hands_from(r: Dictionary) -> int:
	var stages := Crafting.stages(r)
	var last := -1
	for i in stages.size():
		var sg: Dictionary = stages[i]
		if bool(sg.get("work", false)) or bool(sg.get("seal", false)) or str(sg.get("tool", "")) in Hands.TWO_HAND_CRAFT:
			last = i
	if last < 0:
		return 0
	for i in range(last + 1, stages.size()):
		if not (stages[i].get("uses", {}) as Dictionary).is_empty():
			return i
	return stages.size()


## Joined only in the hands, with nothing of it on the ground.
static func hands_only(r: Dictionary) -> bool:
	return staged(r) and hands_from(r) == 0


## Does this stack serve as the recipe's stock in the hands? A metal head
## must have been worked ready to haft for this recipe first.
static func stock_ok(r: Dictionary, rid: String, st: Variant) -> bool:
	if st == null or str(st["item"]) != str(r["input"]):
		return false
	if hands_from(r) > 0:
		return st.has("prepared") and str(st["prepared"].get("rid", "")) == rid
	return not st.has("prepared")


## The workpiece's ground stages are done: the head goes back to the player
## ready to haft in the hands, carrying the work so far (Block, 2026-12-26).
static func prepare(a: GameAuthority, pid: int, id: int, e: Dictionary, out: Dictionary) -> Dictionary:
	var wp := e.duplicate(true)
	wp.erase("pos")
	wp.erase("id")
	var head: Dictionary = (e["src"] as Dictionary).duplicate(true)
	head["count"] = 1
	head["prepared"] = {"rid": str(e["recipe"]), "wp": wp}
	var pos: Vector3 = e["pos"]
	a.entities.remove(id)
	var dropped := Workpieces._give_or_drop(a, pid, head, pos)
	a.inventory_changed.emit(pid)
	var r := GameData.recipe(str(e["recipe"]))
	a.feedback.emit(pid, "The %s is ready to haft: hold it in your off-hand (F) and %s in your hand, then hold R.%s" % [
		ItemDefs.item_name(str(r["input"])).to_lower(), _part_words(r, 0), "" if dropped < 0 else "  No room: left where you worked."])
	out["prepared"] = head
	out["stage_done"] = true
	return out


## Is this stack an unfinished piece being joined in the hands?
static func is_piece(st: Variant) -> bool:
	return st != null and (st as Dictionary).has("piece") and str(st.get("item", "")) == PIECE


## A staged recipe's joins: arrays of stage indices. A new join starts at
## each stage that uses a part once the join before already uses one, so a
## stage using nothing (seating the head) goes with the part before it.
static func joins(r: Dictionary) -> Array:
	var out := []
	var cur := []
	var has_part := false
	var stages := Crafting.stages(r)
	for i in range(hands_from(r), stages.size()):
		var uses := not (stages[i].get("uses", {}) as Dictionary).is_empty()
		if uses and has_part:
			out.append(cur)
			cur = []
			has_part = false
		cur.append(i)
		has_part = has_part or uses
	if not cur.is_empty():
		out.append(cur)
	return out


## Every item join `j` can use (alternatives too).
static func _join_uses(r: Dictionary, j: int) -> Dictionary:
	var out := {}
	var js := joins(r)
	if j < 0 or j >= js.size():
		return out
	var stages := Crafting.stages(r)
	for i in js[j]:
		var sg: Dictionary = stages[i]
		for k in sg.get("uses", {}):
			out[k] = true
		for alt in sg.get("alt", []):
			for k in alt.get("uses", {}):
				out[k] = true
	return out


## Does the stack in a hand serve as one of these parts?
static func _part_fits(uses: Dictionary, st: Variant) -> bool:
	if st == null:
		return false
	var liq := LiquidUses.part_of(st)
	return uses.has(str(st["item"])) or (liq != "" and uses.has(liq))


## Must join `j` be done before the piece is finished (a stage in it that is
## not optional, given what the piece is glued with so far)?
static func _join_required(r: Dictionary, j: int, wp: Dictionary) -> bool:
	var stages := Crafting.stages(r)
	for i in joins(r)[j]:
		if not Crafting.optional_now(wp, stages[i]):
			return true
	return false


## The stage as worked with what the other hand holds: its alternative that
## uses that item (birch tar, copper wire), else the stage itself.
static func _variant_for(sg: Dictionary, st: Variant) -> Dictionary:
	if st == null or (sg.get("uses", {}) as Dictionary).has(str(st["item"])):
		return sg
	for alt in sg.get("alt", []):
		if (alt.get("uses", {}) as Dictionary).has(str(st["item"])):
			var v := sg.duplicate()
			v["uses"] = alt["uses"]
			for key in ["glue", "flag", "bonus"]:
				if alt.has(key):
					v[key] = alt[key]
			return v
	return sg


## The join the two hands make now, or -1: 0 for the stock and a first part;
## with an unfinished piece in one hand, the next join whose part the other
## hand holds, passing over optional ones.
static func _target_join(a: GameAuthority, pid: int, rid: String) -> int:
	var r := GameData.recipe(rid)
	if not staged(r):
		return -1
	var inv := a.inventory(pid)
	var main = Inventory.held(inv)
	var off = _off(a, pid)
	if main == null or (off == null and not is_piece(main)):
		return -1
	var piece = main if is_piece(main) else (off if is_piece(off) else null)
	if piece == null:
		var u := _join_uses(r, 0)
		if (stock_ok(r, rid, main) and _part_fits(u, off)) or (stock_ok(r, rid, off) and _part_fits(u, main)):
			return 0
		return -1
	var other = off if piece == main else main
	var pc: Dictionary = piece["piece"]
	var wp: Dictionary = pc["wp"]
	var js := joins(r)
	for j in range(int(pc["next"]), js.size()):
		if other != null and _part_fits(_join_uses(r, j), other):
			return j
		if _join_required(r, j, wp):
			return -1
	# Nothing required left: an empty off-hand finishes it (a knife glued, not bound).
	return js.size() if other == null else -1




## The address of the hand holding a staged recipe's stock.
static func _stock_addr(a: GameAuthority, pid: int, rid: String) -> String:
	var inv := a.inventory(pid)
	if stock_ok(GameData.recipe(rid), rid, Inventory.held(inv)):
		return Inventory.selected_addr(inv)
	return Hands.OFFHAND


## The unfinished piece's address in the hands, or "".
static func _piece_addr(a: GameAuthority, pid: int) -> String:
	var inv := a.inventory(pid)
	if is_piece(Inventory.held(inv)):
		return Inventory.selected_addr(inv)
	if is_piece(_off(a, pid)):
		return Hands.OFFHAND
	return ""


## Part names for a join: "cordage or copper wire".
static func _part_words(r: Dictionary, j: int) -> String:
	var names := PackedStringArray()
	for k in _join_uses(r, j):
		names.append(ItemDefs.item_name(str(k)).to_lower())
	return " or ".join(names)


## What a join does, from its stages' verbs: "carve a socket in the haft,
## then seat the head in the socket".
static func _join_words(r: Dictionary, j: int) -> String:
	var verbs := PackedStringArray()
	var stages := Crafting.stages(r)
	for i in joins(r)[j]:
		verbs.append(str(stages[i]["verb"]).to_lower())
	return ", then ".join(verbs)


## Why the hands can't go on with a staged recipe: what to hold next.
static func join_refusal(a: GameAuthority, pid: int, r: Dictionary) -> String:
	var pa := _piece_addr(a, pid)
	var hf := hands_from(r)
	if pa == "" and hf > 0:
		var inv := a.inventory(pid)
		for st in [Inventory.held(inv), _off(a, pid)]:
			if st != null and str(st["item"]) == str(r["input"]) and not st.has("prepared"):
				return "First %s: lay the %s down and work it (E chooses the %s)." % [
					str(Crafting.stages(r)[0]["verb"]).to_lower(), ItemDefs.item_name(str(r["input"])).to_lower(), ItemDefs.item_name(str(r["output"])).to_lower()]
	if pa == "":
		return "Hold the %s in your off-hand (F) and %s in your hand." % [
			ItemDefs.item_name(str(r["input"])).to_lower(), _part_words(r, 0)]
	return next_words(r, Inventory.get_slot(a.inventory(pid), pa))


## What an unfinished piece wants next, up to its next required join:
## "Next: spruce pitch or birch tar in your off-hand to glue the head
## (optional), or cordage or copper wire to bind the head tight."
static func next_words(r: Dictionary, piece: Dictionary) -> String:
	var pc: Dictionary = piece["piece"]
	var wp: Dictionary = pc["wp"]
	var js := joins(r)
	var bits := PackedStringArray()
	for j in range(int(pc["next"]), js.size()):
		var req := _join_required(r, j, wp)
		bits.append("%s to %s%s" % [_part_words(r, j), str(Crafting.stages(r)[js[j][0]]["verb"]).to_lower(), "" if req else " (optional)"])
		if req:
			break
	if bits.is_empty():
		return "Nothing more to add: hold R with your off-hand empty to finish it."
	var any_req := false
	for j in range(int(pc["next"]), js.size()):
		any_req = any_req or _join_required(r, j, wp)
	var tail := "" if any_req else " Or hold R with your off-hand empty to finish it as it is."
	return "Next: hold %s in your off-hand (F), then hold R.%s" % [", or ".join(bits), tail]


## The unfinished piece's name: "Hafted stone axe (unfinished)".
static func piece_name(st: Dictionary) -> String:
	var r := GameData.recipe(str(st["piece"].get("rid", "")))
	return "%s (unfinished)" % ItemDefs.item_name(str(r.get("output", PIECE)))


## The look (icon and model) an unfinished piece is drawn by: its tool's, in
## its head's stone.
static func piece_look(st: Dictionary) -> String:
	if not st.has("piece"):
		return BARE_LOOK   # the bare id, in lists that name no piece
	var r := GameData.recipe(str(st["piece"].get("rid", "")))
	var src: Dictionary = (st["piece"].get("wp", {}) as Dictionary).get("src", {})
	return StoneLooks.key_for(str(r.get("output", BARE_LOOK)), ItemDefs.stone_of(src))


## Why a staged recipe isn't worked on the ground (the pick list, laying).
static func ground_refusal(r: Dictionary) -> String:
	if r["output"] == "dart":
		return "Make a dart in your hands: arrowhead in your off-hand, willow rod in your main hand, hold R."
	return "The %s is put together in your hands: hold the %s in your off-hand (F) and %s in your hand, then hold R." % [
		ItemDefs.item_name(str(r["output"])).to_lower(), ItemDefs.item_name(str(r["input"])).to_lower(), _part_words(r, 0)]


## The short form for the pick list's greyed row.
static func ground_short(r: Dictionary) -> String:
	if r["output"] == "dart":
		return "hold R with a willow rod in hand and an arrowhead in the off-hand"
	return "made in your hands: hold R with the %s and %s" % [ItemDefs.item_name(str(r["input"])).to_lower(), _part_words(r, 0)]


## "" when stock laid on this surface has something to make there; else, when
## everything it makes there is joined in the hands, why it isn't laid.
static func lay_refusal(item: String, surface: String) -> String:
	var hands := ""
	for rid in GameData.recipes_for_input(item):
		var r := GameData.recipe(rid)
		if hands_only(r):
			hands = ground_refusal(r)
		elif (r.get("surfaces", {}) as Dictionary).is_empty() or (r["surfaces"] as Dictionary).has(surface):
			return ""
	return hands


## The job in progress if it is still this recipe, else a fresh one.
static func _job(a: GameAuthority, pid: int, rid: String, join := -1) -> Dictionary:
	var j: Dictionary = a.players[pid].get(JOB, {})
	if str(j.get("rid", "")) != rid or str(j.get("hands", "")) != _hands_key(a, pid) or int(j.get("join", -1)) != join:
		j = {"rid": rid, "hits": 0, "hands": _hands_key(a, pid), "join": join}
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


## The swings of the stages before stage `i` of plan["stages"].
static func _hits_before(p: Dictionary, i: int) -> int:
	var n := 0
	for k in i:
		n += int(p["stages"][k]["sg"]["hits"])
	return n


## What is being worked in the hands now, as a workpiece HandMoveModels can
## draw and aim at: {"recipe", "stage", "hits", "spots", "src", "taken",
## "worked", "id"}, plus "n" (the stage's spots) and "tool" (what does it).
## {} when the hands' job isn't one of HandMoves' or can't go on.
static func moving_piece(a: GameAuthority, pid: int) -> Dictionary:
	var rid := match_recipe(a, pid)
	if rid == "" or HandMoves.craft(rid).is_empty():
		return {}
	var p := plan(a, pid, rid)
	if not bool(p["ok"]) or (p["stages"] as Array).is_empty():
		return {}
	var j: Dictionary = a.players[pid].get(JOB, {})
	var mine := str(j.get("rid", "")) == rid and str(j.get("hands", "")) == _hands_key(a, pid) and int(j.get("join", -1)) == int(p.get("join", -1))
	var hits := int(j.get("hits", 0)) if mine else 0
	var at := _stage_at(p, hits)
	if int(p.get("ask", -1)) >= 0 and hits >= int(p["ask_at"]) and hits > 0:
		at = _stage_at(p, hits - 1)   # stopped at an optional stage: the last one stays as it was left
	var cur: Dictionary = p["stages"][at]
	var n := int(cur["sg"]["hits"])
	var here := clampi(hits - _hits_before(p, at), 0, n)
	var inv := a.inventory(pid)
	var out := {"recipe": rid, "stage": int(cur["index"]), "hits": here, "n": n, "id": 0,
		"spots": HandMoves.done(j if mine else {}, here, n), "tool": str((cur["tool"] as Dictionary).get("item", ""))}
	var rough := int(j.get("rough", 0)) if mine else 0
	var pa := _piece_addr(a, pid)
	var worked := range(hands_from(GameData.recipe(rid)) if staged(GameData.recipe(rid)) else 0)   # done on the ground
	var taken := {}
	if pa != "":
		var wp: Dictionary = Inventory.get_slot(inv, pa)["piece"]["wp"]
		rough += int(wp.get("rough", 0))
		out["src"] = wp["src"]
		worked.append_array(wp.get("worked", []))
		taken = (wp.get("taken", {}) as Dictionary).duplicate()
	else:
		var from := _stock_addr(a, pid, rid) if staged(GameData.recipe(rid)) else input_addr(a, pid, GameData.recipe(rid))
		var st = Inventory.get_slot(inv, from)
		if st == null:
			return {}
		out["src"] = st
	for k in at:
		worked.append(int(p["stages"][k]["index"]))
	# What the hands hold for this join counts as part of it already.
	for st in [Inventory.held(inv), _off(a, pid)]:
		if st != null and not is_piece(st) and str(st["item"]) != str(out["src"]["item"]):
			taken[str(st["item"])] = [st]
	out["worked"] = worked
	out["taken"] = taken
	out["rough"] = rough
	# Glue already worked in, by an earlier join or this one (GlueBead).
	if pa != "":
		var glued: Dictionary = Inventory.get_slot(inv, pa)["piece"]["wp"]
		if glued.has("glued"):
			out["glued"] = glued["glued"]
			out["glued_with"] = glued.get("glued_with", "")
	for k in at:
		var sg: Dictionary = p["stages"][k]["sg"]
		if sg.has("glue"):
			out["glued"] = sg["glue"]
			out["glued_with"] = (sg["uses"] as Dictionary).keys()[0] if not (sg.get("uses", {}) as Dictionary).is_empty() else ""
	return out


## Seconds until the next swing (for the hold R loop), 0 when nothing fits.
static func swing_seconds(a: GameAuthority, pid: int) -> float:
	var rid := match_recipe(a, pid)
	if rid == "":
		return 0.0
	var p := plan(a, pid, rid)
	if not bool(p["ok"]) or (p["stages"] as Array).is_empty():
		return 0.0
	if not _asked(a, pid, rid, p).is_empty():
		return Workpieces.SKIP_S
	var j: Dictionary = a.players[pid].get(JOB, {})
	var hits := int(j.get("hits", 0)) if str(j.get("rid", "")) == rid and int(j.get("join", -1)) == int(p.get("join", -1)) else 0
	var st: Dictionary = p["stages"][_stage_at(p, hits)]
	var tool: Dictionary = st["tool"]
	return Crafting.strike_seconds(st["sg"], str(tool.get("item", ToolDefs.HAND)), float(tool.get("q", -1.0)), float(tool.get("edge", 1.0)))


## 0-1 through the job in the hands (the HUD's work bar), 0 when none.
static func progress(a: GameAuthority, pid: int) -> float:
	var j: Dictionary = a.players.get(pid, {}).get(JOB, {})
	if j.is_empty() or str(j.get("hands", "")) != _hands_key(a, pid):
		return 0.0
	return clampf(float(j.get("hits", 0)) / maxf(1.0, float(j.get("total", 1))), 0.0, 1.0)


static func can_take_apart(a: GameAuthority, pid: int) -> bool:
	return Inventory.held(a.inventory(pid)) == null and is_piece(_off(a, pid))


static func take_apart(a: GameAuthority, pid: int) -> Dictionary:
	if a.vitals(pid).get("asleep", false) or not can_take_apart(a, pid):
		return a._fail(pid, "")
	var wp: Dictionary = _off(a, pid)["piece"]["wp"]
	if not a._rate_ok(pid, 1.0):
		return {"ok": false, "reason": "rate"}
	# Consume first. Replay cannot return these parts a second time.
	Inventory.remove(a.inventory(pid), Hands.OFFHAND, 1)
	a.players[pid].erase(JOB)
	var stock: Dictionary = wp.get("prepared_src", wp["src"])
	var back := [stock]
	var prior: Dictionary = stock.get("prepared", {}).get("wp", {}).get("taken", {})
	for key: String in wp["taken"]:
		var parts: Array = wp["taken"][key]
		back.append_array(parts.slice(prior.get(key, []).size()))
	var dropped := false
	for part: Dictionary in back:
		if Workpieces._give_or_drop(a, pid, part.duplicate(true), a.players[pid]["pos"]) >= 0:
			dropped = true
	a.inventory_changed.emit(pid)
	a.feedback.emit(pid, "Taken apart. No room for some parts: look at your feet." if dropped else "Taken apart.")
	return {"ok": true, "action": "take_apart"}


## A line for the hint box: what holding R would make now, or "".
static func hint_text(a: GameAuthority, pid: int) -> String:
	if can_take_apart(a, pid):
		return "Hold R to take the unfinished piece apart and recover its parts."
	var rid := match_recipe(a, pid)
	if rid == "":
		# An unfinished piece held with nothing that fits it: what it wants next.
		var pa := _piece_addr(a, pid)
		if pa == "":
			return ""
		var ps: Dictionary = Inventory.get_slot(a.inventory(pid), pa)
		return "%s: %s" % [piece_name(ps), next_words(GameData.recipe(str(ps["piece"]["rid"])), ps)]
	var p := plan(a, pid, rid)
	var name := str(GameData.recipe(rid)["name"]).get_slice(" (", 0).to_lower()
	if staged(GameData.recipe(rid)):
		var r := GameData.recipe(rid)
		var j := _target_join(a, pid, rid)
		var n := joins(r).size()
		if not bool(p["ok"]):
			return "Hold R to join the %s: %s" % [name, str(p["why"]).to_lower()]
		if j >= n:
			return "Hold R to finish the %s as it is." % name
		return "Hold R to %s (%s, part %d of %d).%s" % [_join_words(r, j), name, j + 1, n, _move_words(rid)]
	if not bool(p["ok"]):
		return "Hold R to make a %s in your hands: %s" % [name, str(p["why"]).to_lower()]
	var sg := _asked(a, pid, rid, p)
	if not sg.is_empty():
		var why := ask_refusal(a, pid, sg)
		return "%s: optional. Right click to do it, or hold R to leave it out." % Workpieces.stage_words(sg) if why == "" \
			else "%s: optional. %s Hold R to leave it out." % [str(sg["verb"]), why]
	return "Hold R to make a %s in your hands.%s" % [name, _move_words(rid)]


## For joins worked by hand moves: how the hand gets to the marks while R is held.
static func _move_words(rid: String) -> String:
	return "" if HandMoves.craft(rid).is_empty() else " Look over the marks to move your hand to them."


## One swing of the job in the hands (hold R), at the place aimed at on the
## joint (`spot`, HandMoves; -1 for the next one).
static func work(a: GameAuthority, pid: int, spot := -1) -> Dictionary:
	if bool(a.vitals(pid).get("asleep", false)):
		return a._fail(pid, "")
	var rid := match_recipe(a, pid)
	if rid == "":
		return JoinPartner.ready(a, pid)   # takes a carried part into the off-hand, else says what is missing
	var p := plan(a, pid, rid)
	if not bool(p["ok"]):
		return a._fail(pid, str(p["why"]))
	var ss: Array = p["stages"]
	if int(p.get("join", -1)) >= 0 and ss.is_empty():
		# Only optional parts left and the off-hand empty: finish it as it is.
		if not a._rate_ok(pid, 1.0):
			return {"ok": false, "reason": "rate"}
		return _finish_join(a, pid, rid, p, {"ok": true, "action": "hand_craft", "recipe": rid, "progress": 1.0})
	if ss.is_empty():
		return a._fail(pid, "")
	var j := _job(a, pid, rid, int(p.get("join", -1)))
	var asked := _asked(a, pid, rid, p)
	if not asked.is_empty():
		return _answer(a, pid, rid, p, asked, spot)
	if spot == APPLY:
		return {"ok": false, "reason": ""}
	var hits := int(j["hits"])
	var cur: Dictionary = ss[_stage_at(p, hits)]
	var tool: Dictionary = cur["tool"]
	var tool_id := str(tool.get("item", ToolDefs.HAND))
	var look := HandMoves.look_of(rid, int(cur.get("index", -1)))
	var n := int(cur["sg"]["hits"])
	var before := _hits_before(p, _stage_at(p, hits))
	var did := HandMoves.done(j, hits - before, n)
	if not look.is_empty() and HandMoves.refused(did, n, spot):
		return {"ok": false, "reason": "spot"}   # that place is done already
	if not a._rate_ok(pid, Crafting.strike_seconds(cur["sg"], tool_id, float(tool.get("q", -1.0)), float(tool.get("edge", 1.0)))):
		return {"ok": false, "reason": "rate"}
	if hits == 0:
		a.feedback.emit(pid, "Working in your hands: %s." % str(GameData.recipe(rid)["name"]).get_slice(" (", 0).to_lower())
	var worked := 1   # places worked with this swing: each wears the tool and is practice
	var untidy := false   # a place left loose by being worked out of turn
	if not look.is_empty():
		if spot >= 0:
			worked = clampi(HandMoves.pace(a.skill_level(pid, Skills.kind_of(cur["sg"]))), 1, n - (hits - before))
		var loose := HandMoves.stroke(did, n, spot, worked, bool(look.get("order", false)))
		untidy = loose > 0
		j["rough"] = int(j.get("rough", 0)) + loose
		j["spots"] = did
	hits += worked
	j["hits"] = hits
	j["total"] = int(p["total"])
	var out := {"ok": true, "action": "hand_craft", "recipe": rid, "progress": float(hits) / float(p["total"])}
	if not look.is_empty():
		out["move"] = str(look["move"])   # its sound and chips
		out["untidy" if untidy else "tidy"] = true
	if not tool.is_empty():
		_wear_carried(a, pid, str(tool["addr"]), out, float(worked))
	Workpieces._practice(a, pid, Skills.kind_of(cur["sg"]), float(Skills.cfg()["xp_per_action"]) * worked)
	asked = _asked(a, pid, rid, p)
	if not asked.is_empty():
		j.erase("spots")
		return _ask(a, pid, asked, "Done: %s. " % str(cur["sg"]["verb"]).to_lower(), out)
	var nxt := _stage_at(p, hits)
	if hits < int(p["total"]) and nxt != _stage_at(p, hits - 1):
		j.erase("spots")
		a.feedback.emit(pid, "Done: %s. Next: %s." % [str(cur["sg"]["verb"]).to_lower(), str(ss[nxt]["sg"]["verb"]).to_lower()])
	if hits >= int(p["total"]):
		if int(p.get("join", -1)) >= 0:
			return _finish_join(a, pid, rid, p, out)
		return _finish(a, pid, rid, p, out)
	return out


## A carried tool wears for a swing, as a held one does; a broken one leaves
## what survives (Salvage.broken_tool).
static func _wear_carried(a: GameAuthority, pid: int, addr: String, res: Dictionary, mult := 1.0) -> void:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return
	var tid := str(st["item"])
	if Durability.wear(st, Durability.wear_cost(tid, -1) * Classes.mult(a, pid, "tool_wear") * mult):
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
	var pos: Vector3 = a.players[pid]["pos"]
	var in_st: Dictionary = Inventory.remove(inv, input_addr(a, pid, r), 1)
	var wp := Crafting.make_workpiece(in_st, pos, _hand_surface(r))
	wp["recipe"] = rid
	wp["by"] = pid
	_take_stages(a, pid, r, p, wp)
	var rough := int((a.players[pid].get(JOB, {}) as Dictionary).get("rough", 0))
	if rough > 0:
		wp["rough"] = rough
	if bool(p.get("unbound", false)):
		var ub: Array = wp.get("bonuses", [])
		ub.append(Crafting.GLUE_ALONE.duplicate())   # glued, not bound (Block, 2026-12-25)
		wp["bonuses"] = ub
	return _complete(a, pid, r, rid, wp, out, "")


## Take the worked stages' parts (the off-hand's first) into the piece, with
## their glue, bonuses, flags and tool qualities.
static func _take_stages(a: GameAuthority, pid: int, r: Dictionary, p: Dictionary, wp: Dictionary) -> void:
	var inv := a.inventory(pid)
	var dry := bool(r.get("dry_wood", false))
	var taken: Dictionary = wp.get("taken", {})
	var tqs: Array = wp.get("stage_tq", [])
	var worked: Array = wp.get("worked", [])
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
			# Joined part by part, the part in the main hand is the one joined
			# (the haft held, not another in the pack).
			var held = Inventory.held(inv)
			if n > 0 and int(p.get("join", -1)) >= 0 and held != null and str(held["item"]) == k and not is_piece(held) and (not dry or Fires.stack_dry(held)):
				var from_main := Inventory.remove(inv, Inventory.selected_addr(inv), mini(n, int(held["count"])))
				if not from_main.is_empty():
					got.append(from_main)
					n -= int(from_main["count"])
			if n > 0:
				got.append_array(Workpieces._take(a, pid, k, n, dry))
			taken[k] = got
		if sg.has("glue"):
			var glued_by: Array = []
			for k in uses:
				glued_by.append_array(taken.get(k, []))
			wp["glued"] = PoorBatch.glue(float(sg["glue"]), glued_by)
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
		worked.append(int(st.get("index", -1)))
	wp["taken"] = taken
	wp["stage_tq"] = tqs
	wp["worked"] = worked


## The last swing of one join: the first join takes the stock out of its hand
## and makes the unfinished piece in the main hand; a later one adds the
## off-hand's part to it; the last required one finishes the tool there.
static func _finish_join(a: GameAuthority, pid: int, rid: String, p: Dictionary, out: Dictionary) -> Dictionary:
	var r := GameData.recipe(rid)
	var rough := int((a.players[pid].get(JOB, {}) as Dictionary).get("rough", 0))
	var inv := a.inventory(pid)
	var addr := _piece_addr(a, pid)
	var wp: Dictionary
	if addr == "":
		var in_st: Dictionary = Inventory.remove(inv, _stock_addr(a, pid, rid), 1)
		if in_st.has("prepared"):
			wp = (in_st["prepared"]["wp"] as Dictionary).duplicate(true)   # hammered and ground on the ground first
			wp["prepared_src"] = in_st
		else:
			wp = Crafting.make_workpiece(in_st, Vector3.ZERO, _hand_surface(r))
			wp.erase("pos")   # it lives in a hand, not in the world
			wp["recipe"] = rid
			wp["by"] = pid
	else:
		wp = (Inventory.get_slot(inv, addr)["piece"]["wp"] as Dictionary).duplicate(true)
	_take_stages(a, pid, r, p, wp)
	if rough > 0:
		wp["rough"] = int(wp.get("rough", 0)) + rough
	var j := int(p["join"])
	var js := joins(r)
	# Finished only at the last join: with only optional joins left (a knife
	# glued, its binding not needed) it stays a piece, so the binding can still
	# go on, and an empty off-hand finishes it (question 92304).
	var done := j >= js.size() - 1
	var next := ""   # another carried piece this same part goes on
	if addr != "":
		Inventory.remove(inv, addr, 1)   # the piece, now worked on, goes back where it was
		next = _next_piece_addr(a, pid, rid, j)
		if next != "":
			Inventory._put(inv, addr, Inventory.remove(inv, next, 1))
			addr = next   # ... or where the next one was, which takes its place in the hand
	elif Inventory.held(inv) == null:
		addr = Inventory.selected_addr(inv)   # the main hand the haft left
	elif _off(a, pid) == null:
		addr = Hands.OFFHAND
	a.players[pid].erase(JOB)
	if done:
		# Glued and its binding left out: glue alone holds (Block, 2026-12-25).
		var stages := Crafting.stages(r)
		var worked: Array = wp.get("worked", [])
		if wp.has("glued"):
			for i in stages.size():
				if bool(stages[i].get("unless_glued", false)) and not worked.has(i):
					var ub: Array = wp.get("bonuses", [])
					ub.append(Crafting.GLUE_ALONE.duplicate())
					wp["bonuses"] = ub
					break
		return _complete(a, pid, r, rid, wp, out, "" if next != "" else addr)
	var piece := {"item": PIECE, "count": 1, "q": Quality.NONE, "state": {}, "piece": {"rid": rid, "next": j + 1, "wp": wp}}
	Workpieces._practice(a, pid, Skills.kind_of(r), float(Skills.cfg()["xp_per_action"]))
	out["piece"] = piece
	var dropped := -1
	if addr != "" and Inventory.get_slot(inv, addr) == null:
		Inventory._put(inv, addr, piece)
	else:
		dropped = Workpieces._give_or_drop(a, pid, piece, a.players[pid]["pos"])
	if dropped >= 0:
		out["stop"] = true   # no room for more: don't head another shaft onto the ground
		out["release"] = true
	a.inventory_changed.emit(pid)
	var more := _target_join(a, pid, rid) == j   # the same join again, with what is left in the hands
	a.feedback.emit(pid, "Done: %s. %s%s" % [_join_words(r, j), "Keep holding R for the next one." if more and dropped < 0 else next_words(r, piece),
		"" if dropped < 0 else "  No room: dropped at your feet."])
	return out


## An unfinished piece carried outside the hands that `part` goes on next, or {}.
static func piece_for(a: GameAuthority, pid: int, part: Variant) -> Dictionary:
	if part == null or is_piece(part):
		return {}
	for pair in Inventory.stacks(a.inventory(pid)):
		var st: Dictionary = pair[1]
		if not is_piece(st):
			continue
		var r := GameData.recipe(str(st["piece"]["rid"]))
		for j in range(int(st["piece"]["next"]), joins(r).size()):
			if _part_fits(_join_uses(r, j), part):
				return st
			if _join_required(r, j, st["piece"]["wp"]):
				break
	return {}


## Another unfinished piece of this recipe, put away, that join `j` comes next
## on while the other hand still holds its part. "" for none.
static func _next_piece_addr(a: GameAuthority, pid: int, rid: String, j: int) -> String:
	var r := GameData.recipe(rid)
	var inv := a.inventory(pid)
	var other = Inventory.held(inv) if Inventory.held(inv) != null else _off(a, pid)   # the worked piece has just left its hand
	if not _part_fits(_join_uses(r, j), other):
		return ""
	for pair in Inventory.stacks(inv):
		var st: Dictionary = pair[1]
		if not is_piece(st) or str(st["piece"]["rid"]) != rid or int(st["piece"]["next"]) > j:
			continue
		var skips := false
		for k in range(int(st["piece"]["next"]), j):
			skips = skips or _join_required(r, k, st["piece"]["wp"])
		if not skips:
			return str(pair[0])
	return ""


## The finished piece: work out its quality as a workpiece would, put it in
## the hand at `addr` (or the inventory) and say so.
static func _complete(a: GameAuthority, pid: int, r: Dictionary, rid: String, wp: Dictionary, out: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var pos: Vector3 = a.players[pid]["pos"]
	wp["stage"] = Crafting.stages(r).size()   # every stage done: no current one
	Workpieces._apply_tool_bonus(r, wp)
	ColdWork.before_finish(wp)   # a metal head hammered on the ground first
	var kind := Skills.kind_of(r)
	var made := Crafting.output_stack(wp, {}, ToolDefs.HAND, -1.0, a.craft_mods(pid), a.skill_level(pid, kind))
	ColdWork.after_finish(a, pid, wp, made)
	for f in wp.get("flags", []):
		made[str(f)] = true
	Sheaves.keep_line(made, [wp.get("src", {})] + Workpieces._taken_stacks(wp))
	a.players[pid].erase(JOB)
	Workpieces._practice(a, pid, kind, float(Skills.cfg()["xp_per_finish"]))
	CraftChoices.remember(a, pid, str(r["input"]), rid)
	out["completed"] = true
	out["output"] = made
	var dropped := -1
	if addr == Hands.OFFHAND and Hands.two_handed(str(made["item"])):
		addr = Inventory.selected_addr(inv)   # a tool for both hands is never held in the off-hand
	if addr != "" and Inventory.get_slot(inv, addr) == null:
		Inventory._put(inv, addr, made)   # the finished tool where the piece was
		TechTree.learn(a, pid, str(made["item"]), made)
	else:
		dropped = Workpieces._give_or_drop(a, pid, made, pos)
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
