class_name OldSites
extends RefCounted
## Old work sites that teach a technique (decided by Block, question 2212,
## 2026-12-22: all four kinds). World generation leaves a few places where
## earlier people did a job, each showing a later step of the copper path:
##   charcoal_mound: a fallen-in charcoal clamp, a ring of slumped earth round
##                   a burnt hollow with charcoal and ash left in it (charcoal);
##   adit:           a short fire-set tunnel cut into a rocky hillside, its
##                   cold fire at the mouth, a broken antler pick inside (mining);
##   slag_heap:      a dark heap of rubble by a smelting hearth, with potsherds
##                   of broken crucibles and charcoal (smelting);
##   kiln_ring:      the first courses of an updraft kiln still standing on its
##                   pit, with fallen bricks and failed pots round it (kiln).
## Walking up to one writes a line in the journal that says what was done
## here, with a link to the guide page that tells how (`step`, from
## Journal.step), like the camps and the rock drawings.
##
## WorldGenerator calls `place_region` as it finishes each region (after the
## camps): per kind, one roll from the seed against "chance", then up to
## "tries" places searched on the generator's column data (no chunk is
## filled). A site holds its standing blocks as a list (`blocks`: a mound's
## earth, a heap's rubble, an adit's air), which VoxelWorld lays with `stamp`
## as each chunk column fills (generator output, not a player edit); what lies
## about is generated entities with the region's. Sites are in the world's
## meta (not saved: the same seed finds them again). Numbers, loot and texts in
## data/discovery.json "old_sites"; the design is docs/design/old-work-sites.md.

const SALT := 6143
const META := "old_site_list"
const COLS_META := "old_site_cols"
const KINDS: Array[String] = ["charcoal_mound", "adit", "slag_heap", "kiln_ring"]
const DIRS: Array[Vector3i] = [Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(-1, 0, 0), Vector3i(0, 0, -1)]


static func cfg() -> Dictionary:
	return GameData.discovery().get("old_sites", {})


static func kind_cfg(kind: String) -> Dictionary:
	return (cfg().get("kinds", {}) as Dictionary).get(kind, {})


## [{"kind", "pos": Vector3 where the site is centred (the mouth of an adit),
## "fwd": Vector3i (into the hill for an adit), "y0": the block level it
## stands at, "blocks": [[Vector3i, block name]], "depth"}], set by `place_region`.
static func sites_of(w: VoxelWorld) -> Array:
	return w.get_meta(META, [])


static func reset(w: VoxelWorld) -> void:
	w.set_meta(META, [])
	w.set_meta(COLS_META, {})


# --- placing a region's sites --------------------------------------------------

## Region r's old work sites: find them among the region's `trees`, add them to
## the world's sites and return their entities.
static func place_region(gen: WorldGenerator, r: Vector2i, trees: Array) -> Array:
	var c := cfg()
	if c.is_empty():
		return []
	var w := gen.world
	var all: Array = sites_of(w)
	var mine: Array = []   # this region's own, the only ones a new site keeps clear of
	var out: Array = []
	var added := 0
	for ki in KINDS.size():
		var kind := KINDS[ki]
		var kc := kind_cfg(kind)
		if kc.is_empty() or WorldGenerator.hash3(r.x, r.y, 40 + ki, gen.seed + SALT) >= float(kc.get("chance", 0.0)):
			continue
		var k := (r.x * 131 + r.y * 7919) * 8 + ki
		var s: Dictionary
		if kind == "adit":
			s = _find_adit(gen, r, mine, kc, k)
		else:
			s = _find_open(gen, r, trees, mine, kind, kc, k)
		if s.is_empty():
			continue
		s["k"] = k
		out.append_array(_entities(gen, s, kc, k))
		mine.append(s)
		all.append(s)
		_index(w, all.size() - 1, s)
		added += 1
	if added > 0:
		w.set_meta(META, all)
	return out


## Note the chunk columns a site's blocks reach, for `stamp`.
static func _index(w: VoxelWorld, i: int, s: Dictionary) -> void:
	var m: Dictionary = w.get_meta(COLS_META) if w.has_meta(COLS_META) else {}
	for pair in s["blocks"]:
		var b: Vector3i = pair[0]
		var cc := Vector2i(b.x >> 4, b.z >> 4)
		if not m.has(cc):
			m[cc] = []
		if not (m[cc] as Array).has(i):
			(m[cc] as Array).append(i)
	w.set_meta(COLS_META, m)


