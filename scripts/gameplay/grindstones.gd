class_name Grindstones
extends RefCounted
## The grindstones (automation step 3's first machine; Block, questions
## 100807 (a), 101906 and 101917, 2026-12-28; docs/roadmap/automation.md):
## a sandstone wheel turning over a water trough, that grinds a worn edge
## keen again faster than a whetstone and losing less of the tool.
## - The treadle grindstone (stone age, before mills): whoever grinds works
##   the treadle with a foot, so it needs nobody else and no power.
## - The powered grindstone (copper): belted up from a drive shaft stub on
##   one side (its port), so a mill or treadwheel turns it. It works only
##   while min_w reaches it, and grinds faster the more power it gets.
## Sharpening stays in the player's hands (question 101917): hold right
## click on the stone with the worn tool selected (request_grind), a stroke
## at a time; no hopper feeds it. It regrinds ground stone axes and adzes
## and grinds bronze and iron edges; copper is refused, since it keeps its
## anneal-and-hammer re-edge (Block, question 3466; Whetting, ColdWork), and
## so is a knapped edge, which the wheel would only blunt. Nothing on it
## wears (question 101918: no upkeep).
##
## An entity {"type": "grindstone", "kind" ("treadle" or "powered"), "pos"
## (its foot, the middle of its block), "yaw" (the stone's face toward
## whoever set it down, a quarter turn), "side" (the powered stub's way, a
## block step), "stack" (the item), "w" (watts turning it as last ground:
## the treadle counts as treadle_w, for the look), "w_h" (when)}. Numbers in
## data/survival.json "power" "grindstone". Host only for changes.

const TYPE := "grindstone"
const ITEMS := {"treadle_grindstone": "treadle", "grindstone": "powered"}
const TREADLE_W := 60.0   # what a foot on the treadle gives, for the look only


static func cfg(kind := "") -> Dictionary:
	var c: Dictionary = DriveTrain.cfg().get("grindstone", {})
	return c if kind == "" else (c.get(kind, {}) as Dictionary)


static func is_grindstone(e: Dictionary) -> bool:
	return str(e.get("type", "")) == TYPE


static func is_grindstone_item(item_id: String) -> bool:
	return ITEMS.has(item_id)


static func powered(e: Dictionary) -> bool:
	return str(e.get("kind", "")) == "powered"


## The drive sides it takes power from: the powered stone's stub only.
static func ports(e: Dictionary) -> Array:
	if not powered(e):
		return []
	var s: Array = e.get("side", [1, 0])
	return [Vector2i(int(s[0]), int(s[1]))]


## [min_w, max_w] it asks of its drive: only while someone grinds on it
## (`busy`, set for the moment a stroke reads its share).
static func demand(e: Dictionary) -> Array:
	if not powered(e) or not bool(e.get("busy", false)):
		return [0.0, 0.0]
	var c := cfg("powered")
	return [float(c.get("min_w", 30.0)), float(c.get("max_w", 300.0))]


## Watts that reach powered stone `id` from its drive while it grinds.
static func power_in(a: GameAuthority, id: int, e: Dictionary) -> float:
	var net := DriveTrain.net_for(a, id)
	if net.is_empty() or (net.get("sources", []) as Array).is_empty():
		return 0.0
	e["busy"] = true
	var got := float(DriveTrain.shares(a.entities, net, DriveTrain.power_now(a.entities, net)).get(id, 0.0))
	e.erase("busy")
	return got


# --- what it grinds --------------------------------------------------------

## The edge metal of a stack ("" without one).
static func metal_of(st: Variant) -> String:
	return Whetting.metal_of(st)


## "" when the stone can grind this stack's edge, otherwise why not.
static func refusal(st: Variant) -> String:
	if st == null or not (st is Dictionary) or not (st as Dictionary).has("dur"):
		return "Hold a worn edged tool to the stone: an axe, adze, knife or the like."
	var item := str(st["item"])
	var name := ItemDefs.stack_name(st).to_lower()
	if item in (cfg().get("ground_stone", []) as Array):
		return ""
	var m := metal_of(st)
	if m in (cfg().get("metals", []) as Array):
		return ""
	if m == "copper" or m == Arsenic.metal():
		return "Copper is too soft for the stone: re-edge the %s with a hammer instead (anneal it in a fire first if it has grown brittle)." % name
	if m != "":
		return "The stone only grinds bronze and iron edges."
	if ToolDefs.edge_material(st) != "":
		return "A knapped edge would only be blunted on the wheel: knap a fresh one."
	return "The %s has no edge to grind." % name


