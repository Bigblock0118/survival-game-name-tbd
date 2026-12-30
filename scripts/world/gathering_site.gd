class_name GatheringSite
extends RefCounted
## Where the autumn gathering meets (Block, 2026-12-29; AutumnGathering): one flat,
## open place in each world, from_m from where a new game starts.
##
## It is worked out from the seed and the terrain alone and changes nothing the
## generator makes, so saves made before it keep working and every machine finds
## the same place. The land there usually isn't made yet, so single columns are
## sampled (`WorldGenerator._sample_column`) without being kept. That takes a
## moment the first time: the world start does it behind the loading screen.
## Numbers in data/trade.json "autumn_gathering".

const SALT := 9262
const META := "gathering_site"
## Blocks round the fire whose ground is levelled and cleared.
const CLEAR := 8
## The shelters stand out from the fire this many blocks before their own
## LEAN_FRONT, and the standing stone this many each way on one diagonal.
const SHELTER_OUT := 3
const STONE_OUT := 4
const STONE_UP := 4
## Metres round the middle that must be level: room for the fire, the stone and
## the shelters.
const FLAT_M := [4.0, 8.0, 12.0]
## How near water may come: its ground stays dry.
const DRY_M := 14.0


## {"pos": the ground point at the fire, "fwd": Vector3i}, or {} when this
## world has no room for it (or no generator, as a hand-built test world), or
## for now while a region is being made in the background: its workers read the
## caches the search adds to, so it waits for the next look.
static func of(w: VoxelWorld) -> Dictionary:
	if w == null or w.gen == null or AutumnGathering.cfg().is_empty():
		return {}
	if not w.has_meta(META):
		if w.gen.job_region() != null:
			return {}
		w.set_meta(META, find(w.gen))
	return w.get_meta(META)


static func find(gen: WorldGenerator) -> Dictionary:
	var c := AutumnGathering.cfg()
	var near: Array = SettlementSites.cfg().get("first_near", [108, 128])
	var from := Vector2(float(near[0]), float(near[1]))
	var band: Array = c.get("from_m", [800, 1500])
	var turn := WorldGenerator.hash3(1, 0, 0, gen.seed + SALT) * TAU
	var tries := int(c.get("tries", 400))
	var cols := {}
	# Round the start in steps, a few distances on each bearing, so the columns
	# sampled (and the water laid out for them) stay close together.
	for k in tries:
		var ang := turn + float(k / 8) * 0.31
		var dist := lerpf(float(band[0]), float(band[1]), WorldGenerator.hash3(k, 1, 0, gen.seed + SALT))
		var x := floori(from.x + cos(ang) * dist)
		var z := floori(from.y + sin(ang) * dist)
		var y := _level_at(gen, cols, x, z)
		if y == -INF:
			continue
		var fwds := [Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(-1, 0, 0), Vector3i(0, 0, -1)]
		var fwd: Vector3i = fwds[int(WorldGenerator.hash3(k, 2, 0, gen.seed + SALT) * 4.0) % 4]
		return {"pos": Vector3(x + 0.5, y, z + 0.5), "fwd": fwd}
	return {}


## The ground's level at (x, z) when the place round it is level, dry grass or
## earth, else -INF.
static func _level_at(gen: WorldGenerator, cols: Dictionary, x: int, z: int) -> float:
	if not gen._inside(x, z, 40):
		return -INF
	var mid := _column(gen, cols, x, z)
	var i := (x & 15) + (z & 15) * 16
	if (mid["water_dist"] as PackedFloat32Array)[i] < DRY_M:
		return -INF
	var top: int = (mid["grounds"] as PackedInt32Array)[i * 3]
	if top < gen._half_base.size() and gen._half_base[top] != 0:
		top = gen._half_base[top]
	if top != VoxelDefs.GRASS and top != VoxelDefs.DIRT:
		return -INF
	var y: int = (mid["heights"] as PackedInt32Array)[i]
	for r: float in FLAT_M:
		for k in 8:
			var a := TAU * float(k) / 8.0
			var px := x + roundi(cos(a) * r)
			var pz := z + roundi(sin(a) * r)
			var col := _column(gen, cols, px, pz)
			if absi((col["heights"] as PackedInt32Array)[(px & 15) + (pz & 15) * 16] - y) > 1:
				return -INF
	return y + 1.0   # the middle block's top, filled out when the ground is levelled