## A salt for the rolls that choose among sites: the world seed and the site.
static func _roll(gen: WorldGenerator, k: int, a: int, b: int) -> float:
	return WorldGenerator.hash3(k, a, b, gen.seed + SALT)


static func _too_close(gen: WorldGenerator, r: Vector2i, mine: Array, g: Vector3) -> bool:
	# Only this region's own sites and camps count, so a region comes out the
	# same whichever regions were made before it.
	var spacing := float(cfg().get("spacing_m", 70.0))
	var camp_m := float(cfg().get("camp_m", 25.0))
	for s in mine:
		if (s["pos"] as Vector3).distance_to(g) < spacing:
			return true
	for s in Camps.sites_of(gen.world):
		var cp: Vector3 = s["pos"]
		if Vector2i(floori(cp.x / WorldGenerator.REGION), floori(cp.z / WorldGenerator.REGION)) == r and cp.distance_to(g) < camp_m:
			return true
	return false


## An open-ground site (a mound, a heap, a kiln ring): nearly flat grass or
## dirt of one level over its footprint, not far from water and not on its
## bank, clear of trees and other sites. The first of "tries" places the
## region's seed gives that fits.
static func _find_open(gen: WorldGenerator, r: Vector2i, trees: Array, all: Array, kind: String, kc: Dictionary, k: int) -> Dictionary:
	var w := gen.world
	var x0 := r.x * WorldGenerator.REGION
	var z0 := r.y * WorldGenerator.REGION
	var span_x := mini(WorldGenerator.REGION, w.size_blocks.x - x0) - 40
	var span_z := mini(WorldGenerator.REGION, w.size_blocks.z - z0) - 40
	if span_x <= 0 or span_z <= 0:
		return {}
	for t in int(cfg().get("tries", 40)):
		var x := x0 + 20 + int(_roll(gen, k, 1, t) * span_x)
		var z := z0 + 20 + int(_roll(gen, k, 2, t) * span_z)
		var s := _open_site(gen, r, trees, all, kind, kc, x, z, k)
		if not s.is_empty():
			return s
	return {}


static func _open_site(gen: WorldGenerator, r: Vector2i, trees: Array, all: Array, kind: String, kc: Dictionary, x: int, z: int, k: int) -> Dictionary:
	if not gen._inside(x, z, 12):
		return {}
	var fw: Array = kc.get("from_water_m", [8.0, 90.0])
	var wd := gen._wdist(x, z)
	if wd < float(fw[0]) or wd > float(fw[1]):
		return {}
	var y := gen._surface(x, z)
	var rad := int(kc.get("radius", 3))
	# One level over the footprint, open air above it.
	for dz in range(-rad, rad + 1):
		for dx in range(-rad, rad + 1):
			if gen._surface(x + dx, z + dz) != y:
				return {}
	var top := gen.gen_ground(x, y, z)
	if top != VoxelDefs.GRASS and top != VoxelDefs.DIRT:
		return {}
	var g := gen._ground(x, z)
	if g == Vector3.INF or _too_close(gen, r, all, g):
		return {}
	for dz in range(-rad, rad + 1):
		for dx in range(-rad, rad + 1):
			if gen.gen_block(x + dx, y + 1, z + dz) != VoxelDefs.AIR:
				return {}
	if GenPlacement._near_trees(gen, trees, g, float(kc.get("tree_clear_m", 4.0)), false) > 0:
		return {}
	var fwd: Vector3i = DIRS[int(_roll(gen, k, 3, x) * 4.0) % 4]
	var s := {"kind": kind, "pos": g, "fwd": fwd, "y0": y + 1, "blocks": []}
	s["blocks"] = _open_blocks(gen, s, kc, k)
	return s


