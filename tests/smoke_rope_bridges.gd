extends RefCounted
## Smoke checks for rope bridges (RopeBridges; Block, question 1560,
## 2026-12-21): tying a rope to a post on each side of a gap strings a
## bridge across, its deck and hand ropes are solid to walk on, the
## refusals (out of line, too far, too few ropes or slats), untying a
## first end, the hint, the model, and taking it down for the parts.


static func run(t, site: Vector3i) -> void:
	print("-- Rope bridges: tie, cross, take down")
	var a: GameAuthority = t.authority
	a.survival_frozen = true
	t._clear_inv()
	a.players[1].erase("bridge_from")
	t.check(Systems.owns(RopeBridges.TYPE) and Systems.of(RopeBridges.TYPE).has("mesh"), "the rope bridge is a registered placed system with a model")
	var ground_y := float(site.y + 1)
	# A gap 4 blocks long (z+1..z+4) and 3 deep, four blocks across (x-1..x+2).
	var was := {}
	for bx in range(site.x - 1, site.x + 3):
		for bz in range(site.z + 1, site.z + 5):
			for by in range(site.y - 2, site.y + 1):
				was[Vector3i(bx, by, bz)] = a.world.get_block(bx, by, bz)
				a.world.set_block(bx, by, bz, VoxelDefs.AIR)
	# A post on each side in line along z, then a second beside each.
	var post := BlockRegistry.state_of("post")
	var pa := Vector3i(site.x, site.y + 1, site.z)
	var pb := Vector3i(site.x, site.y + 1, site.z + 5)
	var pa2 := pa + Vector3i(1, 0, 0)
	var pb2 := pb + Vector3i(1, 0, 0)
	for p in [pa, pb, pa2, pb2]:
		was[p] = a.world.get_block(p.x, p.y, p.z)
	for p in [pa, pb]:
		a.world.set_block(p.x, p.y, p.z, post)
	var ta := _post_target(pa)
	var tb := _post_target(pb)
	var id := _build(t, a, ta, tb, pa, pb, pa2, pb2, post, ground_y)
	if id > 0:
		var e := a.entities.get_entity(id)
		_cross(t, a, e, site, ground_y)
		_hint_and_model(t, a, e, ta)
		_take_down(t, a, id, site, ground_y)
	for p in was:
		a.world.set_block(p.x, p.y, p.z, int(was[p]))
	a.players[1].erase("bridge_from")
	t._clear_inv()


static func _post_target(b: Vector3i) -> Dictionary:
	return {"kind": "voxel", "micro": Vector3i(b.x * 2, b.y * 2 + 1, b.z * 2), "normal": Vector3i(0, 0, -1),
		"position": Vector3(b.x + 0.5, b.y + 0.8, b.z + 0.4)}


static func _tie(t, a: GameAuthority, tgt: Dictionary, stand: Vector3) -> Dictionary:
	t._stand(stand)
	t._select(RopeBridges.ROPE)
	return a.request_place(1, "", tgt)


