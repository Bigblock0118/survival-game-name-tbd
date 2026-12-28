extends RefCounted
## Smoke checks for drainage basins (world generation phase 2, Block,
## question 161): every 2 km basin has a lake at its low point, its rivers
## and streams run downhill into it from springs below the ridges, and the
## first 1024 m map keeps its layout with its two rivers draining into the
## start basin's lake. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- drainage basins: lakes, rivers and streams running into them")
	var seed: int = t.world.world_seed
	var w := VoxelWorld.new()
	w.set_span(2, 2, 4, 4)
	w.generate(seed, true, [Vector3(500, 0, 500)])
	var gen := w.gen
	# Lakes sit at their basin's low point, inside its cell.
	var lakes_ok := 0
	var downhill := 0
	var uphill := 0
	var mouths_ok := 0
	var mouths := 0
	var chans := 0
	for bz in range(-1, 2):
		for bx in range(-1, 2):
			var b := Vector2i(bx, bz)
			var bas: Dictionary = gen._basin(b)
			var lk: Vector4 = bas["lake"]
			var cm := Basins.cell_min(b)
			if Rect2(cm, Vector2(Basins.CELL, Basins.CELL)).has_point(Vector2(lk.x, lk.y)) \
					and Basins.tilt_at(lk.x, lk.y, seed) <= Basins.tilt_at(lk.x + 400.0, lk.y, seed) \
					and Basins.tilt_at(lk.x, lk.y, seed) <= Basins.tilt_at(lk.x, lk.y - 400.0, seed):
				lakes_ok += 1
			var list: Array = bas["chans"]
			for ch in list:
				if ch.has("branch"):
					continue   # a delta's side channel, all at the sea's level (Deltas)
				chans += 1
				var lev: PackedInt32Array = ch["lev"]
				# (the start basin's tails carry on the first map's river from its south edge)
				var tail := b == Vector2i.ZERO and absf((ch["pts"] as PackedVector2Array)[0].y - Basins.FIRST) < 0.5
				var good := lev[0] > int(lk.w) or (tail and lev[0] == maxi(WorldGenerator.river_level(Basins.FIRST), int(lk.w)))
				if ch.has("outflow"):   # a lake's outflow leaves at the lake's level
					good = lev[0] == int(lk.w)
				for i in lev.size() - 1:
					if lev[i + 1] > lev[i]:
						good = false
				if good:
					downhill += 1
				else:
					uphill += 1
				# Its mouth meets the water it runs into at that water's level or above.
				var parent: int = ch["parent"]
				var mouth := lev[lev.size() - 1]
				var into := int(lk.w)
				if parent >= 0:
					into = ((list[parent] as Dictionary)["lev"] as PackedInt32Array)[int(ch["at"])]
				elif ch.has("outflow"):
					into = Basins.level_of(gen, ch["outflow"])
				elif ch.has("dome"):
					# a granite dome's stream that joins another stream keeps no parent
					var end: Vector2 = (ch["pts"] as PackedVector2Array)[lev.size() - 1]
					for other in list:
						var at := (other["pts"] as PackedVector2Array).find(end)
						if at >= 0 and other != ch:
							into = (other["lev"] as PackedInt32Array)[at]
				elif b == Vector2i.ZERO and (ch["pts"] as PackedVector2Array)[lev.size() - 1].y >= -0.5 \
						and (ch["pts"] as PackedVector2Array)[lev.size() - 1].y <= 0.5:
					into = WorldGenerator.river_level(0)   # a start head joining the first map's river
				mouths += 1
				if mouth >= into and mouth - into <= 2:
					mouths_ok += 1
	t.check(lakes_ok == 9, "every basin has its lake inside it at its low point (%d of 9)" % lakes_ok)
	t.check(chans >= 9 * 4 and uphill == 0, "basin rivers and streams only ever run downhill from springs above their lake (%d channels, %d uphill)" % [chans, uphill])
	t.check(mouths_ok == mouths, "every river and stream meets the water it runs into at its level (%d of %d)" % [mouths_ok, mouths])
	# The start basin: the first map's two rivers run on south into its lake.
	var start: Dictionary = gen._basin(Vector2i.ZERO)
	var sl: Vector4 = start["lake"]
	var into_lake := 0
	var west_side := false
	var east_side := false
	for ch in start["chans"]:
		var pts: PackedVector2Array = ch["pts"]
		var e := pts[pts.size() - 1]
		if int(ch["kind"]) == Basins.RIVER and int(ch["parent"]) < 0 and e.distance_to(Vector2(sl.x, sl.y)) < sl.z:
			into_lake += 1
		if int(ch["kind"]) == Basins.RIVER and pts[0].x < -100.0:
			west_side = true
		if int(ch["kind"]) == Basins.RIVER and pts[0].x > Basins.FIRST + 100.0:
			east_side = true
	t.check(into_lake == 2 and west_side and east_side and sl.y > Basins.FIRST and int(sl.w) <= WorldGenerator.river_level(Basins.FIRST - 1),
		"the first map's two rivers run into the start basin's lake south of it, with side rivers west and east (lake level %d)" % int(sl.w))
	var flat := true
	for z in range(0, Basins.FIRST, 64):
		for x in range(0, Basins.FIRST, 64):
			if Basins.tilt_at(float(x), float(z), seed) != 0.0:
				flat = false
	t.check(flat, "the first map keeps its ground: no basin tilt inside it")
	# Water: the lake holds water at its level and the channels have water in them.
	var lx := floori(sl.x)
	var lz := floori(sl.y)
	t.check(w.get_block(lx, int(sl.w), lz) == VoxelDefs.WATER and w.get_block(lx, int(sl.w) + 1, lz) == VoxelDefs.AIR,
		"the start lake holds water up to its level")
	var tried := 0
	var wet := 0
	for ch in start["chans"]:
		var pts: PackedVector2Array = ch["pts"]
		var lev: PackedInt32Array = ch["lev"]
		for k in [pts.size() / 3, pts.size() * 2 / 3]:
			var px := floori(pts[k].x)
			var pz := floori(pts[k].y)
			if not w.in_map_xz(px, pz) or (px >= 0 and px < Basins.FIRST and pz >= 0 and pz < Basins.FIRST):
				continue
			tried += 1
			if w.get_block(px, lev[k], pz) == VoxelDefs.WATER:
				wet += 1
	t.check(tried >= 10 and wet >= tried - 1, "the start basin's rivers and streams have water in them (%d of %d points)" % [wet, tried])
	# Springs out in the basins are in the world's springs, with water.
	var basin_springs := 0
	for sp in w.springs:
		if not (sp.x >= 0.0 and sp.x < Basins.FIRST and sp.z >= 0.0 and sp.z < Basins.FIRST):
			basin_springs += 1
	t.check(basin_springs >= 10, "basin streams and rivers start at springs (%d)" % basin_springs)
	_outflows(t, seed)
	# Laid out the same every time.
	var again := Basins.layout(gen, Vector2i(1, 0))
	var first: Dictionary = gen._basin(Vector2i(1, 0))
	t.check(again["lake"] == first["lake"] and (again["chans"] as Array).size() == (first["chans"] as Array).size()
		and (again["chans"][0]["pts"] as PackedVector2Array) == (first["chans"][0]["pts"] as PackedVector2Array),
		"a basin is laid out the same every time from the seed")
	w.free()


