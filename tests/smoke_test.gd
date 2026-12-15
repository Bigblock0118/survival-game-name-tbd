extends SceneTree
## Headless smoke test + CPU measurements (Milestone 1: data, quality, inventory).
## Run:  godot --headless --path . -s res://tests/smoke_test.gd
## Exit code 0 = all checks passed.

const SEED := 20261215

var fails: Array[String] = []
var passes := 0
var report := {}
var fake_ms := [0]

var world: VoxelWorld
var entities: EntityManager
var renderer: ChunkRenderer
var authority: GameAuthority
var clock: GameClock
var banked := {}   # items the test moved out of the inventory to keep slots free


func check(cond: bool, msg: String) -> void:
	if cond:
		passes += 1
		print("  ok    ", msg)
	else:
		fails.append(msg)
		print("  FAIL  ", msg)


func _initialize() -> void:
	_run.call_deferred()


func tick(ms: int) -> void:
	fake_ms[0] += ms


func _run() -> void:
	print("== Milestone 1 smoke test (Godot %s) ==" % Engine.get_version_info()["string"])
	print("CPU: %s, %d threads" % [OS.get_processor_name(), OS.get_processor_count()])
	_test_generation()
	_test_meshing()
	report["mesh_thread_scaling"] = Benchmark.thread_scaling(world, 96)
	_test_data()
	_test_quality()
	_test_inventory()
	_test_durability_rules()
	_setup_authority()
	_report_tool_times()
	var site := _find_flat_site()
	check(site != Vector3i(-1, -1, -1), "found a flat grass test site")
	_test_raycast(site)
	_test_digging(site)
	_test_spade_and_place(site)
	_test_loose_placement(site)
	_test_slumping(_find_flat_site(110, 20))
	_test_stone()
	_test_trees()
	_test_items(site)
	_test_tool_wear()
	_test_mover(_find_flat_site(20, 150))
	_test_save_load(site)
	report["remesh_typical_chunk_ms"] = Benchmark.edit_test(world, Vector3(site) + Vector3(40, 0, 40), 200)
	_test_heavy_digging(site)
	_test_async_remesh(site)
	report["memory_static_mb"] = Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	print("")
	print("== Measurements ==")
	for k in report:
		print("  %s: %s" % [k, str(report[k])])
	print("")
	print("== %d passed, %d failed ==" % [passes, fails.size()])
	for f in fails:
		print("  FAILED: ", f)
	quit(1 if fails.size() > 0 else 0)


# ---------------------------------------------------------------------------

func _test_generation() -> void:
	print("-- world generation")
	var t0 := Time.get_ticks_usec()
	world = VoxelWorld.new()
	root.add_child(world)
	world.generate(SEED, true)
	report["gen_threaded_ms"] = (Time.get_ticks_usec() - t0) / 1000.0
	report["gen_stats"] = world.gen_stats
	var t1 := Time.get_ticks_usec()
	var w2 := VoxelWorld.new()
	w2.generate(SEED, false)
	report["gen_single_thread_ms"] = (Time.get_ticks_usec() - t1) / 1000.0
	var same := true
	for i in world.chunks.size():
		if world.chunks[i].blocks != w2.chunks[i].blocks:
			same = false
			break
	check(same, "threaded and single-thread generation are identical (deterministic)")
	check(world.generated_entities.size() == w2.generated_entities.size(), "same tree count both runs")
	w2.free()
	var counts := {}
	for m in VoxelDefs.MATERIAL_COUNT:
		counts[VoxelDefs.NAMES[m]] = 0
	for c in world.chunks:
		for m in VoxelDefs.MATERIAL_COUNT:
			counts[VoxelDefs.NAMES[m]] += c.blocks.count(m)
	report["block_counts"] = counts
	for name in ["Granite", "Limestone", "Chert", "Dirt", "Grass", "Sand", "Gravel", "Clay", "Water"]:
		check(counts[name] > 0, "world contains %s" % name)
	check(counts["Loose dirt"] + counts["Cut sod"] == 0, "no harvested materials in a fresh world")
	check(world.generated_entities.size() > 300, "forest has trees (%d)" % world.generated_entities.size())
	var species := {}
	for e in world.generated_entities:
		species[e["species"]] = true
	check(species.size() == 4, "all four tree species present")
	entities = EntityManager.new()
	root.add_child(entities)
	for e in world.generated_entities:
		entities.add(e)


func _test_meshing() -> void:
	print("-- meshing")
	renderer = ChunkRenderer.new(world)
	root.add_child(renderer)
	var st := renderer.build_all_now()
	report["mesh_all"] = st
	report["mesh_all_per_chunk_cpu_ms"] = st["cpu_ms_total"] / maxf(1.0, st["chunks_meshed"])
	check(st["tris"] > 10000, "terrain meshed (%d triangles in %d chunks)" % [st["tris"], st["chunks_meshed"]])
	var bad := 0
	var total := 0
	for cc in [Vector3i(6, 1, 8), Vector3i(10, 1, 10), Vector3i(4, 1, 4)]:
		var res := ChunkMesher.build(world.snapshot_for_mesh(cc))
		var a: Array = res["opaque"]
		if a.is_empty():
			continue
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for t in range(0, idx.size(), 3):
			var cr := (v[idx[t + 1]] - v[idx[t]]).cross(v[idx[t + 2]] - v[idx[t]])
			total += 1
			if cr.dot(n[idx[t]]) >= 0.0:
				bad += 1
	check(total > 0 and bad == 0, "all %d sampled triangles wound clockwise for their normal" % total)


func _approx(a: float, b: float, eps := 0.01) -> bool:
	return absf(a - b) <= eps


func _test_data() -> void:
	print("-- data files (materials.json, items.json)")
	check(GameData.errors().is_empty(), "data validates with no errors %s" % str(GameData.errors()))
	check(GameData.items().size() >= 17 and GameData.materials().size() >= 14, "%d items, %d materials loaded" % [GameData.items().size(), GameData.materials().size()])
	var bad := []
	for id in GameData.items():
		var st := Quality.make_stack(id)
		if ToolDefs.is_tool_item(id) and not (float(st["q"]) >= 1.0 and float(st["q"]) <= 100.0):
			bad.append(id)
	check(bad.is_empty(), "every tool gets a default quality in 1-100 %s" % str(bad))
	check(GameData.voxel_id("LOOSE_DIRT") == VoxelDefs.LOOSE_DIRT and ItemDefs.places_cell("dirt") == VoxelDefs.LOOSE_DIRT,
		"items map to voxel materials by name")


