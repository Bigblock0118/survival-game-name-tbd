class_name CaveCamps
extends RefCounted
## Cave camps (asked for by Kyle, 2026-12-23: "little camps in the caves, with
## cave paintings", "make them rare"): now and then a rock shelter is cut
## taller and deeper and people once camped under it, and more rarely still a
## chamber deep in a karst cave holds one. Each has a cold hearth with
## charcoal in its ashes, an old leaf bed, a few things left lying (ochre,
## paint, bone and chert tools, a lamp deep in) and paintings in red ochre and
## charcoal on the rock: animals, hands and a torch carried into the dark.
## Standing in front of a painting copies it into the journal like a rock
## carving (the paintings are Carvings sites with style "cave").
##
## Caves.layout lists the places a camp could go (`rooms`: the shelter cut
## for one, when `wants_shelter`, and chambers deep in the karst);
## WorldGenerator calls `place_region` as it finishes the region, which picks
## the rooms that get a camp, finds the hearth, the bed and the painted faces
## from the generator's blocks (no chunk is filled), and returns the camp's
## entities with the region's other generated entities. VoxelWorld calls
## `stamp` as it fills a chunk column, to lay the bed. Sites are in the
## world's meta (not saved: the same seed finds them again). Deterministic
## from the seed and the terrain. Numbers in data/discovery.json "cave_camps".

const SALT := 5521
const META := "cave_camp_sites"
const DIRS: Array[Vector3i] = [Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(-1, 0, 0), Vector3i(0, 0, -1)]


static func cfg() -> Dictionary:
	return GameData.discovery().get("cave_camps", {})


## [{"kind": "shelter" or "deep", "pos": Vector3 hearth ground point, "fwd":
## Vector3i into the rock, "bed": Vector3i foot of the bed or absent,
## "paintings": how many}].
static func sites_of(w: VoxelWorld) -> Array:
	return w.get_meta(META, [])


## True when the region whose caves start at `lo` (its corner inside the
## margin) cuts a rock shelter for a camp: one roll per region.
static func wants_shelter(gen: WorldGenerator, lo: Vector2i) -> bool:
	if cfg().is_empty():
		return false
	return WorldGenerator.hash3(lo.x, lo.y, 1, gen.seed + SALT) < float(cfg().get("shelter_chance", 0.0))


## The cave camps of region r among its `rooms` (Caves.layout): the shelter
## cut for one, and one deep chamber by "deep_chance". Adds them to the
## world's sites and their paintings to the carvings, and returns their
## entities.
static func place_region(gen: WorldGenerator, r: Vector2i, rooms: Array) -> Array:
	var c := cfg()
	if c.is_empty() or rooms.is_empty():
		return []
	var w := gen.world
	var shelters: Array = []
	var deep: Array = []
	for m in rooms:
		if str(m["kind"]) == "shelter":
			shelters.append(m)
		else:
			deep.append(m)
	var picks: Array = []
	if not shelters.is_empty():
		picks.append(shelters[0])
	if not deep.is_empty() and WorldGenerator.hash3(r.x, r.y, 2, gen.seed + SALT) < float(c.get("deep_chance", 0.0)):
		# Start at a chamber picked from the seed; if it has no room for a
		# camp, the next one.
		var k0 := int(WorldGenerator.hash3(r.x, r.y, 3, gen.seed + SALT) * deep.size())
		for k in deep.size():
			picks.append(deep[(k0 + k) % deep.size()])
	var out: Array = []
	var sites: Array = []
	var deep_done := false
	for m in picks:
		if str(m["kind"]) == "deep" and deep_done:
			continue
		var s := _site(gen, m, (r.x * 131 + r.y * 7919) * 8 + sites.size())
		if s.is_empty():
			continue
		if str(m["kind"]) == "deep":
			deep_done = true
		sites.append(s)
	if sites.is_empty():
		return []
	var all: Array = sites_of(w).duplicate()
	var art: Array = Carvings.sites_of(w).duplicate()
	for s in sites:
		out.append_array(s["entities"])
		art.append_array(s["faces"])
		s.erase("entities")
		s["paintings"] = (s["faces"] as Array).size()
		s.erase("faces")
		all.append(s)
	w.set_meta(META, all)
	w.set_meta(Carvings.META, art)
	# A column filled before its camp was known gets its bed now.
	var filled: Array = []
	for s in sites:
		if s.has("bed"):
			var b: Vector3i = s["bed"]
			var cc := Vector2i(b.x >> 4, b.z >> 4)
			if w.filled.has(cc) and not filled.has(cc):
				filled.append(cc)
	if not filled.is_empty():
		stamp(w, filled)
	return out


