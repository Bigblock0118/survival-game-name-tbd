extends RefCounted
## Smoke checks for arsenical copper (question 332;
## docs/roadmap/arsenical-copper.md): grey ore lies in pockets of the copper
## veins, picks out on a crushing stone, melts with green ore in the crucible
## into a harder copper that casts, remelts and keeps its arsenic, is refused
## by the shaft furnace, and its fumes make a player ill only under a roof.
## Own file so parallel branches don't collide in smoke_test.gd.

const CT := preload("res://tests/smoke_copper_tools.gd")
const POUND := preload("res://tests/smoke_pounding.gd")


static func run(t) -> void:
	print("-- Arsenical copper: grey ore, a harder copper, its fumes")
	_data(t)
	_veins(t)
	var site: Vector3i = t._find_flat_site(150, 60)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for arsenical copper")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.5))
	_crush(t, a, site)
	_smelt(t, a, site)
	_fumes(t, a, site)
	t._clear_inv()
	a.update_player_position(1, saved_pos)


static func _data(t) -> void:
	var cu: Dictionary = GameData.material("copper").get("traits", {})
	var ac: Dictionary = GameData.material("arsenical_copper").get("traits", {})
	var bz: Dictionary = GameData.material("bronze").get("traits", {})
	for k in ["hardness", "edge_retention"]:
		t.check(float(ac.get(k, 0)) > float(cu.get(k, 0)) and float(ac.get(k, 0)) < float(bz.get(k, 0)),
			"arsenical copper's %s sits between copper's and bronze's" % k)
	t.check(Arsenic.quality_mult(0.04) > 1.0 and Arsenic.quality_mult(0.08) < Arsenic.quality_mult(0.04) and Arsenic.quality_mult(0.012) < Arsenic.quality_mult(0.04),
		"about 4 parts arsenic in 100 casts best; grey ore alone casts brittle")
	t.check(ItemDefs.stack_name(Quality.make_stack("copper_axe", 1, [{"material": "arsenical_copper", "condition": "work_hardened", "q": 60.0}])) == "Arsenical copper flat axe",
		"a flat axe with an arsenical copper head is named one")
	var axe := Quality.make_stack("copper_axe", 1, [{"material": "arsenical_copper", "condition": "work_hardened", "q": 60.0}])
	t.check(Grindstones.refusal(axe).contains("re-edge"), "arsenical copper is re-edged with a hammer, like copper, not ground")


## Grey ore takes a share of the copper along faults and none of the contact copper.
static func _veins(t) -> void:
	var ids := Geology.ids()
	var green := 0
	var grey := 0
	var col := Vector4(float(Geology.BASE_Y), 1.0, 0.0, 0.0)
	for x in 120:
		for z in 60:
			var m := Geology.rock(x, Geology.BASE_Y + 2, z, 4242, col, ids, 200)
			if m == ids[2]:
				green += 1
			elif m == ids[11]:
				grey += 1
	var share := float(grey) / maxf(1.0, float(green + grey))
	t.check(grey > 0 and share > 0.15 and share < 0.45, "grey ore is a share of the fault copper (%.2f)" % share)