## The standing blocks of an open-ground site.
static func _open_blocks(gen: WorldGenerator, s: Dictionary, kc: Dictionary, k: int) -> Array:
	var g: Vector3 = s["pos"]
	var cx := floori(g.x)
	var cz := floori(g.z)
	var y0: int = s["y0"]
	var out: Array = []
	match str(s["kind"]):
		"charcoal_mound":
			# A ring of slumped earth round the burnt hollow, with gaps where
			# it has washed away.
			var lo := float(kc.get("ring_m", [1.8, 2.7])[0])
			var hi := float(kc.get("ring_m", [1.8, 2.7])[1])
			for dz in range(-3, 4):
				for dx in range(-3, 4):
					var d := Vector2(dx, dz).length()
					if d < lo or d > hi or _roll(gen, k, 10 + dx, dz) < float(kc.get("gap", 0.25)):
						continue
					out.append([Vector3i(cx + dx, y0, cz + dz), str(kc.get("earth", "dirt"))])
		"slag_heap":
			# A low heap of dark rubble: two blocks high in the middle.
			var rock := str(kc.get("rubble", "basalt_rubble"))
			for dz in range(-2, 3):
				for dx in range(-2, 3):
					var d := Vector2(dx, dz).length()
					if d > 1.6 or _roll(gen, k, 20 + dx, dz) < 0.15:
						continue
					out.append([Vector3i(cx + dx, y0, cz + dz), rock])
					if d < 0.8 or (d < 1.5 and _roll(gen, k, 30 + dx, dz) < 0.35):
						out.append([Vector3i(cx + dx, y0 + 1, cz + dz), rock])
	return out


## A fire-set adit: a tunnel cut into a hillside of rock. The search starts at
## one of the region's rock outcrops (picked from the seed) and goes ring by
## ring outward for a column whose neighbour rises to a rock face, and takes
## the first with a tunnel cut cleanly into it. {} when none.
static func _find_adit(gen: WorldGenerator, r: Vector2i, all: Array, kc: Dictionary, k: int) -> Dictionary:
	var oc := gen._outcrops_of(r)
	if oc.is_empty():
		return {}
	var o0 := int(_roll(gen, k, 4, 0) * oc.size())
	for oi in oc.size():
		var c := oc[(o0 + oi) % oc.size()]
		var cx := floori(c.x)
		var cz := floori(c.y)
		for rr in range(2, int(kc.get("search_m", 22)) + 1):
			for t in range(-rr, rr):
				for p: Vector2i in [Vector2i(cx + t, cz - rr), Vector2i(cx + rr, cz + t), Vector2i(cx - t, cz + rr), Vector2i(cx - rr, cz - t)]:
					var hp := gen._surface(p.x, p.y)
					for d in DIRS:
						if gen._surface(p.x + d.x, p.y + d.z) < hp + 2:
							continue
						var s := _adit_at(gen, r, all, kc, p, hp, d, k)
						if not s.is_empty():
							return s
	return {}


static func _adit_at(gen: WorldGenerator, r: Vector2i, all: Array, kc: Dictionary, p: Vector2i, hp: int, d: Vector3i, k: int) -> Dictionary:
	if not gen._inside(p.x, p.y, 14) or gen._wdist(p.x, p.y) < 4.0:
		return {}
	var y0 := hp + 1
	var g := gen._ground(p.x, p.y)
	if g == Vector3.INF or gen.gen_is_half(p.x, hp, p.y) or gen.gen_block(p.x, y0 + 1, p.y) != VoxelDefs.AIR:
		return {}
	if _too_close(gen, r, all, g):
		return {}
	var depth := int(kc.get("depth", 5))
	var cells: Array = []
	for i in range(1, depth + 1):
		var cx := p.x + d.x * i
		var cz := p.y + d.z * i
		if gen._surface(cx, cz) < y0 + 2:
			break
		var ok := true
		for yy in [y0, y0 + 1]:
			var b := gen.gen_block(cx, yy, cz)
			# Solid and dry; deeper than the first block it is rock.
			if b == VoxelDefs.AIR or b == VoxelDefs.WATER or (i >= 2 and not Caves.is_rock(gen, b)):
				ok = false
		if not ok:
			break
		cells.append(Vector3i(cx, y0, cz))
	if cells.size() < int(kc.get("min_depth", 3)):
		return {}
	var blocks: Array = []
	for cell: Vector3i in cells:
		blocks.append([cell, "air"])
		blocks.append([cell + Vector3i.UP, "air"])
	return {"kind": "adit", "pos": g, "fwd": d, "y0": y0, "depth": cells.size(), "blocks": blocks}


