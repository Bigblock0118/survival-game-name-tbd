extends RefCounted
## Smoke checks for bird cliffs (Kyle, question 4956): nest ledges part way
## down some high sea cliffs, with gull nests on them, that can't be walked or
## jumped to and are reached by a rope ladder from the top. Own file so
## parallel branches don't collide in smoke_test.gd.

const SEED := 12345   # as the sea cliff checks: its nearest cliffs are easy to find
const LEDGE_RUN := 80   # ledge columns within 24 m that make a stretch worth testing


static func run(t) -> void:
	print("-- bird cliffs: nest ledges on sea cliffs")
	_shape(t)
	var at := _find_ledge()
	t.check(at != Vector2.INF, "found a sea cliff with a nest ledge")
	if at == Vector2.INF:
		return
	var w := VoxelWorld.new()
	w.set_span(WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS + 2, WorldGenerator.SPAN_REGIONS + 2)
	w.generate(SEED, true, [Vector3(at.x, 0, at.y)])
	w.ensure_regions_near([Vector3(at.x, 0, at.y)], 200.0)
	var a: GameAuthority = t.authority
	var was: VoxelWorld = a.world
	var was_h: float = a.clock.hours
	a.world = w
	_nests(t, a, w, at)
	a.world = was
	a.clock.hours = was_h
	w.free()


static func _shape(t) -> void:
	t.check(TidePools.LEDGE_MIN_H - TidePools.LEDGE_DROP >= 3.0, "a ledge lies too high over the cliff's foot to jump to")
	t.check(float(TidePools.LEDGE_DROP) <= RopeLadders.length_of("rope_ladder"), "a rope ladder from the top reaches a ledge")
	t.check(not TidePools.ledge(0.5, 0.5, SEED, 2.0, TidePools.LEDGE_MIN_H - 0.5), "a low cliff has no ledge")
	t.check(not TidePools.ledge(0.5, 0.5, SEED, TidePools.CLIFF_FOOT_M + TidePools.LEDGE_IN_M + 0.5, 12.0), "a ledge runs only along the face")


## A spot on a shore where a high cliff has a ledge line: a cliff's face
## first (as the sea cliff checks find one), then the ledge band round it. The
## first with a good run of ledge (LEDGE_RUN columns), else the longest found:
## the coasts are long, and a scrap of ledge has few nests under a top edge.
static func _find_ledge() -> Vector2:
	var lk := Basins.lake(Basins._near_sea(SEED), SEED)
	var tried: Array[Vector2] = []
	var best := Vector2.INF
	var most := 0
	for i in 40000:
		var ang := i * 0.0007 * TAU
		var rr := 100.0 + (i % 200) * 12.0
		var p := Vector2(lk.x, lk.y) + Vector2(cos(ang), sin(ang)) * rr
		if absf(Basins.sea_dist_at(p.x, p.y, SEED)) > 8.0 or TidePools.cliff_h(p.x, p.y, SEED) < TidePools.LEDGE_MIN_H + 1.0:
			continue
		if tried.any(func(q: Vector2) -> bool: return q.distance_to(p) < 48.0):
			continue
		tried.append(p)
		var first := Vector2.INF
		var n := 0
		for dz in range(-24, 25):
			for dx in range(-24, 25):
				var c := Vector2(floorf(p.x) + dx + 0.5, floorf(p.y) + dz + 0.5)
				var ch := TidePools.cliff_h(c.x, c.y, SEED)
				if ch >= TidePools.LEDGE_MIN_H + 1.0 and TidePools.ledge(c.x, c.y, SEED, Basins.sea_dist_at(c.x, c.y, SEED), ch):
					n += 1
					if first == Vector2.INF:
						first = c
		if n > most:
			most = n
			best = first
		if n >= LEDGE_RUN or tried.size() >= 24:
			break
	return best


