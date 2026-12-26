extends RefCounted
## Smoke checks for Block's fireplace pack (fireplace_smoke_assets_v01): each
## fire stage picks a pack model and parts that exist in it, the pack's flame
## and smoke placeholders are never shown, and the flipbook, smoke and spark
## sprites load; the sled pack's travois and sled load. Own file so parallel branches don't collide in smoke_test.gd;
## run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- fireplace art pack: models and sprites per stage")
	var lay := [{"item": "stick"}, {"item": "kindling"}, {"item": "firewood"}]
	var cases := [
		[{"stage": "out", "lay": [], "tinder": {}}, "campfire_unlit", true],
		[{"stage": "laid", "lay": [{"item": "stick"}], "tinder": {"item": "tinder_bundle"}}, "campfire_unlit", true],
		[{"stage": "laid", "lay": lay, "tinder": {"item": "tinder_bundle"}}, "campfire_unlit", false],
		[{"stage": "tinder", "lay": [], "tinder": {"item": "tinder_bundle"}}, "campfire_unlit", true],
		[{"stage": "kindling", "lay": lay, "tinder": {}}, "campfire_burning", true],
		[{"stage": "fuel", "lay": lay, "tinder": {}}, "campfire_burning", false],
		[{"stage": "embers", "lay": [], "tinder": {}}, "campfire_embers", false],
		[{"stage": "out", "lay": [], "tinder": {}, "ash": 0.5}, "campfire_spent", true],
	]
	var bad: Array[String] = []
	for c in cases:
		var e: Dictionary = c[0]
		var p := FireModels.parts(e)
		if str(p["file"]) != str(c[1]) or bool(p["sticks"]) != bool(c[2]):
			bad.append("%s picks %s sticks=%s" % [e["stage"], p["file"], p["sticks"]])
			continue
		var n := FireModels.build(p)
		if not FireModels.path(str(p["file"])).begins_with(VoxelItems.PATH):
			bad.append("%s: not the voxel campfire" % p["file"])
		if n == null:
			bad.append("%s: no model" % p["file"])
			continue
		var shown: Array[String] = []
		for ch in n.get_children():
			if ch is MeshInstance3D and not ch.is_queued_for_deletion():
				shown.append(str(ch.name))
		for want in p["show"]:
			if not shown.has(str(want)):
				bad.append("%s lacks %s" % [p["file"], want])
		for ph in FireModels.PLACEHOLDERS:
			if shown.has(ph):
				bad.append("%s shows %s" % [p["file"], ph])
		n.free()
	t.check(bad.is_empty(), "every fire stage shows its fireplace pack model and parts, never the placeholder cards (%s)" % ", ".join(bad))
	# Made behind the loading screen, so the first fire laid or lit (a band
	# camp's, as a player walks up) doesn't hold a frame (the bug hunt, 2026-12-24).
	var used := {}
	for c in cases:
		used[str(c[1])] = true
	t.check(used.size() == FireModels.STAGE_FILES.size() and used.has_all(FireModels.STAGE_FILES),
		"the list of campfire models to make ahead is every model a stage picks")
	FireModels.prewarm()
	t.check(FireModels.prewarmed(), "making the fire art ahead leaves every campfire model and the flame pictures ready")
	t.check(FireModels.has_fx() and FireModels.flame_texture().get_width() == 1024,
		"the fire pack's flame flipbook, smoke puffs and spark sprites load")
	var hb: Array[String] = []
	for f in ["travois", "wooden_sled"]:
		var n := ModelMeshes.instance(VoxelItems.PATH + "hauler." + f)   # voxel since question 702
		if n == null or n.get_node_or_null("CargoPoint") == null:
			hb.append(f)
		if n != null:
			n.free()
	t.check(hb.is_empty(), "the pole drag sled and plank sledge load their models from Block's sled pack (%s)" % ", ".join(hb))
