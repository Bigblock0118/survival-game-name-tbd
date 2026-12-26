extends RefCounted
## Smoke checks for every tall grass tuft bent into its own shape and green
## (Kyle, 2026-12-23: the tufts all looked alike): the bend is data, every
## grass material carries it, and the shader bends and tints by a hash of
## where a tuft stands. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- tall grass tufts bent their own way")
	var v := TallGrassView.vary()
	var bend: Vector3 = v["bend"]
	var splay: Vector2 = v["splay"]
	var tint: Vector2 = v["tint"]
	t.check(float(v["height_m"]) > 0.0 and bend.x > 0.0 and bend.y > 0.0 and bend.z > 0.0 and splay.y > 0.0 and tint.x > 0.0 and tint.y > 0.0,
		"the tuft bend and tint come from plants.json and are on (%s)" % str(v))
	var all := true
	var count := 0
	var meshes: Array = [TallGrassView.make_distant_mesh()]
	for variants: Array in TallGrassView.make_tuft_meshes():
		for levels: Array in variants:
			meshes.append_array(levels)
	for m in meshes:
		if m == null:
			continue
		for si in (m as Mesh).get_surface_count():
			var mat := (m as Mesh).surface_get_material(si) as ShaderMaterial
			count += 1
			if mat == null or mat.get_shader_parameter("grass_vary") != bend or mat.get_shader_parameter("grass_splay") != splay \
					or not is_equal_approx(float(mat.get_shader_parameter("grass_vary_h")), float(v["height_m"])) or mat.get_shader_parameter("grass_vary_tint") != tint:
				all = false
	t.check(all and count >= 4, "every grass material, near tufts and distant tufts, carries the bend (%d materials)" % count)
	var sway := FileAccess.get_file_as_string("res://scripts/world/grass_sway.gdshaderinc")
	t.check(sway.contains("floor((MODEL_MATRIX[3].xz + world_origin.xz) * 64.0)") and sway.contains("if (grass_vary_h > 0.0)"),
		"the shader bends each tuft by where it stands, so it keeps its shape at every detail level")
