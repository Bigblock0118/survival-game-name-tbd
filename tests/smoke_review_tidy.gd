extends RefCounted
## Smoke checks for the last fix from the two audits (Block, 2026-12-28;
## docs/roadmap/code-review-fixes.md): the crafting list says when a craft
## needs a fire, what doesn't fit beside a finished piece is named, iron left
## in the coals burns by the hours it lay there however fast time runs, a
## split stays on its own side, plain herbs don't promise more for better
## ones, and the Keys tab lists only the hotbar slots there are. Found by itself.


static func run(t) -> void:
	print("-- review tidy-up")
	var a: GameAuthority = t.authority
	a.survival_frozen = true
	t._clear_inv()
	var pack = a.inventory(1)["back"][0]
	a.inventory(1)["back"][0] = null   # the slots counted below are the hands' own
	_fire_named(t, a)
	_sawdust(t, a)
	_split(t, a)
	_burning(t, a)
	_words(t)
	t._clear_inv()
	a.inventory(1)["back"][0] = pack
	a.survival_frozen = false


## Pitch is boiled at a fire: without one near, the list says so.
static func _fire_named(t, a: GameAuthority) -> void:
	var at: Vector3 = a.players[1]["pos"]
	var gone := []
	for f in a.entities.near(at, 12.0, "fire"):
		gone.append([int(f["id"]), str(f["stage"])])
		f["stage"] = "out"
	var e := Crafting.make_workpiece(Quality.make_stack("spruce_resin"), at, "ground")
	var why := CraftChoices.missing_text(a, 1, e, "spruce_pitch")
	t.check(RecipeRequirements.needs_fire("spruce_pitch") and why.contains("a fire beside it"), "the crafting list says pitch needs a fire (%s)" % why)
	var bare := e.duplicate()
	bare.erase("pos")
	t.check(not CraftChoices.missing_text(a, 1, bare, "spruce_pitch").contains("a fire"), "stock still in the hand has no place for one yet")
	var fid: int = a.entities.add({"type": "fire", "pos": at, "stage": "embers", "stage_h": 0.0, "lay": [], "tinder": {}, "cook": []})
	why = CraftChoices.missing_text(a, 1, e, "spruce_pitch")
	t.check(Resin.fire_near(a, at) and not why.contains("a fire"), "and not beside one (%s)" % why)
	a.entities.remove(fid)
	for g in gone:
		a.entities.get_entity(int(g[0]))["stage"] = g[1]
	t.check(not RecipeRequirements.needs_fire("forge_iron_axe_head") and not RecipeRequirements.needs_fire("saw_planks"),
		"forged pieces are heated in a forge first and say so themselves, and planks need no fire")


## Planks sawn with room for them but not for the sawdust.
static func _sawdust(t, a: GameAuthority) -> void:
	t._clear_inv()
	var inv: Dictionary = a.inventory(1)
	var bar: Array = inv["hotbar"]
	for i in bar.size():
		bar[i] = Quality.make_stack("stone_knife")
	bar[1] = null
	inv["offhand"][0] = Quality.make_stack("stone_knife")
	var said := []
	var hear := func(pid: int, text: String) -> void:
		if pid == 1:
			said.append(text)
	a.feedback.connect(hear)
	var e := Crafting.make_workpiece(Quality.make_stack("billet", 1, [{"material": "oak", "condition": "seasoned", "q": 60.0}]), a.players[1]["pos"], "ground")
	e["recipe"] = "saw_planks"
	var id: int = a.entities.add(e)
	Workpieces._finish(a, 1, id, a.entities.get_entity(id), a.held_tool(1), {"ok": true})
	a.feedback.disconnect(hear)
	var line := str(said.back()) if not said.is_empty() else ""
	var dust := ItemDefs.item_name("sawdust").to_lower()
	t.check(a.count_item(1, "plank") == 4 and a.count_item(1, "sawdust") == 0 and line.contains("No room for the %s" % dust), "sawdust that doesn't fit is named as left behind (%s)" % line)
	for d in a.entities.near(a.players[1]["pos"], 3.0, "item"):
		if str((d.get("stack", {}) as Dictionary).get("item", "")) == "sawdust":
			a.entities.remove(int(d["id"]))
	if not a.entities.get_entity(id).is_empty():
		a.entities.remove(id)
	t._clear_inv()


## Half a stack goes to a free slot on the same side, or nowhere.
static func _split(t, a: GameAuthority) -> void:
	var inv: Dictionary = (a.inventory(1) as Dictionary).duplicate(true)
	var bar: Array = inv["hotbar"]
	for i in bar.size():
		bar[i] = Quality.make_stack("stone_knife")
	inv["offhand"][0] = Quality.make_stack("stone_knife")
	bar[0] = Quality.make_stack("stick", 4)
	inv["store"] = [Quality.make_stack("stick", 4), null]
	t.check(InventoryPanel._free_slot(inv, "hotbar", bar[0]) == "", "with your own slots full a split doesn't go into the open store")
	t.check(InventoryPanel._free_slot(inv, "store", inv["store"][0]) == "store:1", "a stack in the store splits inside it")
	inv["store"][1] = Quality.make_stack("stone_knife")
	bar[3] = null
	t.check(InventoryPanel._free_slot(inv, "store", inv["store"][0]) == "", "and not out of it into your hands")
	t.check(InventoryPanel._free_slot(inv, "hotbar", bar[0]) == "hotbar:3", "a free slot of your own takes the half")


## Iron over its burning heat: one burn a heating time, in one long step (time
## runs fast while everyone sleeps) as in many short ones.
static func _burning(t, a: GameAuthority) -> void:
	var tau := float(Smithing.heat_cfg()["fire_tau_h"])
	var burn := float(IronHeat.cfg()["burn_c"])
	var goal := burn + 100.0
	var whole := Smithing.burning_h(20.0, goal, tau * 10.0, tau)
	var parts := 0.0
	var temp := 20.0
	for i in 100:
		parts += Smithing.burning_h(temp, goal, tau * 0.1, tau)
		temp = goal + (temp - goal) * exp(-0.1)
	t.check(absf(whole - parts) < tau * 0.01 and whole > tau and whole < tau * 10.0, "iron burns for the hours it was too hot, in one step or a hundred (%.3f, %.3f)" % [whole, parts])
	t.check(Smithing.burning_h(20.0, burn - 50.0, 5.0, tau) == 0.0 and is_equal_approx(Smithing.burning_h(burn + 20.0, goal, tau, tau), tau), "never in a fire too cool for it, and all the time once it is that hot")


static func _words(t) -> void:
	for id in ["yarrow_leaves", "plantain_leaves", "resin_salve"]:
		var line := " ".join(Remedies.describe(id))
		t.check(line.contains("gives back about") and not line.contains("better made"), "%s has no quality, so nothing better is promised (%s)" % [id, line])
	var slots := 0
	for row in KeyBinds.ACTIONS:
		if str(row[0]).begins_with(KeyBinds.HOTBAR):
			slots += 1
	t.check(slots == Inventory.hotbar_slots(), "the Keys tab lists the %d hotbar slots there are (%d)" % [Inventory.hotbar_slots(), slots])