## Lakes spill into the next valley (Block chose): a lake drains over the
## lowest saddle into a lower neighbouring basin's lake, most chains run on to
## the sea, and the outflows run full of water.
static func _outflows(t, seed: int) -> void:
	var w := VoxelWorld.new()
	w.set_span(8, 8, 8, 8)
	w.generate(seed, true, [Vector3(500, 0, 500)])
	var gen := w.gen
	var outs := 0
	var into_ok := 0
	var cells_ok := 0
	var closed := 0
	var wet_ch: Dictionary = {}
	for bz in range(-2, 3):
		for bx in range(-2, 3):
			var b := Vector2i(bx, bz)
			var bas: Dictionary = gen._basin(b)
			var to: Vector2i = bas["drains_to"]
			if to == b:
				closed += 1
			for ch in bas["chans"]:
				if not ch.has("outflow"):
					continue
				outs += 1
				var pts: PackedVector2Array = ch["pts"]
				var dl := Basins.lake_of(gen, to)
				var sl: Vector4 = bas["lake"]
				if pts[0].distance_to(Vector2(sl.x, sl.y)) < sl.z and (pts[pts.size() - 1].distance_to(Vector2(dl.x, dl.y)) < dl.z
						or Basins.is_sea(to, seed) and Basins.sea_dist_at(pts[pts.size() - 1].x, pts[pts.size() - 1].y, seed) < -Basins.SEA_IN * 0.5):
					into_ok += 1
				var inside := true
				for p in pts:
					var c := Basins.cell_of(p.x, p.y)
					if (c != b and c != to) or Basins.in_first(p, Basins.FIRST_MARGIN):
						inside = false
				if inside:
					cells_ok += 1
				if wet_ch.is_empty() and w.in_map_xz(floori(pts[pts.size() / 2].x), floori(pts[pts.size() / 2].y)):
					wet_ch = ch
	t.check(outs >= 8 and closed >= 1, "lakes spill into the next basin's lake, and some stay closed (%d outflows, %d closed of 25)" % [outs, closed])
	t.check(into_ok == outs and cells_ok == outs, "each outflow runs from its lake into the next one's, staying in the two basins (%d, %d of %d)" % [into_ok, cells_ok, outs])
	# Most chains of spilling lakes run on to the sea, a few end in a closed
	# lake, and none goes round in a loop (Kyle and Block, question 2451).
	var no_loop := true
	var lower := true
	var lakes := 0
	var to_sea := 0
	for bz in range(-4, 5):
		for bx in range(-4, 5):
			var b := Vector2i(bx, bz)
			if b == Vector2i.ZERO or Basins.is_sea(b, seed):
				continue
			lakes += 1
			for i in 200:
				var nb := Basins.spills_to(gen, b)
				if nb == b:
					break
				if Basins.potential(nb, seed) >= Basins.potential(b, seed):
					lower = false
				b = nb
				if i == 199:
					no_loop = false
			if Basins.is_sea(b, seed):
				to_sea += 1
	t.check(no_loop and lower, "lakes drain from lake to lake, each into a lower basin, never in a loop")
	t.check(to_sea * 10 >= lakes * 7 and to_sea < lakes, "most lakes' water runs on to the sea and a few inland lakes stay closed (%d of %d reach it)" % [to_sea, lakes])
	_start_lake(t)
	# Lakes step down along each chain, so outflows fall to the next lake.
	var falls := 0
	var level_runs := 0
	for bz in range(-2, 3):
		for bx in range(-2, 3):
			var b := Vector2i(bx, bz)
			var to := Basins.spills_to(gen, b)
			if to == b:
				continue
			var hi := Basins.level_of(gen, b)
			var lo := Basins.level_of(gen, to)
			if lo < hi:
				falls += 1
			elif lo == hi and hi == Basins.SINK_LEVEL + Basins.CHAIN_MAX:
				level_runs += 1   # the top of a chain longer than CHAIN_MAX
	t.check(falls >= 6 and falls + level_runs == outs, "each spilling lake sits above the lake it spills into (%d fall, %d level at a long chain's top, of %d)" % [falls, level_runs, outs])
	# The receiving basin keeps its rivers and streams out of an outflow's way.
	var clear := true
	for bz in range(-2, 3):
		for bx in range(-2, 3):
			var bas: Dictionary = gen._basin(Vector2i(bx, bz))
			for av in bas["avoid"]:
				for ch in bas["chans"]:
					if int(ch["kind"]) != Basins.STREAM:
						continue
					var sp: Vector2 = (ch["pts"] as PackedVector2Array)[0]
					if Basins.dist_to(av, sp) < 50.0:
						clear = false
	t.check(clear, "no stream rises on another lake's outflow")
	_waterfalls(t, w)
	# Water in it: a point halfway along stands at its level.
	if wet_ch.is_empty():
		t.check(false, "an outflow crosses the test map")
	else:
		var pts: PackedVector2Array = wet_ch["pts"]
		var lev: PackedInt32Array = wet_ch["lev"]
		var tried := 0
		var wet := 0
		for k in [pts.size() * 2 / 5, pts.size() / 2, pts.size() * 3 / 5]:
			var px := floori(pts[k].x)
			var pz := floori(pts[k].y)
			if not w.in_map_xz(px, pz):
				continue
			gen.build_region(Vector2i(floori(px / float(WorldGenerator.REGION)), floori(pz / float(WorldGenerator.REGION))), true)
			tried += 1
			if w.water_surface(px, pz) == lev[k]:
				wet += 1
		t.check(tried >= 1 and wet == tried, "an outflow has water in it at its lake's level (%d of %d points)" % [wet, tried])
	w.free()


