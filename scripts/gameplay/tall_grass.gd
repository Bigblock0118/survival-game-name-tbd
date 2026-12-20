class_name TallGrass
extends RefCounted
## Tall grass (asked for by Block; first draft). It grows on top of every
## exposed grass block, except a seeded share of bare turf. Stands are not
## entities: whether a block carries one follows from the block and the world
## seed, and only stands that were pulled are stored, in
## GameAuthority.grass["cut"] as Vector2i(x, z) -> game hour pulled. A pulled
## stand grows back over game time. Numbers live in data/plants.json
## "tall_grass". Called through GameAuthority (E on the grass block).

const SALT := 71   # keeps the stand hash apart from the generator's hashes


static func cfg() -> Dictionary:
	return GameData.plants_cfg("tall_grass")


## A fresh grass state for GameAuthority.grass. "version" goes up on every
## change, so views know when to redraw.
## "bare" and "spread_h" belong to PlantSpread (ground waiting for grass to
## creep back, and when plants last spread).
## "strain" counts how often a stand was pulled again before it had grown
## back (Vector2i(x, z) -> pulls; Block, Q21): it regrows slower each time
## and dies back to bare ground at "die_after".
static func new_state() -> Dictionary:
	return {"cut": {}, "version": 0, "bare": {}, "spread_h": -1.0, "strain": {}, "burned": {}}


## 0-1 hash for column (x, z) of this seed. Stands use it for whether the
## column carries grass, and views for its look.
static func column_hash(world_seed: int, x: int, z: int) -> float:
	return WorldGenerator.hash3(x, SALT, z, world_seed)


## Whether column (x, z) carries tall grass when its top is a grass block.
## Grass grows in swaths (asked for by Block): the share is "density" on
## average, thicker in some places and thin in others ("patch_m" wide,
## "patchiness" how much the share swings).
static func grows_at(world_seed: int, x: int, z: int) -> bool:
	return column_hash(world_seed, x, z) < local_density(world_seed, x, z)


## The share of grass blocks carrying a stand around (x, z). Two layers
## (Block, 2026-12-18: patchier, more random): wide swaths ("patch_m",
## "patchiness") and small clumps and gaps inside them ("fine_m",
## "fine_swing"), so thick stands, thin ground with lone tufts on single
## blocks and near-bare openings all occur, not an even carpet.
static func local_density(world_seed: int, x: int, z: int) -> float:
	var c := cfg()
	var f := PlantPlacement.field(x + 0.5, z + 0.5, float(c.get("patch_m", 18.0)), SALT + 1, world_seed)
	var d := float(c["density"]) + (f - 0.5) * 2.0 * float(c.get("patchiness", 0.0))
	var fine_m := float(c.get("fine_m", 0.0))
	if fine_m > 0.0:
		var g := PlantPlacement.field(x + 0.5, z + 0.5, fine_m, SALT + 4, world_seed)
		d += (g - 0.5) * 2.0 * float(c.get("fine_swing", 0.0))
	# Open ground (Block, 2026-12-20: "we need some more sparse areas"):
	# clearings "open_m" across over about "open_share" of the land, where
	# the share falls toward bare, thinning out over "open_soft" at their
	# edges; "density" is raised to match, so the average stays where Kyle
	# put it (question 460).
	var open_m := float(c.get("open_m", 0.0))
	if open_m > 0.0:
		var o := PlantPlacement.field(x + 0.5, z + 0.5, open_m, SALT + 16, world_seed)
		var cut := PlantPlacement.cut_for(1.0 - float(c.get("open_share", 0.0)))
		var soft := float(c.get("open_soft", 0.08))
		d *= lerpf(float(c.get("open_keep", 0.1)), 1.0, smoothstep(cut - soft, cut + soft, o))
	return clampf(d, 0.03, 0.98)