func _test_quality() -> void:
	print("-- quality rule")
	var c := Quality.combine([{"q": 90.0, "weight": 0.5}, {"q": 20.0, "weight": 0.5}])
	check(_approx(c["mean"], 55.0) and _approx(c["base"], 40.0) and c["capped"], "weakest part caps the item: mean 55, weakest 20 -> 40")
	check(_approx(Quality.modifier([0.5])["value"], 0.6) and _approx(Quality.modifier([1.5])["value"], 1.1)
		and _approx(Quality.modifier([0.9, 0.9])["value"], 0.81), "process modifiers multiply, clamped to 0.6-1.1")
	check(_approx(Quality.compute([{"q": 100.0, "weight": 1.0}], [1.1], "improvised")["final"], 40.0)
		and _approx(Quality.compute([{"q": 100.0, "weight": 1.0}], [1.1], "basic")["final"], 70.0)
		and _approx(Quality.compute([{"q": 95.0, "weight": 1.0}], [1.0], "refined")["final"], 95.0), "stage ceilings 40 / 70 / 100")
	check(_approx(Quality.compute([{"q": 0.0, "weight": 1.0}], [], "refined")["final"], 1.0), "quality never drops below 1")
	check(Quality.tier(24.9) == "Poor" and Quality.tier(25) == "Crude" and Quality.tier(45) == "Fair"
		and Quality.tier(65) == "Good" and Quality.tier(85) == "Fine", "tier boundaries 25/45/65/85")
	check(_approx(Quality.tool_speed(0), 0.8) and _approx(Quality.tool_speed(50), 1.0) and _approx(Quality.tool_speed(100), 1.2),
		"tool speed x0.8 at 0, x1.0 at 50, x1.2 at 100")
	check(_approx(ToolDefs.swing_time("wooden_spade", VoxelDefs.DIRT, false, 100.0) * 1.2, ToolDefs.swing_time("wooden_spade", VoxelDefs.DIRT, false, 50.0)),
		"a quality-100 spade swings 1.2x as fast as a quality-50 one")
	check(Quality.suitability("oak", "seasoned", "cutting_edge") == 0.0, "wood scores 0 as a stone cutting edge (wrong category)")
	check(Quality.suitability("oak", "green", "haft") < Quality.suitability("oak", "seasoned", "haft"), "green wood makes a worse haft than seasoned")
	var good := Quality.make_stack("hafted_stone_axe")
	var poor := Quality.make_stack("hafted_stone_axe", 1, [{}, {"material": "pine", "condition": "punky"}], [0.9, 0.5])
	var pr := Quality.compute([{"q": poor["state"]["parts"][0]["q"], "weight": 0.5}, {"q": poor["state"]["parts"][1]["q"], "weight": 0.3},
		{"q": poor["state"]["parts"][2]["q"], "weight": 0.2}], [0.9, 0.5], "refined")
	check(pr["capped"] and _approx(pr["mod"], 0.6) and float(poor["q"]) < float(good["q"]) - 20.0,
		"punky pine haft + bad work: %s %d vs default %s %d" % [Quality.tier(poor["q"]), roundi(poor["q"]), Quality.tier(good["q"]), roundi(good["q"])])
	var lines := Quality.describe(poor)
	check(lines.size() >= 5 and "\n".join(lines).to_lower().contains("punky"), "inspect text explains parts, cap and modifiers (%d lines)" % lines.size())
	report["default_tool_quality"] = {}
	for id in GameData.items():
		if ToolDefs.is_tool_item(id):
			var st := Quality.make_stack(id)
			report["default_tool_quality"][id] = "%s %d" % [Quality.tier(st["q"]), roundi(st["q"])]


func _test_inventory() -> void:
	print("-- hotbar + basket inventory")
	var inv := Inventory.create()
	check(Inventory.hotbar_size(inv) == 6 and inv["back"][0] == null and Inventory.held(inv) == null, "6 hotbar slots, an empty back slot, bare hands")
	check(Inventory.add(inv, Quality.make_stack("bark_basket")) == 1 and inv["back"][0] != null and Inventory.pack(inv).size() == 6,
		"a basket goes on the back and opens 6 basket slots")
	check(Inventory.stack_limit("dirt") == 64 and Inventory.stack_limit("sand") == 64 and Inventory.stack_limit("dirt_block") == 16
		and Inventory.stack_limit("sod_block") == 16 and Inventory.stack_limit("wooden_spade") == 1, "stacks: partial blocks 64, full blocks 16, tools 1")
	check(Inventory.add(inv, Quality.make_stack("dirt", 100)) == 100 and int(inv["back"][0]["contents"][0]["count"]) == 64
		and int(inv["back"][0]["contents"][1]["count"]) == 36, "100 loose dirt: 64 + 36 in the basket")
	check(Inventory.add(inv, Quality.make_stack("dirt_block", 20)) == 20 and int(Inventory.get_slot(inv, "pack:2")["count"]) == 16
		and int(Inventory.get_slot(inv, "pack:3")["count"]) == 4, "20 full blocks: 16 + 4")
	check(Inventory.add(inv, Quality.make_stack("wooden_spade")) == 1 and Inventory.held(inv)["item"] == "wooden_spade", "a tool goes to the hotbar and is held")
	check(Inventory.refuse(inv, "pack:5", Quality.make_stack("bark_basket")) != "", "a basket doesn't go in a basket")
	check(Inventory.refuse(inv, "back:0", Quality.make_stack("dirt")) != "", "only a basket can be worn")
	check(Inventory.move(inv, "hotbar:0", "pack:4") == "" and Inventory.get_slot(inv, "pack:4")["item"] == "wooden_spade",
		"the spade goes in the basket like anything else (no two-handed carrying)")
	check(Inventory.quick_move(inv, "pack:0") == "" and int(inv["hotbar"][0]["count"]) == 64, "shift-click sends a basket stack to the hotbar")
	check(Inventory.quick_move(inv, "hotbar:0") == "" and inv["hotbar"][0] == null and Inventory.count_item(inv, "dirt") == 100,
		"and back again (topping up the 36 first)")
	var p1 = Inventory.get_slot(inv, "pack:1")
	check(Inventory.move(inv, "pack:0", "pack:5", 10) == "" and int(Inventory.get_slot(inv, "pack:5")["count"]) == 10, "split 10 off a stack")
	check(Inventory.move(inv, "pack:5", "pack:0") == "" and Inventory.get_slot(inv, "pack:5") == null and Inventory.count_item(inv, "dirt") == 100,
		"merge them back")
	check(p1 != null and Inventory.move(inv, "back:0", "pack:2") != "", "the basket can't go inside itself")
	# Capacity comes from slots and stack sizes, not weight.
	var full := Inventory.create()
	Inventory.add(full, Quality.make_stack("bark_basket"))
	var added := Inventory.add(full, Quality.make_stack("dirt", 2000))
	check(added == 768, "hotbar + basket hold 12 stacks: 768 cells of dirt (%d added, %.0f kg, never refused for weight)" % [added, Inventory.weight(full)])
	var mixed := Inventory.create()
	Inventory.add(mixed, Quality.make_stack("bark_basket"))
	var all_in := true
	for k in ["dirt", "sand", "gravel", "clay", "granite_rubble", "chert", "limestone_rubble", "sod_block", "dirt_block"]:
		all_in = all_in and Inventory.add(mixed, Quality.make_stack(k, 10)) == 10
	check(all_in and Inventory.stacks(mixed).size() == 10, "nine different materials carried at once (one slot each)")
	# Stacking by tier with count-weighted average. No current item has both
	# quality and a stack > 1 without durability, so fake one for this check.
	var hd := GameData.item("hammerstone")
	var old_stack: int = hd["stack"]
	hd["stack"] = 4
	var inv2 := Inventory.create()
	var stones := []
	for q in [50.0, 60.0, 70.0]:
		var st := Quality.make_stack("hammerstone")
		st.erase("dur")
		st["q"] = q
		stones.append(st)
		Inventory.add(inv2, st)
	var s0 = inv2["hotbar"][0]
	check(s0 != null and int(s0["count"]) == 2 and _approx(s0["q"], 55.0), "same-tier items stack with the averaged quality (Fair 50 + Fair 60 = 2 x 55)")
	check(Inventory.count_item(inv2, "hammerstone") == 3 and Inventory.stacks(inv2).size() == 2, "a Good one starts a separate stack")
	var other := Quality.make_stack("hammerstone", 1, [{"material": "limestone"}]); other.erase("dur"); other["q"] = 55.0
	check(not Inventory.same_kind(s0, other), "different materials don't stack even in the same tier")
	hd["stack"] = old_stack
	check(not Inventory.same_kind(Quality.make_stack("digging_stick_basic"), Quality.make_stack("digging_stick_basic")), "tools with durability never stack")


