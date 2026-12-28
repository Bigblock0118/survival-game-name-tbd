extends SceneTree
## Measures straight-line horizontal (XZ) distance from spawn to key
## stone-to-iron progression resources across many world seeds, without
## generating whole chunks.
##
## Usage:
##   godot --headless --path . -s res://tools/progression/path_distances.gd -- --seeds=N
##
## Options:
##   --seeds=N      Total seeds to measure, starting with SaveSlots.DEFAULT_SEED
##                  (20261215) followed by N-1 deterministic extra seeds. Default: 11.
##   --max-r=M      Maximum outward search radius in metres for coarse grid scans.
##                  Default: 8000.
##   --json=PATH    Optional file path to write raw JSON results.
##
## Notes on copied private math (scripts/world/ is never modified):
##   - Region (0, 0) is initialized via WorldGenerator.run(true, false) and
##     build_region(Vector2i.ZERO, true), which populates column data and
##     generated entities without filling any chunk blocks. That gives exact
##     band camps (SettlementSites), spawn (WorldStart.find_spawn rules without
##     entity colliders / StartSpot), bank/outcrop chert items, and ford
##     sandstone_slab items in the first region.
##   - Outside built region (0, 0), single-column surface height, soil, surface
##     block, water distance, and flow copy the per-column arithmetic of
##     WorldGenerator._column_data() (including Basins channels, ponds, fens,
##     mountains, outcrops, volcanic fields, granite domes, chalk belts, and
##     sea coasts) without allocating chunk columns.
##   - Copper stream richness outside built columns copies Panning.richness()
##     and Panning._ore_near() using the single-column sampler. Inside built
##     columns, Panning.richness(world, x, z) is called directly.
##   - Distance to granite moor, coal basin, chalk belt, fen/bog iron, salt
##     spring, and sea shore are measured with Geology, Basins, Fens, and
##     SaltSprings directly.

const DEFAULT_SEEDS := 11
const DEFAULT_MAX_R := 8000.0
const SPRINT_10M_M := 6.8 * 600.0   # Player.SPRINT (6.8 m/s) x 600 s = 4080 m
const WALK_10M_M := 4.3 * 600.0     # Player.WALK (4.3 m/s) x 600 s = 2580 m

## Deterministic extra seeds used after SaveSlots.DEFAULT_SEED (20261215).
const EXTRA_SEEDS: Array[int] = [
	1001, 2002, 3003, 4004, 5005, 6006, 7007, 8008, 9009, 10010,
	11011, 12012, 13013, 14014, 15015, 16016, 17017, 18018, 19019, 20020,
]

## Ordered resource keys for reporting.
const RESOURCE_KEYS: Array[String] = [
	"clay_surface",
	"chert_bank",
	"chert_outcrop",
	"sandstone_slab_ford",
	"sandstone_rock_bare",
	"sandstone_rock_6",
	"copper_stream_faint",
	"copper_stream_good",
	"copper_ore_6",
	"granite_moor_edge",
	"granite_moor_centre",
	"fen_any",
	"fen_bog_iron",
	"iron_bed_bare",
	"iron_bed_bare_slate",
	"iron_bed_under_soil",
	"iron_bed_6",
	"coal_basin_edge",
	"coal_seam_bare",
	"chalk_belt",
	"chalk_rock_bare",
	"salt_spring",
	"sea_brine",
	"settlement",
]

const RESOURCE_LABELS := {
	"clay_surface": "Clay at surface (dry bank)",
	"chert_bank": "Bank chert nodule (chert/flint)",
	"chert_outcrop": "Outcrop chert nodule (or outcrop)",
	"sandstone_slab_ford": "Sandstone mould slab (ford)",
	"sandstone_rock_bare": "Sandstone rock exposed (soil=0)",
	"sandstone_rock_6": "Sandstone rock within 6 blocks",
	"copper_stream_faint": "Copper stream (richness >= 0.06)",
	"copper_stream_good": "Copper stream (richness >= 0.20)",
	"copper_ore_6": "Copper ore within 6 blocks",
	"granite_moor_edge": "Granite moor (edge)",
	"granite_moor_centre": "Granite moor (centre)",
	"fen_any": "Fen (any fen lake shore)",
	"fen_bog_iron": "Fen with bog iron bed",
	"iron_bed_bare": "Hematite/limonite bare at surface",
	"iron_bed_bare_slate": "Hematite/limonite bare in slate belt",
	"iron_bed_under_soil": "Hematite/limonite top rock under soil",
	"iron_bed_6": "Hematite/limonite within 6 blocks",
	"coal_basin_edge": "Coal basin (edge)",
	"coal_seam_bare": "Coal seam bare at surface",
	"chalk_belt": "Chalk belt (chalk > 0)",
	"chalk_rock_bare": "Chalk/flint rock bare at surface",
	"salt_spring": "Salt spring (pool edge)",
	"sea_brine": "Sea shore (brine water)",
	"settlement": "Settlement (band camp)",
}