## How a stand sits on its block (Block, 2026-12-18): [size, dx, dz]. size
## is the clump's width as a share of a full block clump: full on thick
## ground, smaller on thin ground ("fill_min" at a share of 0), swung at
## random per block by "fill_jitter". A smaller clump is set off-centre at
## random by up to the room it leaves, so it stays inside its block.
static func fill_at(world_seed: int, x: int, z: int) -> Array:
	var c := cfg()
	var lo := float(c.get("fill_min", 1.0))
	var r := WorldGenerator.hash3(x, SALT + 5, z, world_seed)
	var size := lerpf(lo, 1.0, local_density(world_seed, x, z)) + (r - 0.5) * float(c.get("fill_jitter", 0.0))
	size = clampf(size, 0.35, 1.0)
	var room := maxf(0.0, (1.0 - size) * 0.445)
	var a := WorldGenerator.hash3(x, SALT + 6, z, world_seed) * TAU
	var k := sqrt(WorldGenerator.hash3(x, SALT + 7, z, world_seed)) * room
	return [size, cos(a) * k, sin(a) * k]


## How far a stand's clump is drawn off its block's middle, [dx, dz] in
## metres (Block, 2026-12-20: "the placement is too uniform", one clump in
## the middle of every block read as a grid). Stands lean together toward a
## point in each "drift_cell_m" square ("drift_pull" of the way there), so
## they bunch into loose groups with gaps between, and each is nudged again
## by up to "drift_jitter_m"; never more than "drift_m" either way. Visual
## only: the stand still belongs to its block. TallGrassView pulls the
## drift back toward the middle where the block beside it isn't open
## ground, so a clump never grows into a wall or hangs over a drop.
static func drift_at(world_seed: int, x: int, z: int) -> Vector2:
	var c := cfg()
	var most := float(c.get("drift_m", 0.0))
	if most <= 0.0:
		return Vector2.ZERO
	var cell := maxf(1.0, float(c.get("drift_cell_m", 3.0)))
	var cx := floori((float(x) + 0.5) / cell)
	var cz := floori((float(z) + 0.5) / cell)
	var px := (float(cx) + 0.15 + 0.7 * WorldGenerator.hash3(cx, SALT + 12, cz, world_seed)) * cell
	var pz := (float(cz) + 0.15 + 0.7 * WorldGenerator.hash3(cx, SALT + 13, cz, world_seed)) * cell
	var d := Vector2(px - (float(x) + 0.5), pz - (float(z) + 0.5)) * float(c.get("drift_pull", 0.0))
	var j := float(c.get("drift_jitter_m", 0.0))
	d += Vector2(WorldGenerator.hash3(x, SALT + 14, z, world_seed) - 0.5, WorldGenerator.hash3(x, SALT + 15, z, world_seed) - 0.5) * 2.0 * j
	return Vector2(clampf(d.x, -most, most), clampf(d.y, -most, most))


## How tall a stand grows at (x, z), as a share of its shape's height
## (Block, 2026-12-20: heights should vary so grass doesn't look copied):
## taller and shorter patches "height_patch_m" wide, swung by
## "height_swing" either way, and each stand swung again by "height_jitter".
static func height_at(world_seed: int, x: int, z: int) -> float:
	var c := cfg()
	var f := PlantPlacement.field(x + 0.5, z + 0.5, float(c.get("height_patch_m", 9.0)), SALT + 8, world_seed)
	var r := WorldGenerator.hash3(x, SALT + 9, z, world_seed)
	var tall := 1.0 + (f - 0.5) * 2.0 * float(c.get("height_swing", 0.0)) + (r - 0.5) * 2.0 * float(c.get("height_jitter", 0.15))
	# Shorter where the grass thins out (Block, 2026-12-20: a transition from
	# one block to the next), so thick stands step down through shorter,
	# sparser ones to bare ground instead of stopping at full height:
	# "edge_height" of full at a share of "edge_from" and below, full from
	# "edge_to".
	var edge: Array = c.get("edge_share", [])
	if edge.size() == 2:
		var k := smoothstep(float(edge[0]), float(edge[1]), local_density(world_seed, x, z))
		tall *= lerpf(float(c.get("edge_height", 1.0)), 1.0, k)
	return tall


