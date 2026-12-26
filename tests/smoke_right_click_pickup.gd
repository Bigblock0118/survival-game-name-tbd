extends RefCounted
## Right click picks up what lies on the ground, Shift+right click is the old
## right click (Block, 2026-12-26: "right click should be the pickup item key
## bind", "shift right click would be the place to craft option"; he chose
## "Pick up items everywhere" on a card).


static func run(t) -> void:
	print("-- Right click picks up, Shift+right click places")
	var site: Vector3i = t._find_flat_site(60, 60)
	t._clear_inv()
	var mc := site * 2 + Vector3i(1, 1, 1)
	var at := Vector3(mc.x * 0.5 + 0.25, (mc.y + 1) * 0.5, mc.z * 0.5 + 0.25)
	t._put_player(at + Vector3(0, 0, 1.2))
	t._hold("stick")
	var r: Dictionary = t.authority.request_drop(1, Inventory.selected_addr(t.authority.inventory(1)), 1, at)
	var id := int(r.get("id", -1))
	t.check(r.get("ok", false) and t.entities.get_entity(id).get("type", "") == "item", "a dropped stick lies on the ground as an item")
	var aimed := {"kind": "entity", "id": id, "ground_item": true, "position": at}
	var ground := {"kind": "voxel", "micro": mc, "normal": Vector3i.UP, "position": at}
	t.check(RightClick.picks_up(t.authority, aimed, false), "a right click on a thing lying on the ground picks it up")
	t.check(not RightClick.picks_up(t.authority, aimed, true), "Shift+right click on it is the old right click (place, lay, eat)")
	t.check(not RightClick.picks_up(t.authority, ground, false), "a right click on the ground still places the held item")
	t.check(not RightClick.picks_up(t.authority, {}, false), "a right click on nothing picks nothing up")
	var c := HintCtx.new()
	c.bind(t.authority, t.entities, t.world, t.clock, 1)
	c.look(aimed, t.authority.players[1]["pos"], false)
	var box := InteractionHints.with_context(c, TargetHints.info(c), Vector3.FORWARD)
	var line := ""
	for act in box[2]:
		if str(act[1]).begins_with("Pick up"):
			line = str(act[0])
	t.check(line == "RMB", "the target box says RMB picks it up, got '%s'" % line)
	t.authority.request_interact(1, aimed)
	t.check(t.entities.get_entity(id).is_empty() or Inventory.count_item(t.authority.inventory(1), "stick") > 0, "the pick-up still goes through the authority")
	t.entities.remove(id)
	t._clear_inv()
