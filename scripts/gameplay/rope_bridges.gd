class_name RopeBridges
extends RefCounted
## Rope bridges (Block, question 1560, 2026-12-21: rope gets haulers,
## pulleys, bridges and ladders; how it is anchored and built, question
## 1742/1743: Block, 2026-12-21, a post or tree at each end, built in place;
## two side by side at each end with the deck between them, after Block's
## preview markup showed a single post standing in the way).
##
## Each end takes two anchors side by side (wooden posts or pole uprights in
## neighbouring blocks, or trees), with the deck running between them.
## Right-click a rope onto one of them: the rope is tied there. Right-click
## it onto one at the other end, across a gap: the bridge is strung between
## the two pairs (`partners` finds the anchor beside each), a deck of slats on two
## ropes with two hand ropes above, sagging a little in the middle. It takes
## about a rope and two slats (planks or poles) a metre of deck, all from
## what you carry. You walk across it: its slats and hand ropes are solid
## (the mover's colliders, Systems "colliders"). E at either end takes it
## down, giving back the rope and slats.
##
## The bridge is an entity {"type": "rope_bridge", "pos": the middle of the
## deck, "a" and "b": the deck's two ends (the walking surface), "pa" and
## "pb": the feet of the two anchors at each end, "sag": metres the middle hangs below the line
## between the ends, "slat": the slat item, "parts": the rope and slat
## stacks it was built from, "by": who built it}. Straight along x or z,
## so its boxes are tight. The first tie waits in the player dict
## ("bridge_from": {pos, kind}). Settings: data/survival.json "rope_works"
## "bridge".

const TYPE := "rope_bridge"
const ROPE := "rope"
const META := "rope_bridge_boxes"


static func cfg() -> Dictionary:
	return (GameData.survival_cfg("rope_works").get("bridge", {}) as Dictionary)


## How far short of each end the hand ropes' solid walls stop.
static func open_ends_m() -> float:
	return float(cfg().get("open_ends_m", 0.5))


## How far to the side a tree can stand and still pair with an anchor.
static func pair_max_m() -> float:
	return float(cfg().get("pair_max_m", 2.5))


# ---------------------------------------------------------------------------
# Geometry
# ---------------------------------------------------------------------------

## The way the deck runs from end a to end b (a unit along x or z).
static func dir_of(e: Dictionary) -> Vector3:
	var d := (e["b"] as Vector3) - (e["a"] as Vector3)
	d.y = 0.0
	return d.normalized() if d.length() > 0.001 else Vector3(0, 0, 1)


static func length_of(e: Dictionary) -> float:
	var d := (e["b"] as Vector3) - (e["a"] as Vector3)
	return Vector2(d.x, d.z).length()


## The walking surface's height a share `t` (0 at a, 1 at b) along the deck.
static func deck_y(e: Dictionary, t: float) -> float:
	var a: Vector3 = e["a"]
	var b: Vector3 = e["b"]
	return lerpf(a.y, b.y, t) - float(e.get("sag", 0.0)) * 4.0 * t * (1.0 - t)


static func width() -> float:
	return float(cfg().get("width_m", 0.8))


## The reach and aiming box: the deck and its hand ropes.
static func aabb(e: Dictionary) -> AABB:
	var a: Vector3 = e["a"]
	var b: Vector3 = e["b"]
	var d := dir_of(e)
	var side := Vector3(absf(d.z), 0.0, absf(d.x)) * (width() * 0.5 + 0.06)
	var lo := Vector3(minf(a.x, b.x), minf(a.y, b.y) - float(e.get("sag", 0.0)) - 0.1, minf(a.z, b.z)) - side
	var hi := Vector3(maxf(a.x, b.x), maxf(a.y, b.y) + float(cfg().get("rail_m", 1.0)) + 0.05, maxf(a.z, b.z)) + side
	return AABB(lo, hi - lo)


