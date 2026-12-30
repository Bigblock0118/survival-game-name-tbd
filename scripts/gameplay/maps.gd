class_name Maps
extends RefCounted
## Maps (asked for by Block, 2026-12-16; ROADMAP "Maps"). A map is an item;
## what it shows lives on its stack under "map": the page it is open at, and
## its pages. A page is anchored (centred) where it is first marked, and keeps
## its size from then on: side_m by the map's quality, cells per side by its
## tier (data/maps.json). Each cell holds what the ground there was when last
## marked (unknown, open, forest, water, bare rock), its height and the game
## hour it was marked; a page also keeps marks (your fires, storage, traps)
## and each player's arrow: where they were, facing which way, and when.
##
## Holding R with a map in hand marks it (a few strokes, Maps.stroke): it
## needs the off-hand free and a carried tool that can peck or scratch it.
## A live map (birch bark or the wooden slab) in the map slot ("map:0";
## Block, 2026-12-22: minimap maps have their own slot instead of the
## off-hand) marks itself as you walk (step_live) and shows as a minimap with
## your arrow moving in real time. The map slot stays with you when you die,
## and the map in it marks where you fell (mark_auto); making camp marks the
## camp on it too.
## Scratched marks on bark fade: cells older than fade_days drop out.
## Pages are 4 times as wide as at first, with the same square size (Block,
## 2026-12-23, question 2800: "make all maps much larger"), and a live map
## starts its next page by itself when you walk off one (auto_pages, question
## 2802): the pages lie edge to edge on a grid set by the first, up to the
## tier's auto_pages, and the map opens at the page you are on.
## Wear (decided by Block, ROADMAP question 73): the lower tiers (stone, bark)
## lose quality with age, blurring and cracking (wear in data/maps.json,
## settled lazily from the stack's "worn_h"); a short touch-up (hold Shift+R,
## touch_stroke) brings them back to the quality they were made at ("q_made")
## and refreshes faded marks. The higher tiers don't age; they lose quality
## for good only when you die carrying them (on_death).
## Called through the authority; views (view, minimap_view) are read-only.

const UNKNOWN := 0
const OPEN := 1
const FOREST := 2
const WATER := 3
const ROCK := 4

static var _shown_cache := {}   # faded grids by page and game hour (_shown); losing it only costs a redo


static func settings() -> Dictionary:
	return GameData.maps_cfg("settings")


static func tier_cfg(item_id: String) -> Dictionary:
	return (GameData.maps_cfg("tiers") as Dictionary).get(item_id, {})


static func is_map(item_id: String) -> bool:
	return not tier_cfg(item_id).is_empty()


## Works from the map slot as a live minimap (birch bark, the wooden slab).
static func is_live(item_id: String) -> bool:
	return bool(tier_cfg(item_id).get("live", false))


## Each player's arrow colour (co-op ready): by player id, wrapping round.
static func player_color(pid: int) -> Color:
	var cols: Array = GameData.maps_cfg("player_colors")
	var c: Array = cols[posmod(pid - 1, cols.size())]
	return Color(float(c[0]), float(c[1]), float(c[2]))


## Side of one page in metres for a map of this quality.
static func side_for(item_id: String, q: float) -> float:
	var sm: Array = tier_cfg(item_id)["side_m"]
	return roundf(lerpf(float(sm[0]), float(sm[1]), clampf(q / 100.0, 0.0, 1.0)))


static func data(st: Dictionary) -> Dictionary:
	if not st.has("map"):
		st["map"] = {"page": 0, "pages": []}
	return st["map"]


## Pages the map has: the hand-turned pages of its tier, or for a map that
## starts its pages itself (auto_pages) the pages laid so far (at least one).
static func page_count(st: Dictionary) -> int:
	if auto_cap(str(st["item"])) > 0:
		return maxi(1, (data(st)["pages"] as Array).size())
	return int(tier_cfg(str(st["item"])).get("pages", 1))


## How many pages a map that starts them itself may lay (0: pages turn by
## hand; decided by Block, question 2802).
static func auto_cap(item_id: String) -> int:
	return int(tier_cfg(item_id).get("auto_pages", 0))


## The page of a self-paging map that holds world (x, z), or -1.
static func page_at(st: Dictionary, x: float, z: float) -> int:
	var pages: Array = data(st)["pages"]
	for i in pages.size():
		if cell_of(pages[i], x, z).x >= 0:
			return i
	return -1


## Lay a self-paging map's next page where `pos` is: on the grid of its first
## page (same side and squares, edge to edge). Returns its index, or -1 when
## the map has no room left.
static func _lay_page(st: Dictionary, pos: Vector3) -> int:
	var pages: Array = data(st)["pages"]
	if pages.size() >= auto_cap(str(st["item"])):
		return -1
	var first: Dictionary = pages[0]
	var side := float(first["side"])
	var c0 := Vector2(float(first["c"][0]), float(first["c"][1]))
	var k := ((Vector2(pos.x, pos.z) - c0) / side).round()
	var pg := {"name": "", "anchored": false}
	pages.append(pg)
	_anchor(st, pg, Vector3(c0.x + k.x * side, 0.0, c0.y + k.y * side))
	pg["side"] = side
	pg["n"] = int(first["n"])
	if (pg["grid"] as PackedByteArray).size() != int(pg["n"]) * int(pg["n"]):
		_size_grids(pg)
	return pages.size() - 1


## A self-paging map that has started and doesn't cover `pos` yet gets its
## page there, if it has one left (something told of from far off).
static func lay_page_over(st: Dictionary, pos: Vector3) -> void:
	var pages: Array = data(st)["pages"]
	if auto_cap(str(st["item"])) > 0 and not pages.is_empty() and bool((pages[0] as Dictionary).get("anchored", false)) \
			and page_at(st, pos.x, pos.z) < 0:
		_lay_page(st, pos)


## Page i of the map (blank pages are made as they're needed).
static func page(st: Dictionary, i: int) -> Dictionary:
	var md := data(st)
	var pages: Array = md["pages"]
	while pages.size() <= i:
		pages.append({"name": "", "anchored": false})
	return pages[i]


static func current_page(st: Dictionary) -> Dictionary:
	return page(st, clampi(int(data(st)["page"]), 0, page_count(st) - 1))