## The quality a tool of quality q has after `part` of a whole edge ground
## back with `q_loss` points for a whole edge (never below whetting's min_q).
static func q_after(q: float, q_loss: float, part: float) -> float:
	var floor_q := float(Whetting.cfg().get("min_q", 5.0))
	return maxf(minf(q, floor_q), q - q_loss * part)


# --- grinding --------------------------------------------------------------

## Hold right click on stone `id` with the worn tool selected: one stroke.
static func grind(a: GameAuthority, pid: int, id: int) -> Dictionary:
	var e := a.entities.get_entity(id)
	if not is_grindstone(e):
		return a._fail(pid, "")
	if not a._in_reach(pid, a._closest_on(pid, aabb_of(e))):
		return a._fail(pid, "Too far away.")
	var inv := a.inventory(pid)
	var addr := Inventory.selected_addr(inv)
	var st = Inventory.get_slot(inv, addr)
	var why := refusal(st)
	if why != "":
		return a._fail(pid, why)
	var name := ItemDefs.stack_name(st).to_lower()
	var full := Durability.max_of(st)
	if int(st.get("dur", 0)) >= full:
		return a._fail(pid, "The %s is already keen." % name)
	var kind := str(e.get("kind", "treadle"))
	var c := cfg(kind)
	var share := float(c.get("share", 0.1))
	var w := TREADLE_W
	if powered(e):
		w = power_in(a, id, e)
		if w < float(c.get("min_w", 30.0)):
			return a._fail(pid, "The stone isn't turning: belt it to a turning shaft (its stub is the side with the small pulley).")
		share *= clampf(w / maxf(1.0, float(c.get("max_w", 300.0))), 0.5, 1.0)
	if not a._rate_ok(pid, float(c.get("stroke_s", 0.6))):
		return {"ok": false, "reason": "rate"}
	var was := int(st["dur"])
	var part := minf(share, float(full - was) / float(maxi(1, full)))
	st["q"] = q_after(float(st.get("q", 50.0)), float(c.get("q_loss", 0.5)), part)
	full = Durability.max_of(st)   # a little lower with the quality ground off
	var now_dur := mini(full, was + maxi(1, ceili(share * float(full))))
	st["dur"] = now_dur
	st.erase("wear_acc")
	var started := float(e.get("w", 0.0)) <= 0.0
	e["w"] = w
	e["w_h"] = a.clock.hours
	if started:
		a.entities.changed(id)
	a.inventory_changed.emit(pid)
	var res := {"ok": true, "action": "grind", "id": id, "item": st["item"], "dur": now_dur, "q": float(st["q"])}
	if now_dur >= full:
		res["keen"] = true
		a.feedback.emit(pid, "The %s comes off the wet stone with a keen edge again." % name)
	return res


## Let the stone run down a while after the last stroke (for the look).
static func step(a: GameAuthority, _id: int, e: Dictionary, _hours: float) -> bool:
	if float(e.get("w", 0.0)) > 0.0 and a.clock.hours - float(e.get("w_h", -INF)) > float(cfg().get("stop_h", 0.05)):
		e["w"] = 0.0
		return true
	return false


# --- placing ---------------------------------------------------------------

## A quarter-turn yaw whose model +x (the powered stub) points along `side`.
static func yaw_of_side(side: Vector2i) -> float:
	return atan2(-float(side.y), float(side.x))


## The model's +x (its stub side) as a block step for a quarter-turn yaw.
static func side_of_yaw(yaw: float) -> Vector2i:
	return Vector2i(roundi(cos(yaw)), roundi(-sin(yaw)))


## Where a grindstone set down at `target` would stand, or why it can't
## (Systems.plan_item). Read only.
static func plan_at(a: GameAuthority, pid: int, item: String, target: Dictionary) -> Dictionary:
	var kind: String = ITEMS[item]
	if target.get("kind", "") != "voxel" or target.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0):
		return Systems.no("Set the grindstone down on top of level ground.")
	var mc: Vector3i = target["micro"]
	var top := float(mc.y + 1) * VoxelDefs.MICRO_SIZE
	var c := Vector3i(mc.x >> 1, roundi(top), mc.z >> 1)
	var pos := Vector3(c.x + 0.5, top, c.z + 0.5)
	if not a._in_reach(pid, pos):
		return Systems.no("Too far away.")
	if not DriveTrain.at_cell(a, c).is_empty() or not PlacedThings.is_free(a, pos, 0.45):
		return Systems.no("There's something there already.")
	var eye: Vector3 = a.players[pid]["pos"]
	var face := atan2(eye.x - pos.x, eye.z - pos.z)   # the stone's face (model +z) toward the player
	var yaw := snappedf(face, PI * 0.5)
	var side := side_of_yaw(yaw)
	if kind == "powered":
		for d in DriveTrain.DIRS:
			var ne := DriveTrain.at_cell(a, c + Vector3i(d.x, 0, d.y))
			if not ne.is_empty() and DriveTrain.ports(ne).has(-d):
				side = d
				yaw = yaw_of_side(side)
				break
	var e := {"type": TYPE, "kind": kind, "pos": pos, "yaw": yaw, "side": [side.x, side.y], "w": 0.0, "w_h": -INF}
	return {"why": "", "e": e, "turn": yaw}


