extends RefCounted
## Smoke checks for Block's 2026-12-18 art fixes: items whose voxel icon has
## no model lie in the world as the same box model (VoxelItems), and young
## animals have their own look instead of a shrunk adult's (no tusks on a
## piglet, no horns on a lamb, no drake plumage on a duckling). Own file; run
## from smoke_test.gd with `t` = the smoke test.


static func _has_named(n: Node, part: String) -> bool:
	return n.find_child(part, true, false) != null


static func _count_mats(n: Node, colour: Color) -> int:
	# Parts drawn in surface.pix tinted to this colour (AnimalModels._part).
	var want := colour * (AnimalModels.SEEN / AnimalModels.PIX_MEAN)
	var k := 0
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var m := (c as MeshInstance3D).material_override as ShaderMaterial
		if m == null:
			continue
		var tint: Color = m.get_shader_parameter("tint")
		if tint.is_equal_approx(Color(want.r, want.g, want.b, 1.0)):
			k += 1
	return k


static func run(t) -> void:
	print("-- voxel ground items and young animals")
	var bad: Array[String] = []
	var ids := VoxelItems.ids()
	var boxed := 0
	for id in ids:
		var cells := VoxelItems.is_voxelized(id)
		if not cells and not GameData.items().has(id):
			bad.append(id + " (no such item)")
			continue
		var m := VoxelItems.mesh(id)
		if m == null or m.get_surface_count() == 0:
			bad.append(id)
			continue
		if cells:
			continue  # voxelized pack models keep the pack model's own frame (and its "lie")
		boxed += 1
		var b := m.get_aabb()
		if b.position.y < -0.001 or b.size.y <= 0.0 or absf(b.get_center().x) > 0.02 or absf(b.get_center().z) > 0.02:
			bad.append(id + " (not standing centred on the ground)")
	t.check(boxed >= 53 and bad.is_empty(), "%d voxel-icon items have their box model, centred on the ground (%s)" % [boxed, ", ".join(bad)])
	var want := ["clay_lamp", "pot_lid", "water_jar", "spindle_whorl", "loom_weight", "clay_tube_hive", "kid", "lamb",
		"goat_hide", "sheepskin", "raw_wool", "manure", "compost", "compost_bin", "green_paint", "red_water_paint",
		"malachite_powder", "shale_slab", "grass_rain_cape", "tool_rack", "log_pail", "dugout_trough",
		"clay_pot", "clay_bowl", "storage_jar", "unfired_jar", "potsherd", "grog", "bark_box", "bark_container",
		"map_stone", "map_bark", "map_slab", "map_bound", "cattail_root", "cattail_root_roasted", "cattail_root_boiled"]
	var missing: Array[String] = []
	for id in want:
		if not VoxelItems.has_model(id):
			missing.append(id)
	t.check(missing.is_empty(), "pottery, hides, husbandry, paints, capes, racks and woodwork lie as their voxel models (%s)" % ", ".join(missing))
	# Item sheets 07-10, 12-14 and 17 (Block's manifest), hand-built in his
	# sheet 12 style: every item has its voxel ground model.
	var sheets := ["gosling", "fish_trap", "fishing_net", "pit_cover", "gorge_line", "spear_point", "bone_splinter", "bow_stave", "unstrung_bow", "bowstring",
		"arrowhead", "birch_tar", "hare_pelt", "hare_pelt_scraped", "hare_pelt_brained", "cattail_flatbread", "cattail_gruel", "acorn_flatbread", "acorn_gruel", "rotten_food",
		"pole", "withies", "snare", "deadfall", "box_trap", "live_hare", "live_grouse", "piglet", "wolf_pup", "duckling",
		"fish_cooked", "fish_boiled", "meat_raw", "meat_cooked", "meat_boiled", "acorns", "acorn_meal", "fish_dried", "meat_dried", "fish_smoked",
		"meat_smoked", "cattail_root_dried", "nettle_tops_dried", "acorn_grits", "cattail_flour", "ramps", "ramps_boiled", "nettle_tops", "nettle_tops_boiled", "mullein_leaves",
		"yarrow_leaves", "plantain_leaves", "willow_bark", "willow_tea", "moss_dressing", "resin_salve", "mullein_stalk", "dandelion_greens", "dandelion_greens_boiled", "fish_raw",
		"stone_axe_head", "stone_adze_head", "ground_axe_head", "ground_adze_head", "haft", "cordage", "spruce_root", "root_lashing", "sandstone_slab", "mortar_stone",
		"drying_rack", "wooden_bowl", "bark_bowl", "unfired_pot", "unfired_bowl", "smouldering_amadou", "wood_ash", "bark_tub", "firewood", "kindling",
		"wood_scraps", "chert_nodule", "chert_core", "nettle_stalks", "reeds", "rushes", "sphagnum", "cut_grass", "birch_bark", "tinder_bundle",
		"sap_spout", "birch_syrup", "spruce_pitch", "ochre_pitch", "red_ochre", "ochre_powder", "malachite_grains", "native_copper", "panning_dish", "charcoal",
		"charcoal_powder", "red_paint", "black_paint", "horse_hoof_fungus", "amadou", "dirt", "sand", "gravel", "clay", "granite_rubble",
		"limestone_rubble", "sandstone_rubble", "shale_rubble", "copper_ore", "chert", "sod_block", "dirt_block", "hafted_ground_axe", "hafted_stone_adze", "bark_basket"]
	var no_sheet: Array[String] = []
	for id in sheets:
		if not VoxelItems.has_model(id) or not GameData.items().has(id):
			no_sheet.append(id)
	t.check(sheets.size() == 120 and no_sheet.is_empty(), "the 120 items of sheets 07-10, 12-14 and 17 lie as their voxel models (%s)" % ", ".join(no_sheet))
	# Item sheets 01-06 and the foraged-food and farming packs, rebuilt from
	# their smooth pack models in Block's voxel style (2026-12-18): box models
	# on the ground, cells in the pack frame for the held ones.
	var packs := [
		"log_hive", "bark_hive", "honeyed_meat", "honeyed_fish", "honey_flatbread", "propolis", "hide_pit_liner", "fur_cloak", "foot_wraps",
		"fur_mitts", "leather_tunic", "leather_leggings", "moccasins", "fur_hat", "feathers", "sinew", "bone", "animal_fat", "bone_marrow",
		"tallow", "beaver_pelt", "beaver_pelt_scraped", "beaver_pelt_brained", "beaver_fur", "beaver_rawhide", "fox_pelt", "fox_pelt_scraped",
		"fox_pelt_brained", "fox_fur", "fox_rawhide", "red_deer_hide", "red_deer_hide_scraped", "red_deer_hide_bare", "red_deer_rawhide",
		"roe_deer_hide", "roe_deer_hide_scraped", "roe_deer_hide_bare", "roe_deer_rawhide", "boar_hide", "boar_hide_scraped", "boar_hide_bare",
		"boar_rawhide", "antler", "antler_tine", "barbed_point", "boar_tusk", "fish_skin", "hooves", "hide_scraps", "hide_glue", "bladder",
		"stomach", "bladder_flask", "paunch_bag", "beaver_incisor", "down_bedroll", "castoreum", "down", "rotten_hide", "brains", "rawhide_bag",
		"hare_fur", "hare_rawhide", "wolf_pelt", "wolf_pelt_scraped", "wolf_hide_bare", "wolf_pelt_brained", "wolf_fur", "wolf_rawhide",
		"hide_brained", "cord_belt", "leather_belt", "bark_pouch", "grass_pouch", "leather_pouch", "leather", "beeswax", "beetle_grubs",
		"beetle_grubs_roasted", "bird_egg", "bird_egg_boiled", "bird_egg_roasted", "crayfish_boiled", "crayfish_cooked", "crayfish_raw",
		"honeycomb", "mussels_boiled", "mussels_cooked", "mussels_raw", "snails_boiled", "snails_cooked", "snails_raw", "barley_ears",
		"barley_grain", "dandelion_seed", "einkorn_ears", "einkorn_grain", "grain_flatbread", "grain_flour", "grain_gruel", "nettle_seed"]
	var still_smooth: Array[String] = []
	for id in packs:
		if not VoxelItems.has_model(id) or VoxelItems.is_voxelized(id) or not GameData.items().has(id):
			still_smooth.append(id)
	var held_ids := ["mullein_torch", "pitch_torch", "tallow_torch", "bark_torch", "fat_lamp", "incisor_chisel", "wooden_hoe"]
	for id in held_ids:
		if not VoxelItems.is_voxelized(id) or str(BlockTextures.model("held." + id)["near"][0]) != VoxelItems.PATH + id:
			still_smooth.append(id + " (held)")
	t.check(packs.size() == 101 and still_smooth.is_empty(), "the 101 ground and 7 held smooth pack items (sheets 01-06, foraged food, farming) are voxel models (%s)" % ", ".join(still_smooth))
	var torch := HeldModels.build("pitch_torch", func(_l: Array) -> Material: return StandardMaterial3D.new())
	t.check(torch != null and torch.find_child("voxel_pitch_torch", true, false) != null and torch.find_child("flame_at", true, false) != null,
		"a held pitch torch is its voxel model, with its flame at the top")
	var lamp := HeldModels.build("fat_lamp", func(_l: Array) -> Material: return StandardMaterial3D.new())
	t.check(lamp != null and lamp.find_child("voxel_fat_lamp", true, false) != null and VoxelItems.lie("fat_lamp") < 0.0,
		"a held fat lamp is its voxel model, and it sits upright on the ground")
	for n in [torch, lamp]:
		if n != null:
			n.free()
	# A ground item near the camera draws through the voxel model.
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	t.get_root().add_child(ents)
	t.get_root().add_child(views)
	var iid := ents.add({"type": "item", "item": "clay_lamp", "count": 1, "pos": Vector3(0.5, 0, 0.5), "q": 50.0}, false)
	views._focus = Vector3(0.5, 0, 0.5)
	t.check(views._model_path(ents.get_entity(iid), Vector3(0.5, 0, 0.5)) == VoxelItems.PATH + "clay_lamp",
		"a clay lamp on the ground near the camera is drawn as its voxel model")
	# A box model is built lying down: the pack's "lie" (made standing) isn't
	# applied to it again, so a cloak lies flat; a placed hive is its voxel model.
	var cloak := ents.add({"type": "item", "item": "fur_cloak", "count": 1, "pos": Vector3(2.5, 0, 0.5), "q": 50.0}, false)
	t.check(views._model_path(ents.get_entity(cloak), Vector3(2.5, 0, 0.5)) == VoxelItems.PATH + "fur_cloak"
		and VoxelItems.mesh("fur_cloak").get_aabb().size.y < 0.15, "a fur cloak on the ground is its voxel model, folded flat")
	var hive_root := Node3D.new()
	var hive_mi := MeshInstance3D.new()
	hive_mi.mesh = BoxMesh.new()
	t.check(views._pack_hive({"stack": Quality.make_stack("log_hive"), "bees": true}, hive_root, hive_mi) and hive_mi.mesh == null
		and hive_root.find_child("Voxel_log_hive", true, false) != null, "a placed log hive is drawn as its voxel model")
	hive_root.free()
	hive_mi.free()
	# Pack tools are hand-built voxel models in the hand and lying flat on the
	# ground (question 580, Block chose hand-built tools first).
	var knife := ents.add({"type": "item", "item": "stone_knife", "count": 1, "pos": Vector3(0.5, 0, 0.5), "q": 50.0}, false)
	t.check(views._model_path(ents.get_entity(knife), Vector3(0.5, 0, 0.5)) == VoxelItems.PATH + "stone_knife",
		"a stone knife on the ground near the camera is drawn as its voxel stand-in")
	var no_vox: Array[String] = []
	for tid in HeldModels.PACK:
		if not VoxelItems.is_voxelized(String(tid)) or VoxelItems.lie(String(tid)) <= 0.0:
			no_vox.append(String(tid))
	t.check(no_vox.is_empty(), "every pack tool has a hand-built voxel model that lies flat on the ground (%s)" % ", ".join(no_vox))
	var held := HeldModels.build("stone_knife", func(_l: Array) -> Material: return StandardMaterial3D.new())
	t.check(held != null and held.find_child("voxel_stone_knife", true, false) != null,
		"a held stone knife is its hand-built voxel model")
	for n in [held]:
		if n != null:
			n.free()
	# The spinning, weaving and cloth items lie as voxel models too, built
	# lying, centred on the ground (Kyle, 2026-12-19: no plain shapes left).
	var cloth_bad: Array[String] = []
	for id in ["drop_spindle", "thread", "cloth", "cloth_blanket", "cloth_tunic", "cloth_leggings", "cloth_cloak",
			"cloth_sack", "cloth_pouch", "warp_loom"]:
		var cm := VoxelItems.mesh(id) if VoxelItems.has_model(id) else null
		if cm == null or not GameData.items().has(id) or VoxelItems.lie(id) >= 0.0:
			cloth_bad.append(id)
			continue
		var cb := cm.get_aabb()
		if absf(cb.position.y) > 0.001 or absf(cb.get_center().x) > 0.03 or absf(cb.get_center().z) > 0.03:
			cloth_bad.append(id + " (not lying centred on the ground)")
	var cloak_id := ents.add({"type": "item", "item": "cloth_cloak", "count": 1, "pos": Vector3(4.5, 0, 0.5), "q": 50.0}, false)
	if views._model_path(ents.get_entity(cloak_id), Vector3(4.5, 0, 0.5)) != VoxelItems.PATH + "cloth_cloak":
		cloth_bad.append("cloth_cloak (not drawn as its model)")
	t.check(cloth_bad.is_empty(), "spinning, weaving and cloth items lie as their voxel models (%s)" % ", ".join(cloth_bad))
	# A travois or sledge dropped as an item is its voxel hauler model, not a plain rod or box.
	var hauler_bad: Array[String] = []
	for hp in [["travois", "hauler.travois"], ["plank_sledge", "hauler.wooden_sled"]]:
		var hid2 := ents.add({"type": "item", "item": hp[0], "count": 1, "pos": Vector3(6.5, 0, 0.5), "q": 50.0}, false)
		if views._model_path(ents.get_entity(hid2), Vector3(6.5, 0, 0.5)) != VoxelItems.PATH + hp[1] or VoxelItems.mesh(hp[1]) == null:
			hauler_bad.append(hp[0])
	t.check(hauler_bad.is_empty(), "a travois or plank sledge lying as an item is its voxel hauler model (%s)" % ", ".join(hauler_bad))
	# The last smooth held models (ground axe and adze, panning dish) are voxel
	# cells, the head up and the grip at the hand.
	var held_bad: Array[String] = []
	for hid in ["hafted_ground_axe", "hafted_stone_adze", "panning_dish"]:
		var hn := HeldModels.build(hid, func(_l: Array) -> Material: return StandardMaterial3D.new())
		if hn == null or hn.find_child("voxel_held_" + hid, true, false) == null:
			held_bad.append(hid)
		elif hid != "panning_dish":
			var hb := VoxelItems.mesh("held." + hid).get_aabb()
			if hb.size.y < 0.4 or hb.position.y > 0.0 or hb.end.y < 0.3:
				held_bad.append(hid + " (not standing with its grip at the hand)")
		if hn != null:
			hn.free()
	t.check(held_bad.is_empty(), "held ground axe, adze and panning dish are voxel models (%s)" % ", ".join(held_bad))
	# The rack lies on its back; the icon's spear would reach past the posts'
	# ends, so the empty frame is wider than it is long.
	var rack_long := 0.0
	var rack_wide := 0.0
	for b in VoxelItems.boxes("tool_rack"):
		rack_long = maxf(rack_long, float(b[5]) * 2.0)
		rack_wide = maxf(rack_wide, float(b[3]) * 2.0)
	t.check(rack_long > 0.0 and rack_long < rack_wide,
		"a tool rack on the ground is an empty frame: tools are drawn only when placed on it (%.2f m long, %.2f m wide)" % [rack_long, rack_wide])
	views.queue_free()
	ents.queue_free()
	# Young animals.
	var adult_boar := AnimalModels.build({"type": "animal", "species": "boar"})
	var piglet := AnimalModels.build({"type": "animal", "species": "boar", "young": true})
	var tusks_a := _count_mats(adult_boar, AnimalModels.TUSK)
	var tusks_p := _count_mats(piglet, AnimalModels.TUSK)
	t.check(tusks_a == 2 and tusks_p == 0 and _count_mats(piglet, Color(0.78, 0.64, 0.44)) >= 6,
		"a piglet has stripes and no tusks (adult tusks %d, piglet %d)" % [tusks_a, tusks_p])
	var ram := AnimalModels.build({"type": "animal", "species": "sheep"})
	var lamb := AnimalModels.build({"type": "animal", "species": "sheep", "young": true})
	var kid := AnimalModels.build({"type": "animal", "species": "goat", "young": true})
	t.check(_has_named(ram, "Horn") and not _has_named(lamb, "Horn") and not _has_named(kid, "Horn"),
		"lambs and kids have no horns (a kid shows only buds)")
	var drake := AnimalModels.build({"type": "animal", "species": "duck"})
	var duckling := AnimalModels.build({"type": "animal", "species": "duck", "young": true})
	var green: Color = AnimalModels.LOOK["duck"]["head"]
	t.check(_count_mats(drake, green) >= 2 and _count_mats(duckling, green) == 0 and duckling.find_child("Head", true, false) != null,
		"a duckling is down-covered with no drake's green head")
	var gosling := AnimalModels.build({"type": "animal", "species": "goose", "young": true})
	var pup := AnimalModels.build({"type": "animal", "species": "wolf", "young": true})
	var pup_head := pup.find_child("Head", true, false) as Node3D
	t.check(gosling != null and gosling.find_child("Leg", true, false) != null and pup_head != null and pup_head.scale.x > 1.2,
		"goslings and wolf pups have their young look (big head)")
	var dead_young := AnimalModels.build({"type": "carcass", "species": "boar", "young": true})
	t.check(_count_mats(dead_young, AnimalModels.TUSK) == 2, "a carcass keeps the adult look")
	for n in [adult_boar, piglet, ram, lamb, kid, drake, duckling, gosling, pup, dead_young]:
		(n as Node).free()
