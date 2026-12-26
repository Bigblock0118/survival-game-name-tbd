extends RefCounted
## Smoke checks for putting sand, dirt and whole blocks into water (Kyle,
## 2026-12-24: "cant place sand in the water"): aimed at the water, a loose
## cell sinks to the bed and a whole block sinks as far as the water goes,
## each putting the water out of its way; aimed at the bed through water the
## tide has left (a voxel target whose open side is water) works too. Own file
## so parallel branches don't collide in smoke_test.gd; run from there with
## `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Placing into water: sand and blocks sink to the bed")
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for placing into water")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var w := a.world
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	# Two pools, 2 m deep, side by side, on a stone bed.
	var cols := [Vector2i(site.x, site.z), Vector2i(site.x + 1, site.z)]
	var was := {}
	for col in cols:
		for y in range(site.y - 2, site.y + 3):
			was[Vector3i(col.x, y, col.y)] = w.get_block(col.x, y, col.y)
		w.set_block(col.x, site.y - 2, col.y, VoxelDefs.GRANITE)
		w.set_block(col.x, site.y - 1, col.y, VoxelDefs.WATER)
		w.set_block(col.x, site.y, col.y, VoxelDefs.WATER)
		w.set_block(col.x, site.y + 1, col.y, VoxelDefs.AIR)
		w.set_block(col.x, site.y + 2, col.y, VoxelDefs.AIR)
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.5))
	# Sand aimed at the water's surface sinks to the bed.
	t._clear_inv()
	a.give(1, "sand", 2)
	t._select("sand")
	var top := Vector3i(site.x * 2, site.y * 2 + 1, site.z * 2)
	var r := a.request_place(1, "", {"kind": "water", "micro": top, "normal": Vector3i(0, 1, 0)})
	var bed_cell := Vector3i(top.x, (site.y - 1) * 2, top.z)
	t.check(r.get("ok", false) and w.get_micro(bed_cell.x, bed_cell.y, bed_cell.z) == VoxelDefs.LOOSE_SAND,
		"sand aimed at water sinks through it to the bed (%s)" % r.get("reason", ""))
	t.check(w.get_micro(top.x, top.y, top.z) == VoxelDefs.WATER and w.get_micro(bed_cell.x, bed_cell.y + 1, bed_cell.z) == VoxelDefs.WATER,
		"the water above the sand stays water")
	t.check(Inventory.count_item(a.inventory(1), "sand") == 1, "placing it takes one sand")
	# Aimed at the bed through water (as where the tide has left the sea's top):
	# the open side is water, and the sand goes in.
	var bed2 := Vector3i(site.x * 2 + 2, (site.y - 2) * 2 + 1, site.z * 2)
	r = a.request_place(1, "", {"kind": "voxel", "micro": bed2, "normal": Vector3i(0, 1, 0), "material": VoxelDefs.GRANITE})
	t.check(r.get("ok", false) and w.get_micro(bed2.x, bed2.y + 1, bed2.z) == VoxelDefs.LOOSE_SAND,
		"sand aimed at the bed under water goes in on the bed (%s)" % r.get("reason", ""))
	# A whole block aimed at the water sinks as far as whole water goes.
	t._clear_inv()
	a.give(1, "dirt_block", 1)
	t._select("dirt_block")
	var top2 := Vector3i(site.x * 2 + 2, site.y * 2 + 1, site.z * 2)
	r = a.request_place(1, "", {"kind": "water", "micro": top2, "normal": Vector3i(0, 1, 0)})
	t.check(r.get("ok", false) and w.get_block(site.x + 1, site.y, site.z) == VoxelDefs.CUT_DIRT,
		"a dirt block aimed at water goes into it, down to the part-filled block below (%s)" % r.get("reason", ""))
	t._clear_inv()
	for p in was:
		w.set_block(p.x, p.y, p.z, int(was[p]))
	t._stand(saved_pos)
	a.survival_frozen = false
