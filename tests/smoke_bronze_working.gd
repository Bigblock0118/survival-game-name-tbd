extends RefCounted
## Smoke checks for bronze step 2 (Block, 2026-12-23: "Let's begin the next
## steps"; questions 3464 to 3466; docs/roadmap/later-ages.md): bronze edges
## whetted on a whetstone held in the off hand.
## Own file so parallel branches don't collide in smoke_test.gd.


static func run(t, _site: Vector3i) -> void:
	print("-- Bronze working: whetting")
	var a: GameAuthority = t.authority
	a.survival_frozen = true
	t._clear_inv()
	_whet(t, a)
	t._clear_inv()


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