## Lightweight per-seed analytic sampler context (copies WorldGenerator._column_data math).
class Sampler extends RefCounted:
	var world: VoxelWorld
	var gen: WorldGenerator
	var sd: int
	var n: Dictionary = {}
	var geo: Array[FastNoiseLite] = []
	var geo_ids: PackedInt32Array
	var large: FastNoiseLite
	var detail: FastNoiseLite
	var clayn: FastNoiseLite
	var bedn: FastNoiseLite
	var streamn: FastNoiseLite
	var outn: FastNoiseLite
	var hillsn: FastNoiseLite
	var ridgen: FastNoiseLite
	var rivern: FastNoiseLite
	var mountn: FastNoiseLite
	var floodn: FastNoiseLite
	var oxn: FastNoiseLite
	var strata: FastNoiseLite
	var fold: FastNoiseLite
	var belt: FastNoiseLite
	var river_mps := 0.9
	var stream_mps := 0.6
	var id_heath := 0
	var id_peat := 0
	var id_bog_moss := 0
	var id_salt_crust := 0
	var id_copper_ore := 0
	var id_sandstone := 0
	var id_hematite := 0
	var id_limonite := 0
	var id_chalk := 0
	var id_flint_band := 0
	var id_coal := 0
	var id_sand := 0
	var id_gravel := 0
	var _reg_cache := {}
	var _col_cache := {}

	func setup(p_world: VoxelWorld, p_gen: WorldGenerator, p_seed: int) -> void:
		world = p_world
		gen = p_gen
		sd = p_seed
		n = gen._noises()
		large = n["large"]
		detail = n["detail"]
		clayn = n["clay"]
		bedn = n["bed"]
		streamn = n["stream"]
		outn = n["outcrop"]
		hillsn = n["hills"]
		ridgen = n["ridge"]
		rivern = n["river"]
		mountn = n["mount"]
		floodn = n["flood"]
		oxn = n["oxbow"]
		geo = Geology.noises(sd)
		strata = geo[0]
		fold = geo[1]
		belt = geo[2]
		geo_ids = Geology.ids()
		var wc: Dictionary = GameData.survival_cfg("water")
		river_mps = float(wc.get("river_mps", 0.9))
		stream_mps = float(wc.get("stream_mps", 0.6))
		id_heath = BlockRegistry.id("heath")
		id_peat = BlockRegistry.id("peat")
		id_bog_moss = BlockRegistry.id("bog_moss")
		id_salt_crust = BlockRegistry.id("salt_crust")
		id_copper_ore = geo_ids[2]
		id_sandstone = geo_ids[0]
		id_hematite = geo_ids[6]
		id_limonite = geo_ids[7]
		id_chalk = geo_ids[8]
		id_flint_band = geo_ids[9]
		id_coal = geo_ids[10]
		id_sand = VoxelDefs.SAND
		id_gravel = VoxelDefs.GRAVEL

	func clear_col_cache() -> void:
		_col_cache.clear()

	## Cached per-region network data (streams, ponds, outcrops, fords, chans,
	## bfords, vent, dome, dtors, pond_fens). Main-thread only.
	func reg_info(reg: Vector2i) -> Dictionary:
		var cached: Variant = _reg_cache.get(reg)
		if cached != null:
			return cached
		var near_streams: Array = []
		var near_ponds: Array = []
		var near_oc := PackedVector2Array()
		var fords := PackedInt32Array()
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				var nr := reg + Vector2i(dx, dz)
				near_streams.append_array(gen._streams_of(nr))
				near_ponds.append_array(gen._ponds_of(nr))
				near_oc.append_array(gen._outcrops_of(nr))
				if dx == 0:
					fords.append_array(gen._fords_of(nr))
		var pond_fens: Array[PackedFloat32Array] = []
		var any_fen := false
		for p in near_ponds:
			var pv: Vector4 = p
			var pf := Fens.of_pond(pv, sd)
			pond_fens.append(pf)
			if not pf.is_empty():
				any_fen = true
		var strip := WorldGenerator.in_first_map(reg)
		var chans: Array = [] if strip else gen._chans_of(reg)
		var bfords: Array = [] if strip else gen._bfords_of(reg)
		var vent := Geology.vent_of(reg.x, reg.y, sd)
		var dome := Geology.dome_of(reg.x, reg.y, sd)
		var dtors := PackedVector2Array()
		if not dome.is_empty():
			dtors = Geology.tors(dome, sd)
		var salts := PackedVector4Array()
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				var s: PackedFloat32Array = SaltSprings.of_region(gen, reg + Vector2i(dx, dz))
				if not s.is_empty():
					salts.append(Vector4(s[0], s[1], s[2], s[3]))
		var info := {
			"strip": strip,
			"streams": near_streams,
			"ponds": near_ponds,
			"pond_fens": pond_fens,
			"any_fen": any_fen,
			"outcrops": near_oc,
			"fords": fords,
			"chans": chans,
			"bfords": bfords,
			"vent": vent,
			"dome": dome,
			"dtors": dtors,
			"salts": salts,
		}
		_reg_cache[reg] = info
		return info

	## Fast single-column terrain sample matching WorldGenerator._column_data().
	## Uses built VoxelWorld column data when already present (region 0,0).
	## Returns: {"h", "wd", "soil", "surface", "ch_kind", "flow"}
	func sample_col(x: int, z: int) -> Dictionary:
		var key := Vector2i(x, z)
		var hit: Variant = _col_cache.get(key)
		if hit != null:
			return hit
		var cc := Vector2i(x >> 4, z >> 4)
		var existing: Variant = world.columns.get(cc)
		if existing != null:
			var arr: Array = existing
			var ci := (x & 15) + (z & 15) * 16
			var hs: PackedInt32Array = arr[0]
			var wds: PackedFloat32Array = arr[1]
			var fls: PackedVector2Array = arr[2]
			var grs: PackedInt32Array = arr[3]
			var tps: PackedInt32Array = arr[4]
			var out_built := {
				"h": hs[ci],
				"wd": wds[ci],
				"flow": fls[ci],
				"surface": grs[ci * 3],
				"soil": grs[ci * 3 + 1],
				"ch_kind": 1 if tps[ci] >= 0 else 0,
				"water_top": tps[ci],
			}
			_col_cache[key] = out_built
			return out_built
		if _col_cache.size() > 65536:
			_col_cache.clear()
		var out := _compute_col(x, z)
		_col_cache[key] = out
		return out

	func _compute_col(x: int, z: int) -> Dictionary:
		var rx := WorldGenerator.region_of(x)
		var reg := Vector2i(rx, floori(float(z) / WorldGenerator.REGION))
		var ri := reg_info(reg)
		var strip: bool = ri["strip"]
		var near_streams: Array = ri["streams"]
		var near_ponds: Array = ri["ponds"]
		var pond_fens: Array[PackedFloat32Array] = ri["pond_fens"]
		var any_fen: bool = ri["any_fen"]
		var outcrops: PackedVector2Array = ri["outcrops"]
		var fords: PackedInt32Array = ri["fords"]
		var chans: Array = ri["chans"]
		var bfords: Array = ri["bfords"]
		var vent: PackedFloat32Array = ri["vent"]
		var dome: PackedFloat32Array = ri["dome"]
		var dtors: PackedVector2Array = ri["dtors"]
		var salts: PackedVector4Array = ri["salts"]

		var tilt := Basins.tilt_at(x, z, sd)
		var fh := WorldGenerator.base_height(x, z, large, detail, hillsn, ridgen, tilt)
		var hm := WorldGenerator.hill_mask(x, z, hillsn)
		var surface := VoxelDefs.GRASS
		var soil := 3 + int(detail.get_noise_2d(x + 500, z) * 1.5)
		if hm > 0.5:
			soil = maxi(1, soil - 1)
			if hm > 0.85 and ridgen.get_noise_2d(x, z) * ridgen.get_noise_2d(x, z) < 0.004:
				soil = 0
		var r_oc := WorldGenerator.outcrop_r(x, z, outn, outcrops)
		if r_oc < 1.0:
			fh += (1.0 - r_oc) * (1.0 - r_oc) * 14.0
			soil = 0 if r_oc < 0.8 else 1
		if not vent.is_empty():
			var vt := Geology.volcanic(x, z, sd, strata)
			if vt > 0.0:
				fh += vt * vt * WorldGenerator.VOLCANO_RISE
				if vt + strata.get_noise_2d(x * 2.0 + 300.0, z * 2.0) * 0.4 > Geology.BARE_FROM:
					soil = 0
				elif vt > Geology.THIN_FROM:
					soil = mini(soil, 1)
		if not dome.is_empty():
			var mt := Geology.moor_in(dome, x, z, strata)
			if mt > 0.0:
				var up := smoothstep(0.0, WorldGenerator.MOOR_FULL, mt)
				fh += WorldGenerator.moor_lift(dome, x, z, strata, hillsn, ridgen)
				if WorldGenerator.on_moor(dome, x, z, strata):
					surface = id_heath
					soil = 2
					var wet := strata.get_noise_2d(x * 1.1 + 7300.0, z * 1.1)
					if mt > WorldGenerator.MOOR_PEAT_FROM and wet > 0.42:
						var dip := smoothstep(0.42, 0.62, wet)
						fh -= dip * WorldGenerator.MOOR_PEAT_DIP
						if dip > 0.35:
							surface = id_peat
							soil = 3
					elif WorldGenerator.hash3(x, 93, z, sd) < WorldGenerator.MOOR_BOULDERS * up:
						soil = 0
						fh += 0.5 + floorf(WorldGenerator.hash3(x, 94, z, sd) * 2.0) * 0.5
					for tp in dtors:
						var th := Geology.tor_height(tp, x, z, sd)
						if th > 0.0:
							soil = 0
							fh += th
		if vent.is_empty() and dome.is_empty():
			var ch_v := Geology.chalk(x, z, sd, strata, fold)
			if ch_v > 0.0:
				if ch_v > 0.6 and WorldGenerator.hash3(x >> 1, 97, z >> 1, sd) < (ch_v - 0.6) * 0.3:
					soil = 0
				elif ch_v > Geology.CHALK_THIN_FROM:
					soil = mini(soil, 2)

		var fh_nat := fh
		var wet_floor := -INF
		var wd := 1e9
		var ch_level := -1
		var ch_depth := 1.0
		var ch_kind := 0
		var flow := Vector2.ZERO
		var rc := WorldGenerator.river_center(z, sd, rivern, rx)
		var rl := WorldGenerator.river_level(z)
		var rdir := Vector2(WorldGenerator.river_center(z + 1, sd, rivern, rx) - WorldGenerator.river_center(z - 1, sd, rivern, rx), 2.0).normalized()
		var at_ford := false
		for fz in fords:
			if absf(float(z - fz)) <= WorldGenerator.FORD_HALF:
				at_ford = true
		var dr := absf(float(x) - rc) if strip else INF
		var gap := Mountains.gap(dr, WorldGenerator.RIVER_VALLEY, Mountains.RIVER_GAP)
		if dr < WorldGenerator.RIVER_VALLEY + WorldGenerator.BANK_REACH:
			var t := smoothstep(WorldGenerator.RIVER_HALF_WIDTH, WorldGenerator.RIVER_VALLEY, dr)
			var fl := rl + 1.0 - WorldGenerator.BANK_DIP * (1.0 - smoothstep(WorldGenerator.RIVER_HALF_WIDTH, WorldGenerator.RIVER_HALF_WIDTH + WorldGenerator.BANK_TAPER, dr))
			var low := WorldGenerator.bank_floor(fl, dr - WorldGenerator.RIVER_HALF_WIDTH)
			fh = maxf(lerpf(fl, fh, t), low)
			wet_floor = maxf(wet_floor, low)
		wd = dr - WorldGenerator.RIVER_HALF_WIDTH + WorldGenerator.STREAM_HALF_WIDTH
		if dr < WorldGenerator.RIVER_HALF_WIDTH:
			ch_kind = 1
			ch_level = rl
			ch_depth = lerpf(3.0, 1.0, smoothstep(0.3, 0.85, dr / WorldGenerator.RIVER_HALF_WIDTH))
			if at_ford:
				ch_depth = 1.0
			if dr >= WorldGenerator.RIVER_HALF_WIDTH - WorldGenerator.SHALLOW_RING:
				ch_depth = WorldGenerator.SHALLOW_DEPTH
			var e := dr / WorldGenerator.RIVER_HALF_WIDTH
			flow = rdir * river_mps * (1.0 - 0.6 * e * e)

		var mtn_col := Mountains.may_rise(mountn, x, z)
		for s in near_streams:
			var sd_dict: Dictionary = s
			var sx0 := int(sd_dict["x0"])
			var sx1 := int(sd_dict["x1"])
			var sz0 := float(sd_dict["z0"])
			var sph := float(sd_dict["phase"])
			if x < sx0 or x > sx1:
				if mtn_col:
					var xe := clampi(x, sx0, sx1)
					var de := Vector2(x - xe, float(z) - WorldGenerator.stream_z(xe, sz0, sph, streamn)).length()
					gap = minf(gap, Mountains.gap(de, WorldGenerator.VALLEY_HALF_WIDTH, Mountains.STREAM_GAP))
				continue
			var s_levs: PackedInt32Array = sd_dict["levels"]
			var sl: int = s_levs[x - int(sd_dict["lo"])]
			var ds := absf(float(z) - WorldGenerator.stream_z(x, sz0, sph, streamn))
			gap = minf(gap, Mountains.gap(ds, WorldGenerator.VALLEY_HALF_WIDTH, Mountains.STREAM_GAP))
			if ds < WorldGenerator.VALLEY_HALF_WIDTH + WorldGenerator.BANK_REACH:
				var t := smoothstep(WorldGenerator.STREAM_HALF_WIDTH, WorldGenerator.VALLEY_HALF_WIDTH, ds)
				var fl := sl + 1.0 - WorldGenerator.BANK_DIP * (1.0 - smoothstep(WorldGenerator.STREAM_HALF_WIDTH, WorldGenerator.STREAM_HALF_WIDTH + WorldGenerator.BANK_TAPER, ds))
				var low := WorldGenerator.bank_floor(fl, ds - WorldGenerator.STREAM_HALF_WIDTH)
				fh = maxf(lerpf(fl, fh, t), low)
				wet_floor = maxf(wet_floor, low)
			wd = minf(wd, ds)
			if ds < WorldGenerator.STREAM_HALF_WIDTH and ch_kind == 0:
				ch_kind = 2
				ch_level = sl
				ch_depth = lerpf(2.0, 1.0, smoothstep(0.7, 1.9, ds))
				if ds >= WorldGenerator.STREAM_HALF_WIDTH - WorldGenerator.SHALLOW_RING:
					ch_depth = WorldGenerator.SHALLOW_DEPTH
				var sdz := WorldGenerator.stream_z(x + 1, sz0, sph, streamn) - WorldGenerator.stream_z(x - 1, sz0, sph, streamn)
				var e := ds / WorldGenerator.STREAM_HALF_WIDTH
				flow = Vector2(2.0, sdz).normalized() * (-1.0 if int(sd_dict["side"]) > 0 else 1.0) * stream_mps * (1.0 - 0.6 * e * e)

		var pc := Vector2(x + 0.5, z + 0.5)
		var bbar := false
		var bford := false
		var bford_lev := -1
		var vt := 1.0
		var keep := -INF
		var flood := 0.0
		var fb := INF
		var fbl := 0
		var fhw := 0.0
		var fflat := false
		if not strip:
			for ch_obj in chans:
				var ch_d: Dictionary = ch_obj
				var ch_rect: Rect2 = ch_d["rect"]
				var vw := float(ch_d["valley"])
				var kind := int(ch_d["kind"])
				var gap_r := Mountains.RIVER_GAP if kind == Basins.RIVER else Mountains.STREAM_GAP
				if not ch_rect.grow(gap_r + WorldGenerator.BANK_REACH + 2.0).has_point(pc):
					continue
				var pts: PackedVector2Array = ch_d["pts"]
				var levs: PackedInt32Array = ch_d["lev"]
				var base_hw := float(ch_d["hw"])
				var best := INF
				var bl := 0
				var bdir := Vector2.ZERO
				var bhw := base_hw
				var fall_bank := -1
				var pool_extra := 0.0
				for si in pts.size() - 1:
					var a := pts[si]
					var b := pts[si + 1]
					var ab := b - a
					var t := clampf((pc - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
					var dd := pc.distance_to(a + ab * t)
					if levs[si] - levs[si + 1] >= 3 and t >= 0.5 and (t - 0.5) * ab.length() <= 1.5:
						fall_bank = maxi(fall_bank, levs[si])
					if levs[si] - levs[si + 1] >= 3:
						pool_extra = maxf(pool_extra, WorldGenerator.plunge_extra(pc, a, ab, levs[si] - levs[si + 1], base_hw))
					if dd < best:
						best = dd
						bl = levs[si] if t < 0.5 else levs[si + 1]
						bdir = ab
						bhw = base_hw
						if ch_d.has("mouth"):
							var left := float(pts.size() - 2 - si) * Basins.STEP
							bhw *= lerpf(Basins.MOUTH_WIDE, 1.0, smoothstep(0.0, Basins.MOUTH_M, left))
					if kind == Basins.RIVER and ch_rect.grow(WorldGenerator.FLOOD_REACH).has_point(pc) and dd < fb:
						fb = dd
						fbl = levs[si] if t < 0.5 else levs[si + 1]
						fhw = base_hw
						fflat = levs[si] == levs[si + 1]
				gap = minf(gap, Mountains.gap(best, vw, gap_r))
				if best < vw + WorldGenerator.BANK_REACH:
					var t := smoothstep(bhw, vw, best)
					var fl := maxi(bl, fall_bank) + 1.0 - WorldGenerator.BANK_DIP * (1.0 - smoothstep(bhw, bhw + WorldGenerator.BANK_TAPER, best))
					var low := WorldGenerator.bank_floor(fl, best - bhw)
					fh = maxf(lerpf(fl, fh, t), low)
					keep = maxf(keep, low)
					vt = minf(vt, t)
					wet_floor = maxf(wet_floor, low)
				wd = minf(wd, best - bhw + WorldGenerator.STREAM_HALF_WIDTH)
				var ford_here := false
				if kind == Basins.RIVER:
					for f_obj in bfords:
						var fd_d: Dictionary = f_obj
						var rel := pc - (fd_d["pos"] as Vector2)
						var fdir: Vector2 = fd_d["dir"]
						if absf(rel.dot(fdir)) <= WorldGenerator.FORD_HALF and absf(rel.dot(Vector2(-fdir.y, fdir.x))) < float(fd_d["hw"]) + WorldGenerator.BAR_WIDTH:
							ford_here = true
					if ford_here and best >= bhw and best < bhw + WorldGenerator.BAR_WIDTH and ch_kind == 0:
						bbar = true
						bford_lev = bl
				if best < bhw and ch_kind == 0:
					ch_kind = kind
					ch_level = bl
					var e := best / maxf(bhw, 0.001)
					if kind == Basins.RIVER:
						ch_depth = lerpf(float(ch_d["deep"]), 1.0, smoothstep(0.3, 0.85, e))
						if ford_here:
							ch_depth = 1.0
							bford = true
						flow = bdir.normalized() * river_mps * (1.0 - 0.6 * e * e)
					else:
						ch_depth = lerpf(2.0, 1.0, smoothstep(0.7, 1.9, best))
						flow = bdir.normalized() * stream_mps * (1.0 - 0.6 * e * e)
					if best >= bhw - WorldGenerator.SHALLOW_RING:
						ch_depth = WorldGenerator.SHALLOW_DEPTH
					if pool_extra > 0.0:
						ch_depth += pool_extra

		var fen_k := 0.0
		var pond_d := INF
		var bog_k := 0.0
		for pi in near_ponds.size():
			var p: Vector4 = near_ponds[pi]
			var pr := WorldGenerator.pond_r(p, x, z)
			var dist_p := Vector2(x, z).distance_to(Vector2(p.x, p.y))
			if dist_p > pr * (2.0 + 2.0 * WorldGenerator.LAKE_LOBE) + WorldGenerator.CULL_M + (Mountains.POND_GAP if mtn_col else 0.0):
				continue
			var dp := dist_p / pr
			wd = minf(wd, (dp - 1.0) * pr + WorldGenerator.STREAM_HALF_WIDTH)
			pond_d = minf(pond_d, (dp - 1.0) * pr)
			var fen := pond_fens[pi] if any_fen else PackedFloat32Array()
			var fen_w := 0.0
			if not fen.is_empty():
				fen_w = Fens.width(fen, atan2(z - p.y, x - p.x))
			gap = minf(gap, Mountains.gap(dp * pr, maxf(2.0 * pr, pr + fen_w + Fens.BLEND) if fen_w > 0.0 else 2.0 * pr, Mountains.pond_gap(pr)))
			if (dp - 2.0) * pr > WorldGenerator.BANK_REACH and (fen_w <= 0.0 or (dp - 1.0) * pr > fen_w + Fens.BLEND):
				continue
			var pl := int(p.w)
			var t := smoothstep(1.0, 2.0, dp)
			if fen_w > 0.0:
				var ds := (dp - 1.0) * pr
				var a := atan2(z - p.y, x - p.x)
				t = lerpf(t, minf(t, smoothstep(fen_w, fen_w + Fens.BLEND, ds)), vt)
				var open := vt * smoothstep(6.0, 12.0, wd)
				fen_k = maxf(fen_k, Fens.fen_share(fen, ds, a) * vt)
				bog_k = maxf(bog_k, Fens.bog_share(fen, ds, a, detail.get_noise_2d(x * 2.0 + 900.0, z * 2.0)) * open)
			var fl := pl + 1.0 - WorldGenerator.BANK_DIP * (1.0 - smoothstep(0.0, WorldGenerator.BANK_TAPER, (dp - 1.0) * pr))
			var low := WorldGenerator.bank_floor(fl, (dp - 1.0) * pr)
			fh = maxf(lerpf(fl, fh, t), low)
			keep = maxf(keep, low)
			wet_floor = maxf(wet_floor, low)
			if dp < 1.0 and ch_kind == 0:
				ch_kind = 3
				ch_level = pl
				ch_depth = lerpf(3.0, 1.0, smoothstep(0.3, 0.8, dp))
				if (1.0 - dp) * pr <= WorldGenerator.SHALLOW_RING:
					ch_depth = WorldGenerator.SHALLOW_DEPTH

		if fb < WorldGenerator.FLOOD_REACH:
			var fw := WorldGenerator.FLOOD_W + floodn.get_noise_2d(x * 1.7 + 900.0, z * 1.7) * WorldGenerator.FLOOD_WANDER
			var patch := smoothstep(WorldGenerator.FLOOD_PATCH, WorldGenerator.FLOOD_PATCH + 0.2, floodn.get_noise_2d(x, z))
			if fb < fw and patch > 0.0:
				flood = (1.0 - smoothstep(fw - WorldGenerator.FLOOD_EDGE, fw, fb)) * patch \
					* (1.0 - smoothstep(WorldGenerator.FLOOD_LOW, WorldGenerator.FLOOD_HIGH, fh_nat - fbl)) \
					* smoothstep(fhw + WorldGenerator.BANK_TAPER, fhw + WorldGenerator.BANK_TAPER + 4.0, fb)
			if flood > 0.0:
				var fl := fbl + 1.0 + WorldGenerator.FLOOD_RISE * smoothstep(fhw, fw, fb) + maxf(0.0, detail.get_noise_2d(x * 1.3, z * 1.3)) * 0.6
				fh = maxf(lerpf(fh, fl, flood), wet_floor)
				if flood > 0.5:
					fh = maxf(fh, fbl + 1.0)
				hm *= 1.0 - flood
				gap *= 1.0 - flood
				if ch_kind == 0 and flood > 0.95 and fflat and fb > fhw + 16.0 and fb < fw - 12.0 and wd > 9.0 \
						and wet_floor <= fbl + 1.0 and oxn.get_noise_2d(x * 0.45 + 7000.0, z * 0.45) > 0.0:
					var on := oxn.get_noise_2d(x, z)
					var og := Vector2(oxn.get_noise_2d(x + 1.0, z) - oxn.get_noise_2d(x - 1.0, z),
						oxn.get_noise_2d(x, z + 1.0) - oxn.get_noise_2d(x, z - 1.0)).length() * 0.5
					var od := absf(on) / maxf(og, 0.0005)
					wd = minf(wd, od - WorldGenerator.OXBOW_HALF + WorldGenerator.STREAM_HALF_WIDTH)
					if od < WorldGenerator.OXBOW_HALF + WorldGenerator.BANK_TAPER:
						fh = minf(fh, fbl + 1.0 - WorldGenerator.BANK_DIP * (1.0 - smoothstep(WorldGenerator.OXBOW_HALF, WorldGenerator.OXBOW_HALF + WorldGenerator.BANK_TAPER, od)))
						keep = maxf(keep, fh)
					if od < WorldGenerator.OXBOW_HALF:
						ch_kind = 3
						ch_level = fbl
						ch_depth = lerpf(WorldGenerator.OXBOW_DEEP, 1.0, smoothstep(0.3, 0.8, od / WorldGenerator.OXBOW_HALF))
						if WorldGenerator.OXBOW_HALF - od <= WorldGenerator.SHALLOW_RING:
							ch_depth = WorldGenerator.SHALLOW_DEPTH

		if fen_k > 0.0 and ch_kind == 0 and flood <= 0.0 and soil > 0 and surface == VoxelDefs.GRASS:
			if bog_k > 0.0:
				fh += bog_k * Fens.BOG_RISE
				if bog_k > 0.5:
					surface = id_bog_moss
					soil = 4
			elif fen_k > 0.6 and wd > 6.0 and clayn.get_noise_2d(x * 1.3 + 4100.0, z * 1.3) > Fens.PEAT_FROM:
				surface = id_peat
				soil = 3
				fh -= 0.5
				if clayn.get_noise_2d(x * 0.6 - 2300.0, z * 0.6 + 900.0) > Fens.IRON_FROM:
					soil = Fens.IRON_SOIL

		if mtn_col and gap > 0.0:
			var rf := Mountains.rise_face(x, z, mountn, large, ridgen, hillsn)
			var mt := rf.x * gap
			fh = Mountains.soften(fh + mt)
			if mt > 0.0:
				var wob := Mountains.wobble(detail, x, z)
				var bare := soil == 0
				if rf.y > 0.0:
					soil = 0
				elif rf.z > 0.0:
					surface = VoxelDefs.GRAVEL
					soil = 2
				elif Mountains.above_tree_line(fh, wob):
					var r1 := Mountains.rise(x + 2.0, z, mountn, large, ridgen, hillsn) * gap
					var r2 := Mountains.rise(x, z + 2.0, mountn, large, ridgen, hillsn) * gap
					var cv := Mountains.cover(fh, Vector2(r1 - mt, r2 - mt).length() * 0.5, wob, detail.get_noise_2d(x * 2.0 - 517.0, z * 2.0 + 331.0) * 2.0)
					if cv == Mountains.ROCK:
						soil = 0
					elif cv == Mountains.SCREE:
						if not bare:
							surface = VoxelDefs.GRAVEL
							soil = 2
					else:
						soil = mini(soil, 1)

		var beach := false
		var rock_shelf := false
		var rock_reef := false
		var shoal := 0.0
		var reef := 0.0
		if not strip:
			var seas := Basins.seas_for(Rect2(x, z, 1.0, 1.0), sd)
			if not seas.is_empty():
				var sdist := Basins.sea_dist(seas, x + 0.5, z + 0.5, sd)
				wd = minf(wd, sdist + WorldGenerator.STREAM_HALF_WIDTH)
				if sdist < Basins.SEA_COAST:
					var st := smoothstep(0.0, Basins.SEA_COAST, sdist)
					var sfl := Basins.SEA_LEVEL + 1.0 - WorldGenerator.BANK_DIP * (1.0 - smoothstep(0.0, WorldGenerator.BANK_TAPER, sdist))
					fh = maxf(maxf(lerpf(sfl, fh, st * st), sfl), keep)
				if sdist >= 0.0:
					var rise := Basins.isle_rise(seas, x + 0.5, z + 0.5)
					if Basins.rocky_isle(seas, x + 0.5, z + 0.5):
						soil = 0
					if rise >= 0.0:
						fh = maxf(Basins.SEA_LEVEL + 1.0 - WorldGenerator.BANK_DIP * (1.0 - smoothstep(0.0, WorldGenerator.BANK_TAPER, sdist)), Basins.SEA_LEVEL + 1.0 + rise)
				if sdist < Basins.SEA_COAST:
					if sdist < 0.0:
						var sdeep := lerpf(1.0, WorldGenerator.SEA_DEEP, smoothstep(0.0, WorldGenerator.SEA_SHELF, -sdist))
						sdeep += WorldGenerator.SEA_DROP * smoothstep(WorldGenerator.SEA_DROP_FROM, WorldGenerator.SEA_DROP_FULL, -sdist)
						shoal = Basins.shoal_lift(seas, x + 0.5, z + 0.5)
						if shoal > 0.0:
							sdeep = lerpf(sdeep, WorldGenerator.SHALLOW_DEPTH, shoal)
						reef = Basins.reef_lift(seas, x + 0.5, z + 0.5)
						if reef > 0.0:
							sdeep = minf(sdeep, lerpf(sdeep, Basins.REEF_DEPTH, reef))
						if ch_kind == 0 or (ch_level <= Basins.SEA_LEVEL and sdeep > ch_depth):
							ch_kind = 4
							ch_level = Basins.SEA_LEVEL
							ch_depth = sdeep
							flow = Vector2.ZERO
							rock_reef = SeaBiomes.is_reef(x + 0.5, z + 0.5, -sdist, sdeep, sd)
					elif ch_kind == 0 and soil > 0 and sdist < WorldGenerator.BEACH_M + bedn.get_noise_2d(x * 0.3, z * 0.3) * WorldGenerator.BEACH_VARY and fh < Basins.SEA_LEVEL + WorldGenerator.BEACH_RISE:
						beach = true
					if TidePools.shelf(x + 0.5, z + 0.5, sd, sdist) and (ch_kind == 4 or (ch_kind == 0 and fh < Basins.SEA_LEVEL + WorldGenerator.BEACH_RISE)):
						rock_shelf = true
						beach = false
						if ch_kind == 4:
							ch_depth = TidePools.OUT_DEPTH
						else:
							fh = float(Basins.SEA_LEVEL)
							var pd := TidePools.pool_depth(x, z, sd, sdist)
							if pd > 0.0:
								ch_kind = 5
								ch_level = Basins.SEA_LEVEL
								ch_depth = pd
								flow = Vector2.ZERO

		var h := int(round(fh))
		var bar := at_ford and ch_kind == 0 and dr >= WorldGenerator.RIVER_HALF_WIDTH and dr < WorldGenerator.RIVER_HALF_WIDTH + WorldGenerator.BAR_WIDTH
		if bbar and ch_kind == 0:
			bar = true
		if bar:
			h = bford_lev if bbar else rl
			surface = VoxelDefs.GRAVEL
			soil = 2
		if ch_kind != 0:
			var d2 := clampi(int(round(ch_depth * 2.0)), 1, int((WorldGenerator.SEA_DEEP + WorldGenerator.SEA_DROP + WorldGenerator.SEA_HOLE) * 2.0) if ch_kind == 4 else 6)
			h = ch_level - (d2 >> 1)
			if ch_kind == 3:
				surface = VoxelDefs.CLAY if clayn.get_noise_2d(x, z) > -0.1 else VoxelDefs.SAND
			elif ch_kind == 4:
				surface = VoxelDefs.GRAVEL if reef > 0.3 else (VoxelDefs.SAND if shoal > 0.2 or bedn.get_noise_2d(x * 0.5, z * 0.5) > -0.45 else VoxelDefs.GRAVEL)
			elif ch_kind == 1 and (at_ford or bford):
				surface = VoxelDefs.GRAVEL
			else:
				surface = VoxelDefs.SAND if bedn.get_noise_2d(x, z) > 0.0 else VoxelDefs.GRAVEL
			soil = 0 if (rock_shelf or (rock_reef and ch_kind == 4)) else 2
		elif rock_shelf:
			soil = 0
		elif beach and soil > 0:
			surface = VoxelDefs.SAND
			soil = 3
		elif surface == VoxelDefs.GRASS and soil > 0 and pond_d >= 0.0 and pond_d < WorldGenerator.MUD_SHORE_M + clayn.get_noise_2d(x * 1.9 + 1500.0, z * 1.9) * 1.2 \
				and clayn.get_noise_2d(x * 0.7 + 3000.0, z * 0.7) > -0.35:
			soil = 2
		elif wd < 6.0 and soil > 0 and clayn.get_noise_2d(x, z) > -0.25:
			surface = VoxelDefs.CLAY
			soil = 3
		if ch_kind == 0 and not bar and soil > 0 and not salts.is_empty() \
				and SaltSprings.crusted(SaltSprings.edge_dist(salts, x, z), clayn.get_noise_2d(x * 3.0, z * 3.0)):
			surface = id_salt_crust
		if ch_kind == 0 and not bar and (soil == 0 or surface != VoxelDefs.GRAVEL):
			var s2 := int(round(fh * 2.0))
			h = (s2 + 1) >> 1
		return {
			"h": h,
			"wd": wd,
			"flow": flow,
			"surface": surface if soil > 0 else 0,
			"soil": clampi(soil, 0, 255),
			"ch_kind": ch_kind,
			"water_top": ch_level if ch_kind != 0 else -1,
		}

	## Raw rock block at (x, y, z) given column height h and soil depth.
	func rock_at(x: int, y: int, z: int, h: int, beds: Vector4, chalk_in: float) -> int:
		return Geology.rock(x, y, z, sd, beds, geo_ids, h, chalk_in)

	## Copper richness matching Panning.richness() without filling chunks.
	func copper_richness(x: int, z: int) -> float:
		var cc := Vector2i(x >> 4, z >> 4)
		if world.columns.has(cc):
			return Panning.richness(world, x, z)
		var c := Panning.pcfg()
		var min_flow := float(c.get("min_flow", 0.02))
		var step := float(c.get("step_m", 8.0))
		var decay := maxf(1.0, float(c.get("decay_m", 90.0)))
		var reach := int(c.get("reach_m", 3))
		var depth := int(c.get("ore_depth", 6))
		var steps := int(c.get("steps", 25))
		var p := Vector2(x + 0.5, z + 0.5)
		var dist := 0.0
		var total := 0.0
		var start_col := sample_col(x, z)
		var start_flow: Vector2 = start_col["flow"]
		var still := start_flow.length() < min_flow
		var stride := maxi(1, reach)
		for _i in steps:
			var cx := floori(p.x)
			var cz := floori(p.y)
			var n_ore := 0
			for dz in range(-reach, reach + 1, stride):
				for dx in range(-reach, reach + 1, stride):
					var sc := sample_col(cx + dx, cz + dz)
					var h: int = sc["h"]
					var soil: int = sc["soil"]
					var y_top := h - soil
					var y_lo := maxi(0, h - depth + 1)
					if y_top < y_lo:
						continue
					var beds := Geology.column(cx + dx, cz + dz, sd, strata, fold, belt)
					for y in range(y_top, y_lo - 1, -1):
						if Geology.rock(cx + dx, y, cz + dz, sd, beds, geo_ids, h, 0.0) == id_copper_ore:
							n_ore += 1
			total += float(n_ore) * exp(-dist / decay)
			var col_i := sample_col(cx, cz)
			var f: Vector2 = col_i["flow"]
			if f.length() < min_flow:
				break
			p -= f.normalized() * step
			dist += step
		var r := 1.0 - exp(-total / maxf(0.001, float(c.get("scale", 6.0))))
		if still:
			r *= float(c.get("still_mult", 0.3))
		return clampf(r, 0.0, 1.0)


func _initialize() -> void:
	_run.call_deferred()


func _parse_args() -> Dictionary:
	var n_seeds := DEFAULT_SEEDS
	var max_r := DEFAULT_MAX_R
	var json_path := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seeds="):
			var v := arg.trim_prefix("--seeds=")
			if v.is_valid_int():
				n_seeds = maxi(1, int(v))
		elif arg.begins_with("--max-r="):
			var v := arg.trim_prefix("--max-r=")
			if v.is_valid_float():
				max_r = maxf(512.0, float(v))
		elif arg.begins_with("--json="):
			json_path = arg.trim_prefix("--json=")
	return {"seeds": n_seeds, "max_r": max_r, "json": json_path}


func _seed_list(count: int) -> Array[int]:
	var out: Array[int] = [SaveSlots.DEFAULT_SEED]
	var i := 0
	while out.size() < count:
		if i < EXTRA_SEEDS.size():
			out.append(EXTRA_SEEDS[i])
		else:
			out.append(20020 + (i - EXTRA_SEEDS.size() + 1) * 1009)
		i += 1
	return out


func _run() -> void:
	var opts := _parse_args()
	var seed_count: int = opts["seeds"]
	var max_r: float = opts["max_r"]
	var json_path: String = opts["json"]
	var seeds := _seed_list(seed_count)
	var t_all := Time.get_ticks_usec()
	print("== Path resource distances (%d seeds, max radius %.0f m) ==" % [seeds.size(), max_r])
	print("Default seed: %d" % SaveSlots.DEFAULT_SEED)
	print("10-min reference: sprint %.0f m (6.8 m/s), walk %.0f m (4.3 m/s)" % [SPRINT_10M_M, WALK_10M_M])
	print("")

	var all_results: Array = []
	for si in seeds.size():
		var sd: int = seeds[si]
		var t0 := Time.get_ticks_usec()
		var res := _measure_seed(sd, max_r)
		var dt := (Time.get_ticks_usec() - t0) / 1000000.0
		res["elapsed_s"] = dt
		all_results.append(res)
		var sp: Array = res["spawn"]
		print("[%2d/%d] seed=%d spawn=(%.1f, %.1f) settlement=%s clay=%s copper_st=%s copper_ore=%s moor=%s bog_iron=%s iron_bare=%s salt=%s (%.2f s)" % [
			si + 1, seeds.size(), sd, float(sp[0]), float(sp[1]),
			_fmt(res["d"]["settlement"]),
			_fmt(res["d"]["clay_surface"]),
			_fmt(res["d"]["copper_stream_faint"]),
			_fmt(res["d"]["copper_ore_6"]),
			_fmt(res["d"]["granite_moor_edge"]),
			_fmt(res["d"]["fen_bog_iron"]),
			_fmt(res["d"]["iron_bed_bare"]),
			_fmt(res["d"]["salt_spring"]),
			dt,
		])

	var total_s := (Time.get_ticks_usec() - t_all) / 1000000.0
	print("")
	print("== Summary (metres from spawn, %d seeds, total %.2f s) ==" % [seeds.size(), total_s])
	print("%-38s %8s %8s %8s %8s %8s" % ["Resource", "min", "median", "max", "default", "miss@10m"])
	var summary := {}
	for key in RESOURCE_KEYS:
		var vals: Array[float] = []
		var missing_all := 0
		var miss_sprint := 0
		for r in all_results:
			var v: float = r["d"][key]
			if v < 0.0:
				missing_all += 1
				miss_sprint += 1
			else:
				vals.append(v)
				if v > SPRINT_10M_M:
					miss_sprint += 1
		vals.sort()
		var mn := -1.0
		var md := -1.0
		var mx := -1.0
		if not vals.is_empty():
			mn = vals[0]
			mx = vals[vals.size() - 1]
			var mid := vals.size() >> 1
			if (vals.size() & 1) == 1:
				md = vals[mid]
			else:
				md = 0.5 * (vals[mid - 1] + vals[mid])
		var def_v: float = all_results[0]["d"][key]
		summary[key] = {
			"min": mn, "median": md, "max": mx, "default": def_v,
			"found": vals.size(), "missing": missing_all, "over_10m_sprint": miss_sprint,
		}
		print("%-38s %8s %8s %8s %8s %4d/%-3d" % [
			str(RESOURCE_LABELS[key]),
			_fmt(mn), _fmt(md), _fmt(mx), _fmt(def_v),
			miss_sprint, seeds.size(),
		])

	print("")
	print("Total wall time: %.2f s" % total_s)
	if json_path != "":
		var payload := {
			"seeds": seeds,
			"max_r": max_r,
			"total_s": total_s,
			"sprint_10m_m": SPRINT_10M_M,
			"walk_10m_m": WALK_10M_M,
			"summary": summary,
			"per_seed": all_results,
		}
		var fa := FileAccess.open(json_path, FileAccess.WRITE)
		if fa != null:
			fa.store_string(JSON.stringify(payload, "\t"))
			fa.close()
			print("Wrote JSON: %s" % json_path)
		else:
			push_error("Failed to open --json path: %s" % json_path)
	quit(0)


func _fmt(v: float) -> String:
	if v < 0.0:
		return "none"
	return "%.0f" % v


func _measure_seed(sd: int, max_r: float) -> Dictionary:
	var w := VoxelWorld.new()
	w.set_span(WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS)
	w.world_seed = sd
	var gen := WorldGenerator.new(w, sd)
	w.gen = gen
	gen.run(true, false)
	gen.build_region(Vector2i.ZERO, true)

	var samp := Sampler.new()
	samp.setup(w, gen, sd)

	var spawn := _find_spawn(w, gen)
	var sp := Vector2(spawn.x, spawn.z)

	var d := {}
	for key in RESOURCE_KEYS:
		d[key] = -1.0

	# 1. Settlement (exact from built region 0,0; expand to neighbours if empty).
	d["settlement"] = _find_settlement(w, gen, sp)

	# 2. Region (0,0) generated entities: bank chert, outcrop chert, ford sandstone slab.
	var ent_d := _scan_r0_entities(w, sp)
	d["chert_bank"] = ent_d["chert_bank"]
	d["chert_outcrop"] = ent_d["chert_outcrop"]
	d["sandstone_slab_ford"] = ent_d["sandstone_slab_ford"]
	if d["chert_outcrop"] < 0.0:
		var ocs := gen._outcrops_near(Vector2i.ZERO)
		var best_oc := INF
		for oc in ocs:
			best_oc = minf(best_oc, maxf(0.0, sp.distance_to(oc) - WorldGenerator.OUTCROP_RADIUS))
		if best_oc < INF:
			d["chert_outcrop"] = best_oc

	# 3. Clay at surface (dry bank clay in built region 0,0 first, then outward).
	d["clay_surface"] = _find_clay(w, samp, sp, max_r)

	# 4. Granite moor (Geology.domes_near / nearest_dome).
	var moor := _find_moor(sd, sp)
	d["granite_moor_edge"] = moor["edge"]
	d["granite_moor_centre"] = moor["centre"]

	# 5. Coal basin (exact from Geology.coal_basin_of + ragged edge ray march).
	d["coal_basin_edge"] = _find_coal_basin(sd, samp.strata, sp)
	d["coal_seam_bare"] = _find_coal_bare(sd, samp, sp)

	# 6. Chalk belt and bare chalk/flint rock.
	var chalk_d := _find_chalk(samp, sp, max_r)
	d["chalk_belt"] = chalk_d["belt"]
	d["chalk_rock_bare"] = chalk_d["bare"]

	# 7. Salt spring and sea shore brine.
	d["salt_spring"] = _find_salt_spring(gen, sp)
	d["sea_brine"] = _find_sea_shore(sd, sp, max_r)

	# 8. Fen and fen with bog iron bed (exact Fens.of_basin + hollow noise check).
	var fen_d := _find_fen_and_bog_iron(samp, sp, max_r)
	d["fen_any"] = fen_d["fen_any"]
	d["fen_bog_iron"] = fen_d["fen_bog_iron"]

	# 9. Copper stream (Panning richness along rivers/streams) and copper ore within 6 blocks.
	var cu_st := _find_copper_stream(samp, sp, max_r)
	d["copper_stream_faint"] = cu_st["faint"]
	d["copper_stream_good"] = cu_st["good"]
	d["copper_ore_6"] = _find_copper_ore_6(samp, sp, max_r)

	# 10. Sandstone rock and hematite/limonite beds (coarse outward scan + outcrops/hills).
	var rock_d := _scan_rocks_outward(samp, sp, max_r)
	d["sandstone_rock_bare"] = rock_d["sandstone_bare"]
	d["sandstone_rock_6"] = rock_d["sandstone_6"]
	d["iron_bed_bare"] = rock_d["iron_bare"]
	d["iron_bed_bare_slate"] = rock_d["iron_bare_slate"]
	d["iron_bed_under_soil"] = rock_d["iron_under"]
	d["iron_bed_6"] = rock_d["iron_6"]

	w.free()
	return {"seed": sd, "spawn": [spawn.x, spawn.z], "d": d}


func _find_spawn(w: VoxelWorld, gen: WorldGenerator) -> Vector3:
	var c := Vector2i(int(WorldStart.SPAWN_HINT.x), int(WorldStart.SPAWN_HINT.z))
	for r in range(0, 60):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var x := c.x + dx
				var z := c.y + dz
				var y := w.gen_height(x, z)
				if y >= 0 and gen.gen_ground(x, y, z) == VoxelDefs.GRASS:
					return Vector3(x + 0.5, y + (0.5 if gen.gen_is_half(x, y, z) else 1.0), z + 0.5)
	return Vector3(c.x + 0.5, 40 + Basins.LIFT, c.y + 0.5)


func _find_settlement(w: VoxelWorld, gen: WorldGenerator, sp: Vector2) -> float:
	var sites := SettlementSites.sites_of(w)
	if sites.is_empty():
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				if dx == 0 and dz == 0:
					continue
				gen.build_region(Vector2i(dx, dz), true)
		sites = SettlementSites.sites_of(w)
	var best := INF
	for s_obj in sites:
		var s: Dictionary = s_obj
		var p: Vector3 = s["pos"]
		best = minf(best, sp.distance_to(Vector2(p.x, p.z)))
	return -1.0 if best == INF else best


func _scan_r0_entities(w: VoxelWorld, sp: Vector2) -> Dictionary:
	var best_bank_chert := INF
	var best_outcrop_chert := INF
	var best_slab := INF
	var outcrops := PackedVector2Array(WorldGenerator.OUTCROPS)
	for e_obj in w.generated_entities:
		var e: Dictionary = e_obj
		if str(e.get("type", "")) != "item":
			continue
		var item := str(e.get("item", ""))
		if item != "chert_nodule" and item != "sandstone_slab":
			continue
		var p: Vector3 = e["pos"]
		var px := Vector2(p.x, p.z)
		var dist := sp.distance_to(px)
		if item == "sandstone_slab":
			best_slab = minf(best_slab, dist)
			continue
		var st: Dictionary = e.get("state", {})
		var parts: Array = st.get("parts", [])
		if parts.is_empty():
			continue
		var mat := str((parts[0] as Dictionary).get("material", ""))
		if mat != "chert" and mat != "flint":
			continue
		var on_oc := false
		for oc in outcrops:
			if px.distance_to(oc) < WorldGenerator.OUTCROP_RADIUS * 1.15:
				on_oc = true
				break
		if on_oc:
			best_outcrop_chert = minf(best_outcrop_chert, dist)
		else:
			best_bank_chert = minf(best_bank_chert, dist)
	return {
		"chert_bank": -1.0 if best_bank_chert == INF else best_bank_chert,
		"chert_outcrop": -1.0 if best_outcrop_chert == INF else best_outcrop_chert,
		"sandstone_slab_ford": -1.0 if best_slab == INF else best_slab,
	}


func _find_clay(w: VoxelWorld, samp: Sampler, sp: Vector2, max_r: float) -> float:
	var cx := floori(sp.x)
	var cz := floori(sp.y)
	# Built region (0, 0) first at 1 m resolution out to its edge.
	for r in range(0, 512):
		if r > max_r:
			return -1.0
		var found := INF
		for k in range(-r, r + 1):
			var pts: Array[Vector2i] = [
				Vector2i(cx + k, cz - r),
				Vector2i(cx + k, cz + r),
				Vector2i(cx - r, cz + k),
				Vector2i(cx + r, cz + k),
			]
			for pt in pts:
				if not w.columns.has(Vector2i(pt.x >> 4, pt.y >> 4)):
					continue
				var soil := w.soil_at(pt.x, pt.y)
				if soil.x == VoxelDefs.CLAY and w.water_surface(pt.x, pt.y) < 0:
					found = minf(found, sp.distance_to(Vector2(pt.x + 0.5, pt.y + 0.5)))
		if found < INF:
			return found
	# Fallback if region (0, 0) somehow had none: coarse outward scan.
	var step := 8
	for r in range(step, int(max_r) + 1, step):
		var found := INF
		for k in range(-r, r + 1, step):
			var pts: Array[Vector2i] = [
				Vector2i(cx + k, cz - r),
				Vector2i(cx + k, cz + r),
				Vector2i(cx - r, cz + k),
				Vector2i(cx + r, cz + k),
			]
			for pt in pts:
				var sc := samp.sample_col(pt.x, pt.y)
				if int(sc["surface"]) == VoxelDefs.CLAY and int(sc["ch_kind"]) == 0:
					found = minf(found, sp.distance_to(Vector2(pt.x + 0.5, pt.y + 0.5)))
		if found < INF:
			return found
	return -1.0


func _find_moor(sd: int, sp: Vector2) -> Dictionary:
	var best_centre := INF
	var best_edge := INF
	var reach := float(Geology.FAR_TILE * Geology.REGION)
	while true:
		var ds := Geology.domes_near(sd, sp, reach)
		for i in range(0, ds.size(), 3):
			var c := Vector2(ds[i], ds[i + 1])
			var rad := ds[i + 2]
			var dc := sp.distance_to(c)
			var de := maxf(0.0, dc - rad)
			if dc < best_centre:
				best_centre = dc
			if de < best_edge:
				best_edge = de
		if best_centre <= reach:
			break
		reach *= 2.0
	return {
		"edge": -1.0 if best_edge == INF else best_edge,
		"centre": -1.0 if best_centre == INF else best_centre,
	}


func _find_coal_basin(sd: int, strata: FastNoiseLite, sp: Vector2) -> float:
	var best := INF
	for cz in range(-1, 2):
		for cx in range(-1, 2):
			var b := Geology.coal_basin_of(cx, cz, sd)
			var c := Vector2(b[0], b[1])
			var dc := sp.distance_to(c)
			if dc - b[2] * (1.0 + Geology.COAL_RAGGED) >= best:
				continue
			# March along ray from spawn toward basin centre to hit ragged edge.
			var dir := (c - sp).normalized()
			var start_d := maxf(0.0, dc - b[2] * (1.0 + Geology.COAL_RAGGED) - 4.0)
			var t := start_d
			while t <= dc:
				var q := sp + dir * t
				if Geology.coal(q.x, q.y, sd, strata) > 0.0:
					best = minf(best, t)
					break
				t += 2.0
	return -1.0 if best == INF else best


func _find_coal_bare(sd: int, samp: Sampler, sp: Vector2) -> float:
	var best := INF
	for cz in range(-1, 2):
		for cx in range(-1, 2):
			var b := Geology.coal_basin_of(cx, cz, sd)
			var c := Vector2(b[0], b[1])
			var rad := b[2] * (1.0 + Geology.COAL_RAGGED)
			if sp.distance_to(c) - rad >= best:
				continue
			var x0 := floori(c.x - rad)
			var x1 := ceili(c.x + rad)
			var z0 := floori(c.y - rad)
			var z1 := ceili(c.y + rad)
			for z in range(z0, z1 + 1, 6):
				for x in range(x0, x1 + 1, 6):
					var dist := sp.distance_to(Vector2(x + 0.5, z + 0.5))
					if dist >= best:
						continue
					var sc := samp.sample_col(x, z)
					if int(sc["soil"]) != 0:
						continue
					var beds := Geology.column(x, z, sd, samp.strata, samp.fold, samp.belt)
					if beds.z != 0.0 or int(beds.w) < 8:
						continue
					var h: int = sc["h"]
					if samp.rock_at(x, h, z, h, beds, 0.0) == samp.id_coal:
						best = dist
	return -1.0 if best == INF else best


func _find_chalk(samp: Sampler, sp: Vector2, max_r: float) -> Dictionary:
	var best_belt := INF
	var best_bare := INF
	var cx := floori(sp.x)
	var cz := floori(sp.y)
	var step := 8
	var r := 0
	while float(r) <= max_r:
		if r > 2000:
			step = 16
		var stop_belt := best_belt < float(r) - 24.0
		var stop_bare := best_bare < float(r) - 24.0
		if stop_belt and stop_bare:
			break
		if r == 0:
			var ch0 := Geology.chalk(cx, cz, samp.sd, samp.strata, samp.fold)
			if ch0 > 0.0:
				var beds0 := Geology.column(cx, cz, samp.sd, samp.strata, samp.fold, samp.belt)
				if beds0.z == 0.0:
					best_belt = 0.0
					var sc0 := samp.sample_col(cx, cz)
					if int(sc0["soil"]) == 0:
						var h0: int = sc0["h"]
						var rk0 := samp.rock_at(cx, h0, cz, h0, beds0, ch0)
						if rk0 == samp.id_chalk or rk0 == samp.id_flint_band:
							best_bare = 0.0
		else:
			var k := -r
			while k <= r:
				for pt in [
					Vector2i(cx + k, cz - r),
					Vector2i(cx + k, cz + r),
					Vector2i(cx - r, cz + k),
					Vector2i(cx + r, cz + k),
				]:
					var dist := sp.distance_to(Vector2(pt.x + 0.5, pt.y + 0.5))
					if dist >= best_belt and dist >= best_bare:
						continue
					var ch_v := Geology.chalk(pt.x, pt.y, samp.sd, samp.strata, samp.fold)
					if ch_v <= 0.0:
						continue
					var vent := Geology.vent_of(floori(pt.x / float(Geology.REGION)), floori(pt.y / float(Geology.REGION)), samp.sd)
					if not vent.is_empty():
						continue
					var dome := Geology.dome_of(floori(pt.x / float(Geology.REGION)), floori(pt.y / float(Geology.REGION)), samp.sd)
					if not dome.is_empty():
						continue
					if dist < best_belt:
						best_belt = dist
					if ch_v > 0.6 and dist < best_bare:
						var sc := samp.sample_col(pt.x, pt.y)
						if int(sc["soil"]) == 0:
							var beds := Geology.column(pt.x, pt.y, samp.sd, samp.strata, samp.fold, samp.belt)
							if beds.z == 0.0:
								var h: int = sc["h"]
								var rk := samp.rock_at(pt.x, h, pt.y, h, beds, ch_v)
								if rk == samp.id_chalk or rk == samp.id_flint_band:
									best_bare = dist
				k += step
		r += step
	return {
		"belt": -1.0 if best_belt == INF else best_belt,
		"bare": -1.0 if best_bare == INF else best_bare,
	}


func _find_salt_spring(gen: WorldGenerator, sp: Vector2) -> float:
	var best := INF
	for ring in range(1, 5):
		for rz in range(-ring, ring + 2):
			for rx in range(-ring, ring + 2):
				var r := Vector2i(rx, rz)
				if WorldGenerator.in_first_map(r):
					continue
				var s := SaltSprings.of_region(gen, r)
				if s.is_empty():
					continue
				var edge := maxf(0.0, sp.distance_to(Vector2(s[0], s[1])) - s[2])
				best = minf(best, edge)
		if best < INF and ring >= 2:
			break
	return -1.0 if best == INF else best


func _find_sea_shore(sd: int, sp: Vector2, max_r: float) -> float:
	var best := INF
	for ring in range(1, 5):
		var found_any := false
		for bz in range(-ring, ring + 1):
			for bx in range(-ring, ring + 1):
				if maxi(absi(bx), absi(bz)) != ring:
					continue
				var b := Vector2i(bx, bz)
				if not Basins.is_sea(b, sd):
					continue
				found_any = true
				var l := Basins.lake(b, sd)
				var c := Vector2(l.x, l.y)
				var max_sheet := l.z + Basins.SEA_WOBBLE
				var lb := maxf(0.0, sp.distance_to(c) - max_sheet)
				if lb >= best:
					continue
				# March from spawn toward sea centre to find exact shore.
				var dir := (c - sp).normalized()
				var dc := sp.distance_to(c)
				var t := lb
				while t <= dc:
					var q := sp + dir * t
					if t > max_r:
						break
					if Basins.sea_dist_at(q.x, q.y, sd) <= 0.0:
						best = minf(best, t)
						break
					t += 8.0
		if found_any and ring >= 3:
			break
	return -1.0 if best == INF else best


func _find_fen_and_bog_iron(samp: Sampler, sp: Vector2, max_r: float) -> Dictionary:
	var best_fen := INF
	var best_iron := INF
	var cands: Array = []
	var max_ring := ceili((max_r + Basins.CELL) / float(Basins.CELL))
	for bz in range(-max_ring, max_ring + 1):
		for bx in range(-max_ring, max_ring + 1):
			var b := Vector2i(bx, bz)
			var f := Fens.of_basin(b, samp.sd)
			if f.is_empty():
				continue
			var l := Basins.lake(b, samp.sd)
			var c := Vector2(l.x, l.y)
			var reach := l.z * (1.0 + WorldGenerator.LAKE_LOBE) + f[0] * (1.0 + Fens.WANDER)
			var lb := maxf(0.0, sp.distance_to(c) - reach)
			if lb > max_r:
				continue
			cands.append([lb, b, l, f])
	cands.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for item in cands:
		var lb := float(item[0])
		if lb >= best_fen and lb >= best_iron:
			break
		var l: Vector4 = item[2]
		var f: PackedFloat32Array = item[3]
		var lc := Vector2(l.x, l.y)
		var w_max := f[0] * (1.0 + Fens.WANDER)
		var r_steps := maxi(1, ceili(w_max / 4.0))
		for ai in 72:
			var ang := float(ai) * TAU / 72.0
			var w_a := Fens.width(f, ang)
			var probe := lc + Vector2(cos(ang), sin(ang)) * (l.z + w_a)
			var pr := WorldGenerator.pond_r(l, probe.x, probe.y)
			var shore_pt := lc + Vector2(cos(ang), sin(ang)) * pr
			var d_shore := sp.distance_to(shore_pt)
			if d_shore - w_a >= best_fen and d_shore - w_a >= best_iron:
				continue
			for ri in range(1, r_steps + 1):
				var ds := float(ri) * 4.0
				if ds >= w_a:
					break
				var q := lc + Vector2(cos(ang), sin(ang)) * (pr + ds)
				var x := floori(q.x)
				var z := floori(q.y)
				var dist := sp.distance_to(Vector2(x + 0.5, z + 0.5))
				if dist >= best_fen and dist >= best_iron:
					continue
				if dist < best_fen:
					best_fen = dist
				if dist >= best_iron:
					continue
				if Fens.fen_share(f, ds, ang) <= 0.6:
					continue
				if samp.clayn.get_noise_2d(x * 1.3 + 4100.0, z * 1.3) <= Fens.PEAT_FROM:
					continue
				if samp.clayn.get_noise_2d(x * 0.6 - 2300.0, z * 0.6 + 900.0) <= Fens.IRON_FROM:
					continue
				var sc := samp.sample_col(x, z)
				if int(sc["surface"]) == samp.id_peat and int(sc["soil"]) == Fens.IRON_SOIL and int(sc["ch_kind"]) == 0:
					best_iron = dist
	return {
		"fen_any": -1.0 if best_fen == INF else best_fen,
		"fen_bog_iron": -1.0 if best_iron == INF else best_iron,
	}


func _find_copper_stream(samp: Sampler, sp: Vector2, max_r: float) -> Dictionary:
	var best_faint := INF
	var best_good := INF
	var max_reg := ceili(max_r / float(WorldGenerator.REGION))
	var regs: Array = []
	for rz in range(-max_reg, max_reg + 1):
		for rx in range(-max_reg, max_reg + 1):
			var r := Vector2i(rx, rz)
			var rect := Rect2(rx * WorldGenerator.REGION, rz * WorldGenerator.REGION, WorldGenerator.REGION, WorldGenerator.REGION)
			var near := Vector2(clampf(sp.x, rect.position.x, rect.end.x), clampf(sp.y, rect.position.y, rect.end.y))
			var lb := sp.distance_to(near)
			if lb <= max_r:
				regs.append([lb, r])
	regs.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))

	var checked_keys := {}
	for entry in regs:
		var lb := float(entry[0])
		if lb >= best_faint and lb >= best_good:
			break
		var r: Vector2i = entry[1]
		var pts: PackedVector2Array = PackedVector2Array()
		if WorldGenerator.in_first_map(r):
			# Strip river in this region, sampled every 8 m.
			var z0 := r.y * WorldGenerator.REGION
			var z1 := (r.y + 1) * WorldGenerator.REGION
			for z in range(z0, z1, 8):
				var rx_f := WorldGenerator.river_center(z, samp.sd, samp.rivern, r.x)
				pts.append(Vector2(rx_f, float(z)))
			# Strip streams in this region.
			for s_obj in samp.gen._streams_of(r):
				var s: Dictionary = s_obj
				var sx0 := int(s["x0"])
				var sx1 := int(s["x1"])
				var sz0 := float(s["z0"])
				var sph := float(s["phase"])
				for x in range(sx0, sx1 + 1, 8):
					pts.append(Vector2(float(x), WorldGenerator.stream_z(x, sz0, sph, samp.streamn)))
		else:
			for ch_obj in samp.gen._chans_of(r):
				var ch: Dictionary = ch_obj
				var ck := int(ch["key"])
				if checked_keys.has(ck):
					continue
				checked_keys[ck] = true
				var cpts: PackedVector2Array = ch["pts"]
				for i in range(0, cpts.size(), 1):
					pts.append(cpts[i])

		for p in pts:
			var dist := sp.distance_to(p)
			if dist > max_r or (dist >= best_faint and dist >= best_good):
				continue
			var x := floori(p.x)
			var z := floori(p.y)
			var sc := samp.sample_col(x, z)
			var surf := int(sc["surface"])
			if surf != samp.id_sand and surf != samp.id_gravel:
				# Check 1-2 m aside in case centreline hit something odd.
				if int(sc["ch_kind"]) == 0:
					continue
			var rich := samp.copper_richness(x, z)
			if rich >= 0.06 and dist < best_faint:
				best_faint = dist
			if rich >= 0.20 and dist < best_good:
				best_good = dist
	return {
		"faint": -1.0 if best_faint == INF else best_faint,
		"good": -1.0 if best_good == INF else best_good,
	}


