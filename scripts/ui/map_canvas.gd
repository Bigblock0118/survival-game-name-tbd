class_name MapCanvas
extends Control
## Draws map pages from Maps.view (the full map screen and the map slot's
## minimap). Reworked for a better look (asked for by Block, 2026-12-20),
## after his concept art (docs/concepts/map_tiers_stone_age.jpg): the page
## sits on its material (MapSurface: pecked stone, birch bark, a carved board,
## bound boards) and its marks are cut into it, a dark groove with a pale lip:
## shorelines traced round the water with ripples inside, ranges of peaks for
## hills (ochre on their shaded side on maps with ochre), little pictograph
## trees for forest, pebbles for bare rock, dashed trails. Signs (MapSigns:
## your fires, storage and traps, and the named signs marked by hand) and each
## player's arrow, a flint point in their own colour, sit on top.
##
## Pages became 4 times as wide with the same square size (Block, 2026-12-23,
## question 2800), up to 128 x 128 squares, and drawing a whole page took
## about 14 microseconds a marked square: 8 ms for a full 24 x 24 page, done
## again every 4 m a live map marks. So the land is now drawn in tiles of
## TILE x TILE squares, each kept as a picture (a SubViewport rendered once);
## when the page changes only the tiles whose squares changed (and their
## neighbours' edges) are drawn again, a few a frame from the frame's shared
## budget (FrameBudget), nearest first, and only tiles in sight are made.
##
## What is shown is a window on the world: the minimap follows you, showing
## follow_m metres round you (Block, question 2801: about 256 m), across the
## edges of a self-paging map's pages (question 2802); the map screen shows
## the current page, zoomed with the mouse wheel and dragged to pan.
##
## Three layers: the surface (the material and its wear, redrawn only when
## the canvas or the map's look changes), the land (the tile pictures placed
## in the window, clipped to the page) and the top (arrows, signs, names, on
## every view). pixel > 1 draws the tiles that many times smaller with the
## hills, trees and ripples as pixel signs and shows them scaled up crisp (a
## chunky look). North is up (-Z).

signal pressed(world: Vector2, sign_i: int, button: int)

const TILE := 16   ## squares a side of one tile picture
const TILE_CAP_US := 4000   ## most of a frame's shared budget tile drawing takes
const PPC_STEPS := [4, 6, 8, 12, 16, 24]   ## pixels a square a tile is drawn at, the first at least what the screen shows
const ZOOM_MAX := 8.0

var view := {}
var pixel := 1   ## > 1: the land is drawn this many times smaller, scaled up crisp
var names := true   ## draw sign names (the minimap leaves them out)
var washes := false   ## colour under water, woods and rock (the minimap; MapGuides)
var guides := false   ## compass points, a scale bar and a halo under your arrow (the minimap)
var interactive := false   ## clicks report the map spot and sign under the pointer; the wheel zooms and a drag pans
var selected := -1   ## a hand sign drawn highlighted (the map screen)
var pending = null   ## world spot (Vector2) a new sign is about to go on, drawn as a cross
var follow_m := 0.0   ## > 0: a live view shows this many metres round your arrow (the minimap)
var zoom := 1.0   ## the map screen: 1 shows the whole page
var pan := Vector2.ZERO   ## the map screen: metres the window is moved from the page's centre

var _back: _Layer
var _clip: Control
var _land: _Land
var _top: _Layer
var _tiles_root: Node
var _sheets := {}   # sheet id -> {"data", "glob", "tiles": {Vector2i: {"vp", "layer", "dirty", "drawn"}}}
var _ppc := 0
var _built_pixel := 0
var _back_key := 0
var _tile_us := 2000.0   # running estimate of one tile's drawing time
var _drag_from = null   # where a press began (local), for telling a drag from a click
var _dragged := false

const INK := {1: Color(0.27, 0.25, 0.22), 2: Color(0.27, 0.2, 0.14), 3: Color(0.22, 0.13, 0.07), 4: Color(0.21, 0.12, 0.06)}
const OCHRE := Color(0.76, 0.32, 0.14)
const WATER_T := 0.3   # where the traced shoreline runs (0 land .. 1 water)


class _Layer extends Control:
	var canvas: MapCanvas
	var top := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if top:
			canvas.draw_top(self, size)
		else:
			canvas.draw_back(self, size)


## The tile pictures placed in the window (inside the clip at the page area).
class _Land extends Control:
	var canvas: MapCanvas

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		canvas.draw_land(self)


## One tile's drawing, inside its SubViewport.
class _Tile extends Control:
	var canvas: MapCanvas
	var sheet := {}
	var t := Vector2i.ZERO
	var ppc := 8

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if sheet.is_empty():
			return   # made, not yet given its squares
		var t0 := Time.get_ticks_usec()
		canvas.draw_tile(self, sheet, t, float(ppc))
		var us := Time.get_ticks_usec() - t0
		canvas._tile_us = lerpf(canvas._tile_us, float(us), 0.3)
		FrameBudget.spend(t0)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _ready() -> void:
	_build()


func _build() -> void:
	if _built_pixel == pixel and _top != null:
		return
	_built_pixel = pixel
	for c in get_children():
		c.queue_free()
	_sheets.clear()
	_back = _Layer.new()
	_back.canvas = self
	_back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_back)
	_clip = Control.new()
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_clip)
	_land = _Land.new()
	_land.canvas = self
	_land.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if pixel > 1 else CanvasItem.TEXTURE_FILTER_LINEAR
	_clip.add_child(_land)
	_top = _Layer.new()
	_top.canvas = self
	_top.top = true
	_top.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_top)
	_tiles_root = Node.new()
	add_child(_tiles_root)
	_back_key = 0
	_fit()


## The pixel factor for the chosen look (data/maps.json settings.look;
## question 1240): 1 when carved.
static func look_pixel(minimap: bool) -> int:
	var s := Maps.settings()
	if str(s.get("look", "carved")) != "pixel":
		return 1
	return maxi(1, int(s.get("pixel_minimap" if minimap else "pixel_screen", 2)))


func set_pixel(p: int) -> void:
	pixel = maxi(1, p)
	if is_inside_tree():
		_build()
		show_view(view)


