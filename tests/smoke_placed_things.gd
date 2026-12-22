extends RefCounted
## Smoke checks for one shared "something there already" list (PlacedThings;
## Block, question 1651, 2026-12-21): every placed thing blocks every
## set-down the same way, each set-down keeping its own radius. Own file so
## parallel branches don't collide in smoke_test.gd; run from there with `t` =
## the smoke test and a flat site. Sets up all it needs itself.


static func run(t, site: Vector3i) -> void:
	print("-- One shared list of placed things that block a set-down (Q1651)")
	var a: GameAuthority = t.authority
	var types := PlacedThings.types()
	for want in PlacedThings.CORE + [Sluices.TYPE, Pounding.TYPE, Compost.TYPE, Mills.TYPE, DriveTrain.TYPE, Machines.TYPE, JuicePress.TYPE]:
		t.check(want in types, "%s is in the shared list" % want)
	for not_want in [RopeLadders.TYPE, RopeBridges.TYPE, Hoists.TYPE, "item", "tree", "animal"]:
		t.check(not not_want in types, "%s takes no spot (hangs from an edge, posts or a beam, or isn't placed)" % not_want)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the placed things checks")
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5) + Vector3(0, 0, -1.2))
	var top: Dictionary = t._top_target(site)
	var c := GameAuthority.micro_center(top["micro"])
	var spot := Vector3(c.x, (int(top["micro"].y) + 1) * VoxelDefs.MICRO_SIZE, c.z)
	# A beehive beside the spot: the mortar's own list never named beehives.
	var hive := a.entities.add({"type": "beehive", "pos": spot + Vector3(0.3, 0, 0), "stack": Quality.make_stack("log_hive"), "combs": 0})
	t.check(int(PlacedThings.taken(a, spot, 0.6).get("id", -1)) == hive and PlacedThings.is_free(a, spot, 0.6, hive)
		and PlacedThings.is_free(a, spot, 0.2),
		"the hive is something there within 0.6 m, not when it is the one left out or farther than the radius")
	a.give(1, "mortar_stone", 1)
	t._select("mortar_stone")
	var res: Dictionary = a.request_place(1, "", top)
	t.check(not bool(res.get("ok", false)) and a.count_item(1, "mortar_stone") == 1,
		"a mortar can't go down beside a beehive now (its own list left hives out; one list, Block, question 1651)")
	a.entities.remove(hive)
	res = a.request_place(1, "", top)
	var mid := int(res.get("id", -1))
	t.check(bool(res.get("ok", false)) and mid >= 0, "with the hive gone the mortar goes down (%s)" % str(res))
	# And the other way: a compost bin by the mortar, any system's set-down alike.
	a.give(1, "crushing_stone", 1)
	t._select("crushing_stone")
	res = a.request_place(1, "", top)
	t.check(not bool(res.get("ok", false)) and a.count_item(1, "crushing_stone") == 1, "a crushing stone can't go down on the mortar either")
	a.entities.remove(mid)
	t._clear_inv()
	t._stand(saved_pos)