static func _crush(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	POUND.crush_all(t, site, "grey_copper_ore", 4)
	t.check(a.count_item(1, "picked_grey_ore") == 2 and a.count_item(1, "grey_copper_ore") == 0, "grey ore crushes on a stone into picked grey ore")
	t._clear_inv()


static func _smelt(t, a: GameAuthority, site: Vector3i) -> void:
	var fid := CT._fire(t, site, "fuel")
	var e := a.entities.get_entity(fid)
	a.give(1, "crucible", 1)
	CT._click(t, a, "crucible", fid)
	var cr := Smelting.crucible_of(e)
	a.give(1, "picked_grey_ore", 7)
	a.give(1, "picked_ore", 7)
	for i in 7:
		CT._click(t, a, "picked_grey_ore", fid)
		CT._click(t, a, "picked_ore", fid)
	t.check((cr["charge"] as Array).size() == 14, "grey ore and green ore load into the crucible together")
	CT._hours_to_melt(a, fid)
	for i in 40:
		Smelting.step(a, e, 0.05)
	var s := Arsenic.share(cr)
	t.check(Smelting.melt_material(cr) == "arsenical_copper" and absf(s - 0.04) < 0.003, "one grey to one green melts into arsenical copper (%.3f)" % s)
	t.check(Smelting.melt_point(cr) < float(Smelting.cfg()["melt_c"]) and Smelting.describe(e).find("arsenical copper") >= 0,
		"it melts a little lower, and the fire says what it holds")
	a.give(1, "copper_tongs", 1)
	var ms := Quality.make_stack("axe_mould", 1, [{"material": "sandstone", "condition": "sound", "q": 60.0}])
	Durability.init(ms)
	a.give_stack(1, ms)
	var r := CT._click(t, a, "axe_mould", fid)
	var out: Dictionary = r.get("output", {})
	t.check(r.get("action", "") == "pour" and ItemDefs.stone_of(out) == "arsenical_copper" and absf(float(out.get("arsenic", 0.0)) - s) < 0.0001 and not out.has("tin"),
		"the copper axe mould casts an arsenical copper head that keeps its arsenic (%s)" % r.get("reason", ""))
	t.check(absf(Arsenic.share(cr) - s) < 0.0005, "a pour leaves the mix as it was (%.3f)" % Arsenic.share(cr))
	var other := out.duplicate(true)
	other["arsenic"] = 0.02
	t.check(not Inventory.same_kind(out, other), "castings of different arsenic don't stack together")
	# Lifted out and set back, the crucible keeps the arsenic.
	e["stage"] = "out"
	cr["t"] = 20.0
	a.request_interact(1, {"kind": "entity", "id": fid})
	e["stage"] = "fuel"
	CT._click(t, a, "crucible", fid)
	cr = Smelting.crucible_of(e)
	t.check(absf(Arsenic.share(cr) - s) < 0.0005, "a lifted crucible keeps its arsenical copper")
	# An ingot melts back with its own arsenic.
	cr["cu_kg"] = 0.0
	cr["pool"] = 0.0
	cr.erase("as_kg")
	var ingot := Quality.make_stack("copper_cake", 1, [{"material": "arsenical_copper", "condition": "cast", "q": 60.0}])
	ingot["arsenic"] = 0.03
	a.give_stack(1, ingot)
	CT._click(t, a, "copper_cake", fid)
	CT._hours_to_melt(a, fid)
	t.check(absf(Arsenic.share(cr) - 0.03) < 0.0005 and Smelting.melt_material(cr) == "arsenical_copper",
		"an arsenical ingot melts back with its own arsenic (%.3f)" % Arsenic.share(cr))
	t.check(ShaftFurnace.metal_of("picked_grey_ore") == "copper" and Arsenic.of_item("picked_grey_ore") > 0.0, "the shaft would take it for plain copper, so it is turned away by its arsenic")
	a.entities.remove(fid)
	t._clear_inv()


static func _fumes(t, a: GameAuthority, site: Vector3i) -> void:
	var v: Dictionary = a.players[1]["vitals"]
	var was_ill: Array = (v.get("ill", []) as Array).duplicate(true)
	v["ill"] = []
	var fid := CT._fire(t, site, "fuel")
	var e := a.entities.get_entity(fid)
	var cr := {"t": 1100.0, "cu_kg": 1.0, "as_kg": 0.04, "charge": []}
	var said := Arsenic.fumes(a, e, cr, 1.0, 20.0)
	t.check(said.size() == 1 and not FoodPoisoning.has(v, "arsenic"), "in the open the melt smells of garlic and harms nobody")
	var pos: Vector3 = e["pos"]
	var roof := Vector3i(floori(pos.x), floori(pos.y) + 3, floori(pos.z))
	var was: int = t.world.get_block(roof.x, roof.y, roof.z)
	t.world.set_block(roof.x, roof.y, roof.z, VoxelDefs.GRANITE)
	cr.erase("smelled")
	said = Arsenic.fumes(a, e, cr, 1.0, 20.0)
	t.check(said.size() == 1 and FoodPoisoning.has(v, "arsenic"), "under a roof the fumes make a player close by ill")
	t.world.set_block(roof.x, roof.y, roof.z, was)
	v["ill"] = was_ill
	a.entities.remove(fid)
