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
	_check_emptied(t)


## A nest whose eggs were taken is drawn empty until the birds lay again
## (Kyle, 2026-12-26: the eggs stayed in the nest); one still holding eggs
## that didn't fit in the pack keeps them.
static func _check_emptied(t) -> void:
	var now := 24.0 * 30.0   # spring: nests don't wait out the winter here
	for sp in ["duck_nest", "goose_nest", "grouse_nest"]:
		var days := float(GameData.plant(sp)["regrow_days"])
		var full := {"type": "plant", "species": sp, "pos": Vector3(8, 40, 8)}
		var taken := full.duplicate()
		taken["picked_h"] = now
		var partly := taken.duplicate()
		partly["left"] = [{"item": "bird_egg", "count": 1}]
		t.check(PlantGrowth.stage(full, now) == "mature" and PlantGrowth.stage(partly, now) == "mature", "a %s with eggs in it shows them" % sp)
		t.check(PlantGrowth.stage(taken, now) == "empty" and PlantGrowth.stage(taken, now + days * 12.0) == "empty", "a %s shows empty once its eggs are taken" % sp)
		t.check(PlantGrowth.stage(taken, now + days * 24.0 + 1.0) == "mature", "a %s shows eggs again once the birds have laid" % sp)
		var m := BlockTextures.model("plant.%s_empty" % sp)
		var ok := not m.is_empty() and (m["near"] as Array).size() == 2 and BlockTextures.entity_frame("plant.%s_empty" % sp, 0) > 0.0
		if ok:
			for p in m["near"]:
				ok = ok and ModelMeshes.mesh(str(p)) != null
		t.check(ok, "an empty %s has two voxel models and a far sprite" % sp)