## The start lake runs on to the sea in most worlds, so the first map's rivers
## lead there (Kyle, with Block's agreement, 2026-12-28): never uphill, clear
## of the first map and of the rivers beside it, and nothing runs into it.
static func _start_lake(t) -> void:
	var worlds := 12
	var to_sea := 0
	var good := true
	for i in worlds:
		var sd := i * 7919 + 13
		var w := VoxelWorld.new()
		var gen := WorldGenerator.new(w, sd)
		for d in Basins.SIDES4:
			if Basins.drains(d, sd).has(Vector2i.ZERO):
				good = false
		var to := Basins.spills_to(gen, Vector2i.ZERO)
		if to != Vector2i.ZERO:
			to_sea += 1
			if not Basins.reaches_sea(gen, Vector2i.ZERO) or Basins.level_of(gen, to) > Basins.level_of(gen, Vector2i.ZERO):
				good = false
			var bas := Basins.layout(gen, Vector2i.ZERO)
			for ch in bas["chans"]:
				if not ch.has("outflow"):
					continue
				for other in bas["chans"]:
					if other.has("outflow") or int(other["parent"]) < 0 and int(other["kind"]) == Basins.RIVER:
						continue   # (the two tails end in the lake it leaves)
					for p in (ch["pts"] as PackedVector2Array):
						if Basins.in_first(p, Basins.FIRST_MARGIN) or Basins.dist_to(other, p) < 12.0:
							good = false
			if not Basins.layout(gen, to)["inflows"].has(Vector2i.ZERO):
				good = false
		w.free()
	t.check(to_sea * 2 >= worlds, "the start lake runs on to the sea in most worlds (%d of %d)" % [to_sea, worlds])
	t.check(good, "its outflow leads to the sea, never uphill, clear of the first map's rivers, and no lake spills into it")


