extends RefCounted
## Smoke checks for bronze step 2 (Block, 2026-12-23: "Let's begin the next
## steps"; questions 3464 to 3466; docs/roadmap/later-ages.md): bronze edges
## whetted on a whetstone held in the off hand, the cast metal hammer (fewer
## blows, a harder edge) and hot forging of ingots into bar, sheet and wire.
## Own file so parallel branches don't collide in smoke_test.gd.


const COLD := preload("res://tests/smoke_cold_work.gd")


static func run(t, site: Vector3i) -> void:
	print("-- Bronze working: whetting, the metal hammer and hot forging")
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for bronze working")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	_whet(t, a)
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.5))
	var was := a.world.get_block(site.x, site.y, site.z)
	a.world.set_block(site.x, site.y, site.z, VoxelDefs.GRANITE)   # an anvil stone
	_hammer(t, a, site)
	_forge(t, a, site)
	a.world.set_block(site.x, site.y, site.z, was)
	t._clear_inv()
	a.update_player_position(1, saved_pos)


static func _axe(metal: String, q := 60.0) -> Dictionary:
	return Quality.make_stack("copper_axe", 1, [{"material": metal, "condition": "work_hardened", "q": q}])


## Question 3466 (a): a sandstone whetstone in the off hand whets a worn
## bronze edge back to full with a small quality loss; copper is refused.
static func _whet(t, a: GameAuthority) -> void:
	var c := Whetting.cfg()
	t.check(not c.is_empty() and GameData.recipe("whetstone").get("output", "") == "whetstone"
		and str(GameData.recipe("whetstone").get("input", "")) == "sandstone_slab", "whetstones are split from a sandstone slab")
	var inv := a.inventory(1)
	var none := {"kind": "none"}
	var axe := _axe("bronze")
	var full := int(axe["dur"])
	axe["dur"] = full / 3
	inv["sel"] = 0
	inv["hotbar"][0] = axe
	t.check(not Whetting.wants(a, 1, axe, none), "no whetting without a whetstone in the off hand")
	var stone := Quality.make_stack("whetstone", 1, [{"material": "sandstone", "condition": "sound", "q": 50.0}])
	Inventory._put(inv, Hands.OFFHAND, stone)
	t.check(Whetting.wants(a, 1, axe, none) and RightClick.sends(a, 1, "copper_axe", none), "a bronze axe right-clicked at nothing with a whetstone in the off hand is whetted")
	t.check(not Whetting.wants(a, 1, axe, {"kind": "voxel", "pos": Vector3i.ZERO}), "aimed at the ground it isn't")
	var q0 := float(axe["q"])
	var s0 := int(stone["dur"])
	a.players[1]["last_swing"] = -1000000
	var r: Dictionary = a.request_place(1, "", none)
	axe = Inventory.held(inv)
	t.check(r.get("action", "") == "whet" and int(axe["dur"]) == Durability.max_of(axe), "the bronze edge is whetted back to full (%s)" % r.get("reason", ""))
	t.check(absf(float(axe["q"]) - (q0 - float(c["q_loss"]))) < 0.001, "it loses a little quality (%.1f to %.1f)" % [q0, float(axe["q"])])
	t.check(int(Inventory.get_slot(inv, Hands.OFFHAND)["dur"]) < s0, "the whetstone wears")
	t.check(ColdWork.metal_part(axe).get("condition", "") == "work_hardened", "whetting leaves the bronze work-hardened")
	a.players[1]["last_swing"] = -1000000
	r = a.request_place(1, "", none)
	t.check(not r.get("ok", false) and absf(float(axe["q"]) - (q0 - float(c["q_loss"]))) < 0.001, "a keen edge isn't whetted again")
	# Copper is too soft: it keeps its anneal-and-hammer re-edge.
	var cu := _axe("copper")
	cu["dur"] = 10
	inv["hotbar"][0] = cu
	a.players[1]["last_swing"] = -1000000
	r = a.request_place(1, "", none)
	t.check(not r.get("ok", false) and int(cu["dur"]) == 10 and str(r.get("reason", "")).contains("Copper"),
		"a copper edge is refused, with a pointer to re-edging (%s)" % r.get("reason", ""))
	t.check(not GameData.recipe("reedge_copper_axe").is_empty(), "copper still re-edges with the hammer")
	# The whetstone wears out.
	inv["hotbar"][0] = axe
	Inventory.get_slot(inv, Hands.OFFHAND)["dur"] = 1
	axe["dur"] = 5
	a.players[1]["last_swing"] = -1000000
	r = a.request_place(1, "", none)
	t.check(r.get("broke", "") == "whetstone" and Inventory.get_slot(inv, Hands.OFFHAND) == null, "a worn-through whetstone crumbles")
	t.check(Whetting.q_after(4.0) == 4.0 and Whetting.q_after(5.5) == 5.0, "whetting never takes a tool below the floor")


