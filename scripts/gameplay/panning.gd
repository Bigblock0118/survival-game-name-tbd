class_name Panning
extends RefCounted
## Panning for copper (M8 copper bridge, asked for by Block, 2026-12-18).
## Right-click stream water with a panning dish where the bed under it is
## gravel or sand: each right-click is a swirl, and a full panful washes out
## malachite grains (and now and then a native copper nugget), as much as the
## bed holds. Every panful says what showed in the tail of the pan, so a
## prospector can follow the colour upstream to the ore. Numbers in
## data/metal.json "placer" and "panning".
##
## Where the copper is (placer deposits): `richness` follows the current
## upstream from the spot and counts the copper ore lying just under the
## generated surface along the way (Geology puts it at faults and the
## sandstone-shale contact), nearer ore counting more. It reads only the
## generator's column data (flow_at, gen_height, gen_block), never blocks, so
## it fills no chunks. Every panful (and later each sluice load) from a bed
## cell works it a little poorer (the authority's `work`, under "pan").

const ITEM := "panning_dish"


static func cfg() -> Dictionary:
	return GameData.metal_cfg("panning")


static func pcfg() -> Dictionary:
	return GameData.metal_cfg("placer")


static func is_pan(item_id: String) -> bool:
	return item_id == ITEM


## Right-clicking water with the dish: the authority pans.
static func wants(item_id: String, target: Dictionary) -> bool:
	return is_pan(item_id) and target.get("kind", "") == "water"


# --- the bed and its copper -----------------------------------------------------

## [bed micro cell, depth in metres] under the water micro cell mc, or
## [Vector3i(-1, -1, -1), 0] when there's no solid bed close below.
static func bed_under(w: VoxelWorld, mc: Vector3i) -> Array:
	var top := mc
	while w.get_micro(top.x, top.y + 1, top.z) == VoxelDefs.WATER and top.y - mc.y < 16:
		top.y += 1
	var b := mc
	while w.get_micro(b.x, b.y, b.z) == VoxelDefs.WATER and mc.y - b.y < 16:
		b.y -= 1
	if not VoxelDefs.solid(w.get_micro(b.x, b.y, b.z)):
		return [Vector3i(-1, -1, -1), 0.0]
	return [b, float(top.y - b.y) * VoxelDefs.MICRO_SIZE]


## True when the material m can be panned (sand or gravel, loose or not).
static func pannable(m: int, beds: Array) -> bool:
	for name in beds:
		if BlockRegistry.id(str(name)) == m:
			return true
	return false


## Copper ore blocks within reach_m of column (x, z), down to ore_depth
## below its generated surface.
static func _ore_near(w: VoxelWorld, ore: int, grey: int, x: int, z: int, reach: int, depth: int) -> int:
	var n := 0
	for dz in range(-reach, reach + 1, maxi(1, reach)):
		for dx in range(-reach, reach + 1, maxi(1, reach)):
			var h := w.gen_height(x + dx, z + dz)
			if h < 0:
				continue
			for y in range(h, maxi(0, h - depth), -1):
				var b := w.gen.gen_block(x + dx, y, z + dz)
				if b == ore or b == grey:
					n += 1
	return n


## 0-1: how much copper the stream bed at column (x, z) holds before any
## working, from the copper ore the water passes on its way down to it.
static func richness(w: VoxelWorld, x: int, z: int) -> float:
	var c := pcfg()
	if w.gen == null:
		return 0.0
	var ore := BlockRegistry.id("copper_ore")
	var grey := BlockRegistry.id("grey_copper_ore")   # the same veins shed both
	var min_flow := float(c.get("min_flow", 0.02))
	var step := float(c.get("step_m", 8.0))
	var decay := maxf(1.0, float(c.get("decay_m", 90.0)))
	var reach := int(c.get("reach_m", 3))
	var depth := int(c.get("ore_depth", 6))
	var p := Vector2(x + 0.5, z + 0.5)
	var dist := 0.0
	var total := 0.0
	var still := w.flow_at(x, z).length() < min_flow
	for i in int(c.get("steps", 25)):
		var cx := floori(p.x)
		var cz := floori(p.y)
		total += float(_ore_near(w, ore, grey, cx, cz, reach, depth)) * exp(-dist / decay)
		var f := w.flow_at(cx, cz)
		if f.length() < min_flow:
			break
		p -= f.normalized() * step
		dist += step
	var r := 1.0 - exp(-total / maxf(0.001, float(c.get("scale", 6.0))))
	if still:
		r *= float(c.get("still_mult", 0.3))
	return clampf(r, 0.0, 1.0)