## The solid boxes of the bridge: a slat every slat_step_m (end to end, no
## gaps underfoot) and the hand ropes along both sides, open for the first
## and last open_ends_m(), where they run out to the anchors.
## Kept per bridge and its shape, not on the entity (so they are never saved
## or sent).
static func boxes(e: Dictionary) -> Array:
	if not Engine.has_meta(META):
		Engine.set_meta(META, {})
	var cache: Dictionary = Engine.get_meta(META)
	var key := "%s|%s|%s" % [e["a"], e["b"], e.get("sag", 0.0)]
	var id := int(e.get("id", -1))
	var hit: Array = cache.get(id, [])
	if not hit.is_empty() and hit[0] == key:
		return hit[1]
	var out := []
	var a: Vector3 = e["a"]
	var d := dir_of(e)
	var across := Vector3(absf(d.z), 0.0, absf(d.x))
	var span := length_of(e)
	var step := float(cfg().get("slat_step_m", 0.25))
	var n := maxi(1, ceili(span / step))
	var half := width() * 0.5
	var rail := float(cfg().get("rail_m", 1.0))
	for i in n:
		var t0 := float(i) / float(n)
		var t1 := float(i + 1) / float(n)
		var top := deck_y(e, (t0 + t1) * 0.5)
		var p0 := a + d * span * t0
		var p1 := a + d * span * t1
		var lo := Vector3(minf(p0.x, p1.x), top - 0.08, minf(p0.z, p1.z)) - across * half
		var hi := Vector3(maxf(p0.x, p1.x), top, maxf(p0.z, p1.z)) + across * half
		out.append(AABB(lo, hi - lo))
		# The hand ropes: a thin wall each side from knee to hand height.
		if minf(t0, 1.0 - t1) * span < open_ends_m() - 0.001:   # out to the anchors, beside the way on
			continue
		for s in [-1.0, 1.0]:
			var c: Vector3 = across * (half + 0.02) * s
			var rlo := Vector3(minf(p0.x, p1.x), top + rail * 0.5, minf(p0.z, p1.z)) + c - across * 0.02
			var rhi := Vector3(maxf(p0.x, p1.x), top + rail, maxf(p0.z, p1.z)) + c + across * 0.02
			out.append(AABB(rlo, rhi - rlo))
	cache[id] = [key, out]
	return out


## Solid boxes of bridges near `pos`, for the mover (Systems "colliders").
static func colliders(entities: EntityManager, pos: Vector3, out: Array) -> void:
	var reach := float(cfg().get("max_span_m", 12.0)) * 0.5 + 3.0
	for e in entities.near(pos, reach, TYPE):
		if not aabb(e).grow(2.5).has_point(pos):
			continue
		for box: AABB in boxes(e):
			if box.grow(2.5).has_point(pos):
				out.append(box)


# ---------------------------------------------------------------------------
# Anchors and building
# ---------------------------------------------------------------------------

## The anchor at `target`: a post or pole upright (its foot), or a tree (the
## foot of its trunk). {} when there is none. {pos, kind, w}: w is how far
## the anchor reaches out from its middle (a post's half width, a trunk's
## radius).
static func anchor_at(a: GameAuthority, target: Dictionary) -> Dictionary:
	match target.get("kind", ""):
		"voxel":
			return _post_at(a.world, GameAuthority.block_of(target["micro"]))
		"entity":
			return _tree_anchor(a.entities.get_entity(int(target["id"])))
	return {}


static func _post_at(world: VoxelWorld, b: Vector3i) -> Dictionary:
	if not BlockRegistry.type_name(world.get_block(b.x, b.y, b.z)) in ["post", "pole_post"]:
		return {}
	# A post on a post: the lowest one stands on the ground.
	while BlockRegistry.type_name(world.get_block(b.x, b.y - 1, b.z)) in ["post", "pole_post"]:
		b.y -= 1
	return {"pos": Vector3(b.x + 0.5, b.y, b.z + 0.5), "kind": "post", "w": 0.15}


static func _tree_anchor(e: Dictionary) -> Dictionary:
	if str(e.get("type", "")) != "tree":
		return {}
	var box := EntityManager.aabb_of(e)
	return {"pos": e["pos"], "kind": "tree", "w": maxf(box.size.x, box.size.z) * 0.5}