func show_view(v: Dictionary) -> void:
	view = v
	if _top == null:
		_build()
	mouse_filter = Control.MOUSE_FILTER_STOP if interactive else Control.MOUSE_FILTER_IGNORE
	var bk := hash([v.get("tier", 0), snappedf(float(v.get("wear", 0.0)), 0.02), size])
	if bk != _back_key:
		_back_key = bk
		_back.queue_redraw()
	_take_sheets(v)
	_sync_tiles()
	_land.queue_redraw()
	_top.queue_redraw()


## Forget the window's zoom and pan (the map screen opens on the whole page).
func reset_window() -> void:
	zoom = 1.0
	pan = Vector2.ZERO


func _fit() -> void:
	if _clip == null:
		return
	var r := MapSurface.inner(size)
	_clip.position = r.position
	_clip.size = r.size
	_land.position = Vector2.ZERO
	_land.size = r.size


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _back != null:
		_fit()
		_back_key = 0
		_back.queue_redraw()
		_sync_tiles()
		_land.queue_redraw()
		_top.queue_redraw()


## What the land depends on besides the squares themselves: every tile is
## drawn again when this changes (and the old key, kept for the checks).
static func _key(v: Dictionary) -> int:
	if v.is_empty():
		return 1
	return hash([v.get("tier", 0), v.get("anchored", false), v.get("grid", PackedByteArray()), v.get("h", PackedByteArray()),
		v.get("tr", PackedByteArray()), roundi(float(v.get("q", 0.0))), snappedf(float(v.get("wear", 0.0)), 0.02), v.get("ochre", false)])


static func _look_key(v: Dictionary, ppc: int) -> int:
	return hash([v.get("tier", 0), roundi(float(v.get("q", 0.0))), snappedf(float(v.get("wear", 0.0)), 0.02), v.get("ochre", false), v.get("records", []), ppc])


# --- the window -------------------------------------------------------------------

## The world spot at the window's centre and the metres it spans.
func window() -> Array:
	if view.is_empty() or not bool(view.get("anchored", false)):
		return [Vector2.ZERO, 1.0]
	var c := Vector2(float(view["c"][0]), float(view["c"][1]))
	if follow_m > 0.0 and bool(view.get("live", false)):
		for ar in view.get("arrows", []):
			if bool(ar["now"]):
				return [Vector2(float(ar["x"]), float(ar["z"])), follow_m]
	var span := float(view["side"]) / clampf(zoom, 1.0, ZOOM_MAX)
	return [c + pan, span]


## Local position of a world point on the canvas (sz is the canvas size).
func to_local_pt(sz: Vector2, x: float, z: float) -> Vector2:
	var r := MapSurface.inner(sz)
	var w := window()
	return r.get_center() + (Vector2(x, z) - (w[0] as Vector2)) * (r.size.x / float(w[1]))


## The world spot under a local point, or null off the page area.
func to_world(local: Vector2) -> Variant:
	if view.is_empty() or not bool(view.get("anchored", false)):
		return null
	var r := MapSurface.inner(size)
	if not r.has_point(local):
		return null
	var w := window()
	return (w[0] as Vector2) + (local - r.get_center()) * (float(w[1]) / r.size.x)


## The pages to draw: a self-paging live map's pages near you on the
## minimap, otherwise the current page.
func _view_sheets(v: Dictionary) -> Array:
	if v.is_empty() or not bool(v.get("anchored", false)):
		return []
	if follow_m > 0.0 and v.has("sheets"):
		return v["sheets"]
	return [{"page": int(v.get("page", 0)), "c": v["c"], "side": float(v["side"]), "n": int(v["n"]), "grid": v["grid"], "h": v["h"],
		"tr": v.get("tr", PackedByteArray())}]


## The pixels a square is drawn at in the tiles: the first step at least
## what the window shows on screen (smaller for the pixel look).
func _want_ppc(sh: Dictionary) -> int:
	var w := window()
	var px := MapSurface.inner(size).size.x / maxf(1.0, float(w[1])) * float(sh["side"]) / int(sh["n"])
	px /= float(pixel)
	for st in PPC_STEPS:
		if float(st) >= px * 0.9:
			return int(st)
	return int(PPC_STEPS[-1])


## Take the view's pages: new and changed squares mark their tiles to be
## drawn again (with the squares round them, whose drawing reaches over).
func _take_sheets(v: Dictionary) -> void:
	var want := {}
	for sh in _view_sheets(v):
		want[int(sh["page"])] = sh
	for id in _sheets.keys():
		if not want.has(id):
			_free_sheet(id)
	for id in want:
		var sh: Dictionary = want[id]
		var ppc := _want_ppc(sh)
		var glob := _look_key(v, ppc)
		if not _sheets.has(id):
			_sheets[id] = {"data": sh, "glob": glob, "tiles": {}, "ppc": ppc}
			continue
		var rec: Dictionary = _sheets[id]
		var old: Dictionary = rec["data"]
		rec["data"] = sh
		if int(rec["glob"]) != glob or int(old["n"]) != int(sh["n"]) or old["c"] != sh["c"]:
			rec["glob"] = glob
			rec["ppc"] = ppc
			for tk in rec["tiles"]:
				rec["tiles"][tk]["dirty"] = true
			continue
		if old["grid"] == sh["grid"] and old["h"] == sh["h"] and old["tr"] == sh["tr"]:
			continue
		for tk in changed_tiles(old, sh):
			if rec["tiles"].has(tk):
				rec["tiles"][tk]["dirty"] = true


## Tiles whose drawing changes between two forms of a page: rows compared
## whole first, then the changed runs found square by square, each grown by
## the 2 squares whose drawing depends on a square (shorelines, summits,
## trail joins reach one square; their drawing reaches one more).
static func changed_tiles(old: Dictionary, new: Dictionary) -> Array:
	var n := int(new["n"])
	var nt := ceili(float(n) / TILE)
	var out := {}
	for key in ["grid", "h", "tr"]:
		var a: PackedByteArray = old.get(key, PackedByteArray())
		var b: PackedByteArray = new.get(key, PackedByteArray())
		if a == b:
			continue
		if a.size() != b.size() or b.size() != n * n:
			for tz in nt:
				for tx in nt:
					out[Vector2i(tx, tz)] = true
			return out.keys()
		for z in n:
			var i0 := z * n
			if a.slice(i0, i0 + n) == b.slice(i0, i0 + n):
				continue
			var lo := n
			var hi := -1
			for x in n:
				if a[i0 + x] != b[i0 + x]:
					lo = mini(lo, x)
					hi = x
			for tz in range(maxi(0, (z - 2) / TILE), mini(nt - 1, (z + 2) / TILE) + 1):
				for tx in range(maxi(0, (lo - 2) / TILE), mini(nt - 1, (hi + 2) / TILE) + 1):
					out[Vector2i(tx, tz)] = true
	return out.keys()