func _test_durability_rules() -> void:
	print("-- durability rules")
	var st := Quality.make_stack("digging_stick_refined")
	var mx := Durability.max_of(st)
	check(int(st["dur"]) == mx and mx > 0, "a new tool starts at full durability (%d)" % mx)
	st["q"] = 50.0
	check(Durability.max_of(st) == 400, "quality 50 = the data's 400 uses")
	st["q"] = 100.0
	var hi := Durability.max_of(st)
	st["q"] = 0.0
	var lo := Durability.max_of(st)
	check(hi == 600 and lo == 200, "quality scales durability x0.5 to x1.5 (%d / %d)" % [lo, hi])
	st["q"] = 50.0
	st["dur"] = 10
	Durability.wear(st, 1.0)
	check(int(st["dur"]) == 9, "one use costs 1")
	Durability.wear(st, Durability.wear_cost("digging_stick_refined", VoxelDefs.LOOSE_DIRT))
	Durability.wear(st, Durability.wear_cost("digging_stick_refined", VoxelDefs.LOOSE_DIRT))
	check(int(st["dur"]) == 8, "loose material costs half (two scoops = 1)")
	check(_approx(Durability.wear_cost("hammerstone", VoxelDefs.LIMESTONE), 1.5), "stone costs x1.5")
	st["dur"] = 1
	check(Durability.wear(st, 1.0), "the last point breaks it")
	check(Quality.make_stack("dirt").has("dur") == false, "materials have no durability")
	check("\n".join(Quality.describe(Quality.make_stack("hafted_stone_axe"))).contains("Durability"), "inspect shows durability")


func _setup_authority() -> void:
	clock = GameClock.new()
	root.add_child(clock)
	authority = GameAuthority.new()
	root.add_child(authority)
	authority.setup(world, entities, clock)
	authority.now_ms = func() -> int: return fake_ms[0]
	authority.add_player(1, Vector3.ZERO)
	authority.debug_give_stack(1, Quality.make_stack("bark_basket"))
	check(Inventory.has_pack(authority.inventory(1)), "test player wears a bark basket")


## Seconds for one step on one cell of material m.
func _step_s(tool: String, m: int) -> float:
	var h := ToolDefs.hits_per_cell(tool, m)
	return h * (ToolDefs.swing_time(tool, m, false, 50.0) if h > 0 else 0.0)


## Seconds to dig a 1 m block cell by cell: loosen each cell with `tool`,
## then scoop it with the tool if it can, otherwise by hand.
func _cell_route_s(tool: String, top: int, bottom: int) -> float:
	var t := 0.0
	for m in [top, top, top, top, bottom, bottom, bottom, bottom]:
		t += _step_s(tool, m)
		var loose: int = VoxelDefs.BREAKS_TO[m]
		t += _step_s(tool if not ToolDefs.profile_for(tool, loose).is_empty() else ToolDefs.HAND, loose)
	return t


func _report_tool_times() -> void:
	var times := {}
	for tool in GameData.items():
		if ToolDefs.is_tool_item(tool) and ToolDefs.hits_per_cell(tool, VoxelDefs.DIRT) > 0:
			times[tool] = "dirt %.1f s, grass %.1f s per block (loosen + scoop)" % [
				_cell_route_s(tool, VoxelDefs.DIRT, VoxelDefs.DIRT), _cell_route_s(tool, VoxelDefs.GRASS, VoxelDefs.DIRT)]
	var cut_dirt := ToolDefs.cut_swings("wooden_spade", VoxelDefs.DIRT) * 0.8
	var cut_grass := ToolDefs.cut_swings("wooden_spade", VoxelDefs.GRASS) * 0.8
	times["wooden_spade whole-block cut"] = "dirt %.1f s, grass %.1f s" % [cut_dirt, cut_grass]
	var lime := 8.0 * (_step_s("hammerstone", VoxelDefs.LIMESTONE) + _step_s(ToolDefs.HAND, VoxelDefs.LIMESTONE_RUBBLE))
	times["hammerstone (limestone, break + scoop)"] = "%.1f s/block" % lime
	report["block_times"] = times
	check(ToolDefs.hits_per_cell("digging_stick_refined", VoxelDefs.LOOSE_DIRT) == 0, "a digging stick cannot collect loose dirt")
	check(ToolDefs.hits_per_cell(ToolDefs.HAND, VoxelDefs.LOOSE_DIRT) == 1, "hands scoop a loose dirt cell in 1 swing")
	# Playtest rule: cell by cell = equal to or mildly slower than a whole-block
	# cut with a tool of the same quality (wooden spade and refined stick).
	for tool in ["wooden_spade", "digging_stick_refined"]:
		var rd := _cell_route_s(tool, VoxelDefs.DIRT, VoxelDefs.DIRT) / cut_dirt
		var rg := _cell_route_s(tool, VoxelDefs.GRASS, VoxelDefs.DIRT) / cut_grass
		check(rd >= 1.0 and rd <= 1.2 and rg >= 1.0 and rg <= 1.2,
			"%s cell by cell is 1.0-1.2x the spade's whole-block cut (dirt x%.2f, grass x%.2f)" % [tool, rd, rg])


## Grass column whose +x neighbours (1..4) are grass at the same height and
## with no trees nearby.
func _find_flat_site(x0 := 100, z0 := 100) -> Vector3i:
	for z in range(z0, z0 + 100):
		for x in range(x0, x0 + 100):
			var y := world.surface_block_y(x, z)
			var ok := true
			for dx in range(-1, 6):
				for dz in range(-1, 3):
					if world.surface_block_y(x + dx, z + dz) != y or world.get_block(x + dx, y, z + dz) != VoxelDefs.GRASS:
						ok = false
			if not ok:
				continue
			var p := Vector3(x + 2.5, y + 1, z + 0.5)
			var clear := true
			for a in entities.colliders_near(p):
				if (a as AABB).grow(4.0).has_point(p):
					clear = false
			if clear:
				return Vector3i(x, y, z)
	return Vector3i(-1, -1, -1)


func _stand(p: Vector3) -> void:
	authority.update_player_position(1, p)


## Put a fresh quality-50 `tool` (or nothing, for "hands") in hotbar slot 1
## and select it. Whatever was there is discarded.
func _hold(tool: String) -> void:
	var inv := authority.inventory(1)
	inv["sel"] = 0
	if tool == ToolDefs.HAND:
		inv["hotbar"][0] = null
		return
	var st := Quality.make_stack(tool)
	st["q"] = 50.0
	Durability.init(st)
	inv["hotbar"][0] = st


## Empty every slot except the worn basket.
func _clear_inv() -> void:
	var inv := authority.inventory(1)
	for i in Inventory.hotbar_size(inv):
		inv["hotbar"][i] = null
	var pk := Inventory.pack(inv)
	for i in pk.size():
		pk[i] = null


