extends RefCounted
## Smoke checks for the registry of placed-thing systems (Systems; Block,
## question 1603): each registered type answers every shared dispatcher
## (reach box, E, hold E, right-click, kit placing, curing, the target box,
## the views) the way its own lines there used to, and the shared lists no
## longer name it. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test. Sets up all it
## needs itself.


static func run(t) -> void:
	print("-- System registry: registered systems answer every shared dispatcher")
	var types := Systems.types()
	var moved := [Mills.TYPE, DriveTrain.TYPE, Machines.TYPE, JuicePress.TYPE, Sluices.TYPE, Pounding.TYPE, Compost.TYPE]
	for want in moved:
		t.check(want in types, "%s is registered" % want)
	for ty in types:
		for key in ["aabb", "interact", "hint", "mesh"]:
			if key == "hint" and ty == Compost.TYPE:
				continue   # the compost bin never had target box lines of its own
			t.check(Systems.hook(ty, key).is_valid(), "%s has its %s hook" % [ty, key])
		if ty in moved:   # the systems moved in: as before (a newer system sets only the flags it needs)
			t.check(Systems.flag(ty, "takes") and Systems.flag(ty, "take_up") and Systems.flag(ty, "redraw"),
				"%s takes right-clicked things, comes up on hold E and is drawn again when it changes" % ty)
		t.check(not ty in RightClick.TAKES and not ty in TakeUp.TYPES, "%s is no longer named in the shared lists" % ty)
	# Drive pieces have one since automation step 2: a full-bin trip throws
	# itself and a flywheel keeps its reading (DriveParts.step).
	t.check(Systems.steps(Mills.TYPE) and Systems.steps(Machines.TYPE) and Systems.steps(DriveTrain.TYPE) and Systems.steps(Treadwheels.TYPE) and not Systems.steps(JuicePress.TYPE),
		"mills, machines, drive pieces and treadwheels have a curing step, the press none")
	t.check(Systems.steps(Sluices.TYPE) and Systems.steps(Compost.TYPE) and not Systems.steps(Pounding.TYPE),
		"the sluice and the compost bin have a curing step, threshing floors and crushing stones none (as before; question 1650)")
	t.check(Systems.hook(Pounding.TYPE, "work").is_valid() and not Systems.hook(Sluices.TYPE, "work").is_valid(),
		"threshing floors and crushing stones are worked with the left button through the registry")
	t.check(Systems.of("tree").is_empty() and not Systems.owns("fire") and Systems.aabb_of({"type": "fire", "pos": Vector3.ZERO}) == AABB(),
		"types no system registered are left to the dispatchers' own lines")
	for item in [Mills.WATER_ITEM, Mills.WIND_ITEM, DriveTrain.SHAFT_ITEM, DriveTrain.GEAR_ITEM, DriveTrain.PULLEY_ITEM, JuicePress.ITEM]:
		t.check(Systems.is_kit(item), "%s is a registered kit" % item)
	for item in Machines.ITEMS:
		t.check(Systems.is_kit(str(item)), "%s is a registered kit" % item)
	t.check(not Systems.is_kit("stick") and not Systems.is_kit("cordage"), "a stick or a rope is no system's kit")
	for item in [Sluices.ITEM, str(Pounding.kind_cfg(Pounding.STONE).get("item", "")), str(Pounding.kind_cfg(Pounding.QUERN).get("item", ""))]:
		t.check(item != "" and Systems.is_kit(item), "%s is a registered kit" % item)
	t.check(Systems.kit_needs_clear_ground(str(Pounding.kind_cfg(Pounding.STONE).get("item", ""))) and not Systems.kit_needs_clear_ground(Sluices.ITEM),
		"a crushing stone needs tall grass cleared first, a sluice (set in water) doesn't")
	_order(t)
	t.check(Systems.view_scripts() == [MillViews, DriveViews, ChuteViews, PoleLatheViews, PeopleViews], "the mills', the shafts', the chutes', the pole lathes' and the bands' people's views, once each, in registry order")
	_dispatch(t)
	_views(t)