func _free_sheet(id: int) -> void:
	var rec: Dictionary = _sheets[id]
	for tk in rec["tiles"]:
		(rec["tiles"][tk]["vp"] as Node).queue_free()
	_sheets.erase(id)


## Make the tiles in sight (and a little round it) that hold marked
## squares, and let go of those well out of sight.
func _sync_tiles() -> void:
	if _tiles_root == null:
		return
	var w := window()
	var span := float(w[1])
	var c: Vector2 = w[0]
	for id in _sheets:
		var rec: Dictionary = _sheets[id]
		var sh: Dictionary = rec["data"]
		var n := int(sh["n"])
		var side := float(sh["side"])
		var sq := side / n
		var o := Vector2(float(sh["c"][0]), float(sh["c"][1])) - Vector2.ONE * side * 0.5
		var tm := sq * TILE
		var nt := ceili(float(n) / TILE)
		var reach := span * 0.65   # the window and a little round it, so tiles you walk toward are drawn before they show
		var lo := (((c - Vector2.ONE * reach) - o) / tm).floor()
		var hi := (((c + Vector2.ONE * reach) - o) / tm).floor()
		var ppc := _want_ppc(sh)
		if ppc != int(rec["ppc"]):
			rec["ppc"] = ppc
			rec["glob"] = _look_key(view, ppc)
			for tk in rec["tiles"]:
				rec["tiles"][tk]["dirty"] = true
		var tiles: Dictionary = rec["tiles"]
		for tk in tiles.keys():
			if tk.x < lo.x - 2 or tk.y < lo.y - 2 or tk.x > hi.x + 2 or tk.y > hi.y + 2:
				(tiles[tk]["vp"] as Node).queue_free()
				tiles.erase(tk)
		var g: PackedByteArray = sh["grid"]
		for tz in range(maxi(0, int(lo.y)), mini(nt - 1, int(hi.y)) + 1):
			for tx in range(maxi(0, int(lo.x)), mini(nt - 1, int(hi.x)) + 1):
				var tk := Vector2i(tx, tz)
				if tiles.has(tk) or not _tile_marked(g, n, tk):
					continue
				var vp := SubViewport.new()
				vp.transparent_bg = true
				vp.disable_3d = true
				vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
				var layer := _Tile.new()
				layer.canvas = self
				vp.add_child(layer)
				_tiles_root.add_child(vp)
				tiles[tk] = {"vp": vp, "layer": layer, "dirty": true, "drawn": false}


static func _tile_marked(g: PackedByteArray, n: int, tk: Vector2i) -> bool:
	for z in range(maxi(0, tk.y * TILE - 1), mini(n, tk.y * TILE + TILE + 1)):
		var i0 := z * n + maxi(0, tk.x * TILE - 1)
		var i1 := z * n + mini(n, tk.x * TILE + TILE + 1)
		var row := g.slice(i0, i1)
		if row.count(Maps.UNKNOWN) != row.size():
			return true
	return false


## Draw the dirty tiles in sight, nearest the window's centre first, as many
## as this frame's share of the shared budget allows (at least one).
func _process(_delta: float) -> void:
	if _sheets.is_empty() or not is_visible_in_tree():
		return
	var todo := []
	var w := window()
	var c: Vector2 = w[0]
	for id in _sheets:
		var rec: Dictionary = _sheets[id]
		var sh: Dictionary = rec["data"]
		var sq := float(sh["side"]) / int(sh["n"])
		var o := Vector2(float(sh["c"][0]), float(sh["c"][1])) - Vector2.ONE * float(sh["side"]) * 0.5
		for tk in rec["tiles"]:
			var tr: Dictionary = rec["tiles"][tk]
			if tr["dirty"]:
				var mid := o + (Vector2(tk) + Vector2(0.5, 0.5)) * sq * TILE
				todo.append([mid.distance_squared_to(c), id, tk])
	if todo.is_empty():
		return
	todo.sort_custom(func(p, q): return p[0] < q[0])
	var budget := FrameBudget.take(TILE_CAP_US)
	var count := maxi(1, floori(float(budget) / maxf(200.0, _tile_us)))
	for k in mini(count, todo.size()):
		var rec: Dictionary = _sheets[todo[k][1]]
		var tr: Dictionary = rec["tiles"][todo[k][2]]
		var layer: _Tile = tr["layer"]
		var vp: SubViewport = tr["vp"]
		var ppc := int(rec["ppc"])
		layer.sheet = rec["data"]
		layer.t = todo[k][2]
		layer.ppc = ppc
		var px := Vector2i(TILE * ppc, TILE * ppc)
		if vp.size != px:
			vp.size = px
		layer.size = Vector2(px)
		layer.queue_redraw()
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		tr["dirty"] = false
		tr["drawn"] = true
	_land.queue_redraw()


## How many tiles are still waiting to be drawn (the checks).
func tiles_waiting() -> int:
	var n := 0
	for id in _sheets:
		for tk in _sheets[id]["tiles"]:
			if _sheets[id]["tiles"][tk]["dirty"]:
				n += 1
	return n


## How many tile pictures exist (the checks).
func tile_count() -> int:
	var n := 0
	for id in _sheets:
		n += (_sheets[id]["tiles"] as Dictionary).size()
	return n


# --- drawing --------------------------------------------------------------------------

func draw_back(ci: CanvasItem, sz: Vector2) -> void:
	if view.is_empty():
		return
	var tier := int(view["tier"])
	MapSurface.paint(ci, sz, tier, maxf(1.0, roundf(minf(sz.x, sz.y) / 260.0)))
	_draw_wear(ci, sz, tier, float(view.get("wear", 0.0)), colors(view)["surf"])


