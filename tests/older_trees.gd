extends RefCounted
## Every species is drawn as voxel trees now (VoxelTrees). The checks of the
## trees they replaced (Block's pack birch and oak, the ones built from
## TreeModels' parts), which a species without voxel trees still uses, take
## the voxel models away with `use(true)` and must put them back.


static func use(on: bool) -> void:
	var models: Dictionary = BlockTextures._db()["models"]
	if on:
		var kept := {}
		for k in models.keys():
			if String(k).begins_with("tree.") and String(k).contains("~"):
				kept[k] = models[k]
				models.erase(k)
		Engine.set_meta("test_voxel_trees", kept)
	else:
		models.merge(Engine.get_meta("test_voxel_trees"))
		Engine.remove_meta("test_voxel_trees")
