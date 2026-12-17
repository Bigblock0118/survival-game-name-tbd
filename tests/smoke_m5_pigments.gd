extends RefCounted
## Smoke checks for the M5 leftovers, pigments and painting (Block chose
## painted marks on surfaces, 2026-12-17): charcoal from a cold fire pit,
## paint from ground pigment and fat, marks daubed on block faces (kept in
## per-block data, gone with the block) and drawn by PaintViews. Own file;
## run from smoke_test.gd with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- M5 pigments and painting")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the painting tests")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()

	# Data and art.
	for item in ["charcoal", "charcoal_powder", "red_paint", "black_paint"]:
		t.check(GameData.items().has(item) and BlockTextures.icon(item) != null, "%s exists with an icon" % item)
	t.check(str(GameData.item("charcoal").get("grinds_into", "")) == "charcoal_powder", "charcoal grinds into powder in the mortar")
	t.check(GameData.recipes().has("red_paint") and GameData.recipes().has("black_paint"), "red ochre and charcoal paint have recipes")
	t.check(ResourceLoader.exists(PaintViews.ATLAS), "the painted-mark atlas exists")

	# Burning wood leaves charcoal; E on the cold pit picks it out.
	var fe := {"char": 0.0, "ash": 0.0, "burn_h": 0.0, "heat_v": 0.0}
	Fires._burn(fe, {"item": "billet", "material": "oak", "condition": "seasoned"})
	t.check(float(fe["char"]) > 0.0, "a burned piece of raw timber leaves some charcoal (%.2f)" % float(fe["char"]))
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z - 1.0))
	var fid: int = t.entities.add({"type": "fire", "pos": Vector3(site.x + 0.5, site.y + 1, site.z + 0.5), "stage": "out", "stage_h": 0.0,
		"lay": [], "tinder": {}, "cook": [], "burn_h": 0.0, "heat_v": 0.0, "ash": 0.2, "char": 2.4, "drill": 0})
	var r := a.request_interact(1, {"kind": "entity", "id": fid})
	t.check(r.get("action", "") == "take_charcoal" and a.count_item(1, "charcoal") == 2, "E on a cold fire pit picks out 2 pieces of charcoal (%s)" % r.get("reason", r.get("action", "")))
	t.entities.remove(fid)

	# Paint a mark on the top face of the ground.
	t._clear_inv()
	a.give(1, "red_paint", 2)
	t._select("red_paint")
	var top: Dictionary = t._top_target(site)
	t.check(RightClick.sends(a, 1, "red_paint", top), "a right-click with paint at a block is sent to the authority")
	var pt := top.duplicate()
	pt["mark"] = "deer"
	r = a.request_place(1, "", pt)
	var marks := Paint.marks_at(a, site)
	t.check(r.get("action", "") == "paint" and marks.has(2) and str(marks[2][0]) == "deer" and str(marks[2][1]) == "red",
		"red paint daubs a deer on the block's top face (%s)" % r.get("reason", ""))
	t.check(a.count_item(1, "red_paint") == 1, "painting uses one daub of paint")
	var under := {"kind": "voxel", "micro": Vector3i(site.x * 2, site.y * 2, site.z * 2), "normal": Vector3i(0, -1, 0)}
	r = a.request_place(1, "", under)
	t.check(not r.get("ok", false), "a face covered by another block can't be painted")
	t.check(Paint.next_mark("sun") == "hand" and Paint.MARKS.size() == 6, "C cycles the six marks")

	# PaintViews draws it.
	var pv := PaintViews.new()
	pv.setup(w)
	pv.scan(Vector3(site) + Vector3(0.5, 1, 0.5))
	t.check(pv.mesh_count() == 1, "PaintViews builds a mesh for the painted chunk")
	pv.free()

	# The mark goes with the block.
	var m0 := w.get_block(site.x, site.y, site.z)
	w.set_block(site.x, site.y, site.z, VoxelDefs.AIR)
	w.set_block(site.x, site.y, site.z, m0)
	t.check(Paint.marks_at(a, site).is_empty(), "a mark goes when its block is dug out")

	t._clear_inv()
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false