## Waterfalls (asked for by Block: easy to find, not extremely common): some
## basin rivers drop a few blocks at once where they come down off high
## ground, with banks above the water upstream; the drop is white water and
## gives a waterwheel its head, like a dam's spill.
static func _waterfalls(t, w: VoxelWorld) -> void:
	var gen := w.gen
	var falls: Array = []
	var basins := 0
	for bz in range(-3, 4):
		for bx in range(-3, 4):
			if bx == 0 and bz == 0:
				continue
			basins += 1
			for ch in gen._basin(Vector2i(bx, bz))["chans"]:
				for f in ch.get("falls", []):
					falls.append([ch, f])
	t.check(falls.size() >= basins / 4 and falls.size() <= basins * 2,
		"some basin rivers have a waterfall: easy to find, not on every river (%d in %d basins)" % [falls.size(), basins])
	var drops_ok := true
	for e in falls:
		var drop: int = e[1][1]
		if drop < Basins.FALL_MIN or drop > Basins.FALL_MAX or int((e[0] as Dictionary)["kind"]) != Basins.RIVER:
			drops_ok = false
	t.check(drops_ok, "each waterfall drops %d to %d blocks, on a river" % [Basins.FALL_MIN, Basins.FALL_MAX])
	# One in the test map: water above and below it, the drop between, banks
	# above the raised water, white water and a waterwheel's head.
	var seen := false
	for e in falls:
		var ch: Dictionary = e[0]
		var i: int = e[1][0]
		var drop: int = e[1][1]
		var pts: PackedVector2Array = ch["pts"]
		var lev: PackedInt32Array = ch["lev"]
		var up := pts[i - 1]
		var down := pts[i + 2]
		if not (w.in_map_xz(floori(up.x), floori(up.y)) and w.in_map_xz(floori(down.x), floori(down.y))):
			continue
		for p in [up, down]:
			gen.build_region(Vector2i(floori((p as Vector2).x / WorldGenerator.REGION), floori((p as Vector2).y / WorldGenerator.REGION)), true)
		seen = true
		var wu := w.water_surface(floori(up.x), floori(up.y))
		var wd := w.water_surface(floori(down.x), floori(down.y))
		t.check(wu == lev[i - 1] and wd == lev[i + 2] and wu - wd >= drop,
			"a waterfall's river stands %d blocks higher above it than below (%d over %d)" % [drop, wu, wd])
		var dir := (pts[i] - pts[i - 1]).normalized()
		var across := Vector2(-dir.y, dir.x)
		var bank := up + across * (float(ch["hw"]) + 6.0)
		t.check(w.gen_height(floori(bank.x), floori(bank.y)) > wu, "and its banks above the fall stand over the water")
		var mid := (pts[i] + pts[i + 1]) * 0.5
		var sp := w.spill_info(floori(mid.x), floori(mid.y))
		t.check(sp.y == float(drop) and w.spill_at(floori(mid.x), floori(mid.y)) > 0.0, "the waterfall is white water with a head of %d m" % drop)
		var sheet := mid + (pts[i + 1] - pts[i]).normalized() * 0.6   # along the fall's own segment: the river can bend at its lip
		var below := mid + dir * 2.5
		t.check(w.water_surface(floori(sheet.x), floori(sheet.y)) == lev[i] and w.water_surface(floori(below.x), floori(below.y)) == lev[i + 1],
			"a sheet of water stands over the drop just below the lip, down to the pool below")
		var fdir := (pts[i + 1] - pts[i]).normalized()   # the fall's own segment
		var beside := mid + fdir * 0.6 + Vector2(-fdir.y, fdir.x) * (float(ch["hw"]) + 1.0)
		t.check(w.gen_height(floori(beside.x), floori(beside.y)) >= lev[i] + 1,
			"the banks beside the sheet stand at the fall's top, so it pours from a notch in the ledge (no gap beside it)")
		var side := mid + across * (float(ch["hw"]) + 1.0)
		var watts := WaterPower.wheel_power_w(w, floori(side.x), floori(side.y), "overshot", 1.0, 0.5)
		t.check(watts > 0.0, "an overshot wheel beside a waterfall makes power from its drop (%.0f W)" % watts)
		_plunge_and_mist(t, w, ch, i, drop)
		break
	if not seen:
		t.check(false, "a waterfall lies in the test map")


