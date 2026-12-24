extends RefCounted
## Smoke checks for the loading pass (asked for by Kyle, 2026-12-24: "big
## performance patch", "work on the world loading faster"): the short cuts
## it added give the same world and the same models as the long way round.
## Run from smoke_test.gd with `t` = the smoke test.


static func run(t) -> void:
	print("-- loading speed (the loading pass)")
	_plant_rolls(t)
	_item_meshes(t)
	_save_place(t)
	_start_reach(t)


## A parent cell's species are turned down by their roll alone before the
## habitat and the colony field are read: never one the full check passes.
static func _plant_rolls(t) -> void:
	var w: VoxelWorld = t.world
	var gen: WorldGenerator = w.gen
	var table := GenPlacement._plant_table(gen)
	var sorted_names: Array = []
	var stumps := 0
	for sp in GameData.plants_cfg("species"):
		if str(GameData.plant(sp)["where"]) == "stump":
			stumps += 1
		else:
			sorted_names.append(str(sp))
	sorted_names.sort()
	var names: Array = []
	for row in table:
		names.append(row[0])
	t.check(names == sorted_names and stumps > 0, "placement goes through every generated plant species in name order, stump shoots left out (%d species)" % names.size())
	gen._outcrop_noise = gen._place_noises["outcrop"]
	var cell := 7
	var wrong := 0
	var kept := 0
	var looked := 0
	for gz in range(10, 34):
		for gx in range(10, 34):
			gen._hab_oc = gen._outcrops_at(gx * cell, gz * cell)
			var found := {}
			for f in GenPlacement._cell_clumps(gen, table, gx, gz, cell, []):
				found[int(f[0])] = f[1]
			for si in table.size():
				var row: Array = table[si]
				var where: String = row[2]
				if where == "marsh" or where.begins_with("sea_"):
					continue
				var salt: int = row[4]
				var x := gx * cell + int(WorldGenerator.hash3(gx, 60 + salt, gz, gen.seed) * cell)
				var z := gz * cell + int(WorldGenerator.hash3(gx, 61 + salt, gz, gen.seed) * cell)
				var full: Array = [] if not gen._inside(x, z, 0) else GenPlacement._clump_stands(gen, row[0], row[1], where, row[3], x, z, gx, gz, salt, [])
				looked += 1
				kept += 1 if not full.is_empty() else 0
				if str(full) != str(found.get(si, [])):
					wrong += 1
	t.check(wrong == 0 and kept > 0, "a parent cell's clumps worked out for every species at once are the ones each species gets on its own (%d of %d with a clump)" % [kept, looked])
	# Sea plants are turned down the same way, point by point (_place_sea):
	# the patch weight never passes the most the table says it can be.
	var over := 0
	var sea_rows := 0
	for row in table:
		if not str(row[2]).begins_with("sea_"):
			continue
		sea_rows += 1
		for i in 400:
			var px := (i % 20) * 37 - 300
			var pz := (i / 20) * 41 - 300
			if PlantPlacement.parent_weight(row[1], px, pz, int(row[4]) + 7, gen.seed) > float(row[6]) + 1e-9:
				over += 1
	t.check(over == 0 and sea_rows > 0, "a sea plant's patch weight never passes the most its roll is first held against (%d sea species)" % sea_rows)


