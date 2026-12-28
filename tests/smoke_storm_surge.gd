extends RefCounted
## Smoke checks for storm surges (asked for by Kyle, 2026-12-24; questions
## 4804 to 4806): an onshore gale piles the sea up, real water comes over
## the low shore and drains again, fires under it go out, loose things wash
## off. Own file so parallel branches don't collide in smoke_test.gd; run
## from there with `t` = the smoke test. Makes its own world by the sea.


static func run(t) -> void:
	print("-- storm surges: the surge's height, the flood, what it wrecks, the drain")
	var c := StormSurge.cfg()
	var max_m := float(c["max_m"])
	# The surge's height from the wind (a fixed climate is calm: none).
	t.check(StormSurge.surge_m(100.0, {}, Vector2(1, 0)) == 0.0, "a calm, fixed climate brings no surge")
	var was_fixed := Climate.is_fixed()
	Climate.set_fixed(false)
	Climate.set_weather_override("gale")
	var dir: Vector2 = Wind.at(500.0)["dir"]
	var on := StormSurge.surge_m(500.0, {}, dir)
	var off := StormSurge.surge_m(500.0, {}, -dir)
	Climate.set_weather_override("storm")
	var storm := StormSurge.surge_m(500.0, {}, dir)
	Climate.set_weather_override("clear")
	var clear := StormSurge.surge_m(500.0, {}, dir)
	Climate.set_weather_override("")
	Climate.set_fixed(was_fixed)
	t.check(absf(on - max_m) < 0.05, "an onshore gale raises the sea about %.1f m over high tide (%.2f)" % [max_m, on])
	t.check(off > 0.0 and off < on * 0.4, "the same gale blowing offshore raises it far less (%.2f)" % off)
	t.check(storm > on * 0.2 and storm < on * 0.6, "a thunderstorm brings less than a gale (%.2f)" % storm)
	t.check(clear == 0.0, "fair weather brings none")

	# A world by the sea: a low shore.
	var seed: int = t.world.world_seed
	var lk := Basins.lake(Basins._near_sea(seed), seed)
	var toward := (Vector2(512.0, 512.0) - Vector2(lk.x, lk.y)).normalized()
	var shore := Vector2(lk.x, lk.y)
	for i in 600:
		shore = Vector2(lk.x, lk.y) + toward * (i * 4.0)
		if Basins.sea_dist_at(shore.x, shore.y, seed) >= 0.0:
			break
	var w := VoxelWorld.new()
	w.set_span(WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS + 2, WorldGenerator.SPAN_REGIONS + 2)
	w.generate(seed, true, [Vector3(shore.x, 0, shore.y)])
	w.ensure_regions_near([Vector3(shore.x, 0, shore.y)], 120.0)
	var at := Vector3(shore.x, 0.0, shore.y) + Vector3(toward.x, 0.0, toward.y) * 4.0
	w.prefill(w.columns_near(at, 48.0))
	var a := GameAuthority.new()
	var em := EntityManager.new()
	var clock := GameClock.new()
	a.setup(w, em, clock)
	a.wildlife = false
	a.people = false
	at.y = w.ground_height_at(at.x, at.z, VoxelWorld.ceiling_y())
	a.add_player(1, at + Vector3(0, 0.1, 0))
	var reach := int(c["player_reach_m"])
	c["player_reach_m"] = 24
	# A low column on the beach and one out at sea, a few metres off the shore.
	var land := Vector2i(-1, -1)
	var sea := Vector2i(-1, -1)
	var base := StormSurge.base_cell()
	for k in 40:
		var p := Vector2(shore.x, shore.y) + toward * (k - 12.0)
		var bx := floori(p.x)
		var bz := floori(p.y)
		var d := Sea.shore_dist(w, bx + 0.5, bz + 0.5)
		if d > 1.0 and land.x < 0 and w.water_surface(bx, bz) < 0 and floori(w.ground_height_at(bx + 0.5, bz + 0.5, VoxelWorld.ceiling_y()) * 2.0) <= base + 3:
			land = Vector2i(bx, bz)
		if d < -3.0 and d > -12.0 and w.water_surface(bx, bz) == Basins.SEA_LEVEL:
			sea = Vector2i(bx, bz)
	t.check(land.x >= 0 and sea.x >= 0, "the test shore has a low beach column and a sea column near it")
	if land.x < 0 or sea.x < 0:
		c["player_reach_m"] = reach
		return
	var ch := w.chunk_at(Vector3i(land.x >> 4, (base + 1) >> 5, land.y >> 4))
	var was_mod := ch.modified
	# A lit fire and a stick on the beach.
	var gy := w.ground_height_at(land.x + 0.5, land.y + 0.5, VoxelWorld.ceiling_y())
	var fire := Fires.make_fire(Vector3(land.x + 0.5, gy, land.y + 0.5))
	fire["stage"] = "fuel"
	var fid := em.add(fire)
	var iid := em.add({"type": "item", "item": "stick", "count": 1, "pos": Vector3(land.x + 0.5, gy, land.y + 0.5)})
	# The surge comes: 1.5 m over high tide.
	StormSurge.force(1.5)
	_walk(a)
	var sea_cells := 0
	var land_cells := 0
	for j in range(1, int(c["max_cells"]) + 1):
		if w.get_micro(sea.x * 2, base + j, sea.y * 2) == VoxelDefs.WATER:
			sea_cells += 1
		if w.get_micro(land.x * 2, base + j, land.y * 2) == VoxelDefs.WATER:
			land_cells += 1
	t.check(sea_cells >= 2, "the sea stands higher by the shore in the surge (%d cells over its top)" % sea_cells)
	t.check(land_cells >= 1 and w.get_micro(land.x * 2, base + 5, land.y * 2) != VoxelDefs.WATER,
		"real water comes over the low beach, up to the surge's level (%d cells)" % land_cells)
	t.check(ch.modified == was_mod, "the flood is a quiet edit: the chunk isn't marked changed by it")
	t.check(str(em.get_entity(fid).get("stage", "")) == "out", "a fire on the flooded beach goes out")
	var stick := em.get_entity(iid)
	t.check(stick.is_empty() or not StormSurge.flooded(w, stick["pos"]), "a stick on the flooded beach washes off, ashore further up or lost")
	t.check(Swimming.surface_at(w, Vector3(land.x + 0.5, gy + 0.05, land.y + 0.5)) > gy + 0.2, "a player on the beach stands in the flood's water")
	# Its surface is one smooth slope, not a wall where its cells end (Kyle,
	# 2026-12-26: "broken water", straight strips of bare bed out at sea).
	var worst := 0.0
	var seen := 0
	var high := 0.0
	var out := (Vector2(sea.x - land.x, sea.y - land.y)).normalized()
	for side in [out, out.rotated(0.6), out.rotated(-0.6)]:
		var last := NAN
		for k in range(0, 40):
			var q := Vector2(sea.x + 0.5, sea.y + 0.5) + (side as Vector2) * float(k)
			if not w.filled.has(Vector2i(floori(q.x) >> 4, floori(q.y) >> 4)) or not Sea.at(w, floori(q.x), floori(q.y)):
				last = NAN
				continue
			var sy := Swimming.surface_at(w, Vector3(q.x, Basins.SEA_LEVEL + 0.6, q.y))
			if is_finite(last) and is_finite(sy):
				worst = maxf(worst, absf(sy - last))
				seen += 1
			high = maxf(high, sy - Basins.SEA_LEVEL - 1.0)
			last = sy
	t.check(seen > 30 and high > 0.7 and worst < 0.35, "the raised sea slopes away with no step (%.2f m high, at most %.2f m a metre, %d places)" % [high, worst, seen])
	var marked := 0
	var plain := 0
	for cy in 2:
		var water: Array = ChunkMesher.build(w.snapshot_for_mesh(Vector3i(sea.x >> 4, (Basins.SEA_LEVEL >> 4) + cy, sea.y >> 4)))["water"]
		if water.is_empty():
			continue
		var wv: PackedVector3Array = water[Mesh.ARRAY_VERTEX]
		var wc: PackedColorArray = water[Mesh.ARRAY_COLOR]
		for i in wv.size():
			if wv[i].y + ((Basins.SEA_LEVEL >> 4) + cy) * 16.0 > Basins.SEA_LEVEL + 1.5:
				marked += 1 if wc[i].g > 0.5 else 0
				plain += 0 if wc[i].g > 0.5 else 1
	t.check(marked > 0 and plain == 0, "the mesher marks the surge's water, so it is drawn at the surge's height (%d corners, %d missed)" % [marked, plain])
	# The storm passes: the water drains away.
	StormSurge.force(0.0)
	_walk(a)
	var left := 0
	for col in [land, sea]:
		for j in range(1, int(c["max_cells"]) + 1):
			if w.get_micro(col.x * 2, base + j, col.y * 2) == VoxelDefs.WATER:
				left += 1
	t.check(left == 0, "after the storm the surge's water drains away (%d cells left)" % left)
	# With no surge about, a pool someone made on the beach is their own.
	StormSurge.set_cells(w, land.x, land.y, 4)
	var pool := Swimming.surface_at(w, Vector3(land.x + 0.5, Basins.SEA_LEVEL + 2.6, land.y + 0.5))
	t.check(not StormSurge.up(w) and absf(pool - Basins.SEA_LEVEL - 3.0) < 0.01, "in quiet weather a pool on the beach stands at its own top (%.2f)" % pool)
	StormSurge.set_cells(w, land.x, land.y, 0)
	# The player walks off: water laid where they were drains too.
	StormSurge.force(1.5)
	_walk(a)
	a.players[1]["pos"] = at + Vector3(toward.x, 0.0, toward.y) * 400.0
	a.clock.hours += 1.0
	_walk(a)
	var behind := 0
	for j in range(1, int(c["max_cells"]) + 1):
		if w.get_micro(land.x * 2, base + j, land.y * 2) == VoxelDefs.WATER:
			behind += 1
	t.check(behind == 0, "water laid round a player who walked inland drains away behind them")
	_on_the_move(t, a, w, Vector2(shore.x, shore.y), toward)
	StormSurge.force(NAN)
	c["player_reach_m"] = reach


