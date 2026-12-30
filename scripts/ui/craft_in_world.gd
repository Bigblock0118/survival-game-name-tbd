class_name CraftInWorld
extends RefCounted
## Crafting where the piece lies, without a crafting window (Block's
## playtest, 2026-12-19: "knapping and carving systems are supposed to be in
## world"; Block chose the short list by the crosshair, question 780; weaving
## and coil pots followed and the window went, questions 781 and 782,
## 2026-12-20). Read-only helpers for the UI: what the pick list offers, the
## lines under the crosshair (what is being made, the quality if finished
## now, what the aimed cell or crossing or coil would do) and its key rows.
## Every change still goes through GameAuthority (request_craft_choose,
## _orient, _strike, _weave, _take_back).

const TAKE := "_take"   # the pick list's last row: pick the stock back up, or abandon the work
const OVER_DOT := Color(0.91, 0.74, 0.39)    # the marks' gold: over, or twist
const UNDER_DOT := Color(0.45, 0.66, 0.95)   # and their blue: under, or wrap
const LAST := "_last"   # the goal tiles' first one: what was made from this stock last time (Block, 2026-12-28)
const RISK_AMBER := 0.05   # chance a strike costs part of the outline: the aimed cell shows amber
const RISK_RED := 0.20     # ... and red


## The pick list for a workpiece: one row per recipe that takes its stock,
## then the take-back row. Each row: {"id", "label", "tag", "ok", "why",
## "current"}, plus "greyed" (can be chosen, but parts or a tool are
## missing), "ready" (everything for it is carried), "by_tool" (the held tool
## starts it) and "last" (made from this stock last time). With the player
## known (`a`), the order and those marks come from CraftChoices (Block,
## 2026-12-19 and 2026-12-28); without one, recipes that can't be chosen here
## come after the rest, greyed with the reason. `goal` keeps one goal's rows;
## `find` (typed letters) searches every goal instead, with no take-back row.
static func rows(e: Dictionary, a: GameAuthority = null, pid := 0, goal := "", find := "") -> Array:
	if a != null:
		return _choice_rows(e, a, a.ui_pid if pid == 0 else pid, goal, find)
	var ok_rows := []
	var no_rows := []
	var started := Crafting.started(e)
	var worn := Durability.fraction(e["src"]) < 0.999
	for rid in GameData.recipes_for_input(str(e["src"]["item"])):
		var r := GameData.recipe(rid)
		if not Crafting.metal_ok(r, e["src"]) or StoneStriking.is_struck(rid):
			continue   # bronze-only work for copper stock (question 3469)
		var why := ""
		if started and str(e["recipe"]) != rid:
			why = "Work has started on something else."
		elif r["kind"] == "repair" and not worn:
			why = "Still sharp: nothing to re-edge yet."
		elif Crafting.stone_refusal(r, e["src"]) != "":
			why = Crafting.stone_refusal(r, e["src"])   # too soft a stone (Block, 2026-12-25)
		elif not (r["surfaces"] as Dictionary).has(e["surface"]):
			var on := PackedStringArray()
			for s in r["surfaces"]:
				on.append(str(GameData.surfaces().get(s, s)).to_lower())
			why = "Made only on %s." % " or ".join(on)
		var row := {"id": rid, "label": str(r["name"]), "tag": tag_of(r, str(rid)), "ok": why == "", "why": why,
			"current": str(e["recipe"]) == rid}
		if why == "":
			ok_rows.append(row)
		else:
			no_rows.append(row)
	var out := ok_rows + no_rows
	out.append({"id": TAKE, "label": _take_label(e), "tag": "", "ok": true, "why": "", "current": false})
	return out


static func _choice_rows(e: Dictionary, a: GameAuthority, pid: int, goal: String, find: String) -> Array:
	var all := CraftChoices.entries(a, pid, e)
	var typed := find.strip_edges() != ""
	var out := []
	for x in CraftChoices.filtered(all, find) if typed else CraftChoices.in_goal(all, goal):
		out.append(_row(x, goal == "" and not typed))
	if typed:
		return out
	var started := Crafting.started(e)
	out.append({"id": TAKE, "label": _take_label(e), "tag": "", "ok": true, "why": "", "current": false})
	return out


