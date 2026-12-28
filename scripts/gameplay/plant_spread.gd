class_name PlantSpread
extends RefCounted
## Plants spreading over time (decided by Block, 2026-12-16; first draft).
## Every "check_hours" of game time, grown wild plant patches near a player
## may seed a new young stand close by, on the same kind of ground, unless
## that species is already crowded there; and bare dirt the player has
## opened up next to grass, or cut sod laid down, slowly turns back into a
## grass block (tall grass then grows in on it). Numbers live in
## data/plants.json "spread" and in each species' "spread". State lives in
## GameAuthority.grass: "bare" (Vector2i column -> game hour first seen) and
## "spread_h" (when plants last spread). Called by GameAuthority.cure_now.

const SIDES := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const SALT := 977


static func cfg() -> Dictionary:
	return GameData.plants_cfg("spread")


## Run whatever spreading is due. Cheap when nothing is.
static func step(a: GameAuthority) -> void:
	note_edits(a)
	var c := cfg()
	var every := float(c["check_hours"])
	var last := float(a.grass.get("spread_h", -1.0))
	if last < 0.0:
		a.grass["spread_h"] = a.clock.hours
		return
	var due := floori((a.clock.hours - last) / every)
	if due <= 0:
		return
	var hours := float(mini(due, 8)) * every   # long sleeps catch up a little, not forever
	a.grass["spread_h"] = last + float(due) * every
	seed_plants(a, hours)
	creep_grass(a, hours)


# --- plants seeding new stands ----------------------------------------------

## Each grown patch near a player seeds a new young stand with its species'
## chance per game day, scaled to `hours`.
static func seed_plants(a: GameAuthority, hours: float) -> int:
	var c := cfg()
	var near_m := float(c["near_player_m"])
	var made := 0
	# Through the indexes, not every plant on the map (the 2026-12-19 bug
	# test: two passes over all of them held a frame 0.2 s at the start, more
	# on a walked-over map, every check_hours): stands born of spread are
	# among the few plants the generator didn't make, and parents are near a
	# player.
	var born := 0
	for id in a.entities.made_ids("plant"):
		if (a.entities.entities[id] as Dictionary).has("spread_born"):
			born += 1
	var cap := int(c["max_new_stands"])
	var parents: Array = []
	var seen := {}
	for pid in a.players:
		for e in a.entities.within_xz(a.players[pid]["pos"], near_m, ["plant"]):
			if seen.has(e["id"]):
				continue
			seen[e["id"]] = true
			var sp: Dictionary = GameData.plant(e["species"]).get("spread", {})
			if sp.is_empty() or bool(e.get("crop", false)) or Gathering.plant_picked(e) or not PlantGrowth.ready(e, a.clock.hours):
				continue
			if e.has("spring_only") and Mushrooms.hidden(e, a.clock.hours):
				continue
			parents.append(e)
	if a.players.size() > 1:
		parents.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x["id"]) < int(y["id"]))
	for e in parents:
		if born + made >= cap:
			break
		var sp: Dictionary = GameData.plant(e["species"])["spread"]
		var chance := float(sp["per_day"]) * hours / 24.0
		if _roll(e, a.clock.hours, 1) >= chance:
			continue
		var at := _site_near(a, e, float(sp["radius_m"]))
		if at == Vector3.INF:
			continue
		if a.entities.near(at, float(sp["crowd_m"]), "plant").filter(func(o): return o["species"] == e["species"]).size() >= int(sp["crowd"]):
			continue
		var n := Gathering.make_plant(e["species"], at)
		n["sown_h"] = a.clock.hours
		n["spread_born"] = true
		if e.has("spring_only"):
			n["spring_only"] = true
		a.entities.add(n)
		made += 1
	return made


static func _near_player(a: GameAuthority, p: Vector3, r: float) -> bool:
	for pid in a.players:
		var pp: Vector3 = a.players[pid]["pos"]
		if Vector2(pp.x - p.x, pp.z - p.z).length() <= r:
			return true
	return false


## 0-1 roll for a patch at a moment: deterministic, so a save reloaded at the
## same hour spreads the same way.
static func _roll(e: Dictionary, hours: float, k: int) -> float:
	var p: Vector3 = e["pos"]
	return WorldGenerator.hash3(floori(p.x * 2.0) + k * 31, SALT + floori(hours), floori(p.z * 2.0), 4099)


