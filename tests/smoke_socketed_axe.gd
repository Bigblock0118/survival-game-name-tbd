extends RefCounted
## Smoke checks for bronze step 4 (Block, 2026-12-24; questions 3960 to 3962;
## docs/roadmap/later-ages.md): the two-piece socketed axe mould that needs a
## baked clay core and a cord for each pour, takes bronze only and casts a
## head from a third of a kilogram, and the socketed axe on its knee haft,
## which wears slower and chops a little faster than the flat axe.
## Own file so parallel branches don't collide in smoke_test.gd.

const CT := preload("res://tests/smoke_copper_tools.gd")
const BW := preload("res://tests/smoke_bronze_working.gd")
const BS := preload("res://tests/smoke_bronze_stock.gd")


static func run(t, site: Vector3i) -> void:
	print("-- Socketed axes: the two-piece mould, clay cores and the knee haft")
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for socketed axes")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.5))
	_data(t)
	var head := _pour(t, a, site)
	_axe(t, a, site, head)
	t._clear_inv()
	a.update_player_position(1, saved_pos)


static func _data(t) -> void:
	var md: Dictionary = GameData.item("socket_axe_mould").get("mould", {})
	var flat: Dictionary = GameData.item("axe_mould").get("mould", {})
	t.check(str(md.get("casts", "")) == "cast_socketed_axe_head" and absf(float(md.get("kg", 0.0)) * 3.0 - 1.0) < 0.001
		and float(md.get("kg", 1.0)) < float(flat.get("kg", 0.0)),
		"the socketed axe mould casts a head from a third of a kilogram, less than a flat axe's (Q3962)")
	t.check((md.get("metals", []) as Array) == ["bronze"] and int(md.get("needs", {}).get("clay_core", 0)) == 1 and int(md.get("needs", {}).get("cordage", 0)) == 1,
		"it takes bronze only, and a clay core and a cord for each pour (Q3960, Q3962)")
	t.check(str(GameData.item("unfired_socket_axe_mould").get("greenware", {}).get("fires_into", "")) == "socket_axe_mould"
		and str(GameData.item("unfired_clay_core").get("greenware", {}).get("fires_into", "")) == "clay_core",
		"the clay mould and the clay cores are fired like other pottery")
	var kh: Dictionary = GameData.recipe("knee_haft")
	t.check(str(kh.get("output", "")) == "knee_haft" and str(kh.get("blank", "")) == "stick", "a knee haft is carved from a stick (Q3961)")
	var sa: Dictionary = GameData.recipe("socketed_axe")
	var uses := []
	for st in sa.get("stages", []):
		uses.append_array((st.get("uses", {}) as Dictionary).keys())
	t.check(uses.has("knee_haft") and uses.has("cordage") and not uses.has("haft"), "the socketed axe goes on a knee haft, lashed with cord, not the flat axe's haft (Q3961)")


