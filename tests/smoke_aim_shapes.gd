extends RefCounted
## Aim shapes (asked for by Kyle, 2026-12-28: "everything needs better hit
## boxes"): trees, animals, plants and things set down are aimed at, hit and
## outlined by the shape that is drawn, turned with it (AimShapes). Own file
## so parallel branches don't collide in smoke_test.gd.

const AT := Vector3(4100.5, 300.0, 4100.5)   # far from the test site: nothing else stands here
const Writer := preload("res://tools/aim/write_aim_boxes.gd")


static func run(t) -> void:
	print("-- Aim shapes: hit boxes follow what is drawn")
	var ents := EntityManager.new()
	t.get_root().add_child(ents)
	var views := Writer.make_views(t.get_root())
	_trunks(t, ents)
	_animals(t, ents)
	_blows(t)
	_table(t, views)
	_placed(t, ents, views)
	_plants(t, ents)
	_cost(t, ents)
	views.entities.queue_free()
	views.queue_free()
	ents.queue_free()


## A ray across the trunk of each species meets it at its drawn thickness, low
## and high, and passes beside it where the old box still caught it.
static func _trunks(t, ents: EntityManager) -> void:
	var bad: Array[String] = []
	for sp: String in TreeLogic.SPECIES:
		var id := ents.add(TreeLogic.make_tree(sp, AT, 15.0, 0.35, 1.0, 4.0))
		var e := ents.get_entity(id)
		var tr := AimShapes.trunk(e)
		var xf: Transform3D = tr["xf"]
		var sc := xf.basis.get_scale().y
		var last := INF
		for ring: Array in tr["rings"]:
			var r := float(ring[4]) * sc
			if r > last + 0.001 or r < 0.02:
				bad.append("%s widens upward or vanishes" % sp)
			last = r
		for y in [0.4, 1.5, 3.0]:
			var ring: Array = []
			for g: Array in tr["rings"]:
				if ring.is_empty() and float(g[1]) * sc > y:
					ring = g
			var c := xf * Vector3(ring[2], (float(ring[0]) + float(ring[1])) * 0.5, ring[3])
			var r := float(ring[4]) * sc
			if r > 0.35 * (2.4 if y < 1.0 else 1.9):   # the voxel oak's roots flare wide at its foot, as drawn
				bad.append("%s is %.2f m thick at %.1f m" % [sp, r, y])
			var hit := ents.raycast(c + Vector3(0, 0, 3), Vector3(0, 0, -1), 4.0)
			if hit.is_empty() or absf(float(hit["distance"]) - (3.0 - r)) > 0.08:
				bad.append("%s missed at %.1f m" % [sp, y])
			if not ents.raycast(c + Vector3(r + 0.08, 0, 3), Vector3(0, 0, -1), 4.0).is_empty():
				bad.append("%s hit beside it at %.1f m" % [sp, y])
		for p in AimShapes.outline(e, 0.02):
			if p.y > AT.y + AimShapes.OUTLINE_TOP_M + 1.0:
				bad.append("%s's outline runs to the sky" % sp)
				break
		ents.remove(id)
	t.check(bad.is_empty(), "every kind of tree is aimed at by its own trunk, thinning upward and leaning with it (%s)" % ", ".join(bad.slice(0, 6)))
	var tid := ents.add(TreeLogic.make_tree("pine", AT, 15.0, 0.4))
	var boxes := ents.colliders_near(AT)
	var corner := AABB(AT + Vector3(0.36, 1.0, 0.36), Vector3(0.1, 0.1, 0.1))
	var side := AABB(AT + Vector3(0.25, 1.0, 0.0), Vector3(0.1, 0.1, 0.1))
	var hits := [false, false]
	var tops := {}
	for b: AABB in boxes:
		hits[0] = hits[0] or b.intersects(side)
		hits[1] = hits[1] or b.intersects(corner)
		tops[b.end.y] = true
	t.check(hits == [true, false] and tops.size() == 1, "you bump into a trunk, not into the corners round it, and it has no ledge to climb")
	ents.remove(tid)