## Lay a cast axe head on the anvil stone and choose the copper axe; returns
## the workpiece id.
static func _lay_axe(t, a: GameAuthority, site: Vector3i) -> int:
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("cast_axe_head", 1, [{"material": "bronze", "condition": "cast", "q": 60.0}]))
	a.give(1, "haft", 1)
	a.give(1, "cordage", 1)
	t._select("cast_axe_head")
	var tgt: Dictionary = t._top_target(site)
	tgt["lay"] = true
	var wid := int(a.request_place(1, "", tgt).get("id", -1))
	a.request_craft_choose(1, wid, "copper_axe")
	return wid


static func _clear_site(t, a: GameAuthority, site: Vector3i, wid: int) -> void:
	if not t.entities.get_entity(wid).is_empty():
		t.entities.remove(wid)
	for e in a.entities.near(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5), 3.0, "item"):
		a.entities.remove(int(e["id"]))


## Question 3464 (c): the cast metal hammer takes fewer blows at every
## hammering step, works the metal as hard, and leaves a better piece.
static func _hammer(t, a: GameAuthority, site: Vector3i) -> void:
	var hd := ToolDefs.tool_data("copper_hammer")
	t.check(hd.has("hammer") and hd.has("forge") and not ToolDefs.tool_data("hammerstone").has("forge"), "the metal hammer hammers and forges; a hammerstone can't forge")
	t.check(GameData.recipe("copper_hammer").get("input", "") == "cast_hammer_head" and str(GameData.item("hammer_mould").get("mould", {}).get("casts", "")) == "cast_hammer_head"
		and str(GameData.item("unfired_hammer_mould").get("greenware", {}).get("fires_into", "")) == "hammer_mould", "the hammer head is cast in a stone or clay mould and hafted")
	t.check(ItemDefs.stack_name(Quality.make_stack("copper_hammer", 1, [{"material": "bronze", "condition": "work_hardened", "q": 60.0}])) == "Bronze hammer", "a bronze head makes a bronze hammer")
	var sg := {"tool": "hammer", "hits": 5, "work": true}
	t.check(MetalHammer.blows(sg, "hammerstone") == 5 and MetalHammer.blows(sg, "copper_hammer") == 3, "a five-blow hammer stage takes three blows with the metal hammer")
	for h in [2, 3, 4, 5, 6, 8, 10]:
		var g := {"tool": "hammer", "hits": h}
		t.check(MetalHammer.blows(g, "copper_hammer") < h or h <= 1, "a %d-blow stage takes fewer with the metal hammer (%d)" % [h, MetalHammer.blows(g, "copper_hammer")])
	t.check(Crafting.tool_word({"tool": "forge"}) == "a metal hammer", "forging asks for a metal hammer")
	# Count the blows of the first stage on a real workpiece, then finish it.
	for tool in ["hammerstone", "copper_hammer"]:
		var wid := _lay_axe(t, a, site)
		var n := 0
		for i in 12:
			t._hold_last(tool)
			t.tick(5000)
			var r: Dictionary = a.request_swing(1, t._fire_at(wid))
			if r.get("ok", false):
				n += 1
			if r.get("stage_done", false):
				break
		t.check(n == (5 if tool == "hammerstone" else 3), "the axe's edge is hammered in %d blows with a %s" % [n, ItemDefs.item_name(tool).to_lower()])
		t.check(int(t.entities.get_entity(wid).get("work", 0)) == 5, "and the bronze is worked as hard (%d)" % int(t.entities.get_entity(wid).get("work", 0)))
		var wb: Array = t.entities.get_entity(wid).get("bonuses", [])
		var has_bonus := wb.any(func(b: Array) -> bool: return str(b[0]) == MetalHammer.BONUS and float(b[1]) > 1.0)
		t.check(has_bonus == (tool == "copper_hammer"), "%s leaves the edge harder (a quality bonus): %s" % [ItemDefs.item_name(tool), has_bonus])
		var r: Dictionary = t._work_with(wid, {"hammer": tool, "": ToolDefs.HAND, "carve": "chert_flake"})
		r = load("res://tests/hand_join_helper.gd").haft(t, a, r, "copper_axe")
		var out: Dictionary = r.get("output", {})
		t.check(r.get("completed", false) and ColdWork.metal_part(out).get("condition", "") == "work_hardened", "the axe is finished work-hardened (%s)" % r.get("reason", ""))
		_clear_site(t, a, site, wid)