## Which clump model grows at (x, z): an index into "models". Each model
## grows mostly in its own patches, mixed block by block with the others
## ("model_mix", Block, 2026-12-20: whole patches of one shape looked
## copied); thin ground grows short turf.
static func model_at(world_seed: int, x: int, z: int) -> int:
	var models: Array = cfg().get("models", [])
	if models.size() <= 1:
		return 0
	# The last model is short turf: all of thin ground, none of thick, and
	# a mix of both between ("turf_share", so the change isn't a line).
	var turf: Array = cfg().get("turf_share", [0.5, 0.5])
	var ld := local_density(world_seed, x, z)
	if ld < float(turf[0]) or (ld < float(turf[1]) and WorldGenerator.hash3(x, SALT + 17, z, world_seed) > smoothstep(float(turf[0]), float(turf[1]), ld)):
		return models.size() - 1
	var f := PlantPlacement.field(x + 0.5, z + 0.5, float(cfg().get("model_patch_m", 26.0)), SALT + 2, world_seed)
	var mix := float(cfg().get("model_mix", 0.35))
	var j := fposmod(f * 2.6 + WorldGenerator.hash3(x, SALT + 10, z, world_seed) * mix, 1.0)
	return mini(models.size() - 1, int(j * float(models.size())))


## Whether a fully grown stand at (x, z) carries seed heads: in patches
## ("seeding_share" of stands), and never on short turf.
static func seeds_at(world_seed: int, x: int, z: int) -> bool:
	var models: Array = cfg().get("models", [])
	var m := model_at(world_seed, x, z)
	if m < models.size() and not bool((models[m] as Dictionary).get("seeds", true)):
		return false
	var f := PlantPlacement.field(x + 0.5, z + 0.5, 14.0, SALT + 3, world_seed)
	# Mixed block by block at the patch edges and inside them ("seeding_mix").
	f += (WorldGenerator.hash3(x, SALT + 11, z, world_seed) - 0.5) * float(cfg().get("seeding_mix", 0.0))
	return f > PlantPlacement.cut_for(float(cfg().get("seeding_share", 0.0)))


## Where grass grows by light and water (Block, Q24): the swath share times
## less under tree crowns ("shade"), plus more on open damp ground near water
## ("damp"). Shade comes from the trees the world was generated with, so the
## same seed always grows the same stands.
static func site_density(world: VoxelWorld, x: int, z: int) -> float:
	var d := local_density(world.world_seed, x, z)
	var c := cfg()
	var sh: Dictionary = c.get("shade", {})
	var dp: Dictionary = c.get("damp", {})
	var shade := canopy_at(world, x, z)
	if shade > 0:
		d *= lerpf(1.0, float(sh.get("mult", 1.0)), float(shade) / 255.0)
	elif not dp.is_empty() and world.wdist(x, z) < INF:
		var wd := world.wdist(x, z)
		var near := float(dp.get("within", 0.0))
		if near > 0.0 and wd < near:
			d += float(dp.get("bonus", 0.0)) * (1.0 - clampf((wd - WorldGenerator.STREAM_HALF_WIDTH) / maxf(near - WorldGenerator.STREAM_HALF_WIDTH, 0.1), 0.0, 1.0))
	return clampf(d, 0.02, 0.98)


## Shade per column, 0-255, from the generated trees' crowns, worked out
## per chunk column the first time it is asked for and kept in the world's
## metadata ("grass_canopy": Vector2i chunk column -> 256 bytes; never saved,
## dropped when a region is built). Generated trees are looked up through
## "grass_canopy_trees" (chunk column -> tree positions), made once per
## region build from world.generated_entities.
## Crown shade over column (x, z), 0-255 (0 outside the world).
static func canopy_at(world: VoxelWorld, x: int, z: int) -> int:
	if not world.in_map_xz(x, z):
		return 0
	var col := canopy_column(world, Vector2i(x >> 4, z >> 4))
	return col[(x & 15) + (z & 15) * 16]