static func _column(gen: WorldGenerator, cols: Dictionary, x: int, z: int) -> Dictionary:
	var cc := Vector2i(x >> 4, z >> 4)
	if not cols.has(cc):
		gen._ensure_nets(WorldGenerator.region_of_column(cc), 2)
		var res := {}
		gen._sample_column(cc.x, cc.y, res)
		cols[cc] = res
	return cols[cc]


# --- putting it up ------------------------------------------------------------------

## True once the land under the whole site is made.
static func ready(w: VoxelWorld, pos: Vector3) -> bool:
	for cz in range((floori(pos.z) - 12) >> 4, ((floori(pos.z) + 12) >> 4) + 1):
		for cx in range((floori(pos.x) - 12) >> 4, ((floori(pos.x) + 12) >> 4) + 1):
			if not w.filled.has(Vector2i(cx, cz)):
				return false
	return true


## The ground levelled and cleared, the standing stone raised, four lean-tos
## round one fire (host). What players have built there stays.
static func build(a: GameAuthority, rec: Dictionary, at: Dictionary) -> void:
	var w := a.world
	var pos: Vector3 = at["pos"]
	var mid := _cell(pos)
	var grass := BlockRegistry.state_of("grass")
	var earth := BlockRegistry.state_of("dirt")
	for dz in range(-CLEAR, CLEAR + 1):
		for dx in range(-CLEAR, CLEAR + 1):
			_level(w, mid + Vector3i(dx, 0, dz), grass, earth)
	for e in a.entities.within_xz(pos, CLEAR + 2.0, ["tree", "stump", "boulder", "log", "plant"]):
		a.entities.remove(int(e["id"]))
	var fwd: Vector3i = at["fwd"]
	var right := Vector3i(-fwd.z, 0, fwd.x)
	var shelters: Array = []
	for d: Vector3i in [fwd, right, -fwd, -right]:
		var p := pos + Vector3(d) * float(SHELTER_OUT)
		shelters.append({"pos": [p.x, p.y, p.z], "fwd": [d.x, d.y, d.z]})
	rec["extra_shelters"] = shelters
	rec["built"] = true
	put_back(a, rec, at)
	var fire := Fires.make_fire(pos)
	fire["ash"] = 0.3
	fire["gather"] = true
	a.entities.add(fire)


static func _level(w: VoxelWorld, b: Vector3i, grass: int, earth: int) -> void:
	for up in range(-1, 6):
		if VoxelDefs.is_shape(w.get_block(b.x, b.y + up, b.z)):
			return   # something a player built
	for up in range(0, 6):
		if w.get_block(b.x, b.y + up, b.z) != VoxelDefs.AIR:
			w.set_block(b.x, b.y + up, b.z, VoxelDefs.AIR)
	var top := w.surface_block_y(b.x, b.z)
	if top == b.y - 1 and not w.is_half_block(b.x, top, b.z):
		return
	for y in range(mini(top if w.is_half_block(b.x, top, b.z) else top + 1, b.y - 1), b.y - 1):
		w.set_block(b.x, y, b.z, earth)
	w.set_block(b.x, b.y - 1, b.z, grass)


