class_name Trails
extends RefCounted
## Trails from packed ground (asked for by Block, 2026-12-16; first draft).
## A slow mechanic (Block): the first stages come quickly, each later one
## takes far more walking. Every time the player or a land animal steps onto a
## new block of soil, that column gains wear ("walkers" in data/plants.json
## "trails": the player 1, lighter animals less). Wear fades by "fade_per_day"
## every game day. Stages ("stages"): at "trodden" the tall grass there is
## trodden flat and kept short, and grass doesn't creep back onto bare ground
## (PlantSpread asks `holds`); at "bare" the grass is worn off and the top
## becomes dirt; at "packed" it is pressed into packed earth, harder to dig
## and where nothing roots. Fading runs the other way: packed earth whose
## wear falls below "bare" loosens into dirt, and once wear falls below
## "trodden" grass creeps back over it as it does onto any bare ground.
## State lives in GameAuthority.trails: "wear" (Vector2i column -> [wear,
## game hour it was set]; the current wear is computed from both), "fade_h"
## (when fading last ran). Called through GameAuthority (walkers moving,
## cure_now).

const WEARS := [VoxelDefs.GRASS, VoxelDefs.DIRT, VoxelDefs.CUT_DIRT, VoxelDefs.CUT_SOD]


static func cfg() -> Dictionary:
	return GameData.plants_cfg("trails")


static func new_state() -> Dictionary:
	return {"wear": {}, "fade_h": -1.0}


## The packed earth block state.
static func packed() -> int:
	return BlockRegistry.id("packed_earth")


## The wear of column k now (0 if never walked or faded away).
static func wear_at(a: GameAuthority, k: Vector2i) -> float:
	var w = a.trails["wear"].get(k)
	if w == null:
		return 0.0
	var faded := (a.clock.hours - float(w[1])) / 24.0 * float(cfg()["fade_per_day"])
	return maxf(0.0, float(w[0]) - faded)


## The wear at which a stage ("trodden", "bare", "packed") begins.
static func stage_at(stage: String) -> float:
	return float(cfg()["stages"][stage])


## Whether column k is walked enough to keep grass from creeping back.
static func holds(a: GameAuthority, k: Vector2i) -> bool:
	return wear_at(a, k) >= stage_at("trodden")


## A walker moved from `from` to `to` (feet positions). When it crossed onto
## another block column, that column gains the walker's wear. `walker` is
## "player" or an animal species.
static func step(a: GameAuthority, walker: String, from: Vector3, to: Vector3) -> void:
	if floori(from.x) == floori(to.x) and floori(from.z) == floori(to.z):
		return
	var add := float(cfg()["walkers"].get(walker, 0.0))
	if add > 0.0:
		tread(a, Vector3i(floori(to.x), floori(to.y - 0.05), floori(to.z)), add)


## One footfall of weight `add` on block b (the block under the feet). Only
## soil tops with open air above wear; a jump, a swim or a step on stone,
## sand or a placed piece leaves nothing.
static func tread(a: GameAuthority, b: Vector3i, add: float) -> void:
	var w := a.world
	if not w.in_bounds_block(b.x, b.y, b.z) or w.get_block(b.x, b.y + 1, b.z) != VoxelDefs.AIR:
		return
	var m := w.get_block(b.x, b.y, b.z)
	var pk := packed()
	if not (m in WEARS or m == pk):
		return
	var k := Vector2i(b.x, b.z)
	var now := minf(wear_at(a, k) + add, float(cfg()["max_wear"]))
	a.trails["wear"][k] = [now, a.clock.hours]
	if now >= stage_at("trodden") and m == VoxelDefs.GRASS:
		# Trodden flat: the stand starts over, and stays short while walked.
		if TallGrass.growth(a.grass, k.x, k.y, a.clock.hours) > 0.1:
			a.grass["cut"][k] = a.clock.hours
			a.grass["version"] = int(a.grass["version"]) + 1
	if now >= stage_at("packed"):
		if m != pk:
			w.set_block(b.x, b.y, b.z, pk)
	elif now >= stage_at("bare") and (m == VoxelDefs.GRASS or m == VoxelDefs.CUT_SOD):
		w.set_block(b.x, b.y, b.z, VoxelDefs.DIRT)   # the grass is worn off


## Fade every walked column by game time, at most once a game hour. A packed
## column whose wear has fallen below "bare" loosens back into dirt
## (PlantSpread then sees it as bare ground); wear that has faded to nothing
## is forgotten.
static func fade(a: GameAuthority) -> int:
	var last := float(a.trails.get("fade_h", -1.0))
	if last >= 0.0 and a.clock.hours - last < 1.0:
		return 0
	a.trails["fade_h"] = a.clock.hours
	var w := a.world
	var pk := packed()
	var wear: Dictionary = a.trails["wear"]
	var bare := stage_at("bare")
	var loosened := 0
	for k in wear.keys():
		var now := wear_at(a, k)
		if now < bare:
			var y := w.surface_block_y(k.x, k.y)
			if w.get_block(k.x, y, k.y) == pk:
				w.set_block(k.x, y, k.y, VoxelDefs.DIRT)
				loosened += 1
		if now <= 0.0:
			wear.erase(k)
	return loosened


static func to_save(state: Dictionary) -> Dictionary:
	return {"wear": (state["wear"] as Dictionary).duplicate(true), "fade_h": float(state["fade_h"])}


static func from_save(d) -> Dictionary:
	if typeof(d) != TYPE_DICTIONARY:
		return new_state()
	return {"wear": (d.get("wear", {}) as Dictionary).duplicate(true), "fade_h": float(d.get("fade_h", -1.0))}
