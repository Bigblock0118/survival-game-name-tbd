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
## A live map (the wooden slab) held in the off-hand marks itself as you walk
## (step_live) and shows as a minimap with your arrow moving in real time.
## Scratched marks on bark fade: cells older than fade_days drop out.
## Called through the authority; views (view, minimap_view) are read-only.

const UNKNOWN := 0
const OPEN := 1
const FOREST := 2
const WATER := 3
const ROCK := 4


static func settings() -> Dictionary:
	return GameData.maps_cfg("settings")


static func tier_cfg(item_id: String) -> Dictionary:
	return (GameData.maps_cfg("tiers") as Dictionary).get(item_id, {})


static func is_map(item_id: String) -> bool:
	return not tier_cfg(item_id).is_empty()


## Works from the off-hand as a live minimap (the wooden slab).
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


static func page_count(st: Dictionary) -> int:
	return int(tier_cfg(str(st["item"])).get("pages", 1))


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
	var g := PackedByteArray()
	g.resize(n * n)
	var h := PackedByteArray()
	h.resize(n * n)
	var t := PackedFloat32Array()
	t.resize(n * n)
	pg["grid"] = g
	pg["h"] = h
	pg["t"] = t
	pg["marks"] = {}
	pg["seen"] = {}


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
## `pos` is off the page.
static func record(a: GameAuthority, pid: int, st: Dictionary, pos: Vector3, yaw: float) -> int:
	var item := str(st["item"])
	var cfg := tier_cfg(item)
	var cfgs := settings()
	var pg := current_page(st)
	if not bool(pg.get("anchored", false)):
		_anchor(st, pg, pos)
	if cell_of(pg, pos.x, pos.z).x < 0:
		return -1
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
			t[i] = a.clock.hours
			marked += 1
	pg["grid"] = g
	pg["h"] = h
	pg["t"] = t
	if recs.has("marks"):
		_record_marks(a, pg, pos, sight)
	(pg["seen"] as Dictionary)[str(pid)] = [pos.x, pos.z, yaw, a.clock.hours]
	return marked


static func _classify(w: VoxelWorld, x: float, z: float, recs: Array) -> int:
	var bx := floori(x)
	var bz := floori(z)
	if bx < 0 or bz < 0 or bx >= w.size_blocks.x or bz >= w.size_blocks.z:
		return UNKNOWN
	var y := w.surface_block_y(bx, bz)
	if recs.has("water") and w.get_block(bx, y + 1, bz) == VoxelDefs.WATER:
		return WATER
	if recs.has("rock") and w.get_block(bx, y, bz) in [VoxelDefs.GRANITE, VoxelDefs.LIMESTONE, VoxelDefs.CHERT]:
		return ROCK
	return OPEN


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
static func marking_tool(a: GameAuthority, pid: int, item_id: String) -> String:
	var needs: Array = tier_cfg(item_id).get("needs", [])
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


static func needs_text(item_id: String) -> String:
	var needs: Array = tier_cfg(item_id).get("needs", [])
	if needs.has("knap"):
		return "a hammerstone to peck it or a sharp flake to scratch it"
	return "a sharp edge to cut the marks (a flake, stone knife or hand axe)"


## How far the update action has got (0-1), for the progress bar.
static func work_progress(a: GameAuthority, pid: int) -> float:
	var w: Dictionary = a.players[pid].get("map_work", {})
	var inv := a.inventory(pid)
	var st = Inventory.held(inv)
	if w.is_empty() or st == null or not is_map(str(st["item"])) or str(w.get("addr", "")) != Inventory.selected_addr(inv):
		return 0.0
	return float(w["n"]) / float(tier_cfg(str(st["item"]))["strokes"])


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
		return a._fail(pid, "To mark the %s you need %s." % [ItemDefs.item_name(item).to_lower(), needs_text(item)])
	if not a._rate_ok(pid, float(settings()["stroke_s"])):
		return {"ok": false, "reason": ""}
	var p: Dictionary = a.players[pid]
	var pos: Vector3 = p["pos"]
	var w: Dictionary = p.get("map_work", {})
	if w.is_empty() or str(w.get("addr", "")) != addr or (w["pos"] as Vector3).distance_to(pos) > float(settings()["move_cancel_m"]):
		w = {"addr": addr, "n": 0, "pos": pos}
	w["n"] = int(w["n"]) + 1
	p["map_work"] = w
	var need := int(cfg["strokes"])
	if int(w["n"]) < need:
		return {"ok": true, "action": "map_stroke", "progress": float(w["n"]) / need}
	p.erase("map_work")
	var k := record(a, pid, st, pos, float(p.get("yaw", 0.0)))
	a.inventory_changed.emit(pid)
	if k < 0:
		return a._fail(pid, "You're off the edge of this page. %s" % ("Turn to another page (M, then the page buttons)." if page_count(st) > 1 else "Start a new map for this area."))
	var pg := current_page(st)
	a.feedback.emit(pid, "You mark what you can see onto the %s%s, and where you stand. M to look at it." % [
		ItemDefs.item_name(item).to_lower(), (" (page %d of %d)" % [int(data(st)["page"]) + 1, page_count(st)]) if page_count(st) > 1 else ""])
	return {"ok": true, "action": "map_update", "cells": k, "page": int(data(st)["page"]), "side": float(pg["side"])}


