extends RefCounted
## Smoke checks for Block's 2026-12-28 map ask: other players on both maps,
## and edge markers for players and for waypoints (signs set to be shown)
## that are off the part of the map shown (MapMarkers). Run from
## smoke_test.gd with `t` = the smoke test.


static func run(t) -> void:
	var site: Vector3i = t.main_site
	print("-- maps: co-op players, waypoints and edge markers")
	var a: GameAuthority = t.authority
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the map marker tests")
	a.survival_frozen = true
	t._clear_inv()
	var inv := a.inventory(1)
	var me := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	t._stand(me)

	a.give_stack(1, Quality.make_stack("map_bark"))
	t._select("map_bark")
	var r: Dictionary = a.request_offhand_swap(1)   # F puts it in the map slot
	t.check(r.get("ok", false) and inv["map"][0] != null, "the bark map is in the map slot")
	a.players[1].erase("map_live_at")
	Maps.step_live(a)
	a.give_stack(1, Quality.make_stack("chert_flake"))

	# --- waypoints
	r = a.request_map_sign(1, Inventory.MAP_SLOT, -1, me.x + 20.0, me.z, "water", "Spring", true)
	t.check(r.get("ok", false), "a sign can be marked as a waypoint (%s)" % r.get("reason", ""))
	r = a.request_map_sign(1, Inventory.MAP_SLOT, -1, me.x - 20.0, me.z, "food", "Berries")
	var v := Maps.view(a, 1, Inventory.MAP_SLOT)
	t.check(v["ways"].size() == 1 and str(v["ways"][0]["name"]) == "Spring", "only signs set to be shown are pointed to")
	t.check(not v.has("back"), "on the mapped page there is no way back to point")

	# --- other players
	a.add_player(2, me + Vector3(12, 0, 6))
	a.players[2]["name"] = "Ash"
	v = Maps.view(a, 1, Inventory.MAP_SLOT)
	var friend := {}
	for ar in v["arrows"]:
		if int(ar["pid"]) == 2:
			friend = ar
	t.check(not friend.is_empty() and str(friend["name"]) == "Ash" and not bool(friend["now"]), "another player shows on a live map, by name")
	Pvp.set_on(a, true)
	v = Maps.view(a, 1, Inventory.MAP_SLOT)
	t.check(not v["arrows"].any(func(ar): return int(ar["pid"]) == 2), "while players can hurt each other, the others aren't shown")
	Pvp.set_on(a, false)

	# --- edge markers
	var sub := SubViewport.new()
	sub.size = Vector2i(600, 600)
	t.root.add_child(sub)
	var canvas := MapCanvas.new()
	canvas.size = Vector2(250, 250)
	canvas.follow_m = 250.0
	sub.add_child(canvas)
	var kinds := func(marks: Array) -> Array: return marks.map(func(m): return str(m["kind"]))
	canvas.show_view(Maps.view(a, 1, Inventory.MAP_SLOT))
	t.check(MapMarkers.edge_marks(canvas, canvas.size).is_empty(), "nothing sits at the edge while everyone and everything is in the window")
	a.players[2]["pos"] = me + Vector3(900, 0, 0)
	canvas.show_view(Maps.view(a, 1, Inventory.MAP_SLOT))
	var marks := MapMarkers.edge_marks(canvas, canvas.size)
	var inner := MapSurface.inner(canvas.size)
	t.check(kinds.call(marks) == ["player"] and (marks[0]["at"] as Vector2).x > inner.get_center().x + inner.size.x * 0.3
		and str(marks[0]["text"]).begins_with("Ash "), "a player off the minimap to the east sits at its east edge, with the distance (%s)" % str(marks.map(func(m): return m["text"])))
	a.players[2]["pos"] = me + Vector3(0, 0, -900)
	canvas.show_view(Maps.view(a, 1, Inventory.MAP_SLOT))
	marks = MapMarkers.edge_marks(canvas, canvas.size)
	t.check(marks.size() == 1 and (marks[0]["at"] as Vector2).y < inner.get_center().y - inner.size.y * 0.3, "and to the north, at its north edge")

	# Walking off the mapped page: the waypoint and the way back point home.
	t._stand(me + Vector3(1500, 0, 0))
	canvas.show_view(Maps.view(a, 1, Inventory.MAP_SLOT))
	marks = MapMarkers.edge_marks(canvas, canvas.size)
	var west := func(kind: String) -> bool:
		return marks.any(func(m): return str(m["kind"]) == kind and (m["at"] as Vector2).x < inner.get_center().x)
	t.check(west.call("way") and west.call("back"), "walked off the page to the east, the waypoint and the way back to the map are on the west edge (%s)" % str(kinds.call(marks)))
	var ats: Array = marks.map(func(m): return m["at"])
	var apart := true
	for i in ats.size():
		for j in range(i + 1, ats.size()):
			var d: Vector2 = ((ats[i] as Vector2) - (ats[j] as Vector2)).abs()
			if d.x < MapMarkers.GAP.x and d.y < MapMarkers.GAP.y:
				apart = false
	t.check(apart, "markers on the same edge are spread so they can be read")
	# The map screen shows the page: your own arrow goes to the edge.
	canvas.follow_m = 0.0
	canvas.show_view(Maps.view(a, 1, Inventory.MAP_SLOT))
	marks = MapMarkers.edge_marks(canvas, canvas.size)
	t.check(marks.any(func(m): return str(m["kind"]) == "you" and (m["at"] as Vector2).x > inner.get_center().x),
		"on the map screen, off the page to the east you show at its east edge (%s)" % str(kinds.call(marks)))

	sub.queue_free()
	a.players.erase(2)
	t._stand(me)
