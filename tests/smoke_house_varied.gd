extends RefCounted
## Varied houses with the real placement rules (Block, 2026-12-28, questions
## 114701 and 114702): crafted blocks reach one block (stone, brick) or two
## (wood) past what holds them, wider gaps need a beam, and a porch or an
## overhang outside the walls is not part of the room.


static func run(t) -> void:
	print("-- varied houses")
	new()._go(t)


func _flat(w: VoxelWorld, site: Vector3i, x0: int, x1: int, z0: int, z1: int) -> void:
	for x in range(x0, x1):
		for z in range(z0, z1):
			for y in range(site.y + 1, site.y + 12):
				w.set_block(site.x + x, y, site.z + z, VoxelDefs.AIR)
			w.set_block(site.x + x, site.y, site.z + z, VoxelDefs.DIRT)


func _targets(t, w: VoxelWorld, b: Vector3i) -> Array:
	var out: Array = []
	var below := b - Vector3i(0, 1, 0)
	if w.get_block(below.x, below.y, below.z) != VoxelDefs.AIR:
		out.append(t._top_target(below))
	for n in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
		var nb: Vector3i = b + n
		if w.get_block(nb.x, nb.y, nb.z) != VoxelDefs.AIR:
			out.append(t._side_target(nb, -n))
	var above := b + Vector3i(0, 1, 0)
	if w.get_block(above.x, above.y, above.z) != VoxelDefs.AIR:
		out.append({"kind": "voxel", "micro": Vector3i(above.x * 2, above.y * 2, above.z * 2), "normal": Vector3i(0, -1, 0)})
	return out


## Place `item` at block b; returns "" on success, else the last refusal.
func _put(t, a: GameAuthority, w: VoxelWorld, item: String, b: Vector3i, stand_dz := 3.5) -> String:
	a.give(1, item, 1)
	t._stand(Vector3(b.x + 0.5, b.y, b.z + stand_dz))
	t._select(item)
	var addr: String = t._addr_of(item)
	var why := "nothing to aim at"
	for tg in _targets(t, w, b):
		var r := a.request_place(1, addr, tg)
		if r.get("ok", false):
			return ""
		why = str(r.get("reason", "refused"))
	return why


func _ring(cells: Array, y: int, o: Vector3i, item: String, t, a, w, door: Array, tally: Dictionary) -> void:
	# A player lays what can be reached first and works along from it: repeat
	# the passes until nothing more goes down.
	var todo: Array = []
	for c in cells:
		var cc: Vector2i = c
		if cc in door and y < o.y + 2:
			continue
		todo.append(cc)
	var last := {}
	for pass_i in 12:
		var left: Array = []
		for cc in todo:
			var why := _put(t, a, w, item, Vector3i(o.x + cc.x, y, o.z + cc.y))
			if why != "":
				left.append(cc)
				last[cc] = why
		if left.size() == todo.size() or left.is_empty():
			todo = left
			break
		todo = left
	for cc in todo:
		var why2: String = last[cc]
		tally[why2] = int(tally.get(why2, 0)) + 1


func _rect(x0: int, x1: int, z0: int, z1: int) -> Array:
	var out: Array = []
	for x in range(x0, x1 + 1):
		for z in range(z0, z1 + 1):
			out.append(Vector2i(x, z))
	return out


func _edge(cells: Array) -> Array:
	var set := {}
	for c in cells:
		set[c] = true
	var out: Array = []
	for c in cells:
		var cc: Vector2i = c
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not set.has(cc + d):
				out.append(cc)
				break
	return out


func _inner(cells: Array) -> Array:
	var e := _edge(cells)
	var out: Array = []
	for c in cells:
		if not (c in e):
			out.append(c)
	return out



func _class(w: VoxelWorld, o: Vector3i, inside: Vector2i) -> String:
	return str(Shelters.evaluate(w, Vector3(o.x + inside.x + 0.5, o.y, o.z + inside.y + 0.5)).get("class", ""))


func _sheltered(cls: String) -> bool:
	return cls in ["shelter", "solid_shelter"]


