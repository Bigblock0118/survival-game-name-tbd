class_name Lathes
extends RefCounted
## The powered lathe (automation slice 5; Block, questions 100807, 101906 and
## 101912, and the card of 2026-12-30 "Build it as planned";
## docs/design/lathes.md): a heavy bed whose spindle is belted up from the
## level drive shaft under it. A Machines kind ("lathe") that the shared
## machine code steps, powers and draws; this helper holds what is its own:
## - its pattern peg ("pattern", a recipe id from its "turns"): right-click
##   one finished turned piece (a bowl, a haft...) onto it and from then on
##   it takes only that craft's blanks ("load"), from the rack behind or a
##   chute, and turns them one at a time into its tray ("done");
## - its "extra" slot: the one kind of thing a craft takes besides its blank
##   (stakes for a drive shaft's bearing journals, a whorl for a spindle),
##   taken from the same rack or chute line into its own slot (as the edge
##   runner's grog, question 101910);
## - its slide rest ("chisel"): a copper or bronze chisel, right-clicked in,
##   which wears with every stroke; while it is too blunt for another piece
##   the lathe stands and says why (whet a bronze one at the grindstone,
##   re-edge a copper one with a hammer).
## A piece comes out of the craft's own recipe (Crafting.output_stack) on the
## "power_lathe" surface: the blank's quality x its factor, held under the
## chisel's by the usual weakest-part rule. Numbers in data/survival.json
## "machines" "lathe". Host only.

const KIND := "lathe"
const ITEM := "power_lathe"
const SURFACE := "power_lathe"


static func cfg() -> Dictionary:
	return Machines.cfg(KIND)


static func is_lathe(e: Dictionary) -> bool:
	return str(e.get("type", "")) == Machines.TYPE and str(e.get("kind", "")) == KIND


## The recipes it can turn.
static func turns() -> Array:
	return cfg().get("turns", [])


## The recipe whose finished piece is `item_id`, among those it turns, or "".
static func pattern_for(item_id: String) -> String:
	for rid in turns():
		if str(GameData.recipe(str(rid)).get("output", "")) == item_id:
			return str(rid)
	return ""


static func pattern(e: Dictionary) -> String:
	return str(e.get("pattern", ""))


## The one kind of thing recipe `rid` takes besides its blank: [item, count a piece], or ["", 0].
static func extra_of(rid: String) -> Array:
	var r := GameData.recipe(rid)
	for sg: Dictionary in Crafting.stages(r):
		for k in sg.get("uses", {}):
			return [str(k), int(sg["uses"][k])]
	return ["", 0]


## Strokes a piece takes: its recipe's hits.
static func strokes_of(rid: String) -> int:
	var n := 0
	for sg: Dictionary in Crafting.stages(GameData.recipe(rid)):
		n += int(sg.get("hits", 1))
	return maxi(1, n)


static func is_chisel(st: Dictionary) -> bool:
	var it := str(st.get("item", ""))
	return ToolDefs.form_of(it) == "chisel" and Crafting.edge_category(it) == "metal"


static func chisel(e: Dictionary) -> Dictionary:
	return e.get("chisel", {})


static func extra(e: Dictionary) -> Dictionary:
	return e.get("extra", {})


## What the pattern makes of `item_id`: {"item", "count", "takes", "lathe" (the recipe)}, or {}.
static func entry(e: Dictionary, item_id: String) -> Dictionary:
	var rid := pattern(e)
	if rid == "":
		return {}
	var r := GameData.recipe(rid)
	if str(r.get("input", "")) != item_id:
		return {}
	return {"item": str(r["output"]), "count": int(r.get("count", 1)), "takes": 1, "lathe": rid}


## Things it takes in: blanks for its pattern, what the pattern adds, and a chisel.
static func accepts(e: Dictionary, st: Dictionary) -> bool:
	var it := str(st.get("item", ""))
	if is_chisel(st):
		return true
	if not entry(e, it).is_empty():
		return true
	var ex := extra_of(pattern(e))
	return ex[0] != "" and it == ex[0]