static func _nests(t, a: GameAuthority, w: VoxelWorld, at: Vector2) -> void:
	var sl := Basins.SEA_LEVEL
	var on_ledge: Array = []
	for ge in w.generated_entities:
		var e: Dictionary = ge
		if str(e.get("species", "")) != "gull_nest":
			continue
		var p: Vector3 = e["pos"]
		var sdist := Basins.sea_dist_at(floorf(p.x) + 0.5, floorf(p.z) + 0.5, SEED)
		if sdist > 0.0 and TidePools.ledge(floorf(p.x) + 0.5, floorf(p.z) + 0.5, SEED, sdist, TidePools.cliff_h(floorf(p.x) + 0.5, floorf(p.z) + 0.5, SEED)) \
				and Vector2(p.x, p.z).distance_to(at) < 200.0:
			on_ledge.append(e)
	t.check(on_ledge.size() >= 1, "gull nests lie on the cliff ledges near there (%d)" % on_ledge.size())
	if on_ledge.is_empty():
		return
	var high := 0
	var walkable := 0
	for e in on_ledge:
		var p: Vector3 = e["pos"]
		var x := floori(p.x)
		var z := floori(p.z)
		if w.gen_height(x, z) >= sl + 3:
			high += 1
		if _walks_off(w, Vector2i(x, z)):
			walkable += 1
	t.check(high == on_ledge.size(), "every ledge nest is well over the sea (%d of %d)" % [high, on_ledge.size()])
	t.check(walkable * 10 <= on_ledge.size(), "a ledge can't be walked or jumped off to the foot or the top (%d of %d could)" % [walkable, on_ledge.size()])
	# A rope ladder pegged at the top edge over a ledge comes down to it.
	var hung := false
	for e in on_ledge:
		var p: Vector3 = e["pos"]
		if _ladder_down_to(w, Vector2i(floori(p.x), floori(p.z))):
			hung = true
			break
	t.check(hung, "a rope ladder hangs from the cliff's top down to a ledge")
	# Eggs are taken as from an island nest, in their season.
	var nest: Dictionary = (on_ledge[0] as Dictionary).duplicate(true)
	a.clock.hours = _hour_in_month(int((GameData.plant("gull_nest")["months"]["eggs"] as Array)[0]))
	nest.erase("young")
	var had: Vector3 = a.players[1]["pos"]
	var had_inv: Dictionary = a.players[1]["inv"]
	a.players[1]["inv"] = Inventory.create()
	a.players[1]["pos"] = nest["pos"]
	var was_fixed := Climate.is_fixed()
	Climate.set_fixed(false)
	var id := a.entities.add(nest)
	var r := Gathering.gather_plant(a, 1, id, a.entities.get_entity(id))
	var eggs := Inventory.count_item(a.players[1]["inv"], "gull_egg")
	t.check(bool(r.get("ok", false)) and eggs > 0, "a ledge nest gives gull eggs (%d; %s)" % [eggs, str(r.get("reason", ""))])
	a.entities.remove(id)
	Climate.set_fixed(was_fixed)
	a.players[1]["inv"] = had_inv
	a.players[1]["pos"] = had


## Can someone on column `from` walk (steps of a block or less, a jump) to the
## cliff's foot or its top?
static func _walks_off(w: VoxelWorld, from: Vector2i) -> bool:
	var start := w.gen_height(from.x, from.y)
	var seen := {from: true}
	var queue: Array[Vector2i] = [from]
	while not queue.is_empty() and seen.size() < 400:
		var c: Vector2i = queue.pop_back()
		var h := w.gen_height(c.x, c.y)
		if h >= start + TidePools.LEDGE_DROP or h <= Basins.SEA_LEVEL:
			return true
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if not seen.has(n) and absi(w.gen_height(n.x, n.y) - h) <= 1:
				seen[n] = true
				queue.append(n)
	return false


## Is there a top edge beside ledge column `c` from which a rope ladder lets
## down onto the ledge?
static func _ladder_down_to(w: VoxelWorld, c: Vector2i) -> bool:
	var ledge_y := w.gen_height(c.x, c.y)
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var top: Vector2i = c + d
		var h := w.gen_height(top.x, top.y)
		if h - ledge_y < 2:
			continue
		# The top block's upper micro cell on the side facing the ledge.
		var mc := Vector3i(top.x * 2 + (0 if d.x > 0 else 1), h * 2 + 1, top.y * 2 + (0 if d.y > 0 else 1))
		var plan := RopeLadders.plan(w, {"kind": "voxel", "normal": Vector3i(0, 1, 0), "micro": mc},
				Vector3(-d.x, 0.0, -d.y), "rope_ladder")
		if bool(plan.get("ok", false)) and absf((plan["pos"] as Vector3).y - float(plan["len"]) - float(ledge_y + 1)) < 0.6:
			return true
	return false


## A game hour in month m (0 early spring to 11 late winter) of the first year.
static func _hour_in_month(m: int) -> float:
	for d in 400:
		var h := float(d) * 24.0 + 12.0
		if Calendar.month(h) == m:
			return h + Calendar.month_days() * 6.0
	return 0.0
