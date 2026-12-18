class_name Carvings
extends RefCounted
## Rock carvings (asked for by Block, 2026-12-17; the third immersive
## progression aid): drawings in red ochre or pecked into bare limestone
## faces at the outcrops, each showing something people once did (a hunt,
## a fish trap, a fire drill, a thatched shelter). Standing in front of one
## copies its sketch into the player's journal with a link to the guide page
## it hints at.
##
## VoxelWorld calls `place_region` as each region is built; the sites are kept
## in the world's meta (not saved: the same seed finds them again). Nothing is
## written into the blocks, so a carving is drawn only while its four
## limestone blocks are still there (`intact`). Numbers and motifs in
## data/discovery.json "carvings"; decals in assets/textures/carvings/,
## sketches in assets/guide/ (generator: /mnt/project-files/previews/aids/carvings_art.py).

const SALT := 7741
const META := "carving_sites"
const STYLES := ["ochre", "pecked"]
const DIRS: Array[Vector3i] = [Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(-1, 0, 0), Vector3i(0, 0, -1)]


static func cfg() -> Dictionary:
	return GameData.discovery().get("carvings", {})


static func motifs() -> Array:
	return cfg().get("motifs", [])


static func motif(id: String) -> Dictionary:
	for m in motifs():
		if str(m["id"]) == id:
			return m
	return {}


## [{"base": Vector3i lower block at the viewer's left, "dir": Vector3i face
## normal (toward the viewer), "right": Vector3i, "motif": id, "style"}].
static func sites_of(w: VoxelWorld) -> Array:
	return w.get_meta(META, [])


## Find a face at each outcrop of region r (`outcrops`, the region's own)
## that gets a carving, and add the sites to the world's meta (world
## generation phase 2: regions are built on demand, so carvings are found
## region by region, from VoxelWorld._build_region). Region (0, 0)'s four
## outcrops always get one, in motif order; others with `chance`. `only`:
## just that outcrop (regions made in the background find one a frame).
static func place_region(w: VoxelWorld, r: Vector2i, outcrops: PackedVector2Array, only := -1) -> void:
	var out: Array = sites_of(w).duplicate()
	var ms := motifs()
	if ms.is_empty():
		return
	var chance := float(cfg().get("chance", 0.6))
	var first := r == Vector2i.ZERO
	var rk := r.x * 131 + r.y * 17
	for i in outcrops.size():
		if only >= 0 and i != only:
			continue   # one outcrop at a time (VoxelWorld.step_regions)
		if not (first and i < 4) and WorldGenerator.hash3(i, 3, rk, w.world_seed + SALT) >= chance:
			continue
		var search := int(cfg().get("search_m", 36))
		# The search reads the ground around the outcrop: fill those columns
		# on all threads first (one by one they held a frame ~250 ms).
		w.prefill(w.columns_near(Vector3(outcrops[i].x, 0.0, outcrops[i].y), search + 2))
		var f := find_face(w, outcrops[i], search)
		if f.is_empty():
			continue
		var k := i if first and i < 4 else int(WorldGenerator.hash3(i, 5, rk, w.world_seed + SALT) * ms.size())
		f["motif"] = str(ms[k % ms.size()]["id"])
		f["style"] = STYLES[i % 2] if first and i < 4 else STYLES[int(WorldGenerator.hash3(i, 7, rk, w.world_seed + SALT) * 2.0) % 2]
		out.append(f)
	w.set_meta(META, out)


## The nearest bare limestone face, 2 blocks wide and 2 high with open air in
## front, searched ring by ring outward from `c` (x, z). {} if none.
static func find_face(w: VoxelWorld, c: Vector2, search_m: int) -> Dictionary:
	var cx := floori(c.x)
	var cz := floori(c.y)
	var tops := {}
	for r in range(2, search_m + 1):
		for t in range(-r, r):
			for p: Vector2i in [Vector2i(cx + t, cz - r), Vector2i(cx + r, cz + t), Vector2i(cx - t, cz + r), Vector2i(cx - r, cz - t)]:
				for d in DIRS:
					var f := _face_at(w, p, d, tops)
					if not f.is_empty():
						return f
	return {}


