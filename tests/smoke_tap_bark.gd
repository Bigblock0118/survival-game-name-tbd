extends RefCounted
## Smoke checks for sap bores and scars sitting on the drawn trunk (Block,
## 2026-12-21, question 1030; TreeBark): the spout's and scars' spot is the
## surface of the pack birch's trunk as drawn (its girth step, lean and turn),
## measured against the model mesh the tree is drawn with. Own file; run from
## smoke_test.gd with `t` = the smoke test.

const OlderTrees := preload("res://tests/older_trees.gd")


static func run(t, _site: Vector3i) -> void:
	OlderTrees.use(true)   # the trees the voxel ones replaced
	print("-- Sap bores sit on the drawn birch trunk")
	var m := BlockTextures.model("tree.birch")
	t.check(not m.is_empty() and (m["near"] as Array).size() > 0, "the pack birch model is listed")
	var near := str((m["near"] as Array)[0])
	var worst_new := 0.0
	var worst_old := 0.0
	var n := 0
	for radius in [0.15, 0.25, 0.4]:
		for lean in [0.0, 4.0]:
			var e := TreeLogic.make_tree("birch", Vector3(10.0, 20.0, 10.0), 12.0, radius)
			e["id"] = 7 + n
			e["lean"] = lean
			e["lean_dir"] = 1.0
			var s := TreeBark.surface_at(e, 1.0)
			t.check(not s.is_empty(), "the drawn trunk at 1 m is measured (radius %.2f, lean %.0f)" % [radius, lean])
			if s.is_empty():
				continue
			n += 1
			var xf := TreeBark.model_xf(e)
			var sc := xf.basis.get_scale().y
			var path := TreeGirth.path_for(near, near, m.get("girth", []), radius, sc)
			var mesh := ModelMeshes.merged(path)
			var ds: Array[float] = []
			var ax: Vector3 = s["axis"]
			for si in mesh.get_surface_count():
				for v in (mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
					var w := xf * v
					if absf(w.y - (20.0 + 1.0)) < 0.35 and Vector2(w.x - ax.x, w.z - ax.z).length() < 1.2 * float(s["r"]) + 0.15:
						ds.append(Vector2(w.x - ax.x, w.z - ax.z).length())
			ds.sort()
			t.check(ds.size() >= 6, "the drawn trunk has bark at bore height (%d points)" % ds.size())
			if ds.size() < 6:
				continue
			var drawn := ds[ds.size() / 2]
			worst_new = maxf(worst_new, absf(float(s["r"]) - drawn))
			worst_old = maxf(worst_old, absf(radius - drawn))
	t.check(worst_new <= 0.05, "the bore's distance from the trunk's axis is within %.1f cm of the drawn bark (was %.1f cm off at the tree's radius)" % [worst_new * 100.0, worst_old * 100.0])
	# The bore point itself lies on that circle, round from south as before.
	var e2 := TreeLogic.make_tree("birch", Vector3(0, 5, 0), 12.0, 0.25)
	e2["id"] = 3
	var s2 := TreeBark.surface_at(e2, 1.0)
	var p0 := TreeBark.bore_pos(e2, 0.0)
	var p90 := TreeBark.bore_pos(e2, PI * 0.5)
	var ax2: Vector3 = s2["axis"]
	t.check(t._approx(p0.z - ax2.z, float(s2["r"]), 0.001) and t._approx(p90.x - ax2.x, float(s2["r"]), 0.001) and t._approx(p0.y, 6.0, 0.001),
		"the bore is a trunk radius south (and east) of the axis, 1 m up")
	# A tree built by TreeModels (no pack model) keeps the radius.
	var pine := TreeLogic.make_tree("pine", Vector3(0, 5, 0), 12.0, 0.25)
	t.check(TreeBark.surface_at(pine, 1.0).is_empty() and TreeBark.bore_pos(pine, 0.0).is_equal_approx(SapTaps.bore_pos(pine, 0.0)),
		"a tree built without a pack model keeps its radius")
	OlderTrees.use(false)
