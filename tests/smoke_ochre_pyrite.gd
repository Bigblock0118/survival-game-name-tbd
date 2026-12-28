extends RefCounted
## Smoke checks for the red ochre seams and pyrite nodules: they lie on stone,
## not on grass (Kyle, 2026-12-28), and have their voxel models.
## Own file, found by itself; run alone with -- --only=smoke_ochre_pyrite.


static func run(t) -> void:
	print("-- red ochre and pyrite lie on stone")
	_ground(t)
	_looks(t)


## Every generated deposit stands on a rock block, outside and in the caves,
## and shares its block with no chert stone.
static func _ground(t) -> void:
	var w: VoxelWorld = t.world
	var chert := {}
	for e in w.generated_entities:
		# Chert and flint only: marker stones, the same item in other rock, are
		# strewn afterwards and may lie beside a seam (MarkerStones).
		if str(e.get("item", "")) == "chert_nodule" and str(e["state"]["parts"][0]["material"]) in ["chert", "flint"]:
			chert[Vector3i((e["pos"] as Vector3).floor())] = true
	var count := {"ochre_seam": 0, "pyrite_nodules": 0}
	var off_rock: Array[String] = []
	var shared := 0
	for e in w.generated_entities:
		var sp := str(e.get("species", ""))
		if not count.has(sp):
			continue
		count[sp] += 1
		var p: Vector3 = e["pos"]
		var under := w.gen.gen_ground(floori(p.x), ceili(p.y) - 1, floori(p.z))
		if VoxelDefs.harvest_class(under) != VoxelDefs.CLASS_STONE:
			off_rock.append("%s on %s" % [sp, BlockRegistry.state_name(under)])
		if chert.has(Vector3i(p.floor())):
			shared += 1
	t.check(off_rock.is_empty(), "every ochre seam and pyrite nodule lies on rock (%s)" % ", ".join(off_rock.slice(0, 4)))
	t.check(shared == 0, "none lies on a chert stone's block (%d)" % shared)
	t.check(int(count["pyrite_nodules"]) > 20 and int(count["ochre_seam"]) > 2 * int(count["pyrite_nodules"]),
		"both can be found, ochre more often (%d seams, %d nodules)" % [count["ochre_seam"], count["pyrite_nodules"]])


## Two voxel looks each, and a dug-out deposit lies low near and far.
static func _looks(t) -> void:
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	t.get_root().add_child(ents)
	t.get_root().add_child(views)
	for sp: String in ["ochre_seam", "pyrite_nodules"]:
		var key := "plant.%s_mature" % sp
		var paths: Array = BlockTextures.model(key).get("near", [])
		var made := paths.size() == 2 and BlockTextures.entity_variants(key) == 2
		for i in paths.size():
			var mesh: Mesh = VoxelItems.mesh(str(paths[i]).trim_prefix(VoxelItems.PATH))
			made = made and mesh != null and absf(mesh.get_aabb().position.y) < 0.001 and BlockTextures.entity_frame(key, i) > 0.0
		t.check(made, "%s has two voxel models standing on the ground, each with its far sprite" % sp)
		var e := ents.get_entity(ents.add({"type": "plant", "species": sp, "pos": Vector3(0.5, 0, 0.5)}, false))
		var pair: Array[String] = views._model_pair(e)
		t.check(not pair.is_empty() and paths.has(pair[0]), "%s is drawn with its model near by" % sp)
		if pair.is_empty():
			continue
		var near_full := _height(views._scatter_model_xf(e, pair))
		var far_full := _height(views._plant_instance(e, e["pos"], 0.0)[0])
		e["picked_h"] = GameClock.START_HOUR
		var near_dug := _height(views._scatter_model_xf(e, pair)) / near_full
		var far_dug := _height(views._plant_instance(e, e["pos"], 0.0)[0]) / far_full
		t.check(near_dug < 0.5 and absf(near_dug - far_dug) < 0.01, "%s dug out lies low, near and far alike (x%.2f, x%.2f)" % [sp, near_dug, far_dug])
	views.queue_free()
	ents.queue_free()


static func _height(xf: Transform3D) -> float:
	return xf.basis.get_scale().y
