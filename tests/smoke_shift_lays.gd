extends RefCounted
## Smoke checks for the fourth fix from the two audits (Block, 2026-12-28;
## docs/roadmap/code-review-fixes.md): Shift+right click always lays craft
## stock down to craft with, a hewn beam, a slab, a chute or a spear too, on
## grass and soft ground too; and the item's own text says which click it is.
## Found by itself.


static func run(t) -> void:
	print("-- Shift+right click lays craft stock")
	var site: Vector3i = t._find_flat_site(60, 60)
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.0))
	_clicks(t, a, site)
	_laid(t, a, site)
	_stopped_by_nothing(t, a, site)
	_words(t, a, site)
	t._clear_inv()
	a.update_player_position(1, saved_pos)


## Which right click the player sends (Player.tap_right_click).
static func _clicks(t, a: GameAuthority, site: Vector3i) -> void:
	var top: Dictionary = t._top_target(site)
	var beam := Quality.make_stack("hewn_beam")
	t.check(RightClick.runs(a, beam, top, false, false) and not RightClick.runs(a, beam, top, true, false),
		"a plain right click builds with a hewn beam, Shift+right click doesn't")
	var store := {"type": "storage", "pos": Vector3(site) + Vector3(0.5, 1, 0.5), "item": Quality.make_stack("bark_box"), "contents": [null, null]}
	var id: int = a.entities.add(store)
	var at := {"kind": "entity", "id": id}
	t.check(not RightClick.runs(a, beam, at, false, false) and RightClick.runs(a, beam, at, false, true),
		"aimed at a store a beam goes in it whatever pitch is set, unless its run is started")
	t.check(not RightClick.lays(a, beam, at, true), "Shift at a store puts it in, it isn't laid there")
	a.entities.remove(id)
	var spear := Quality.make_stack("copper_spear")
	t.check(RightClick.lays(a, spear, top, true) and not RightClick.lays(a, spear, top, false) and not RightClick.lays(a, spear, {}, true),
		"Shift+right click lays a copper spear to re-edge; without Shift, or aimed at nothing, it is thrown")
	t.check(not RightClick.lays(a, Quality.make_stack("fire_hardened_spear") if GameData.has_item("fire_hardened_spear") else null, top, true),
		"a spear that is no craft stock is thrown all the same")


## The authority lays each of them, with Shift.
static func _laid(t, a: GameAuthority, site: Vector3i) -> void:
	var wrong := PackedStringArray()
	var n := 0
	for item: String in GameData.items():
		var own_use := ItemDefs.placeable(item) or Systems.is_kit(item) or Storage.is_placeable(item) or Traps.is_trap_item(item) \
			or Mortars.is_mortar_item(item) or DryingRacks.is_rack_item(item) or Hunting.can_throw(item)
		if GameData.recipes_for_input(item).is_empty() or Smithing.is_piece(item) or not own_use:
			continue
		n += 1
		t._clear_inv()
		var st := Quality.make_stack(item)
		if Crafting.repair_only(item):
			st["dur"] = Durability.max_of(st) * 0.5
		a.inventory(1)["hotbar"][0] = st
		a.inventory(1)["sel"] = 0
		t.tick(1000)
		if Workpieces.lay_refusal(a, 1, st, Workpieces.surface_at(a, t._top_target(site))) != "":
			continue
		var r := a.request_place(1, "", _top(t, site))
		var id := int(r.get("id", -1))
		if str(r.get("action", "")) == "plan":
			continue   # all it makes is a big thing: its outline follows the aim (question 109104)
		if not r.get("ok", false) or str(a.entities.get_entity(id).get("type", "")) != "workpiece":
			wrong.append("%s: %s" % [item, r.get("reason", r.get("action", ""))])
		if id >= 0:
			a.entities.remove(id)
	t.check(wrong.is_empty() and n >= 12, "all %d things that can be built with, set down or thrown are laid down to craft with (%s)" % [n, "; ".join(wrong)])