func _swing(tool: String, target: Dictionary) -> Dictionary:
	_hold(tool)
	tick(5000)
	return authority.request_swing(1, target)


func _bank_stack(st: Dictionary) -> void:
	banked[st["item"]] = int(banked.get(st["item"], 0)) + int(st["count"])


## Move every bulk item out of the inventory (the test's stand-in for carrying
## loads away), so collecting is never blocked by full slots.
func _bank_all() -> void:
	var inv := authority.inventory(1)
	for addr in Inventory.addresses(inv):
		var st = Inventory.get_slot(inv, addr)
		if st != null and GameData.item(st["item"])["category"] == "bulk":
			_bank_stack(st)
			Inventory._put(inv, addr, null)


## Items held plus items banked.
func _have(item: String) -> int:
	return authority.count_item(1, item) + int(banked.get(item, 0))


## Slot address holding `item`, or "".
func _addr_of(item: String) -> String:
	var inv := authority.inventory(1)
	for addr in Inventory.addresses(inv):
		var st = Inventory.get_slot(inv, addr)
		if st != null and st["item"] == item:
			return addr
	return ""


## Place one `item` from the inventory (taken from the bank, or fresh).
func _place(item: String, target: Dictionary) -> Dictionary:
	if _addr_of(item) == "":
		if int(banked.get(item, 0)) > 0:
			banked[item] -= 1
		authority.give(1, item, 1)
	return authority.request_place(1, _addr_of(item), target)


func _top_target(b: Vector3i) -> Dictionary:
	return {"kind": "voxel", "micro": Vector3i(b.x * 2, b.y * 2 + 1, b.z * 2), "normal": Vector3i(0, 1, 0)}


## Topmost remaining solid cell of a block, struck from above.
func _solid_cell_target(b: Vector3i) -> Dictionary:
	var cells := world.get_cells(b.x, b.y, b.z)
	for ci in range(7, -1, -1):
		if VoxelDefs.SOLID[cells[ci]] == 1:
			return {"kind": "voxel", "micro": b * 2 + VoxelDefs.cell_coords(ci), "normal": Vector3i(0, 1, 0)}
	return {}


func _test_raycast(site: Vector3i) -> void:
	print("-- raycast")
	var r := VoxelRaycast.cast(world, Vector3(site.x + 0.6, site.y + 2.6, site.z + 0.4), Vector3.DOWN, 5.0)
	check(r.get("hit", false), "ray down hits ground")
	check(r.get("micro", Vector3i.ZERO).y == site.y * 2 + 1 and r.get("normal") == Vector3i(0, 1, 0),
		"hit is the top 0.5 m cell layer with an upward normal")
	check(absf(r.get("distance", 0.0) - 1.6) < 0.01, "hit distance is exact (%.3f m)" % r.get("distance", 0.0))


func _cell(mc: Vector3i) -> Dictionary:
	return {"kind": "voxel", "micro": mc, "normal": Vector3i(0, 1, 0)}


func _scoop(mc: Vector3i) -> Dictionary:
	tick(5000)
	return authority.request_scoop(1, _cell(mc))


func _test_digging(site: Vector3i) -> void:
	print("-- two-stage digging: loosen, then collect")
	_stand(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5))
	var b := site + Vector3i(1, 0, 0)
	var top := Vector3i(b.x * 2, b.y * 2 + 1, b.z * 2)
	var hits := 0
	while world.get_micro(top.x, top.y, top.z) == VoxelDefs.GRASS and hits < 20:
		_swing(ToolDefs.HAND, _cell(top))
		hits += 1
	check(hits == 5, "hands: a grass cell loosens after 5 swings (%d)" % hits)
	check(world.get_micro(top.x, top.y, top.z) == VoxelDefs.LOOSE_DIRT, "the cell turned into loose dirt in place")
	check(world.get_block(b.x, b.y, b.z) == VoxelDefs.SUBDIV, "block is now subdivided")
	check(_have("dirt") == 0, "loosening gives no item")
	var r := _swing("digging_stick_refined", _cell(top))
	check(not r.get("ok", true) and str(r.get("reason", "")).contains("scoop"), "a digging stick can't collect loose dirt (says to scoop)")
	r = _scoop(top)
	check(r.get("completed", false) and world.get_micro(top.x, top.y, top.z) == VoxelDefs.AIR, "hand scoop (E) collects it in 1 swing")
	check(_have("dirt") == 1, "1 loose dirt collected")
	var other := top + Vector3i(1, 0, 0)
	r = _swing(ToolDefs.HAND, _cell(other))
	check(r.get("removed", -1) == 0 and absf(r.get("progress", 0.0) - 0.25 / 1.2) < 0.01, "a partial hit stores damage on the cell")
	var rr := authority.request_swing(1, _cell(other))
	check(rr.get("reason", "") == "rate", "authority rejects swings faster than the tool allows")
	# Finish the block: refined stick loosens, hands scoop; slumping runs between actions.
	var loosen := 0
	var scoops := 0
	var guard := 0
	while world.get_block(b.x, b.y, b.z) != VoxelDefs.AIR and guard < 60:
		guard += 1
		var t := _solid_cell_target(b)
		var mc: Vector3i = t["micro"]
		if VoxelDefs.is_loose(world.get_micro(mc.x, mc.y, mc.z)):
			_scoop(mc)
			_bank_all()
			scoops += 1
		else:
			_swing("digging_stick_refined", t)
			loosen += 1
		authority.settle_all()
	check(world.get_block(b.x, b.y, b.z) == VoxelDefs.AIR, "stick + hands clear the block; it collapses back to plain air")
	check(_have("dirt") == 8, "one block = 8 loose dirt (%d)" % _have("dirt"))
	check(loosen == 1 + 2 * 2 + 4 and scoops == 7, "remaining cells: %d stick swings, %d scoops" % [loosen, scoops])


func _test_spade_and_place(site: Vector3i) -> void:
	print("-- spade cut, interruption, cut-block placement")
	_stand(Vector3(site.x + 2.5, site.y + 1, site.z + 1.5))
	var b := site + Vector3i(3, 0, 0)
	var other := site + Vector3i(3, 0, 1)
	var needed := ToolDefs.cut_swings("wooden_spade", VoxelDefs.GRASS)
	check(needed == 12, "grass needs 12 spade swings (roots), ~9.6 s")
	var r := {}
	for i in needed - 1:
		r = _swing("wooden_spade", _top_target(b))
	check(world.get_block(b.x, b.y, b.z) == VoxelDefs.GRASS and absf(r.get("progress", 0.0) - (needed - 1.0) / needed) < 0.01,
		"%d/%d spade swings: block intact" % [needed - 1, needed])
	_swing("wooden_spade", _top_target(other))
	r = _swing("wooden_spade", _top_target(b))
	check(r.get("completed", false) and world.get_block(b.x, b.y, b.z) == VoxelDefs.AIR, "progress kept after working another block; last swing completes the cut")
	var inv := authority.inventory(1)
	check(not r.has("item_entity") and authority.count_item(1, "sod_block") == 1,
		"the cut sod block goes straight into the inventory (no putting the spade down)")
	check(Inventory.held(inv) != null and Inventory.held(inv)["item"] == "wooden_spade", "still holding the spade")
	var below := {"kind": "voxel", "micro": Vector3i(b.x * 2, (b.y - 1) * 2 + 1, b.z * 2), "normal": Vector3i(0, 1, 0)}
	r = authority.request_place(1, _addr_of("sod_block"), below)
	check(r.get("ok", false), "sod block placed back into the hole")
	check(world.get_block(b.x, b.y, b.z) == VoxelDefs.CUT_SOD, "it places as CUT sod, not natural grass")
	_stand(Vector3(b.x + 0.5, b.y + 1, b.z + 0.5))
	var up := {"kind": "voxel", "micro": Vector3i(b.x * 2, b.y * 2 + 1, b.z * 2), "normal": Vector3i(0, 1, 0)}
	r = _place("dirt_block", up)
	check(not r.get("ok", true), "cannot place a block where the player stands")
	authority.take(1, "dirt_block", 1)