## One of CraftChoices' entries as a pick-list row; `pin`: say "Last: " before
## the name of what was made last time (a list with no goal tile for it).
static func _row(x: Dictionary, pin := false) -> Dictionary:
	var ok := bool(x["choosable"])
	var why := str(x["why"])
	if bool(x["locked"]):
		why = "Work has started on something else."
	elif not ok:
		why = why.left(1).to_upper() + why.substr(1) + "."
	elif why != "":
		why = "Needs " + why + " (choose it now and fetch them while you work)."
	return {"id": str(x["rid"]), "label": ("Last: %s" if pin and bool(x["last"]) and not bool(x["locked"]) else "%s") % str(x["name"]),
		"tag": tag_of(GameData.recipe(str(x["rid"])), str(x["rid"])), "ok": ok, "why": why, "current": bool(x["chosen"]), "greyed": not bool(x["ready"]),
		"ready": bool(x["ready"]) and ok, "by_tool": bool(x["by_tool"]), "last": bool(x["last"])}


## The goal tiles a long list opens on (`CraftChoices.goal_tiles`), each
## {goal, label, ready, later, names, out, sub}: first the last pick, "Last:
## <recipe>" (goal LAST, with its pick-list `row`), then one per goal, then a
## last tile {goal: TAKE} for picking the stock back up. [] when the list is
## short or work has started on one recipe: `rows` is then shown straight
## away.
static func goals(e: Dictionary, a: GameAuthority, pid := 0) -> Array:
	if e.is_empty() or a == null:
		return []
	pid = a.ui_pid if pid == 0 else pid
	var all := CraftChoices.entries(a, pid, e)
	var tiles := CraftChoices.goal_tiles(all)
	if tiles.is_empty():
		return []
	for t in tiles:
		t["label"] = "Everything" if str(t["goal"]) == "" else str(t["goal"])
		var ready := int(t["ready"])
		var later := int(t["later"])
		if later == 0:
			t["sub"] = "%d ready" % ready
		elif ready == 0:
			t["sub"] = "%d later" % later
		else:
			t["sub"] = "%d ready, %d later" % [ready, later]
	var last := CraftChoices.last_entry(all)
	if not last.is_empty():
		var row := _row(last)
		tiles.push_front({"goal": LAST, "label": "Last: %s" % str(last["name"]), "ready": int(bool(row["ready"])), "later": int(not bool(row["ready"])),
			"names": [str(last["name"])], "out": str(last["output"]), "sub": "ready" if bool(row["ready"]) else "something missing", "row": row})
	tiles.append({"goal": TAKE, "label": _take_label(e), "ready": 0, "later": 0,
		"names": [], "out": "", "sub": ""})
	return tiles


## The tile to highlight when the tiles open: the last pick when it can be
## made again now, else its goal, else the first goal with something ready.
static func first_tile(tiles: Array, e: Dictionary, a: GameAuthority, pid := 0) -> int:
	if tiles.is_empty() or (str(tiles[0]["goal"]) == LAST and int(tiles[0]["ready"]) > 0):
		return 0
	pid = a.ui_pid if pid == 0 else pid
	var want := CraftChoices.start_goal(CraftChoices.entries(a, pid, e))
	for i in tiles.size():
		if str(tiles[i]["goal"]) == want and want != "":
			return i
	return 0


## Does this piece's list get a search box (CraftChoices.wants_filter)?
static func searchable(e: Dictionary, a: GameAuthority, pid := 0) -> bool:
	return not e.is_empty() and a != null and CraftChoices.wants_filter(CraftChoices.entries(a, a.ui_pid if pid == 0 else pid, e))


## The last row's words. Forged metal comes up as it is, whatever was done to it.
static func _take_label(e: Dictionary) -> String:
	if Smithing.worked(e):
		return "Lift it as it is"
	if not Crafting.started(e):
		return "Pick it back up"
	return "Abandon it (the work is lost)" if _lost_if_left(e) else "Take it apart"


