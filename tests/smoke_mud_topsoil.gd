extends RefCounted
## Smoke checks for subsoil under the topsoil and for mud (Block, 2026-12-27;
## questions 98801 to 98803): the data, the layers a column is filled with,
## mud on still-water beds and at a river's mouth in the sea, mud as soft
## ground, tilling bare subsoil giving a poorer plot, and the soil traits.
## Own file; run from smoke_test.gd with `t` = the smoke test, passes alone
## with --only=smoke_mud_topsoil.


const ESTUARY_REACH := 100.0   # a little past WorldGenerator.MUD_ESTUARY_M


static func run(t) -> void:
	print("-- subsoil and mud")
	_data(t)
	_layers(t)
	_soft(t)
	_farming(t)
	_pond_beds(t)
	_beds_and_estuary(t)


static func _data(t) -> void:
	for nm in ["subsoil", "loose_subsoil", "mud", "loose_mud", "mud_half", "mud_bed_half"]:
		t.check(BlockRegistry.id(nm) > 0 or BlockRegistry.state_of(nm) > 0, "%s is a block state" % nm)
	t.check(str(GameData.item("subsoil").get("places_cell", "")).to_lower() == "loose_subsoil" and str(GameData.item("mud").get("places_cell", "")).to_lower() == "loose_mud",
		"subsoil and mud are bulk items that set back as loose cells")
	t.check(VoxelDefs.harvest_class(BlockRegistry.id("subsoil")) == VoxelDefs.CLASS_SOIL, "subsoil is compact: loosened first")
	t.check(BlockRegistry.type_name(BlockRegistry.id("mud_bed_half")) == "mud_bed_half", "mud has a bed half block for shallow water")
	for r in ["cob_subsoil", "daub_subsoil", "daub_mud", "wet_mud_brick_subsoil", "wet_mud_brick_mud"]:
		t.check(not GameData.recipe(r).is_empty(), "recipe %s exists" % r)
	var g: Dictionary = Soil.cfg()["grounds"]
	t.check(float(g["subsoil"]["nutrients"]) < float(g["dirt"]["nutrients"]) and float(g["subsoil"]["hardness"]) > float(g["dirt"]["hardness"]),
		"subsoil is poorer and harder than topsoil")
	t.check(Farming.tillable(BlockRegistry.id("subsoil")) and not Farming.tillable(BlockRegistry.id("mud")), "subsoil can be tilled, mud cannot")


## A turf column with deep soil is filled turf, topsoil, subsoil over rock; a floodplain's silt stays topsoil.
static func _layers(t) -> void:
	var w: VoxelWorld = t.world
	var a: GameAuthority = t.authority
	var p: Vector3 = a.players[1]["pos"]
	var sub := BlockRegistry.id("subsoil")
	var cx := floori(p.x)
	var cz := floori(p.z)
	var layered := 0
	var wrong := 0
	var thin := 0
	var thin_wrong := 0
	for dz in range(-60, 61, 3):
		for dx in range(-60, 61, 3):
			var x := cx + dx
			var z := cz + dz
			var sg := w.soil_at(x, z)
			if sg.x != VoxelDefs.GRASS or w.water_surface(x, z) >= 0:
				continue
			var h := w.gen_height(x, z)
			if h < 2:
				continue
			if sg.y >= WorldGenerator.SUBSOIL_FROM and sg.y < WorldGenerator.FLOOD_SOIL:
				layered += 1
				if w.get_block_raw(x, h - sg.y + 1, z) != sub or w.get_block_raw(x, h - 1, z) != VoxelDefs.DIRT or w.get_block_raw(x, h - sg.y, z) == sub:
					wrong += 1
			elif sg.y == 2:
				thin += 1
				if w.get_block_raw(x, h - 1, z) != VoxelDefs.DIRT:
					thin_wrong += 1
	t.check(layered > 30 and wrong == 0, "deep soil is turf, topsoil, then subsoil as its lowest block (%d columns, %d wrong)" % [layered, wrong])
	t.check(thin_wrong == 0, "soil two blocks deep is turf on topsoil, no subsoil (%d columns, %d wrong)" % [thin, thin_wrong])
	# The generator's block answer (placement reads it) agrees with the filled chunk.
	var disagree := 0
	for dz in range(-30, 31, 5):
		for dx in range(-30, 31, 5):
			var x := cx + dx
			var z := cz + dz
			var h := w.gen_height(x, z)
			for y in range(maxi(1, h - 4), h + 1):
				if w.gen.gen_block(x, y, z) != w.get_block_raw(x, y, z):
					disagree += 1
	t.check(disagree == 0, "gen_block and the filled chunk give the same layers (%d differ)" % disagree)