func _test_loose_placement(site: Vector3i) -> void:
	print("-- loose cell placement and falling")
	var b := site + Vector3i(3, 0, 0)   # cut sod block from the previous test
	_stand(Vector3(site.x + 1.5, site.y + 1, site.z + 1.5))
	var before := _have("dirt")
	var r := _place("dirt", _top_target(b))
	var c := Vector3i(b.x * 2, b.y * 2 + 2, b.z * 2)
	check(r.get("ok", false) and world.get_micro(c.x, c.y, c.z) == VoxelDefs.LOOSE_DIRT, "loose dirt places as a LOOSE dirt cell")
	check(_have("dirt") == before - 1, "one loose dirt used")
	# Loosen, then remove the supporting cell: the loose cell drops into its place.
	var support := Vector3i(b.x * 2, b.y * 2 + 1, b.z * 2)
	_swing("digging_stick_refined", _cell(support))
	check(world.get_micro(support.x, support.y, support.z) == VoxelDefs.LOOSE_DIRT, "cut sod loosens into loose dirt (1 refined-stick swing)")
	authority.settle_all()
	check(world.get_micro(c.x, c.y, c.z) == VoxelDefs.LOOSE_DIRT, "loose cell still resting on the loosened support")
	_scoop(support)
	check(world.get_micro(c.x, c.y, c.z) == VoxelDefs.LOOSE_DIRT, "nothing moves until the next slump wave")
	authority.tick(GameAuthority.SETTLE_WAVE_SECONDS)
	check(world.get_micro(c.x, c.y, c.z) == VoxelDefs.AIR and world.get_micro(c.x, c.y - 1, c.z) == VoxelDefs.LOOSE_DIRT,
		"one wave later the loose cell has fallen into the gap")
	authority.settle_all()
	# Placing in mid-air: it drops to the ground.
	r = _place("dirt", {"kind": "voxel", "micro": Vector3i(b.x * 2 + 2, b.y * 2 + 3, b.z * 2), "normal": Vector3i(0, 1, 0)})
	check(r.get("ok", false) and r.get("cell", Vector3i.ZERO) == Vector3i(b.x * 2 + 2, b.y * 2 + 2, b.z * 2)
		and world.get_micro(b.x * 2 + 2, b.y * 2 + 2, b.z * 2) == VoxelDefs.LOOSE_DIRT,
		"a cell placed 1 m above the ground drops to rest on it")
	# Re-collecting placed loose dirt gives loose dirt back (1 scoop).
	var lc := Vector3i(c.x, c.y - 1, c.z)
	var have := _have("dirt")
	var hits := 0
	while world.get_micro(lc.x, lc.y, lc.z) == VoxelDefs.LOOSE_DIRT and hits < 10:
		_swing(ToolDefs.HAND, _cell(lc))
		hits += 1
	check(hits == 1 and _have("dirt") == have + 1, "placed loose dirt scoops back up in 1 hand swing")
	check(not authority.request_place(1, _addr_of("dirt"), {}).get("ok", true), "placing needs a voxel target")


func _count(m: int, lo: Vector3i, hi: Vector3i) -> Dictionary:
	var n := 0
	var top := -1
	var per_y := {}
	for y in range(lo.y, hi.y + 1):
		for z in range(lo.z, hi.z + 1):
			for x in range(lo.x, hi.x + 1):
				if world.get_micro(x, y, z) == m:
					n += 1
					top = maxi(top, y)
					per_y[y] = int(per_y.get(y, 0)) + 1
	return {"n": n, "top": top, "per_y": per_y}


func _clear(lo: Vector3i, hi: Vector3i) -> void:
	for y in range(lo.y, hi.y + 1):
		for z in range(lo.z, hi.z + 1):
			for x in range(lo.x, hi.x + 1):
				world.set_micro(x, y, z, VoxelDefs.AIR)


func _test_slumping(s: Vector3i) -> void:
	print("-- slumping (angle of repose)")
	check(s != Vector3i(-1, -1, -1), "found a second flat site")
	var g := s.y * 2 + 2                     # first empty cell layer above the grass
	var px := (s.x + 2) * 2
	var pz := s.z * 2 + 1
	var lo := Vector3i(px - 3, g, pz - 3)
	var hi := Vector3i(px + 3, g + 3, pz + 3)
	_stand(Vector3(s.x + 0.5, s.y + 1, s.z + 0.5))
	# 3-cell (1.5 m) pillar of loose dirt spreads out to a single layer.
	for k in 3:
		world.set_micro(px, g + k, pz, VoxelDefs.LOOSE_DIRT)
		authority.disturb(Vector3i(px, g + k, pz))
	authority.settle_all()
	var c := _count(VoxelDefs.LOOSE_DIRT, lo, hi)
	check(c["n"] == 3 and c["top"] == g, "loose dirt pillar slumps flat, nothing lost (%d cells, top layer %d)" % [c["n"], c["top"] - g])
	_clear(lo, hi)
	# Loose clay is cohesive: a 1 m (2-cell) column stands, the 3rd cell slides.
	for k in 3:
		world.set_micro(px, g + k, pz, VoxelDefs.LOOSE_CLAY)
		authority.disturb(Vector3i(px, g + k, pz))
	authority.settle_all()
	c = _count(VoxelDefs.LOOSE_CLAY, lo, hi)
	check(c["n"] == 3 and c["top"] == g + 1 and int(c["per_y"].get(g + 1, 0)) == 1, "loose clay holds a 1 m step; only the top cell slides")
	_clear(lo, hi)
	# Natural sand holds its shape until disturbed, then slumps.
	var sb := Vector3i(s.x + 2, s.y + 1, s.z)
	world.set_block(sb.x, sb.y, sb.z, VoxelDefs.SAND)
	authority.disturb(Vector3i(sb.x * 2, g + 2, sb.z * 2))   # unrelated nearby change
	authority.settle_all()
	check(world.get_block(sb.x, sb.y, sb.z) == VoxelDefs.SAND, "an undisturbed natural sand block keeps its shape")
	var r := _scoop(Vector3i(sb.x * 2, g, sb.z * 2))
	check(r.get("completed", false) and _have("sand") >= 1, "natural sand is scooped directly (no loosening)")
	var waves := authority.settle_all()
	c = _count(VoxelDefs.SAND, lo - Vector3i(1, 0, 1), hi + Vector3i(1, 0, 1))
	check(c["n"] == 7 and int(c["per_y"].get(g + 1, 0)) < 4,
		"the disturbed sand block slumps: %d of 4 top cells left, %d waves" % [int(c["per_y"].get(g + 1, 0)), waves])
	check(waves >= 2, "the collapse cascades over several waves (%d)" % waves)
	_clear(lo - Vector3i(1, 0, 1), hi + Vector3i(1, 0, 1))


