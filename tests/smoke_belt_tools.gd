extends RefCounted
## Smoke checks for the sixth fix from the two audits (Block, 2026-12-28;
## docs/roadmap/code-review-fixes.md): a tool hanging on the worn belt counts
## as carried wherever a tool is looked for (the crafting list, work in the
## hands, lifting hot metal, striking a light, oiling), is worn there, is
## never used up as a part, and a quick move takes it off the belt. Found by
## itself.

const JOINS := preload("res://tests/smoke_hand_joins.gd")


static func run(t) -> void:
	print("-- tools on the belt count")
	var a: GameAuthority = t.authority
	a.survival_frozen = true
	t._clear_inv()
	var inv: Dictionary = a.inventory(1)
	var i := Inventory.WORN_SLOTS.find(Belt.SLOT)
	var was = inv["worn"][i]
	inv["sel"] = 0
	inv["worn"][i] = Quality.make_stack("leather_belt")
	_looked_for(t, a, inv)
	_worked_with(t, a, inv)
	_moved(t, a, inv)
	t._clear_inv()
	inv["worn"][i] = was
	inv["offhand"][0] = null
	a.survival_frozen = false


static func _looked_for(t, a: GameAuthority, inv: Dictionary) -> void:
	var h := Belt.hangs(inv)
	var carve := {"tool": "carve"}
	t.check(not RecipeRequirements.carries_tool(a, 1, carve) and HandAssembly.best_tool(a, 1, carve).is_empty() and Workpieces.optional_unmet(a, 1, carve) != "",
		"with an empty belt there is nothing to carve with")
	h[0] = JOINS._stack("stone_knife", 60.0)
	t.check(RecipeRequirements.carries_tool(a, 1, carve) and Workpieces.optional_unmet(a, 1, carve) == "", "a knife on the belt counts for the crafting list and for optional steps")
	t.check(str(HandAssembly.best_tool(a, 1, carve).get("addr", "")) == "belt:0", "and for work in the hands")
	var have := RecipeRequirements.carried(a, 1)
	t.check(have.has("stone_knife") and int(have["stone_knife"]) == 0 and Inventory.count_item(inv, "stone_knife") == 0 and Inventory.take_item(inv, "stone_knife", 1).is_empty() and h[0] != null,
		"it is there to work with, never to be used up as a part")
	inv["hotbar"][3] = JOINS._stack("stone_knife", 80.0)
	t.check(str(HandAssembly.best_tool(a, 1, carve).get("addr", "")) == "hotbar:3", "a better one on the hotbar still goes first")
	inv["hotbar"][3] = null
	h[1] = Quality.make_stack("bark_pouch")
	t.check(not Inventory.with_belt(inv).any(func(p: Array) -> bool: return str(p[0]) == "belt:1"), "a pouch on it isn't a tool")
	h[1] = null
	t.check(Smithing.tongs(a, 1) == "" and Smelting.pour_tongs(inv) == "", "no tongs carried")
	h[1] = Quality.make_stack("tongs")
	t.check(Belt.refuse(inv, h[1]) == "" and Smithing.tongs(a, 1) == "tongs" and Smelting.pour_tongs(inv) == "belt:1", "tongs on the belt lift hot metal and the crucible")
	h[1] = null
	t.check(Ice.breaker(a, 1) == "stone_knife", "and a tool there breaks the ice")


## Joined in the hands with the knife on the belt: it wears there, and breaks.
static func _worked_with(t, a: GameAuthority, inv: Dictionary) -> void:
	var h := Belt.hangs(inv)
	h[0] = JOINS._stack("stone_knife", 60.0)
	var full := int(h[0]["dur"])
	inv["hotbar"][0] = JOINS._stack("stone_axe_head", 70.0)
	inv["offhand"][0] = JOINS._stack("haft", 60.0)
	JOINS._work(t, a, 6)
	t.check(HandAssembly.is_piece(inv["hotbar"][0]) and h[0] != null and (int(h[0]["dur"]) < full or float(h[0].get("wear_acc", 0.0)) > 0.0),
		"a head is seated with the knife on the belt, and the knife wears")
	h[0]["dur"] = 1
	HandAssembly._wear_carried(a, 1, "belt:0", {}, 500.0)
	t.check(Belt.hangs(inv)[0] == null, "worn out, it breaks there and its loop is free")
	inv["hotbar"][0] = null
	inv["offhand"][0] = null


static func _moved(t, a: GameAuthority, inv: Dictionary) -> void:
	t._clear_inv()
	var h := Belt.hangs(inv)
	h[0] = JOINS._stack("stone_knife", 60.0)
	inv["back"][0] = null
	t.tick(1000)
	var r := a.request_quick_move(1, "belt:0")
	t.check(r.get("ok", false) and h[0] == null and Inventory.count_item(inv, "stone_knife") == 1, "a quick move takes a tool off the belt with no basket worn (%s)" % r.get("reason", ""))
	h[0] = JOINS._stack("stone_knife", 60.0)
	for k in (inv["hotbar"] as Array).size():
		inv["hotbar"][k] = Quality.make_stack("granite_rubble")
	t.tick(1000)
	r = a.request_quick_move(1, "belt:0")
	t.check(not r.get("ok", false) and h[0] != null and not str(r.get("reason", "")).contains("basket"), "with no room it stays, and says so (%s)" % r.get("reason", ""))
	h[0] = null
