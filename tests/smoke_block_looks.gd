extends RefCounted
## Smoke checks for how the block shader draws each block picture (Block,
## 2026-12-28; docs/design/textures-and-models.md): the looks in
## data/block_looks.json reach the mesh table and the vertices, a picture
## drawn without a height gets one, and the sky's share of the light in the
## shade leaves it as bright as it was.

const L := BlockTextures.LOOK_AT


static func run(t) -> void:
	print("-- block looks")
	check_table(t)
	check_vertices(t)
	check_heights(t)
	check_even_edges(t)
	check_rim(t)
	check_shade_light(t)


static func _look(id: int, face: int) -> int:
	return BlockTextures.mesh_table()[id * BlockTextures.STRIDE + L + face]


## Faces take the looks of their pictures: 0 top, 1 side, 2 bottom.
static func check_table(t) -> void:
	var tone := BlockTextures.LOOK_TONE
	var stone := BlockTextures.LOOK_STONE
	var turn := BlockTextures.LOOK_TURN
	t.check(_look(VoxelDefs.DIRT, 0) == tone + turn and _look(VoxelDefs.GRASS, 0) == tone + turn, "dirt and grass tops change tone over the land and turn")
	t.check(_look(VoxelDefs.GRASS, 1) == tone, "a grass block's side changes tone but never turns, its grass edge stays up")
	t.check(_look(VoxelDefs.LIMESTONE, 0) == tone + stone + turn and _look(VoxelDefs.LIMESTONE, 1) == tone + stone, "limestone shines a little, and only its top turns: its sides have beds")
	var plank := BlockRegistry.id("plank_block")
	t.check(_look(plank, 0) == 0 and _look(plank, 1) == 0, "planks have none of them")


## Every vertex carries a layer of its block, and only faces that may turn do.
static func check_vertices(t) -> void:
	var m: PackedInt32Array = BlockTextures.mesh_table()
	var turns := {}
	var bad := 0
	for h in range(0, 1 << 11, 37):
		var a := ChunkMesher._layer(m, VoxelDefs.DIRT, 2, h)
		var b := ChunkMesher._layer(m, VoxelDefs.LIMESTONE, 0, h)
		var first: int = m[VoxelDefs.DIRT * BlockTextures.STRIDE]
		turns[int(roundf((a - floorf(a)) * 32.0)) / 4] = true
		if floorf(a) < first or floorf(a) >= first + m[VoxelDefs.DIRT * BlockTextures.STRIDE + 1] or (b - floorf(b)) * 32.0 >= 4.0:
			bad += 1
	t.check(bad == 0 and turns.size() == 8, "dirt lies all eight ways round and limestone's sides one (%d wrong, %d ways)" % [bad, turns.size()])


static func check_heights(t) -> void:
	var flat := Image.create(8, 8, false, Image.FORMAT_RGB8)
	flat.fill(Color(0.6, 0.6, 0.6))
	flat.set_pixel(3, 3, Color(0.3, 0.3, 0.3))
	var drawn := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	drawn.fill(Color(0.6, 0.6, 0.6, 0.5))
	var images: Array[Image] = [flat, flat.duplicate(), drawn]
	BlockTextures._heights(images)
	var im := images[1]
	t.check(im.get_format() == Image.FORMAT_RGBA8 and im.get_pixel(0, 0).a == 1.0 and im.get_pixel(3, 3).a < 0.6 and im.get_pixel(3, 3).a > 0.2,
		"a picture without a height is deeper where it is darker (%.2f)" % im.get_pixel(3, 3).a)
	t.check(t._approx(im.get_pixel(3, 3).r, 0.3, 0.01), "its colours stay as drawn")
	t.check(t._approx(images[2].get_pixel(3, 3).a, 0.5, 0.01), "a picture drawn with a height keeps it")
	t.check(BlockTextures.face_image(VoxelDefs.LIMESTONE, 0).detect_alpha() != Image.ALPHA_NONE, "limestone's top has a height in the game's own pictures")


## The corner shading runs below 0 past a face's rim (see the shader's
## fragment()), which gave white glowing spots on a real graphics card.
static func check_rim(t) -> void:
	var code := FileAccess.get_file_as_string("res://scripts/world/blocks.gdshader")
	t.check(code.count("COLOR") == 1 and code.contains("clamp(COLOR,"), "the block shader keeps a vertex colour within 0 and 1 before it uses it")


## A turned picture lighter on one side meets itself, turned, without a step.
static func check_even_edges(t) -> void:
	var n := 64
	var im := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y in n:
		for x in n:
			var v := 0.4 + 0.2 * sin(TAU * float(y) / n) + (0.1 if (x + y) % 2 == 0 else -0.1)
			im.set_pixel(x, y, Color(v, v, v))
	var before := im.duplicate() as Image
	BlockTextures._even_edge(im, Color(0.4, 0.4, 0.4))
	var was := absf(_strip(before, 8) - _strip(before, n - 12))
	var now := absf(_strip(im, 8) - _strip(im, n - 12))
	t.check(was > 0.2 and now < was * 0.7, "a turned picture's light and dark sides come closer toward its edges (%.2f, was %.2f)" % [now, was])
	t.check(absf(im.get_pixel(20, 1).r - im.get_pixel(21, 1).r) > 0.15, "its grain stays")
	t.check(im.get_pixel(32, 24).is_equal_approx(before.get_pixel(32, 24)), "its middle stays as drawn")


static func _strip(im: Image, y0: int) -> float:
	var sum := 0.0
	for y in range(y0, y0 + 4):
		for x in im.get_width():
			sum += im.get_pixel(x, y).r
	return sum / float(4 * im.get_width())


## The light in the shade: part sky, part even, and as bright as it was tuned.
static func check_shade_light(t) -> void:
	var wl := WorldLighting.new()
	var worst := 0.0
	var day := 0.0
	var most := 0.0
	for h in [0.0, 5.5, 7.0, 9.0, 12.5, 16.0, 18.5, 20.0]:
		wl.update(24.0 * 40.0 + h, Vector3(0, 100, 0), 0.0)
		var s := wl.last
		var share := wl.env.ambient_light_sky_contribution
		most = maxf(most, share)
		if h == 12.5:
			day = share
		var want := (s["ambient"] as Color).srgb_to_linear() * float(s["ambient_energy"])
		var mean := WorldLighting.sky_mean(s) * wl.env.background_energy_multiplier
		var even := wl.env.ambient_light_color.srgb_to_linear() * wl.env.ambient_light_energy
		worst = maxf(worst, absf(mean.g * share + even.g * (1.0 - share) - want.g) / maxf(want.g, 0.0001))
	var low := float(SkyLight.cfg()["sky_share"])
	t.check(worst < 0.02, "the sky's share leaves the shade as bright as it was tuned at every hour (%.3f off at most)" % worst)
	t.check(t._approx(day, low, 0.01) and most <= low + 0.001 and low >= 0.6 and low <= 0.8, "by day %.2f of it is the sky's, 0.6 to 0.8 as Block asked" % day)
	t.check(wl.env.tonemap_mode == Environment.TONE_MAPPER_AGX, "the tone mapper is AgX")
	t.check(not GameSettings.PRESETS[0]["ssao"] and GameSettings.PRESETS[1]["ssao"] and GameSettings.PRESETS[2]["ssao"], "contact shadows are on for Medium and High, off for Low")
	wl.free()