## A free spot for a new stand within r of the parent, on the same kind of
## ground (the same top block, under water for plants rooted in the shallows,
## and about as far from water for plants that keep to the shore), with no
## plant already on that block. Vector3.INF if the try finds none.
static func _site_near(a: GameAuthority, e: Dictionary, r: float) -> Vector3:
	var w := a.world
	var p: Vector3 = e["pos"]
	var where := String(GameData.plant(e["species"]).get("where", ""))
	var px := floori(p.x)
	var pz := floori(p.z)
	var ptop := _top(w, px, pz)
	if Trails.holds(a, Vector2i(px, pz)):
		return Vector3.INF   # a patch on a used trail is trodden, not seeding
	for t in 3:
		var ang := _roll(e, a.clock.hours, 2 + t) * TAU
		var d := 0.8 + _roll(e, a.clock.hours, 7 + t) * maxf(0.0, r - 0.8)
		var x := floori(p.x + cos(ang) * d)
		var z := floori(p.z + sin(ang) * d)
		if Vector2i(x, z) == Vector2i(px, pz) or not w.in_map_xz(x - 1, z - 1) or not w.in_map_xz(x + 1, z + 1):
			continue
		var top := _top(w, x, z)
		if Trails.holds(a, Vector2i(x, z)):
			continue   # seedlings don't take on a trail that's walked
		if top.is_empty() or ptop.is_empty() or int(top["block"]) != int(ptop["block"]) or bool(top["wet"]) != bool(ptop["wet"]):
			continue
		if where in ["marsh", "stream_edge", "bank", "valley"]:
			var wd := w.wdist(x, z)
			var pd := w.wdist(px, pz)
			if absf(wd - pd) > 2.0:
				continue
		var at := Vector3(x + 0.5, int(top["y"]) + (0.5 if w.is_half_block(x, int(top["y"]), z) else 1.0), z + 0.5)
		if not a.entities.near(at, 0.75, "plant").is_empty() or not _clear_of_wood(a, at):
			continue
		return at
	return Vector3.INF


## Whether a new stand at `at` would be clear of trees, stumps and logs
## lying on the ground (asked for by Kyle, 2026-12-20: plants came up inside
## each other): not on a trunk's or stump's block, not under a log.
static func _clear_of_wood(a: GameAuthority, at: Vector3) -> bool:
	var b := Vector2i(floori(at.x), floori(at.z))
	var logs: Array = []
	# A felled log runs up to about 12 m from its start (pos), so look that far.
	for e in a.entities.within_xz(at, 13.0, ["tree", "stump", "log"]):
		var p: Vector3 = e["pos"]
		if e["type"] == "log":
			logs.append(e)
		elif Vector2(p.x - at.x, p.z - at.z).length() < float(e.get("radius", 0.3)) + 0.3 or Vector2i(floori(p.x), floori(p.z)) == b:
			return false
	return not GenPlacement.log_over(logs, at)


## The ground a plant would root in at column (x, z): its top solid block,
## whether water stands on it (half a block or one block: deeper water roots
## nothing), and its y. Empty when nothing can root there.
static func _top(w: VoxelWorld, x: int, z: int) -> Dictionary:
	var y := w.surface_block_y(x, z)
	var b := w.ground_block(x, y, z)   # a half-height block roots like its full block
	if b == VoxelDefs.SUBDIV:
		return {}
	var above := w.get_block(x, y + 1, z)
	var wet := above == VoxelDefs.WATER
	if wet and (w.get_block(x, y + 2, z) == VoxelDefs.WATER or w.is_wet_half(x, y, z)):
		return {}
	if w.is_wet_half(x, y, z):
		if above != VoxelDefs.AIR:
			return {}
		wet = true   # the shallow ring at the water's edge (question 920)
	if not wet and above != VoxelDefs.AIR:
		return {}
	return {"block": b, "y": y, "wet": wet}


# --- grass creeping back -----------------------------------------------------

const BARE_BLOCKS := [VoxelDefs.DIRT, VoxelDefs.CUT_DIRT, VoxelDefs.CUT_SOD]


## Columns the player edited (and their neighbours) become candidates for
## grass to creep back onto.
static func note_edits(a: GameAuthority) -> void:
	var bare: Dictionary = a.grass["bare"]
	for b in a.world.take_growth_edits():
		for d in [Vector2i.ZERO] + SIDES:
			var k: Vector2i = Vector2i(b.x, b.z) + d
			if not bare.has(k) and a.world.in_bounds_block(k.x, 0, k.y):
				bare[k] = a.clock.hours


## Keep farm plot b's column on the watch list, so an untended plot goes
## back to grass (Block, question 2245; Farming.go_wild).
static func watch(a: GameAuthority, b: Vector3i) -> void:
	var k := Vector2i(b.x, b.z)
	var bare: Dictionary = a.grass["bare"]
	if not bare.has(k):
		bare[k] = a.clock.hours


static func creep_chance(a: GameAuthority, ground: Vector3i, hours: float, c: Dictionary) -> float:
	var chance := float(c["creep_per_day"]) * hours / 24.0
	if Husbandry.dung_at(a, ground) > 0.0:
		chance *= float(c["dung_creep_mult"])
	return minf(chance, 1.0)