## How many of `st` it can take now (a chute or the hand).
static func room_for(e: Dictionary, st: Dictionary) -> int:
	var it := str(st.get("item", ""))
	if is_chisel(st):
		return 1 if chisel(e).is_empty() else 0
	var ex := extra_of(pattern(e))
	if ex[0] != "" and it == ex[0]:
		var have := extra(e)
		if not have.is_empty() and not Inventory.same_kind(have, st):
			return 0
		return maxi(0, int(cfg().get("extra_slot", 16)) - int(have.get("count", 0)))
	if entry(e, it).is_empty():
		return 0
	var load: Dictionary = e.get("load", {})
	if not load.is_empty() and (str(load["item"]) != it or not Inventory.same_kind(load, st)):
		return 0
	return maxi(0, int(cfg().get("hopper", 16)) - Machines.loaded(e))


## Put `piece` (no more than room_for allows) into its slot.
static func put(e: Dictionary, piece: Dictionary) -> void:
	if is_chisel(piece):
		e["chisel"] = piece
		return
	var ex := extra_of(pattern(e))
	if ex[0] != "" and str(piece["item"]) == ex[0]:
		if extra(e).is_empty():
			e["extra"] = piece
		else:
			Inventory.merge_stack(e["extra"], piece, int(piece["count"]))
		return
	var load: Dictionary = e.get("load", {})
	if load.is_empty():
		e["load"] = piece
		e["work"] = 0.0
	else:
		Inventory.merge_stack(load, piece, int(piece["count"]))


## Wear the chisel takes for a piece of `rid`.
static func wear_for(rid: String) -> float:
	return float(cfg().get("wear_per_stroke", 0.5)) * strokes_of(rid)


## Why it can't turn the next piece of `en` now ("" when it can).
static func refusal(e: Dictionary, en: Dictionary) -> String:
	var c := chisel(e)
	var rid := str(en.get("lathe", ""))
	if c.is_empty():
		return "no chisel in its slide rest: right-click a copper or bronze chisel into it"
	if float(c.get("dur", 0.0)) <= wear_for(rid) + 0.0001:
		return "its chisel is blunt: whet a bronze one at the grindstone, re-edge a copper one with a hammer"
	var ex := extra_of(rid)
	if ex[0] != "" and int(extra(e).get("count", 0)) < int(ex[1]):
		return "waiting for %d %s for each piece" % [int(ex[1]), ItemDefs.item_name(str(ex[0])).to_lower()]
	return ""


static func can_do(e: Dictionary, en: Dictionary) -> bool:
	return refusal(e, en) == ""


## Joules a piece takes: its strokes' worth.
static func joules(en: Dictionary) -> float:
	return float(cfg().get("kj_per_stroke", 2.5)) * 1000.0 * strokes_of(str(en.get("lathe", "")))


## A piece turned from blank `one`: the extra taken, the chisel worn, the
## finished piece put in the tray.
static func made(e: Dictionary, one: Dictionary, en: Dictionary) -> void:
	var rid := str(en["lathe"])
	var wp := Crafting.make_workpiece(one, e["pos"], SURFACE)
	wp["recipe"] = rid
	var extras := {}
	var ex := extra_of(rid)
	if ex[0] != "":
		var have := extra(e)
		var taken := Inventory._piece(have, int(ex[1]))
		have["count"] = int(have["count"]) - int(ex[1])
		if int(have["count"]) <= 0:
			e["extra"] = {}
		extras[str(ex[0])] = [taken]
	var c := chisel(e)
	var out := Crafting.output_stack(wp, extras, str(c.get("item", "")), float(c.get("q", 50.0)))
	Durability.wear(c, wear_for(rid))
	e["turned"] = int(e.get("turned", 0)) + 1   # a new blank rolls down from the rack (DriveViews)
	Mortars._put_done(e, out)


