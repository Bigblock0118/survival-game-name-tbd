extends RefCounted
## Items on the ground (asked for by Block, 2026-12-19: "a lot of items are
## either hard to see or still need texture when placed on the ground"):
## every item has a ground model; the last 62 (copper, mining, fireclay,
## cloth and spinning pieces, the travois and sledge) are voxel models like
## their icons; small things are drawn larger on the ground (GroundLook);
## cut grass is paler than the turf; tall grass where something lies is
## drawn pressed flat. Own file so parallel branches don't collide in
## smoke_test.gd.

const NEW := ["adze_mould", "antler_pick", "axe_mould", "cast_adze_head", "cast_axe_head", "cast_chisel", "cast_hoe_blade",
	"cast_knife_blade", "cast_pick_head", "cast_tong_jaws", "chisel_mould", "cloth", "cloth_blanket", "cloth_cloak", "cloth_leggings",
	"cloth_pouch", "cloth_sack", "cloth_tunic", "copper_adze", "copper_awl", "copper_axe", "copper_bead", "copper_blade", "copper_cake",
	"copper_chisel", "copper_fishhook", "copper_hoe", "copper_hook_line", "copper_knife", "copper_pick", "copper_tongs", "crucible",
	"drop_spindle", "fireclay_brick", "fireclay_pot", "furnace_lining", "furnace_shaft", "hoe_mould", "knife_mould", "leather_bellows",
	"pick_mould", "plank_sluice", "stone_maul", "thread", "tong_jaws_mould", "tuyere", "unfired_adze_mould", "unfired_axe_mould",
	"unfired_chisel_mould", "unfired_crucible", "unfired_fireclay_brick", "unfired_fireclay_pot", "unfired_furnace_lining",
	"unfired_furnace_shaft", "unfired_hoe_mould", "unfired_knife_mould", "unfired_pick_mould", "unfired_tong_jaws_mould",
	"unfired_tuyere", "warp_loom"]


static func run(t) -> void:
	print("-- Ground items: models for every item, small things drawn larger, grass pressed flat")
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	t.get_root().add_child(ents)
	t.get_root().add_child(views)
	# Every item has a model to lie on the ground as.
	var none: Array[String] = []
	for id in GameData.items():
		if views._model_pair({"type": "item", "item": id}).is_empty():
			none.append(id)
	t.check(none.is_empty(), "every item has a ground model, not just a plain shape (%s)" % ", ".join(none))
	# The 60 that had none are voxel box models in their icon colours,
	# standing centred on the ground; tools lie flat.
	var bad: Array[String] = []
	for id in NEW:
		var m := VoxelItems.mesh(id)
		if m == null or not VoxelItems.has_model(id) or VoxelItems.is_voxelized(id):
			bad.append(id + " (no box model)")
			continue
		var b := m.get_aabb()
		if b.position.y < -0.001 or absf(b.get_center().x) > 0.02 or absf(b.get_center().z) > 0.02:
			bad.append(id + " (not centred on the ground)")
		if m.get_surface_count() < 2 and not id in ["copper_bead"]:
			bad.append(id + " (one colour)")
	t.check(NEW.size() == 60 and bad.is_empty(), "60 copper, mining, fireclay and cloth items lie as voxel models in their colours (%s)" % ", ".join(bad))
	for id in ["copper_axe", "copper_pick", "antler_pick", "stone_maul", "copper_knife", "drop_spindle", "cloth_tunic"]:
		var s := VoxelItems.mesh(id).get_aabb().size
		t.check(s.y < maxf(s.x, s.z) * 0.6, "a %s lies flat on the ground (%.2f high, %.2f long)" % [id, s.y, maxf(s.x, s.z)])
	t.check(views._model_pair({"type": "item", "item": "travois"})[0] == VoxelItems.PATH + "hauler.travois"
		and views._model_pair({"type": "item", "item": "plank_sledge"})[0] == VoxelItems.PATH + "hauler.wooden_sled"
		and VoxelItems.mesh("hauler.travois") != null, "a travois or sledge set down as an item is its voxel hauler model")
	# Small things are drawn larger on the ground, big things life size.
	t.check(is_equal_approx(GroundLook.scale_for(0.05), GroundLook.BOOST) and GroundLook.scale_for(1.2) == 1.0
		and GroundLook.scale_for(0.25) > GroundLook.scale_for(0.4) and GroundLook.scale_for(0.4) > 1.0,
		"small things are drawn up to %.1fx on the ground, easing to life size at %.1f m" % [GroundLook.BOOST, GroundLook.NONE_ABOVE_M])
	var flake := ents.add({"type": "item", "item": "chert_flake", "count": 1, "pos": Vector3(0.5, 0, 0.5), "q": 50.0}, false)
	var beam := ents.add({"type": "item", "item": "hewn_beam", "count": 1, "pos": Vector3(2.5, 0, 0.5), "q": 50.0}, false)
	var fe := ents.get_entity(flake)
	var be := ents.get_entity(beam)
	var bpair := views._model_pair(be)
	views._model_mmi(bpair[0])   # a pack model is sized once its mesh is built
	var fs := views._scatter_model_xf(fe, views._model_pair(fe)).basis.get_scale().x
	var ps := views._scatter_model_xf(be, bpair).basis.get_scale().x
	t.check(fs > 1.4 and absf(ps - 1.0) < 0.01, "a chert flake is drawn %.2fx on the ground, a hewn beam life size (%.2fx)" % [fs, ps])
	ents.remove(flake)
	ents.remove(beam)
	views.queue_free()
	ents.queue_free()
	# Fresh cut grass is paler than the turf it lies on.
	var lum := 0.0
	var n := 0
	for bx in VoxelItems.boxes("cut_grass"):
		var c := Color8(int(bx[6]), int(bx[7]), int(bx[8]))
		lum += c.get_luminance()
		n += 1
	var turf := Color8(90, 102, 56).get_luminance()
	t.check(n > 0 and lum / n > turf * 1.6, "cut grass (%.2f) is much paler than the grass it lies on (%.2f)" % [lum / maxf(n, 1), turf])
	_pressed_grass(t)