## Knapped or carved work can't be put back (Workpieces._abandon): taking
## it apart once started loses it. Assembly, repair, weaving and coil pots
## give back what went in.
static func _lost_if_left(e: Dictionary) -> bool:
	return str(Crafting.recipe_of(e).get("kind", "")) == "pattern"


## The row to start on: the recipe already chosen, else the first that can be
## chosen and has everything, else the first that can be.
static func first_row(list: Array) -> int:
	for i in list.size():
		if bool(list[i]["current"]):
			return i
	for i in list.size():
		if bool(list[i]["ok"]) and not bool(list[i].get("greyed", false)):
			return i
	for i in list.size():
		if bool(list[i]["ok"]):
			return i
	return 0


## A short word for how a recipe is worked.
static func tag_of(r: Dictionary, rid := "") -> String:
	match str(r["kind"]):
		"pattern":
			return Skills.kind_name(Skills.kind_of(r)).to_lower()
		"weave":
			return str(Twisting.words(r)["work"])
		"coil":
			return "coiling"
		"repair":
			return "re-edge"
	if not Smithing.recipe_cfg(rid).is_empty():
		return "shaped hot"
	var n := Crafting.stages(r).size()
	return "%d step%s" % [n, "" if n == 1 else "s"]


## Detail lines for a pick-list row: what it needs and what it leads to.
static func row_detail(e: Dictionary, row: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	if str(row["id"]) == TAKE:
		if Smithing.worked(e):
			out.append("It comes up as it is now, blows, cracks and all. Lay it back down to go on.")
		elif Crafting.started(e) and _lost_if_left(e):
			out.append("Knapped or carved work can't be undone: what is left goes to waste.")
		else:
			out.append("The %s and every part put in come back to you." % ItemDefs.stack_name(e["src"]).to_lower())
		return out
	var r := GameData.recipe(str(row["id"]))
	if not bool(row["ok"]) or bool(row.get("greyed", false)):
		out.append(str(row["why"]))
	var first: Dictionary = r if r["kind"] in ["pattern", "weave", "coil"] else Crafting.stages(r)[0]
	match str(r["kind"]):
		"pattern":
			out.append("Strike off %d cells around the outline with %s." % [Crafting.total_to_remove(r), Crafting.tool_word(r)])
		"weave":
			if Twisting.is_twist(r):
				out.append("Twisted where it lies, strand by strand: left click twists a turn, right click wraps it over the next strand (%d turns, %d strands)." % [Weaving.total(r), (r["weave"] as Array).size()])
			else:
				out.append("Woven where it lies, row by row: left click passes the weft over a crossing, right click under it (%d crossings)." % Weaving.total(r))
		"coil":
			out.append("Built where it stands, from the base up: left click lays each coil out to its width, right click smooths it into the one below (%d coils)." % Coiling.total(r))
		_:
			if Smithing.recipe_cfg(str(row["id"])).is_empty():
				out.append("First: %s, with %s." % [str(first["verb"]).to_lower(), Crafting.tool_word(first)])
			else:
				out.append("Shaped hot on the anvil with %s: strike it to the gold outline." % Crafting.tool_word({"tool": "forge"}))
	if bool(row.get("by_tool", false)) and not bool(row.get("greyed", false)):
		out.append("The tool in your hand starts this.")
	if bool(row["current"]) and Crafting.is_steps(r):
		var dl := Crafting.describe(e)
		for i in range(2, dl.size()):
			out.append(dl[i])   # every step, the one you're on marked
	var pick := MaterialAdvice.pick_line(str(row["id"]), e["src"])   # how good this stone or wood is for it
	if pick != "":
		out.append(pick)
	var lt := GuideBook.leads_to(str(row["id"]))
	if lt != "":
		out.append(lt)
	return out


## The workpiece as it would be with `rid` chosen, for the outline preview on
## the piece while the list is open (the outline on the stone, the mat's
## edge, the pot's wall); {} when there is nothing to preview.
static func preview(e: Dictionary, rid: String) -> Dictionary:
	if rid == "" or rid == TAKE or Crafting.started(e):
		return {}
	var r := GameData.recipe(rid)
	if r.is_empty() or not r["kind"] in ["pattern", "weave", "coil"]:
		return {}
	var c := e.duplicate(true)
	if Crafting.choose(c, rid) != "":
		return {}
	return c


## The field guide page for what is on the piece: its recipe, or the stock.
static func guide_page(e: Dictionary, rid := "") -> String:
	if rid == "" or rid == TAKE:
		rid = str(e.get("recipe", ""))
	return "recipe:" + rid if rid != "" else "item:" + str(e["src"]["item"])


## "If finished now" in one line, with what moves it most (the crafting
## window's quality breakdown, shortened for under the crosshair).
static func quality_line(a: GameAuthority, pid: int, e: Dictionary) -> String:
	var ht := a.held_tool(pid)
	var skill := a.skill_level(pid, Skills.kind_of(Crafting.recipe_of(e)))
	var pv := Crafting.preview(e, ht[0], ht[1], a.craft_mods(pid), skill)
	if pv.is_empty():
		return ""
	var bits := PackedStringArray()
	for l in pv.get("lines", []):
		var f := float(l[1])
		if absf(f - 1.0) >= 0.005:
			bits.append("%s %s" % [str(l[0]).to_lower(), Percent.of(f)])
	var s := "If finished now: quality %d (material %d" % [roundi(float(pv["final"])), roundi(float(pv["base"]))]
	if not bits.is_empty():
		s += "; " + ", ".join(bits)
	if bool(pv["limited"]):
		s += "; held at the stage's limit of %d" % int(pv["ceiling"])
	return s + ")"


## What striking cell `i` would do, for the line under the crosshair.
static func cell_line(a: GameAuthority, pid: int, e: Dictionary, i: int) -> String:
	var w := int(e["w"])
	var bits := PackedStringArray()
	if Crafting.is_flaw(e, i):
		bits.append("A flaw" + (" inside the outline: it lowers the quality if it stays." if Crafting.outline(e, i % w, i / w) == "#" else "."))
	var why := Crafting.refuse_strike(e, i)
	if why != "":
		bits.append(why)
		return " ".join(bits)
	var ht := a.held_tool(pid)
	var skill := a.skill_level(pid, Skills.kind_of(Crafting.recipe_of(e)))
	var rk := Crafting.strike_risk(e, i, ht[1], skill, ht[0])
	if rk["mistake"]:
		bits.append("Part of the outline: striking it is a mistake.")
	elif not Crafting.on_edge(e, i % w, i / w):
		bits.append("Not on the edge yet: work in from the rim.")
	elif float(rk["fracture"]) > 0.0:
		bits.append("Fracture chance %d%%; %d%% that it takes part of the outline." % [
			roundi(100.0 * float(rk["fracture"])), roundi(100.0 * float(rk["outline"]))])
	else:
		bits.append("Safe to strike off.")
	return " ".join(bits)


## The crosshair box for a knapping or carving piece: [title, info, actions]
## (HUD.set_target). `cell` is the aimed cell, or -1.
static func pattern_target(a: GameAuthority, pid: int, e: Dictionary, cell: int) -> Array:
	var r := Crafting.recipe_of(e)
	var ht := a.held_tool(pid)
	var title := "%s: %s" % [str(r["name"]), Skills.kind_name(Skills.kind_of(r)).to_lower()]
	var info := PackedStringArray()
	var head := "%d of %d cells left  ·  mistakes %d of %d" % [Crafting.remaining(e), Crafting.total_to_remove(r),
		int(e["mistakes"]), int(r.get("max_mistakes", 3))]
	var fl := Crafting.flaws_present(e).size()
	if fl > 0:
		head += "  ·  flaws %d (%d inside the outline)" % [fl, Crafting.flaws_in_outline(e)]
	info.append(head)
	var ql := quality_line(a, pid, e)
	if ql != "":
		info.append(ql)
	var acts: Array = []
	var w := int(e["w"])
	if not Crafting.tool_ok(r, ht[0]):
		var draws := ToolSwap.best(a, pid, r)
		acts.append(["LMB", "Strike: needs %s" % Crafting.tool_word(r) if draws.is_empty() else "Strike" + ToolSwap.words(draws), not draws.is_empty()])
	elif cell >= 0:
		info.append(cell_line(a, pid, e, cell))
		var can := Crafting.refuse_strike(e, cell) == "" and Crafting.on_edge(e, cell % w, cell / w)
		acts.append(["LMB", "Strike this cell (%s s)" % ("%.1f" % Crafting.strike_seconds(r, ht[0], ht[1], ht[2])), can])
	else:
		acts.append(["LMB", "Aim at a cell on the edge, outside the gold outline", false])
	if not Crafting.started(e):
		acts.append(["RMB", "Move outline", cell >= 0])
		acts.append(["R", "Turn", true])
		acts.append(CraftKeys.row("Shift+R", "Mirror", true, {"no_pad": true}))   # a pad button later (Block, 2026-12-28)
		acts.append(["E", "Change", true])
	else:
		acts.append(["E", "What to make  ·  abandon it", true])
	acts.append(["G", "Guide", true])
	return [title, "\n".join(info), acts]


## The crosshair box for a weave: [title, info, actions] (HUD.set_target).
## `cell` is the aimed crossing, or -1.
static func weave_target(a: GameAuthority, pid: int, e: Dictionary, cell: int) -> Array:
	var r := Crafting.recipe_of(e)
	var info := PackedStringArray()
	info.append(Weaving.describe_line(e))
	var ql := quality_line(a, pid, e)
	if ql != "":
		info.append(ql)
	var acts: Array = []
	var wd := Twisting.words(r)
	var why := Weaving.refuse(e, cell) if cell >= 0 else str(wd["aim"])
	if why == "":
		info.append(Twisting.want_line(r, Weaving.target(r, e, cell) == "X"))
	else:
		info.append(why)
	var ht := a.held_tool(pid)
	var secs := "%.1f s" % Crafting.strike_seconds(r, ht[0], ht[1], ht[2])
	acts.append(CraftKeys.row("LMB", "%s (%s)" % [wd["over_act"], secs], why == "", {"dot": OVER_DOT}))
	acts.append(CraftKeys.row("RMB", str(wd["under_act"]), why == "", {"dot": UNDER_DOT}))
	acts.append(["E", "What to make  ·  take it apart", true])
	acts.append(["G", "Guide", true])
	return ["%s: %s" % [str(r["name"]), wd["work"]], "\n".join(info), acts]


## The crosshair box for a coil pot: [title, info, actions]. `cell` is the
## aimed cell of the upright plane through the pot, or -1.
static func coil_target(a: GameAuthority, pid: int, e: Dictionary, cell: int) -> Array:
	var r := Crafting.recipe_of(e)
	var info := PackedStringArray()
	info.append(Coiling.describe_line(e))
	var ql := quality_line(a, pid, e)
	if ql != "":
		info.append(ql)
	var lay := Coiling.refuse(e, cell, true) if cell >= 0 else "Aim beside the pot at the height of the next coil: how far out you aim is how wide it is laid."
	var smooth := Coiling.refuse(e, maxi(cell, 0), false)
	info.append(Coiling.hover_text(e, cell) if cell >= 0 else lay)
	var n := Coiling.laid_count(e)
	var acts: Array = []
	if lay == "":
		acts.append(["LMB", "Lay coil %d out to here (%d cells across)" % [n + 1, Coiling.half_at(e, cell) * 2], true])
	else:
		acts.append(["LMB", "Lay the next coil", false])
	acts.append(["RMB", "Smooth coil %d down into the one below" % n if smooth == "" else "Smooth the last coil in", smooth == ""])
	acts.append(["E", "What to make  ·  take it apart", true])
	acts.append(["G", "Guide", true])
	return ["%s: coiling" % str(r["name"]), "\n".join(info), acts]
