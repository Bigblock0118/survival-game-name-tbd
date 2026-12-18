extends RefCounted
## Smoke checks for Block's container pack (survival_birds_fish_containers
## v01): the bark bucket, log trough and waterskin have pack models, the open
## vessels an `_full` model with a Water_Surface, and a set-down vessel is
## drawn from them (empty or full by its water). Own file; run from
## smoke_test.gd with `t` = the smoke test.


static func run(t) -> void:
	print("-- container pack")
	var bad: Array[String] = []
	for id in ["bark_bucket", "log_trough", "waterskin"]:
		var m := BlockTextures.model("item." + id)
		if m.is_empty() or ModelMeshes.mesh(str((m["near"] as Array)[0])) == null:
			bad.append(id + ": no model")
			continue
		if id != "waterskin":
			var full := ModelMeshes.instance(str((m["near"] as Array)[0]).trim_suffix(".glb") + "_full.glb")
			if full == null or full.find_child("Water_Surface", true, false) == null:
				bad.append(id + ": no full model with water")
			if full != null:
				full.free()
	t.check(bad.is_empty(), "the bucket, trough and waterskin come from Block's container pack (%s)" % ", ".join(bad))
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	t.get_root().add_child(ents)
	t.get_root().add_child(views)
	var st := {"item": "bark_bucket", "count": 1, "q": 50.0, "water_l": 4.0}
	var vid := ents.add({"type": "vessel", "pos": Vector3(1, 0, 1), "stack": st, "heat": 0.0, "boil_h": 0.0, "food": [], "stones": []}, false)
	var node: Node3D = views._nodes.get(vid)
	var w := node.find_child("Water_Surface", true, false) as MeshInstance3D if node != null else null
	var empty_st := {"item": "log_trough", "count": 1, "q": 50.0}
	var eid := ents.add({"type": "vessel", "pos": Vector3(3, 0, 1), "stack": empty_st, "heat": 0.0, "boil_h": 0.0, "food": [], "stones": []}, false)
	var enode: Node3D = views._nodes.get(eid)
	t.check(w != null and w.position.y < 0.0 and enode != null and enode.find_child("Water_Surface", true, false) == null
		and enode.find_child("Hollowed_Log_Trough", true, false) != null,
		"a half-full bucket shows the pack's water lowered, an empty trough the empty model")
	views.queue_free()
	ents.queue_free()
