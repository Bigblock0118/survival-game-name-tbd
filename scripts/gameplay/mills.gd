class_name Mills
extends RefCounted
## Simple waterwheels and windmills (asked for by Block, 2026-12-21: "begin
## work on simple windmill and waterwheel systems"; first draft). Both are a
## pair of millstones turned by the weather: a waterwheel mill stands on a
## bank with its wheel in the water beside it, a post windmill stands on open
## ground with its sails turned into the wind. Grain (and acorns, dried
## cattail roots) right-clicked into the hopper is ground into the same
## flour or meal the mortar makes, as fast as the power allows (Block,
## question 350: a mill grinds grain for farming's flour, and windmills and
## waterwheels share their machine parts, here the millstones).
##
## Power comes from the existing hooks, in watts: `WaterPower.wheel_power_w`
## (an undershot wheel dipped in a current; a breastshot wheel beside a dam's
## spill, given its head) and `Wind.sail_power_w` (the wind at the sails' hub,
## over the ground's roughness). Grinding a kilogram takes `kj_per_kg` of
## work; below `min_w` the stones don't turn, past `max_w` the millstones
## take no more. Numbers in data/survival.json "mills".
##
## An entity {"type": "mill", "kind": "water" or "wind", "pos" (the foot of
## the mill house or the post), "yaw" (water: toward the wheel; wind: the
## sails' facing, turned into the wind), "stack" (the mill item), "load"
## (grain in the hopper, one kind, or {}), "work" (joules into the current
## portion), "done" (ground stacks waiting), "w" (watts now, for the look
## and the target box), "w_h" (when w was read)}; a water mill also has
## "wheel" ("undershot" or "breastshot"), "col" (the wheel's water column),
## "hub" (the wheel's centre) and "spin" (+1 or -1, the way the current
## turns it). Stepped in the curing pass (Gathering.cure_entity) through the
## active area, so a mill far from every player costs nothing and catches up
## on the hours it missed when one comes back. Host only; clients draw the
## replicated entity.

const TYPE := "mill"
const WATER_ITEM := "waterwheel_mill"
const WIND_ITEM := "post_windmill"


static func cfg() -> Dictionary:
	return GameData.survival_cfg("mills")


static func is_mill_item(item_id: String) -> bool:
	return item_id == WATER_ITEM or item_id == WIND_ITEM or item_id == OvershotWheels.ITEM


static func is_mill(e: Dictionary) -> bool:
	return str(e.get("type", "")) == TYPE


## True when the hopper takes `item_id` (grain, acorns, dried cattail roots).
static func grinds(item_id: String) -> bool:
	return (cfg().get("grinds", []) as Array).has(item_id) and GameData.item(item_id).has("grinds_into")


static func loaded(e: Dictionary) -> int:
	return int((e.get("load", {}) as Dictionary).get("count", 0))


## The hopper can contain food that rotted after it was loaded.
static func blocked_stock(e: Dictionary) -> String:
	var item := str((e.get("load", {}) as Dictionary).get("item", ""))
	if loaded(e) > 0 and not grinds(item):
		return "Take the %s out of the hopper first (E): it cannot be ground." % ItemDefs.item_name(item).to_lower()
	return ""


## Joules to grind one portion of `item_id` (its weight times kj_per_kg).
static func work_needed(item_id: String) -> float:
	return maxf(1.0, float(GameData.item(item_id).get("weight", 0.05)) * float(cfg().get("kj_per_kg", 200.0)) * 1000.0)


## Watts the stones take from `w` watts at the wheel or sails: nothing below
## min_w, at most max_w.
static func usable_w(w: float) -> float:
	var c := cfg()
	if w < float(c.get("min_w", 10.0)):
		return 0.0
	return minf(w, float(c.get("max_w", 2500.0)))


## Portions an hour the mill grinds of `item_id` at `w` watts.
static func per_hour(item_id: String, w: float) -> float:
	return usable_w(w) * 3600.0 / work_needed(item_id)


# --- power ---------------------------------------------------------------