## Every piece of the shelters and the stone that is missing, where nothing
## else stands, put back. Returns how many.
static func put_back(a: GameAuthority, rec: Dictionary, at: Dictionary) -> int:
	var w := a.world
	var kinds: Dictionary = Camps.cfg().get("lean_to_pieces", {})
	var n := 0
	for lean in shelters(rec):
		for piece in Camps.whole_blocks(lean):
			var b: Vector3i = piece[0]
			if int(piece[2]) < 0 or w.get_block(b.x, b.y, b.z) != VoxelDefs.AIR:
				continue
			w.set_block(b.x, b.y, b.z, int(piece[2]))
			var d: Dictionary = kinds.get(str(piece[1]), {})
			if not d.is_empty():
				w.set_block_data(b, Shapes.DATA_KEY, Camps._loot(d), 0.0)
			n += 1
		var bed_b := Camps.bed_block(lean)
		if w.get_block(bed_b.x, bed_b.y, bed_b.z) == VoxelDefs.AIR:
			var bed := str((kinds.get("bed", {}) as Dictionary).get("item", "leaf_litter"))
			if not Shapes.stamp_generated(w, bed_b, bed, Vector3(lean["fwd"]), []).is_empty():
				n += 1
	for b in stone_cells(at):
		if w.get_block(b.x, b.y, b.z) == VoxelDefs.AIR:
			w.set_block(b.x, b.y, b.z, VoxelDefs.GRANITE)
			n += 1
	return n


## The shelters as Camps' lean-tos, from the record.
static func shelters(rec: Dictionary) -> Array:
	var out: Array = []
	for raw: Dictionary in rec.get("extra_shelters", []):
		var p: Array = raw["pos"]
		var f: Array = raw["fwd"]
		out.append({"pos": Vector3(float(p[0]), float(p[1]), float(p[2])), "fwd": Vector3i(int(f[0]), int(f[1]), int(f[2]))})
	return out


## Put right when its people come again, once its land is made.
static func mend(a: GameAuthority, rec: Dictionary, at: Dictionary) -> void:
	if ready(a.world, at["pos"]):
		put_back(a, rec, at)


## True when one of `cells` is part of a shelter or the standing stone.
static func is_piece(rec: Dictionary, at: Dictionary, cells: Array) -> bool:
	if at.is_empty():
		return false
	for b in stone_cells(at):
		if b in cells:
			return true
	for lean in shelters(rec):
		for piece in Camps.whole_blocks(lean):
			if piece[0] in cells:
				return true
		var bed := Camps.bed_block(lean)
		if bed in cells or (bed + (lean["fwd"] as Vector3i)) in cells:
			return true
	return false


## The standing stone's blocks, from the ground up.
static func stone_cells(at: Dictionary) -> Array[Vector3i]:
	var fwd: Vector3i = at["fwd"]
	var foot := _cell(at["pos"]) + (fwd + Vector3i(-fwd.z, 0, fwd.x)) * STONE_OUT
	var out: Array[Vector3i] = []
	for y in STONE_UP:
		out.append(foot + Vector3i(0, y, 0))
	return out


## What I says at the standing stone, or "".
static func stone_words(w: VoxelWorld, target: Dictionary) -> String:
	if not target.has("micro"):
		return ""
	var at := of(w)
	var m: Vector3i = target["micro"]
	if at.is_empty() or not stone_cells(at).has(Vector3i(m.x >> 1, m.y >> 1, m.z >> 1)):
		return ""
	return "Many hands have worn this stone smooth. People must meet here when autumn comes."


## The gathering's fire pit, or {}.
static func fire(a: GameAuthority, pos: Vector3) -> Dictionary:
	for e in a.entities.within_xz(pos, 1.5, ["fire"]):
		if bool(e.get("gather", false)):
			return e
	return {}


## Where the i-th of n people keeps to: two places of their own by the fire
## and one further back, each [spot, what they face].
static func spots(at: Dictionary, i: int, n: int) -> Array:
	var pos: Vector3 = at["pos"]
	var a := TAU * (float(i) + 0.4) / float(maxi(1, n))
	var out: Array = []
	for pair: Array in [[0.0, 2.4], [0.3, 3.1], [0.0, 4.4]]:
		var t: float = a + float(pair[0])
		out.append([pos + Vector3(cos(t), 0.0, sin(t)) * float(pair[1]), pos])
	return out


static func _cell(pos: Vector3) -> Vector3i:
	return Vector3i(floori(pos.x), floori(pos.y + 0.5), floori(pos.z))