## Right-click a grindstone on the ground: it stands in its block with its
## stone's face toward you; a powered one turns its stub to a drive piece
## beside it when there is one.
static func set_down(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null or not is_grindstone_item(str(st["item"])):
		return a._fail(pid, "")
	var p := plan_at(a, pid, str(st["item"]), target)
	if str(p["why"]) != "":
		return a._fail(pid, str(p["why"]))
	var e: Dictionary = p["e"]
	var kind := str(e["kind"])
	e["stack"] = Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	var id := a.entities.add(e, true)
	if kind == "powered":
		a.feedback.emit(pid, "You set the grindstone down. Lay a turning shaft to the side with the small pulley, then hold right click on the stone with a worn tool to grind it.")
	else:
		a.feedback.emit(pid, "You set the grindstone down. Hold right click on the stone with a worn tool selected: your foot works the treadle as you grind.")
	return {"ok": true, "action": "set_grindstone", "id": id, "kind": kind}


## E on a grindstone: how it is used (grinding is holding right click).
static func interact(a: GameAuthority, pid: int, _id: int, e: Dictionary) -> Dictionary:
	var line := "Select a worn ground stone, bronze or iron tool and hold right click on the stone to grind it."
	if powered(e):
		line += " The stone turns only while its drive turns."
	else:
		line += " Your foot works the treadle as you grind."
	a.feedback.emit(pid, line)
	return {"ok": true, "action": "grindstone_info"}


## Hold E: take it back up.
static func take(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if not a._in_reach(pid, a._closest_on(pid, aabb_of(e))):
		return a._fail(pid, "Too far away.")
	var ps: Dictionary = e["stack"]
	if a.give_stack(pid, ps.duplicate(true)) == 0:
		return a._fail(pid, a._room_for(pid, ps["item"]))
	a.entities.remove(id)
	return {"ok": true, "action": "take_grindstone", "item": ps["item"]}


static func aabb_of(e: Dictionary) -> AABB:
	var p: Vector3 = e["pos"]
	var h := 1.1 if powered(e) else 0.95
	return AABB(p + Vector3(-0.5, 0, -0.5), Vector3(1.0, h, 1.0))


## Player-facing lines: the name, whether it turns, what it grinds.
static func describe(a: GameAuthority, e: Dictionary) -> PackedStringArray:
	var out := PackedStringArray(["Powered grindstone" if powered(e) else "Treadle grindstone"])
	var turning := float(e.get("w", 0.0)) > 0.0
	if powered(e):
		var net := DriveTrain.net_for(a, int(e["id"]))
		var w := DriveTrain.power_now(a.entities, net) if not net.is_empty() and not (net.get("sources", []) as Array).is_empty() else 0.0
		if w > 0.0:
			out.append("its drive turns: %s" % Units.power(w))
		elif net.is_empty() or (net.get("sources", []) as Array).is_empty():
			out.append("no drive: lay a shaft to the side with the small pulley")
		else:
			out.append("its drive is still")
	elif turning:
		out.append("turning")
	out.append("grinds ground stone, bronze and iron edges")
	return out


## What the shared dispatchers call for a grindstone (Systems, question 1603).
static func system_hooks() -> Dictionary:
	return {
		"types": {TYPE: {
			"aabb": aabb_of,
			"interact": interact,
			"take_up": true,
			"take_step": take,
			"takes": true,
			"step": step,
			"hint": GrindHints.fill,
			"mesh": DriveViews.mesh_for,
			"restyle": DriveViews.restyle,
			"redraw": true,
		}},
		"place_item": [is_grindstone_item, set_down],
		"plan_item": plan_at,
		"rmb_hint": GrindHints.rmb,
		"views": [DriveViews],
	}