## A player on the move (Kyle, 2026-12-26: long straight walls of raised
## water out at sea, the squares laid behind him as he flew along a coast in
## a storm): a walk cut short starts again from the sea, the water behind
## drains while the next walk is still going, and it counts as the surge's
## for as long as any of it is left.
static func _on_the_move(t, a: GameAuthority, w: VoxelWorld, shore: Vector2, toward: Vector2) -> void:
	var c := StormSurge.cfg()
	var p1 := shore - toward * 30.0
	var p2 := shore - toward * 62.0
	for q in [p1, p2]:
		w.prefill(w.columns_near(Vector3(q.x, 0.0, q.y), 48.0))
	var c1 := Vector2i(floori(p1.x), floori(p1.y))
	var c2 := Vector2i(floori(p2.x), floori(p2.y))
	var open := StormSurge._kind(w, c1.x, c1.y) == 1 and StormSurge._kind(w, c2.x, c2.y) == 1
	t.check(open, "the test sea is open water 30 m and 62 m out from the shore")
	if not open:
		return
	# Out to the first place, the walk done: water stands there.
	a.players[1]["pos"] = Vector3(p1.x, Basins.SEA_LEVEL + 1.0, p1.y)
	a.clock.hours += 1.0
	_walk(a)
	var r := int(c["player_reach_m"])
	var old_cols: Array[Vector2i] = []
	for dz in range(-r, r + 1, 4):
		for dx in range(-r, r + 1, 4):
			var col := c1 + Vector2i(dx, dz)
			if (absi(col.x - c2.x) > r + 9 or absi(col.y - c2.y) > r + 9) and _cells(w, col) > 0:
				old_cols.append(col)
	t.check(old_cols.size() > 8 and StormSurge.up(w), "the surge's water stands round a player out at sea (%d columns looked at)" % old_cols.size())
	# A step towards the second place, its walk cut short after the sea's part.
	a.players[1]["pos"] = Vector3(lerpf(p1.x, p2.x, 0.5), Basins.SEA_LEVEL + 1.0, lerpf(p1.y, p2.y, 0.5))
	a.clock.hours += float(c["update_h"]) + 0.01
	var cut := false
	for i in 4000:
		StormSurge.step(a)
		var st: Dictionary = a.surge.get(1, {})
		if int(st.get("i", -1)) < 0:
			break
		if int(st.get("phase", 0)) >= 1:
			cut = true
			break
	t.check(cut, "a walk can be caught part way, after the sea's columns")
	# On to the second place before it is done.
	a.players[1]["pos"] = Vector3(p2.x, Basins.SEA_LEVEL + 1.0, p2.y)
	a.clock.hours += float(c["update_h"]) + 0.01
	var before := 0
	for col in old_cols:
		before += 1 if _cells(w, col) > 0 else 0
	var drained_busy := false
	for i in 400:
		StormSurge.step(a)
		if int((a.surge.get(1, {}) as Dictionary).get("i", -1)) < 0:
			break
		var now := 0
		for col in old_cols:
			now += 1 if _cells(w, col) > 0 else 0
		if now < before:
			drained_busy = true
			break
	t.check(drained_busy, "the water behind a moving player drains while the next walk is still going")
	# While any of it is left it is the surge's water, whatever the lift round the players says.
	var was_on := {}
	for pid in w.surge_spots:
		was_on[pid] = w.surge_spots[pid]["on"]
		w.surge_spots[pid]["on"] = false
	t.check(w.surge_laid and StormSurge.up(w), "water waiting to be drained still counts as the surge's, so it is drawn level and not as walls")
	for pid in was_on:
		w.surge_spots[pid]["on"] = was_on[pid]
	_walk(a)
	t.check(_cells(w, c2) >= 2, "a walk that follows one cut short still raises the sea round the player (%d cells)" % _cells(w, c2))
	var behind := 0
	for col in old_cols:
		behind += 1 if _cells(w, col) > 0 else 0
	t.check(behind == 0, "and nothing is left standing where they were (%d columns)" % behind)
	StormSurge.force(0.0)
	_walk(a)
	t.check(_cells(w, c2) == 0 and not w.surge_laid and not StormSurge.up(w), "with the storm over and all of it drained, no surge is up")


## The surge's water cells over the sea's top in block column `col`.
static func _cells(w: VoxelWorld, col: Vector2i) -> int:
	var n := 0
	for j in range(1, int(StormSurge.cfg()["max_cells"]) + 1):
		if w.get_micro(col.x * 2, StormSurge.base_cell() + j, col.y * 2) == VoxelDefs.WATER:
			n += 1
	return n


## Step the surge until every walk and drain is done.
static func _walk(a: GameAuthority) -> void:
	a.clock.hours += float(StormSurge.cfg()["update_h"]) + 0.01
	for i in 4000:
		StormSurge.step(a)
		var busy := false
		for pid in a.players:
			if int((a.surge.get(pid, {}) as Dictionary).get("i", -1)) >= 0:
				busy = true
		for rec in (a.surge.get("laid", {}) as Dictionary).values():
			if int(rec[0]) < 256 or int(rec[1]) != int(a.surge.get("ver", 0)):
				busy = true
		if not busy and i > 0:
			StormSurge.step(a)   # the drawn surface follows the water just laid
			return