static func _soft(t) -> void:
	var w: VoxelWorld = t.world
	var a: GameAuthority = t.authority
	var keep: Vector3 = a.players[1]["pos"]
	var bx := floori(keep.x) + 3
	var bz := floori(keep.z) + 3
	var by := w.surface_block_y(bx, bz)
	var was := w.get_block_raw(bx, by, bz)
	var feet := Vector3(bx + 0.5, by + 1.0, bz + 0.5)
	t.check(not SoftGround.is_soft_at(w, feet), "ordinary ground is firm")
	w.set_block(bx, by, bz, BlockRegistry.id("mud"))
	t.check(SoftGround.is_soft_at(w, feet), "mud underfoot is soft ground, slowing and tiring like the bog")
	var tgt: Dictionary = t._top_target(Vector3i(bx, by, bz))
	var shape_item := ""
	for id in ["wattle_panel", "wooden_post", "pen_hurdle"]:
		if GameData.item(id).size() > 0 and Shapes.is_shape_item(id):
			shape_item = id
			break
	t.check(shape_item != "" and SoftGround.placing_blocked(a, shape_item, tgt), "a building piece can't go on mud (%s)" % shape_item)
	w.set_block(bx, by, bz, was)


## Tilling bare subsoil starts a poorer plot than tilling the topsoil.
static func _farming(t) -> void:
	var w: VoxelWorld = t.world
	var a: GameAuthority = t.authority
	var p: Vector3 = a.players[1]["pos"]
	var bx := floori(p.x) + 2
	var bz := floori(p.z) + 2
	var by := w.surface_block_y(bx, bz)
	var top := Soil.traits(w, bx, bz)
	var bare := Soil.traits(w, bx, bz, "subsoil")
	t.check(not top.is_empty() and not bare.is_empty() and float(bare["nutrients"]) < float(top["nutrients"]),
		"bare subsoil has fewer nutrients than the topsoil above it (%.2f against %.2f)" % [float(bare.get("nutrients", -1)), float(top.get("nutrients", -1))])
	var rich := SoilNutrients.start(w, Vector3i(bx, by, bz), 0.0, 0.0)
	var poor := SoilNutrients.start(w, Vector3i(bx, by, bz), 0.0, 0.0, "subsoil")
	t.check(float(poor["base"]["n"]) < float(rich["base"]["n"]), "a plot tilled on subsoil starts poorer")


## Mud settles on the floors of ponds and lakes and lines their low shores.
static func _pond_beds(t) -> void:
	var w: VoxelWorld = t.world
	var mud := BlockRegistry.id("mud")
	var p: Vector3 = (t.authority as GameAuthority).players[1]["pos"]
	var bed := 0
	var shore := 0
	var water := 0
	for dz in range(-300, 301, 3):
		for dx in range(-300, 301, 3):
			var x := floori(p.x) + dx
			var z := floori(p.z) + dz
			if w.water_surface(x, z) >= 0:
				water += 1
			if w.soil_at(x, z).x != mud:
				continue
			if w.water_surface(x, z) >= 0:
				bed += 1
			else:
				shore += 1
	t.check(water > 200 and bed > 5 and shore > 5, "mud lies on pond and lake floors and low shores (%d bed, %d shore among %d water columns)" % [bed, shore, water])


## Mud lies on the floors of still water, and at a river's mouth in the sea.
static func _beds_and_estuary(t) -> void:
	var seed: int = t.world.world_seed
	var mud := BlockRegistry.id("mud")
	var s2 := Basins._near_sea(seed)
	var mouth := Vector2.ZERO
	var found := false
	var gen: WorldGenerator = (t.world as VoxelWorld).gen
	for d in Basins.SIDES4:
		var nb: Vector2i = s2 + d
		if Basins.is_sea(nb, seed) or nb == Vector2i.ZERO or Basins.spills_to(gen, nb) != s2:
			continue
		for ch in Basins.layout(gen, nb)["chans"]:
			if (ch as Dictionary).has("mouth"):
				var pts: PackedVector2Array = ch["pts"]
				mouth = pts[pts.size() - 1]
				found = true
	t.check(found, "a river runs into the sea near the start")
	if not found:
		return
	var w := VoxelWorld.new()
	t.root.add_child(w)
	w.set_span(WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS, WorldGenerator.SPAN_REGIONS + 2, WorldGenerator.SPAN_REGIONS + 2)
	w.generate(seed, true, [Vector3(mouth.x, 0, mouth.y)])
	w.ensure_regions_near([Vector3(mouth.x, 0, mouth.y)], 200.0)
	var near := 0
	var far := 0
	var bed := 0
	var shore := 0
	var mx := floori(mouth.x)
	var mz := floori(mouth.y)
	for dz in range(-150, 151, 2):
		for dx in range(-150, 151, 2):
			var x := mx + dx
			var z := mz + dz
			var sg := w.soil_at(x, z)
			if sg.x != mud:
				continue
			var dm := Vector2(dx, dz).length()
			if dm <= ESTUARY_REACH:
				near += 1
			else:
				far += 1
			if w.water_surface(x, z) >= 0:
				bed += 1
			else:
				shore += 1
	t.check(near > 20, "mud lies on the flats at a river's mouth in the sea (%d columns near, %d beyond, %d bed, %d shore)" % [near, far, bed, shore])
	w.queue_free()