## A waterfall's plunge pool and the spray and mist at its foot (decided by
## Kyle, question 644): the bed under the falling water is scoured deeper
## than the river's own bed, only below the lip, and the nearest falls get
## a mist and a spray emitter (FallMist).
static func _plunge_and_mist(t, w: VoxelWorld, ch: Dictionary, i: int, drop: int) -> void:
	var pts: PackedVector2Array = ch["pts"]
	var lev: PackedInt32Array = ch["lev"]
	var hw := float(ch["hw"])
	var ab := pts[i + 1] - pts[i]
	var dir := ab.normalized()
	var lip := pts[i] + ab * 0.5
	var want := minf(drop * WorldGenerator.PLUNGE_PER_DROP, WorldGenerator.PLUNGE_MAX)
	var r := minf(WorldGenerator.PLUNGE_R, hw * 0.85)
	var centre := lip + dir * minf(WorldGenerator.PLUNGE_OFF, r)
	t.check(t._approx(WorldGenerator.plunge_extra(centre, pts[i], ab, drop, hw), want) and want >= 1.5
		and WorldGenerator.plunge_extra(lip - dir * 0.5, pts[i], ab, drop, hw) == 0.0
		and WorldGenerator.plunge_extra(centre + dir * (r + 0.1), pts[i], ab, drop, hw) == 0.0,
		"a %d m fall scours its pool %.1f m deeper at the middle, nothing above the lip or past the pool's rim" % [drop, want])
	var cx := floori(centre.x)
	var cz := floori(centre.y)
	var pool_depth := lev[i + 1] - w.gen_height(cx, cz)
	var far := lip + dir * (WorldGenerator.PLUNGE_OFF + WorldGenerator.PLUNGE_R + 2.0)
	var river_depth := lev[i + 1] - w.gen_height(floori(far.x), floori(far.y))
	var above := lip - dir * 2.0
	var above_depth := lev[i] - w.gen_height(floori(above.x), floori(above.y))
	t.check(w.water_surface(cx, cz) >= lev[i + 1] and pool_depth >= river_depth + 1 and pool_depth >= 3 and pool_depth <= 6,
		"the plunge pool under the fall is deeper than the river below it (%d m against %d m)" % [pool_depth, river_depth])
	t.check(above_depth >= 1 and above_depth <= 3, "the river above the lip keeps its own depth (%d m)" % above_depth)
	t.check(w.get_block(cx, lev[i + 1] - pool_depth + 1, cz) == VoxelDefs.WATER and w.get_block(cx, lev[i + 1], cz) == VoxelDefs.WATER
		and VoxelDefs.solid(w.get_block(cx, lev[i + 1] - pool_depth - 1, cz)),
		"the pool is filled with water down to its bed")
	# Its foot is listed for the mist, on the pool's surface, facing downstream.
	var foot := {}
	var foot_i := -1
	for k in w.fall_feet.size():
		var p: Vector3 = w.fall_feet[k]["pos"]
		if Vector2(p.x, p.z).distance_to(lip) < 0.1:
			foot = w.fall_feet[k]
			foot_i = k
	t.check(w.fall_feet.size() == w.fall_spots.size() and not foot.is_empty() and float(foot.get("drop", 0)) == float(drop)
		and t._approx((foot["pos"] as Vector3).y, lev[i + 1] + 1.0) and (foot["dir"] as Vector2).distance_to(dir) < 0.01 and float(foot["hw"]) == hw,
		"every waterfall lists its foot for the mist: on the pool's surface, facing downstream")
	if foot.is_empty():
		return
	var fpos: Vector3 = foot["pos"]
	t.check(FallMist.nearest(w.fall_feet, fpos + Vector3(20, 0, 0), FallMist.SHOW_M, 3).has(foot_i)
		and FallMist.nearest(w.fall_feet, fpos + Vector3(20, 0, 0), FallMist.SHOW_M, 3)[0] == foot_i
		and not FallMist.nearest(w.fall_feet, fpos + Vector3(FallMist.SHOW_M + 5.0, 0, 0), FallMist.SHOW_M, 1).has(foot_i),
		"mist shows at the nearest falls within %d m, not past that" % roundi(FallMist.SHOW_M))
	t.check(FallMist.mist_amount(hw, 6.0) > FallMist.mist_amount(hw, 3.0) and FallMist.mist_amount(40.0, 6.0) == FallMist.MIST_MAX
		and FallMist.spray_amount(hw) >= 12 and FallMist.mist_height(6.0) > FallMist.mist_height(3.0) and FallMist.mist_height(3.0) > 3.0,
		"a higher fall throws more mist, higher, up to a cap")
	var view := FallMist.new(w)
	t.root.add_child(view)
	view.update(fpos + Vector3(20, 2, 0), 1.0)
	var mist: CPUParticles3D = null
	var spray: CPUParticles3D = null
	for k in view._shown.size():
		if view._shown[k] == foot_i:
			mist = view._mists[k]
			spray = view._sprays[k]
	t.check(view.shown().has(foot_i) and mist != null and mist.emitting and spray.emitting
		and mist.amount == FallMist.mist_amount(hw, float(drop)) and mist.global_position.y > fpos.y
		and Vector2(mist.global_position.x - fpos.x, mist.global_position.z - fpos.z).normalized().distance_to(dir) < 0.01,
		"near a waterfall, mist rises and spray flies just below its lip")
	view.set_light({"light_is_moon": true, "light_energy": 0.1, "ambient_energy": 0.1})
	var night_a := view._mist_mat.albedo_color
	view.set_light({"light_is_moon": false, "light_energy": 1.0, "ambient_energy": 0.6})
	t.check(night_a.r < view._mist_mat.albedo_color.r * 0.4, "the mist is dimmed at night so it doesn't glow")
	view.place(fpos + Vector3(FallMist.SHOW_M * 4.0, 0, 0))
	t.check(not view.shown().has(foot_i) and not mist.emitting, "walking away switches it off")
	view.queue_free()
