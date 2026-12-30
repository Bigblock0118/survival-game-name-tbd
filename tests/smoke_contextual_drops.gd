extends RefCounted
## Live Q wording for loose stock beside workpiece and storage actions.

const EXAMPLES := {
	"stick": "stick",
	"billet": "piece of raw timber",
	"kindling": "piece of kindling",
	"birch_bark": "piece of birch bark",
	"nettle_stalks": "nettle stalk",
	"clay": "lump of clay",
	"storage_basket": "basket",
	"firewood": "piece of firewood",
}


static func run(t) -> void:
	var site: Vector3i = t._find_flat_site(135, 165)
	t.check(site != Vector3i(-1, -1, -1), "found flat ground for the live loose-drop hints")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved: Vector3 = a.players[1]["pos"]
	t._clear_inv()
	var at := Vector3(site) + Vector3(0.25, 1.0, 0.25)
	var work_at := at + Vector3(2.0, 0.0, 0.0)
	var box_at := at + Vector3(4.0, 0.0, 0.0)
	var work: int = a.entities.add(Crafting.make_workpiece(Quality.make_stack("stick"), work_at, "ground"), true)
	var store: int = a.entities.add({"type": "storage", "pos": box_at, "item": Quality.make_stack("bark_box"), "by": 1}, true)
	var ground: Dictionary = t._top_target(site)
	var micro: Vector3i = ground["micro"]
	ground["material"] = t.world.get_micro(micro.x, micro.y, micro.z)
	ground["position"] = at
	var targets := [
		ground,
		{"kind": "entity", "id": work, "position": work_at},
		{"kind": "entity", "id": store, "position": box_at},
	]
	var c := HintCtx.new()
	c.bind(a, t.entities, t.world, t.clock, 1)
	for item: String in EXAMPLES:
		t._hold(item)
		var rows: Array = []
		for target: Dictionary in targets:
			var feet: Vector3 = target["position"] + Vector3(0.0, 0.0, 1.8)
			t._put_player(feet)
			c.look(target, feet, false, PlaceGhost.plan(a, 1, c.held(), target))
			rows.append(InteractionHints.with_context(c, TargetHints.info(c), Vector3.FORWARD)[2])
		var loose := "Set down one %s loose" % EXAMPLES[item]
		var ahead := loose + " in front of you"
		t.check(rows[0].has(["Q", loose, true]) and rows[1].has(["Q", ahead, true]) and rows[2].has(["Q", ahead, true]),
			"%s has the named Q action over ground, a workpiece, and a storage box" % item)
		if item == "clay":
			t.check(rows[0].has(["RMB", "Place the raw clay", true]) and rows[0].has(["Shift+RMB", "Lay one as a workpiece", true]),
				"clay still distinguishes placing from laying out craft stock")
		if item == "storage_basket":
			t.check(rows[0].has(["RMB", "Set the coiled grass storage basket down here as storage", true])
				and rows[1].has(["RMB", "Set it down on top of the ground.", false]),
				"the basket can become storage on clear ground, with a placement refusal over a workpiece")
		if item == "stick":
			t.check(rows[2].has(["RMB", "Put the stick in", true]) and rows[2].has(["E", "Open it", true]),
				"the storage box still shows put-in and open alongside Q")
			var stored := a.request_place(1, "", targets[2])
			t.check(stored.get("action", "") == "store" and a.count_item(1, "stick") == 0, "right-click still puts the stick in the box")
	_check_crowded_drop(t, c, ground)
	t.entities.remove(work)
	t.entities.remove(store)
	t._clear_inv()
	t._put_player(saved)


static func _check_crowded_drop(t, c: HintCtx, target: Dictionary) -> void:
	var a := c.authority
	var at: Vector3 = target["position"]
	var feet := at + Vector3(0.0, 0.0, 1.2)
	t._put_player(feet)
	var made: Array[int] = []
	for item in ["bone", "chert", "stick", "chert_flake"]:
		t._hold(item)
		var drop := a.request_drop(1, Inventory.selected_addr(a.inventory(1)), 1, at)
		if drop.get("ok", false):
			made.append(int(drop["id"]))
	t._hold("clay")
	c.look(target, feet, false)
	var rows: Array = InteractionHints.with_context(c, TargetHints.info(c), Vector3.FORWARD)[2]
	var refused := a.request_drop(1, Inventory.selected_addr(a.inventory(1)), 1, at)
	var why := str(refused.get("reason", ""))
	t.check(made.size() == 4 and not refused.get("ok", true) and why.contains("No room") and rows.has(["Q", why, false]),
		"a crowded block still shows the same disabled Q refusal returned by authority")
	for id in made:
		t.entities.remove(id)