static func canopy_column(world: VoxelWorld, cc: Vector2i) -> PackedByteArray:
	if not world.has_meta("grass_canopy"):
		world.set_meta("grass_canopy", {})
	var cache: Dictionary = world.get_meta("grass_canopy")
	var have = cache.get(cc)
	if have != null:
		return have
	var cv := PackedByteArray()
	cv.resize(256)
	var r := float((cfg().get("shade", {}) as Dictionary).get("crown_m", 0.0))
	if r > 0.0:
		var by_col := _trees_by_column(world)
		var x0 := cc.x * 16
		var z0 := cc.y * 16
		var reach := int(ceil(r / 16.0))
		for dcz in range(-reach, reach + 1):
			for dcx in range(-reach, reach + 1):
				for p in by_col.get(cc + Vector2i(dcx, dcz), []):
					var tp: Vector3 = p
					for lz in 16:
						var dzf := z0 + lz + 0.5 - tp.z
						if absf(dzf) > r:
							continue
						for lx in 16:
							var dist := Vector2(x0 + lx + 0.5 - tp.x, dzf).length()
							if dist > r:
								continue
							var v := int(255.0 * clampf(1.2 - dist / r, 0.0, 1.0))
							var i := lx + lz * 16
							if v > cv[i]:
								cv[i] = v
	cache[cc] = cv
	return cv


## Region r was just made with these generated entities: add its trees to
## the tree lookup (when it was made already) and forget the shade of the
## columns their crowns can reach, instead of every column's and the whole
## lookup (rebuilt from every generated tree, it held a frame for 70 ms).
static func add_region_trees(world: VoxelWorld, r: Vector2i, list: Array) -> void:
	if world.has_meta("grass_canopy_trees"):
		var by_col: Dictionary = world.get_meta("grass_canopy_trees")
		for e in list:
			if str(e.get("type", "")) != "tree":
				continue
			var p: Vector3 = e["pos"]
			var cc := Vector2i(floori(p.x) >> 4, floori(p.z) >> 4)
			if not by_col.has(cc):
				by_col[cc] = []
			(by_col[cc] as Array).append(p)
	if not world.has_meta("grass_canopy"):
		return
	var cache: Dictionary = world.get_meta("grass_canopy")
	var per := WorldGenerator.REGION / VoxelDefs.CHUNK
	var reach := int(ceil(float((cfg().get("shade", {}) as Dictionary).get("crown_m", 0.0)) / 16.0)) + 1
	for cc in cache.keys():
		if cc.x >= r.x * per - reach and cc.x < (r.x + 1) * per + reach and cc.y >= r.y * per - reach and cc.y < (r.y + 1) * per + reach:
			cache.erase(cc)


static func _trees_by_column(world: VoxelWorld) -> Dictionary:
	if world.has_meta("grass_canopy_trees"):
		return world.get_meta("grass_canopy_trees")
	var by_col := {}
	for e in world.generated_entities:
		if str(e.get("type", "")) != "tree":
			continue
		var p: Vector3 = e["pos"]
		var cc := Vector2i(floori(p.x) >> 4, floori(p.z) >> 4)
		if not by_col.has(cc):
			by_col[cc] = []
		(by_col[cc] as Array).append(p)
	world.set_meta("grass_canopy_trees", by_col)
	return by_col


## The y of the grass block that carries a stand at column (x, z), or -1:
## the column's top block must be a whole or half-height grass block with
## air above it.
static func stand_y(world: VoxelWorld, x: int, z: int) -> int:
	if not world.in_bounds_block(x, 0, z) or column_hash(world.world_seed, x, z) >= site_density(world, x, z):
		return -1
	var y := world.surface_block_y(x, z)
	if world.ground_block(x, y, z) != VoxelDefs.GRASS or world.get_block(x, y + 1, z) != VoxelDefs.AIR:
		return -1
	return y


## Entity types that take the block they stand on, so no tall grass grows
## there (asked for by Kyle, 2026-12-20: plants came up inside the grass, and
## things shouldn't stand in it): wild plants and the things a player sets up
## on the ground. Items lying in the grass press it flat instead
## (TallGrassView), and a wild fire burns it (FireSpread).
const CLEARS := ["plant", "fire", "storage", "rack", "trap", "woodpile", "mortar", "compost", "beehive", "vessel", "workpiece"]


## Whether entity e takes the block it stands on (CLEARS).
static func clears(e: Dictionary) -> bool:
	return CLEARS.has(str(e.get("type", ""))) and not (e["type"] == "fire" and e.has("wild"))


## Whether a plant or a thing set up on the ground stands on grass block b,
## which then grows no tall grass: the two never stand one inside the other.
## TallGrassView leaves such stands out the same way.
static func cleared_at(a: GameAuthority, b: Vector3i) -> bool:
	var base := stand_base(a.world, b.x, b.y, b.z)
	for e in a.entities.within_xz(Vector3(b.x + 0.5, base, b.z + 0.5), 0.75, CLEARS):
		var p: Vector3 = e["pos"]
		if clears(e) and floori(p.x) == b.x and floori(p.z) == b.z and absf(p.y - base) < 0.6:
			return true
	return false