func _find_copper_ore_6(samp: Sampler, sp: Vector2, max_r: float) -> float:
	var best := INF
	var max_reg := ceili(max_r / float(Geology.REGION))
	var regs: Array = []
	for rz in range(-max_reg, max_reg + 1):
		for rx in range(-max_reg, max_reg + 1):
			var r := Vector2i(rx, rz)
			var rect := Rect2(rx * Geology.REGION, rz * Geology.REGION, Geology.REGION, Geology.REGION)
			var near := Vector2(clampf(sp.x, rect.position.x, rect.end.x), clampf(sp.y, rect.position.y, rect.end.y))
			var lb := sp.distance_to(near)
			if lb <= max_r:
				regs.append([lb, r])
	regs.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))

	# 1. Check fault planes first (high ore density: 22% * close) at 2 m step.
	for entry in regs:
		var lb := float(entry[0])
		if lb >= best:
			break
		var r: Vector2i = entry[1]
		var f := Geology.fault_of(r.x, r.y, samp.sd)
		var fc := Vector2(f[0], f[1])
		if sp.distance_to(fc) - Geology.FAULT_REACH >= best:
			continue
		var dir := Vector2(f[2], f[3])
		var nrm := Vector2(-dir.y, dir.x)
		var along := -Geology.FAULT_REACH
		while along <= Geology.FAULT_REACH:
			var across := -Geology.FAULT_ZONE + 1.0
			while across <= Geology.FAULT_ZONE - 1.0:
				var q := fc + dir * along + nrm * across
				var dist := sp.distance_to(q)
				if dist < best:
					var x := floori(q.x)
					var z := floori(q.y)
					if _has_copper_ore_6(samp, x, z):
						best = dist
				across += 2.0
			along += 2.0

	# 2. Check contact ore (sandstone-shale contact, 4% chance) on expanding grid.
	var cx := floori(sp.x)
	var cz := floori(sp.y)
	var step := 4
	var r_scan := 0
	while float(r_scan) <= minf(max_r, best + 8.0):
		if r_scan > 600:
			step = 8
		if r_scan > 2000:
			step = 16
		var k := -r_scan
		while k <= r_scan:
			var pts: Array[Vector2i] = [
				Vector2i(cx + k, cz - r_scan),
				Vector2i(cx + k, cz + r_scan),
				Vector2i(cx - r_scan, cz + k),
				Vector2i(cx + r_scan, cz + k),
			]
			if r_scan == 0:
				pts = [Vector2i(cx, cz)]
			for pt in pts:
				var dist := sp.distance_to(Vector2(pt.x + 0.5, pt.y + 0.5))
				if dist < best and _has_copper_ore_6(samp, pt.x, pt.y):
					best = dist
			if r_scan == 0:
				break
			k += step
		r_scan += step
	return -1.0 if best == INF else best