## Every part of every animal's model is met by the look line; the air beside
## its flank, inside the old square box, isn't. Turned with the animal.
static func _animals(t, ents: EntityManager) -> void:
	var bad: Array[String] = []
	for sp: String in Animals.cfg("species"):
		for yaw in [0.0, 1.1]:
			var e := Animals.make(sp, AT)
			e["yaw"] = yaw
			var id := ents.add(e)
			var a := AimShapes.animal(e)
			var xf := AimShapes.animal_xf(e)
			for p: Array in a["parts"]:
				var c := xf * (p[0] as Transform3D).origin
				if AimShapes.animal_hit(e, c + Vector3(0, 12, 0), Vector3.DOWN) == null:
					bad.append(sp + " has a part that can't be hit")
					break
			var b: AABB = a["bound"]
			var beside := xf * Vector3(b.end.x + 0.2, 0.0, b.get_center().z)
			if AimShapes.animal_hit(e, beside + Vector3(0, 12, 0), Vector3.DOWN) != null:
				bad.append(sp + " is hit beside its flank")
			ents.remove(id)
	t.check(bad.is_empty(), "every animal is hit where its body is drawn, whichever way it faces (%s)" % ", ".join(bad.slice(0, 6)))
	var deer := Animals.make("red_deer", AT)
	var top := Vector3.ZERO
	for p: Array in AimShapes.animal(deer)["parts"]:
		if (p[0] as Transform3D).origin.y > top.y:
			top = (p[0] as Transform3D).origin
	t.check(top.y > Animals.size_of(deer).y + 0.3 and AimShapes.animal_hit(deer, AT + top + Vector3(5, 0, 0), Vector3.LEFT) != null,
		"a deer's head and antlers can be hit, above the old box")
	var calf := Animals.make("red_deer", AT)
	calf["young"] = true
	t.check(AimShapes.animal_hit(calf, AT + top + Vector3(5, 0, 0), Vector3.LEFT) == null, "a calf's box is its own size")
	var dead := {"type": "carcass", "species": "wolf", "pos": AT, "kind": "fur", "yaw": 0.4, "step": 0, "id": 5}
	t.check(AimShapes.animal_hit(dead, AT + Vector3(0, 3, 0), Vector3.DOWN) != null, "a carcass is aimed at as it lies")


## The host's throw and thrust use the same shape: along the flank of a wolf
## seen side on they hit; past its nose, inside the old square box, they miss.
static func _blows(t) -> void:
	var a: GameAuthority = t.authority
	var e := Animals.make("wolf", AT)
	var id := a.entities.add(e)
	var b: AABB = AimShapes.animal(e)["bound"]
	var eye := AT + Vector3(b.end.x + 1.2, 0.5, 0.0)
	var f := Thrust.find(a.world, a.entities, eye, Vector3.LEFT, "hafted_spear")
	t.check(int(f.get("id", -1)) == id, "a blow at a wolf's flank lands")
	e["yaw"] = PI * 0.5   # now nose toward the eye: the same distance to one side is thin air
	f = Thrust.find(a.world, a.entities, AT + Vector3(3.0, 0.5, b.end.x + 0.45), Vector3.LEFT, "hafted_spear")
	t.check(f.is_empty(), "a blow past its shoulder, inside the old box, misses")
	a.entities.remove(id)


static func _table(t, views: EntityViews) -> void:
	var now := {"placed": Writer.measure_placed(views), "plants": Writer.measure_plants(views)}
	var stale: Array[String] = []
	for section: String in now:
		var saved := AimShapes.table(section)
		var fresh: Dictionary = now[section]
		for k in fresh:
			var s = saved.get(k)
			var same: bool = s is Array and (s as Array).size() == (fresh[k] as Array).size()
			if same:
				for i in (s as Array).size():
					same = same and absf(float(s[i]) - float(fresh[k][i])) < 0.03
			if not same:
				stale.append(str(k))
		for k in saved:
			if not fresh.has(k):
				stale.append(str(k))
	t.check(stale.is_empty(), "data/aim_boxes.json matches the models (else run tools/aim/write_aim_boxes.gd) (%s)" % ", ".join(stale.slice(0, 8)))