## Pours: refused without a core and a cord, refused in copper, and three
## heads from a kilogram of bronze, each using up its core and cord.
static func _pour(t, a: GameAuthority, site: Vector3i) -> Dictionary:
	var fid := CT._fire(t, site, "fuel")
	var e := a.entities.get_entity(fid)
	a.give(1, "crucible", 1)
	CT._click(t, a, "crucible", fid)
	var cr := Smelting.crucible_of(e)
	cr["cu_kg"] = 1.0
	cr["cu_q"] = 60.0
	cr["t"] = 1150.0
	a.give(1, "copper_tongs", 1)
	var ms := Quality.make_stack("socket_axe_mould", 1, [{"material": "sandstone", "condition": "sound", "q": 60.0}])
	Durability.init(ms)
	a.give_stack(1, ms)
	a.give(1, "clay_core", 3)
	a.give(1, "cordage", 3)
	var r := CT._click(t, a, "socket_axe_mould", fid)
	t.check(not r.get("ok", false) and str(r.get("reason", "")).contains("too thick") and absf(Smelting.bath_kg(cr) - 1.0) < 0.001 and a.count_item(1, "clay_core") == 3,
		"copper won't pour into a socketed axe mould, and nothing is used up (%s)" % r.get("reason", ""))
	cr["cu_kg"] = 0.9
	cr["sn_kg"] = 0.1
	Inventory.take_item(a.inventory(1), "clay_core", 3)
	r = CT._click(t, a, "socket_axe_mould", fid)
	t.check(not r.get("ok", false) and str(r.get("reason", "")).contains("clay core") and absf(Smelting.bath_kg(cr) - 1.0) < 0.001 and a.count_item(1, "cordage") == 3,
		"with no clay core the mould won't take a pour (%s)" % r.get("reason", ""))
	a.give(1, "clay_core", 3)
	var heads := []
	for i in 3:
		r = CT._click(t, a, "socket_axe_mould", fid)
		var out: Dictionary = r.get("output", {})
		if r.get("action", "") == "pour" and str(out.get("item", "")) == "cast_socketed_axe_head":
			heads.append(out)
	t.check(heads.size() == 3 and ItemDefs.stone_of(heads[0]) == "bronze" and absf(Smelting.tin_in(heads[0]) - 0.1) < 0.0001,
		"a kilogram of bronze casts three socketed heads (%d)" % heads.size())
	t.check(a.count_item(1, "clay_core") == 0 and a.count_item(1, "cordage") == 0 and Smelting.bath_kg(cr) < 0.001,
		"each pour uses up its core and cord, and the crucible is empty after the third (%s left)" % Units.mass(Smelting.bath_kg(cr)))
	t.entities.remove(fid)
	t._clear_inv()
	BW._clear_site(t, a, site, -1)
	return heads[0] if not heads.is_empty() else BS._bz("cast_socketed_axe_head")


## The head is hammered, ground and driven onto a knee haft, lashed through
## its loop: it outlasts the bronze flat axe and swings a little faster.
static func _axe(t, a: GameAuthority, site: Vector3i, head: Dictionary) -> Dictionary:
	var was := a.world.get_block(site.x, site.y, site.z)
	a.world.set_block(site.x, site.y, site.z, VoxelDefs.GRANITE)   # a stone to work on
	a.give(1, "knee_haft", 1)
	a.give(1, "cordage", 1)
	var wid := BS._lay(t, a, site, head)
	var ch := a.request_craft_choose(1, wid, "socketed_axe")
	t.check(ch.get("ok", false), "a socketed head can be made into a socketed axe (%s)" % ch.get("reason", ""))
	var r: Dictionary = t._work_with(wid, {"hammer": "copper_hammer", "": ToolDefs.HAND, "carve": "chert_flake"})
	r = load("res://tests/hand_join_helper.gd").haft(t, a, r, "socketed_axe")
	var ax: Dictionary = r.get("output", {})
	t.check(r.get("completed", false) and str(ax.get("item", "")) == "socketed_axe" and ColdWork.metal_part(ax).get("condition", "") == "work_hardened"
		and a.count_item(1, "knee_haft") == 0 and a.count_item(1, "cordage") == 0,
		"the head is hammered hard and lashed onto the knee haft (%s)" % r.get("reason", ""))
	BW._clear_site(t, a, site, wid)
	a.world.set_block(site.x, site.y, site.z, was)
	var finished := ax
	if ax.is_empty():
		ax = BS._bz("socketed_axe", "work_hardened")
		Durability.init(ax)
	var flat := BS._bz("copper_axe", "work_hardened")
	Durability.init(flat)
	t.check(Durability.max_of(ax) > Durability.max_of(flat), "the socketed axe outlasts the bronze flat axe (%d vs %d)" % [Durability.max_of(ax), Durability.max_of(flat)])
	var sw := float(ToolDefs.tool_data("socketed_axe").get("chop", {}).get("swing", 9.0))
	var fsw := float(ToolDefs.tool_data("copper_axe").get("chop", {}).get("swing", 0.0))
	t.check(sw < fsw and GameData.item("socketed_axe")["weight"] < GameData.item("copper_axe")["weight"], "and swings a little faster, lighter (%.2f vs %.2f)" % [sw, fsw])
	t.check(Whetting.whettable(ax), "a socketed axe is whetted on a whetstone")
	t._clear_inv()
	return finished