## True when a rope right-clicked at `target` ties a bridge (a post or tree).
static func wants(a: GameAuthority, item: String, target: Dictionary) -> bool:
	return item == ROPE and not anchor_at(a, target).is_empty()


## The anchors that could stand beside `f` across the line `d`, the deck
## running between them: a post in the next block either side, or a tree
## off to one side (up to pair_max_m()) and in line with it.
static func partners(a: GameAuthority, f: Dictionary, d: Vector3) -> Array:
	var out := []
	var across := Vector3(absf(d.z), 0.0, absf(d.x))
	var p: Vector3 = f["pos"]
	for s in [-1.0, 1.0]:
		var q: Vector3 = p + across * s
		for dy in [0, -1, 1]:
			var pf := _post_at(a.world, Vector3i(floori(q.x), floori(p.y + 0.01) + dy, floori(q.z)))
			if not pf.is_empty():
				out.append(pf)
				break
	for e in a.entities.near(p, pair_max_m() + 0.5, "tree"):
		var o: Vector3 = (e["pos"] as Vector3) - p
		var side := absf(o.dot(across))
		if absf(o.dot(d)) <= 0.6 and side >= 0.6 and side <= pair_max_m():
			out.append(_tree_anchor(e))
	return out


## How a bridge from the anchor `fa` to the anchor `fb` would hang. Each end
## takes two anchors side by side across the line (the one clicked and one
## beside it, `partners`), with the deck between them, so no post stands in
## the way. {ok, a, b, sag, span, ropes, slats, pa, pb} or {ok: false, why}.
static func plan(a: GameAuthority, fa: Dictionary, fb: Dictionary) -> Dictionary:
	var pa: Vector3 = fa["pos"]
	var pb: Vector3 = fb["pos"]
	var dx := pb.x - pa.x
	var dz := pb.z - pa.z
	if minf(absf(dx), absf(dz)) > pair_max_m() + 0.6:
		return {"ok": false, "why": "Set the two ends across from each other, along a row of blocks."}
	var d := Vector3(signf(dx), 0, 0) if absf(dx) > absf(dz) else Vector3(0, 0, signf(dz))
	var across := Vector3(absf(d.z), 0.0, absf(d.x))
	var best := {}
	var best_off := 0.6
	for qa: Dictionary in partners(a, fa, d):
		for qb: Dictionary in partners(a, fb, d):
			var ma: Vector3 = (pa + (qa["pos"] as Vector3)) * 0.5
			var mb: Vector3 = (pb + (qb["pos"] as Vector3)) * 0.5
			var off := absf((mb - ma).dot(across))
			if off > best_off:
				continue
			# Room to walk between each pair.
			var clear_a := absf(((qa["pos"] as Vector3) - pa).dot(across)) - float(fa["w"]) - float(qa["w"])
			var clear_b := absf(((qb["pos"] as Vector3) - pb).dot(across)) - float(fb["w"]) - float(qb["w"])
			if minf(clear_a, clear_b) < 0.7:
				continue
			best_off = off
			best = {"ma": ma, "mb": mb, "pa": [pa, qa["pos"]], "pb": [pb, qb["pos"]]}
	if best.is_empty():
		return {"ok": false, "why": "Each end takes two posts or trees side by side, the deck running between them: set a second post beside each."}
	var ma: Vector3 = best["ma"]
	var mb: Vector3 = best["mb"]
	# Square the ends up on the line between the two pairs' middles.
	var line := (ma + mb) * 0.5
	if absf(d.x) > 0.0:
		ma.z = line.z
		mb.z = line.z
	else:
		ma.x = line.x
		mb.x = line.x
	var p := deck_plan(a.world, ma, mb)
	if p["ok"]:
		p["pa"] = best["pa"]
		p["pb"] = best["pb"]
	return p


