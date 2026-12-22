extends RefCounted
## Smoke checks that a placed piece (a wall panel, a door, a post...) gives
## back exactly one when it comes down. Block's co-op playtest (2026-12-22):
## "panels duplicated when breaking and picking them up". A piece placed from
## a stack kept the whole stack's count (Shapes.place set a stray "n" instead
## of "count"), so taking it down gave back the whole stack again. It was the
## same alone; co-op only made it easy to see. Own file so parallel branches
## don't collide in smoke_test.gd; run from there with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Placed pieces give back one (Block's co-op playtest, 2026-12-22)")
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the placed piece checks")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	a.survival_frozen = true
	t._clear_inv()
	var b := site + Vector3i(0, 1, 0)
	for y in range(b.y, b.y + 3):
		w.set_block(b.x, y, b.z, VoxelDefs.AIR)
	t._stand(Vector3(b.x + 0.5, b.y, b.z + 2.5))

	# A wall panel placed from a stack of three, taken down, three times over.
	a.give(1, "wattle_panel", 3)
	var ok := true
	for i in 3:
		t.tick(5000)
		var r := a.request_place(1, t._addr_of("wattle_panel"), t._top_target(b - Vector3i(0, 1, 0)))
		var kept := w.get_block_data(b, Shapes.DATA_KEY)
		ok = ok and r.get("ok", false) and not kept.is_empty() and int((kept[0] as Dictionary).get("count", 0)) == 1 \
			and not (kept[0] as Dictionary).has("n") and t._have("wattle_panel") == 2
		t.tick(5000)
		r = a.request_swing(1, {"kind": "voxel", "micro": b * 2, "normal": Vector3i(0, 0, 1)})
		ok = ok and r.get("action", "") == "take_down" and t._have("wattle_panel") == 3
	t.check(ok, "a wall panel placed from a stack of 3 keeps one, and taking it down gives back one: still 3 after three rounds (%d)" % t._have("wattle_panel"))
	t._clear_inv()

	# A door is two blocks: it still gives back one.
	a.give(1, "hurdle_door", 2)
	t.tick(5000)
	var rd := a.request_place(1, t._addr_of("hurdle_door"), t._top_target(b - Vector3i(0, 1, 0)))
	t.tick(5000)
	a.request_swing(1, {"kind": "voxel", "micro": (b + Vector3i.UP) * 2, "normal": Vector3i(0, 0, 1)})
	t.check(rd.get("ok", false) and t._have("hurdle_door") == 2 and w.get_block(b.x, b.y, b.z) == VoxelDefs.AIR
		and w.get_block(b.x, b.y + 1, b.z) == VoxelDefs.AIR, "a door placed from a stack of 2 and taken down by its upper half gives back one (%d)" % t._have("hurdle_door"))
	t._clear_inv()

	# A piece placed before the fix still holds the stack's count: it comes back as one.
	a.give(1, "wattle_panel", 1)
	t.tick(5000)
	a.request_place(1, t._addr_of("wattle_panel"), t._top_target(b - Vector3i(0, 1, 0)))
	var old := Quality.make_stack("wattle_panel", 5)
	old["n"] = 1
	w.set_block_data(b, Shapes.DATA_KEY, old, t.clock.hours)
	t.tick(5000)
	a.request_swing(1, {"kind": "voxel", "micro": b * 2, "normal": Vector3i(0, 0, 1)})
	var back = Inventory.get_slot(a.inventory(1), t._addr_of("wattle_panel"))
	t.check(t._have("wattle_panel") == 1 and back != null and not (back as Dictionary).has("n"),
		"a piece from an older save that kept a stack of 5 gives back one, without the stray key (%d)" % t._have("wattle_panel"))
	t._clear_inv()

	# World generation's pieces (camps' lean-tos) keep one, without the stray key.
	var laid := Shapes.stamp_generated(w, b, "wattle_panel", Vector3(0, 0, 1))
	var gk := w.get_block_data(b, Shapes.DATA_KEY)
	t.check(laid.size() == 1 and not gk.is_empty() and int((gk[0] as Dictionary).get("count", 0)) == 1 and not (gk[0] as Dictionary).has("n"),
		"a piece world generation lays keeps one of its item")
	w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)


## The same from a co-op client (called from the smoke test's co-op step,
## with its host and client running on loopback): a client places a panel
## from a stack of three and takes it down; the host and the client's mirror
## both still count three.
static func coop(t, cauth: ReplicaAuthority, nets: Array, apis: Array, pid: int, site: Vector3i, results: Array) -> void:
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var b := site + Vector3i(-2, 1, -2)
	for y in range(b.y, b.y + 3):
		w.set_block(b.x, y, b.z, VoxelDefs.AIR)
	var stand := Vector3(b.x + 0.5, b.y, b.z + 2.5)
	var was: Vector3 = a.players[pid]["pos"]
	cauth.update_player_position(pid, stand)
	t._coop_pump(nets, apis, func(): return (a.players[pid]["pos"] as Vector3).distance_to(stand) < 0.01)
	var inv := a.inventory(pid)
	var slot := 3
	inv["hotbar"][slot] = Quality.make_stack("wattle_panel", 3)
	a.inventory_changed.emit(pid)
	t._coop_settle(nets, apis)
	var addr := "hotbar:%d" % slot
	var n0 := results.size()
	t.tick(5000)
	cauth.request_place(pid, addr, t._top_target(b - Vector3i(0, 1, 0)))
	t._coop_pump(nets, apis, func(): return results.size() > n0)
	t._coop_settle(nets, apis)
	var placed := BlockRegistry.type_name(w.get_block(b.x, b.y, b.z)) == "wattle_wall" and BlockRegistry.type_name(cauth.world.get_block(b.x, b.y, b.z)) == "wattle_wall"
	var n1 := results.size()
	t.tick(5000)
	cauth.request_swing(pid, {"kind": "voxel", "micro": b * 2, "normal": Vector3i(0, 0, 1), "position": Vector3(b) + Vector3(0.5, 0.5, 1.0)})
	t._coop_pump(nets, apis, func(): return results.size() > n1)
	t._coop_settle(nets, apis)
	t.check(placed and w.get_block(b.x, b.y, b.z) == VoxelDefs.AIR and cauth.world.get_block(b.x, b.y, b.z) == VoxelDefs.AIR
		and a.count_item(pid, "wattle_panel") == 3 and cauth.count_item(pid, "wattle_panel") == 3,
		"co-op: a client places a panel from a stack of 3 and takes it down: 3 on the host and on the client, not 5 (%d, %d)"
		% [a.count_item(pid, "wattle_panel"), cauth.count_item(pid, "wattle_panel")])
	inv["hotbar"][slot] = null
	a.inventory_changed.emit(pid)
	cauth.update_player_position(pid, was)
	t._coop_pump(nets, apis, func(): return (a.players[pid]["pos"] as Vector3).distance_to(was) < 0.01)
	t._coop_settle(nets, apis)