static func _top(w: VoxelWorld, x: int, z: int, tops: Dictionary) -> int:
	var k := Vector2i(x, z)
	if not tops.has(k):
		tops[k] = w.surface_block_y(x, z) if w.in_bounds_block(x, 0, z) else -1
	return int(tops[k])


static func _face_at(w: VoxelWorld, p: Vector2i, d: Vector3i, tops: Dictionary) -> Dictionary:
	var h := _top(w, p.x, p.y, tops)
	var hn := _top(w, p.x + d.x, p.y + d.z, tops)
	if h < 0 or hn < 0 or h < hn + 2:
		return {}
	var right := Vector3i(-d.z, 0, d.x)
	var base := Vector3i(p.x, hn + 1, p.y)
	# The viewer looks along -dir; their left is the block at base when right
	# points to their right. Keep `base` the left-hand one.
	var s := {"base": base, "dir": d, "right": right}
	return s if intact(w, s) and _open_front(w, s) else {}


## The four face blocks, viewer's left to right, bottom to top.
static func blocks(s: Dictionary) -> Array[Vector3i]:
	var b: Vector3i = s["base"]
	var r: Vector3i = s["right"]
	return [b, b + r, b + Vector3i.UP, b + r + Vector3i.UP]


static func intact(w: VoxelWorld, s: Dictionary) -> bool:
	for b in blocks(s):
		if not w.in_bounds_block(b.x, b.y, b.z) or w.get_block(b.x, b.y, b.z) != VoxelDefs.LIMESTONE:
			return false
	return true


static func _open_front(w: VoxelWorld, s: Dictionary) -> bool:
	var d: Vector3i = s["dir"]
	for b in blocks(s):
		var f := b + d
		if not w.in_bounds_block(f.x, f.y, f.z) or w.get_block(f.x, f.y, f.z) != VoxelDefs.AIR:
			return false
	return true


## The middle of the drawing, on the rock's surface.
static func centre(s: Dictionary) -> Vector3:
	var b := Vector3(s["base"]) + Vector3(0.5, 1.0, 0.5) + Vector3(s["right"]) * 0.5
	return b + Vector3(s["dir"]) * 0.5


## Called from Journal.step: standing within find_m in front of an intact
## carving copies it into the journal (once each). True if one was new.
static func step(a: GameAuthority, pid: int) -> bool:
	var pos: Vector3 = a.players[pid]["pos"]
	var near := float(cfg().get("find_m", 6.0))
	for s in sites_of(a.world):
		var c := centre(s)
		var to := pos + Vector3(0, 1.0, 0) - c
		if to.length() > near or to.dot(Vector3(s["dir"])) <= 0.5 or not intact(a.world, s):
			continue
		if Journal.note(a, pid, "carving:" + str(s["motif"])):
			a.feedback.emit(pid, str(cfg().get("found", "You copy the drawing on the rock into your journal.")))
			return true
	return false


static func decal_path(s: Dictionary) -> String:
	return "res://assets/textures/carvings/carving_%s_%s.png" % [s["motif"], s["style"]]


static func sketch_path(id: String) -> String:
	return "res://assets/guide/carving_%s.png" % id


## The journal's "Rock drawings" section (BBCode): each copied drawing's
## sketch, what it shows and a link to the page it hints at.
static func journal_section(a: GameAuthority, pid: int) -> String:
	var out := ""
	for m in motifs():
		var id := str(m["id"])
		if not Journal.has(a, pid, "carving:" + id):
			continue
		out += "\n[b]%s[/b]\n[center][img=%d]%s[/img][/center]\n%s %s\n" % [str(m["title"]), GuideBook.IMAGE_WIDTH, sketch_path(id),
			str(m["tells"]), GuideBook.link(str(m["page"]), "See " + GuideBook.title(str(m["page"])).to_lower() + ".")]
	return out