# --- standing blocks -----------------------------------------------------------

## Lay the sites' blocks reaching into chunk columns `cols` (all when empty), as
## generator output: earth heaped, rubble tipped, a tunnel cut. Called by
## VoxelWorld as each chunk column fills.
static func stamp(w: VoxelWorld, cols: Array = []) -> void:
	if not w.has_meta(META):
		return
	var all := sites_of(w)
	var which: Array = []
	if cols.is_empty():
		which = range(all.size())
	else:
		var m: Dictionary = w.get_meta(COLS_META) if w.has_meta(COLS_META) else {}
		for cc in cols:
			for i in m.get(cc, []):
				if not which.has(i):
					which.append(i)
	for i in which:
		var s: Dictionary = all[int(i)]
		var y0: int = s["y0"]
		for pair in s["blocks"]:
			var b: Vector3i = pair[0]
			if not cols.is_empty() and not cols.has(Vector2i(b.x >> 4, b.z >> 4)):
				continue
			if not w.in_bounds_block(b.x, b.y, b.z):
				continue
			var cur := w.get_block(b.x, b.y, b.z)
			var name := str(pair[1])
			if name == "air":
				if cur == VoxelDefs.AIR or cur == VoxelDefs.WATER:
					continue
				w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
			else:
				if cur != VoxelDefs.AIR:
					continue
				# The ground a heap stands on is levelled: a half-height block under
				# it is filled up to its whole block.
				if b.y == y0 and w.is_half_block(b.x, b.y - 1, b.z):
					w.set_block(b.x, b.y - 1, b.z, w.ground_block(b.x, b.y - 1, b.z))
					w.chunk_at(Vector3i(b.x >> 4, (b.y - 1) >> 4, b.z >> 4)).modified = false
				w.set_block(b.x, b.y, b.z, BlockRegistry.state_of(name))
			# Generator output, not a player edit.
			w.chunk_at(Vector3i(b.x >> 4, b.y >> 4, b.z >> 4)).modified = false


# --- what lies about -----------------------------------------------------------

## A site's entities: its loot (data/discovery.json "old_sites" "kinds" ->
## "loot"; an entry with "chance" lies there only sometimes, "at" names a place
## in an adit), and a cold fire pit where the kind has one.
static func _entities(gen: WorldGenerator, s: Dictionary, kc: Dictionary, k: int) -> Array:
	var out: Array = []
	var g: Vector3 = s["pos"]
	var kind := str(s["kind"])
	var y0: int = s["y0"]
	var taken := {}
	for pair in s["blocks"]:
		taken[Vector2i((pair[0] as Vector3i).x, (pair[0] as Vector3i).z)] = true
	var fwd := Vector3(s["fwd"])
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	# The cold fire.
	match kind:
		"kiln_ring":
			var kiln := Fires.make_fire(g)
			kiln["ash"] = float(kc.get("ash", 0.8))
			kiln["kiln"] = {"bricks": int(kc.get("bricks", 4)), "seal": 0, "chamber": [], "fired_n": int(kc.get("fired_n", 1))}
			out.append(kiln)
		"slag_heap":
			var at := _at(gen, g + right * float(kc.get("hearth_m", 3.2)))
			var pit := Fires.make_fire(at)
			pit["ash"] = float(kc.get("ash", 1.0))
			out.append(pit)
		"adit":
			var q := Vector2i(floori(g.x), floori(g.z))
			var mouth := Vector3(g)
			var back := Vector2i(q.x - (s["fwd"] as Vector3i).x, q.y - (s["fwd"] as Vector3i).z)
			if gen._surface(back.x, back.y) == y0 - 1 and gen._ground(back.x, back.y) != Vector3.INF:
				mouth = gen._ground(back.x, back.y)
			var pit2 := Fires.make_fire(mouth)
			pit2["ash"] = float(kc.get("ash", 0.8))
			pit2["char"] = float(kc.get("char", 0.0))
			out.append(pit2)
	# The loot, on free ground round the site (or in the tunnel).
	var free: Array = []
	if kind != "adit":
		var rad := int(kc.get("radius", 3))
		var cx := floori(g.x)
		var cz := floori(g.z)
		for dz in range(-rad, rad + 1):
			for dx in range(-rad, rad + 1):
				var key := Vector2i(cx + dx, cz + dz)
				if taken.has(key) or Vector2(dx, dz).length() < 0.9:
					continue
				free.append(Vector3(cx + dx + 0.5, float(y0), cz + dz + 0.5))
		free.sort_custom(func(u: Vector3, v: Vector3) -> bool:
			return Vector2(u.x - g.x, u.z - g.z).length() + _roll(gen, k, 50, int(u.x) * 31 + int(u.z)) * 1.5 \
				< Vector2(v.x - g.x, v.z - g.z).length() + _roll(gen, k, 50, int(v.x) * 31 + int(v.z)) * 1.5)
	var cells: Array = []
	if kind == "adit":
		for pair in s["blocks"]:
			if (pair[1] as String) == "air" and (pair[0] as Vector3i).y == y0:
				cells.append(pair[0])
	var i := 0
	for d: Dictionary in kc.get("loot", []):
		i += 1
		if d.has("chance") and _roll(gen, k, 60, i) >= float(d["chance"]):
			continue
		var st := Camps._loot(d)
		if kind == "adit":
			if cells.is_empty():
				break
			var cell: Vector3i = cells[cells.size() - 1] if str(d.get("at", "end")) == "end" else cells[mini(cells.size() - 1, maxi(0, cells.size() / 2 - 1))]
			var jx := _roll(gen, k, 61, i) * 0.4 - 0.2
			var jz := _roll(gen, k, 62, i) * 0.4 - 0.2
			out.append(WorldGenerator._item(st, Vector3(cell.x + 0.5 + jx, float(y0), cell.z + 0.5 + jz)))
		else:
			if free.is_empty():
				break
			var spot: Vector3 = free[(i - 1) % free.size()]
			var jx2 := _roll(gen, k, 61, i) * 0.4 - 0.2
			var jz2 := _roll(gen, k, 62, i) * 0.4 - 0.2
			out.append(WorldGenerator._item(st, _at(gen, spot + Vector3(jx2, 0.0, jz2))))
	return out