## Tall grass and soft ground stop a building piece, not stock to craft with.
static func _stopped_by_nothing(t, a: GameAuthority, site: Vector3i) -> void:
	var w: VoxelWorld = t.world
	var was := w.get_block_raw(site.x, site.y, site.z)
	w.set_block(site.x, site.y, site.z, BlockRegistry.id("bog_moss"))
	t._clear_inv()
	a.give(1, "sandstone_slab", 1)
	t._select("sandstone_slab")
	t.tick(1000)
	var r := a.request_place(1, "", t._top_target(site))
	t.check(not r.get("ok", false) and str(r.get("reason", "")).contains("soft"), "a slab isn't built on a bog (%s)" % r.get("reason", ""))
	t.tick(1000)
	r = a.request_place(1, "", _top(t, site))
	t.check(r.get("ok", false), "but it is laid there to work on (%s)" % r.get("reason", ""))
	a.entities.remove(int(r.get("id", -1)))
	w.set_block(site.x, site.y, site.z, was)
	var spot := _grass(a)
	t.check(spot.x >= 0, "found tall grass")
	if spot.x < 0:
		return
	var keep_rule = TallGrass.cfg().get("clear_to_place", true)
	TallGrass.cfg()["clear_to_place"] = true   # the setup turns it off
	t._stand(Vector3(spot.x + 1.5, spot.y + 1, spot.z + 0.5))
	t._clear_inv()
	a.give(1, "hewn_beam", 1)
	t._select("hewn_beam")
	t.tick(1000)
	var top: Dictionary = t._top_target(spot)
	t.check(TallGrass.placing_blocked(a, "hewn_beam", top), "a beam isn't built in tall grass")
	r = a.request_place(1, "", _top(t, spot))
	t.check(r.get("ok", false), "but it is laid there to craft with (%s)" % r.get("reason", ""))
	a.entities.remove(int(r.get("id", -1)))
	TallGrass.cfg()["clear_to_place"] = keep_rule
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.0))


static func _words(t, a: GameAuthority, site: Vector3i) -> void:
	for row in [["hewn_beam", "Shift+right-click it"], ["plank_chute", "Shift+right-click it"], ["copper_spear", "Shift+right-click it"], ["stick", "Right-click it"]]:
		var line := ""
		for l in Quality.describe(Quality.make_stack(row[0])):
			if str(l).contains("onto a surface to craft"):
				line = str(l)
		t.check(line.begins_with(row[1]), "%s: its text says %s (%s)" % [row[0], row[1], line.left(50)])
	var c := HintCtx.new()
	c.bind(a, t.entities, t.world, t.clock, 1)
	for item in ["hewn_beam", "sandstone_slab", "plank_chute", "clay"]:
		t._clear_inv()
		a.give(1, item, 1)
		t._select(item)
		var top: Dictionary = t._top_target(site)
		top["material"] = a.world.get_micro(site.x * 2, site.y * 2 + 1, site.z * 2)
		c.look(top, a.players[1]["pos"], false, PlaceGhost.plan(a, 1, Inventory.held(a.inventory(1)), top))
		var box := InteractionHints.with_context(c, TargetHints.info(c), Vector3.FORWARD)
		var n := 0
		for act in box[2]:
			if act[0] == "Shift+RMB" and str(act[1]).contains("workpiece"):
				n += 1
		t.check(n == 1, "the box under the crosshair says once that Shift lays the %s (%s)" % [item, str(box[2])])


static func _top(t, b: Vector3i) -> Dictionary:
	var d: Dictionary = t._top_target(b)
	d["lay"] = true
	return d


static func _grass(a: GameAuthority) -> Vector3i:
	for z in range(130, 280, 5):
		for x in range(130, 280, 5):
			if not a.world.in_map_column(floori(float(x) / VoxelDefs.CHUNK), floori(float(z) / VoxelDefs.CHUNK)):
				continue
			var y := TallGrass.stand_y(a.world, x, z)
			if y >= 0 and not a.world.is_half_block(x, y, z) and TallGrass.at_block(a, Vector3i(x, y, z)) >= 1.0 \
					and a.entities.within_xz(Vector3(x + 0.5, y + 1, z + 0.5), 2.0, ["fire", "workpiece", "storage"]).is_empty():
				return Vector3i(x, y, z)
	return Vector3i(-1, -1, -1)