## Whether placing `item` at `target` (a right-click, PlaceUses) is refused
## because tall grass stands where it would go (decided by Kyle, 2026-12-20):
## a fire, a trap, a store, a rack, a woodpile, a mortar, a bin, a hive, a
## hot-stone pit or a building piece needs the grass pulled or cut first.
## Set down there, it keeps the grass from growing back (cleared_at).
static func placing_blocked(a: GameAuthority, item: String, target: Dictionary) -> bool:
	if not bool(cfg().get("clear_to_place", true)) or target.get("kind", "") != "voxel" or not target.has("micro"):
		return false
	if not (Traps.is_trap_item(item) or Mortars.is_mortar_item(item) or Compost.is_bin_item(item) or Bees.is_hive_item(item)
			or DryingRacks.is_rack_item(item) or Storage.is_placeable(item) or HotStones.is_pit_liner(item)
			or Woodpiles.starts_pile(item) or Fires.is_tinder(item) or Shapes.is_shape_item(item)):
		return false
	var n: Vector3i = target.get("normal", Vector3i(0, 1, 0))
	var g := GameAuthority.block_of(target["micro"])
	if n != Vector3i(0, 1, 0):
		g = g + n + Vector3i(0, -1, 0)   # set against a side: the ground under where it goes
	return at_block(a, g) >= float(cfg()["min_growth"])


## Height the stand at column (x, z) grows from, on its grass block y: half a
## block lower on a half-height grass block (quarter-block terrain).
static func stand_base(world: VoxelWorld, x: int, y: int, z: int) -> float:
	return y + 0.5 if world.is_half_block(x, y, z) else y + 1.0


## How far the stand at (x, z) has grown back, 0-1 (1 = never pulled or
## fully regrown). Assumes the column carries a stand.
static func growth(state: Dictionary, x: int, z: int, hours: float) -> float:
	var cut = state["cut"].get(Vector2i(x, z))
	if cut == null:
		return 1.0
	return clampf((hours - float(cut)) / regrow_hours(state, x, z), 0.0, 1.0)


## Game hours for the stand at (x, z) to grow back: longer for each time it
## was pulled again before it had grown back (Block, Q21).
static func regrow_hours(state: Dictionary, x: int, z: int) -> float:
	var c := cfg()
	var n := int((state.get("strain", {}) as Dictionary).get(Vector2i(x, z), 0))
	var h := float(c["regrow_hours"]) * (1.0 + float((c.get("overuse", {}) as Dictionary).get("slower_per_pull", 0.0)) * n)
	# Burned ground grows back faster (Kyle, question 522; FireSpread).
	var cut = state["cut"].get(Vector2i(x, z))
	var burned = (state.get("burned", {}) as Dictionary).get(Vector2i(x, z))
	if cut != null and burned != null and absf(float(cut) - float(burned)) < 0.001:
		h *= float(FireSpread.cfg()["ground"]["regrow_mult"])
	return h


## Does the held tool cut grass (a sharp flake, a knife; Block, Q22)?
static func cuts_with(tool_id: String) -> bool:
	if tool_id == ToolDefs.HAND:
		return false
	var td := ToolDefs.tool_data(tool_id)
	for act in (cfg().get("cut", {}) as Dictionary).get("actions", []):
		if td.has(str(act)):
			return true
	return false


## Growth of the stand on block b, or -1 if that block carries none (or a
## plant or a placed thing stands there instead: cleared_at).
static func at_block(a: GameAuthority, b: Vector3i) -> float:
	if stand_y(a.world, b.x, b.z) != b.y or cleared_at(a, b):
		return -1.0
	return growth(a.grass, b.x, b.z, a.clock.hours)


## Cut grass a stand at this growth gives (0 = too short to gather): pulled
## by hand, or cut at the base with a sharp edge for more (Block, Q22).
static func yield_at(g: float, cutting := false) -> int:
	var c := cfg()
	if g < float(c["min_growth"]):
		return 0
	var full := float((c.get("cut", {}) as Dictionary).get("yield", c["yield"])) if cutting else float(c["yield"])
	return maxi(1, int(floor(full * g + 0.001)))