## Place the drawn tiles in the window.
func draw_land(ci: Control) -> void:
	if view.is_empty() or not bool(view.get("anchored", false)):
		return
	var w := window()
	var span := float(w[1])
	var c: Vector2 = w[0]
	var scale := ci.size.x / span
	for id in _sheets:
		var rec: Dictionary = _sheets[id]
		var sh: Dictionary = rec["data"]
		var sq := float(sh["side"]) / int(sh["n"])
		var o := Vector2(float(sh["c"][0]), float(sh["c"][1])) - Vector2.ONE * float(sh["side"]) * 0.5
		for tk in rec["tiles"]:
			var tr: Dictionary = rec["tiles"][tk]
			if not tr["drawn"]:
				continue
			var at := ci.size * 0.5 + (o + Vector2(tk) * sq * TILE - c) * scale
			ci.draw_texture_rect((tr["vp"] as SubViewport).get_texture(), Rect2(at, Vector2.ONE * sq * TILE * scale), false)


## Draw tile `t` of a page: its squares with one round it (whose cut lines
## reach in), the picture's pixel (0, 0) at the tile's corner.
func draw_tile(ci: CanvasItem, sh: Dictionary, t: Vector2i, cs: float) -> void:
	if view.is_empty():
		return
	var n := int(sh["n"])
	var x0 := maxi(0, t.x * TILE - 1)
	var x1 := mini(n, t.x * TILE + TILE + 1)
	var z0 := maxi(0, t.y * TILE - 1)
	var z1 := mini(n, t.y * TILE + TILE + 1)
	var origin := -Vector2(t * TILE) * cs
	var col := colors(view)
	var surf: Color = col["surf"]
	var ink: Color = col["ink"]
	var lip: Color = col["lip"]
	var g: PackedByteArray = sh["grid"]
	var recs: Array = view.get("records", [])
	var lw := maxf(1.0, roundf(cs / 7.0))
	var aa := pixel <= 1
	if washes:
		MapGuides.wash(ci, origin, n, cs, g, Rect2i(x0, z0, x1 - x0, z1 - z0))
	# Ground you have seen: a light stipple.
	for cz in range(z0, z1):
		for cx in range(x0, x1):
			var i := cz * n + cx
			var k := g[i]
			if (k == Maps.OPEN or k == Maps.FOREST) and _h(i, 3) < 0.5:
				var cell := origin + Vector2(cx, cz) * cs
				ci.draw_rect(Rect2((cell + Vector2(_h(i, 4), _h(i, 5)) * cs).round(), Vector2.ONE * lw), Color(ink, 0.45))
	if recs.has("water"):
		_draw_water(ci, origin, n, cs, g, Rect2i(x0, z0, x1 - x0, z1 - z0), ink, lip, lw, aa)
	_draw_trails(ci, origin, n, cs, g, sh.get("tr", PackedByteArray()), Rect2i(x0, z0, x1 - x0, z1 - z0), ink.lerp(surf, 0.2), lip, lw)
	draw_features(ci, origin, n, cs, sh, Rect2i(x0, z0, x1 - x0, z1 - z0), 1.0 if pixel > 1 else 0.0, lw)


## Rock, ripples, hills and trees in `rect` (squares), row by row from the
## top so nearer ones overlap. ps 0 draws them as cut lines; ps > 0 as pixel
## signs that many pixels to a dot (the pixel look).
func draw_features(ci: CanvasItem, origin: Vector2, n: int, cs: float, sh: Dictionary, rect: Rect2i, ps: float, lw: float) -> void:
	var col := colors(view)
	var surf: Color = col["surf"]
	var ink: Color = col["ink"]
	var lip: Color = col["lip"]
	var accent: Color = col["accent"]
	var aa := true
	var g: PackedByteArray = sh["grid"]
	var h: PackedByteArray = sh["h"]
	var recs: Array = view.get("records", [])
	var hill_y := int(view.get("hill_y", 42))
	var wear := float(view.get("wear", 0.0))
	var sloppy := (1.0 - clampf(float(view.get("q", 50.0)) / 100.0, 0.0, 1.0)) * 0.3 + wear * 0.15
	var ochre := bool(view.get("ochre", false))
	var shade := accent if ochre else ink.lerp(surf, 0.45)
	var tree_ink := accent.lerp(ink, 0.45) if ochre else ink
	# Tree strokes and ripples are gathered and drawn in a few calls at the
	# end (a call each cost more than the drawing; trees and hills never
	# share a square, so the overlap order of peaks is kept).
	var b_lip := PackedVector2Array()
	var b_ink := PackedVector2Array()
	var b_ripple := PackedVector2Array()
	for cz in range(rect.position.y, rect.end.y):
		for cx in range(rect.position.x, rect.end.x):
			var i := cz * n + cx
			var k := g[i]
			if k == Maps.UNKNOWN:
				continue
			var jit := Vector2(_h(i, 1) - 0.5, _h(i, 2) - 0.5) * cs * sloppy
			var mid := origin + (Vector2(cx, cz) + Vector2(0.5, 0.5)) * cs + jit
			if k == Maps.WATER:
				var wmid := origin + (Vector2(cx, cz) + Vector2(0.5 + (0.15 if cz % 2 == 0 else -0.15), 0.5)) * cs
				if ps > 0.0:
					_glyph(ci, GLYPHS["wave"], wmid, ps, Color(ink, 0.85), shade, surf, lip)
				else:
					var ww := cs * 0.32
					var a1 := wmid + Vector2(-ww * 0.33, -cs * 0.08)
					var a2 := wmid + Vector2(ww * 0.33, cs * 0.08)
					b_ripple.append_array([wmid + Vector2(-ww, 0), a1, a1, a2, a2, wmid + Vector2(ww, 0)])
				continue
			if k == Maps.ROCK:
				if ps > 0.0:
					_glyph(ci, GLYPHS["rock"], mid, ps, ink, shade, surf, lip)
				else:
					for d in 3:
						var p := origin + (Vector2(cx, cz) + Vector2(0.2 + _h(i, 10 + d) * 0.6, 0.2 + _h(i, 20 + d) * 0.6)) * cs
						var pr := maxf(1.0, cs * (0.06 + _h(i, 30 + d) * 0.05))
						ci.draw_circle(p + Vector2(0.5, 0.5) * lw, pr, lip)
						ci.draw_circle(p, pr, ink)
			var hill := recs.has("hills") and int(h[i]) >= hill_y
			if hill:
				# Peaks where the ground tops out, and a few between, so
				# hills read as ranges rather than a field of marks.
				if _summit(g, h, n, cx, cz) or ((cx + cz * 2) % 4 == 0 and _h(i, 40) < 0.45):
					var up := clampf(float(int(h[i]) - hill_y) / 14.0, 0.0, 1.0)
					if ps > 0.0:
						_glyph(ci, GLYPHS["peak_big" if up > 0.25 else "peak"], mid, ps, ink, shade, surf, lip)
					else:
						var w := cs * (1.05 + up * 0.35 + _h(i, 41) * 0.2)
						_peak(ci, mid + Vector2(0, cs * 0.3), w, cs * (0.6 + up * 0.6), surf, ink, lip, accent, ochre, lw, aa)
			elif k == Maps.FOREST:
				var count := 2 if cs >= (30.0 if ps > 0.0 else 22.0) else 1
				for tt in count:
					var off := Vector2((_h(i, 50 + tt) - 0.5) * 0.5, (tt - (count - 1) * 0.5) * 0.4) * cs if count > 1 else Vector2.ZERO
					var fir := _h(i, 60 + tt) < 0.55
					if ps > 0.0:
						_glyph(ci, GLYPHS["fir" if fir else "leafy"], mid + off, ps, tree_ink, shade, surf, lip)
					else:
						var st: Array = _tree(ci, mid + off, clampf(cs * (0.7 if count == 1 else 0.5), 4.0, 18.0), fir, tree_ink, lip, lw, aa, true)
						b_lip.append_array(st[0])
						b_ink.append_array(st[1])
	var bw := maxf(1.0, lw * 0.9)
	if not b_ripple.is_empty():
		ci.draw_multiline(b_ripple, Color(ink, 0.8), maxf(1.0, lw * 0.8), aa)
	if not b_ink.is_empty():
		ci.draw_multiline(b_lip, lip, bw, aa)
		ci.draw_multiline(b_ink, tree_ink, bw, aa)