## Lay the leaf beds of the camps reaching into chunk columns `cols` (all
## when empty), as generator output.
static func stamp(w: VoxelWorld, cols: Array = []) -> void:
	if not w.has_meta(META):
		return
	var bed := str(cfg().get("bed", "leaf_litter"))
	for s in sites_of(w):
		if not s.has("bed"):
			continue
		var b: Vector3i = s["bed"]
		var f: Vector3i = s["bed_fwd"]
		var head := b + f
		if not cols.is_empty() and not cols.has(Vector2i(b.x >> 4, b.z >> 4)) and not cols.has(Vector2i(head.x >> 4, head.z >> 4)):
			continue
		Shapes.stamp_generated(w, b, bed, Vector3(f), cols)


## Called from Journal.step: walking into a cave camp notes it (once).
static func step(a: GameAuthority, pid: int) -> void:
	var pos: Vector3 = a.players[pid]["pos"]
	var near := float(cfg().get("find_m", 6.0))
	for s in sites_of(a.world):
		if (s["pos"] as Vector3).distance_to(pos) <= near:
			Journal.note(a, pid, "cave_camp")
			return


# --- finding a camp in a room ---------------------------------------------------

## The camp in room `m`, or {} when it has no place for one: {"kind", "pos",
## "fwd", "bed", "bed_fwd", "entities", "faces"}. `k` salts its rolls.
static func _site(gen: WorldGenerator, m: Dictionary, k: int) -> Dictionary:
	var c := cfg()
	var p: Vector3 = m["pos"]
	var d2: Vector2 = m["dir"]
	var fwd := _axis(d2)
	var deep := str(m["kind"]) == "deep"
	# The floor cells of the room: open blocks on rock or soil with headroom,
	# covered by rock above (searched from the generator's blocks).
	var reach := int(c.get("reach", 7))
	var y0 := floori(p.y)
	var cells: Array = []   # the standing blocks, in search order
	var cset := {}          # the same, for lookups
	var bc := {}            # generated blocks read so far
	var centre := Vector2(p.x, p.z)
	if not deep:
		centre += d2 * float(m.get("depth", 6.0)) * 0.45
	for dz in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var x := floori(centre.x) + dx
			var z := floori(centre.y) + dz
			var y := _floor_y(gen, bc, x, z, y0 - 4, y0 + 2)
			if y == -1:
				continue
			cells.append(Vector3i(x, y, z))
			cset[Vector3i(x, y, z)] = true
	if cells.size() < int(c.get("min_cells", 8)):
		return {}
	var mouth := Vector2(p.x, p.z)
	# The hearth: under the rock near the open side (a shelter's drip line),
	# or the middle of a chamber.
	var best := Vector3i.ZERO
	var best_d := INF
	var aim := mouth + d2 * float(c.get("hearth_in_m", 2.5)) if not deep else Vector2(p.x, p.z)
	for b: Vector3i in cells:
		var dd := Vector2(b.x + 0.5, b.z + 0.5).distance_to(aim)
		if dd < best_d and _open_round(cset, b):
			best_d = dd
			best = b
	if best_d == INF:
		return {}
	var hearth := best
	var s := {"kind": str(m["kind"]), "pos": Vector3(hearth.x + 0.5, hearth.y, hearth.z + 0.5), "fwd": fwd}
	# The bed: two cells end to end, a little way from the fire, deeper in.
	var used := {hearth: true}
	var bed_best := -INF
	for b: Vector3i in cells:
		for f in DIRS:
			var h := b + f
			if not cset.has(h) or used.has(b) or used.has(h):
				continue
			var dist := Vector2(b.x, b.z).distance_to(Vector2(hearth.x, hearth.z))
			if dist < 1.9 or dist > 4.5:
				continue
			var score := Vector2(b.x + 0.5 - mouth.x, b.z + 0.5 - mouth.y).dot(d2) - absf(dist - 2.6)
			if score > bed_best:
				bed_best = score
				s["bed"] = b
				s["bed_fwd"] = f
	if s.has("bed"):
		var bb: Vector3i = s["bed"]
		used[bb] = true
		used[bb + Vector3i(s["bed_fwd"])] = true
	# The paintings: rock faces two blocks wide and two high looking into the
	# room, the deepest first (a shelter's back wall) or the nearest to the fire.
	var faces: Array = []
	var cands: Array = []
	for b: Vector3i in cells:
		for dn in DIRS:
			var f := _face(gen, bc, cset, b, dn)
			if f.is_empty():
				continue
			var at := Vector2(b.x + 0.5, b.z + 0.5)
			var key := -at.distance_to(Vector2(hearth.x, hearth.z)) if deep else Vector2(at - mouth).dot(d2)
			cands.append([key, f])
	cands.sort_custom(func(u: Array, v: Array) -> bool: return float(u[0]) > float(v[0]))
	var motifs: Array = c.get("motifs", [])
	var want := int(c.get("paintings_deep", 2)) if deep else int(c.get("paintings_shelter", 2))
	var taken := {}
	var mk := int(WorldGenerator.hash3(k, 5, 0, gen.seed + SALT) * maxf(1.0, motifs.size()))
	for cand in cands:
		if faces.size() >= want or motifs.is_empty():
			break
		var f: Dictionary = cand[1]
		var clash := false
		for b in Carvings.blocks(f):
			if taken.has(b):
				clash = true
		if clash:
			continue
		for b in Carvings.blocks(f):
			for nb: Vector3i in [b, b + Vector3i(1, 0, 0), b - Vector3i(1, 0, 0), b + Vector3i(0, 0, 1), b - Vector3i(0, 0, 1)]:
				taken[nb] = true
		f["motif"] = str((motifs[(mk + faces.size()) % motifs.size()] as Dictionary)["id"])
		f["style"] = "cave"
		faces.append(f)
	if faces.is_empty():
		return {}
	s["faces"] = faces
	s["entities"] = _entities(gen, s, cells, used, deep, k)
	return s