func _go(t) -> void:
	var site: Vector3i = t._find_flat_site(130, 300)
	t.check(site != Vector3i(-1, -1, -1), "a flat site for the varied houses")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	var f := site.y + 1
	# L-shape, 2 high, flat lid of the same block: nothing needs a beam.
	var L := _rect(0, 4, 0, 2) + _rect(0, 1, 3, 5)
	for walls in ["sod_block", "stone_block", "log_block", "plank_block", "rough_log_block"]:
		_flat(w, site, -4, 14, -4, 14)
		a.settle_all()
		var o := Vector3i(site.x + 2, f, site.z + 2)
		t._clear_inv()
		var tally := {}
		_ring(_edge(L), f, o, walls, t, a, w, [Vector2i(2, 2)], tally)
		_ring(_edge(L), f + 1, o, walls, t, a, w, [Vector2i(2, 2)], tally)
		_ring(L, f + 2, o, walls, t, a, w, [], tally)
		a.settle_all()
		t.check(tally.is_empty(), "an L-shaped %s house with a flat lid places every block (%s)" % [walls, str(tally)])
		t.check(_sheltered(_class(w, o, Vector2i(1, 1))), "the L-shaped %s house is a shelter" % walls)
	# Round hut with a stepped-in dome: wood and sod fine, stone cannot step in 2.
	for item in ["sod_block", "log_block", "stone_block"]:
		_flat(w, site, -4, 14, -4, 14)
		a.settle_all()
		var o3 := Vector3i(site.x + 4, f, site.z + 4)
		t._clear_inv()
		var tally3 := {}
		var oct := []
		for x in range(-3, 4):
			for z in range(-3, 4):
				if abs(x) + abs(z) <= 4 and not (abs(x) == 3 and abs(z) == 3):
					oct.append(Vector2i(x, z))
		var oct2 := _inner(oct)
		for y in range(f, f + 2):
			_ring(_edge(oct), y, o3, item, t, a, w, [Vector2i(0, 3)], tally3)
		_ring(_edge(oct) + _edge(oct2), f + 2, o3, item, t, a, w, [], tally3)
		_ring(oct2, f + 3, o3, item, t, a, w, [], tally3)
		a.settle_all()
		if item == "stone_block":
			t.check(not tally3.is_empty(), "a stone dome stepping in two blocks is refused in part")
			var msg := ""
			for k in tally3:
				msg = str(k)
			t.check(msg.contains("reaches only 1 m"), "the stone dome refusal says how far stone reaches (%s)" % msg)
		else:
			t.check(tally3.is_empty(), "a %s dome places every block (%s)" % [item, str(tally3)])
			t.check(_sheltered(_class(w, o3, Vector2i(0, 0))), "the %s round hut is a shelter" % item)
	# Overhang one block wide on a 4x4 house: porch space is not the room.
	for item in ["sod_block", "log_block", "stone_block"]:
		_flat(w, site, -4, 14, -4, 14)
		a.settle_all()
		var o4 := Vector3i(site.x + 3, f, site.z + 3)
		t._clear_inv()
		var tally4 := {}
		for y in range(f, f + 2):
			_ring(_edge(_rect(0, 3, 0, 3)), y, o4, item, t, a, w, [Vector2i(1, 3)], tally4)
		_ring(_rect(-1, 4, -1, 4), f + 2, o4, item, t, a, w, [], tally4)
		a.settle_all()
		var room := Shelters.room_at(w, Vector3i(o4.x + 1, o4.y, o4.z + 1))
		var outside := false
		for c in (room["interior"] as Dictionary):
			var cc: Vector3i = c
			if cc.x < o4.x or cc.x > o4.x + 3 or cc.z < o4.z or cc.z > o4.z + 3:
				outside = true
		t.check(not outside, "the room under a %s overhang stops at the walls" % item)
		if item == "sod_block":
			# Earth reaches like timber now (question 105602): the outer lid blocks that
			# no standing block holds along their row (the four diagonal corners and one more)
			# are refused, the same five as with log blocks.
			var refused := 0
			for k in tally4:
				refused += int(tally4[k])
			t.check(refused == 5, "a sod overhang places all but the five lid blocks no wall holds (%s)" % str(tally4))
			t.check(_sheltered(_class(w, o4, Vector2i(1, 1))), "a sod house with an overhang and a doorway is a shelter, not partial")
	# A block over an open doorway: wood and stone reach it from the wall beside.
	for item in ["stone_block", "log_block", "plank_block"]:
		_flat(w, site, -4, 14, -4, 14)
		a.settle_all()
		var o10 := Vector3i(site.x + 3, f, site.z + 3)
		t._clear_inv()
		var tally10 := {}
		for y in range(f, f + 2):
			_ring(_rect(0, 4, 0, 0), y, o10, item, t, a, w, [Vector2i(2, 0)], tally10)
		for x in [0, 1, 3, 4]:
			t.check(_put(t, a, w, item, Vector3i(o10.x + x, f + 2, o10.z)) == "", "a %s block sits on the wall top at %d" % [item, x])
		var why := _put(t, a, w, item, Vector3i(o10.x + 2, f + 2, o10.z))
		t.check(why == "", "a %s block over an open doorway places without a beam (%s)" % [item, why])
	a.update_player_position(1, saved_pos)
	a.survival_frozen = false
