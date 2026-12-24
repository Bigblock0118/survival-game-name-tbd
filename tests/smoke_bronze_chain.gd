extends RefCounted
## Carry the furnace output through one bath. Both forgings must keep its alloy.

const Tin := preload("res://tests/smoke_tin_smelting.gd")
const Bronze := preload("res://tests/smoke_bronze.gd")
const Stock := preload("res://tests/smoke_bronze_stock.gd")
const Socket := preload("res://tests/smoke_socketed_axe.gd")
const CT := preload("res://tests/smoke_copper_tools.gd")


static func run(t, site: Vector3i) -> void:
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the bronze chain")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var pos: Vector3 = a.players[1]["pos"]
	var frozen := a.survival_frozen
	var was := a.world.get_block(site.x, site.y, site.z)
	a.survival_frozen = true
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.5))
	a.world.set_block(site.x, site.y, site.z, VoxelDefs.GRANITE)
	Tin._shaft(t, a, site)
	if a.count_item(1, "tin_cake") > 0:
		# Keep one real cake for the five-piece cutting check.
		a.take(1, "tin_cake", a.count_item(1, "tin_cake") - 1)
		Bronze._cut_cake(t, a, site)
	t.check(a.count_item(1, "tin_piece") == 5, "the shaft supplied the tin pieces")
	if a.count_item(1, "tin_piece") == 5:
		_work(t, a, site)
	t._clear_inv()
	a.world.set_block(site.x, site.y, site.z, was)
	a.players[1]["pos"] = pos
	a.survival_frozen = frozen


static func _work(t, a: GameAuthority, site: Vector3i) -> void:
	var fid := CT._fire(t, site, "fuel")
	a.give(1, "crucible", 1)
	CT._click(t, a, "crucible", fid)
	a.give(1, "copper_cake", 4)
	for i in 4:
		CT._click(t, a, "copper_cake", fid)
	for i in 2:
		CT._click(t, a, "tin_piece", fid)
	CT._hours_to_melt(a, fid)
	var cr := Smelting.crucible_of(a.entities.get_entity(fid))
	var share := Smelting.tin_share(cr)
	t.check(Smelting.molten(cr) and Smelting.melt_material(cr) == "bronze" and is_equal_approx(share, 0.2 / 2.2), "the shaft tin alloys with four copper ingots")
	a.give(1, "copper_tongs", 1)
	a.give(1, "clay_core", 1)
	a.give(1, "cordage", 1)
	var head := _pour(t, a, fid, "socket_axe_mould", "cast_socketed_axe_head", share)
	var lot := _pour(t, a, fid, "ingot_mould", "copper_cake", share)
	t.entities.remove(fid)
	t._clear_inv()
	Stock.BW._clear_site(t, a, site, -1)
	if head.is_empty() or lot.is_empty():
		return
	var axe := Socket._axe(t, a, site, head)
	var fire := Stock.COLD._fire(t, site)
	var wid := Stock._lay(t, a, site, lot)
	a.request_craft_choose(1, wid, "forge_copper_bar")
	var r: Dictionary = t._work_with(wid, {"forge": "copper_hammer", "": ToolDefs.HAND})
	var bar: Dictionary = r.get("output", {})
	t.check(r.get("completed", false) and ItemDefs.stack_name(bar) == "Bronze bar" and is_equal_approx(Smelting.tin_in(bar), share), "the anvil bar keeps the bath mix")
	Stock.BW._clear_site(t, a, site, wid)
	t.entities.remove(fire)
	t._clear_inv()
	if axe.is_empty():
		return
	var inv := a.inventory(1)
	axe["dur"] = 1
	inv["sel"] = 0
	inv["hotbar"][0] = axe
	Inventory._put(inv, Hands.OFFHAND, Quality.make_stack("whetstone", 1, [{"material": "sandstone", "condition": "sound", "q": 50.0}]))
	a.players[1]["last_swing"] = -1000000
	r = a.request_place(1, "", {"kind": "none"})
	axe = Inventory.held(inv)
	t.check(r.get("action", "") == "whet" and int(axe["dur"]) == Durability.max_of(axe), "the finished socketed axe takes a keen edge")


static func _pour(t, a: GameAuthority, fid: int, mould: String, item: String, share: float) -> Dictionary:
	var st := Quality.make_stack(mould, 1, [{"material": "sandstone", "condition": "sound", "q": 60.0}])
	Durability.init(st)
	a.give_stack(1, st)
	var r := CT._click(t, a, mould, fid)
	var out: Dictionary = r.get("output", {})
	t.check(out.get("item", "") == item and is_equal_approx(Smelting.tin_in(out), share), "%s cast from the same bronze bath (%s)" % [item, r.get("reason", "")])
	return out