## Things that turn have a box that turns: a sluice, a canoe, a hollowed trough.
static func _placed(t, ents: EntityManager, views: EntityViews) -> void:
	var bad: Array[String] = []
	for e: Dictionary in [
			{"type": "sluice", "facing": [1.0, 0.0], "stack": {"item": "plank_sluice", "count": 1}},
			{"type": "remains", "yaw": 0.9, "gear": []},
			{"type": "vessel", "stack": {"item": "log_trough", "count": 1}},
			{"type": "storage", "item": {"item": "storage_basket", "count": 1}, "contents": []},
			{"type": "light", "stack": {"item": "bark_torch", "count": 1}},
			{"type": "trap", "kind": "fishing_net", "stack": {"item": "fishing_net", "count": 1}, "kept": []}]:
		e["id"] = 77
		e["pos"] = Vector3.ZERO
		var drawn := Writer.drawn_box(views, e)
		var pb := AimShapes.placed(e)
		if pb.is_empty() or not EntityManager.aabb_of(e).grow(0.12).encloses(drawn):
			bad.append(str(e["type"]))
	t.check(bad.is_empty(), "things set down are aimed at by a box round what is drawn, turned with it (%s)" % ", ".join(bad))
	var id := ents.add({"type": "vessel", "stack": {"item": "log_trough", "count": 1}, "pos": AT})
	t.check(not ents.raycast(AT + Vector3(0, 2, 0.5), Vector3.DOWN, 3.0).is_empty() and ents.raycast(AT + Vector3(0.45, 2, 0), Vector3.DOWN, 3.0).is_empty(),
		"a log trough is met at its ends, not beside it")
	ents.remove(id)


static func _plants(t, ents: EntityManager) -> void:
	ents.clock = GameClock.new()
	var id := ents.add({"type": "plant", "species": "nettle", "pos": AT, "picked_h": ents.clock.hours})
	var small := ents.aim_box(ents.get_entity(id))
	ents.get_entity(id).erase("picked_h")
	ents.changed(id)
	var grown := ents.aim_box(ents.get_entity(id))
	t.check(grown.size.y > small.size.y + 0.1, "a grown nettle's box is taller than a picked one's (%.2f, %.2f)" % [grown.size.y, small.size.y])
	ents.remove(id)
	var laid := AimShapes.laid(AABB(AT - Vector3(0.2, 0, 0.2), Vector3(0.4, 0.8, 0.4)), 0.0)
	t.check(is_equal_approx(laid.size.y, AimShapes.LAID_H) and laid.size.x > 0.4, "seaweed the tide has left is aimed at lying flat and wider")
	ents.clock.free()
	ents.clock = null


## The look line is cast every frame: a wood full of trees, plants and animals
## stays within a small part of a frame.
static func _cost(t, ents: EntityManager) -> void:
	ents.clock = GameClock.new()
	var ids: Array[int] = []
	for i in 400:
		var p := AT + Vector3(fposmod(i * 7.31, 22.0) - 11.0, 0.0, fposmod(i * 3.77, 22.0) - 11.0)
		if i % 8 == 0:
			ids.append(ents.add(TreeLogic.make_tree("oak", p, 14.0, 0.3)))
		elif i % 20 == 1:
			ids.append(ents.add(Animals.make("red_deer", p)))
		else:
			ids.append(ents.add({"type": "plant", "species": "nettle", "pos": p}))
	ents.raycast(AT + Vector3(0, 1.6, 0), Vector3(1, -0.2, 0).normalized(), 3.5)
	var t0 := Time.get_ticks_usec()
	for i in 100:
		ents.raycast(AT + Vector3(0, 1.6, 0), Vector3(cos(i * 0.063), -0.2, sin(i * 0.063)).normalized(), 3.5)
	var us := (Time.get_ticks_usec() - t0) / 100.0
	print("  [look line among 400 things: %.0f us]" % us)
	t.check(us < 4000.0, "the look line stays cheap among 400 things (%.0f us)" % us)
	for id in ids:
		ents.remove(id)
	ents.clock.free()
	ents.clock = null
