extends RefCounted

const Join = preload("res://tests/hand_join_helper.gd")


static func run(t: SceneTree) -> void:
	var a: GameAuthority = t.authority
	var frozen := a.survival_frozen
	a.survival_frozen = true
	t.check(ReplicaAuthority.FORWARDED.has("request_hand_take_apart"), "take apart forwarded")
	round_trip(t, a)
	a.survival_frozen = frozen


static func round_trip(t: SceneTree, a: GameAuthority) -> void:
	t._clear_inv()
	var inv := a.inventory(1)
	inv["sel"] = 0
	inv["hotbar"][0] = Quality.make_stack("haft")
	inv["hotbar"][0]["q"] = 64.0
	inv["offhand"][0] = Quality.make_stack("stone_axe_head")
	inv["offhand"][0]["q"] = 72.0
	inv["hotbar"][3] = Quality.make_stack("chert_flake")
	var expected := [inv["hotbar"][0].duplicate(true), inv["offhand"][0].duplicate(true), Quality.make_stack("spruce_pitch")]
	inv["hotbar"][2] = expected[2].duplicate(true)
	var audit: Script = load("res://tests/smoke_no_free_items.gd")
	var before: Dictionary = audit.ledger(a, a.players[1]["pos"])
	var res := Join._hold(t, a, 1)
	t.check(res.has("piece"), "seated head")
	Join._to_off(inv, "hotbar:2")
	res = Join._hold(t, a, 1)
	t.check(res.has("piece"), "glued head")
	t.tick(5000)
	inv["offhand"][0] = Inventory.remove(inv, Inventory.selected_addr(inv), 1)
	inv["sel"] = 3
	t.check(not a.request_hand_take_apart(1).get("ok", false), "occupied hand blocks disassembly")
	inv["sel"] = 0
	t.check(a.request_hand_take_apart(1).get("ok", false), "empty hand takes piece apart")
	t.tick(5000)
	t.check(not a.request_hand_take_apart(1).get("ok", false), "replay returns nothing")
	t.check(audit.gains(before, audit.ledger(a, a.players[1]["pos"])).is_empty(), "no extra parts in pack or on ground")
	for pair: Array in Inventory.stacks(inv):
		expected.erase(pair[1])
	t.check(expected.is_empty(), "original stacks including quality and glue returned")
	t._clear_inv()