## Anchor a blank page on `pos`: its size is fixed from now on.
static func _anchor(st: Dictionary, pg: Dictionary, pos: Vector3) -> void:
	var cfg := tier_cfg(str(st["item"]))
	var n := int(cfg["cells"])
	pg["anchored"] = true
	pg["c"] = [roundf(pos.x), roundf(pos.z)]
	pg["side"] = side_for(str(st["item"]), float(st.get("q", 50.0)))
	pg["n"] = n
	_size_grids(pg)
	pg["marks"] = {}
	pg["seen"] = {}


static func _size_grids(pg: Dictionary) -> void:
	var n := int(pg["n"])
	var g := PackedByteArray()
	g.resize(n * n)
	var h := PackedByteArray()
	h.resize(n * n)
	var t := PackedFloat32Array()
	t.resize(n * n)
	pg["grid"] = g
	pg["h"] = h
	pg["t"] = t


## Page-local cell (x, z) of a world point, or (-1, -1) off the page.
static func cell_of(pg: Dictionary, x: float, z: float) -> Vector2i:
	if not bool(pg.get("anchored", false)):
		return Vector2i(-1, -1)
	var side := float(pg["side"])
	var n := int(pg["n"])
	var c: Array = pg["c"]
	var u := (x - (float(c[0]) - side * 0.5)) / side
	var v := (z - (float(c[1]) - side * 0.5)) / side
	if u < 0.0 or v < 0.0 or u >= 1.0 or v >= 1.0:
		return Vector2i(-1, -1)
	return Vector2i(floori(u * n), floori(v * n))


## Mark what lies within the tier's sight around `pos` onto the current page,
## and the player's arrow. Returns how many cells were marked, or -1 when
## `pos` is off the page (-2: off the last page a self-paging map has room
## for). A self-paging map turns to the page you are on first, laying a new
## one there when it has none (Block, question 2802).
static func record(a: GameAuthority, pid: int, st: Dictionary, pos: Vector3, yaw: float, painted := false) -> int:
	var stamp := mark_time(a.clock.hours, tier_cfg(str(st["item"])), painted)
	var item := str(st["item"])
	var cfg := tier_cfg(item)
	var cfgs := settings()
	var pg := current_page(st)
	if not bool(pg.get("anchored", false)):
		_anchor(st, pg, pos)
	if cell_of(pg, pos.x, pos.z).x < 0:
		if auto_cap(item) <= 0:
			return -1
		var j := page_at(st, pos.x, pos.z)
		if j < 0:
			j = _lay_page(st, pos)
		if j < 0:
			return -2
		data(st)["page"] = j
		pg = current_page(st)
	var recs: Array = cfg["records"]
	var n := int(pg["n"])
	var side := float(pg["side"])
	var cs := side / n
	var c: Array = pg["c"]
	var x0 := float(c[0]) - side * 0.5
	var z0 := float(c[1]) - side * 0.5
	var sight := float(cfg["sight_m"])
	# Trees near enough to matter, binned by cell (one lookup per update).
	var trees := {}
	if recs.has("forest"):
		for e in a.entities.within_xz(pos, sight + cs, ["tree"]):
			var tc := cell_of(pg, (e["pos"] as Vector3).x, (e["pos"] as Vector3).z)
			if tc.x >= 0:
				trees[tc] = int(trees.get(tc, 0)) + 1
	var need_trees := int(cfgs["forest_trees"]) * maxi(1, roundi(cs * cs / (PI * pow(float(cfgs["forest_radius_m"]), 2.0))))
	var g: PackedByteArray = pg["grid"]
	var h: PackedByteArray = pg["h"]
	var t: PackedFloat32Array = pg["t"]
	var marked := 0
	var r := ceili(sight / cs)
	var pc := cell_of(pg, pos.x, pos.z)
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var cx := pc.x + dx
			var cz := pc.y + dz
			if cx < 0 or cz < 0 or cx >= n or cz >= n:
				continue
			var wx := x0 + (cx + 0.5) * cs
			var wz := z0 + (cz + 0.5) * cs
			if Vector2(wx, wz).distance_to(Vector2(pos.x, pos.z)) > sight + cs * 0.5:
				continue
			var i := cz * n + cx
			var k := _classify(a.world, wx, wz, recs)
			if k == OPEN and trees.get(Vector2i(cx, cz), 0) >= need_trees:
				k = FOREST
			g[i] = k
			h[i] = clampi(a.world.surface_block_y(floori(wx), floori(wz)), 0, 255)
			t[i] = maxf(t[i], stamp)
			marked += 1
	pg["grid"] = g
	pg["h"] = h
	pg["t"] = t
	if recs.has("marks"):
		_record_marks(a, pg, pos, sight)
	if recs.has("trails"):
		_record_trails(a, pg, pos, sight)
	(pg["seen"] as Dictionary)[str(pid)] = [pos.x, pos.z, yaw, a.clock.hours]
	return marked


static func _classify(w: VoxelWorld, x: float, z: float, recs: Array) -> int:
	var bx := floori(x)
	var bz := floori(z)
	if not w.in_map_xz(bx, bz):
		return UNKNOWN
	var y := w.surface_block_y(bx, bz)
	if recs.has("water") and (w.get_block(bx, y + 1, bz) == VoxelDefs.WATER or w.is_wet_half(bx, y, bz)):
		return WATER
	if recs.has("rock") and VoxelDefs.harvest_class(w.get_block(bx, y, bz)) == VoxelDefs.CLASS_STONE:
		return ROCK
	return OPEN