func _test_stone() -> void:
	print("-- stone")
	var x := int(WorldGenerator.OUTCROP_CENTER.x)
	var z := int(WorldGenerator.OUTCROP_CENTER.y)
	var y := world.surface_block_y(x, z)
	var m := world.get_block(x, y, z)
	check(m == VoxelDefs.LIMESTONE or m == VoxelDefs.CHERT, "outcrop centre is bare limestone/chert (%s)" % VoxelDefs.material_name(m))
	_stand(Vector3(x + 1.5, y + 1, z + 0.5))
	var r := _swing(ToolDefs.HAND, _top_target(Vector3i(x, y, z)))
	check(not r.get("ok", true), "hands cannot break stone")
	r = _swing("digging_stick_refined", _top_target(Vector3i(x, y, z)))
	check(not r.get("ok", true), "digging stick cannot break stone")
	var hits := 0
	var tc := Vector3i(x * 2, y * 2 + 1, z * 2)
	while world.get_micro(tc.x, tc.y, tc.z) == m and hits < 20:
		r = _swing("hammerstone", _cell(tc))
		hits += 1
	check(hits == ToolDefs.hits_per_cell("hammerstone", m), "hammerstone breaks a %s cell in %d hits" % [VoxelDefs.material_name(m), hits])
	var rubble: int = VoxelDefs.BREAKS_TO[m]
	check(world.get_micro(tc.x, tc.y, tc.z) == rubble, "the cell turns into %s in place" % VoxelDefs.material_name(rubble).to_lower())
	var item := "chert" if m == VoxelDefs.CHERT else "limestone_rubble"
	_bank_all()
	check(authority.count_item(1, item) == 0, "breaking gives no item yet")
	r = _swing("hammerstone", _cell(tc))
	check(not r.get("ok", true), "a hammerstone can't collect rubble")
	r = _scoop(tc)
	check(r.get("completed", false) and authority.count_item(1, item) == 1, "rubble picked up by hand gives %s" % item)
	r = authority.request_place(1, _addr_of(item), _top_target(Vector3i(x, y, z) + Vector3i(1, 0, 0)))
	var placed: int = world.get_micro(r.get("cell", Vector3i.ZERO).x, r.get("cell", Vector3i.ZERO).y, r.get("cell", Vector3i.ZERO).z)
	check(r.get("ok", false) and (placed == VoxelDefs.LIMESTONE_RUBBLE or placed == VoxelDefs.CHERT_RUBBLE),
		"stone places back as rubble, not solid rock (%s)" % VoxelDefs.material_name(placed))
	_stand(Vector3(x + 1.5, 1.0, z + 0.5))
	r = _swing("hammerstone", {"kind": "voxel", "micro": Vector3i(x * 2, 1, z * 2), "normal": Vector3i(0, 1, 0)})
	check(not r.get("ok", true), "bedrock is unbreakable")


func _chop_until_felled(tree: Dictionary, sides: Array) -> Dictionary:
	var id: int = tree["id"]
	var tp: Vector3 = tree["pos"]
	var r := {}
	var i := 0
	while entities.entities.has(id) and i < 200:
		var s: int = sides[mini(i, sides.size() - 1)] if sides.size() > 0 else 0
		var off := Vector3(cos(TreeLogic.side_angle(s)), 0, sin(TreeLogic.side_angle(s))) * 1.2
		_stand(tp + off)
		r = _swing("stone_hand_axe", {"kind": "entity", "id": id})
		i += 1
	return r


func _test_trees() -> void:
	print("-- tree felling technique")
	var trees := entities.of_type("tree")
	var t0: Dictionary = trees[0]
	_stand((t0["pos"] as Vector3) + Vector3(1.2, 0, 0))
	check(not _swing(ToolDefs.HAND, {"kind": "entity", "id": t0["id"]}).get("ok", true), "need an axe to fell a tree")
	# Clean: notch on the east side, back cut from the west -> falls east.
	var need: int = TreeLogic.notch_needed(t0)
	var sides := []
	for i in need:
		sides.append(0)
	for i in 100:
		sides.append(4)
	var r := _chop_until_felled(t0, sides)
	check(r.get("completed", false) and r.get("quality", "") == "clean", "notch E + back cut W = clean fell (%s)" % r.get("quality", ""))
	check((r.get("dir", Vector3.ZERO) as Vector3).dot(Vector3(1, 0, 0)) > cos(deg_to_rad(9.0)), "clean fell lands within 9 deg of the notch")
	check(not r.get("toward_player", true), "clean fell goes away from the feller")
	var lg := entities.get_entity(r.get("log", -1))
	check(not lg.is_empty() and lg["species"] == t0["species"] and lg["condition"] == "green", "log keeps species and is green")
	check(not entities.get_entity(r.get("stump", -1)).is_empty(), "stump left behind")
	r = authority.request_interact(1, {"kind": "entity", "id": lg["id"]})
	check(r.get("action", "") == "inspect", "log can be inspected")
	# One-sided: every chop from the south -> falls roughly south, toward you.
	var t1: Dictionary = trees[1]
	r = _chop_until_felled(t1, [2])
	check(r.get("quality", "") == "one-sided", "chopping from one side only is 'one-sided'")
	check((r.get("dir", Vector3.ZERO) as Vector3).dot(Vector3(0, 0, 1)) > cos(deg_to_rad(56.0)), "one-sided fell goes toward the cut side")
	check(r.get("toward_player", false) or (r.get("dir", Vector3.ZERO) as Vector3).dot(Vector3(0, 0, 1)) < 0.6, "warned when it comes down toward you")
	# Uncontrolled: chop all the way round, never reaching a notch.
	var t2: Dictionary = trees[2]
	var ring := []
	for i in 200:
		ring.append(i % 8)
	r = _chop_until_felled(t2, ring)
	check(r.get("quality", "") == "uncontrolled", "chopping all round with no notch is 'uncontrolled'")
	# Same state -> same result (deterministic for a future co-op host).
	var probe := TreeLogic.make_tree("oak", Vector3(5, 20, 5), 10.0, 0.2, 1.0, 5.0)
	probe["id"] = 999
	for i in 9:
		TreeLogic.chop(probe, Vector3(6.2, 20, 5))
	var a := TreeLogic.fall_direction(probe.duplicate(true))
	var b := TreeLogic.fall_direction(probe.duplicate(true))
	check(a[0] == b[0] and a[1] == b[1], "fall direction is deterministic for the same cuts")
	report["tree_chops_t0"] = t0["required"]