## E on a grass block: pull its stand by hand. Whatever doesn't fit in the
## inventory drops on the block.
static func gather(a: GameAuthority, pid: int, b: Vector3i) -> Dictionary:
	var g := at_block(a, b)
	if g < 0.0:
		return a._fail(pid, "")
	var ht := a.held_tool(pid)
	var cutting := cuts_with(str(ht[0]))
	var n := yield_at(g, cutting)
	if n == 0:
		a.feedback.emit(pid, "The grass here was pulled recently; it has grown back %d%%." % roundi(g * 100.0))
		return {"ok": false, "reason": "short", "growth": g}
	var c := cfg()
	var st := Gathering.stack_of(c["item"], c["material"], c["condition"], n)
	var got := a.give_stack(pid, st)
	if got < n:
		var rest := st.duplicate(true)
		rest["count"] = n - got
		a._spawn_item(rest, Vector3(b.x + 0.5, b.y + 1, b.z + 0.5))
	_prune(a)
	var k := Vector2i(b.x, b.z)
	var strain: Dictionary = a.grass.get("strain", {})
	a.grass["strain"] = strain
	if g < 1.0:
		strain[k] = int(strain.get(k, 0)) + 1
	a.grass["cut"][k] = a.clock.hours
	a.grass["version"] = int(a.grass["version"]) + 1
	var res := {"ok": true, "action": "gather_grass", "count": n, "growth": g, "cut": cutting}
	if cutting:
		a._wear_held(pid, str(ht[0]), -1, res)
	var where := "" if got == n else " (%d dropped: no room)" % (n - got)
	var how := "Cut %d handfuls of cut grass at the base" if cutting else "Pulled %d handfuls of cut grass"
	a.feedback.emit(pid, (how + " (fresh)%s. Spread it on the ground for a day to dry, or twist it into twine.") % [n, where])
	var ov: Dictionary = c.get("overuse", {})
	if int(strain.get(k, 0)) >= int(ov.get("die_after", 1 << 30)):
		# Pulled too often before it grew back: the stand dies and the turf
		# goes to bare dirt, which grass can creep back over (PlantSpread).
		strain.erase(k)
		a.grass["cut"].erase(k)
		a.world.set_ground(b.x, b.y, b.z, VoxelDefs.DIRT)
		res["died"] = true
		a.feedback.emit(pid, "Pulled once too often, the grass here has died back to bare ground.")
	elif int(strain.get(k, 0)) > 0:
		a.feedback.emit(pid, "This grass was cut before it grew back: it will be slower to come again.")
	return res


## Forget stands that have fully grown back, so the saved list stays short.
## A stand left to grow back fully recovers from overuse.
static func _prune(a: GameAuthority) -> void:
	var cut: Dictionary = a.grass["cut"]
	var strain: Dictionary = a.grass.get("strain", {})
	for k in cut.keys():
		if growth(a.grass, k.x, k.y, a.clock.hours) >= 1.0:
			cut.erase(k)
			strain.erase(k)


static func to_save(state: Dictionary) -> Dictionary:
	return {"cut": (state["cut"] as Dictionary).duplicate(), "version": int(state["version"]),
		"bare": (state.get("bare", {}) as Dictionary).duplicate(), "spread_h": float(state.get("spread_h", -1.0)),
		"strain": (state.get("strain", {}) as Dictionary).duplicate(), "burned": (state.get("burned", {}) as Dictionary).duplicate()}


## Saves made before tall grass have no grass state: every stand is grown.
static func from_save(d) -> Dictionary:
	if typeof(d) != TYPE_DICTIONARY:
		return new_state()
	return {"cut": (d.get("cut", {}) as Dictionary).duplicate(), "version": int(d.get("version", 0)) + 1,
		"bare": (d.get("bare", {}) as Dictionary).duplicate(), "spread_h": float(d.get("spread_h", -1.0)),
		"strain": (d.get("strain", {}) as Dictionary).duplicate(), "burned": (d.get("burned", {}) as Dictionary).duplicate()}