## Question 3465 (a): hot hammering on a stone anvil. An ingot heated in a
## fire beside the anvil stone is drawn into a bar, a bar into sheet or wire,
## with the metal hammer only, and the metal comes out soft, not brittle.
static func _forge(t, a: GameAuthority, site: Vector3i) -> void:
	for rid in ["forge_copper_bar", "forge_copper_sheet", "forge_copper_wire"]:
		var r := GameData.recipe(rid)
		var forged := false
		for sg in r.get("stages", []):
			if str(sg.get("tool", "")) == "forge":
				forged = bool(sg.get("fire", false)) and not Crafting.tool_ok(sg, "hammerstone") and Crafting.tool_ok(sg, "copper_hammer")
		t.check(forged and (r.get("surfaces", {}) as Dictionary).keys() == ["stone"], "%s is hot work on an anvil stone with the metal hammer" % rid)
	# Without a fire the ingot can't be heated.
	t._clear_inv()
	a.give(1, "copper_cake", 1)
	t._select("copper_cake")
	var tgt: Dictionary = t._top_target(site)
	tgt["lay"] = true
	var wid := int(a.request_place(1, "", tgt).get("id", -1))
	t.check(a.request_craft_choose(1, wid, "forge_copper_bar").get("ok", false), "an ingot on the anvil stone can be forged into a bar")
	t._hold_last(ToolDefs.HAND)
	t.tick(5000)
	var r0: Dictionary = a.request_swing(1, t._fire_at(wid))
	t.check(not r0.get("ok", false) and str(r0.get("reason", "")).contains("fire"), "forging needs a fire beside the anvil (%s)" % r0.get("reason", ""))
	# With a fire, a hammerstone is refused at the drawing stage.
	var fid := COLD._fire(t, site)
	var r1 := {}
	for i in 6:
		t._hold_last(ToolDefs.HAND)
		t.tick(5000)
		r1 = a.request_swing(1, t._fire_at(wid))
		if r1.get("stage_done", false):
			break
	t._hold_last("hammerstone")
	t.tick(5000)
	var r2: Dictionary = a.request_swing(1, t._fire_at(wid))
	t.check(not r2.get("ok", false) and str(r2.get("reason", "")).contains("metal hammer"), "a hammerstone can't draw hot metal (%s)" % r2.get("reason", ""))
	var r: Dictionary = t._work_with(wid, {"forge": "copper_hammer", "": ToolDefs.HAND})
	var bar: Dictionary = r.get("output", {})
	t.check(r.get("completed", false) and str(bar.get("item", "")) == "copper_bar" and ColdWork.metal_part(bar).get("condition", "") == "annealed",
		"the ingot is forged into a soft copper bar (%s %s)" % [ColdWork.metal_part(bar).get("condition", "-"), r.get("reason", "")])
	_clear_site(t, a, site, wid)
	for m in [["forge_copper_sheet", "copper_sheet", 1], ["forge_copper_wire", "copper_wire", 6]]:
		t._clear_inv()
		a.give_stack(1, bar.duplicate(true) if not bar.is_empty() else Quality.make_stack("copper_bar"))
		t._select("copper_bar")
		tgt = t._top_target(site)
		tgt["lay"] = true
		wid = int(a.request_place(1, "", tgt).get("id", -1))
		a.request_craft_choose(1, wid, str(m[0]))
		r = t._work_with(wid, {"forge": "copper_hammer", "": ToolDefs.HAND})
		var out: Dictionary = r.get("output", {})
		t.check(r.get("completed", false) and str(out.get("item", "")) == m[1] and int(out.get("count", 0)) == int(m[2])
			and ColdWork.metal_part(out).get("condition", "") == "annealed", "a bar forged hot makes %d %s, not brittle (%s)" % [int(m[2]), str(m[1]).replace("_", " "), r.get("reason", "")])
		_clear_site(t, a, site, wid)
	t.entities.remove(fid)
