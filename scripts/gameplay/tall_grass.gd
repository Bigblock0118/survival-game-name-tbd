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
static func new_state() -> Dictionary:
	return {"cut": {}, "version": 0, "bare": {}, "spread_h": -1.0}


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


static func local_density(world_seed: int, x: int, z: int) -> float:
	var c := cfg()
	var f := PlantPlacement.field(x + 0.5, z + 0.5, float(c.get("patch_m", 18.0)), SALT + 1, world_seed)
	return clampf(float(c["density"]) + (f - 0.5) * 2.0 * float(c.get("patchiness", 0.0)), 0.03, 0.98)


## Which clump model grows at (x, z): an index into "models". Each model
## grows in its own patches; thin ground grows short turf.
static func model_at(world_seed: int, x: int, z: int) -> int:
	var models: Array = cfg().get("models", [])
	if models.size() <= 1:
		return 0
	if local_density(world_seed, x, z) < 0.5:
		return models.size() - 1   # the last model is short turf
	var f := PlantPlacement.field(x + 0.5, z + 0.5, float(cfg().get("model_patch_m", 26.0)), SALT + 2, world_seed)
	var j := fposmod(f * 2.6 + column_hash(world_seed, x, z) * 0.35, 1.0)
	return mini(models.size() - 1, int(j * float(models.size())))


## Whether a fully grown stand at (x, z) carries seed heads: in patches
## ("seeding_share" of stands), and never on short turf.
static func seeds_at(world_seed: int, x: int, z: int) -> bool:
	var models: Array = cfg().get("models", [])
	var m := model_at(world_seed, x, z)
	if m < models.size() and not bool((models[m] as Dictionary).get("seeds", true)):
		return false
	var f := PlantPlacement.field(x + 0.5, z + 0.5, 14.0, SALT + 3, world_seed)
	return f > PlantPlacement.cut_for(float(cfg().get("seeding_share", 0.0)))


## The y of the grass block that carries a stand at column (x, z), or -1:
## the column's top block must be a whole grass block with air above it.
static func stand_y(world: VoxelWorld, x: int, z: int) -> int:
	if not world.in_bounds_block(x, 0, z) or not grows_at(world.world_seed, x, z):
		return -1
	var y := world.surface_block_y(x, z)
	if world.get_block(x, y, z) != VoxelDefs.GRASS or world.get_block(x, y + 1, z) != VoxelDefs.AIR:
		return -1
	return y


## How far the stand at (x, z) has grown back, 0-1 (1 = never pulled or
## fully regrown). Assumes the column carries a stand.
static func growth(state: Dictionary, x: int, z: int, hours: float) -> float:
	var cut = state["cut"].get(Vector2i(x, z))
	if cut == null:
		return 1.0
	return clampf((hours - float(cut)) / float(cfg()["regrow_hours"]), 0.0, 1.0)


## Growth of the stand on block b, or -1 if that block carries none.
static func at_block(a: GameAuthority, b: Vector3i) -> float:
	if stand_y(a.world, b.x, b.z) != b.y:
		return -1.0
	return growth(a.grass, b.x, b.z, a.clock.hours)


## Cut grass a stand at this growth gives (0 = too short to gather).
static func yield_at(g: float) -> int:
	var c := cfg()
	if g < float(c["min_growth"]):
		return 0
	return maxi(1, int(floor(float(c["yield"]) * g + 0.001)))


## E on a grass block: pull its stand by hand. Whatever doesn't fit in the
## inventory drops on the block.
static func gather(a: GameAuthority, pid: int, b: Vector3i) -> Dictionary:
	var g := at_block(a, b)
	if g < 0.0:
		return a._fail(pid, "")
	var n := yield_at(g)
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
	a.grass["cut"][Vector2i(b.x, b.z)] = a.clock.hours
	a.grass["version"] = int(a.grass["version"]) + 1
	var where := "" if got == n else " (%d dropped: no room)" % (n - got)
	a.feedback.emit(pid, "Pulled %d handfuls of cut grass (fresh)%s. Spread it on the ground for a day to dry, or twist it into twine." % [n, where])
	return {"ok": true, "action": "gather_grass", "count": n, "growth": g}


## Forget stands that have fully grown back, so the saved list stays short.
static func _prune(a: GameAuthority) -> void:
	var cut: Dictionary = a.grass["cut"]
	for k in cut.keys():
		if growth(a.grass, k.x, k.y, a.clock.hours) >= 1.0:
			cut.erase(k)


static func to_save(state: Dictionary) -> Dictionary:
	return {"cut": (state["cut"] as Dictionary).duplicate(), "version": int(state["version"]),
		"bare": (state.get("bare", {}) as Dictionary).duplicate(), "spread_h": float(state.get("spread_h", -1.0))}


## Saves made before tall grass have no grass state: every stand is grown.
static func from_save(d) -> Dictionary:
	if typeof(d) != TYPE_DICTIONARY:
		return new_state()
	return {"cut": (d.get("cut", {}) as Dictionary).duplicate(), "version": int(d.get("version", 0)) + 1,
		"bare": (d.get("bare", {}) as Dictionary).duplicate(), "spread_h": float(d.get("spread_h", -1.0))}
