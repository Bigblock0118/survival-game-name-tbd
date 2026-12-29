extends RefCounted
## Smoke checks for the lighter shadows on weaker PCs (ShadowCasting,
## WorldLighting.shadow_map_size). Own file, found by the step finder; `t` =
## the smoke test.


static func run(t) -> void:
	print("-- shadow casting")
	var parent := Node3D.new()
	var nodes := ModelNodes.new(parent)
	var cases := [
		["a flake 5 cm high throws none", Vector3(0.2, 0.05, 0.2), Basis(), false],
		["a pot 40 cm high throws one", Vector3(0.3, 0.4, 0.3), Basis(), true],
		["a spade 1 m long lying flat throws none", Vector3(0.1, 1.0, 0.05), Basis(Vector3.RIGHT, PI * 0.5), false],
		["a flake drawn 8 times its size throws one", Vector3(0.2, 0.05, 0.2), Basis().scaled(Vector3(8, 8, 8)), true],
	]
	for i in cases.size():
		var c: Array = cases[i]
		var box := BoxMesh.new()
		box.size = c[1]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = true
		mm.mesh = box
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		parent.add_child(mi)
		var path := "case%d" % i
		nodes.place_cells(path, mi, [[Transform3D(c[2], Vector3(5, 0, 5)), Color.WHITE, Color(0, 0, 1000, 1000)]])
		var cell := parent.get_child(parent.get_child_count() - 1) as MultiMeshInstance3D
		t.check((cell.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON) == bool(c[3]), c[0])
	parent.free()
	t.check(WorldLighting.shadow_map_size(float(GameSettings.PRESETS[1]["shadow_m"])) == 2048
		and WorldLighting.shadow_map_size(float(GameSettings.PRESETS[2]["shadow_m"])) == 4096,
		"Medium's shadow map is 2048, High's stays 4096")
