extends RefCounted
## Smoke checks for pulling wild plants up by the roots (Uprooting; asked for
## by Kyle, 2026-12-20: picked mullein left a root no one could break).
## Own file; run from smoke_test.gd with `t` = the smoke test and a flat site.


static func run(t, site: Vector3i) -> void:
	print("-- pulling wild plants up by the roots")
	var a: GameAuthority = t.authority
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the uprooting checks")
	if site == Vector3i(-1, -1, -1):
		return
	a.survival_frozen = true
	var saved_pos: Vector3 = a.players[1]["pos"]
	t._clear_inv()
	t._hold(ToolDefs.HAND)
	# Every real plant can come up; shellfish, nests, seams and acorns aren't plants.
	for sp in ["nettle", "ramps", "cattail", "dandelion", "wild_einkorn", "wild_barley", "mullein", "yarrow", "plantain", "hazel_coppice", "willow", "reeds", "rushes", "sphagnum"]:
		t.check(Uprooting.can_uproot({"type": "plant", "species": sp}), "%s can be pulled up" % sp)
	for sp in ["oak_acorns", "ochre_seam", "mussel_bed", "duck_nest"]:
		t.check(not Uprooting.can_uproot({"type": "plant", "species": sp}), "%s isn't a plant to pull up" % sp)
	t.check(not Uprooting.can_uproot({"type": "plant", "species": "nettle", "crop": true}), "a crop on a plot is harvested, not pulled")
	var top := Vector3(site.x + 0.5, site.y + 1.0, site.z + 0.5)
	var b := Vector3i(site.x, site.y, site.z)
	t._stand(top + Vector3(1.2, 0, 0))
	# A grown mullein, picked: what is left is its root, and it comes up by hand.
	var m := Gathering.make_plant("mullein", top)
	m["sown_h"] = a.clock.hours - 24.0 * 4 * 1.3
	var mid := a.entities.add(m)
	var tgt := {"kind": "entity", "id": mid}
	var r := a.request_interact(1, tgt)
	t.check(r.get("ok", false) and Gathering.plant_picked(m) and a.count_item(1, "mullein_leaves") == 3, "E picks the mullein's leaves (%s)" % r)
	t.check(Farming.till(a, 1, "digging_stick_improvised", b).get("reason", "").contains("growing"), "the picked mullein still stands in the way of tilling")
	t.check(Uprooting.wants(m, ToolDefs.HAND) and a.swing_seconds(1, tgt) > 0.0, "holding the left mouse button on it pulls at it")
	var pulls := 0
	while a.entities.get_entity(mid).size() > 0 and pulls < 10:
		t.tick(5000)
		r = a.request_swing(1, tgt)
		pulls += 1
	t.check(a.entities.get_entity(mid).is_empty() and r.get("completed", false) and pulls == Uprooting.pulls_needed(m),
		"%d pulls by hand take a picked mullein up, roots and all, and it is gone" % pulls)
	t.check(a.entities.near(top, 0.7, "plant").is_empty(), "nothing is left growing there, so the ground can be tilled")
	# A grown nettle not yet picked comes up with its stalks.
	t._clear_inv()
	var n := Gathering.make_plant("nettle", top)
	n["sown_h"] = a.clock.hours - 24.0 * 1.5 * 0.8
	var nid := a.entities.add(n)
	var ready := PlantGrowth.ready(n, a.clock.hours)
	for i in Uprooting.pulls_needed(n):
		t.tick(5000)
		r = a.request_swing(1, {"kind": "entity", "id": nid})
	t.check(a.entities.get_entity(nid).is_empty() and (not ready or a.count_item(1, "nettle_stalks") > 0),
		"a nettle pulled up whole comes up with what was on it (ready %s, %d stalks)" % [ready, a.count_item(1, "nettle_stalks")])
	# A dug cattail stand: hands can't grub out the rhizome, a digging stick can.
	t._clear_inv()
	var c := Gathering.make_plant("cattail", top)
	c["picked_h"] = a.clock.hours
	var cid := a.entities.add(c)
	t.tick(5000)
	r = a.request_swing(1, {"kind": "entity", "id": cid})
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("digging stick"), "bare hands can't grub out a dug cattail's roots (%s)" % r.get("reason", ""))
	t._hold("digging_stick_improvised")
	for i in Uprooting.pulls_needed(c):
		t.tick(5000)
		r = a.request_swing(1, {"kind": "entity", "id": cid})
	t.check(a.entities.get_entity(cid).is_empty(), "a digging stick grubs a dug cattail out (%d pulls)" % Uprooting.pulls_needed(c))
	# An uncut hazel coppice is still cut first, as before.
	var h := Gathering.make_plant("hazel_coppice", top)
	h["sown_h"] = a.clock.hours - 24.0 * 20
	t.check(not Uprooting.wants(h, "digging_stick_improvised") and not Uprooting.wants(h, ToolDefs.HAND), "an uncut coppice is cut for its poles before its stool can be grubbed out")
	h["picked_h"] = a.clock.hours
	t.check(Uprooting.wants(h, "digging_stick_improvised") and not Uprooting.wants(h, "stone_hand_axe"), "a cut coppice stool comes out with a digging tool only")
	t._clear_inv()
	t._stand(saved_pos)
	a.survival_frozen = false
