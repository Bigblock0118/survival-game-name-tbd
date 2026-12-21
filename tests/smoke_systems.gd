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
	for want in [Mills.TYPE, DriveTrain.TYPE, Machines.TYPE, JuicePress.TYPE]:
		t.check(want in types, "%s is registered" % want)
	for ty in types:
		for key in ["aabb", "interact", "hint", "mesh"]:
			t.check(Systems.hook(ty, key).is_valid(), "%s has its %s hook" % [ty, key])
		if ty in [Mills.TYPE, DriveTrain.TYPE, Machines.TYPE, JuicePress.TYPE]:   # the four moved in: as before (a newer system sets only the flags it needs)
			t.check(Systems.flag(ty, "takes") and Systems.flag(ty, "take_up") and Systems.flag(ty, "redraw"),
				"%s takes right-clicked things, comes up on hold E and is drawn again when it changes" % ty)
		t.check(not ty in RightClick.TAKES and not ty in TakeUp.TYPES, "%s is no longer named in the shared lists" % ty)
	t.check(Systems.steps(Mills.TYPE) and Systems.steps(Machines.TYPE) and not Systems.steps(DriveTrain.TYPE) and not Systems.steps(JuicePress.TYPE),
		"mills and machines have a curing step, shafts and the press none (as before)")
	t.check(Systems.of("tree").is_empty() and not Systems.owns("fire") and Systems.aabb_of({"type": "fire", "pos": Vector3.ZERO}) == AABB(),
		"types no system registered are left to the dispatchers' own lines")
	for item in [Mills.WATER_ITEM, Mills.WIND_ITEM, DriveTrain.SHAFT_ITEM, DriveTrain.GEAR_ITEM, DriveTrain.PULLEY_ITEM, JuicePress.ITEM]:
		t.check(Systems.is_kit(item), "%s is a registered kit" % item)
	for item in Machines.ITEMS:
		t.check(Systems.is_kit(str(item)), "%s is a registered kit" % item)
	t.check(not Systems.is_kit("stick") and not Systems.is_kit("cordage"), "a stick or a rope is no system's kit")
	t.check(Systems.view_scripts() == [MillViews, DriveViews], "the mills' and the shafts' views, once each, in registry order")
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
