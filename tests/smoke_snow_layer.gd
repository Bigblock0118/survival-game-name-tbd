extends RefCounted
## Smoke checks for the raised snow layer (Kyle, 2026-12-26: "the more it
## snows it should build up"): SnowView draws one mesh of the cover map's
## columns near the camera, each lifted by the snow lying there, shown only
## while snow lies deep enough; footprints in snow lie on it.


static func run(t) -> void:
	print("-- raised snow layer: deeper snow stands higher near the camera")
	var blocks := ShaderMaterial.new()
	var water := ShaderMaterial.new()
	var sv := SnowView.new(t.world, blocks, water)
	t.check(sv.layer != null and sv.layer.mesh != null and sv.layer_mat != null and sv.layer_mat.shader != null,
		"SnowView makes the layer with its own shader")
	if sv.layer != null and sv.layer.mesh != null:
		var arr: Array = sv.layer.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		t.check(verts.size() == SnowView.WIN * SnowView.WIN * 20 and idx.size() == SnowView.WIN * SnowView.WIN * 30,
			"one top and four sides for every column of the cover map (%d vertices)" % verts.size())
		t.check(sv.layer.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and sv.layer.mesh.get_surface_count() == 1,
			"one surface and no shadows: a single draw call")
		t.check(not sv.layer.visible, "no layer before any snow lies")
	t.check(SnowView.layer_m(1.0) == 0.0 and t._approx(SnowView.layer_m(30.0), 0.3, 0.0001) and t._approx(SnowView.layer_m(60.0), 0.6, 0.0001),
		"the layer stands as high as the snow is deep, from a couple of centimetres")
	sv.free()