## The power at the wheel or sails of mill `e` at game time `hours`, watts.
static func power_at(a: GameAuthority, e: Dictionary, hours: float) -> float:
	var c := cfg()
	if str(e.get("kind", "")) == OvershotWheels.KIND:
		return OvershotWheels.power_w(a, e, hours)
	if str(e.get("kind", "")) == "wind":
		var wc: Dictionary = c.get("wind", {})
		var r := float(wc.get("sail_m", 3.0))
		return Wind.sail_power_w(a.world, hub_of(e), PI * r * r, hours)
	var wc2: Dictionary = c.get("water", {})
	var col: Array = e.get("col", [0, 0])
	var kind := str(e.get("wheel", "undershot"))
	return WaterPower.wheel_power_w(a.world, int(col[0]), int(col[1]), kind, float(wc2.get("width_m", 1.0)),
		float(wc2.get("dip_m", 0.5)), 0.0, float(wc2.get("share", 0.5)), hours)


## Where the sails' hub or the wheel's centre is.
static func hub_of(e: Dictionary) -> Vector3:
	if e.has("hub"):
		return e["hub"]
	var p: Vector3 = e["pos"]
	var c: Dictionary = cfg().get("wind", {})
	return p + Vector3(0, float(c.get("hub_m", 4.2)), 0)


## Read the power now when it is older than sample_h (the target box and
## the look use e["w"]). True when it changed enough to show.
static func refresh_power(a: GameAuthority, e: Dictionary, force := false) -> bool:
	var now := a.clock.hours
	if not force and now - float(e.get("w_h", -INF)) < float(cfg().get("sample_h", 0.1)):
		return false
	return note_power(a, e, power_at(a, e, now), now)


## A change in power big enough to redraw (a start, a stop, or redraw_share).
static func _shows_change(old: float, w: float) -> bool:
	if (usable_w(old) > 0.0) != (usable_w(w) > 0.0):
		return true
	return absf(w - old) > float(cfg().get("redraw_share", 0.2)) * maxf(old, 1.0)


## A post mill is turned to face the wind (question 1471: it turns itself
## in this first draft). Moves yaw once the wind has veered turn_deg away.
static func _face_wind(a: GameAuthority, e: Dictionary, hours: float) -> void:
	var d: Vector2 = Wind.at(hours, Weather.place(a.world, e["pos"]))["dir"]
	if d.length() < 0.01:
		return
	var want := atan2(-d.x, -d.y)   # the sails face where the wind comes from
	if absf(angle_difference(float(e.get("yaw", 0.0)), want)) > deg_to_rad(float((cfg().get("wind", {}) as Dictionary).get("turn_deg", 20.0))):
		e["yaw"] = want


## Take a power reading `w` made at game hour `now` (DriveTrain reads a
## network's mills together). True when it changed enough to show.
static func note_power(a: GameAuthority, e: Dictionary, w: float, now: float) -> bool:
	var old := float(e.get("w", 0.0))
	e["w"] = w
	e["w_h"] = now
	if str(e.get("kind", "")) == "wind":
		_face_wind(a, e, now)
	return _shows_change(old, w)


## Joules the millstones of mill `e` take over the last `hours`: all the
## mill's own power (up to max_w), as last read for a short step or read at
## up to max_samples points across a long catch-up. Brings "w" up to date.
static func energy_j(a: GameAuthority, e: Dictionary, hours: float) -> float:
	var c := cfg()
	var sample_h := maxf(0.01, float(c.get("sample_h", 0.1)))
	var now := a.clock.hours
	if hours <= sample_h and now - float(e.get("w_h", -INF)) < sample_h:
		return usable_w(float(e.get("w", 0.0))) * hours * 3600.0
	var n := clampi(ceili(hours / sample_h), 1, int(c.get("max_samples", 8)))
	var joules := 0.0
	var w := 0.0
	for i in n:
		w = power_at(a, e, now - hours + (float(i) + 0.5) * hours / float(n))
		joules += usable_w(w) * hours / float(n) * 3600.0
	note_power(a, e, w, now)
	return joules


