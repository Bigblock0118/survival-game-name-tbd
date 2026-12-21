extends RefCounted
## Smoke checks for the placed pieces' tone (2026-12-21, "pale colours on
## placed pieces"): a piece built by VoxelShapes, a mill part and a workpiece
## draw an icon colour at the same brightness as the voxel ground item of that
## colour (VoxelItems.material), not about twice as pale as the old double
## conversion drew them. Own file; run from smoke_test.gd with `t` = the smoke
## test.


## The linear colour the first face of a mesh is drawn in (its vertex colour).
static func _vertex(m: Mesh) -> Color:
	var cols: PackedColorArray = m.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	return cols[0]


static func _close(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < 0.02   # vertex colours are stored in 8 bits


static func run(t) -> void:
	print("-- placed piece tone")
	var icon := Color8(150, 112, 74)
	# What a voxel ground item of this colour is drawn in: the `albedo`
	# uniform is source_color, so the shader turns it from sRGB to linear.
	var ground := VoxelItems.material(icon, 0.4) as ShaderMaterial
	var ground_lin := (ground.get_shader_parameter("albedo") as Color).srgb_to_linear()
	var g := VoxelShapes.new(0.05)
	g.box(Vector3.ZERO, Vector3(0.2, 0.2, 0.2), icon)
	var placed := _vertex(g.mesh())
	t.check(_close(placed, ground_lin),
		"a placed piece is drawn as bright as the ground item of its colour (%s against %s)" % [placed, ground_lin])
	t.check(placed.r < icon.r * 0.5,
		"a placed piece is well below the icon's own brightness in linear light (%.3f against %.3f)" % [placed.r, icon.r])
	t.check(_close(VoxelItems.seen(icon).srgb_to_linear(), ground_lin),
		"VoxelItems.seen gives the ground items' tone")
	# A mill part (VoxelShapes' tone too) and a workpiece's vertex colours.
	var part_key := ""
	for k in MillViews._parts():
		if not String(k).begins_with("_"):
			part_key = String(k)
			break
	if part_key != "":
		var d: Dictionary = MillViews._parts()[part_key]
		var c0: Array = (d["c"] as Array)[0]
		var want := VoxelItems.seen(Color8(int(c0[3]), int(c0[4]), int(c0[5]))).srgb_to_linear()
		var got := Color.BLACK
		var arrays := MillViews.part_mesh(part_key).surface_get_arrays(0)
		for col in arrays[Mesh.ARRAY_COLOR] as PackedColorArray:
			if _close(col, want):
				got = col
				break
		t.check(got != Color.BLACK, "a mill part is drawn in the same tone (%s)" % part_key)
	# A ground item made of coloured cells is toned like the flat-colour ones
	# (Block, 2026-12-21: items all shaded alike).
	var cell_item := ""
	for id in VoxelItems.ids():
		if VoxelItems.is_voxelized(id):
			cell_item = id
			break
	if cell_item != "":
		var cd: Dictionary = VoxelItems.cells(cell_item)
		var c1: Array = (cd["c"] as Array)[0]
		var want2 := VoxelItems.seen(Color8(int(c1[3]), int(c1[4]), int(c1[5]))).srgb_to_linear()
		var seen_it := false
		for col in VoxelItems.mesh(cell_item).surface_get_arrays(0)[Mesh.ARRAY_COLOR] as PackedColorArray:
			if _close(col, want2):
				seen_it = true
				break
		t.check(seen_it, "a cell ground item (%s) is toned like the flat-colour ones" % cell_item)