## Turn bare candidates back into grass (a worn trail's earth too, once it is
## left unused), or under the wildwood's trees into leaf litter each autumn
## (`litter_ground`, `litter_falls`): laid cut sod roots in after
## "sod_root_hours"; open dirt next to a grass block turns with chance
## "creep_per_day". A farm plot stays on the list until it goes back to
## grass, after a season untended (Farming.go_wild). Candidates that aren't
## bare dirt, sod or a plot are dropped.
static func creep_grass(a: GameAuthority, hours: float) -> int:
	var c := cfg()
	var bare: Dictionary = a.grass["bare"]
	var w := a.world
	var turned := 0
	for k in bare.keys():
		# Land no one has filled waits until it is filled again: reading it
		# here filled its column on this thread, 4 to 20 ms each (the bug
		# hunt, 2026-12-24: rock carvings cut in new regions far away put
		# their columns on this list, a hitch of 40 to 180 ms every check).
		if not w.filled.has(Vector2i(k.x >> 4, k.y >> 4)):
			continue
		var y := w.surface_block_y(k.x, k.y)
		var b := w.ground_block(k.x, y, k.y)
		if Farming.is_tilled(b):
			if Farming.go_wild(a, Vector3i(k.x, y, k.y)):
				bare.erase(k)
				turned += 1
			continue
		if not (b in BARE_BLOCKS or b == Trails.trail_earth()) or w.get_block(k.x, y + 1, k.y) != VoxelDefs.AIR:
			bare.erase(k)
			continue
		if Trails.holds(a, k):
			continue   # a trail in use: walkers keep it bare
		if b != VoxelDefs.CUT_SOD and litter_ground(a, k):
			# Under the wildwood's beeches and lindens bare ground takes litter,
			# not grass, and only as the leaves fall (Block, question 3307 (a)).
			if litter_falls(a, k, hours):
				Trails.lay_generated(w, k.x, y, k.y, Trails.litter())
				bare.erase(k)
				turned += 1
			continue
		var turn := false
		if b == VoxelDefs.CUT_SOD:
			turn = a.clock.hours - float(bare[k]) >= float(c["sod_root_hours"])
		elif _grass_beside(w, k, y):
			var chance := creep_chance(a, Vector3i(k.x, y, k.y), hours, c)
			turn = WorldGenerator.hash3(k.x, SALT + floori(a.clock.hours), k.y, 8191) < chance
		if turn:
			# Natural regrowth, like a game trail wearing in: a chunk no player
			# changed stays unchanged (not saved, can unload; a refill from
			# the generator gives grass there anyway).
			Trails.lay_generated(w, k.x, y, k.y, VoxelDefs.GRASS)
			bare.erase(k)
			# The new grass grows a stand in from nothing (TallGrass growth).
			a.grass["cut"][k] = a.clock.hours
			a.grass["version"] = int(a.grass["version"]) + 1
			turned += 1
	return turned


## Whether bare column k is leaf litter ground (Block, question 3307 (a)):
## the generator laid the wildwood's litter floor there, or a beech or linden
## stands within "litter" radius_m (data/plants.json "spread").
static func litter_ground(a: GameAuthority, k: Vector2i) -> bool:
	if a.world.has_column_data() and a.world.soil_at(k.x, k.y).x == Trails.litter():
		return true
	var lc: Dictionary = cfg().get("litter", {})
	var sp: Array = lc.get("species", [])
	if sp.is_empty():
		return false
	var at := Vector3(k.x + 0.5, a.world.surface_block_y(k.x, k.y) + 1.0, k.y + 0.5)
	for t in a.entities.near(at, float(lc.get("radius_m", 6.0)), "tree"):
		if sp.has(str((t as Dictionary).get("species", ""))):
			return true
	return false


## Whether litter covers bare litter ground k over the last `hours`: only in
## its "seasons" (autumn, as the leaves fall), with "per_day" chance a game day.
static func litter_falls(a: GameAuthority, k: Vector2i, hours: float) -> bool:
	var lc: Dictionary = cfg().get("litter", {})
	if not (lc.get("seasons", ["autumn"]) as Array).has(Calendar.season(a.clock.hours)):
		return false
	var chance := float(lc.get("per_day", 0.5)) * hours / 24.0
	return WorldGenerator.hash3(k.x, SALT + 7 + floori(a.clock.hours), k.y, 8191) < chance


static func _grass_beside(w: VoxelWorld, k: Vector2i, y: int) -> bool:
	for d in SIDES:
		var n: Vector2i = k + d
		if not w.in_bounds_block(n.x, 0, n.y):
			continue
		for dy in [-1, 0, 1]:
			if w.ground_block(n.x, y + dy, n.y) == VoxelDefs.GRASS and w.get_block(n.x, y + dy + 1, n.y) == VoxelDefs.AIR:
				return true
	return false