## Worn trails in sight (decided by Block, question 72): a square with at
## least trail_cols columns walked bare shows a trail (1), or a packed trail
## (2) when that many are packed earth. Squares in sight are set afresh, so a
## trail that has grown over drops off at the next marking. Kept in the
## page's "tr" (made here, so pages from before trails get it when marked).
static func _record_trails(a: GameAuthority, pg: Dictionary, pos: Vector3, sight: float) -> void:
	var n := int(pg["n"])
	var side := float(pg["side"])
	var cs := side / n
	var c: Array = pg["c"]
	var x0 := float(c[0]) - side * 0.5
	var z0 := float(c[1]) - side * 0.5
	var tr: PackedByteArray = pg.get("tr", PackedByteArray())
	if tr.size() != n * n:
		tr = PackedByteArray()
		tr.resize(n * n)
	var bare := Trails.stage_at("bare")
	var hard := Trails.stage_at("packed")
	var need := int(settings()["trail_cols"])
	var worn := {}    # cell index -> [bare columns, packed columns]
	var reach := sight + cs * 0.5
	var wear: Dictionary = a.trails["wear"]
	# Whichever is fewer: every walked column, or every column in sight.
	var keys: Array = []
	var r := ceili(reach)
	if wear.size() <= (2 * r + 1) * (2 * r + 1):
		keys = wear.keys()
	else:
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				keys.append(Vector2i(floori(pos.x) + dx, floori(pos.z) + dz))
	for k in keys:
		if not wear.has(k):
			continue
		var col: Vector2i = k
		var tc := cell_of(pg, col.x + 0.5, col.y + 0.5)
		if tc.x < 0:
			continue
		var w := Trails.wear_at(a, col)
		if w < bare:
			continue
		var i := tc.y * n + tc.x
		var got: Array = worn.get(i, [0, 0])
		got[0] = int(got[0]) + 1
		if w >= hard:
			got[1] = int(got[1]) + 1
		worn[i] = got
	var pc := cell_of(pg, pos.x, pos.z)
	var rc := ceili(sight / cs)
	for dz in range(-rc, rc + 1):
		for dx in range(-rc, rc + 1):
			var cx := pc.x + dx
			var cz := pc.y + dz
			if cx < 0 or cz < 0 or cx >= n or cz >= n:
				continue
			if Vector2(x0 + (cx + 0.5) * cs, z0 + (cz + 0.5) * cs).distance_to(Vector2(pos.x, pos.z)) > reach:
				continue
			var i := cz * n + cx
			var got: Array = worn.get(i, [0, 0])
			tr[i] = 2 if int(got[1]) >= need else (1 if int(got[0]) >= need else 0)
	pg["tr"] = tr


## Your fires, storage, woodpiles and traps in sight: added, moved or gone.
static func _record_marks(a: GameAuthority, pg: Dictionary, pos: Vector3, sight: float) -> void:
	var kinds: Dictionary = GameData.maps_cfg("marks")
	var marks: Dictionary = pg["marks"]
	for key in marks.keys():
		var m: Array = marks[key]
		if Vector2(float(m[0]), float(m[1])).distance_to(Vector2(pos.x, pos.z)) <= sight:
			marks.erase(key)   # seen again below if it is still there
	for e in a.entities.within_xz(pos, sight, kinds.keys()):
		var ep: Vector3 = e["pos"]
		if cell_of(pg, ep.x, ep.z).x >= 0:
			marks[str(e["id"])] = [ep.x, ep.z, str(kinds[e["type"]])]


# --- the update action ------------------------------------------------------

## Does the player carry a tool that can mark this map (any of its "needs")?
## Paint marks any map too (Block, question 156): a daub per update.
static func marking_tool(a: GameAuthority, pid: int, item_id: String) -> String:
	var t := _carried_tool(a, pid, tier_cfg(item_id).get("needs", []))
	return t if t != "" else Paint.carried(a, pid)


static func needs_text(item_id: String) -> String:
	var needs: Array = tier_cfg(item_id).get("needs", [])
	if needs.has("knap"):
		return "a hammerstone to chip it or a sharp flake to scratch it"
	return "a sharp edge to cut the marks (a flake, stone knife or hand axe)"


## How far the update action has got (0-1), for the progress bar.
static func work_progress(a: GameAuthority, pid: int) -> float:
	var w: Dictionary = a.players[pid].get("map_work", {})
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, str(w.get("addr", "")))
	if w.is_empty() or st == null or not is_map(str(st["item"])) \
			or (str(w["addr"]) != Inventory.selected_addr(inv) and str(w["addr"]) != Inventory.MAP_SLOT):
		return 0.0
	var cfg := tier_cfg(str(st["item"]))
	if str(w.get("mode", "")) == "touch":
		return float(w["n"]) / float(cfg.get("touch", {}).get("strokes", 1))
	return float(w["n"]) / float(cfg["strokes"])


## One stroke of updating the map in hand (hold R). After the tier's strokes
## it marks the ground in sight and your position.
static func stroke(a: GameAuthority, pid: int) -> Dictionary:
	var inv := a.inventory(pid)
	var addr := Inventory.selected_addr(inv)
	var st = Inventory.get_slot(inv, addr)
	if st == null or not is_map(str(st["item"])):
		return a._fail(pid, "Hold a map in your hand (select it on the hotbar) to mark it.")
	var item := str(st["item"])
	var cfg := tier_cfg(item)
	var busy := Hands.busy_reason(a, pid, ToolDefs.HAND, "marking a map")
	if busy != "":
		return a._fail(pid, busy)
	var mtool := marking_tool(a, pid, item)
	if mtool == "":
		return a._fail(pid, "To mark the %s you need %s, or paint." % [ItemDefs.item_name(item).to_lower(), needs_text(item)])
	if not a._rate_ok(pid, float(settings()["stroke_s"])):
		return {"ok": false, "reason": ""}
	var p: Dictionary = a.players[pid]
	var pos: Vector3 = p["pos"]
	var w: Dictionary = p.get("map_work", {})
	if w.is_empty() or str(w.get("addr", "")) != addr or str(w.get("mode", "")) != "" \
			or (w["pos"] as Vector3).distance_to(pos) > float(settings()["move_cancel_m"]):
		w = {"addr": addr, "n": 0, "pos": pos}
	w["n"] = int(w["n"]) + 1
	p["map_work"] = w
	var need := int(cfg["strokes"])
	if int(w["n"]) < need:
		return {"ok": true, "action": "map_stroke", "progress": float(w["n"]) / need}
	p.erase("map_work")
	settle(a, st)
	var k := record(a, pid, st, pos, float(p.get("yaw", 0.0)), Paint.is_paint(mtool))
	a.inventory_changed.emit(pid)
	if k == -2:
		return a._fail(pid, "This map is full: all %d of its pages are laid out elsewhere. Start a new map for this area." % auto_cap(item))
	if k < 0:
		return a._fail(pid, "You're off the edge of this page. %s" % ("Turn to another page (M, then the page buttons)." if page_count(st) > 1 else "Start a new map for this area."))
	var pg := current_page(st)
	var painted := ""
	if Paint.is_paint(mtool) and Paint.use_daub(a, pid, mtool):
		painted = " in %s paint" % str(Paint.paint_cfg(mtool).get("name", ""))
	a.feedback.emit(pid, "You mark what you can see onto the %s%s%s, and where you stand. M to look at it." % [
		ItemDefs.item_name(item).to_lower(), painted, (" (page %d of %d)" % [int(data(st)["page"]) + 1, page_count(st)]) if page_count(st) > 1 else ""])
	return {"ok": true, "action": "map_update", "cells": k, "page": int(data(st)["page"]), "side": float(pg["side"])}


