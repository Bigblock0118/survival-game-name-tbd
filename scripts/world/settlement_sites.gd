class_name SettlementSites
extends RefCounted
## Where the Stone Age bands camp (settlements, first test version; Block,
## 2026-12-23: "a simple test version of settlements for the Stone Age into
## copper"; design in docs/design/settlements.md). World generation finds at
## most one band camp per region as it makes the region (`place_region`,
## after the old camps): a fire pit with two whole lean-tos facing each other
## across it, beside water. The first lies a short walk from the spawn so a
## new player can find it. Their people, stores and trade are Settlements'.
##
## Sites live in the world's meta (`sites_of`) like the old camps', from the
## world seed and the terrain, so every player and every save agrees; the
## lean-tos are stamped by VoxelWorld once the chunks are filled (`stamp`),
## each piece keeping its item like a placed piece, so they can be taken down
## and reused like any camp's. Numbers in data/trade.json "sites".

const SALT := 9241
const META := "band_sites"
## The lean-tos of every band camp, in Camps' site form, for stamping by
## chunk column (Camps._sites_near).
const LEAN_META := "band_lean_tos"
const LEAN_COL_META := "band_lean_to_cols"


static func cfg() -> Dictionary:
	return Settlements.data().get("sites", {})


## The band camp sites of `world`: [{"id": "rx,rz,i", "pos": Vector3 ground
## point at the fire, "fwd": Vector3i toward the first lean-to, "first": bool}].
static func sites_of(world: VoxelWorld) -> Array:
	return world.get_meta(META, [])


## The site with id `sid`, or {}.
static func site(world: VoxelWorld, sid: String) -> Dictionary:
	for s in sites_of(world):
		if str(s["id"]) == sid:
			return s
	return {}


## Region r's band camp (if it has one): added to the world's sites, its
## fire pit returned as the region's generated entity (placed last, after the
## old camps and cave camps, by WorldGenerator._finish_job).
static func place_region(gen: WorldGenerator, r: Vector2i, trees: Array) -> Array:
	var found := find_region(gen, r, trees)
	if found.is_empty():
		return []
	var all: Array = gen.world.get_meta(META, [])
	all.append_array(found)
	gen.world.set_meta(META, all)
	var leans: Array = gen.world.get_meta(LEAN_META, [])
	var out: Array = []
	for s in found:
		leans.append_array(lean_tos(s))
		var pit := Fires.make_fire(s["pos"])
		pit["ash"] = 0.3
		pit["band"] = str(s["id"])   # the band keeps it burning while its people are out (Block, question 3423)
		out.append(pit)
	gen.world.set_meta(LEAN_META, leans)
	return out


## The two lean-tos of a band camp, as Camps sites (whole, with their beds).
static func lean_tos(s: Dictionary) -> Array:
	var f: Vector3i = s["fwd"]
	return [{"pos": s["pos"], "fwd": f, "parts": ["lean_to"]}, {"pos": s["pos"], "fwd": -f, "parts": ["lean_to"]}]


## The band camps of region r: at most per_region, each with its chance;
## the start region's first one is placed first_m from the first old camp.
static func find_region(gen: WorldGenerator, r: Vector2i, trees: Array) -> Array:
	var c := cfg()
	if c.is_empty():
		return []
	var sd: int = gen.seed + SALT
	var rk := r.x * 1013 + r.y * 919
	var out: Array = []
	# Only this region's old camps and old work sites count, so a region comes
	# out the same whichever regions were made before it.
	var others: Array = _in_region(Camps.sites_of(gen.world), r) + _in_region(OldSites.sites_of(gen.world), r) + _in_region(Ruins.sites_of(gen.world), r) + _in_region(TinCamps.sites_of(gen.world), r)
	var tries := int(c.get("tries", 80))
	var count := int(c.get("per_region", 1))
	for i in count:
		var first := r == Vector2i.ZERO and i == 0
		if not first and WorldGenerator.hash3(i, 1, rk, sd) >= float(c.get("chance", 1.0)):
			continue
		for k in tries:
			var x: float
			var z: float
			if first:
				# A short walk from the first old camp, so the old bark map
				# found there reaches it (Block, question 3420).
				var near := _first_anchor(gen, c)
				var fm: Array = c.get("first_m", [150, 240])
				var ang := WorldGenerator.hash3(k, 2, i, sd) * TAU
				var dist := lerpf(float(fm[0]), float(fm[1]), WorldGenerator.hash3(k, 3, i, sd))
				x = near.x + cos(ang) * dist
				z = near.y + sin(ang) * dist
			else:
				var x0 := r.x * Camps.REGION_M
				var z0 := r.y * Camps.REGION_M
				x = x0 + 24.0 + WorldGenerator.hash3(k, 4, rk + i, sd) * (Camps.REGION_M - 48)
				z = z0 + 24.0 + WorldGenerator.hash3(k, 5, rk + i, sd) * (Camps.REGION_M - 48)
			# Inside this region, so its trees are the ones checked and its
			# columns are the ones being made.
			if x < r.x * Camps.REGION_M + 12 or x > (r.x + 1) * Camps.REGION_M - 12 \
					or z < r.y * Camps.REGION_M + 12 or z > (r.y + 1) * Camps.REGION_M - 12:
				continue
			var s := _site(gen, trees, others + out, x, z, k * 31 + i + rk * 64)
			if s.is_empty():
				continue
			s["id"] = "%d,%d,%d" % [r.x, r.y, i]
			s["first"] = first
			out.append(s)
			break
	return out