## The ground at `p` (a point on open ground), or `p` itself.
static func _at(gen: WorldGenerator, p: Vector3) -> Vector3:
	return Camps._at(gen, p)


# --- the journal ---------------------------------------------------------------

## Called from Journal.step: walking up to an old work site notes it (once per
## kind) and says what was done there, and every map you carry that covers it
## marks it (Block, question 3401: one sign per site, on each map once, so a
## map carried there later marks it then).
static func step(a: GameAuthority, pid: int) -> void:
	var pos: Vector3 = a.players[pid]["pos"]
	var near := float(cfg().get("find_m", 7.0))
	for s in sites_of(a.world):
		var g: Vector3 = s["pos"]
		if Vector2(g.x - pos.x, g.z - pos.z).length() > near or absf(g.y - pos.y) > 8.0:
			continue
		var kind := str(s["kind"])
		if Journal.note(a, pid, "old_site:" + kind):
			a.feedback.emit(pid, str(kind_cfg(kind).get("found", "")))
		var name := map_name(kind)
		var marked := Maps.mark_place(a, pid, site_key(s), g, str(cfg().get("map_sign", "old_site")), name)
		if not marked.is_empty():
			a.feedback.emit(pid, str(cfg().get("map_marked", "You mark the %s on your %s.")) % [name.to_lower(), " and ".join(marked)])


## The name an old work site's sign carries on a map ("Old charcoal mound").
static func map_name(kind: String) -> String:
	return str(kind_cfg(kind).get("map_name", kind.capitalize()))


## A site's own key on maps: where it stands, so the same site is one sign.
static func site_key(s: Dictionary) -> String:
	var g: Vector3 = s["pos"]
	return "old_site:%d,%d" % [floori(g.x), floori(g.z)]


## The journal line for an old work site's key ("old_site:KIND"), with a link
## to the guide page about the step.
static func journal_text(kind: String) -> String:
	var kc := kind_cfg(kind)
	if kc.is_empty():
		return kind
	var page := str(kc.get("page", ""))
	var text := str(kc.get("note", kind))
	return text if page == "" else "%s (%s)" % [text, GuideBook.link(page, str(kc.get("link", "how it is done")))]
