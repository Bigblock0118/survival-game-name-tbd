extends RefCounted
## Smoke checks for Block's birch and oak pack trees (birch_oak_tree_fix_v04):
## both species name near and far models that load as one merged mesh with
## every part (trunk, branches, leaves), standing on the ground at about the
## height the pack gives. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- birch and oak pack trees")
	var bad: Array[String] = []
	for sp in ["birch", "oak"]:
		var m := BlockTextures.model("tree." + sp)
		if m.is_empty():
			bad.append(sp + ": no model")
			continue
		for lod in ["near", "far"]:
			var path := str((m[lod] as Array)[0])
			var mesh := ModelMeshes.merged(path)
			if mesh == null or mesh.get_surface_count() < 5:
				bad.append("%s %s: %s surfaces" % [sp, lod, mesh.get_surface_count() if mesh != null else 0])
				continue
			var ab := mesh.get_aabb()
			if ab.position.y > 0.05 or ab.position.y + ab.size.y < 8.0:
				bad.append("%s %s: stands %s" % [sp, lod, ab])
	t.check(bad.is_empty(), "the birch and oak pack trees load near and far, every part merged, standing on the ground (%s)" % ", ".join(bad))