## The authority's dispatchers send a registered type to its own functions.
static func _dispatch(t) -> void:
	var a: GameAuthority = t.authority
	var base: Vector3 = a.players[1]["pos"] + Vector3(0.6, 0, 0)
	var press := {"type": JuicePress.TYPE, "pos": base, "yaw": 0.0, "stack": Quality.make_stack(JuicePress.ITEM),
		"load": {}, "work": 0.0, "pulp": {}, "trough": {}}
	var id := a.entities.add(press)
	var e := a.entities.get_entity(id)
	t.check(EntityManager.aabb_of(e) == PressVoxels.aabb(e), "the press's reach box comes from its own helper")
	t.check(RightClick.target_takes(a, {"kind": "entity", "id": id}), "right-clicking onto the press is sent")
	t.check(TakeUp.holds(e), "hold E works on the press")
	t.check(a.swing_seconds(1, {"kind": "entity", "id": id}) == 0.0, "an empty press has no crank work")
	e["load"] = {"item": "berry_mash", "count": 1}
	t.check(is_equal_approx(a.swing_seconds(1, {"kind": "entity", "id": id}), JuicePress.turn_seconds()),
		"a loaded press is cranked at its own pace")
	e["load"] = {}
	var before := a.count_item(1, JuicePress.ITEM)
	var res := a.request_take_up(1, {"kind": "entity", "id": id})
	t.check(bool(res.get("ok", false)) and a.entities.get_entity(id).is_empty() and a.count_item(1, JuicePress.ITEM) == before + 1,
		"hold E takes the empty press up through its own E (%s)" % str(res))
	Inventory.take_item(a.inventory(1), JuicePress.ITEM, 1)


## EntityViews draws, restyles and forgets registered types through the
## registry, with one view helper per system view.
static func _views(t) -> void:
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	t.get_root().add_child(ents)
	t.get_root().add_child(views)
	t.check(views.system_view(MillViews) is MillViews and views.system_view(DriveViews) is DriveViews, "a view keeps one helper per system view")
	var mid := ents.add({"type": Mills.TYPE, "kind": "wind", "pos": Vector3(0, 10, 0), "yaw": 0.3, "w": 800.0, "load": {}, "done": []}, false)
	var node: Node3D = views._nodes.get(mid)
	t.check(node != null and node.has_node("buck/sails"), "a mill is drawn by its own view helper")
	var mill_views: MillViews = views.system_view(MillViews)
	t.check(not mill_views.is_empty(), "and the helper keeps it to turn")
	ents.get_entity(mid)["w"] = 0.0
	ents.changed(mid)
	t.check(views._nodes.get(mid) == node, "a mill's power change keeps its node (only the speed changes)")
	var sid := ents.add({"type": DriveTrain.TYPE, "kind": "shaft", "axis": "x", "item": DriveTrain.SHAFT_ITEM,
		"stack": Quality.make_stack(DriveTrain.SHAFT_ITEM), "pos": Vector3(3, 10, 0)}, false)
	var snode: Node3D = views._nodes.get(sid)
	t.check(snode != null and snode.has_node("frame"), "a shaft is drawn by the shafts' view helper")
	ents.changed(sid)
	t.check(views._nodes.get(sid) != snode, "a changed shaft is drawn again, as before")
	views._process_system_views(0.1)
	ents.remove(mid)
	t.check(mill_views.is_empty(), "a mill taken away is forgotten by its view helper")
	views.queue_free()
	ents.queue_free()


## The kits and the floor moved in (question 1650) are now tried later in
## PlaceUses.route than their old lines were: no item they take is wanted by
## a check that now comes first, so every right-click goes where it did.
static func _order(t) -> void:
	var bins := 0
	var stones := 0
	var floors := 0
	var clash: Array = []
	for item in GameData.items():
		var id := str(item)
		var kit := Pounding.is_stone_item(id) or Compost.is_bin_item(id)
		var floor := Pounding.works(Pounding.FLOOR, id)
		if not kit and not floor:
			continue
		if Compost.is_bin_item(id):
			bins += 1
		if Pounding.is_stone_item(id):
			stones += 1
		if floor:
			floors += 1
		if Bees.is_hive_item(id) or Embers.is_ember(id) or DryingRacks.is_rack_item(id) or Storage.is_placeable(id) \
				or HotStones.is_pit_liner(id) or Panning.is_pan(id):
			clash.append(id)
		if floor and (Husbandry.is_live_item(id) or Traps.is_trap_item(id) or Storage.is_lining(id) or Mortars.is_mortar_item(id)
				or Sluices.is_sluice_item(id) or Systems.is_kit(id)):
			clash.append(id)
	t.check(bins > 0 and stones >= 2 and floors > 0 and clash.is_empty(),
		"no compost bin, pounding stone or threshing floor item (%d, %d, %d) is wanted by a right-click check now tried before it (%s)" % [bins, stones, floors, str(clash)])