## How a deck from `ea` to `eb` (its ends, on a line along x or z) would
## hang: span limits, rise, sag, nothing in the way, the rope and slats it
## takes. {ok, a, b, sag, span, ropes, slats} or {ok: false, why}.
static func deck_plan(world: VoxelWorld, ea: Vector3, eb: Vector3) -> Dictionary:
	var c := cfg()
	var span := Vector2(eb.x - ea.x, eb.z - ea.z).length()
	if span < float(c.get("min_span_m", 2.0)):
		return {"ok": false, "why": "The two ends are too close for a bridge."}
	if span > float(c.get("max_span_m", 12.0)):
		return {"ok": false, "why": "Too far for one bridge: at most %s between the ends." % Units.length(float(c.get("max_span_m", 12.0)), 0)}
	if absf(eb.y - ea.y) > span * float(c.get("max_rise", 0.25)):
		return {"ok": false, "why": "One end is too far above the other for a bridge."}
	var sag := span * float(c.get("sag_per_m", 0.05))
	var probe := {"a": ea, "b": eb, "sag": sag}
	# Nothing solid where the deck and the people on it go.
	var d := dir_of(probe)
	var across := Vector3(absf(d.z), 0.0, absf(d.x))
	var n := ceili(span / 0.25)
	for i in range(1, n):
		var t := float(i) / float(n)
		var p := ea.lerp(eb, t)
		p.y = deck_y(probe, t)
		for s in [-0.3, 0.0, 0.3]:
			for h in [0.2, 0.9, 1.6]:   # above the deck: where it runs over the ground it sags a little into it
				var q: Vector3 = p + across * s + Vector3(0, h, 0)
				if world.is_solid_micro(floori(q.x * 2.0), floori(q.y * 2.0), floori(q.z * 2.0)):
					return {"ok": false, "why": "Something is in the way of the bridge."}
	var per_rope := float(c.get("ropes_per_m", 1.0))
	var per_slat := float(c.get("slats_per_m", 2.0))
	return {"ok": true, "a": ea, "b": eb, "sag": sag, "span": span, "ropes": maxi(2, ceili(span * per_rope)), "slats": ceili(span * per_slat)}


## Which slat item a player builds with: the first in "slats" they carry
## enough of, or "".
static func slat_for(inv: Dictionary, n: int) -> String:
	for it in cfg().get("slats", ["plank", "pole"]):
		if Inventory.count_item(inv, str(it)) >= n:
			return str(it)
	return ""


## Right-click a rope onto a post or tree: tie the first end, or string the
## bridge across to here.
static func tie(a: GameAuthority, pid: int, _addr: String, target: Dictionary) -> Dictionary:
	var here := anchor_at(a, target)
	if here.is_empty():
		return a._fail(pid, "Tie a bridge rope to a post or a tree.")
	if not a._in_reach(pid, (here["pos"] as Vector3) + Vector3(0, 0.6, 0)):
		return a._fail(pid, "Too far away.")
	var from: Dictionary = a.players[pid].get("bridge_from", {})
	if from.is_empty() or (from["pos"] as Vector3).distance_to(here["pos"]) > 40.0:
		a.players[pid]["bridge_from"] = here
		a.feedback.emit(pid, "You tie a rope round the %s. Right-click a rope onto a post or tree across the gap to string the bridge." % here["kind"])
		return {"ok": true, "action": "tie_bridge_end", "position": here["pos"]}
	if (from["pos"] as Vector3).distance_to(here["pos"]) < 0.3:
		a.players[pid].erase("bridge_from")
		a.feedback.emit(pid, "You untie the rope.")
		return {"ok": true, "action": "untie_bridge_end", "position": here["pos"]}
	var p := plan(a, from, here)
	if not p["ok"]:
		return a._fail(pid, str(p["why"]))
	var inv := a.inventory(pid)
	var slat := slat_for(inv, int(p["slats"]))
	if Inventory.count_item(inv, ROPE) < int(p["ropes"]) or slat == "":
		return a._fail(pid, "A bridge of %s takes %d ropes and %d planks or poles: you carry %d ropes, %d planks and %d poles." % [
			Units.length(float(p["span"]), 1), int(p["ropes"]), int(p["slats"]), Inventory.count_item(inv, ROPE),
			Inventory.count_item(inv, "plank"), Inventory.count_item(inv, "pole")])
	var parts: Array = Inventory.take_item(inv, ROPE, int(p["ropes"])) + Inventory.take_item(inv, slat, int(p["slats"]))
	a.inventory_changed.emit(pid)
	a.players[pid].erase("bridge_from")
	var ea: Vector3 = p["a"]
	var eb: Vector3 = p["b"]
	var id := a.entities.add({"type": TYPE, "pos": (ea + eb) * 0.5, "a": ea, "b": eb, "pa": p["pa"], "pb": p["pb"],
		"sag": float(p["sag"]), "slat": slat, "parts": parts, "by": pid}, true)
	a.feedback.emit(pid, "You stretch the ropes across, haul them taut and lash %d %s on as a deck: a bridge of %s." % [
		int(p["slats"]), ItemDefs.item_name(slat).to_lower() + "s", Units.length(float(p["span"]), 1)])
	return {"ok": true, "action": "build_bridge", "id": id, "position": (ea + eb) * 0.5}