## The block a person would stand in at column (x, z) under the rock,
## between y_lo and y_hi: the bottom of a cave span at least two blocks tall
## (so roofed), on a floor that is neither water nor a formation; -1 if
## none. Read from the column's cave spans, with a generated block only for
## the floor itself (the generator's blocks one by one were ~15 ms a camp).
static func _floor_y(gen: WorldGenerator, bc: Dictionary, x: int, z: int, y_lo: int, y_hi: int) -> int:
	var sp := Caves.spans_at(gen.world, x, z)
	for i in range(sp.size() - 2, -1, -2):
		var y := sp[i]
		if y < y_lo or y > y_hi or sp[i + 1] < y + 1:
			continue
		if _blk(gen, bc, x, y, z) != VoxelDefs.AIR:
			continue   # a stalagmite or a pool
		var under := _blk(gen, bc, x, y - 1, z)
		if under != VoxelDefs.AIR and under != VoxelDefs.WATER:
			return y
	return -1


## True when (x, y, z) is open as generated: in a cave span or above the
## ground (a shelter's mouth).
static func _open(gen: WorldGenerator, x: int, y: int, z: int) -> bool:
	return y > gen.world.gen_height(x, z) or Caves.in_cave(gen.world, x, y, z)


## True when the floor cells all round b are in the room too (a hearth with
## room to sit at).
static func _open_round(cells: Dictionary, b: Vector3i) -> bool:
	var n := 0
	for f in DIRS:
		if cells.has(b + f):
			n += 1
	return n >= 3