## Right-click a finished turned piece onto it: its pattern peg is set to make that.
static func set_pattern(a: GameAuthority, pid: int, id: int, e: Dictionary, st: Dictionary) -> Dictionary:
	var rid := pattern_for(str(st["item"]))
	if rid == "":
		return a._fail(pid, Machines.takes_line(KIND))
	if not a._in_reach(pid, a._closest_on(pid, EntityManager.aabb_of(e))):
		return a._fail(pid, "Too far away.")
	if rid == pattern(e):
		return a._fail(pid, "Its pattern peg is already set to that.")
	var load: Dictionary = e.get("load", {})
	if not load.is_empty() and str(load["item"]) != str(GameData.recipe(rid)["input"]):
		return a._fail(pid, "Take its %s out first (E): they aren't blanks for that." % ItemDefs.item_name(str(load["item"])).to_lower())
	if not extra(e).is_empty() and str(extra(e)["item"]) != str(extra_of(rid)[0]):
		return a._fail(pid, "Take its %s out first (E)." % ItemDefs.item_name(str(extra(e)["item"])).to_lower())
	e["pattern"] = rid
	a.entities.changed(id)
	var r := GameData.recipe(rid)
	var ex := extra_of(rid)
	var then := " and %d %s for each" % [int(ex[1]), ItemDefs.item_name(str(ex[0])).to_lower()] if ex[0] != "" else ""
	a.feedback.emit(pid, "You hang the %s on its pattern peg: it turns %s from %s%s." % [ItemDefs.item_name(str(st["item"])).to_lower(),
		ItemDefs.item_name(str(r["output"])).to_lower(), ItemDefs.item_name(str(r["input"])).to_lower(), then])
	return {"ok": true, "action": "set_pattern", "id": id, "recipe": rid}


## Right-click a chisel, blanks or the extra onto it.
static func add(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	if not a._in_reach(pid, a._closest_on(pid, EntityManager.aabb_of(e))):
		return a._fail(pid, "Too far away.")
	if not accepts(e, st):
		if pattern_for(str(st["item"])) != "":
			return set_pattern(a, pid, id, e, st)
		if pattern(e) == "":
			return a._fail(pid, str(cfg().get("takes_line", "")))
		return a._fail(pid, "It is set to turn %s: it takes only %s for that." % [ItemDefs.item_name(str(GameData.recipe(pattern(e))["output"])).to_lower(),
			ItemDefs.item_name(str(GameData.recipe(pattern(e))["input"])).to_lower()])
	var room := room_for(e, st)
	if room <= 0:
		if is_chisel(st):
			return a._fail(pid, "There's a chisel in its slide rest already: press E to take things out of it.")
		return a._fail(pid, "It's full.")
	var piece := Inventory.remove(inv, addr, mini(room, int(st["count"])))
	a.inventory_changed.emit(pid)
	put(e, piece)
	e["w"] = DriveTrain.share_now(a, id)
	a.entities.changed(id)
	var line := "You clamp the %s in its slide rest." % ItemDefs.stack_name(piece).to_lower() if is_chisel(piece) \
		else "You put %d %s in." % [int(piece["count"]), ItemDefs.item_name(str(piece["item"])).to_lower()]
	var why := _waiting(e) if Machines.batch(e).is_empty() else ""
	a.feedback.emit(pid, line + (" It stands: %s." % why if why != "" else ""))
	return {"ok": true, "action": "fill_machine", "id": id, "count": int(piece["count"])}


static func _waiting(e: Dictionary) -> String:
	var load: Dictionary = e.get("load", {})
	if load.is_empty():
		return ""
	var en := entry(e, str(load["item"]))
	return "" if en.is_empty() else refusal(e, en)


## Its own lines for the crosshair, after the machine's.
static func describe(e: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var rid := pattern(e)
	if rid == "":
		out.append("pattern peg empty: right-click a turned bowl, haft, mallet, spindle or drive shaft onto it")
	else:
		out.append("turns %s" % ItemDefs.item_name(str(GameData.recipe(rid)["output"])).to_lower())
	var c := chisel(e)
	out.append("slide rest: empty" if c.is_empty() else "slide rest: %s, %d%% sharp" % [ItemDefs.stack_name(c).to_lower(), roundi(maxf(0.0, Durability.fraction(c)) * 100.0)])
	if not extra(e).is_empty():
		out.append("%d %s for its pieces" % [int(extra(e)["count"]), ItemDefs.item_name(str(extra(e)["item"])).to_lower()])
	var why := _waiting(e)
	if why != "":
		out.append(why)
	return out


## What the drawing shows (blanks in the rack, a chisel, pieces in the tray),
## so the view is drawn again when it changes.
static func look(e: Dictionary) -> String:
	var k := ""
	if not (e.get("load", {}) as Dictionary).is_empty():
		k += "b"
	if not chisel(e).is_empty():
		k += "c"
	if not (e.get("done", []) as Array).is_empty():
		k += "m"
	return k