func _test_items(site: Vector3i) -> void:
	print("-- items")
	_stand(Vector3(site.x + 0.5, site.y + 1, site.z + 1.5))
	_bank_all()
	_hold(ToolDefs.HAND)
	check(authority.give(1, "dirt", 4) == 4, "4 loads of dirt fit in the basket")
	var before := authority.count_item(1, "dirt")
	var r := authority.request_drop(1, _addr_of("dirt"), 4, Vector3(site.x + 1.5, site.y + 1, site.z + 1.5))
	check(r.get("ok", false) and r.get("count", 0) == 4, "dropped the 4 dirt as one item")
	var id: int = r.get("id", -1)
	check(authority.count_item(1, "dirt") == before - 4, "inventory reduced")
	var e := entities.get_entity(id)
	check(absf((e["pos"] as Vector3).y - (site.y + 1)) < 0.01, "item rests on the ground")
	var under := Vector3i(site.x + 1, site.y, site.z + 1)
	for i in ToolDefs.cut_swings("wooden_spade", VoxelDefs.GRASS):
		_swing("wooden_spade", _top_target(under))
	check((entities.get_entity(id)["pos"] as Vector3).y < site.y + 0.99, "item falls when the ground under it is removed")
	r = authority.request_interact(1, {"kind": "entity", "id": id})
	check(r.get("action", "") == "pickup" and authority.count_item(1, "dirt") == before, "picked the item back up")
	# A dropped basket keeps its contents.
	_bank_all()
	var inv := authority.inventory(1)
	authority.give(1, "dirt", 3)
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 2.5)
	r = authority.request_drop(1, "back:0", -1, at)
	var bid: int = r.get("id", -1)
	check(r.get("ok", false) and not Inventory.has_pack(inv) and authority.count_item(1, "dirt") == 0, "dropping the basket drops what's in it")
	r = authority.request_interact(1, {"kind": "entity", "id": bid})
	check(r.get("action", "") == "pickup" and Inventory.has_pack(inv) and authority.count_item(1, "dirt") == 3, "picking it up puts it back on and brings the 3 dirt")
	# Slots, not weight, limit what you carry; partial pickup into a stack.
	_bank_all()
	_clear_inv()
	authority.give(1, "dirt", 4)
	r = authority.request_drop(1, _addr_of("dirt"), 4, at)
	var did: int = r.get("id", -1)
	_hold("wooden_spade")
	check(authority.give(1, "sand", 704) == 704, "11 stacks of 64 sand fill the basket and hotbar (%.0f kg: weight never refuses)" % authority.carry_kg(1))
	r = authority.request_interact(1, {"kind": "entity", "id": did})
	check(not r.get("ok", true) and str(r.get("reason", "")).contains("No room"), "with every slot full, nothing more fits")
	check(not authority.can_sprint(1) and _approx(authority.speed_factor(1), 0.5), "that much is heavy: no sprint, slowest speed (x%.2f)" % authority.speed_factor(1))
	# Full inventory: a spade-cut block is left in its hole.
	var cutb := site + Vector3i(2, 0, 1)
	var rc := {}
	for i in ToolDefs.cut_swings("wooden_spade", world.get_block(cutb.x, cutb.y, cutb.z)):
		rc = _swing("wooden_spade", _top_target(cutb))
	var ce: int = rc.get("item_entity", -1)
	check(rc.get("completed", false) and entities.get_entity(ce).get("item", "") in ["sod_block", "dirt_block"],
		"with no room, a cut block is left lying in its hole")
	entities.remove(ce)
	authority.take(1, "sand", 64)     # frees one basket slot
	authority.give(1, "dirt", 62)     # which now holds 62 of 64 dirt
	r = authority.request_interact(1, {"kind": "entity", "id": did})
	check(r.get("ok", false) and authority.count_item(1, "dirt") == 64 and int(entities.get_entity(did).get("count", 0)) == 2,
		"partial pickup: 2 of 4 top up the stack, 2 left on the ground")
	entities.remove(did)
	_clear_inv()
	authority.give(1, "dirt", 64)
	check(authority.speed_factor(1) == 1.0 and authority.can_sprint(1), "a full stack of 64 dirt (%.1f kg) is still light" % authority.carry_kg(1))
	_clear_inv()
	_place("dirt_block", {"kind": "voxel", "micro": Vector3i(under.x * 2, (under.y - 1) * 2 + 1, under.z * 2), "normal": Vector3i(0, 1, 0)})
	check(world.get_block(under.x, under.y, under.z) == VoxelDefs.CUT_DIRT, "refilled the hole with a cut dirt block")


func _test_tool_wear() -> void:
	print("-- tool wear in play")
	var s := _find_flat_site(60, 60)
	_stand(Vector3(s.x + 0.5, s.y + 1, s.z + 0.5))
	var inv := authority.inventory(1)
	_clear_inv()
	var stick := Quality.make_stack("digging_stick_refined")
	stick["dur"] = 2
	inv["hotbar"][0] = stick
	inv["sel"] = 0
	var b := s + Vector3i(1, 0, 0)
	var top := Vector3i(b.x * 2, b.y * 2 + 1, b.z * 2)
	tick(5000)
	var r := authority.request_swing(1, _cell(top))
	check(r.get("ok", false) and int(stick["dur"]) == 1, "a working swing costs the held tool 1 durability")
	tick(5000)
	r = authority.request_swing(1, _cell(top))
	check(r.get("broke", "") == "digging_stick_refined" and inv["hotbar"][0] == null, "at 0 the tool breaks and its slot empties")
	tick(5000)
	r = authority.request_swing(1, _cell(top + Vector3i(1, 0, 0)))
	check(r.get("ok", false) and not r.has("broke"), "bare hands carry on (no durability)")
	var spade := Quality.make_stack("wooden_spade")
	var full: int = spade["dur"]
	inv["hotbar"][1] = spade
	authority.request_select(1, 1)
	var loose := _solid_cell_target(b)
	var lm: Vector3i = loose["micro"]
	world.set_micro(lm.x, lm.y, lm.z, VoxelDefs.LOOSE_DIRT)
	tick(5000)
	authority.request_swing(1, _cell(lm))
	world.set_micro(lm.x, lm.y, lm.z, VoxelDefs.LOOSE_DIRT)
	tick(5000)
	authority.request_swing(1, _cell(lm))
	check(int(spade["dur"]) == full - 1, "two spade scoops of loose dirt cost 1 together")
	var saved := var_to_str(inv)
	check(saved.contains("\"dur\""), "durability is part of the saved inventory")
	_clear_inv()