## A live map in the map slot marks the ground as you walk.
static func step_live(a: GameAuthority) -> void:
	var step := float(settings()["live_step_m"])
	for pid in a.players:
		var p: Dictionary = a.players[pid]
		var hour := floori(a.clock.hours)
		if int(p.get("map_wear_hour", -1)) != hour:
			p["map_wear_hour"] = hour
			for st in carried(p["inv"]):
				settle(a, st)
		if OneLife.is_out(a, pid):
			continue
		var slot = Inventory.get_slot(p["inv"], Inventory.MAP_SLOT)
		if slot == null or not is_live(str(slot["item"])):
			p.erase("map_live_at")
			continue
		var pos: Vector3 = p["pos"]
		SeaSighting.step(a, pid, slot, pos)   # from a boat you see far coasts and islands, a little each frame (Kyle, 2026-12-24)
		if p.has("map_live_at") and (p["map_live_at"] as Vector3).distance_to(pos) < step:
			continue
		p["map_live_at"] = pos
		record(a, pid, slot, pos, float(p.get("yaw", 0.0)))


## Turn the map in slot `addr` to another page (by hand: early maps).
static func turn_page(a: GameAuthority, pid: int, addr: String, delta: int) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null or not is_map(str(st["item"])):
		return a._fail(pid, "")
	var n := page_count(st)
	if n <= 1:
		return a._fail(pid, "This map has only one page%s." % (" so far: it lays the next by itself when you walk off this one" if auto_cap(str(st["item"])) > 1 else ""))
	var md := data(st)
	md["page"] = posmod(int(md["page"]) + delta, n)
	var pg := current_page(st)
	a.inventory_changed.emit(pid)
	a.feedback.emit(pid, "Page %d of %d%s." % [int(md["page"]) + 1, n, "" if bool(pg.get("anchored", false)) else " (blank: it's laid out round you when you first mark it)"])
	return {"ok": true, "action": "map_page", "page": int(md["page"])}


## Name the current page (optional; keeps regions organised).
static func name_page(a: GameAuthority, pid: int, addr: String, text: String) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null or not is_map(str(st["item"])):
		return a._fail(pid, "")
	current_page(st)["name"] = text.strip_edges().left(32)
	a.inventory_changed.emit(pid)
	return {"ok": true, "action": "map_name"}


# --- signs marked by hand (asked for by Block, 2026-12-20) ---------------------

## Mark a named sign (MapSigns: camp, fire, water, cave...) at world (x, z) on
## the page the map in slot `addr` (in hand or the map slot) is open at; idx
## >= 0 changes that sign instead. It needs a carried tool that can mark the
## map (or paint, which a sign uses a daub of), a spot on the marked page, and
## room: a tier's "signs" caps how many a page holds. Signs scratched on bark
## fade like its other marks, and a touch-up refreshes them.
static func add_sign(a: GameAuthority, pid: int, addr: String, idx: int, x: float, z: float, icon: String, label: String, show := false) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null or not is_map(str(st["item"])) or (addr != Inventory.MAP_SLOT and addr != Inventory.selected_addr(a.inventory(pid))):
		return a._fail(pid, "Hold the map in your hand, or put it in your map slot, to mark a sign on it.")
	if not MapSigns.has(icon):
		return a._fail(pid, "")
	var item := str(st["item"])
	var pg := current_page(st)
	if not bool(pg.get("anchored", false)):
		return a._fail(pid, "This page is blank: hold R to mark it first, then add signs.")
	if cell_of(pg, x, z).x < 0:
		return a._fail(pid, "That spot is off the page.")
	var signs: Array = pg.get("signs", [])
	if idx >= signs.size():
		return a._fail(pid, "")
	var cap := int(tier_cfg(item).get("signs", 8))
	if idx < 0 and _live_signs(a, st, signs) >= cap:
		return a._fail(pid, "There's no room for another sign on the %s (it holds %d a page). Scrape one off first." % [ItemDefs.item_name(item).to_lower(), cap])
	var mtool := marking_tool(a, pid, item)
	if mtool == "":
		return a._fail(pid, "To mark a sign on the %s you need %s, or paint." % [ItemDefs.item_name(item).to_lower(), needs_text(item)])
	if Paint.is_paint(mtool):
		Paint.use_daub(a, pid, mtool)
	var sg := {"x": x, "z": z, "icon": icon, "name": label.strip_edges().left(24), "by": pid, "t": mark_time(a.clock.hours, tier_cfg(item), Paint.is_paint(mtool))}
	if show:
		sg["show"] = true   # a waypoint: pointed to from the map slot (MapMarkers)
	if idx >= 0:
		signs[idx] = sg
	else:
		signs.append(sg)
	pg["signs"] = signs
	a.inventory_changed.emit(pid)
	a.feedback.emit(pid, "You %s a %s sign onto the %s%s." % ["daub" if Paint.is_paint(mtool) else ("chip" if ToolDefs.tool_data(mtool).has("knap") and not ToolDefs.tool_data(mtool).has("carve") else "scratch"),
		MapSigns.sign_name(icon).to_lower(), ItemDefs.item_name(item).to_lower(), (": " + str(sg["name"])) if str(sg["name"]) != "" else ""])
	return {"ok": true, "action": "map_sign", "index": idx if idx >= 0 else signs.size() - 1}


## Scrape sign idx off the current page of the map in slot `addr`.
static func remove_sign(a: GameAuthority, pid: int, addr: String, idx: int) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null or not is_map(str(st["item"])):
		return a._fail(pid, "")
	var pg := current_page(st)
	var signs: Array = pg.get("signs", [])
	if idx < 0 or idx >= signs.size():
		return a._fail(pid, "")
	var gone: Dictionary = signs[idx]
	signs.remove_at(idx)
	pg["signs"] = signs
	a.inventory_changed.emit(pid)
	a.feedback.emit(pid, "You scrape the %s sign off the map." % MapSigns.sign_name(str(gone["icon"])).to_lower())
	return {"ok": true, "action": "map_unsign"}


