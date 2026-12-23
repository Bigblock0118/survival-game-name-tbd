extends RefCounted
## Smoke checks for maps that cover much more ground (asked for by Block,
## 2026-12-23: "make all maps much larger"; questions 2800 to 2802): pages 4
## times as wide with the same square size, live maps laying their next page
## by themselves up to a cap, the minimap showing about 256 m round you, the
## map screen's zoom and pan, and the page drawn in kept tiles of which only
## the changed ones are drawn again. Kept in its own file; run from
## smoke_test.gd with `t` = the smoke test.

const OLD_SIDE := {"map_stone": 160.0, "map_bark": 224.0, "map_slab": 320.0, "map_bound": 512.0}   # best-quality page sides before question 2800
const OLD_CELLS := {"map_stone": 12, "map_bark": 16, "map_slab": 24, "map_bound": 32}


static func _grid(n: int, k: int) -> PackedByteArray:
	var g := PackedByteArray()
	g.resize(n * n)
	g.fill(k)
	return g


static func run(t, site: Vector3i) -> void:
	print("-- maps that cover much more ground (questions 2800-2802)")
	var a: GameAuthority = t.authority
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the map coverage tests")
	a.survival_frozen = true
	t._clear_inv()
	var inv := a.inventory(1)
	var me := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	t._stand(me)

	# --- question 2800: 4 times wider, the same square size
	var wider := true
	for id in OLD_SIDE:
		var cfg := Maps.tier_cfg(id)
		var side := Maps.side_for(id, 100.0)
		var sq := side / int(cfg["cells"])
		var old_sq := float(OLD_SIDE[id]) / int(OLD_CELLS[id])
		if not is_equal_approx(side, float(OLD_SIDE[id]) * 4.0) or absf(sq - old_sq) > 0.01:
			wider = false
	t.check(wider, "every map's page is 4 times as wide as before with the same square size (a good slab page is %s)" % Units.length(Maps.side_for("map_slab", 100.0), 0))
	t.check(Maps.auto_cap("map_bark") >= 2 and Maps.auto_cap("map_slab") > Maps.auto_cap("map_bark") and Maps.auto_cap("map_stone") == 0 and Maps.auto_cap("map_bound") == 0,
		"live maps lay pages by themselves (bark %d, slab %d); stone and bound pages don't" % [Maps.auto_cap("map_bark"), Maps.auto_cap("map_slab")])

	# --- question 2802: the next page laid by itself, edge to edge, up to the cap
	var slab := Quality.make_stack("map_slab")
	Maps.record(a, 1, slab, me, 0.0)
	var p0 := Maps.page(slab, 0)
	var side := float(p0["side"])
	var c0 := Vector2(float(p0["c"][0]), float(p0["c"][1]))
	t.check(Maps.page_count(slab) == 1 and Maps.page_at(slab, me.x, me.z) == 0, "a new slab map has the one page it was first marked on")
	var j := Maps._lay_page(slab, Vector3(c0.x + side * 0.7, 0, c0.y - side * 1.2))
	var pj := Maps.page(slab, j)
	t.check(j == 1 and is_equal_approx(float(pj["c"][0]), c0.x + side) and is_equal_approx(float(pj["c"][1]), c0.y - side)
		and is_equal_approx(float(pj["side"]), side) and int(pj["n"]) == int(p0["n"]),
		"the next page lies on the first page's grid, edge to edge, the same size (%s)" % [pj["c"]])
	t.check(Maps.page_at(slab, c0.x + side, c0.y - side) == 1 and Maps.page_at(slab, c0.x + side * 3.0, c0.y) == -1,
		"each spot finds the page that holds it, or none")
	var k := 2
	while Maps._lay_page(slab, Vector3(c0.x + side * (k + 2), 0, c0.y)) >= 0:
		k += 1
	t.check(Maps.page_count(slab) == Maps.auto_cap("map_slab"), "a slab map holds up to %d pages" % Maps.auto_cap("map_slab"))
	t.check(Maps.record(a, 1, slab, Vector3(c0.x - side * 5.0, me.y, c0.y + side * 5.0), 0.0) == -2, "a full map marks no new land (the stroke says it is full)")
	t.check(Maps.describe(slab).contains("by itself"), "the item details say the map lays its pages by itself")

	# --- the live minimap walks onto the next page and draws across the edge
	t._clear_inv()
	var live := Quality.make_stack("map_slab")
	inv["map"][0] = live
	a.players[1].erase("map_live_at")
	Maps.step_live(a)
	var lp0 := Maps.page(live, 0)
	var lside := float(lp0["side"])
	var edge := Vector3(float(lp0["c"][0]) + lside * 0.5 + 6.0, me.y, me.z)
	a.players[1]["pos"] = edge
	Maps.step_live(a)
	var v := Maps.minimap_view(a, 1)
	t.check(Maps.page_count(live) == 2 and int(v["page"]) == 1, "walking off the page, the minimap map lays the next one and shows it")
	var sheet_pages := []
	for sh in v.get("sheets", []):
		sheet_pages.append(int(sh["page"]))
	t.check(sheet_pages.has(0) and sheet_pages.has(1), "near the edge the minimap gets both pages to draw across it")
	a.players[1]["pos"] = Vector3(edge.x + lside * 0.5, me.y, me.z)
	v = Maps.minimap_view(a, 1)
	sheet_pages.clear()
	for sh in v.get("sheets", []):
		sheet_pages.append(int(sh["page"]))
	t.check(sheet_pages == [1], "in the middle of the new page only that page is drawn")
	t.check(Maps.mark_auto(a, 1, "fell", Vector3(edge.x + 20.0, me.y, me.z)) and Maps.mark_auto(a, 1, "fell", me), "where you fell is marked on whichever page holds the spot")
	var fells := 0
	for pg in Maps.data(live)["pages"]:
		for sg in pg.get("signs", []):
			if str(sg.get("auto", "")) == "fell":
				fells += 1
	t.check(fells == 1, "one 'Where I fell' sign across all the pages, the newest kept")
	a.players[1]["pos"] = me
	t._stand(me)

	# --- views: the grid is shared, not copied, and faded bark is kept by the hour
	var g0: PackedByteArray = Maps.current_page(live)["grid"]
	var lv := Maps.view(a, 1, Inventory.MAP_SLOT)
	t.check(int(lv["known"]) == g0.size() - g0.count(Maps.UNKNOWN) and lv["grid"] == g0, "the view counts the marked squares and shows the page's own grid")
	var bark := Quality.make_stack("map_bark")
	Maps.record(a, 1, bark, me, 0.0)
	var bp := Maps.page(bark, 0)
	var fade_h := float(Maps.tier_cfg("map_bark")["fade_days"]) * 24.0
	var s1: Array = Maps._shown(a, bp, fade_h)
	var s2: Array = Maps._shown(a, bp, fade_h)
	t.check(s1 == s2 and int(s1[1]) > 0 and int(s1[2]) == 0, "a bark page's shown squares are worked out once an hour, not every frame")
	var h0: float = t.clock.hours
	t.clock.hours += fade_h + 1.0
	var s3: Array = Maps._shown(a, bp, fade_h)
	t.check(int(s3[1]) == 0 and int(s3[2]) == int(s1[1]), "and still fade when the days have passed")
	t.clock.hours = h0

	# --- drawing: only changed tiles are drawn again
	var n := 96
	var old := {"n": n, "grid": _grid(n, Maps.OPEN), "h": _grid(n, 30), "tr": _grid(n, 0)}
	var one: Dictionary = old.duplicate()
	var g1: PackedByteArray = (old["grid"] as PackedByteArray).duplicate()
	g1[40 * n + 40] = Maps.WATER   # square (40, 40): inside tile (2, 2), away from its edges
	one["grid"] = g1
	var corner: Dictionary = old.duplicate()
	var g2: PackedByteArray = (old["grid"] as PackedByteArray).duplicate()
	g2[48 * n + 48] = Maps.WATER   # square (48, 48): the corner of four tiles
	corner["grid"] = g2
	var c1 := MapCanvas.changed_tiles(old, one)
	var c2 := MapCanvas.changed_tiles(old, corner)
	t.check(MapCanvas.changed_tiles(old, old.duplicate()).is_empty() and c1 == [Vector2i(2, 2)] and c2.size() == 4,
		"one changed square redraws its tile only, or the 4 tiles round a corner it sits on (%s, %s)" % [c1, c2])

	# --- question 2801: the minimap shows about 256 m round you
	var mv := {"item": "map_slab", "tier": 3, "q": 70.0, "ochre": false, "page": 0, "pages": 1, "records": ["water", "rock", "hills", "forest"], "hill_y": 42,
		"live": true, "wear": 0.0, "anchored": true, "side": 1280.0, "n": n, "c": [0, 0], "grid": _grid(n, Maps.FOREST), "h": _grid(n, 30), "tr": _grid(n, 0),
		"marks": [], "signs": [], "arrows": [{"x": 100.0, "z": -50.0, "yaw": 0.0, "color": Color.RED, "pid": 1, "age_h": 0.0, "now": true}]}
	var mini := MapCanvas.new()
	mini.size = Vector2(210, 210)
	mini.follow_m = float(Maps.settings().get("minimap_m", 0.0))
	t.root.add_child(mini)
	mini.show_view(mv)
	var w := mini.window()
	t.check(is_equal_approx(float(w[1]), 256.0) and (w[0] as Vector2).is_equal_approx(Vector2(100, -50)), "the minimap is a window of 256 m round your arrow (Block, question 2801)")
	var far_spot = mini.to_world(MapSurface.inner(mini.size).position + Vector2(1, 1))
	t.check(far_spot != null and (far_spot as Vector2).distance_to(Vector2(100, -50)) < 190.0 and (far_spot as Vector2).distance_to(Vector2(100, -50)) > 150.0,
		"its corner is about 128 m each way from you")
	var total := ceili(float(n) / MapCanvas.TILE) * ceili(float(n) / MapCanvas.TILE)
	t.check(mini.tile_count() > 0 and mini.tile_count() < total / 2 and mini.tiles_waiting() == mini.tile_count(),
		"only the tiles in sight are made (%d of the page's %d), waiting to be drawn" % [mini.tile_count(), total])
	mini._process(0.016)
	t.check(mini.tiles_waiting() < mini.tile_count(), "a frame starts drawing them, nearest first, from the shared budget")
	mini.queue_free()

	# --- the map screen: the whole page, zoomed with the wheel and dragged
	var screen := MapCanvas.new()
	screen.size = Vector2(520, 520)
	screen.interactive = true
	t.root.add_child(screen)
	var sv: Dictionary = mv.duplicate()
	sv["live"] = false
	screen.show_view(sv)
	t.check(is_equal_approx(float(screen.window()[1]), 1280.0), "the map screen opens on the whole page")
	var at := Vector2(400, 300)
	var spot_before = screen.to_world(at)
	screen.zoom_at(at, 4.0)
	var spot_after = screen.to_world(at)
	t.check(is_equal_approx(float(screen.window()[1]), 320.0) and spot_before != null and spot_after != null and (spot_before as Vector2).distance_to(spot_after as Vector2) < 1.0,
		"the wheel zooms in round the pointer, the spot under it staying put")
	screen.pan = Vector2(5000, 5000)
	screen._clamp_pan()
	t.check(screen.pan.x <= 480.1 and screen.pan.y <= 480.1, "a drag can't move the window off the page")
	screen.zoom_at(at, 0.01)
	t.check(is_equal_approx(screen.zoom, 1.0) and screen.pan.is_zero_approx(), "zoomed back out it shows the whole page again")
	screen.queue_free()
	t._clear_inv()
