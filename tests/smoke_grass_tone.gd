extends RefCounted
## Smoke checks for the tall grass tone (Block, 2026-12-21: "tall grass needs
## to be darker so the color matches the grass block better"): the tone is
## data, every grass material carries it, and the shader applies it before
## the season's colours. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- tall grass tone")
	var data: Array = TallGrass.cfg().get("tone", [])
	var tone := TallGrassView.tone()
	t.check(data.size() == 3 and is_equal_approx(tone.x, float(data[0])) and is_equal_approx(tone.y, float(data[1])) and is_equal_approx(tone.z, float(data[2]))
		and tone.x < 1.0 and tone.y < 1.0 and tone.z < 1.0,
		"the grass tone comes from plants.json and darkens the art's colours (%s)" % str(tone))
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
			if mat == null or mat.get_shader_parameter("grass_tone") != tone:
				all = false
	t.check(all and count >= 4, "every grass material, near tufts and distant tufts, carries the tone (%d materials)" % count)
	var sway := FileAccess.get_file_as_string("res://scripts/world/grass_sway.gdshaderinc")
	t.check(sway.contains("uniform vec3 grass_tone") and sway.contains("season_dry(season_spring_grass(COLOR.rgb * grass_tint * grass_tone))"),
		"the grass shader multiplies the cell colour by the tone before the season's colours")
