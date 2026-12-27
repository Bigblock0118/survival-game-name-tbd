extends RefCounted
## Smoke checks for more knappable stones (Block, 2026-12-20): flint,
## quartzite, vein quartz, basalt and obsidian knap like chert, all as the one
## knapping stone item with the stone as its material; knapping stones are
## larger; volcanic fields of basalt and obsidian in the world. Own file; run
## from smoke_test.gd with `t` = the smoke test.

const STONES := ["chert", "flint", "quartzite", "quartz", "basalt", "obsidian"]


## The colour of a model cell or box whose red is at index i.
static func _rgb(a: Array, i: int) -> Vector3i:
	return Vector3i(int(a[i]), int(a[i + 1]), int(a[i + 2]))


static func run(t, site: Vector3i) -> void:
	print("-- more knappable stones, larger stones, volcanic fields")
	# One item, the stone in its part material, a name and look per stone.
	for key in ["chert_nodule", "chert_core", "obsidian_lump", "obsidian_core", "quartzite_cobble", "quartzite_core"]:
		var model := VoxelItems.mesh(key)
		var mat := model.surface_get_material(0) as ShaderMaterial
		var params: Vector2 = mat.get_shader_parameter("rings")
		t.check(params.x > 0.0 and params.y > 0.0 and BlockTextures.icon(key) != null, "%s has a struck face and icon" % key)
	t.check(not VoxelItems.RIPPLES.has("flint_nodule") and not VoxelItems.RIPPLES.has("basalt_core") and not VoxelItems.RIPPLES.has("quartz_core"), "keep flint's baked rings and leave basalt and quartz plain")
	var names := {}
	for s in STONES:
		t.check(GameData.material(s).size() > 0, "%s is a stone material" % s)
		var st := Gathering.stack_of("chert_nodule", s, "sound")
		names[s] = ItemDefs.stack_name(st)
		t.check(ItemDefs.stone_of(st) == s and VoxelItems.has_model(ItemDefs.look_id(st)) and BlockTextures.icon(ItemDefs.look_id(st)) != null,
			"a %s knapping stone has its own look (%s, %s)" % [s, names[s], ItemDefs.look_id(st)])
	t.check(names["flint"] == "Flint nodule" and names["chert"] == "Chert stone" and names["obsidian"] == "Obsidian lump",
		"knapping stones are named by their stone (%s)" % str(names.values()))
	var core := Gathering.stack_of("chert_core", "quartzite", "sound")
	t.check(ItemDefs.stack_name(core) == "Quartzite core", "a core is named by its stone (%s)" % ItemDefs.stack_name(core))
	# Larger (Block): about 20 cm and 2 kg.
	t.check(float(GameData.item("chert_nodule")["weight"]) >= 1.8, "a knapping stone weighs about 2 kg (%.2f)" % float(GameData.item("chert_nodule")["weight"]))
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for b in VoxelItems.boxes("chert_nodule"):
		var bb: Array = b
		lo = lo.min(Vector3(float(bb[0]), float(bb[1]), float(bb[2])))
		hi = hi.max(Vector3(float(bb[3]), float(bb[4]), float(bb[5])))
	var ext := hi - lo
	t.check(maxf(ext.x, maxf(ext.y, ext.z)) >= 0.18, "the knapping stone model is about 20 cm long (%s)" % str(ext))

	# Quarried: limestone gives flint, granite quartz, sandstone quartzite,
	# basalt and obsidian their own.
	var from := {}
	for qd: Dictionary in Salvage.quarry_entries(GameData.item("chert_nodule")):
		from[str(qd["from"])] = str(qd.get("material", ""))
	t.check(from.get("chert", "") == "chert" and from.get("limestone", "") == "flint" and from.get("granite", "") == "quartz"
		and from.get("sandstone", "") == "quartzite" and from.get("basalt", "") == "basalt" and from.get("obsidian", "") == "obsidian",
		"broken rock frees its own knapping stone (%s)" % str(from))

	# Knapped tools inherit the stone: an obsidian flake is sharper to start
	# with but wears faster than chert; quartz is worse to work.
	var q := {}
	for s in ["chert", "obsidian", "quartz", "flint"]:
		var wp := Crafting.make_workpiece(Gathering.stack_of("chert_nodule", s, "sound"), Vector3.ZERO, "stone")
		Crafting.choose(wp, "sharp_flakes")
		var out := Crafting.output_stack(wp, {}, "hammerstone", 60.0)
		var parts: Array = (out.get("state", {}) as Dictionary).get("parts", [])
		t.check(not parts.is_empty() and str((parts[0] as Dictionary)["material"]) == s, "a flake knapped from %s is %s" % [s, s])
		q[s] = float(out.get("q", 0.0))
	t.check(q["flint"] >= q["chert"] and q["chert"] > q["quartz"], "flint knaps best, quartz worst (%s)" % str(q))
	# Tools knapped from another stone are drawn in that stone.
	var knife := Quality.make_stack("stone_knife", 1, [{"material": "obsidian", "condition": "sound"}])
	var key := ItemDefs.look_id(knife)
	t.check(key == "stone_knife~obsidian" and Array(StoneLooks.split(key)) == ["stone_knife", "obsidian"], "an obsidian knife has its own look key (%s)" % key)
	t.check(ItemDefs.look_id(Quality.make_stack("stone_knife", 1)) == "stone_knife", "a chert knife keeps the plain look")
	var base_cells: Array = (VoxelItems.cells("stone_knife") as Dictionary).get("c", [])
	var obs_cells: Array = (VoxelItems.cells(key) as Dictionary).get("c", [])
	var changed := 0
	for i in mini(base_cells.size(), obs_cells.size()):
		if _rgb(base_cells[i], 3) != _rgb(obs_cells[i], 3):
			changed += 1
	if base_cells.is_empty():
		var bb: Array = VoxelItems.boxes("stone_knife")
		var ob: Array = VoxelItems.boxes(key)
		base_cells = bb
		for i in mini(bb.size(), ob.size()):
			if _rgb(bb[i], 6) != _rgb(ob[i], 6):
				changed += 1
	t.check(changed > 0 and changed < base_cells.size(),
		"the obsidian knife recolours its stone, not its handle (%d of %d)" % [changed, base_cells.size()])
	# Flint (Block, 2026-12-22: "flint textures need to be fixed"): tools knapped
	# from it go along its ramp, black glass whose ridges catch the light grey-brown
	# (Kyle asked for black the same day), not the old cold blue-grey; stones without a ramp keep their colour
	# times the chert's brightness.
	var f_dark := StoneLooks.recolour(Color8(96, 92, 94), "flint")
	var f_mid := StoneLooks.recolour(StoneLooks.CHERT_MID, "flint")
	var f_light := StoneLooks.recolour(Color8(200, 194, 196), "flint")
	t.check(f_dark.get_luminance() < f_mid.get_luminance() and f_mid.get_luminance() < f_light.get_luminance(),
		"a flint tool keeps its facets' light and shade (%s, %s, %s)" % [f_dark, f_mid, f_light])
	t.check(f_mid.r >= f_mid.b and f_light.r > f_light.b and f_mid.get_luminance() < 0.2,
		"a flint tool is black glass with grey-brown ridges, not blue-grey (%s, %s)" % [f_mid, f_light])
	var qz := StoneLooks.recolour(StoneLooks.CHERT_MID, "quartzite")
	t.check(qz.is_equal_approx(StoneLooks.stone_color("quartzite")), "a stone without a ramp keeps its plain colour (%s)" % qz)
	var fd: Dictionary = ItemDefs.by_material(Gathering.stack_of("chert_nodule", "flint", "sound"))
	var fin: Array = (fd.get("knap", {}) as Dictionary).get("inside", [[0, 0, 0]])
	t.check(int(fin[0][0]) >= int(fin[0][2]) and int(fin[0][1]) < 60, "a flint nodule's broken face is near-black, not blue-grey (%s)" % str(fin[0]))
	# Chert and flint look different (Block, 2026-12-22: "chert stone and flint
	# need different models"): chert is a flat block out of its bed with a tan
	# skin and warm grey-brown inside; flint a round nodule in a cream rind.
	var cd: Dictionary = ItemDefs.by_material(Gathering.stack_of("chert_nodule", "chert", "sound"))
	var crd: Array = (cd.get("knap", {}) as Dictionary).get("rind", [[255, 255, 255]])
	var frd: Array = (fd.get("knap", {}) as Dictionary).get("rind", [[0, 0, 0]])
	t.check(int(crd[0][0]) - int(crd[0][2]) >= 30 and int(crd[0][0]) < int(frd[0][0]) - 40,
		"a chert stone's skin is tan, not flint's cream rind (%s vs %s)" % [str(crd[0]), str(frd[0])])
	var cin: Array = (cd.get("knap", {}) as Dictionary).get("inside", [[0, 0, 0]])
	t.check(int(cin[0][0]) > int(cin[0][2]) + 20, "chert is warm grey-brown inside like its tools (%s)" % str(cin[0]))
	var ext_c := _extent(VoxelItems.boxes("chert_nodule"))
	var ext_f := _extent(VoxelItems.boxes("flint_nodule"))
	t.check(ext_c.y / maxf(ext_c.x, ext_c.z) < 0.5 and ext_c.y < ext_f.y,
		"a chert stone is a flat block, lower than a flint nodule (%s vs %s)" % [str(ext_c), str(ext_f)])
	t.check(VoxelItems.boxes("chert_core") != VoxelItems.boxes("flint_core"), "chert and flint cores have their own models")
	t.check(BlockTextures.icon(key) != null, "the obsidian knife has an icon")

	# Heat-treating suits only fine-grained stone (fire.json).
	var ht: Array = (GameData.fire_cfg().get("heat_treat", {}) as Dictionary).get("materials", [])
	t.check("flint" in ht and "quartzite" in ht and not ("quartz" in ht) and not ("obsidian" in ht), "only chert, flint and quartzite heat-treat (%s)" % str(ht))
	if site != Vector3i(-1, -1, -1):
		t.authority.survival_frozen = true
		t._clear_inv()
		var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
		t._stand(at + Vector3(0, 0, -1.0))
		var f := Fires.make_fire(at)
		f["stage"] = "out"
		var fid: int = t.entities.add(f, true)
		t._give_raw("chert_nodule", "quartz", "sound", 1)
		t._select("chert_nodule")
		var r: Dictionary = t.authority.request_place(1, "", {"kind": "entity", "id": fid})
		t.check(r.get("action", "") != "bury" and HeatTreating.buried(t.entities.get_entity(fid)).is_empty(), "a quartz lump isn't buried to heat-treat")
		t._clear_inv()
		t._give_raw("chert_nodule", "flint", "sound", 1)
		t._select("chert_nodule")
		r = t.authority.request_place(1, "", {"kind": "entity", "id": fid})
		t.check(r.get("action", "") == "bury", "a flint nodule is buried to heat-treat")
		t.entities.remove(fid)
		t._clear_inv()
		t.authority.survival_frozen = false

	# Volcanic fields: never in the start's region, exactly one in the rest
	# of the first map, with basalt under the ground and obsidian round the vent.
	var sd: int = t.world.world_seed
	t.check(Geology.vent_of(0, 0, sd).is_empty(), "the start's region has no volcanic field")
	var vents := []
	for c in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		if not Geology.vent_of(c.x, c.y, sd).is_empty():
			vents.append(c)
	t.check(vents.size() == 1, "one region of the first map has a volcanic field (%s)" % str(vents))
	if vents.size() == 1:
		var v := Geology.vent_of(vents[0].x, vents[0].y, sd)
		var strata: FastNoiseLite = Geology.noises(sd)[0]
		var vx := floori(v[0])
		var vz := floori(v[1])
		t.check(Geology.volcanic(vx, vz, sd, strata) > 0.9 and Geology.volcanic(vx + int(v[2] * 2.0), vz, sd, strata) == 0.0,
			"the field is strongest at its vent and ends within its radius")
		var ids := Geology.ids()
		var col := Vector4(0.0, 0.0, 1.0, 0.0)
		var obs := 0
		var bas := 0
		for k in 60:
			var b := Geology.rock(vx + k, 40, vz, sd, col, ids, 41)
			if b == ids[4]:
				obs += 1
			elif b == ids[3]:
				bas += 1
		t.check(obs > 0 and bas > 0 and obs + bas == 60, "near the vent the rock under the ground is basalt with obsidian (%d basalt, %d obsidian)" % [bas, obs])
		t.check(Geology.rock(vx, 10, vz, sd, Vector4(30.0, 0.0, 1.0, 0.0), ids, 41) != ids[3], "deep down the field's rock is the old beds again")
		var edge := Vector4(30.0, 0.0, 0.2, 0.0)
		var eo := 0
		for k in 60:
			if Geology.rock(vx + k, 40, vz, sd, edge, ids, 41) == ids[4]:
				eo += 1
		t.check(eo == 0, "no obsidian at the field's edge")
		# The voxel bank stones: the old chert share is now chert, flint, quartzite and quartz.
		var seen := {}
		for k in 200:
			seen[GenPlacement.bank_stone(t.world.gen, k, 55, 1, 0, 0)] = true
		t.check(seen.has("chert") and seen.has("flint") and seen.has("quartzite") and seen.has("quartz"), "river banks hold chert, flint, quartzite and quartz (%s)" % str(seen.keys()))
	# The new rock has its blocks, rubble and half blocks.
	for b in ["basalt", "obsidian", "basalt_rubble", "obsidian_rubble", "basalt_half", "obsidian_half"]:
		t.check(BlockRegistry.id(b) > 0 and BlockRegistry.id(b) < BlockRegistry.IDENTITY_MAX, "%s is a block the generator can write" % b)


static func _extent(boxes: Array) -> Vector3:
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for b in boxes:
		var bb: Array = b
		lo = lo.min(Vector3(float(bb[0]), float(bb[1]), float(bb[2])))
		hi = hi.max(Vector3(float(bb[3]), float(bb[4]), float(bb[5])))
	return hi - lo