static func _build(t, a: GameAuthority, ta: Dictionary, tb: Dictionary, pa: Vector3i, pb: Vector3i, pa2: Vector3i, pb2: Vector3i, post: int, ground_y: float) -> int:
	var near_a := Vector3(pa.x + 0.5, ground_y, pa.z - 0.8)
	var near_b := Vector3(pb.x + 0.5, ground_y, pb.z + 1.3)
	t._clear_inv()
	a.give(1, RopeBridges.ROPE, 1)
	t.check(RightClick.sends(a, 1, RopeBridges.ROPE, ta), "a rope right-clicked onto a post is sent to the authority")
	t.check(not RopeBridges.wants(a, "plank", ta) and not RopeBridges.wants(a, RopeBridges.ROPE, {"kind": "voxel", "micro": Vector3i(pa.x * 2, (pa.y - 1) * 2 + 1, (pa.z - 1) * 2)}),
		"only a rope onto a post or tree ties a bridge (not a plank, not the ground)")
	var r := _tie(t, a, ta, near_a)
	t.check(r.get("action", "") == "tie_bridge_end" and a.players[1].has("bridge_from"), "the first rope is tied round the post (%s)" % r.get("reason", r.get("action", "")))
	r = _tie(t, a, ta, near_a)
	t.check(r.get("action", "") == "untie_bridge_end" and not a.players[1].has("bridge_from"), "right-clicking the same post again unties it")
	_tie(t, a, ta, near_a)
	# One post at each end would stand in the way of the deck (Block's preview markup).
	r = _tie(t, a, tb, near_b)
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("side by side"), "one post at each end is refused: each end takes two side by side (%s)" % r.get("reason", ""))
	for p in [pa2, pb2]:
		a.world.set_block(p.x, p.y, p.z, post)
	r = _tie(t, a, tb, near_b)
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("ropes"), "with too few ropes it says what the bridge takes (%s)" % r.get("reason", ""))
	t.check(a.count_item(1, RopeBridges.ROPE) == 1, "a refused bridge takes nothing")
	# Span limits.
	var o := Vector3(pa.x + 1.0, pa.y, pa.z + 0.5)
	var far := RopeBridges.deck_plan(a.world, o, o + Vector3(0, 0, 15.0))
	t.check(not far["ok"] and str(far["why"]).contains("Too far"), "ends 15 m apart are too far for one bridge")
	var close := RopeBridges.deck_plan(a.world, o, o + Vector3(0, 0, 1.5))
	t.check(not close["ok"] and str(close["why"]).contains("too close"), "ends 1.5 m apart are too close")
	# With enough: 5 ropes and 10 planks for 5 m of deck between the pairs.
	var p := RopeBridges.plan(a, RopeBridges.anchor_at(a, ta), RopeBridges.anchor_at(a, tb))
	t.check(p["ok"] and absf(float(p["span"]) - 5.0) < 0.01 and int(p["ropes"]) == 5 and int(p["slats"]) == 10,
		"between pairs of posts 5 m apart the deck is 5 m: 5 ropes, 10 slats (%s)" % [p])
	t._clear_inv()
	a.give(1, RopeBridges.ROPE, 6)
	a.give(1, "plank", 11)
	t.check(a.players[1].has("bridge_from"), "a refused far end leaves the first end tied")
	r = _tie(t, a, tb, near_b)
	t.check(r.get("action", "") == "build_bridge", "tying the far end strings the bridge across (%s)" % r.get("reason", r.get("action", "")))
	if r.get("action", "") != "build_bridge":
		return -1
	var e := a.entities.get_entity(int(r["id"]))
	t.check(a.count_item(1, RopeBridges.ROPE) == 1 and a.count_item(1, "plank") == 1 and str(e.get("slat", "")) == "plank" and int(e.get("by", 0)) == 1,
		"it takes 5 ropes and 10 planks from what you carry and records who built it")
	var ea: Vector3 = e["a"]
	var eb: Vector3 = e["b"]
	t.check(absf(ea.y - ground_y) < 0.01 and absf(eb.y - ground_y) < 0.01 and absf(ea.z - (pa.z + 0.5)) < 0.01 and absf(eb.z - (pb.z + 0.5)) < 0.01
		and absf(ea.x - (pa.x + 1.0)) < 0.01 and absf(eb.x - (pa.x + 1.0)) < 0.01,
		"its deck runs between each pair of posts, level with the ground (%s to %s)" % [ea, eb])
	t.check((e["pa"] as Array).size() == 2 and (e["pb"] as Array).size() == 2, "it is tied to both posts at each end")
	t.check(RopeBridges.deck_y(e, 0.5) < ground_y - 0.15 and RopeBridges.deck_y(e, 0.5) > ground_y - 0.3, "it sags a little in the middle")
	return int(r["id"])


## A frame loop like the player's on land. Returns {pos, on_floor, low}:
## low is the lowest the feet went.
static func _walk(m: VoxelMover, pos: Vector3, frames: int, wish: Vector3) -> Dictionary:
	var on_floor := true
	var vel := Vector3.ZERO
	var low := pos.y
	var dt := 1.0 / 60.0
	for i in frames:
		vel.x = wish.x * 2.0
		vel.z = wish.z * 2.0
		vel.y -= Player.GRAVITY * dt
		var mr := m.move(pos, vel * dt, on_floor)
		pos = mr["pos"]
		on_floor = mr["on_floor"]
		if on_floor and vel.y < 0.0:
			vel.y = 0.0
		low = minf(low, pos.y)
	return {"pos": pos, "on_floor": on_floor, "low": low}