## Hand signs on a page that haven't faded (signs the map marks itself,
## "auto", don't count against the tier's cap).
static func _live_signs(a: GameAuthority, st: Dictionary, signs: Array) -> int:
	var fade_h := float(tier_cfg(str(st["item"])).get("fade_days", 0)) * 24.0
	var n := 0
	for sg in signs:
		if (sg as Dictionary).has("auto"):
			continue
		if fade_h <= 0.0 or a.clock.hours - float(sg.get("t", 0.0)) <= fade_h:
			n += 1
	return n


## An old map found at an abandoned camp (Camps._found_map; asked for by
## Block, 2026-12-22) is marked the first time a player carries it: the land
## within its sight round the camp, and a camp sign there. Called when an
## inventory changes; the host's (or a solo game's) authority only.
static func fill_found(a: GameAuthority, pid: int) -> void:
	if a is ReplicaAuthority or not a.players.has(pid) or a.world == null:
		return
	for st in carried(a.inventory(pid)):
		if not st.has("found"):
			continue
		var f: Dictionary = st["found"]
		st.erase("found")
		var x := float(f.get("x", 0.0))
		var z := float(f.get("z", 0.0))
		var pos := Vector3(x, float(a.world.surface_block_y(floori(x), floori(z)) + 1), z)
		settle(a, st)
		record(a, pid, st, pos, 0.0)
		var pg := current_page(st)
		(pg["seen"] as Dictionary).erase(str(pid))   # not your arrow: you weren't there
		if str(f.get("name", "")) != "":
			var signs: Array = pg.get("signs", [])
			signs.append({"x": x, "z": z, "icon": "camp", "name": str(f["name"]), "by": 0, "t": a.clock.hours if a.clock != null else 0.0})
			pg["signs"] = signs
		var band := SettlementSites.nearest(a.world, pos)
		if not band.is_empty():
			var bp: Vector3 = band["pos"]
			if cell_of(pg, bp.x, bp.z).x >= 0:   # the nearest band's fire, marked too (Block, question 3420)
				var signs: Array = pg.get("signs", [])
				signs.append({"x": bp.x, "z": bp.z, "icon": "fire", "name": str(Settlements.cfg("sites").get("map_sign", "Band camp")), "by": 0, "t": a.clock.hours if a.clock != null else 0.0})
				pg["signs"] = signs
				a.feedback.emit(pid, "Someone scratched a map of this land on the old bark: the camp, the ground round it and a fire where people live. M to look at it.")
				continue
		a.feedback.emit(pid, "Someone scratched a map of this land on the old bark: the camp and the ground round it. M to look at it.")


## A sign the map in the map slot marks by itself (asked for by Block,
## 2026-12-22: maps useful early): `kind` is an entry of settings.auto_signs
## ("fell": where you died, "camp": the camp you made). One of each kind per
## player: a new one replaces the last. Needs the spot on the current,
## already marked page. Returns whether it was marked.
static func mark_auto(a: GameAuthority, pid: int, kind: String, pos: Vector3) -> bool:
	var st = Inventory.get_slot(a.inventory(pid), Inventory.MAP_SLOT)
	var cfg: Dictionary = (settings().get("auto_signs", {}) as Dictionary).get(kind, {})
	if st == null or not is_map(str(st["item"])) or cfg.is_empty():
		return false
	var pg := current_page(st)
	var on := page_at(st, pos.x, pos.z) if auto_cap(str(st["item"])) > 0 else -1
	if on >= 0:
		pg = page(st, on)
	if not bool(pg.get("anchored", false)) or cell_of(pg, pos.x, pos.z).x < 0:
		return false
	for other in data(st)["pages"]:   # one of each kind per player, on any page
		if not (other as Dictionary).has("signs"):
			continue
		var kept := []
		for sg in other["signs"]:
			if str(sg.get("auto", "")) == kind and int(sg.get("by", 0)) == pid:
				continue
			kept.append(sg)
		other["signs"] = kept
	var signs: Array = pg.get("signs", [])
	signs.append({"x": pos.x, "z": pos.z, "icon": str(cfg["icon"]), "name": str(cfg["name"]), "by": pid,
		"t": a.clock.hours if a.clock != null else 0.0, "auto": kind})
	pg["signs"] = signs
	return true


## A place the maps you carry mark by themselves when you come upon it (Block,
## question 3401: an old work site is marked "on a map you carry"): every map
## you carry with a marked page round `pos` gets the sign (`icon`, `name`) on
## that page, once (`key` names the place, so a map holds one sign for it
## whichever page or tier). Like the other signs a map marks itself ("auto"),
## it doesn't count against the page's sign cap, and it fades on bark with the
## page's other marks. Host only. Returns the names of the maps it marked.
static func mark_place(a: GameAuthority, pid: int, key: String, pos: Vector3, icon: String, sign_name: String) -> Array:
	var out := []
	if a is ReplicaAuthority or not a.players.has(pid):
		return out
	for st in carried(a.inventory(pid)):
		var at := -1
		var has_it := false
		var pages: Array = data(st)["pages"]
		for i in pages.size():
			var pg: Dictionary = pages[i]
			for sg in pg.get("signs", []):
				if str((sg as Dictionary).get("place", "")) == key:
					has_it = true
			if at < 0 and cell_of(pg, pos.x, pos.z).x >= 0:
				at = i
		if has_it or at < 0:
			continue
		var pg: Dictionary = pages[at]
		var signs: Array = pg.get("signs", [])
		signs.append({"x": pos.x, "z": pos.z, "icon": icon, "name": sign_name, "by": pid,
			"t": a.clock.hours if a.clock != null else 0.0, "auto": "place", "place": key})
		pg["signs"] = signs
		out.append(ItemDefs.item_name(str(st["item"])).to_lower())
	if not out.is_empty():
		a.inventory_changed.emit(pid)
	return out


# --- reading a map (UI) -------------------------------------------------------

## Which slot M opens: the map in hand, else the one in the map slot, or "".
static func viewed_addr(inv: Dictionary) -> String:
	var st = Inventory.held(inv)
	if st != null and is_map(str(st["item"])):
		return Inventory.selected_addr(inv)
	var slot = Inventory.get_slot(inv, Inventory.MAP_SLOT)
	if slot != null and is_map(str(slot["item"])):
		return Inventory.MAP_SLOT
	return ""