static func _h(i: int, salt: int) -> float:
	return WorldGenerator.hash3(i, salt, 7, 3)


## Ink, lip (the pale edge of a cut), accent and halo for a view.
static func colors(v: Dictionary) -> Dictionary:
	var tier := int(v.get("tier", 3))
	var surf := MapSurface.surf_color(tier)
	var ink: Color = INK.get(tier, INK[3])
	var wear := float(v.get("wear", 0.0))   # age wear (Block, Q73): marks blur into the surface
	ink = ink.lerp(surf, wear * 0.45)
	var accent := OCHRE.lerp(surf, wear * 0.4) if bool(v.get("ochre", false)) else ink.lerp(surf, 0.25)
	return {"surf": surf, "ink": ink, "lip": surf.lightened(0.28), "accent": accent, "halo": surf.lightened(0.12)}



## Pixel signs for the terrain in pixel views: # ink, o shade (ochre on maps
## that have it), , the surface (so nearer signs hide farther ones).
const GLYPHS := {
	"fir": ["..#..", ".###.", "..#..", ".###.", "#####", "..#.."],
	"leafy": [".###.", "##o##", "#o###", ".###.", "..#..", "..#.."],
	"peak": ["...#...", "..#o#..", ".#,oo#.", "#,,ooo#"],
	"peak_big": ["....#....", "...#o#...", "..#,oo#..", ".#,,ooo#.", "#,,,oooo#"],
	"wave": [".##..#", "#..##."],
	"rock": [".#..", "#,#.", ".#.#", "..#,"],
}


## Draw pixel rows centred on `at` (bottom centre for tall signs), snapped
## to the pixel grid, with a pale lip below and right of each dark dot.
static func _glyph(ci: CanvasItem, rows: Array, at: Vector2, ps: float, ink: Color, shade: Color, surf: Color, lip: Color) -> void:
	var w := str(rows[0]).length()
	var tl := ((at - Vector2(w, rows.size()) * ps * 0.5) / ps).round() * ps
	for pass_i in 2:
		for y in rows.size():
			var row := str(rows[y])
			for x in row.length():
				var ch := row[x]
				if ch == ".":
					continue
				var p := tl + Vector2(x, y) * ps
				if pass_i == 0:
					if ch == "#":
						ci.draw_rect(Rect2(p + Vector2(ps, ps), Vector2(ps, ps)), lip)
				else:
					ci.draw_rect(Rect2(p, Vector2(ps, ps)), ink if ch == "#" else (shade if ch == "o" else surf))


## A square at least as high as every marked square round it.
static func _summit(g: PackedByteArray, h: PackedByteArray, n: int, cx: int, cz: int) -> bool:
	var here := int(h[cz * n + cx])
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var x := cx + dx
			var z := cz + dz
			if (dx == 0 and dz == 0) or x < 0 or z < 0 or x >= n or z >= n or g[z * n + x] == Maps.UNKNOWN:
				continue
			if int(h[z * n + x]) > here:
				return false
	return true


