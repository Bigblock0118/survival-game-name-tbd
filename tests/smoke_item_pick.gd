extends RefCounted
## Aiming at things on the ground (asked for by Kyle, 2026-12-23: "the hit box
## to pick up some items are very weird and hard to find"): an item is aimed
## at by a box the size of its ground model, turned with it (ItemPick), so
## the ends of a thatch bundle, a woven mat's corners and a torch drawn from
## one end out are hit, and the look line no longer passes through them to
## the ground. Own file so parallel branches don't collide in smoke_test.gd.

const AT := Vector3(4000.5, 300.0, 4000.5)   # far from the test site: nothing else lies here


static func run(t) -> void:
	print("-- Item pick: aiming boxes follow the ground models")
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	t.get_root().add_child(ents)
	t.get_root().add_child(views)
	_covers(t, views)
	_rays(t, ents)
	_piles(t, ents, views)
	views.queue_free()
	ents.queue_free()


## Every item's model, dropped loose and turned any way, lies inside the box
## it is aimed at by.
static func _covers(t, views: EntityViews) -> void:
	var out: Array[String] = []
	for id in GameData.items():
		var pair := views._model_pair({"type": "item", "item": id})
		if pair.is_empty():
			continue
		views._model_mmi(pair[0])
		var m := views._model_mesh(pair[0])
		if m == null:
			continue
		for eid in [7, 1234]:
			var e := {"type": "item", "item": id, "id": eid, "count": 1, "pos": AT}
			var pk := ItemPick.pick(e)
			var inv := (pk[0] as Transform3D).affine_inverse()
			var box: AABB = (pk[1] as AABB).grow(0.02)
			var xf := views._scatter_model_xf(e, pair)
			var mb := m.get_aabb()
			for i in 8:
				var c := mb.position + Vector3(mb.size.x * (i & 1), mb.size.y * ((i >> 1) & 1), mb.size.z * ((i >> 2) & 1))
				if not box.has_point(inv * (xf * c)):
					out.append(str(id))
					break
			if out.size() > 0 and out[-1] == str(id):
				break
	t.check(out.is_empty(), "every item lying loose is aimed at by a box round all of its model, turned with it (%s)" % ", ".join(out.slice(0, 12)))


## A ray from above hits a thatch bundle's end, misses beside it, and hits a
## woven mat's corner and a torch's far end.
static func _rays(t, ents: EntityManager) -> void:
	var down := Vector3.DOWN
	var bid := ents.add({"type": "item", "item": "thatch_bundle", "count": 1, "pos": AT, "q": 50.0}, false)
	var be := ents.get_entity(bid)
	var mb := ItemPick.measured("thatch_bundle")
	t.check(mb.size.z > 0.55, "a thatch bundle's ground model is long (%.2f m)" % mb.size.z)
	var along := Basis(Vector3.UP, GroundLook.turn(bid)) * Vector3(0, 0, 1)
	var across := Basis(Vector3.UP, GroundLook.turn(bid)) * Vector3(1, 0, 0)
	var end := AT + along * (mb.end.z - 0.04)
	var r := ents.raycast(end + Vector3(0, 1.5, 0), down, 3.0)
	t.check(int(r.get("id", -1)) == bid, "aiming down at a thatch bundle's end picks the bundle (it was ground before)")
	r = ents.raycast(end + across * 0.3 + Vector3(0, 1.5, 0), down, 3.0)
	t.check(r.is_empty(), "and aiming a little beside the bundle's end does not")
	var box := EntityManager.aabb_of(be)
	t.check(box.has_point(end + Vector3(0, 0.02, 0)), "the host's reach box takes in the bundle's end too")
	ents.remove(bid)
	# A woven mat set down on its spots, the long way along z.
	var mat_at := AT + Vector3(0.0, 0.0, 0.0)
	var mid := ents.add({"type": "item", "item": "woven_mat", "count": 1, "pos": mat_at, "q": 50.0, "spot": true, "yaw": 0.0}, false)
	var me := ents.get_entity(mid)
	var ex := GroundSpots.extent(me)
	var corner := mat_at + Vector3(ex.x * 0.5 - 0.08, 1.5, ex.y * 0.5 - 0.08)
	r = ents.raycast(corner, down, 3.0)
	t.check(int(r.get("id", -1)) == mid, "aiming down at a woven mat's corner picks the mat (%.2f x %.2f)" % [ex.x, ex.y])
	ents.remove(mid)
	# A torch is drawn from where it lies out to one side: its far end is hit.
	var tid := ents.add({"type": "item", "item": "mullein_torch", "count": 1, "pos": AT, "q": 50.0}, false)
	var tb := ItemPick.measured("mullein_torch")
	var turn := Basis(Vector3.UP, GroundLook.turn(tid))
	var tip := AT + turn * Vector3(tb.get_center().x, 0.0, tb.end.z - 0.04)
	r = ents.raycast(tip + Vector3(0, 1.5, 0), down, 3.0)
	t.check(int(r.get("id", -1)) == tid, "aiming down at a torch's far end picks the torch (drawn %.2f m from where it lies)" % tb.end.z)
	ents.remove(tid)


## A pile is aimed at up to its top, as heaped.
static func _piles(t, ents: EntityManager, views: EntityViews) -> void:
	var out: Array[String] = []
	for item in ["stick", "bone", "thatch_bundle", "chert_flake", "red_deer_hide", "wooden_spear"]:
		for spot in [false, true]:
			var e := {"type": "item", "item": item, "count": GroundSpots.max_shown(), "pos": AT, "id": 31, "q": 50.0}
			if spot:
				e["spot"] = true
				e["yaw"] = 0.0
			var pair := views._model_pair(e)
			var m := views._model_mesh(pair[0])
			if m == null:
				views._model_mmi(pair[0])
				m = views._model_mesh(pair[0])
			var box := EntityManager.aabb_of(e).grow(0.03)
			var top := -INF
			var ok := true
			for xf in views._pile_xfs(e, pair):
				var b: AABB = xf * m.get_aabb()
				top = maxf(top, b.end.y)
				if b.end.y > box.end.y:
					ok = false
			if not ok:
				out.append("%s%s (top %.2f, box %.2f)" % [item, " set down" if spot else "", top - AT.y, box.end.y - AT.y])
	t.check(out.is_empty(), "a heaped pile is aimed at up to its top (%s)" % ", ".join(out))