func _has_copper_ore_6(samp: Sampler, x: int, z: int) -> bool:
	var beds := Geology.column(x, z, samp.sd, samp.strata, samp.fold, samp.belt)
	if beds.z < 0.0:
		return false
	# Quick vertical pre-filter before calling sample_col.
	var sc := samp.sample_col(x, z)
	var h: int = sc["h"]
	var soil: int = sc["soil"]
	var y_top := h - soil
	var y_lo := maxi(0, h - 5)
	if y_top < y_lo:
		return false
	var s_top := y_top - beds.x
	var s_lo := y_lo - beds.x
	if beds.y <= 0.0 and (s_top < float(Geology.SHALE_FROM) - 1.5 or s_lo > float(Geology.SHALE_FROM) + 1.5):
		return false
	if beds.y > 0.0 and (s_top < 0.0 or s_lo >= float(Geology.LIMESTONE_FROM)):
		return false
	for y in range(y_top, y_lo - 1, -1):
		if samp.rock_at(x, y, z, h, beds, 0.0) == samp.id_copper_ore:
			return true
	return false


func _scan_rocks_outward(samp: Sampler, sp: Vector2, max_r: float) -> Dictionary:
	var best_ss_bare := INF
	var best_ss_6 := INF
	var best_iron_bare := INF
	var best_iron_bare_slate := INF
	var best_iron_under := INF
	var best_iron_6 := INF

	var cx := floori(sp.x)
	var cz := floori(sp.y)
	var step := 6
	var r_scan := 0
	while float(r_scan) <= max_r:
		if r_scan > 600:
			step = 10
		if r_scan > 1800:
			step = 16
		if r_scan > 4000:
			step = 32
		var all_found := best_ss_bare < INF and best_ss_6 < INF and best_iron_bare < INF and best_iron_bare_slate < INF and best_iron_under < INF and best_iron_6 < INF
		if all_found and float(r_scan) > maxf(maxf(best_ss_bare, best_ss_6), maxf(maxf(best_iron_bare, best_iron_bare_slate), maxf(best_iron_under, best_iron_6))) + 32.0:
			break
		var k := -r_scan
		while k <= r_scan:
			var pts: Array[Vector2i] = [
				Vector2i(cx + k, cz - r_scan),
				Vector2i(cx + k, cz + r_scan),
				Vector2i(cx - r_scan, cz + k),
				Vector2i(cx + r_scan, cz + k),
			]
			if r_scan == 0:
				pts = [Vector2i(cx, cz)]
			for pt in pts:
				var dist := sp.distance_to(Vector2(pt.x + 0.5, pt.y + 0.5))
				var need_ss_bare := dist < best_ss_bare
				var need_ss_6 := dist < best_ss_6
				var need_ir_bare := dist < best_iron_bare
				var need_ir_slate := dist < best_iron_bare_slate
				var need_ir_under := dist < best_iron_under
				var need_ir_6 := dist < best_iron_6
				if not (need_ss_bare or need_ss_6 or need_ir_bare or need_ir_slate or need_ir_under or need_ir_6):
					continue
				var beds := Geology.column(pt.x, pt.y, samp.sd, samp.strata, samp.fold, samp.belt)
				if beds.z < 0.0:
					continue
				var w_bits := int(beds.w)
				var has_iron := ((w_bits >> 1) & 3) > 0
				var in_slate := (w_bits & 1) == 1
				var sc := samp.sample_col(pt.x, pt.y)
				var h: int = sc["h"]
				var soil: int = sc["soil"]
				var y_top := h - soil
				var y_lo := maxi(0, h - 5)
				var s_top := y_top - beds.x
				var s_lo := y_lo - beds.x

				# Sandstone rock: s in [0, SHALE_FROM).
				if (need_ss_bare or need_ss_6) and s_lo < float(Geology.SHALE_FROM) and s_top >= 0.0:
					if need_ss_bare and soil == 0 and s_top < float(Geology.SHALE_FROM):
						if samp.rock_at(pt.x, h, pt.y, h, beds, 0.0) == samp.id_sandstone:
							best_ss_bare = dist
					if need_ss_6:
						for y in range(y_top, y_lo - 1, -1):
							if samp.rock_at(pt.x, y, pt.y, h, beds, 0.0) == samp.id_sandstone:
								best_ss_6 = dist
								break

				# Hematite / limonite ironstone bed: s in [IRON_FROM, IRON_FROM + thick).
				if has_iron and (need_ir_bare or need_ir_slate or need_ir_under or need_ir_6):
					var thick := (w_bits >> 1) & 3
					var ir0 := float(Geology.IRON_FROM)
					var ir1 := float(Geology.IRON_FROM + thick)
					if s_lo < ir1 and s_top >= ir0:
						if (need_ir_bare or need_ir_slate) and soil == 0 and s_top >= ir0 and s_top < ir1:
							var rk_b := samp.rock_at(pt.x, h, pt.y, h, beds, 0.0)
							if rk_b == samp.id_hematite or rk_b == samp.id_limonite:
								if dist < best_iron_bare:
									best_iron_bare = dist
								if in_slate and dist < best_iron_bare_slate:
									best_iron_bare_slate = dist
						if need_ir_under and s_top >= ir0 and s_top < ir1:
							var rk_u := samp.rock_at(pt.x, y_top, pt.y, h, beds, 0.0)
							if rk_u == samp.id_hematite or rk_u == samp.id_limonite:
								best_iron_under = dist
						if need_ir_6:
							for y in range(y_top, y_lo - 1, -1):
								var rk_6 := samp.rock_at(pt.x, y, pt.y, h, beds, 0.0)
								if rk_6 == samp.id_hematite or rk_6 == samp.id_limonite:
									best_iron_6 = dist
									break
			if r_scan == 0:
				break
			k += step
		r_scan += step

	return {
		"sandstone_bare": -1.0 if best_ss_bare == INF else best_ss_bare,
		"sandstone_6": -1.0 if best_ss_6 == INF else best_ss_6,
		"iron_bare": -1.0 if best_iron_bare == INF else best_iron_bare,
		"iron_bare_slate": -1.0 if best_iron_bare_slate == INF else best_iron_bare_slate,
		"iron_under": -1.0 if best_iron_under == INF else best_iron_under,
		"iron_6": -1.0 if best_iron_6 == INF else best_iron_6,
	}