## Water: the shoreline traced (marching squares on a half-square lattice,
## so it bends round rather than stepping square by square) and cut in, with
## ripples on the water inside. Only the squares in `rect` are traced.
func _draw_water(ci: CanvasItem, origin: Vector2, n: int, cs: float, g: PackedByteArray, rect: Rect2i, ink: Color, lip: Color, lw: float, aa: bool) -> void:
	var i0 := rect.position.x * 2
	var j0 := rect.position.y * 2
	var mx := rect.size.x * 2 + 1
	var mz := rect.size.y * 2 + 1
	var f := PackedFloat32Array()
	f.resize(mx * mz)
	for jj in mz:
		var j := j0 + jj
		var za := (j - 1) / 2 if j % 2 == 1 else clampi(j / 2 - 1, 0, n - 1)
		var zb := za if j % 2 == 1 else clampi(j / 2, 0, n - 1)
		for ii in mx:
			var i := i0 + ii
			var xa := (i - 1) / 2 if i % 2 == 1 else clampi(i / 2 - 1, 0, n - 1)
			var xb := xa if i % 2 == 1 else clampi(i / 2, 0, n - 1)
			var k1 := g[za * n + xa]
			var k2 := g[za * n + xb]
			var k3 := g[zb * n + xa]
			var k4 := g[zb * n + xb]
			if k1 == Maps.UNKNOWN or k2 == Maps.UNKNOWN or k3 == Maps.UNKNOWN or k4 == Maps.UNKNOWN:
				f[jj * mx + ii] = -1.0
			else:
				f[jj * mx + ii] = ((1.0 if k1 == Maps.WATER else 0.0) + (1.0 if k2 == Maps.WATER else 0.0)
					+ (1.0 if k3 == Maps.WATER else 0.0) + (1.0 if k4 == Maps.WATER else 0.0)) * 0.25
	var half := cs * 0.5
	var segs := PackedVector2Array()
	for jj in mz - 1:
		for ii in mx - 1:
			var a := f[jj * mx + ii]
			var b := f[jj * mx + ii + 1]
			var c := f[(jj + 1) * mx + ii + 1]
			var d := f[(jj + 1) * mx + ii]
			if minf(minf(a, b), minf(c, d)) < 0.0:
				continue
			var idx := (8 if a > WATER_T else 0) | (4 if b > WATER_T else 0) | (2 if c > WATER_T else 0) | (1 if d > WATER_T else 0)
			if idx == 0 or idx == 15:
				continue
			var p0 := origin + Vector2(i0 + ii, j0 + jj) * half
			var top := p0 + Vector2(half * _t(a, b), 0)
			var right := p0 + Vector2(half, half * _t(b, c))
			var bottom := p0 + Vector2(half * _t(d, c), half)
			var left := p0 + Vector2(0, half * _t(a, d))
			match idx:
				1, 14:
					segs.append_array([left, bottom])
				2, 13:
					segs.append_array([bottom, right])
				3, 12:
					segs.append_array([left, right])
				4, 11:
					segs.append_array([top, right])
				5:
					segs.append_array([left, top, bottom, right])
				6, 9:
					segs.append_array([top, bottom])
				7, 8:
					segs.append_array([left, top])
				10:
					segs.append_array([top, right, left, bottom])
	if not segs.is_empty():
		var w := maxf(1.0, lw * 1.2)
		var shifted := PackedVector2Array()
		for p in segs:
			shifted.append(p + Vector2(w, w) * 0.6)
		ci.draw_multiline(shifted, lip, w, aa)
		ci.draw_multiline(segs, ink, w, aa)


static func _t(u: float, v: float) -> float:
	return clampf((WATER_T - u) / (v - u), 0.0, 1.0) if absf(v - u) > 0.0001 else 0.5


## Worn trails (Block, question 72): dashed lines joining neighbouring trail
## squares, heavier where the ground is packed; a lone square gets a dash.
func _draw_trails(ci: CanvasItem, origin: Vector2, n: int, cs: float, g: PackedByteArray, tr: PackedByteArray, rect: Rect2i, col: Color, lip: Color, lw: float) -> void:
	if tr.size() != n * n:
		return
	for cz in range(rect.position.y, rect.end.y):
		for cx in range(rect.position.x, rect.end.x):
			var i := cz * n + cx
			if tr[i] == 0 or g[i] == Maps.UNKNOWN:
				continue
			var mid := origin + (Vector2(cx, cz) + Vector2(0.5, 0.5)) * cs
			var joined := false
			# Right, down and the two down diagonals: each pair is drawn once.
			for d in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1)]:
				var nx: int = cx + d.x
				var nz: int = cz + d.y
				if nx < 0 or nz >= n or nx >= n:
					continue
				var j := nz * n + nx
				if tr[j] == 0 or g[j] == Maps.UNKNOWN:
					continue
				# Skip a diagonal when the corner is already joined squarely.
				if d.x != 0 and d.y != 0 and (tr[cz * n + nx] != 0 or tr[nz * n + cx] != 0):
					continue
				joined = true
				var wd := lw * (1.3 if mini(tr[i], tr[j]) == 2 else 0.8)
				var to := origin + (Vector2(nx, nz) + Vector2(0.5, 0.5)) * cs
				ci.draw_dashed_line(mid + Vector2(wd, wd) * 0.6, to + Vector2(wd, wd) * 0.6, lip, wd, maxf(3.0, cs * 0.28))
				ci.draw_dashed_line(mid, to, col, wd, maxf(3.0, cs * 0.28))
			if not joined:
				var lone := true
				for d in [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1), Vector2i(1, -1)]:
					var nx: int = cx + d.x
					var nz: int = cz + d.y
					if nx >= 0 and nz >= 0 and nx < n and tr[nz * n + nx] != 0:
						lone = false
				if lone:
					ci.draw_line(mid - Vector2(cs * 0.25, 0), mid + Vector2(cs * 0.25, 0), col, lw * (1.3 if tr[i] == 2 else 0.8))


## A peak: filled with the surface (so ranges overlap), cut in, with hatching
## (or ochre, on maps that have it) on its shaded right side.
func _peak(ci: CanvasItem, base: Vector2, w: float, hgt: float, surf: Color, ink: Color, lip: Color, accent: Color, ochre: bool, lw: float, aa: bool) -> void:
	var l := base + Vector2(-w * 0.5, 0)
	var t := base + Vector2(0, -hgt)
	var rr := base + Vector2(w * 0.5, 0)
	ci.draw_colored_polygon(PackedVector2Array([l, t, rr]), surf)
	if ochre:
		ci.draw_colored_polygon(PackedVector2Array([t, rr, base + Vector2(w * 0.08, 0)]), Color(accent, 0.85))
	else:
		for s in 2:
			var f := 0.35 + s * 0.25
			var a := t.lerp(rr, f)
			ci.draw_line(a, a + (base - t) * 0.35 + Vector2(-w * 0.06, 0), Color(ink, 0.7), maxf(1.0, lw * 0.7), aa)
	var line := PackedVector2Array([l, t, rr])
	var shifted := PackedVector2Array([l + Vector2(lw, lw) * 0.6, t + Vector2(lw, lw) * 0.6, rr + Vector2(lw, lw) * 0.6])
	ci.draw_polyline(shifted, lip, lw, aa)
	ci.draw_polyline(line, ink, lw * 1.2, aa)