## Where the first band camp is measured from: the first old camp (whose bark
## map marks the band), or first_near when the world has none.
static func _first_anchor(gen: WorldGenerator, c: Dictionary) -> Vector2:
	for s in _in_region(Camps.sites_of(gen.world), Vector2i.ZERO):   # made with region 0, before its band
		if bool(s.get("first", false)):
			return Vector2((s["pos"] as Vector3).x, (s["pos"] as Vector3).z)
	var near: Array = c.get("first_near", [108, 128])
	return Vector2(float(near[0]), float(near[1]))


## The band camp nearest to p (in the ground plane) within max_m, or {}.
static func nearest(world: VoxelWorld, p: Vector3, max_m := INF) -> Dictionary:
	var best := {}
	var bd := max_m
	for s in sites_of(world):
		var g: Vector3 = s["pos"]
		var d := Vector2(g.x - p.x, g.z - p.z).length()
		if d <= bd:
			bd = d
			best = s
	return best


## The block positions of a band camp's lean-tos (their pieces and beds), for
## telling a theft (Settlements.took_piece) and putting the camp right.
static func piece_blocks(s: Dictionary) -> Array:
	var out: Array = []
	for lean in lean_tos(s):
		for piece in Camps.whole_blocks(lean):
			out.append(piece[0])
		var bed := Camps.bed_block(lean)
		out.append(bed)
		out.append(bed + (lean["fwd"] as Vector3i))   # a bed is two blocks long
	return out


static func _in_region(sites: Array, r: Vector2i) -> Array:
	var out: Array = []
	for s in sites:
		var p: Vector3 = s["pos"]
		if Vector2i(floori(p.x / Camps.REGION_M), floori(p.z / Camps.REGION_M)) == r:
			out.append(s)
	return out


## A band camp at (x, z), or {}: an old camp's site (open, flat grass or
## dirt near water, clear of trees) kept spacing_m from other camps, with
## room for a lean-to on both sides of the fire.
static func _site(gen: WorldGenerator, trees: Array, others: Array, x: float, z: float, k: int) -> Dictionary:
	var spacing := float(cfg().get("spacing_m", 110.0))
	for o in others:
		var op: Vector3 = o["pos"]
		if Vector2(op.x - x, op.z - z).length() < spacing:
			return {}
	var s := Camps._site(gen, trees, [], x, z, k)
	if s.is_empty():
		return {}
	var back := {"pos": s["pos"], "fwd": -(s["fwd"] as Vector3i), "parts": []}
	if not Camps.lean_to_fits(gen, trees, back):
		return {}
	return {"pos": s["pos"], "fwd": s["fwd"]}


## Lay the band camps' lean-tos in chunk columns `cols` (all when empty),
## after the chunks are filled (VoxelWorld._finish_fill), as Camps.stamp does.
static func stamp(w: VoxelWorld, cols: Array = []) -> void:
	if not w.has_meta(LEAN_META):
		return
	var kinds: Dictionary = Camps.cfg().get("lean_to_pieces", {})
	for s in Camps._sites_near(w, cols, LEAN_META, LEAN_COL_META):
		Camps.stamp_lean_to(w, s, cols, kinds)


## Spots round the fire where the band's people work and rest: the fire, in
## front of each lean-to, and a few steps out toward the open sides.
static func work_spots(s: Dictionary) -> Array:
	var g: Vector3 = s["pos"]
	var f := Vector3(s["fwd"])
	var r := Vector3(-f.z, 0, f.x)
	return [g + r * 1.4, g - r * 1.4, g + f * 1.6 + r * 0.4, g - f * 1.6 - r * 0.4, g + r * 3.0 + f * 3.0, g - r * 3.0 - f * 3.0]
