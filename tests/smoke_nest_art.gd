extends RefCounted
## Smoke checks for the duck, goose and grouse nest and egg art (Codex's art,
## pull request 680, put in for Kyle, 2026-12-24): each nest has two voxel
## models that load, a far sprite sized like its model, and the eggs lie in
## the world as voxel models. Own file so parallel branches don't collide.


static func run(t) -> void:
	print("-- duck, goose and grouse nest and egg art")
	var bad: Array[String] = []
	for sp in ["duck_nest", "goose_nest", "grouse_nest"]:
		var m := BlockTextures.model("plant.%s_mature" % sp)
		if m.is_empty() or (m["near"] as Array).size() != 2:
			bad.append(sp)
			continue
		for p in m["near"]:
			if ModelMeshes.mesh(str(p)) == null:
				bad.append(str(p))
		if BlockTextures.entity_frame("plant.%s_mature" % sp, 0) <= 0.0:
			bad.append(sp + " far sprite")
	t.check(bad.is_empty(), "duck, goose and grouse nests have two voxel models each and far sprites to match (%s)" % ", ".join(bad))
	bad.clear()
	for it in ["bird_egg", "bird_egg_boiled", "bird_egg_roasted"]:
		if VoxelItems.mesh(it) == null or BlockTextures.icon(it) == null:
			bad.append(it)
	t.check(bad.is_empty(), "wild bird eggs, raw, boiled and roasted, have voxel models and icons (%s)" % ", ".join(bad))
	t.check((GameData.plant("duck_nest")["gives"] as Array)[0]["item"] == "bird_egg" and int((GameData.plant("goose_nest")["gives"] as Array)[0]["count"]) == 4,
		"the nests still give the same eggs as before")
