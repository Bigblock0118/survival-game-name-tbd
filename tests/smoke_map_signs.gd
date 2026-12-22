extends RefCounted
## Smoke checks for Block's 2026-12-20 map asks: early maps drawn better
## (MapSurface under the page, MapCanvas's cut-in shorelines, peaks and
## trees, pixel signs), the birch bark map as a live minimap (in the map
## slot since 2026-12-22), and named signs marked by hand (Maps.add_sign, request_map_sign,
## the map screen's sign row). Kept in its own file; run from smoke_test.gd
## with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- maps: new look, bark as a minimap, named signs")
	var a: GameAuthority = t.authority
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the map sign tests")
	a.survival_frozen = true
	t._clear_inv()
	var inv := a.inventory(1)
	var me := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	t._stand(me)

	# --- data and co-op
	var signs := MapSigns.ids()
	t.check(signs.size() >= 10 and signs.has("camp") and signs.has("water") and signs.has("cave") and signs.has("danger") and GameData.errors().is_empty(),
		"the map signs load from data/maps.json (%d signs, no data errors)" % signs.size())
	var marks_ok := true
	for kind in GameData.maps_cfg("marks"):
		if not MapSigns.has(str(GameData.maps_cfg("marks")[kind])):
			marks_ok = false
	t.check(marks_ok, "the marks a map records itself (fires, storage, traps, woodpiles) draw with the same signs")
	t.check(int(Maps.tier_cfg("map_stone")["signs"]) < int(Maps.tier_cfg("map_bark")["signs"]) and int(Maps.tier_cfg("map_bark")["signs"]) < int(Maps.tier_cfg("map_bound")["signs"]),
		"better maps hold more signs a page")
	t.check(ReplicaAuthority.FORWARDED.has("request_map_sign") and ReplicaAuthority.FORWARDED.has("request_map_unsign"),
		"marking and scraping signs are forwarded for co-op clients")

	# --- the bark map in the off hand (Block, 2026-12-20)
	a.give_stack(1, Quality.make_stack("map_bark"))
	t._select("map_bark")
	var r: Dictionary = a.request_offhand_swap(1)
	t.check(r.get("ok", false) and inv["map"][0] != null and str(inv["map"][0]["item"]) == "map_bark" and inv["offhand"][0] == null,
		"F puts the birch bark map in the map slot (Block, 2026-12-22: not the off hand) (%s)" % r.get("reason", ""))
	a.players[1].erase("map_live_at")
	Maps.step_live(a)
	var v := Maps.minimap_view(a, 1)
	t.check(not v.is_empty() and bool(v["live"]) and int(v.get("known", 0)) > 10, "held there it marks itself as you walk and shows as a minimap (%d squares)" % int(v.get("known", 0)))
	r = a.request_quick_move(1, Inventory.MAP_SLOT)
	t.check(r.get("ok", false) and inv["map"][0] == null and t._addr_of("map_bark").begins_with("hotbar"), "shift-click takes it back to the hotbar")

	# --- signs
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("map_bark"))
	t._select("map_bark")
	var addr := Inventory.selected_addr(inv)
	r = a.request_map_sign(1, addr, -1, me.x, me.z, "camp", "Home")
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("blank"), "a blank page takes no signs until it's marked (%s)" % r.get("reason", ""))
	a.give_stack(1, Quality.make_stack("chert_flake"))
	t._select("map_bark")
	r = t._mark_map()
	t.check(r.get("action", "") == "map_update", "the bark map is marked round you")
	r = a.request_map_sign(1, addr, -1, me.x + 5.0, me.z - 3.0, "camp", "  Home camp  ")
	v = Maps.view(a, 1, addr)
	var shown: Array = v["signs"]
	t.check(r.get("ok", false) and shown.size() == 1 and str(shown[0]["icon"]) == "camp" and str(shown[0]["name"]) == "Home camp",
		"a camp sign named Home camp is marked where you clicked (%s)" % r.get("reason", ""))
	r = a.request_map_sign(1, addr, -1, me.x + 5000.0, me.z, "water", "")
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("off the page"), "a spot off the page can't take a sign")
	r = a.request_map_sign(1, addr, -1, me.x, me.z, "nonsense", "")
	t.check(not r.get("ok", true), "only known signs can be marked")
	var cap := int(Maps.tier_cfg("map_bark")["signs"])
	for i in cap - 1:
		a.request_map_sign(1, addr, -1, me.x + i, me.z + 2.0, "food", "Berries %d" % i)
	r = a.request_map_sign(1, addr, -1, me.x, me.z, "water", "")
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("no room") and (Maps.view(a, 1, addr)["signs"] as Array).size() == cap,
		"a bark page holds %d signs, no more (%s)" % [cap, r.get("reason", "")])
	r = a.request_map_sign(1, addr, 0, me.x + 5.0, me.z - 3.0, "cave", "Bear cave")
	v = Maps.view(a, 1, addr)
	t.check(r.get("ok", false) and str(v["signs"][0]["icon"]) == "cave" and str(v["signs"][0]["name"]) == "Bear cave" and (v["signs"] as Array).size() == cap,
		"a sign can be changed in place")
	r = a.request_map_unsign(1, addr, 1)
	v = Maps.view(a, 1, addr)
	t.check(r.get("ok", false) and (v["signs"] as Array).size() == cap - 1, "a sign can be scraped off, making room")
	# Without a tool (or paint) there is nothing to mark with.
	var flake_addr: String = t._addr_of("chert_flake")
	var flake = Inventory.get_slot(inv, flake_addr)
	Inventory._put(inv, flake_addr, null)
	r = a.request_map_sign(1, addr, -1, me.x, me.z, "water", "")
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("need"), "marking a sign needs a tool that can mark the map (%s)" % r.get("reason", ""))
	Inventory._put(inv, flake_addr, flake)
	# Signs scratched on bark fade like its other marks; a touch-up refreshes them.
	var st: Dictionary = Inventory.get_slot(inv, addr)
	var hours0: float = t.clock.hours
	t.clock.hours += 12.0 * 24.0
	Maps.settle(a, st)
	var touched := {}
	for i in 12:
		t.tick(1000)
		touched = a.request_map_touch(1)
		if not touched.get("ok", false) or touched.get("action", "") == "map_touch":
			break
	t.check(touched.get("action", "") == "map_touch", "after 12 days the bark map can be touched up (%s)" % touched.get("reason", ""))
	t.clock.hours += 15.0 * 24.0
	v = Maps.view(a, 1, addr)
	t.check((v["signs"] as Array).size() == cap - 1, "signs touched up 15 days ago still show (27 days since they were made)")
	t.clock.hours += 10.0 * 24.0
	v = Maps.view(a, 1, addr)
	t.check((v["signs"] as Array).is_empty(), "left another 10 days, the scratched signs fade with the rest of the bark map")
	t.clock.hours = hours0
	st.erase("worn_h")

	# --- every tier sets up in both looks (drawing itself is checked by the preview script)
	var views := []
	for id in ["map_stone", "map_bark", "map_slab", "map_bound"]:
		var ms := Quality.make_stack(id)
		ms["q"] = 60.0
		Maps.record(a, 1, ms, me, 0.5)
		Maps.current_page(ms)["signs"] = [{"x": me.x + 3.0, "z": me.z, "icon": "fire", "name": "Fire", "t": t.clock.hours}]
		inv["hotbar"][5] = ms
		views.append(Maps.view(a, 1, "hotbar:5"))
	inv["hotbar"][5] = null
	var built := true
	for px in [1, 2]:
		for vw in views:
			var c := MapCanvas.new()
			c.pixel = px
			c.size = Vector2(240, 240)
			t.root.add_child(c)
			c.show_view(vw)
			if c.get_child_count() != (3 if px > 1 else 2) or c._ground_key == 0:
				built = false
			c.queue_free()
	t.check(built and (views[2]["signs"] as Array).size() == 1, "every map tier sets up in both looks (carved: ground and top; pixel: a small ground view, crisp terrain signs, top)")
	var cv := MapCanvas.new()
	cv.size = Vector2(300, 300)
	cv.view = views[1]
	var spot = cv.to_world(cv.to_local_pt(cv.size, me.x + 3.0, me.z - 4.0))
	t.check(spot != null and (spot as Vector2).distance_to(Vector2(me.x + 3.0, me.z - 4.0)) < 0.5, "a click on the map finds the world spot under it")
	var k1 := MapCanvas._key(views[1])
	var moved: Dictionary = views[1].duplicate()
	moved["arrows"] = []
	t.check(k1 == MapCanvas._key(moved) and k1 != MapCanvas._key(views[2]), "the map's ground redraws only when what it shows changes, not when an arrow moves")
	cv.free()
	t.check(str(Maps.settings().get("look", "")) in ["carved", "pixel"] and MapCanvas.look_pixel(false) >= 1 and MapCanvas.look_pixel(true) >= 1,
		"the map look is set in data/maps.json (carved or pixel)")

	# --- the map screen's sign row
	var panel := MapPanel.new()
	t.root.add_child(panel)
	panel.setup(a)
	t._select("map_bark")
	t.check(panel.open(), "the map screen opens on the bark map")
	var before := (Maps.view(a, 1, addr)["signs"] as Array).size()
	panel._on_map_pressed(Vector2(me.x - 4.0, me.z + 4.0), -1, MOUSE_BUTTON_LEFT)
	panel._pick_icon("water")
	panel._sign_name.text = "Spring"
	panel._mark_sign()
	v = Maps.view(a, 1, addr)
	var last: Dictionary = (v["signs"] as Array).back() if not (v["signs"] as Array).is_empty() else {}
	t.check((v["signs"] as Array).size() == before + 1 and str(last.get("icon", "")) == "water" and str(last.get("name", "")) == "Spring",
		"clicking a spot, picking water and naming it Spring marks it from the map screen")
	panel._on_map_pressed(Vector2(float(last["x"]), float(last["z"])), (v["signs"] as Array).size() - 1, MOUSE_BUTTON_RIGHT)
	t.check((Maps.view(a, 1, addr)["signs"] as Array).size() == before, "right-clicking a sign on the map screen scrapes it off")
	panel.close()
	panel.queue_free()
	t._clear_inv()
	a.survival_frozen = false