## The stream tin settings (data/metal.json "tin").
static func tcfg() -> Dictionary:
	return GameData.metal_cfg("tin")


## 0-1: how much tin stone lies in the granite under column (x, z): thin
## veins in a band inside a granite dome's edge (Geology.moor_in), in streaks.
static func tin_vein(d: PackedFloat32Array, x: int, z: int, strata: FastNoiseLite) -> float:
	var mt := Geology.moor_in(d, x, z, strata)
	if mt <= 0.0:
		return 0.0
	var band: Array = tcfg().get("vein_band", [0.03, 0.12, 0.35, 0.55])
	var ring := smoothstep(float(band[0]), float(band[1]), mt) * (1.0 - smoothstep(float(band[2]), float(band[3]), mt))
	var streak := clampf(0.55 + strata.get_noise_2d(x * 2.4 + 900.0, z * 2.4 - 700.0) * 0.9, 0.0, 1.0)
	return ring * streak


## 0-1: how much tin stone the stream bed at column (x, z) holds before any
## working (Block, question 2511: stream tin below a granite dome). Like
## `richness`, the current is followed upstream and the tin veins it passes
## are counted, nearer ones more. Reads only the generator's data.
static func tin_richness(w: VoxelWorld, x: int, z: int) -> float:
	if w.gen == null:
		return 0.0
	var c := tcfg()
	var pc := pcfg()
	var sd: int = w.world_seed
	var min_flow := float(pc.get("min_flow", 0.02))
	var step := float(c.get("step_m", 8.0))
	var decay := maxf(1.0, float(c.get("decay_m", 120.0)))
	var steps := int(c.get("steps", 40))
	# No dome within the walk's reach: no tin (the common case, and cheap).
	var far := step * steps + Geology.REGION
	var near := false
	for d in _domes(sd, Vector2(x, z), far):
		if absf(d.x - x) < far and absf(d.y - z) < far:
			near = true
	if not near:
		return 0.0
	var strata: FastNoiseLite = Geology.noises(sd)[0]
	var p := Vector2(x + 0.5, z + 0.5)
	var dist := 0.0
	var total := 0.0
	var still := w.flow_at(x, z).length() < min_flow
	for i in steps:
		var cx := floori(p.x)
		var cz := floori(p.y)
		var dome := Geology.dome_of(floori(float(cx) / Geology.REGION), floori(float(cz) / Geology.REGION), sd)
		if not dome.is_empty():
			total += tin_vein(dome, cx, cz, strata) * exp(-dist / decay)
		var f := w.flow_at(cx, cz)
		if f.length() < min_flow:
			break
		p -= f.normalized() * step
		dist += step
	var r := 1.0 - exp(-total / maxf(0.001, float(c.get("scale", 2.5))))
	if still:
		r *= float(pc.get("still_mult", 0.3))
	return clampf(r, 0.0, 1.0)


