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


## Every drawing a site can show: the outcrops' carvings, then the cave
## camps' paintings (CaveCamps, style "cave"; data/discovery.json
## "cave_camps" "motifs").
static func all_motifs() -> Array:
	return motifs() + (CaveCamps.cfg().get("motifs", []) as Array)


static func motif(id: String) -> Dictionary:
	for m in all_motifs():
		if str(m["id"]) == id:
			return m
	return {}


## [{"base": Vector3i lower block at the viewer's left, "dir": Vector3i face
## normal (toward the viewer), "right": Vector3i, "motif": id, "style"}].
static func sites_of(w: VoxelWorld) -> Array:
	return w.get_meta(META, [])


static func search_m() -> int:
	return int(cfg().get("search_m", 36))


## True when outcrop `i` of region r gets a carving if a face is found:
## region (0, 0)'s first four always, others with `chance`.
static func wants(w: VoxelWorld, r: Vector2i, i: int) -> bool:
	if motifs().is_empty():
		return false
	if r == Vector2i.ZERO and i < 4:
		return true
	return WorldGenerator.hash3(i, 3, r.x * 131 + r.y * 17, w.world_seed + SALT) < float(cfg().get("chance", 0.6))


## Find a face at each outcrop of region r (`outcrops`, the region's own)
## that gets a carving, and add the sites to the world's meta. Fills the
## columns around each outcrop, making their regions if need be: tests and
## tools. The game finds carvings from VoxelWorld (`_place_carvings` as a
## region is made, `_carve_next` one outcrop at a time), which waits for the
## regions around an outcrop instead.
static func place_region(w: VoxelWorld, r: Vector2i, outcrops: PackedVector2Array) -> void:
	for i in outcrops.size():
		if not wants(w, r, i):
			continue
		# The search reads the ground around the outcrop: fill those columns
		# on all threads first (one by one they held a frame ~250 ms).
		w.prefill(search_columns(w, outcrops[i]))
		place_one(w, r, outcrops[i], i)


## Every chunk column the search around `oc` reads: the square it goes over
## ring by ring (`find_face_some`, search_m out each way from the outcrop's
## block), and up to 2 blocks past it (the block beside, the face's second
## block, the air in front).
static func search_columns(w: VoxelWorld, oc: Vector2) -> Array:
	var reach := search_m() + 2
	var cx := floori(oc.x)
	var cz := floori(oc.y)
	var out: Array = []
	for z in range((cz - reach) >> 4, ((cz + reach) >> 4) + 1):
		for x in range((cx - reach) >> 4, ((cx + reach) >> 4) + 1):
			if w.in_map_column(x, z):
				out.append(Vector2i(x, z))
	return out


## The carving of outcrop `i` of region r, at `oc`, if it has a face: added
## to the world's sites. Its columns are filled already (or are filled here,
## one by one).
static func place_one(w: VoxelWorld, r: Vector2i, oc: Vector2, i: int) -> void:
	place_some(w, r, oc, i, {}, -1)


## The same over frames: searches for about `budget_us` (all of it when
## < 0) and returns true once the outcrop is done, with its carving added if
## it has a face. `st` keeps the search between calls.
static func place_some(w: VoxelWorld, r: Vector2i, oc: Vector2, i: int, st: Dictionary, budget_us: int) -> bool:
	if not wants(w, r, i):
		return true
	var got = find_face_some(w, oc, search_m(), st, budget_us)
	if got == null:
		return false
	var f: Dictionary = got
	if f.is_empty():
		return true
	var ms := motifs()
	var first := r == Vector2i.ZERO
	var rk := r.x * 131 + r.y * 17
	var k := i if first and i < 4 else int(WorldGenerator.hash3(i, 5, rk, w.world_seed + SALT) * ms.size())
	f["motif"] = str(ms[k % ms.size()]["id"])
	f["style"] = STYLES[i % 2] if first and i < 4 else STYLES[int(WorldGenerator.hash3(i, 7, rk, w.world_seed + SALT) * 2.0) % 2]
	var out: Array = sites_of(w).duplicate()
	out.append(f)
	w.set_meta(META, out)
	return true


## The nearest bare limestone face, 2 blocks wide and 2 high with open air in
## front, searched ring by ring outward from `c` (x, z). {} if none.
static func find_face(w: VoxelWorld, c: Vector2, search_m: int) -> Dictionary:
	return find_face_some(w, c, search_m, {}, -1)


## The same search, for about `budget_us` of this frame (a whole search that
## finds nothing held a frame ~130 ms; the frame hitches pass, 2026-12-19):
## null while there is more to search (call again with the same `st`, which
## keeps the place), else the face or {}. `budget_us` < 0 searches it all.
static func find_face_some(w: VoxelWorld, c: Vector2, search_m: int, st: Dictionary, budget_us: int) -> Variant:
	var cx := floori(c.x)
	var cz := floori(c.y)
	if not st.has("tops"):
		st["tops"] = {}
		st["r"] = 2
		st["t"] = -2
	var tops: Dictionary = st["tops"]
	var r: int = st["r"]
	var t: int = st["t"]
	var t0 := Time.get_ticks_usec()
	while r <= search_m:
		while t < r:
			for p: Vector2i in [Vector2i(cx + t, cz - r), Vector2i(cx + r, cz + t), Vector2i(cx - t, cz + r), Vector2i(cx - r, cz - t)]:
				for d in DIRS:
					var f := _face_at(w, p, d, tops)
					if not f.is_empty():
						return f
			t += 1
			if budget_us >= 0 and (t & 3) == 0 and Time.get_ticks_usec() - t0 >= budget_us:
				st["r"] = r
				st["t"] = t
				return null
		r += 1
		t = -r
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


## True while the drawing's rock is still there: limestone for a carving,
## the rock each block was generated as for a cave painting ("rock").
static func intact(w: VoxelWorld, s: Dictionary) -> bool:
	var rock: Array = s.get("rock", [])
	var bs := blocks(s)
	for i in bs.size():
		var b := bs[i]
		var want: int = int(rock[i]) if i < rock.size() else VoxelDefs.LIMESTONE
		if not w.in_bounds_block(b.x, b.y, b.z) or w.get_block(b.x, b.y, b.z) != want:
			return false
	return true


## True when the carving's blocks can't have changed since it was found:
## its chunk columns aren't filled (far terrain no one has touched is
## dropped, VoxelWorld.unload_far, and a column a player changed is kept).
## Lets a check of every site skip the far ones without filling them.
static func untouched(w: VoxelWorld, s: Dictionary) -> bool:
	var b: Vector3i = s["base"]
	var r: Vector3i = b + Vector3i(s["right"])
	return not w.filled.has(Vector2i(b.x >> 4, b.z >> 4)) and not w.filled.has(Vector2i(r.x >> 4, r.z >> 4))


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
			var said := str(cfg().get("found", "You copy the drawing on the rock into your journal."))
			if str(s.get("style", "")) == "cave":
				said = str(CaveCamps.cfg().get("found", said))
			a.feedback.emit(pid, said)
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
	for m in all_motifs():
		var id := str(m["id"])
		if not Journal.has(a, pid, "carving:" + id):
			continue
		out += "\n[b]%s[/b]\n[center][img=%d]%s[/img][/center]\n%s %s\n" % [str(m["title"]), GuideBook.IMAGE_WIDTH, sketch_path(id),
			str(m["tells"]), GuideBook.link(str(m["page"]), "See " + GuideBook.title(str(m["page"])).to_lower() + ".")]
	return out