static func _cross(t, a: GameAuthority, e: Dictionary, site: Vector3i, ground_y: float) -> void:
	var m := VoxelMover.new(a.world, a.entities)
	var mid: Vector3 = (e["a"] as Vector3).lerp(e["b"], 0.5)
	t.check(not a.entities.colliders_near(mid).is_empty(), "the bridge's deck is solid for the mover")
	# Straight on between the posts, and across: you never drop below the sag.
	var over := _walk(m, Vector3(site.x + 1.0, ground_y, site.z - 0.6), 60 * 4, Vector3(0, 0, 1))
	var q: Vector3 = over["pos"]
	t.check(q.z > site.z + 6.0 and absf(q.y - ground_y) < 0.1 and float(over["low"]) > ground_y - 0.35 and absf(q.x - (site.x + 1.0)) < 0.1,
		"you walk between the posts and across on the slats to the far side (%s, lowest %.2f)" % [q, float(over["low"]) - ground_y])
	# The hand ropes hold you in the middle.
	var mid_feet := Vector3(site.x + 1.0, RopeBridges.deck_y(e, 0.5) + 0.01, mid.z)
	var side := _walk(m, mid_feet, 60, Vector3(1, 0, 0))
	var s: Vector3 = side["pos"]
	t.check(s.x < site.x + 1.0 + 0.2 and s.y > mid_feet.y - 0.1, "walking sideways in the middle, the hand ropes stop you falling off (%s)" % s)


static func _hint_and_model(t, a: GameAuthority, e: Dictionary, ta: Dictionary) -> void:
	var c := HintCtx.new()
	c.bind(a, a.entities, a.world, a.clock, 1)
	c.look(ta, a.players[1]["pos"], false)
	var st := Quality.make_stack(RopeBridges.ROPE)
	var line = BridgeHints.rmb(c, ta, st, RopeBridges.ROPE, "rope")
	t.check(line is Array and str(line[1]).contains("Tie a bridge rope") and bool(line[2]), "a rope aimed at a post says it ties a bridge rope (%s)" % [line])
	var mesh := BridgeVoxels.mesh(e)
	t.check(mesh != null and mesh.get_surface_count() > 0 and BridgeVoxels.mesh(e) == mesh, "the bridge has a voxel model, kept for its shape")
	var box := RopeBridges.aabb(e)
	t.check(box.has_point((e["a"] as Vector3).lerp(e["b"], 0.5) + Vector3(0, 0.5, 0)) and box.size.x < 1.2, "its aiming box covers the deck and hand ropes")
	t.check(RopeBridges.describe(e).contains("planks"), "the target box says what its deck is")


static func _take_down(t, a: GameAuthority, id: int, site: Vector3i, ground_y: float) -> void:
	t._clear_inv()
	t._stand(Vector3(site.x + 1.0, ground_y, site.z - 6.0))
	var r: Dictionary = a.request_interact(1, {"kind": "entity", "id": id})
	t.check(not r.get("ok", true) and not a.entities.get_entity(id).is_empty(), "out of reach of both ends, E does nothing (%s)" % r.get("reason", ""))
	t._stand(Vector3(site.x + 1.0, ground_y, site.z + 6.3))
	var recovery = load("res://tests/smoke_no_free_items.gd")
	var prior: Dictionary = recovery.snapshot(a)
	r = a.request_interact(1, {"kind": "entity", "id": id})
	recovery.returned(t, a, prior, {RopeBridges.ROPE: 5, "plank": 10}, "rope_bridges")
	t.check(r.get("action", "") == "take_bridge" and a.entities.get_entity(id).is_empty() and a.count_item(1, RopeBridges.ROPE) == 5 and a.count_item(1, "plank") == 10,
		"E at an end takes the bridge down, giving back its 5 ropes and 10 planks (%s)" % [r])
	var deck := Vector3(site.x + 1.0, ground_y - 0.1, site.z + 3.0)
	var left := false
	for box: AABB in a.entities.colliders_near(deck):
		left = left or box.has_point(deck)
	t.check(not left, "nothing solid is left over the gap")