func _test_mover(site: Vector3i) -> void:
	print("-- movement")
	var mover := VoxelMover.new(world, entities)
	var ground := float(site.y + 1)
	var pos := Vector3(site.x + 0.5, ground + 3.0, site.z + 0.5)
	var vel := Vector3.ZERO
	var on_floor := false
	for i in 120:
		vel.y -= Player.GRAVITY / 60.0
		var r := mover.move(pos, vel / 60.0, on_floor)
		pos = r["pos"]
		on_floor = r["on_floor"]
		if on_floor:
			vel.y = 0.0
	check(on_floor and absf(pos.y - ground) < 0.01, "falls and lands on the surface (y=%.3f, expected %.1f)" % [pos.y, ground])
	var wall := Vector3i(site.x + 3, site.y + 1, site.z)
	world.set_block(wall.x, wall.y, wall.z, VoxelDefs.DIRT)
	var p := Vector3(site.x + 1.5, ground, site.z + 0.5)
	for i in 90:
		p = mover.move(p, Vector3(4.0 / 60.0, -0.1, 0), true)["pos"]
	check(p.x < wall.x - 0.29 and p.x > wall.x - 0.31, "1 m block blocks walking (x=%.3f)" % p.x)
	# Jump onto it: walk into the block and jump when blocked.
	var apex: float = Player.JUMP * Player.JUMP / (2.0 * Player.GRAVITY)
	check(apex > 1.1, "jump apex %.2f m clears a 1 m block" % apex)
	p = Vector3(site.x + 1.5, ground, site.z + 0.5)
	vel = Vector3.ZERO
	on_floor = true
	var jumped := false
	var frames := 0
	while p.x < wall.x + 0.5 and frames < 300:
		frames += 1
		vel.y -= Player.GRAVITY / 60.0
		var r := mover.move(p, Vector3(4.0 / 60.0, vel.y / 60.0, 0), on_floor)
		p = r["pos"]
		on_floor = r["on_floor"]
		if on_floor:
			vel.y = 0.0
			if r["blocked_h"]:
				vel.y = Player.JUMP
				jumped = true
	for i in 30:
		p = mover.move(p, Vector3(0, -0.1, 0), true)["pos"]
	check(jumped and p.x > wall.x + 0.3 and absf(p.y - (ground + 1.0)) < 0.01,
		"player jumps up onto the 1 m block and stands on it (x=%.2f, y=%.2f)" % [p.x, p.y])
	world.set_block(wall.x, wall.y, wall.z, VoxelDefs.AIR)
	# 0.5 m ledge (one cell layer) is stepped over without jumping.
	for cz in 2:
		for cx in 2:
			world.set_micro(wall.x * 2 + cx, wall.y * 2, wall.z * 2 + cz, VoxelDefs.DIRT)
	p = Vector3(site.x + 1.5, ground, site.z + 0.5)
	for i in 45:
		p = mover.move(p, Vector3(4.0 / 60.0, -0.1, 0), true)["pos"]
	for i in 15:
		p = mover.move(p, Vector3(0, -0.1, 0), true)["pos"]
	check(p.x > wall.x + 1.0 and absf(p.y - ground) < 0.01, "0.5 m ledge is stepped over (x=%.2f, y=%.2f)" % [p.x, p.y])
	world.set_block(wall.x, wall.y, wall.z, VoxelDefs.AIR)
	var tree: Dictionary = entities.of_type("tree")[0]
	var tp: Vector3 = tree["pos"]
	var q := tp + Vector3(-2.0, 0.05, 0)
	q.y = world.ground_height_at(q.x, q.z, tp.y + 2.0)
	for i in 60:
		q = mover.move(q, Vector3(4.0 / 60.0, -0.1, 0), true)["pos"]
	check(q.x < tp.x - float(tree["radius"]) - 0.25, "tree trunk blocks movement")


func _test_save_load(site: Vector3i) -> void:
	print("-- save / load")
	var path := "user://test_save.sav"
	_stand(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5))
	_swing(ToolDefs.HAND, _top_target(site + Vector3i(0, 0, 1)))   # leaves damage on a cell
	var dmg_key := GameAuthority.work_key("cell", _top_target(site + Vector3i(0, 0, 1))["micro"])
	check(authority.work.has(dmg_key), "partial cell damage is recorded")
	authority.settle_all()   # saving settles pending slumps first
	var sum_before := world.checksum()
	var ents_before := var_to_str(entities.to_save())
	var inv_before := var_to_str(authority.inventory(1))
	var work_before := var_to_str(authority.work)
	var hours_before := clock.hours
	var modified_before := 0
	for c in world.chunks:
		if c.modified:
			modified_before += 1
	var r := SaveSystem.save_game(path, world, entities, authority, clock, {"pos": Vector3.ZERO})
	check(r["ok"], "saved")
	report["save"] = r
	for i in 3:
		_swing(ToolDefs.HAND, _top_target(site + Vector3i(0, 0, 2)))
	world.set_block(10, 40, 10, VoxelDefs.GRANITE)
	entities.remove(entities.of_type("tree")[5]["id"])
	clock.hours += 5.0
	check(world.checksum() != sum_before, "world changed after save")
	var l := SaveSystem.load_game(path, world, entities, authority, clock)
	check(l["ok"], "loaded")
	report["load_ms"] = l.get("ms", -1)
	check(world.checksum() == sum_before, "edited chunks restored exactly")
	check(world.get_block(10, 40, 10) == VoxelDefs.AIR, "chunk edited after the save was reverted to generator output")
	check(var_to_str(entities.to_save()) == ents_before, "entities restored exactly (incl. tree cut state)")
	check(var_to_str(authority.inventory(1)) == inv_before, "inventory restored")
	check(var_to_str(authority.work) == work_before, "cell damage and cut progress restored")
	check(is_equal_approx(clock.hours, hours_before), "clock restored")
	var modified_after := 0
	for c in world.chunks:
		if c.modified:
			modified_after += 1
	check(modified_after == modified_before, "same set of edited chunks (%d)" % modified_after)
	var fresh := VoxelWorld.new()
	fresh.generate(SEED, true)
	var mismatch := 0
	for i in world.chunks.size():
		if not world.chunks[i].modified and world.chunks[i].blocks != fresh.chunks[i].blocks:
			mismatch += 1
	check(mismatch == 0, "every unedited chunk matches a fresh generation")
	fresh.free()


func _test_heavy_digging(site: Vector3i) -> void:
	print("-- heavy digging stress")
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var t0 := Time.get_ticks_usec()
	var edits := 0
	for i in 5000:
		var bx := site.x + rng.randi_range(-24, 24)
		var bz := site.z + rng.randi_range(-24, 24)
		var by := world.surface_block_y(bx, bz) - rng.randi_range(0, 1)
		if world.set_micro(bx * 2 + rng.randi_range(0, 1), by * 2 + rng.randi_range(0, 1), bz * 2 + rng.randi_range(0, 1), VoxelDefs.AIR):
			edits += 1
	report["stress_edits"] = edits
	report["stress_edit_apply_ms"] = (Time.get_ticks_usec() - t0) / 1000.0
	var subdiv := 0
	for c in world.chunks:
		subdiv += c.micro.size()
	report["stress_subdivided_blocks"] = subdiv
	report["stress_remesh"] = renderer.build_all_now()
	report["stress_save"] = SaveSystem.save_game("user://stress.sav", world, entities, authority, clock, {})
	report["stress_load_ms"] = SaveSystem.load_game("user://stress.sav", world, entities, authority, clock).get("ms", -1)
	var e := Benchmark.edit_test(world, Vector3(site), 200)
	report["remesh_worst_case_chunk_ms"] = e
	check(e["samples"] == 200 and e["avg"] < 50.0, "worst-case (heavily dug) chunk remesh avg %.2f ms (one thread)" % e["avg"])


func _test_async_remesh(site: Vector3i) -> void:
	print("-- async remesh path")
	_stand(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5))
	renderer.build_all_now()
	var lat: Array[float] = []
	for i in 10:
		var b := site + Vector3i(i % 5, 0, 1 + i / 5)
		_swing("digging_stick_refined", _solid_cell_target(b))
		_swing("digging_stick_refined", _solid_cell_target(b))
		var t0 := Time.get_ticks_usec()
		var guard := 0
		renderer._collect_dirty()
		if renderer.pending_count() == 0:
			continue   # swing changed nothing (out of reach / already loose)
		while renderer.pending_count() > 0 and guard < 2000:
			renderer._dispatch()
			renderer._upload(1000)
			OS.delay_usec(200)
			guard += 1
		lat.append((Time.get_ticks_usec() - t0) / 1000.0)
	report["edit_to_mesh_samples"] = lat.size()
	var avg := 0.0
	for v in lat:
		avg += v
	avg /= lat.size()
	report["edit_to_mesh_ms_avg"] = avg
	check(renderer.pending_count() == 0, "worker remesh queue drains (avg %.1f ms per edit incl. neighbours)" % avg)