## A pictograph tree: a fir (a stem with branches sloping down) or a leafy
## tree (a round crown on a stem). With `batch` the strokes are not drawn but
## returned, [lip lines, ink lines], for the caller to draw at once (a
## leafy crown is still drawn here).
func _tree(ci: CanvasItem, at: Vector2, s: float, fir: bool, ink: Color, lip: Color, lw: float, aa: bool, batch := false) -> Array:
	var w := maxf(1.0, lw * 0.9)
	var foot := at + Vector2(0, s * 0.5)
	var tip := at - Vector2(0, s * 0.5)
	var lines := PackedVector2Array([foot, tip])
	var cr := s * 0.3
	var cc := tip + Vector2(0, cr)
	if fir:
		for b in 3:
			var y := tip.lerp(foot, 0.2 + b * 0.22)
			var span := s * (0.16 + b * 0.09)
			lines.append_array([y, y + Vector2(-span, span * 0.7), y, y + Vector2(span, span * 0.7)])
	else:
		lines = PackedVector2Array([foot, cc + Vector2(0, cr * 0.75)])   # the stem, up to the crown
	var lips := PackedVector2Array()
	for p in lines:
		lips.append(p + Vector2(w, w) * 0.6)
	if not batch:
		ci.draw_multiline(lips, lip, w, aa)
		ci.draw_multiline(lines, ink, w, aa)
	if not fir:
		# A cloud of a crown: three lobes.
		for lobe in [Vector2(-0.5, 0.2), Vector2(0.5, 0.2), Vector2(0, -0.35)]:
			ci.draw_circle(cc + lobe * cr + Vector2(w, w) * 0.6, cr * 0.62, lip, true, -1.0, aa)
		for lobe in [Vector2(-0.5, 0.2), Vector2(0.5, 0.2), Vector2(0, -0.35)]:
			ci.draw_circle(cc + lobe * cr, cr * 0.62, ink, true, -1.0, aa)
	return [lips, lines]


## Age wear on top: bark cracks along its grain, stone pits and chips.
func _draw_wear(ci: CanvasItem, sz: Vector2, tier: int, wear: float, surf: Color) -> void:
	if wear <= 0.0:
		return
	var r := MapSurface.inner(sz)
	var n := roundi(wear * 10.0)
	for i in n:
		var p := r.position + Vector2(_h(i, 61), _h(i, 62)) * r.size
		if tier == 2:
			var ln := (0.15 + _h(i, 63) * 0.3) * r.size.x
			var pts := PackedVector2Array([p])
			for s in 4:
				pts.append(p + Vector2(ln * (s + 1) / 4.0, (_h(i * 7 + s, 64) - 0.5) * r.size.y * 0.015))
			ci.draw_polyline(pts, Color(0.18, 0.14, 0.1, 0.75), maxf(1.0, r.size.x / 340.0))
		else:
			for j in 6:
				var q := p + Vector2(_h(i * 9 + j, 65) - 0.5, _h(i * 9 + j, 66) - 0.5) * r.size.x * 0.06
				ci.draw_circle(q, r.size.x * (0.003 + _h(i * 9 + j, 67) * 0.006), surf.lightened(0.12))


# --- the top: signs, names and arrows -------------------------------------------

## Pixel size of signs for this canvas.
func sign_px(sz: Vector2) -> float:
	if pixel > 1:
		return float(pixel)
	return maxf(1.0, roundf(minf(sz.x, sz.y) / 230.0))


## The hand sign under a local point (-1 when none).
func sign_at(local: Vector2) -> int:
	if view.is_empty() or not bool(view.get("anchored", false)):
		return -1
	var best := -1
	var best_d := sign_px(size) * 8.0
	var signs: Array = view.get("signs", [])
	for i in signs.size():
		var s: Dictionary = signs[i]
		var d := to_local_pt(size, float(s["x"]), float(s["z"])).distance_to(local)
		if d < best_d:
			best_d = d
			best = i
	return best