## Candidate dome middles within panning reach, as [x, z] each.
static func _domes(world_seed: int, point: Vector2, reach: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var d := Geology.domes_near(world_seed, point, reach)
	for i in range(0, d.size(), 3):
		out.append(Vector2(d[i], d[i + 1]))
	return out


## Tin richness left after the loads already washed from this bed cell.
static func tin_left(a: GameAuthority, x: int, z: int) -> float:
	var n := float(a.work.get(cell_key(x, z), 0.0))
	return tin_richness(a.world, x, z) * exp(-n / maxf(1.0, float(pcfg().get("worked_loads", 60.0))))


## What a panful from a bed with this much tin shows ("" below the faintest).
static func tin_reading(r: float) -> String:
	for rd in tcfg().get("readings", []):
		if r >= float(rd.get("min", 0.0)):
			return str(rd.get("text", ""))
	return ""


## Black tin sand a load at tin richness r leaves (a fraction is rolled).
static func tin_roll(r: float, rng: RandomNumberGenerator) -> int:
	return roll(r, float(tcfg().get("sand", 2.0)), 0.0, rng).x


## The work key of the bed cell holding column (x, z).
static func cell_key(x: int, z: int) -> String:
	var m := maxi(1, int(pcfg().get("cell_m", 4)))
	return GameAuthority.work_key("pan", Vector3i(floori(x / float(m)), 0, floori(z / float(m))))


## Richness left after the loads already washed from this bed cell.
static func pay_left(a: GameAuthority, x: int, z: int) -> float:
	var n := float(a.work.get(cell_key(x, z), 0.0))
	return richness(a.world, x, z) * exp(-n / maxf(1.0, float(pcfg().get("worked_loads", 60.0))))


## Count one load washed from the bed at column (x, z).
static func work_bed(a: GameAuthority, x: int, z: int, loads := 1.0) -> void:
	var k := cell_key(x, z)
	a.work[k] = float(a.work.get(k, 0.0)) + loads


## What a panful from a bed this rich looks like (data/metal.json readings).
static func reading(r: float) -> String:
	for rd in cfg().get("readings", []):
		if r >= float(rd.get("min", 0.0)):
			return str(rd.get("text", ""))
	return ""


## [grains, nuggets] from one load at richness r: grains_per x r, the
## fraction rolled; a nugget with chance nugget x r. rng decides.
static func roll(r: float, grains_per: float, nugget: float, rng: RandomNumberGenerator) -> Vector2i:
	var g := grains_per * r
	var n := int(floorf(g))
	if rng.randf() < g - float(n):
		n += 1
	var k := 1 if rng.randf() < nugget * r else 0
	return Vector2i(n, k)


## A random generator for a load at column (x, z) now, so a test or a replay
## gets the same panful from the same inputs.
static func rng_for(a: GameAuthority, x: int, z: int, salt: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([x, z, salt, int(a.work.get(cell_key(x, z), 0.0) * 10.0), int(a.clock.hours * 60.0)])
	return rng


## Give the player n of an item, dropping what doesn't fit at pos.
static func give_or_drop(a: GameAuthority, pid: int, item: String, n: int, pos: Vector3, q := -1.0) -> void:
	if n <= 0:
		return
	var st := Quality.make_stack(item, n)
	if q >= 0.0:
		st["q"] = q
	var got := a.give_stack(pid, st)
	if got < n:
		var rest := st.duplicate(true)
		rest["count"] = n - got
		a._spawn_item(rest, pos)


# --- panning ----------------------------------------------------------------------

## One swirl of the pan at the water aimed at.
static func use(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null or not is_pan(st["item"]):
		return a._fail(pid, "")
	var mc: Vector3i = target.get("micro", Vector3i.ZERO)
	if a.world.get_micro(mc.x, mc.y, mc.z) != VoxelDefs.WATER:
		return a._fail(pid, "There's no water there.")
	if not a._in_reach(pid, GameAuthority.micro_center(mc)):
		return a._fail(pid, "Too far away.")
	var c := cfg()
	var ore := str(GameData.metal_cfg("crushed").get("item", "crushed_ore"))
	if Inventory.count_item(a.inventory(pid), ore) > 0:
		return wash_crushed(a, pid, st, mc, ore)   # crushed ore is washed first (Block, question 601)
	var tin_sand := str(tcfg().get("item", "tin_sand"))
	if Inventory.count_item(a.inventory(pid), tin_sand) >= maxi(1, int(tcfg().get("wash_takes", 2))):
		return wash_tin(a, pid, st, mc, tin_sand)   # enough black sand for a panful: wash it clean
	var bd := bed_under(a.world, mc)
	var bed: Vector3i = bd[0]
	if bed.y < 0 or float(bd[1]) > float(c.get("max_depth_m", 1.5)) + 0.001:
		return a._fail(pid, "Too deep to scoop up the bed here. Pan in the shallows.")
	if not pannable(a.world.get_micro(bed.x, bed.y, bed.z), c.get("beds", [])):
		return a._fail(pid, "The bed here isn't sand or gravel. Pan where the stream drops its gravel.")
	var x := bed.x >> 1
	var z := bed.z >> 1
	var at := "%d,%d" % [x, z]
	var p: Dictionary = st.get("pan", {})
	if str(p.get("at", "")) != at:
		p = {"at": at, "n": 0}
	p["n"] = int(p["n"]) + 1
	var need := maxi(1, int(c.get("swirls", 5)))
	if int(p["n"]) < need:
		st["pan"] = p
		a.inventory_changed.emit(pid)
		return {"ok": true, "action": "pan", "progress": float(p["n"]) / need}
	st.erase("pan")
	var r := pay_left(a, x, z)
	var tr0 := tin_left(a, x, z)
	var got := roll(r, float(c.get("grains", 2.5)), float(c.get("nugget", 0.06)), rng_for(a, x, z, pid))
	work_bed(a, x, z)
	var pos := GameAuthority.micro_center(mc)
	give_or_drop(a, pid, "malachite_grains", got.x, pos)
	give_or_drop(a, pid, "native_copper", got.y, pos)
	var rt := tr0
	var tin := tin_roll(rt, rng_for(a, x, z, pid * 7 + 3))
	give_or_drop(a, pid, tin_sand, tin, pos)
	a._wear_held(pid, ITEM, -1, {"ok": true})
	var found := ""
	if got.y > 0:
		found = " You pick out a nugget of native copper"
		found += " and %d malachite grain%s." % [got.x, "" if got.x == 1 else "s"] if got.x > 0 else "."
	elif got.x > 0:
		found = " You pick out %d malachite grain%s." % [got.x, "" if got.x == 1 else "s"]
	var tin_text := tin_reading(rt)
	if tin > 0:
		tin_text += " You keep %d handful%s of black tin sand." % [tin, "" if tin == 1 else "s"]
	a.feedback.emit(pid, reading(r) + found + ((" " + tin_text) if tin_text != "" else ""))
	ProspectFinds.on_pan(a, pid, pos, r, got.y, rt)   # a good find marks itself on the maps you carry (Block, 2026-12-27)
	return {"ok": true, "action": "pan", "progress": 1.0, "completed": true, "grains": got.x, "nuggets": got.y, "richness": r, "tin": tin, "tin_richness": rt}


## One swirl of a panful of black tin sand (carried) in any water: a full
## panful washes `wash_takes` of it down to one washed tin stone
## (data/metal.json "tin"; the moor's tin draft: grains come out mixed with
## sand and are washed before smelting).
static func wash_tin(a: GameAuthority, pid: int, st: Dictionary, mc: Vector3i, sand: String) -> Dictionary:
	var c := cfg()
	var p: Dictionary = st.get("pan", {})
	if str(p.get("at", "")) != sand:
		p = {"at": sand, "n": 0}
	p["n"] = int(p["n"]) + 1
	var need := maxi(1, int(c.get("swirls", 5)))
	if int(p["n"]) < need:
		st["pan"] = p
		a.inventory_changed.emit(pid)
		return {"ok": true, "action": "pan", "progress": float(p["n"]) / need}
	st.erase("pan")
	var takes := maxi(1, int(tcfg().get("wash_takes", 2)))
	Inventory.take_item(a.inventory(pid), sand, takes)
	give_or_drop(a, pid, str(tcfg().get("washed", "tin_stone")), 1, GameAuthority.micro_center(mc))
	a._wear_held(pid, ITEM, -1, {"ok": true})
	a.inventory_changed.emit(pid)
	a.feedback.emit(pid, "You wash the black sand: the light sand swirls away and the heavy tin stone stays in the pan.")
	return {"ok": true, "action": "pan", "progress": 1.0, "completed": true, "tin_stone": 1, "washed_tin": true}


## One swirl of a panful of crushed ore (carried) in any water: the bed doesn't
## matter. A full panful uses one crushed ore and gives malachite grains and
## sometimes a nugget (data/metal.json "crushed").
static func wash_crushed(a: GameAuthority, pid: int, st: Dictionary, mc: Vector3i, ore: String) -> Dictionary:
	var c := cfg()
	var p: Dictionary = st.get("pan", {})
	if str(p.get("at", "")) != ore:
		p = {"at": ore, "n": 0}
	p["n"] = int(p["n"]) + 1
	var need := maxi(1, int(c.get("swirls", 5)))
	if int(p["n"]) < need:
		st["pan"] = p
		a.inventory_changed.emit(pid)
		return {"ok": true, "action": "pan", "progress": float(p["n"]) / need}
	st.erase("pan")
	Inventory.take_item(a.inventory(pid), ore, 1)
	var oc := GameData.metal_cfg("crushed")
	var got := roll(1.0, float(oc.get("grains", 3.0)), float(oc.get("nugget", 0.03)), rng_for(a, mc.x, mc.z, pid * 13 + 5))
	var pos := GameAuthority.micro_center(mc)
	give_or_drop(a, pid, "malachite_grains", got.x, pos)
	give_or_drop(a, pid, "native_copper", got.y, pos)
	a._wear_held(pid, ITEM, -1, {"ok": true})
	a.inventory_changed.emit(pid)
	var what := "%d malachite grain%s" % [got.x, "" if got.x == 1 else "s"]
	if got.y > 0:
		what += " and a nugget of native copper"
	a.feedback.emit(pid, "You wash a panful of crushed ore: the grey rock dust swirls away and %s stay in the pan." % what)
	return {"ok": true, "action": "pan", "progress": 1.0, "completed": true, "grains": got.x, "nuggets": got.y, "crushed": true}


# --- right click (RmbTable) ----------------------------------------------


static func rmb_pan() -> RmbRow:
	return RmbRow.make("water.pan",
		func(c: RmbClick) -> bool: return Panning.wants(c.item, c.target),
		func(c: RmbClick) -> Dictionary: return Panning.use(c.a, c.pid, c.addr, c.target)).sent()