## A live map held in the off-hand marks the ground as you walk.
static func step_live(a: GameAuthority) -> void:
	var step := float(settings()["live_step_m"])
	for pid in a.players:
		var p: Dictionary = a.players[pid]
		var off = Inventory.get_slot(p["inv"], Hands.OFFHAND)
		if off == null or not is_live(str(off["item"])):
			p.erase("map_live_at")
			continue
		var pos: Vector3 = p["pos"]
		if p.has("map_live_at") and (p["map_live_at"] as Vector3).distance_to(pos) < step:
			continue
		p["map_live_at"] = pos
		record(a, pid, off, pos, float(p.get("yaw", 0.0)))


## Turn the map in slot `addr` to another page (by hand: early maps).
static func turn_page(a: GameAuthority, pid: int, addr: String, delta: int) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null or not is_map(str(st["item"])):
		return a._fail(pid, "")
	var n := page_count(st)
	if n <= 1:
		return a._fail(pid, "This map has only one page.")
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


# --- reading a map (UI) -------------------------------------------------------

## Which slot M opens: the map in hand, else the one in the off-hand, or "".
static func viewed_addr(inv: Dictionary) -> String:
	var st = Inventory.held(inv)
	if st != null and is_map(str(st["item"])):
		return Inventory.selected_addr(inv)
	var off = Inventory.get_slot(inv, Hands.OFFHAND)
	if off != null and is_map(str(off["item"])):
		return Hands.OFFHAND
	return ""


## What to draw for the map in `addr`: the current page with faded cells
## left out, its marks, and every recorded arrow. live: the player's own
## arrow follows them now (a live map in the off-hand).
static func view(a: GameAuthority, pid: int, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null or not is_map(str(st["item"])):
		return {}
	var item := str(st["item"])
	var cfg := tier_cfg(item)
	var live := addr == Hands.OFFHAND and is_live(item)
	var md: Dictionary = st.get("map", {})   # read only: views never change the stack
	var pages: Array = md.get("pages", [])
	var at := int(md.get("page", 0))
	var pg: Dictionary = pages[at] if at < pages.size() else {}
	var out := {"item": item, "tier": int(cfg["tier"]), "q": float(st.get("q", 50.0)), "ochre": bool(st.get("ochre", false)),
		"page": at, "pages": page_count(st), "name": str(pg.get("name", "")), "records": cfg["records"],
		"hill_y": int(settings()["hill_y"]), "live": live, "anchored": bool(pg.get("anchored", false)), "addr": addr}
	if not out["anchored"]:
		out["side"] = side_for(item, float(out["q"]))
		out["n"] = int(cfg["cells"])
		out["arrows"] = []
		out["marks"] = []
		return out
	out["side"] = float(pg["side"])
	out["n"] = int(pg["n"])
	out["c"] = pg["c"]
	var g: PackedByteArray = (pg["grid"] as PackedByteArray).duplicate()
	var fade_h := float(cfg.get("fade_days", 0)) * 24.0
	var known := 0
	var faded := 0
	if fade_h > 0.0:
		var t: PackedFloat32Array = pg["t"]
		for i in g.size():
			if g[i] != UNKNOWN and a.clock.hours - t[i] > fade_h:
				g[i] = UNKNOWN
				faded += 1
	for i in g.size():
		if g[i] != UNKNOWN:
			known += 1
	out["grid"] = g
	out["h"] = pg["h"]
	out["known"] = known
	out["faded"] = faded
	out["marks"] = (pg["marks"] as Dictionary).values()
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
	out["arrows"] = arrows
	return out


## The minimap: the live map in the off-hand, or {} when there is none.
static func minimap_view(a: GameAuthority, pid: int) -> Dictionary:
	var off = Inventory.get_slot(a.inventory(pid), Hands.OFFHAND)
	if off == null or not is_live(str(off["item"])):
		return {}
	return view(a, pid, Hands.OFFHAND)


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
	if page_count(st) > 1:
		txt += " per page, %d pages (on page %d)" % [page_count(st), at + 1]
	txt += ". " + ("Hold it in your off-hand (F) as a live minimap." if is_live(item) else "Hold R to mark it; it doesn't work from the off-hand.")
	if float(cfg.get("fade_days", 0)) > 0.0:
		txt += " Scratched marks fade after about %d days." % int(cfg["fade_days"])
	return txt