## Grind for the hours since the mill was last stepped. True if anything
## the players see changed (a portion ground, the power started, stopped or
## moved a lot). Grinding, the millstones take all the mill's power (up to
## max_w) and the shafts laid from it get none (Block, question 1473: "when
## milling it uses all power itself so a clutch is required to disconnect");
## a clutch thrown in beside the mill lifts the stones out of gear, and the
## grain waits while the power goes down the shaft (DriveTrain.clutched).
static func step(a: GameAuthority, id: int, e: Dictionary, hours: float) -> bool:
	if hours <= 0.0:
		return false
	Mortars.step_food(a, e, hours, a.clock.hours)   # what waits in the hopper keeps spoiling
	if loaded(e) <= 0 or blocked_stock(e) != "" or DriveTrain.clutched(a, id):
		return refresh_power(a, e)
	# The work done over the hours: the power read at up to max_samples
	# points across them, or the last reading for a short step.
	var old := float(e.get("w", 0.0))
	var joules := energy_j(a, e, hours)
	var shown := _shows_change(old, float(e.get("w", 0.0)))
	if joules <= 0.0:
		return shown
	e["work"] = float(e.get("work", 0.0)) + joules
	var load: Dictionary = e["load"]
	var need := work_needed(load["item"])
	var made := 0
	while float(e["work"]) >= need and loaded(e) > 0:
		e["work"] = float(e["work"]) - need
		var one := Inventory._piece(load, 1)
		load["count"] = int(load["count"]) - 1
		var out := Quality.make_stack(GameData.item(one["item"])["grinds_into"])
		if Spoilage.is_spoiling(one):
			out["spoil"] = Spoilage.frac(one)
		Mortars._put_done(e, out)
		made += 1
	if loaded(e) <= 0:
		e["load"] = {}
		e["work"] = 0.0
	return shown or made > 0


## The box the crosshair and reach use: the mill house and the wheel, or the
## post and the body (the sails sweep outside it, so they don't catch aim).
static func aabb_of(e: Dictionary) -> AABB:
	if str(e.get("kind", "")) == OvershotWheels.KIND:
		return OvershotWheels.aabb_of(e)
	var p: Vector3 = e["pos"]
	if str(e.get("kind", "")) == "wind":
		var hub := float((cfg().get("wind", {}) as Dictionary).get("hub_m", 4.2))
		return AABB(p - Vector3(1.1, 0, 1.1), Vector3(2.2, hub + 1.3, 2.2))
	var box := AABB(p - Vector3(0.7, 0, 0.7), Vector3(1.4, 1.6, 1.4))
	if e.has("hub"):
		var r := float((cfg().get("water", {}) as Dictionary).get("radius_m", 1.2))
		var h: Vector3 = e["hub"]
		box = box.merge(AABB(h - Vector3(r, r, r), Vector3(2.0 * r, 2.0 * r, 2.0 * r)))
	return box


# --- placing -------------------------------------------------------------

## Where a mill set down at `target` would stand, or why it can't
## (Systems.plan_item). Read only.
static func plan_at(a: GameAuthority, pid: int, item: String, target: Dictionary) -> Dictionary:
	if item == OvershotWheels.ITEM:
		return OvershotWheels.plan_item(a, pid, target)
	if target.get("kind", "") != "voxel" or target.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0):
		return Systems.no("Set the mill down on top of the ground." if item == WIND_ITEM else "Set the waterwheel mill on the bank, beside the water.")
	var mc: Vector3i = target["micro"]
	var top := float(mc.y + 1) * VoxelDefs.MICRO_SIZE
	var bx := mc.x >> 1
	var bz := mc.z >> 1
	var pos := Vector3(bx + 0.5, top, bz + 0.5)
	if not a._in_reach(pid, pos):
		return Systems.no("Too far away.")
	for my in range(mc.y + 1, mc.y + 4):
		for dx in 2:
			for dz in 2:
				if a.world.get_micro(bx * 2 + dx, my, bz * 2 + dz) != VoxelDefs.AIR:
					return Systems.no("No room for the mill house here.")
	if not PlacedThings.is_free(a, pos, 1.0):   # one list for every placed thing (Block, question 1651)
		return Systems.no("There's something there already.")
	if not a.entities.near(pos, float(cfg().get("apart_m", 4.0)), TYPE).is_empty():
		return Systems.no("Too close to another mill.")
	var e := {"type": TYPE, "pos": pos, "load": {}, "work": 0.0, "done": [], "w": 0.0, "w_h": -INF}
	var err := _place_water(a, pid, e, bx, bz, top) if item == WATER_ITEM else _place_wind(a, pid, e, pos)
	if err != "":
		return Systems.no(err)
	if str(e["kind"]) == "wind":
		return {"why": "", "e": e, "turn": snappedf(float(e["yaw"]), PI * 0.5)}   # it goes up square on its cross-trees and swings round once it stands
	var rel: Vector3 = (e["hub"] as Vector3) - pos
	return {"why": "", "e": e, "turn": float(e["yaw"]), "hub": Vector3(0, rel.y, Vector2(rel.x, rel.z).length())}