## What to draw for the map in `addr`: the current page with faded cells
## left out, its marks, and every recorded arrow. live: the player's own
## arrow follows them now (a live map in the map slot).
static func view(a: GameAuthority, pid: int, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null or not is_map(str(st["item"])):
		return {}
	var item := str(st["item"])
	var cfg := tier_cfg(item)
	var live := addr == Inventory.MAP_SLOT and is_live(item)
	var md: Dictionary = st.get("map", {})   # read only: views never change the stack
	var pages: Array = md.get("pages", [])
	var at := int(md.get("page", 0))
	var pg: Dictionary = pages[at] if at < pages.size() else {}
	var out := {"item": item, "tier": int(cfg["tier"]), "q": quality_now(a, st), "q_made": made_q(st), "ochre": bool(st.get("ochre", false)),
		"page": at, "pages": page_count(st), "name": str(pg.get("name", "")), "records": cfg["records"],
		"hill_y": int(settings()["hill_y"]), "live": live, "wear": wear_frac(a, st), "anchored": bool(pg.get("anchored", false)), "addr": addr}
	if not out["anchored"]:
		out["side"] = side_for(item, float(out["q"]))
		out["n"] = int(cfg["cells"])
		out["arrows"] = []
		out["marks"] = []
		out["signs"] = []
		out["sign_cap"] = int(cfg.get("signs", 8))
		return out
	out["side"] = float(pg["side"])
	out["n"] = int(pg["n"])
	out["c"] = pg["c"]
	var fade_h := float(cfg.get("fade_days", 0)) * 24.0
	var grid_now := _shown(a, pg, fade_h)
	out["grid"] = grid_now[0]
	out["h"] = pg["h"]
	out["tr"] = pg.get("tr", PackedByteArray())
	out["known"] = grid_now[1]
	out["faded"] = grid_now[2]
	if live and pages.size() > 1:
		out["sheets"] = _near_sheets(a, pid, pages, at, fade_h)
	out["marks"] = (pg["marks"] as Dictionary).values()
	var signs := []   # hand signs, with faded ones left out (index kept for editing)
	for i in (pg.get("signs", []) as Array).size():
		var sg: Dictionary = pg["signs"][i]
		if fade_h > 0.0 and a.clock.hours - float(sg.get("t", 0.0)) > fade_h:
			continue
		var shown := sg.duplicate()
		shown["i"] = i
		signs.append(shown)
	out["signs"] = signs
	out["sign_cap"] = int(cfg.get("signs", 8))
	var arrows := []
	for key in pg["seen"]:
		var s: Array = pg["seen"][key]
		var who := int(key)
		var x := float(s[0])
		var z := float(s[1])
		var yaw := float(s[2])
		var age := a.clock.hours - float(s[3])
		if live and who == pid:
			continue
		arrows.append({"x": x, "z": z, "yaw": yaw, "color": player_color(who), "pid": who, "age_h": age, "now": false})
	if live:
		var p: Dictionary = a.players[pid]
		var pos: Vector3 = p["pos"]
		arrows.append({"x": pos.x, "z": pos.z, "yaw": float(p.get("yaw", 0.0)), "color": player_color(pid), "pid": pid, "age_h": 0.0, "now": true})
	if live:
		var here: Vector3 = a.players[pid]["pos"]
		out["here"] = Vector2(here.x, here.z)
		arrows = _with_friends(a, pid, arrows)
		out["ways"] = _waypoints(a, pages, fade_h)
		var back: Variant = _way_back(pages, out["here"])
		if back != null:
			out["back"] = back
	out["arrows"] = arrows
	if live and camp_of(a, pid) is Dictionary:
		var camp: Vector3 = (camp_of(a, pid) as Dictionary)["pos"]
		var here: Vector3 = a.players[pid]["pos"]
		out["home"] = {"x": camp.x, "z": camp.z, "d": Vector2(camp.x - here.x, camp.z - here.z).length()}   # the minimap points home (Block, question 2114)
	return out


## The arrows with every other player where they stand now, in place of
## where the page last saw them (Block, 2026-12-28). Live maps only, and not
## while PvP is on, when the others are opponents (question 113002).
static func _with_friends(a: GameAuthority, pid: int, arrows: Array) -> Array:
	if Pvp.is_on(a):
		return arrows
	var friends := []
	var ids := {}
	for other in a.players:
		var p: Dictionary = a.players[other]
		if int(other) == pid or not p.has("pos") or OneLife.is_out(a, int(other)):
			continue
		var pos: Vector3 = p["pos"]
		ids[int(other)] = true
		friends.append({"x": pos.x, "z": pos.z, "yaw": float(p.get("yaw", 0.0)), "color": player_color(int(other)), "pid": int(other),
			"age_h": 0.0, "now": false, "name": Pvp.name_of(a, int(other))})
	return arrows.filter(func(ar): return not ids.has(int(ar["pid"]))) + friends


## The signs set to be pointed to, from every page of the map, so a waypoint
## on another page still shows its side and distance.
static func _waypoints(a: GameAuthority, pages: Array, fade_h: float) -> Array:
	var out := []
	for pg in pages:
		for sg in (pg as Dictionary).get("signs", []):
			if bool(sg.get("show", false)) and (fade_h <= 0.0 or a.clock.hours - float(sg.get("t", 0.0)) <= fade_h):
				out.append({"x": float(sg["x"]), "z": float(sg["z"]), "icon": str(sg["icon"]), "name": str(sg.get("name", ""))})
	return out


## The nearest spot on a mapped page when `here` is off all of them, else null.
static func _way_back(pages: Array, here: Vector2) -> Variant:
	var best: Variant = null
	for pg in pages:
		if not bool((pg as Dictionary).get("anchored", false)):
			continue
		var half := float(pg["side"]) * 0.5
		var c := Vector2(float(pg["c"][0]), float(pg["c"][1]))
		var near := here.clamp(c - Vector2.ONE * half, c + Vector2.ONE * half)
		if near == here:
			return null
		if best == null or here.distance_to(near) < here.distance_to(best):
			best = near
	return best


## A page's grid as it shows now: bark's faded squares left out, with how
## many are marked and how many faded. The minimap asks every frame, so the
## faded grid is kept until the page or the game hour changes (a page of
## 64 x 64 squares took a quarter of a millisecond to fade each frame).
static func _shown(a: GameAuthority, pg: Dictionary, fade_h: float) -> Array:
	var g: PackedByteArray = pg["grid"]
	if fade_h <= 0.0:
		return [g, g.size() - g.count(UNKNOWN), 0]   # nothing fades: the page's own grid (views never change it)
	var t: PackedFloat32Array = pg["t"]
	var key := hash([g, t, floori(a.clock.hours), fade_h])
	if _shown_cache.has(key):
		return _shown_cache[key]
	var out := g.duplicate()
	var faded := 0
	for i in out.size():
		if out[i] != UNKNOWN and a.clock.hours - t[i] > fade_h:
			out[i] = UNKNOWN
			faded += 1
	if _shown_cache.size() > 16:
		_shown_cache.clear()
	var res := [out, out.size() - out.count(UNKNOWN), faded]
	_shown_cache[key] = res
	return res


## The pages of a self-paging live map near you, for the minimap to draw
## across page edges: each page whose square comes within the minimap's
## reach (settings.minimap_m) of where you stand, the current one included.
static func _near_sheets(a: GameAuthority, pid: int, pages: Array, at: int, fade_h: float) -> Array:
	var pos: Vector3 = a.players[pid]["pos"]
	var reach := float(settings().get("minimap_m", 256.0)) * 0.75
	var out := []
	for i in pages.size():
		var pg: Dictionary = pages[i]
		if not bool(pg.get("anchored", false)):
			continue
		var half := float(pg["side"]) * 0.5
		var c := Vector2(float(pg["c"][0]), float(pg["c"][1]))
		var d := (Vector2(pos.x, pos.z) - c).abs()
		if i != at and (d.x > half + reach or d.y > half + reach):
			continue
		var marks: Array = (pg["marks"] as Dictionary).values()
		var signs := []
		for sg in pg.get("signs", []):
			if fade_h <= 0.0 or a.clock.hours - float(sg.get("t", 0.0)) <= fade_h:
				signs.append(sg)
		out.append({"page": i, "c": pg["c"], "side": float(pg["side"]), "n": int(pg["n"]), "grid": _shown(a, pg, fade_h)[0],
			"h": pg["h"], "tr": pg.get("tr", PackedByteArray()), "marks": marks, "signs": signs})
	return out


## Player pid's camp (HomeCamp: {"bed", "pos"}), or null.
static func camp_of(a: GameAuthority, pid: int) -> Variant:
	return a.players.get(pid, {}).get("camp")


## The minimap: the live map in the map slot, or {} when there is none.
static func minimap_view(a: GameAuthority, pid: int) -> Dictionary:
	var slot = Inventory.get_slot(a.inventory(pid), Inventory.MAP_SLOT)
	if slot == null or not is_live(str(slot["item"])):
		return {}
	return view(a, pid, Inventory.MAP_SLOT)


## One line for the item details: size, pages, how much is marked.
static func describe(st: Dictionary) -> String:
	var item := str(st["item"])
	var cfg := tier_cfg(item)
	var md: Dictionary = st.get("map", {})   # read only: describing never changes the stack
	var pages: Array = md.get("pages", [])
	var at := int(md.get("page", 0))
	var pg: Dictionary = pages[at] if at < pages.size() else {}
	var side := float(pg["side"]) if bool(pg.get("anchored", false)) else side_for(item, float(st.get("q", 50.0)))
	var txt := "Covers %s on a side" % Units.length(side, 0)
	if auto_cap(item) > 1:
		txt += " per page; it lays out up to %d pages by itself as you walk off one (%d so far)" % [auto_cap(item), page_count(st)]
	elif page_count(st) > 1:
		txt += " per page, %d pages (on page %d)" % [page_count(st), at + 1]
	txt += ". " + ("Put it in your map slot (F, or Tab) as a live minimap that stays with you when you die." if is_live(item) else "Hold R to mark it; it doesn't work as a minimap.")
	if float(cfg.get("fade_days", 0)) > 0.0:
		txt += " Scratched marks fade after about %d days." % int(cfg["fade_days"])
		if cfg.has("paint_lifetime"):
			txt += " Paint lasts twice as long."
	if cfg.has("wear"):
		txt += " It blurs and cracks with age: hold Shift+R to touch it up."
		if float(st.get("q", 0.0)) < made_q(st) - 0.5:
			txt += " (Worn: quality %d of the %d it was made at.)" % [roundi(float(st["q"])), roundi(made_q(st))]
	elif float(cfg.get("death_q_loss", 0.0)) > 0.0:
		txt += " It doesn't age, but is damaged if you die carrying it."
	return txt


# --- wear, touching up and death (decided by Block, question 73) -------------

## The quality the map was made at (or last fixed at after a death).
static func made_q(st: Dictionary) -> float:
	return float(st.get("q_made", st.get("q", 50.0)))


## Every map the player carries (hotbar, back, packs, the off-hand and the
## map slot).
static func carried(inv: Dictionary) -> Array:
	var out := []
	var pairs := Inventory.stacks(inv)
	for addr in [Hands.OFFHAND, Inventory.MAP_SLOT]:
		var other = Inventory.get_slot(inv, addr)
		if other != null:
			pairs.append([addr, other])
	for pair in pairs:
		if is_map(str(pair[1]["item"])):
			out.append(pair[1])
	return out


## The map's quality now, with age wear since it was last settled (read-only).
static func quality_now(a: GameAuthority, st: Dictionary) -> float:
	var q := float(st.get("q", 50.0))
	var wr: Dictionary = tier_cfg(str(st["item"])).get("wear", {})
	if wr.is_empty() or not st.has("worn_h"):
		return q
	var days := maxf(0.0, a.clock.hours - float(st["worn_h"])) / 24.0
	return maxf(minf(q, float(wr["floor"])), q - float(wr["q_per_day"]) * days)


## 0 (as made) to 1 (worn to its floor): how blurred and cracked it looks.
static func wear_frac(a: GameAuthority, st: Dictionary) -> float:
	var mq := made_q(st)
	var wr: Dictionary = tier_cfg(str(st["item"])).get("wear", {})
	if wr.is_empty() or mq <= float(wr["floor"]):
		return 0.0
	return clampf((mq - quality_now(a, st)) / (mq - float(wr["floor"])), 0.0, 1.0)


## Write age wear into the stack's quality (a map that ages starts its clock
## the first time it is settled).
static func settle(a: GameAuthority, st: Dictionary) -> void:
	if not tier_cfg(str(st["item"])).has("wear"):
		return
	if not st.has("q_made"):
		st["q_made"] = float(st.get("q", 50.0))
	if st.has("worn_h"):
		st["q"] = quality_now(a, st)
	st["worn_h"] = a.clock.hours


## One stroke of touching up the map in hand, or else the one in the map
## slot (hold Shift+R): re-pecking or re-scratching its worn marks. Done, it
## is back at the quality it was made at and every mark still on it counts as
## freshly made.
static func touch_stroke(a: GameAuthority, pid: int) -> Dictionary:
	var inv := a.inventory(pid)
	var addr := Inventory.selected_addr(inv)
	var st = Inventory.get_slot(inv, addr)
	if st == null or not is_map(str(st["item"])):
		addr = Inventory.MAP_SLOT
		st = Inventory.get_slot(inv, addr)
	if st == null or not is_map(str(st["item"])):
		return a._fail(pid, "Hold a map in your hand (select it on the hotbar), or put it in your map slot, to touch it up.")
	var item := str(st["item"])
	var cfg := tier_cfg(item)
	if not cfg.has("touch"):
		return a._fail(pid, "The %s doesn't wear with age, so there's nothing to touch up." % ItemDefs.item_name(item).to_lower())
	settle(a, st)
	var faded := _faded_cells(a, st)
	if float(st["q"]) >= made_q(st) - 0.5 and faded == 0:
		return a._fail(pid, "The %s is as clear as when it was made." % ItemDefs.item_name(item).to_lower())
	var busy := Hands.busy_reason(a, pid, ToolDefs.HAND, "touching up a map")
	if busy != "":
		return a._fail(pid, busy)
	var tc: Dictionary = cfg["touch"]
	var ttool := _carried_tool(a, pid, tc.get("needs", []))
	if ttool == "":
		ttool = Paint.carried(a, pid)   # paint touches up too (Block, question 156)
	if ttool == "":
		return a._fail(pid, "To touch up the %s you need %s, or paint." % [ItemDefs.item_name(item).to_lower(), needs_text(item)])
	if not a._rate_ok(pid, float(settings()["stroke_s"])):
		return {"ok": false, "reason": ""}
	var p: Dictionary = a.players[pid]
	var w: Dictionary = p.get("map_work", {})
	if w.is_empty() or str(w.get("addr", "")) != addr or str(w.get("mode", "")) != "touch":
		w = {"addr": addr, "n": 0, "pos": p["pos"], "mode": "touch"}
	w["n"] = int(w["n"]) + 1
	p["map_work"] = w
	var need := int(tc["strokes"])
	if int(w["n"]) < need:
		return {"ok": true, "action": "map_touch_stroke", "progress": float(w["n"]) / need}
	p.erase("map_work")
	if Paint.is_paint(ttool):
		Paint.use_daub(a, pid, ttool)
	var stamp := mark_time(a.clock.hours, cfg, Paint.is_paint(ttool))
	st["q"] = made_q(st)
	st["worn_h"] = a.clock.hours
	var fade_h := float(cfg.get("fade_days", 0)) * 24.0
	for pg in data(st)["pages"]:
		if not bool(pg.get("anchored", false)):
			continue
		var g: PackedByteArray = pg["grid"]
		var t: PackedFloat32Array = pg["t"]
		for i in g.size():
			if g[i] == UNKNOWN:
				continue
			if fade_h > 0.0 and a.clock.hours - t[i] > fade_h:
				g[i] = UNKNOWN   # already gone: touching up can't bring it back
			else:
				t[i] = maxf(t[i], stamp)
		pg["grid"] = g
		pg["t"] = t
		var kept := []
		for sg in pg.get("signs", []):
			if fade_h > 0.0 and a.clock.hours - float(sg.get("t", 0.0)) > fade_h:
				continue   # already gone
			sg["t"] = maxf(float(sg.get("t", 0.0)), stamp)
			kept.append(sg)
		pg["signs"] = kept
	a.inventory_changed.emit(pid)
	a.feedback.emit(pid, "You go over the worn marks on the %s: it's as clear as when it was made." % ItemDefs.item_name(item).to_lower())
	return {"ok": true, "action": "map_touch", "q": float(st["q"])}


## Cells on the current page that have faded out.
static func _faded_cells(a: GameAuthority, st: Dictionary) -> int:
	var fade_h := float(tier_cfg(str(st["item"])).get("fade_days", 0)) * 24.0
	var md: Dictionary = st.get("map", {})
	var pages: Array = md.get("pages", [])
	var at := int(md.get("page", 0))
	if fade_h <= 0.0 or at >= pages.size() or not bool(pages[at].get("anchored", false)):
		return 0
	var g: PackedByteArray = pages[at]["grid"]
	var t: PackedFloat32Array = pages[at]["t"]
	var n := 0
	for i in g.size():
		if g[i] != UNKNOWN and a.clock.hours - t[i] > fade_h:
			n += 1
	return n


## A carried item with any of these crafting actions ("" = none).
static func _carried_tool(a: GameAuthority, pid: int, needs: Array) -> String:
	if needs.is_empty():
		return ToolDefs.HAND
	var inv := a.inventory(pid)
	var pairs := Inventory.stacks(inv)
	var off = Inventory.get_slot(inv, Hands.OFFHAND)
	if off != null:
		pairs.append([Hands.OFFHAND, off])
	for pair in pairs:
		var td := ToolDefs.tool_data(str(pair[1]["item"]))
		for nd in needs:
			if td.has(nd):
				return str(pair[1]["item"])
	return ""


## Dying while carrying a map that doesn't age damages it for good
## (death_q_loss off both its quality and the quality it can be fixed to).
## Called before the carried items drop.
## The map in the map slot is kept (Block, 2026-12-22); whether it is damaged
## too is settings.slot_death_loss (question 2140).
static func on_death(a: GameAuthority, pid: int) -> void:
	var inv := a.inventory(pid)
	var kept = Inventory.get_slot(inv, Inventory.MAP_SLOT)
	for st in carried(inv):
		settle(a, st)
		var loss := float(tier_cfg(str(st["item"])).get("death_q_loss", 0.0))
		if loss <= 0.0 or (st == kept and not bool(settings().get("slot_death_loss", true))):
			continue
		var mq := maxf(1.0, made_q(st) - loss)
		st["q_made"] = mq
		st["q"] = minf(float(st.get("q", mq)), mq)


## Effective timestamp for the existing fade checks (Q454). A later live
## survey must never shorten the remaining life of an earlier painted cell.
static func mark_time(now: float, cfg: Dictionary, painted: bool) -> float:
	if not painted:
		return now
	return now + float(cfg.get("fade_days", 0)) * 24.0 * (float(cfg.get("paint_lifetime", 1)) - 1.0)
