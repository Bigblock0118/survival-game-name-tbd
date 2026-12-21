extends RefCounted
## Smoke checks for the M5 leftovers, ground stone axes and adzes: sandstone
## slabs on the ford gravel bars, set down as a grinding slab; axe and adze
## heads ground on it (the "sandstone" surface only); the ground axe outlasts
## the knapped one; the adze hews (the `hew` action, shared with axes). Own
## file; run from smoke_test.gd with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- M5 ground stone axes and adzes")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the ground stone tests")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()

	# Data and art.
	for item in ["sandstone_slab", "stone_adze_head", "ground_axe_head", "ground_adze_head", "hafted_ground_axe", "hafted_stone_adze"]:
		t.check(GameData.items().has(item) and BlockTextures.icon(item) != null, "%s exists with an icon" % item)
	t.check(HeldModels.has_model("hafted_ground_axe") and HeldModels.has_model("hafted_stone_adze"), "the ground axe and adze have held models")
	for rid in ["grind_axe_head", "grind_adze_head"]:
		t.check((GameData.recipes()[rid]["surfaces"] as Dictionary).keys() == ["sandstone"], "%s is worked only on a sandstone slab" % rid)
	t.check(int(GameData.item("hafted_ground_axe")["durability"]) > int(GameData.item("hafted_stone_axe")["durability"]),
		"a ground stone axe lasts longer than a knapped one")
	t.check(ToolDefs.tool_data("hafted_stone_adze").has("hew") and not ToolDefs.tool_data("hafted_stone_adze").has("chop"),
		"the adze hews but doesn't fell")
	t.check(ToolDefs.tool_data("hafted_stone_axe").has("hew") and ToolDefs.tool_data("stone_hand_axe").has("hew"), "axes still hew")
	t.check(float(ToolDefs.tool_data("hafted_stone_adze")["hew"]["speed"]) > float(ToolDefs.tool_data("hafted_stone_axe")["hew"]["speed"]),
		"the adze hews faster than an axe")
	t.check(str((GameData.recipes()["hewn_beam"]["stages"] as Array)[0]["tool"]) == "hew", "hewing a beam takes the hew action")

	# World generation lays sandstone slabs on the ford gravel bars.
	var slabs := 0
	for e in t.entities.of_type("item"):
		if str(e.get("item", "")) == "sandstone_slab":
			slabs += 1
	t.check(slabs >= 1, "sandstone slabs lie on the ford gravel bars (%d)" % slabs)

	# Set a slab down as the grinding slab.
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z - 1.0))
	a.give(1, "sandstone_slab", 1)
	t._select("sandstone_slab")
	var r := a.request_place(1, "", t._top_target(site))
	var b := site + Vector3i.UP
	t.check(GroundStone.is_slab(w.get_block(b.x, b.y, b.z)), "a sandstone slab is set down as a grinding slab (%s)" % r.get("reason", ""))
	var slab_top := {"kind": "voxel", "micro": Vector3i(b.x * 2, b.y * 2, b.z * 2), "normal": Vector3i(0, 1, 0),
		"position": Vector3(b.x + 0.5, b.y + GroundStone.SLAB_TOP, b.z + 0.5)}
	var spot := Workpieces.surface_at(a, slab_top)
	t.check(str(spot.get("surface", "")) == "sandstone", "a workpiece laid on the slab lies on sandstone (%s)" % spot.get("error", ""))

	# Grind a knapped axe head on it.
	t._clear_inv()
	a.give(1, "stone_axe_head", 1)
	a.give(1, "hammerstone", 1)
	a.give(1, "chert_flake", 1)
	t._select("stone_axe_head")
	r = a.request_place(1, "", slab_top)
	var wid: int = r.get("id", -1)
	t.check(wid >= 0 and str(t.entities.get_entity(wid).get("surface", "")) == "sandstone", "the axe head is laid on the slab (%s)" % r.get("reason", ""))
	r = a.request_craft_choose(1, wid, "grind_axe_head")
	t.check(r.get("ok", false), "grinding the axe head can be chosen on the slab (%s)" % r.get("reason", ""))
	r = t._work_with(wid, {"knap": "hammerstone"}, 80)
	t.check(r.get("completed", false) and a.count_item(1, "ground_axe_head") == 1, "chipping and grinding make a ground axe head (%s)" % r.get("reason", ""))

	# Not on the bare ground.
	t._clear_inv()
	a.give(1, "stone_adze_head", 1)
	t._select("stone_adze_head")
	var gsite := site + Vector3i(2, 0, 0)
	r = a.request_place(1, "", t._top_target(gsite))
	var gid: int = r.get("id", -1)
	r = a.request_craft_choose(1, gid, "grind_adze_head")
	t.check(not r.get("ok", false), "an adze head can't be ground on the bare ground")
	if gid >= 0:
		a.request_craft_take_back(1, gid)

	# Clean up: take the slab back down.
	w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	t._clear_inv()
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false