## The models built on worker threads behind the loading screen are the
## meshes `VoxelItems.mesh` builds one at a time.
static func _item_meshes(t) -> void:
	var meshes: Dictionary = VoxelItems._cache()["meshes"]
	var ids: Array = []
	var boxes := 0
	var cells := 0
	for id in VoxelItems.ids():
		if VoxelItems.has_scene(id):
			continue
		if VoxelItems.is_voxelized(id) and cells < 12:
			cells += 1
			ids.append(id)
		elif not VoxelItems.is_voxelized(id) and boxes < 12:
			boxes += 1
			ids.append(id)
	var was := {}
	for id in ids:
		if meshes.has(id):
			was[id] = meshes[id]
			meshes.erase(id)
	VoxelItems.prewarm(ids)
	var same := true
	var surfaces := 0
	for id in ids:
		var a: Mesh = meshes.get(id)
		meshes.erase(id)
		var b: Mesh = VoxelItems.mesh(id)
		if (a == null) != (b == null):
			same = false
			continue
		if a == null:
			continue
		if a.get_surface_count() != b.get_surface_count():
			same = false
			continue
		for si in a.get_surface_count():
			surfaces += 1
			if a.surface_get_arrays(si) != b.surface_get_arrays(si) \
					or RenderingServer.mesh_get_surface((a as ArrayMesh).get_rid(), si)["format"] != RenderingServer.mesh_get_surface((b as ArrayMesh).get_rid(), si)["format"]:
				same = false
			if not VoxelItems.is_voxelized(id) and a.surface_get_material(si) != b.surface_get_material(si):
				same = false   # box models share a material per colour
	for id in was:
		meshes[id] = was[id]   # nodes made earlier keep the mesh the cache holds
	t.check(same and boxes > 0 and cells > 0 and surfaces > 0, "voxel item models built on worker threads are the meshes built one at a time (%d box and %d cell models, %d surfaces)" % [boxes, cells, surfaces])


## A world about to load a save asks where its player stands, and the load
## that follows reads the file's contents from that look.
static func _save_place(t) -> void:
	var path := "user://smoke_loading_speed.sav"
	var at := Vector3(140.5, 33.0, 150.5)
	var r := SaveSystem.save_game(path, t.world, t.entities, t.authority, t.clock, {"pos": at})
	t.check(r["ok"] and SaveSystem.peek_player_pos(path) == at and Engine.has_meta(SaveSystem.PEEK_META), "a save says where its player stands before it is loaded")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))   # the load below has only what the look kept
	var l := SaveSystem.load_game(path + ".gone", t.world, t.entities, t.authority, t.clock)
	t.check(not l["ok"], "a load of another path doesn't take what the look kept")
	t.check(SaveSystem.peek_player_pos(path) == null and not Engine.has_meta(SaveSystem.PEEK_META), "a save that isn't there has no place, and nothing is kept for it")
	r = SaveSystem.save_game(path, t.world, t.entities, t.authority, t.clock, {"pos": at})
	SaveSystem.peek_player_pos(path)
	var f := FileAccess.open(path, FileAccess.WRITE)   # the file is now rubbish: only the look's copy can load
	f.store_string("not a save")
	f.close()
	l = SaveSystem.load_game(path, t.world, t.entities, t.authority, t.clock)
	t.check(l["ok"] and l["player_view"]["pos"] == at and not Engine.has_meta(SaveSystem.PEEK_META), "the load that follows reads what the look read, once")
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_string("not a save")
	f.close()
	t.check(SaveSystem.peek_player_pos(path) == null, "a damaged save has no place")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	t.world.take_edits()


## Behind the loading screen only the land the view draws is made.
static func _start_reach(t) -> void:
	var view := float(GameSettings.get_value("graphics", "view_m"))
	var reach := WorldStart.start_reach()
	t.check(reach >= view + 16.0 and reach >= GameAuthority.ENSURE_NOW_M and reach < MainScript.keep_m_for(view),
		"a start makes the land the view draws at once (%.0f m for a %.0f m view) and leaves the rest of the kept land (%.0f m) to the background" % [reach, view, MainScript.keep_m_for(view)])
	var src := FileAccess.get_file_as_string("res://scripts/core/world_start.gd")
	t.check(src.contains("w.ensure_regions_near([at], minf(start_reach()") and src.contains("w.queue_regions_near([at], w.keep_m + GameAuthority.REGION_AHEAD_M)"),
		"ready_regions makes the view's regions and queues the kept land and the ring ahead")


const MainScript := preload("res://scripts/main.gd")