## Right-click a mill item on the ground: a waterwheel mill on a bank beside
## water, a windmill on open ground.
static func set_down(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null or not is_mill_item(st["item"]):
		return a._fail(pid, "")
	if str(st["item"]) == OvershotWheels.ITEM:
		return OvershotWheels.set_down(a, pid, addr, target)
	var p := plan_at(a, pid, str(st["item"]), target)
	if str(p["why"]) != "":
		return a._fail(pid, str(p["why"]))
	var e: Dictionary = p["e"]
	var pos: Vector3 = e["pos"]
	e["stack"] = Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	refresh_power(a, e, true)
	var id := a.entities.add(e, true)
	a.feedback.emit(pid, _set_line(e))
	return {"ok": true, "action": "set_mill", "id": id, "position": pos, "kind": e["kind"]}


static func _set_line(e: Dictionary) -> String:
	var turn := " It turns now." if usable_w(float(e["w"])) > 0.0 else (" The air is too still to turn it." if e["kind"] == "wind" else " The water is too slow to turn it yet.")
	if e["kind"] == "wind":
		return "You raise the post mill and turn its sails into the wind.%s Right-click grain into the hopper." % turn
	var how := "in the current" if e["wheel"] == "undershot" else "below the dam's fall"
	return "You set the mill house on the bank with its wheel %s.%s Right-click grain into the hopper." % [how, turn]


## A waterwheel: the wheel goes in the water beside the bank block (bx, bz),
## on the side the player faces most, in the first column out (up to
## reach_blocks) deep enough for it (a bank's edge is often a shallow half
## block). "" when it fits (e filled in), otherwise why not.
static func _place_water(a: GameAuthority, pid: int, e: Dictionary, bx: int, bz: int, top: float) -> String:
	var c: Dictionary = cfg().get("water", {})
	var look := a.players[pid]["pos"] as Vector3
	var to := Vector2(float(bx) + 0.5 - look.x, float(bz) + 0.5 - look.z)
	var best := Vector2i.ZERO
	var best_k := 0
	var best_dot := -INF
	var why := "Set the waterwheel mill on the bank, beside the water."
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		for k in range(1, int(c.get("reach_blocks", 2)) + 1):
			var s := WaterPower.sample(a.world, bx + d.x * k, bz + d.y * k, a.clock.hours)
			if not s["water"]:
				if a.world.water_surface(bx + d.x * k, bz + d.y * k) >= 0:
					why = "The water beside the bank is too shallow for the wheel."
					continue   # a shallow edge: look one further out
				break
			if float(s["depth_m"]) < float(c.get("min_depth_m", 0.5)):
				why = "The water beside the bank is too shallow for the wheel."
				continue
			var dot := Vector2(d).dot(to.normalized()) if to.length() > 0.01 else 0.0
			if dot > best_dot:
				best_dot = dot
				best = d
				best_k = k
			break
	if best == Vector2i.ZERO:
		return why
	var cx := bx + best.x * best_k
	var cz := bz + best.y * best_k
	var s2 := WaterPower.sample(a.world, cx, cz, a.clock.hours)
	var head := Dams.head_near(a.world, cx, cz)
	var wheel := ""
	if head.y >= float(c.get("min_head_m", 0.5)):
		wheel = "breastshot"
	elif s2["kind"] == "running":
		var cur: Vector2 = s2["dir"]
		if absf(cur.dot(Vector2(best))) > float(c.get("max_along", 0.75)):
			return "The current runs straight at the bank here. Set the wheel beside the current, so it flows past the paddles."
		wheel = "undershot"
	else:
		if a.world.water_surface(cx, cz) < 0:   # a channel the player dug (WaterRaces)
			return "The water in this channel stands still. Lead its far end somewhere lower and it runs."
		return "The water here is still. A wheel needs a current, or the fall below a dam."
	var surface := float(s2["surface_m"])
	if top < surface - 0.01:
		return "Set the mill house on the bank, above the water."
	if top > surface + float(c.get("max_bank_m", 2.5)):
		return "The bank is too high above the water for the wheel to reach it."
	var r := float(c.get("radius_m", 1.2))
	var hub_y := surface - float(c.get("dip_m", 0.5)) + r
	for y in range(int(s2["surface_y"]) + 1, floori(hub_y + r) + 1):
		if a.world.get_block(cx, y, cz) != VoxelDefs.AIR:
			return "No room for the wheel to turn over the water."
	var axis := Vector2(best)
	var cur2: Vector2 = s2["dir"]
	e["kind"] = "water"
	e["wheel"] = wheel
	e["col"] = [cx, cz]
	e["yaw"] = atan2(axis.x, axis.y)
	e["hub"] = Vector3(cx + 0.5, hub_y, cz + 0.5)
	# The bottom of the wheel moves with the current (and a breastshot's
	# water pushes its upstream side down, the same way round).
	e["spin"] = -1 if axis.y * cur2.x - axis.x * cur2.y < 0.0 else 1
	return ""


## A post windmill: room for the sails to sweep, turned into the wind.
static func _place_wind(a: GameAuthority, _pid: int, e: Dictionary, pos: Vector3) -> String:
	var c: Dictionary = cfg().get("wind", {})
	var r := float(c.get("sail_m", 3.0))
	var hub := float(c.get("hub_m", 4.2))
	var x := floori(pos.x)
	var z := floori(pos.z)
	for y in range(floori(pos.y + 1.0), floori(pos.y + hub + r) + 1):
		if a.world.get_block(x, y, z) != VoxelDefs.AIR:
			return "No room to raise the post mill here."
	if not a.entities.near(pos, r + 0.5, "tree").is_empty():
		return "Trees stand too close: the sails need %s clear all round." % Units.length(r + 0.5, 0)
	e["kind"] = "wind"
	e["yaw"] = 0.0
	_face_wind_now(a, e, pos)
	return ""


static func _face_wind_now(a: GameAuthority, e: Dictionary, pos: Vector3) -> void:
	var d: Vector2 = Wind.at(a.clock.hours, Weather.place(a.world, pos))["dir"]
	if d.length() > 0.01:
		e["yaw"] = atan2(-d.x, -d.y)


# --- using ---------------------------------------------------------------

## Right-click grain onto a mill: the held stack goes into the hopper, as
## much as it holds.
static func add(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	if not a._in_reach(pid, a._closest_on(pid, EntityManager.aabb_of(e))):
		return a._fail(pid, "Too far away.")
	var item: String = st["item"]
	if str(e.get("kind", "")) == OvershotWheels.KIND:
		return a._fail(pid, "The overshot wheel has no millstones: lay a shaft from its wheelhouse to the machines.")
	if not grinds(item):
		return a._fail(pid, "The millstones grind grain, acorns and dried cattail roots.")
	var load: Dictionary = e["load"]
	var why := blocked_stock(e)
	if why != "":
		return a._fail(pid, why)
	if not load.is_empty() and (load["item"] != item or not Inventory.same_kind(load, st)):
		return a._fail(pid, "Let the %s grind first, or take it out (E)." % ItemDefs.item_name(load["item"]).to_lower())
	var room := int(cfg().get("hopper", 128)) - loaded(e)
	if room <= 0:
		return a._fail(pid, "The hopper is full.")
	var piece := Inventory.remove(inv, addr, mini(room, int(st["count"])))
	a.inventory_changed.emit(pid)
	if load.is_empty():
		e["load"] = piece
		e["work"] = 0.0
	else:
		Inventory._merge(load, piece, int(piece["count"]))
	refresh_power(a, e, true)
	a.entities.changed(id)
	var rate := per_hour(item, float(e["w"]))
	var pace := "It isn't turning now." if rate <= 0.0 else "About %d an hour at this %s." % [roundi(rate), "wind" if e["kind"] == "wind" else "water"]
	a.feedback.emit(pid, "You pour %d %s into the hopper (%d in it). %s" % [int(piece["count"]), ItemDefs.item_name(item).to_lower(), loaded(e), pace])
	return {"ok": true, "action": "fill_mill", "id": id, "count": int(piece["count"])}


## E on a mill: the ground flour first, then what is left in the hopper,
## then the empty mill itself.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var done: Array = e["done"]
	if not done.is_empty():
		var st: Dictionary = done[done.size() - 1]
		var n := a.give_stack(pid, st)
		if n <= 0:
			return a._fail(pid, a._room_for(pid, st["item"]))
		st["count"] = int(st["count"]) - n
		if int(st["count"]) <= 0:
			done.remove_at(done.size() - 1)
		a.entities.changed(id)
		return {"ok": true, "action": "take_ground", "item": st["item"], "count": n}
	var load: Dictionary = e["load"]
	if not load.is_empty():
		var n2 := a.give_stack(pid, load)
		if n2 <= 0:
			return a._fail(pid, a._room_for(pid, load["item"]))
		load["count"] = int(load["count"]) - n2
		if int(load["count"]) <= 0:
			e["load"] = {}
			e["work"] = 0.0
		a.entities.changed(id)
		return {"ok": true, "action": "take_back", "count": n2}
	var ms: Dictionary = e["stack"]
	if a.give_stack(pid, ms.duplicate(true)) == 0:
		return a._fail(pid, a._room_for(pid, ms["item"]))
	a.entities.remove(id)
	return {"ok": true, "action": "take_mill", "item": ms["item"]}


## Player-facing lines: the name, how it turns, the hopper, the flour.
## `out_of_gear`: a clutch beside it has lifted the stones out of gear, so
## its power goes down the shaft (DriveTrain.clutched).
static func describe(e: Dictionary, out_of_gear := false) -> PackedStringArray:
	if str(e.get("kind", "")) == OvershotWheels.KIND:
		return OvershotWheels.describe(e)
	var out := PackedStringArray()
	var w := float(e.get("w", 0.0))
	if str(e.get("kind", "")) == "wind":
		out.append("Post windmill")
	else:
		out.append("Waterwheel mill (%s)" % ("breastshot, below a fall" if str(e.get("wheel", "")) == "breastshot" else "undershot"))
	if usable_w(w) <= 0.0:
		out.append("still: %s" % ("too little wind" if str(e.get("kind", "")) == "wind" else "the water is too slow"))
	elif out_of_gear:
		out.append("turning, %s down the shaft" % Units.power(w))
	else:
		out.append("turning, %s at the stones" % Units.power(usable_w(w)))
	if out_of_gear:
		out.append("millstones out of gear: the clutch sends the power to the shafts")
	var load: Dictionary = e.get("load", {})
	if load.is_empty():
		out.append("hopper empty: right-click grain into it")
	elif blocked_stock(e) != "":
		out.append(blocked_stock(e))
	else:
		var rate := 0.0 if out_of_gear else per_hour(load["item"], w)
		out.append("%s in the hopper%s" % [Inventory.label(load).to_lower(), ", about %d an hour" % roundi(rate) if rate > 0.0 else ""])
	for d in e.get("done", []):
		out.append("ground: %s" % Inventory.label(d).to_lower())
	return out


## What the shared dispatchers call for a mill (Systems, question 1603).
static func system_hooks() -> Dictionary:
	return {
		"types": {TYPE: {
			"aabb": aabb_of,
			"interact": interact,
			"take_up": true,
			"takes": true,
			"step": step,
			"use_on": _use_on,
			"hint": MillHints.fill,
			"mesh": MillViews.mesh_for,
			"restyle": MillViews.restyle,
			"redraw": true,
		}},
		"place_item": [is_mill_item, set_down],
		"plan_item": plan_at,
		"rmb_hint": MillHints.rmb,
		"views": [MillViews],
	}


## Something right-clicked onto a mill: grain into its hopper.
static func _use_on(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String, _st: Dictionary, _target: Dictionary) -> Dictionary:
	return add(a, pid, id, e, addr)