## The face looking into the room from the wall beside floor cell b, toward
## dn: a Carvings site ({"base", "dir", "right", "rock"}) or {}. The four
## face blocks are rock as generated and the blocks in front of them open.
static func _face(gen: WorldGenerator, bc: Dictionary, cells: Dictionary, b: Vector3i, dn: Vector3i) -> Dictionary:
	var n := -dn
	var right := Vector3i(-n.z, 0, n.x)
	var s := {"base": b + dn, "dir": n, "right": right}
	# Both floor cells in front of the face are in the room.
	if not cells.has(b + right):
		return {}
	# Roofed in front, a block beyond each side too: an outcrop carving needs
	# open sky in front of its face (Carvings._face_at), so the two never
	# share a block, whichever is found first.
	for o in range(-1, 3):
		var q := b + right * o
		if gen.world.gen_height(q.x, q.z) < b.y + 2:
			return {}
	var fbs := Carvings.blocks(s)
	for fb in fbs:
		var front := fb + n
		if _open(gen, fb.x, fb.y, fb.z) or not _open(gen, front.x, front.y, front.z):
			return {}
	var rock: Array = []
	for fb in fbs:
		var id := _blk(gen, bc, fb.x, fb.y, fb.z)
		if not Caves.is_rock(gen, id):
			return {}
		var front := fb + n
		if _blk(gen, bc, front.x, front.y, front.z) != VoxelDefs.AIR:
			return {}
		rock.append(id)
	s["rock"] = rock
	return s


## The generated block at (x, y, z), read once per site.
static func _blk(gen: WorldGenerator, bc: Dictionary, x: int, y: int, z: int) -> int:
	var key := Vector3i(x, y, z)
	if not bc.has(key):
		bc[key] = gen.gen_block(x, y, z)
	return int(bc[key])


static func _axis(d: Vector2) -> Vector3i:
	if absf(d.x) >= absf(d.y):
		return Vector3i(1 if d.x >= 0.0 else -1, 0, 0)
	return Vector3i(0, 0, 1 if d.y >= 0.0 else -1)


## The camp's entities: a cold hearth with charcoal in its ashes, and the
## loot ("loot", plus "loot_deep" in a chamber) lying on free floor cells
## round it, nearest first.
static func _entities(gen: WorldGenerator, s: Dictionary, cells: Array, used: Dictionary, deep: bool, k: int) -> Array:
	var c := cfg()
	var g: Vector3 = s["pos"]
	var out: Array = []
	var pit := Fires.make_fire(g)
	pit["ash"] = float(c.get("ash", 0.8))
	pit["char"] = float(c.get("char", 2.0))
	out.append(pit)
	var free: Array = []
	for b: Vector3i in cells:
		if not used.has(b) and Vector2(b.x + 0.5, b.z + 0.5).distance_to(Vector2(g.x, g.z)) > 0.9:
			free.append(b)
	free.sort_custom(func(u: Vector3i, v: Vector3i) -> bool:
		return Vector2(u.x + 0.5, u.z + 0.5).distance_squared_to(Vector2(g.x, g.z)) < Vector2(v.x + 0.5, v.z + 0.5).distance_squared_to(Vector2(g.x, g.z)))
	var loot: Array = (c.get("loot", []) as Array).duplicate()
	if deep:
		loot.append_array(c.get("loot_deep", []))
	var i := 0
	for d: Dictionary in loot:
		if d.has("chance") and WorldGenerator.hash3(k, 11, i, gen.seed + SALT) >= float(d["chance"]):
			i += 1
			continue
		if free.is_empty():
			break
		var b: Vector3i = free[i % free.size()]
		var jx := WorldGenerator.hash3(k, 12, i, gen.seed + SALT) * 0.5 - 0.25
		var jz := WorldGenerator.hash3(k, 13, i, gen.seed + SALT) * 0.5 - 0.25
		out.append(WorldGenerator._item(Camps._loot(d), Vector3(b.x + 0.5 + jx, b.y, b.z + 0.5 + jz)))
		i += 1
	return out