## E at either end: take the bridge down, getting back its rope and slats.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if not (a._in_reach(pid, e["a"]) or a._in_reach(pid, e["b"])):
		return a._fail(pid, "Untie the bridge at one of its ends.")
	var box := aabb(e)
	for q in a.players:
		if int(q) != pid and a.players[q].has("pos") and box.grow(0.2).has_point(a.players[q]["pos"]):
			return a._fail(pid, "Someone is on the bridge.")
	var feet: Vector3 = a.players[pid]["pos"]
	var at: Vector3 = e["a"] if feet.distance_to(e["a"]) < feet.distance_to(e["b"]) else e["b"]
	for st in e.get("parts", []):
		var got := a.give_stack(pid, st)
		if got < int(st["count"]):
			var rest: Dictionary = (st as Dictionary).duplicate(true)
			rest["count"] = int(st["count"]) - got
			a._spawn_item(rest, at + Vector3(0, 0.1, 0))
	a.entities.remove(id)
	if Engine.has_meta(META):
		(Engine.get_meta(META) as Dictionary).erase(id)
	a.inventory_changed.emit(pid)
	Ownership.tell_owner(a, e, pid, "took down your rope bridge.")
	a.feedback.emit(pid, "You untie the bridge and take it down, rope and slats.")
	return {"ok": true, "action": "take_bridge", "id": id}


## A line for the target box.
static func describe(e: Dictionary) -> String:
	return "A deck of %s on two ropes, with hand ropes: %s across." % [
		ItemDefs.item_name(str(e.get("slat", "plank"))).to_lower() + "s", Units.length(length_of(e), 1)]


## Startup check of data/survival.json "rope_works" "bridge" (GameData).
static func validate(db: Dictionary, errors: Array[String]) -> void:
	var c: Dictionary = (db["survival"] as Dictionary).get("rope_works", {}).get("bridge", {})
	for k in ["min_span_m", "max_span_m", "max_rise", "sag_per_m", "ropes_per_m", "slats_per_m", "width_m", "rail_m", "slat_step_m", "open_ends_m", "pair_max_m"]:
		if not c.has(k):
			errors.append("survival rope_works bridge: missing '%s'" % k)
		elif float(c[k]) <= 0.0:
			errors.append("survival rope_works bridge: '%s' must be above 0" % k)
	for it in c.get("slats", []):
		if not (db["items"] as Dictionary).has(str(it)):
			errors.append("survival rope_works bridge: unknown slat item '%s'" % it)


static func system_hooks() -> Dictionary:
	return {
		"types": {TYPE: {
			"spot": false,   # hangs from an edge, posts or a beam: takes no spot on the ground (PlacedThings, question 1651)
			"aabb": aabb,
			"interact": interact,
			"take_up": true,
			"hint": BridgeHints.fill,
			"mesh": BridgeVoxels.mesh_hook,
		}},
		"place_on": [wants, tie],
		"colliders": colliders,
		"rmb_hint": BridgeHints.rmb,
	}
