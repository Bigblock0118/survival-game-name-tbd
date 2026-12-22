extends RefCounted
## Smoke checks for what copper bar and sheet make (Block, question 1904:
## bar into drawn pieces, sheet into riveted vessels and fittings): each
## recipe worked through by hand on an anvil stone, and the riveted copper
## pot as a cooking pot. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.

const COLD := preload("res://tests/smoke_cold_work.gd")

## recipe -> [input, output, count]
const MAKES := {
	"copper_nails": ["copper_bar", "copper_nails", 40],
	"copper_rivets": ["copper_bar", "copper_rivets", 100],
	"copper_wire": ["copper_bar", "copper_wire", 1],
	"copper_awls_from_bar": ["copper_bar", "copper_awl", 12],
	"copper_fishhooks_from_bar": ["copper_bar", "copper_fishhook", 24],
	"copper_hinge_straps": ["copper_sheet", "copper_hinge_straps", 1],
}


static func run(t, site: Vector3i) -> void:
	print("-- Copper bar and sheet worked by hand (Q1904)")
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for copper stock work")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.5))
	var was := a.world.get_block(site.x, site.y, site.z)
	a.world.set_block(site.x, site.y, site.z, VoxelDefs.GRANITE)   # an anvil stone
	for rid in MAKES:
		var m: Array = MAKES[rid]
		var r := GameData.recipe(rid)
		t.check(str(r.get("input", "")) == m[0] and str(r.get("output", "")) == m[1], "%s is made from a %s" % [rid, str(m[0]).replace("_", " ")])
		var st: Dictionary = COLD._make(t, a, site, str(m[0]), rid, 1, false)
		t.check(str(st.get("item", "")) == m[1] and int(st.get("count", 0)) == int(m[2]), "%s worked by hand makes %d (%s)" % [rid, int(m[2]), str(st.get("count", "-"))])
	_pot(t, a, site)
	a.world.set_block(site.x, site.y, site.z, was)
	t._clear_inv()
	a.update_player_position(1, saved_pos)


## The riveted copper pot: two sheets, rivets and a wire bail; it boils over
## flames like a clay pot, holds more, never leaks and never cracks.
static func _pot(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	a.give(1, "copper_sheet", 2)
	a.give(1, "copper_rivets", 30)
	a.give(1, "copper_wire", 1)
	a.give(1, "hammerstone", 1)
	var pot: Dictionary = COLD._work(t, a, site, "copper_sheet", "copper_pot", false)
	t.check(str(pot.get("item", "")) == "copper_pot", "two copper sheets, rivets and wire make a riveted copper pot (%s)" % str(pot.get("item", "")))
	var inv: Dictionary = a.inventory(1)
	t.check(Inventory.count_item(inv, "copper_rivets") == 0 and Inventory.count_item(inv, "copper_sheet") == 0 and Inventory.count_item(inv, "copper_wire") == 0, "the pot takes both sheets, 30 rivets and the wire")
	if pot.is_empty():
		return
	var d := GameData.item("copper_pot")
	t.check(Boiling.fireproof(pot) and float(d.get("holds_water_l", 0.0)) > float(GameData.item("fireclay_pot").get("holds_water_l", 0.0))
		and Sealing.leak_rate("copper_pot") == 0.0, "the copper pot boils over flames, holds more than a fireclay pot and never leaks")
	t.check(FirePots.life_h(pot) == 0.0 and not FirePots.wear(pot, 10000.0), "the copper pot never cracks in the fire")