## A stand of tall grass with an item lying on it is drawn pressed flat.
static func _pressed_grass(t) -> void:
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var spot := Vector3i(-1, -1, -1)
	for z in range(100, 260, 3):
		for x in range(100, 260, 3):
			if not w.in_map_column(floori(float(x) / VoxelDefs.CHUNK), floori(float(z) / VoxelDefs.CHUNK)):
				continue
			var y := TallGrass.stand_y(w, x, z)
			if y >= 0 and TallGrass.growth(a.grass, x, z, a.clock.hours) >= 1.0:
				spot = Vector3i(x, y, z)
				break
		if spot.x >= 0:
			break
	if spot.x < 0:
		t.check(false, "found a stand of tall grass to drop something on")
		return
	var follow := Node3D.new()
	t.get_root().add_child(follow)
	follow.position = Vector3(spot.x, spot.y + 1, spot.z)
	var view := TallGrassView.new()
	t.get_root().add_child(view)
	view.setup(w, a, follow)
	var cc := Vector2i(floori(float(spot.x) / VoxelDefs.CHUNK), floori(float(spot.z) / VoxelDefs.CHUNK))
	view._job = {"cc": cc, "z": 0, "stands": [], "sig": view._signature(cc)}
	while not view._scan_rows(Time.get_ticks_usec()):
		pass
	view._draw(cc)
	var stand: Array = []
	for s in view._cols[cc]["stands"]:
		if int(s[0]) == spot.x and int(s[2]) == spot.z:
			stand = s
	var before := _stand_height(view, cc, stand)
	var base := TallGrass.stand_base(w, spot.x, spot.y, spot.z)
	var id := a._spawn_item(Quality.make_stack("bone"), Vector3(spot.x + 0.5, base, spot.z + 0.5))
	t.check(int(view._cols[cc]["isig"]) != view._item_sig(cc), "dropping something in tall grass is noticed by the grass view")
	view._draw(cc)
	var after := _stand_height(view, cc, stand)
	t.check(before > 0.0 and after > 0.0 and after < before * 0.3,
		"tall grass where a bone lies is drawn pressed flat (%.2f, was %.2f high)" % [after, before])
	a.entities.remove(id)
	view._draw(cc)
	t.check(int(view._cols[cc]["isig"]) == view._item_sig(cc) and absf(_stand_height(view, cc, stand) - before) < 0.001,
		"picked up again, the stand stands back up")
	view.queue_free()
	follow.queue_free()


## The height scale stand is drawn at with what lies in its column now.
static func _stand_height(view: TallGrassView, cc: Vector2i, stand: Array) -> float:
	if stand.is_empty():
		return -1.0
	var inst := view._stand_instance(stand, 1.0, view._pressed(view._items_in(cc)), float(TallGrass.cfg()["height_m"]),
		TallGrass.cfg().get("models", [{"height": 1.0}]))
	return (inst[1] as Transform3D).basis.get_scale().y