func draw_top(ci: CanvasItem, sz: Vector2) -> void:
	if view.is_empty():
		return
	var col := colors(view)
	var ink: Color = col["ink"]
	var halo: Color = col["halo"]
	var surf: Color = col["surf"]
	var font := get_theme_default_font()
	if not bool(view.get("anchored", false)):
		ci.draw_string(font, Vector2(0, sz.y * 0.5), "Blank: hold R to mark it", HORIZONTAL_ALIGNMENT_CENTER, sz.x, 14, ink)
		return
	var ps := sign_px(sz)
	var r := MapSurface.inner(sz)
	var room := r.grow(ps * 4.0)
	var sign_accent := OCHRE if bool(view.get("ochre", false)) else ink.lerp(surf, 0.3)
	var marks: Array = (view.get("marks", []) as Array).duplicate()
	var fs := clampi(roundi(ps * 6.0), 11, 16)
	# Other pages the minimap reaches over: their marks and signs too.
	var others := []
	if follow_m > 0.0:
		for sh in view.get("sheets", []):
			if int(sh["page"]) != int(view.get("page", 0)):
				marks.append_array(sh.get("marks", []))
				others.append_array(sh.get("signs", []))
	for m in marks:
		var mp := to_local_pt(sz, float(m[0]), float(m[1]))
		if room.has_point(mp):
			MapSigns.draw(ci, str(m[2]), mp, ps, ink, sign_accent, Color(halo, 0.85))
	var signs: Array = view.get("signs", [])
	for i in signs.size() + others.size():
		var s: Dictionary = signs[i] if i < signs.size() else others[i - signs.size()]
		var p := to_local_pt(sz, float(s["x"]), float(s["z"]))
		if not room.has_point(p):
			continue
		if i == selected:
			ci.draw_arc(p, ps * 8.5, 0, TAU, 24, OCHRE, maxf(2.0, ps))
		MapSigns.draw(ci, str(s["icon"]), p, ps, ink, sign_accent, Color(halo, 0.9))
		var nm := str(s.get("name", ""))
		if names and nm != "":
			var tw := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var at := Vector2(p.x - tw * 0.5, p.y + ps * 7.0 + fs * 0.8).round()
			ci.draw_string_outline(font, at, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(halo, 0.9))
			ci.draw_string(font, at, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	if pending != null:
		var pp := to_local_pt(sz, (pending as Vector2).x, (pending as Vector2).y)
		var k := ps * 4.0
		for d in [Vector2(k, k), Vector2(k, -k)]:
			ci.draw_line(pp - d + Vector2(1, 1), pp + d + Vector2(1, 1), Color(halo, 0.9), maxf(3.0, ps * 1.5))
			ci.draw_line(pp - d, pp + d, OCHRE, maxf(2.0, ps))
	var w := window()
	var cs := r.size.x / float(w[1]) * float(view["side"]) / int(view["n"])
	var taken := []   # edge points in use
	if view.has("home"):
		var camp_at: Variant = _draw_home(ci, sz, ps, ink, halo, font)
		if camp_at != null:
			taken.append(camp_at)
	for ar in view.get("arrows", []):
		var p := to_local_pt(sz, float(ar["x"]), float(ar["z"]))
		if not room.has_point(p):
			continue
		var yaw := float(ar["yaw"])
		var fwd := Vector2(-sin(yaw), -cos(yaw))
		var sd := Vector2(-fwd.y, fwd.x)
		var ln := clampf(cs * 0.9, 14.0, 26.0)
		var c: Color = ar["color"]
		if not bool(ar["now"]) and not ar.has("name"):
			c = c.lerp(surf, 0.35)
		elif bool(ar["now"]) and guides:
			MapGuides.halo(ci, p)
		# A leaf-shaped flint point, base notched.
		var pts := PackedVector2Array([p + fwd * ln * 0.62, p + fwd * ln * 0.1 + sd * ln * 0.3, p - fwd * ln * 0.38 + sd * ln * 0.22,
			p - fwd * ln * 0.22, p - fwd * ln * 0.38 - sd * ln * 0.22, p + fwd * ln * 0.1 - sd * ln * 0.3])
		ci.draw_colored_polygon(pts, c)
		ci.draw_line(p + fwd * ln * 0.5, p - fwd * ln * 0.15, c.lightened(0.3), 1.5)
		pts.append(pts[0])
		ci.draw_polyline(pts, ink, 1.6, true)
		if ar.has("name"):
			MapMarkers.name_tag(ci, self, sz, p, str(ar["name"]))
	if guides:
		MapGuides.compass_and_scale(ci, font, r, r.size.x / float(w[1]))
	MapMarkers.draw(ci, self, sz, taken)


## Your camp on a live map (Block, question 2114): its sign where it is on
## the page, or an arrow at the page's edge pointing toward it, with how far.
func _draw_home(ci: CanvasItem, sz: Vector2, ps: float, ink: Color, halo: Color, font: Font) -> Variant:
	var h: Dictionary = view["home"]
	var r := MapSurface.inner(sz)
	var camp := to_local_pt(sz, float(h["x"]), float(h["z"]))
	if r.has_point(camp):
		for s in view.get("signs", []):
			if str(s.get("auto", "")) == "camp" or (str(s["icon"]) == "camp" and Vector2(float(s["x"]) - float(h["x"]), float(s["z"]) - float(h["z"])).length() < 4.0):
				return null   # the map's own "My camp" sign shows it already
		MapSigns.draw(ci, "camp", camp, ps, ink, OCHRE, Color(halo, 0.9))
		return null
	var from := r.get_center()
	for ar in view.get("arrows", []):
		if bool(ar["now"]):
			from = to_local_pt(sz, float(ar["x"]), float(ar["z"]))
	var at := home_edge(MapMarkers.inner_edge(self, sz), from, camp)
	var dir := (camp - at).normalized()
	var sd := Vector2(-dir.y, dir.x)
	var ln := maxf(16.0, ps * 9.0)
	ci.draw_circle(at, ln * 0.62, Color(halo, 0.9))
	var pts := PackedVector2Array([at + dir * ln * 0.9, at - dir * ln * 0.4 + sd * ln * 0.48, at - dir * ln * 0.1, at - dir * ln * 0.4 - sd * ln * 0.48])
	ci.draw_colored_polygon(pts, OCHRE)
	pts.append(pts[0])
	ci.draw_polyline(pts, ink, 1.6, true)
	var fs := clampi(roundi(ps * 6.0), 11, 15)
	var txt := "Camp %s" % Units.length(float(h["d"]), 0)
	var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var tp := at - dir * ln * 1.5 - Vector2(tw * 0.5, -fs * 0.35)
	tp = Vector2(clampf(tp.x, r.position.x + 2.0, r.end.x - tw - 2.0), clampf(tp.y, r.position.y + fs, r.end.y - 2.0)).round()
	ci.draw_string_outline(font, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(halo, 0.95))
	ci.draw_string(font, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	return at


## Where the line from `from` toward `to` leaves rect `r` (`from` is kept
## inside it first).
static func home_edge(r: Rect2, from: Vector2, to: Vector2) -> Vector2:
	var s := from.clamp(r.position, r.end)
	var d := to - s
	if d.length() < 0.001:
		return s
	d = d.normalized()
	var t := INF
	if d.x > 0.0001:
		t = minf(t, (r.end.x - s.x) / d.x)
	elif d.x < -0.0001:
		t = minf(t, (r.position.x - s.x) / d.x)
	if d.y > 0.0001:
		t = minf(t, (r.end.y - s.y) / d.y)
	elif d.y < -0.0001:
		t = minf(t, (r.position.y - s.y) / d.y)
	return s + d * t


## The map screen: a click reports the spot and the sign under it; the wheel
## zooms round the pointer, and a drag (any button, past a few pixels) pans.
func _gui_input(event: InputEvent) -> void:
	if not interactive:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			zoom_at(mb.position, 1.25 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 0.8)
			accept_event()
			return
		if mb.pressed:
			_drag_from = mb.position
			_dragged = false
			accept_event()
			return
		if _drag_from != null and not _dragged:
			var w = to_world(mb.position)
			if w != null:
				pressed.emit(w, sign_at(mb.position), mb.button_index)
		_drag_from = null
		accept_event()
	elif event is InputEventMouseMotion and _drag_from != null:
		var mm := event as InputEventMouseMotion
		if not _dragged and (mm.position - (_drag_from as Vector2)).length() < 5.0:
			return
		_dragged = true
		var r := MapSurface.inner(size)
		pan -= mm.relative * (float(window()[1]) / r.size.x)
		_clamp_pan()
		show_view(view)
		accept_event()


## Zoom the map screen by `f` keeping the spot under `local` where it is.
func zoom_at(local: Vector2, f: float) -> void:
	if view.is_empty() or not bool(view.get("anchored", false)):
		return
	var before = to_world(local)
	zoom = clampf(zoom * f, 1.0, ZOOM_MAX)
	if before != null:
		var after = to_world(local)
		if after != null:
			pan += (before as Vector2) - (after as Vector2)
	_clamp_pan()
	show_view(view)


## Keep the window over the page (at zoom 1 it shows the whole page).
func _clamp_pan() -> void:
	if view.is_empty() or not view.has("side"):
		return
	var lim := float(view["side"]) * 0.5 * (1.0 - 1.0 / clampf(zoom, 1.0, ZOOM_MAX))
	pan = pan.clamp(Vector2.ONE * -lim, Vector2.ONE * lim)
