class_name MapCanvas
extends Control
## Draws one map page from Maps.view (the full map screen and the map slot's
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
## Two layers: the ground (surface and terrain) redraws only when what the
## page shows changes; the top (arrows, signs, names) redraws on every view.
## pixel > 1 draws the ground that many times smaller and scales it up crisp
## (a chunky look); the top stays sharp. North is up (-Z).

signal pressed(world: Vector2, sign_i: int, button: int)

var view := {}
var pixel := 1   ## > 1: the ground is drawn this many times smaller, scaled up crisp
var names := true   ## draw sign names (the minimap leaves them out)
var interactive := false   ## clicks report the map spot and sign under the pointer
var selected := -1   ## a hand sign drawn highlighted (the map screen)
var pending = null   ## world spot (Vector2) a new sign is about to go on, drawn as a cross

var _ground: _Layer
var _mid: _Layer
var _top: _Layer
var _box: SubViewportContainer
var _vp: SubViewport
var _ground_key := 0
var _built_pixel := 0

const INK := {1: Color(0.27, 0.25, 0.22), 2: Color(0.27, 0.2, 0.14), 3: Color(0.22, 0.13, 0.07), 4: Color(0.21, 0.12, 0.06)}
const OCHRE := Color(0.76, 0.32, 0.14)
const WATER_T := 0.3   # where the traced shoreline runs (0 land .. 1 water)


class _Layer extends Control:
	var canvas: MapCanvas
	var top := false
	var mid := false   ## pixel views: the hills, trees and ripples as crisp pixel signs

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if top:
			canvas.draw_top(self, size)
		elif mid:
			canvas.draw_features(self, size, float(canvas.pixel))
		else:
			canvas.draw_ground(self, size)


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
	_ground = _Layer.new()
	_ground.canvas = self
	if pixel > 1:
		_box = SubViewportContainer.new()
		_box.stretch = false
		_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_box.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(_box)
		_vp = SubViewport.new()
		_vp.transparent_bg = true
		_vp.disable_3d = true
		_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		_box.add_child(_vp)
		_box.scale = Vector2.ONE * pixel
		_vp.add_child(_ground)
	else:
		_box = null
		_vp = null
		_ground.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(_ground)
	_mid = null
	if pixel > 1:
		_mid = _Layer.new()
		_mid.canvas = self
		_mid.mid = true
		_mid.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(_mid)
	_top = _Layer.new()
	_top.canvas = self
	_top.top = true
	_top.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_top)
	_ground_key = 0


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
	_fit()
	var key := _key(v)
	if key != _ground_key:
		_ground_key = key
		_ground.queue_redraw()
		if _mid != null:
			_mid.queue_redraw()
	_top.queue_redraw()


## The ground layer fills the canvas, or its smaller viewport (pixel > 1).
func _fit() -> void:
	if _vp != null:
		var want := Vector2i((size / pixel).ceil())
		if _vp.size != want:
			_vp.size = want
		_ground.position = Vector2.ZERO
		_ground.size = Vector2(want)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _ground != null:
		_fit()
		_ground.queue_redraw()
		if _mid != null:
			_mid.queue_redraw()
		_top.queue_redraw()


## What the ground layer depends on: redrawn only when this changes.
static func _key(v: Dictionary) -> int:
	if v.is_empty():
		return 1
	return hash([v.get("tier", 0), v.get("anchored", false), v.get("grid", PackedByteArray()), v.get("h", PackedByteArray()),
		v.get("tr", PackedByteArray()), roundi(float(v.get("q", 0.0))), snappedf(float(v.get("wear", 0.0)), 0.02), v.get("ochre", false)])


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


# --- the ground: surface and terrain -------------------------------------------

func draw_ground(ci: CanvasItem, sz: Vector2) -> void:
	if view.is_empty():
		return
	var tier := int(view["tier"])
	var lw := maxf(1.0, roundf(minf(sz.x, sz.y) / 260.0))
	MapSurface.paint(ci, sz, tier, lw)
	if not bool(view.get("anchored", false)):
		return
	var r := MapSurface.inner(sz)
	var col := colors(view)
	var surf: Color = col["surf"]
	var ink: Color = col["ink"]
	var lip: Color = col["lip"]
	var n := int(view["n"])
	var cs := r.size.x / n
	var g: PackedByteArray = view["grid"]
	var recs: Array = view["records"]
	var wear := float(view.get("wear", 0.0))
	var aa := pixel <= 1
	# Ground you have seen: a light stipple.
	for i in g.size():
		var k := g[i]
		if k == Maps.OPEN or k == Maps.FOREST:
			if _h(i, 3) < 0.5:
				var cell := r.position + Vector2(i % n, i / n) * cs
				ci.draw_rect(Rect2((cell + Vector2(_h(i, 4), _h(i, 5)) * cs).round(), Vector2.ONE * lw), Color(ink, 0.45))
	if recs.has("water"):
		_draw_water(ci, r, n, cs, g, ink, lip, lw, aa)
	_draw_trails(ci, r, n, cs, g, ink.lerp(surf, 0.2), lip, lw)
	if pixel <= 1:
		draw_features(ci, sz, 0.0)
	_draw_wear(ci, sz, tier, wear, surf)


## Rock, ripples, hills and trees, row by row from the top so nearer ones
## overlap. ps 0 draws them as cut lines; ps > 0 as pixel signs that many
## screen pixels to a dot (pixel views).
func draw_features(ci: CanvasItem, sz: Vector2, ps: float) -> void:
	if view.is_empty() or not bool(view.get("anchored", false)):
		return
	var r := MapSurface.inner(sz)
	var col := colors(view)
	var surf: Color = col["surf"]
	var ink: Color = col["ink"]
	var lip: Color = col["lip"]
	var accent: Color = col["accent"]
	var lw := maxf(1.0, roundf(minf(sz.x, sz.y) / 260.0))
	var aa := true
	var n := int(view["n"])
	var cs := r.size.x / n
	var g: PackedByteArray = view["grid"]
	var h: PackedByteArray = view["h"]
	var recs: Array = view["records"]
	var hill_y := int(view["hill_y"])
	var wear := float(view.get("wear", 0.0))
	var sloppy := (1.0 - clampf(float(view["q"]) / 100.0, 0.0, 1.0)) * 0.3 + wear * 0.15
	var ochre := bool(view.get("ochre", false))
	var shade := accent if ochre else ink.lerp(surf, 0.45)
	var tree_ink := accent.lerp(ink, 0.45) if ochre else ink
	for cz in n:
		for cx in n:
			var i := cz * n + cx
			var k := g[i]
			if k == Maps.UNKNOWN:
				continue
			var jit := Vector2(_h(i, 1) - 0.5, _h(i, 2) - 0.5) * cs * sloppy
			var mid := r.position + (Vector2(cx, cz) + Vector2(0.5, 0.5)) * cs + jit
			if k == Maps.WATER:
				var wmid := r.position + (Vector2(cx, cz) + Vector2(0.5 + (0.15 if cz % 2 == 0 else -0.15), 0.5)) * cs
				if ps > 0.0:
					_glyph(ci, GLYPHS["wave"], wmid, ps, Color(ink, 0.85), shade, surf, lip)
				else:
					var ww := cs * 0.32
					var a1 := wmid + Vector2(-ww * 0.33, -cs * 0.08)
					var a2 := wmid + Vector2(ww * 0.33, cs * 0.08)
					ci.draw_polyline(PackedVector2Array([wmid + Vector2(-ww, 0), a1, a2, wmid + Vector2(ww, 0)]), Color(ink, 0.8), maxf(1.0, lw * 0.8), aa)
				continue
			if k == Maps.ROCK:
				if ps > 0.0:
					_glyph(ci, GLYPHS["rock"], mid, ps, ink, shade, surf, lip)
				else:
					for d in 3:
						var p := r.position + (Vector2(cx, cz) + Vector2(0.2 + _h(i, 10 + d) * 0.6, 0.2 + _h(i, 20 + d) * 0.6)) * cs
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
				for t in count:
					var off := Vector2((_h(i, 50 + t) - 0.5) * 0.5, (t - (count - 1) * 0.5) * 0.4) * cs if count > 1 else Vector2.ZERO
					var fir := _h(i, 60 + t) < 0.55
					if ps > 0.0:
						_glyph(ci, GLYPHS["fir" if fir else "leafy"], mid + off, ps, tree_ink, shade, surf, lip)
					else:
						_tree(ci, mid + off, clampf(cs * (0.7 if count == 1 else 0.5), 5.0, 18.0), fir, tree_ink, lip, lw, aa)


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
## ripples on the water inside.
func _draw_water(ci: CanvasItem, r: Rect2, n: int, cs: float, g: PackedByteArray, ink: Color, lip: Color, lw: float, aa: bool) -> void:
	var m := n * 2 + 1
	var f := PackedFloat32Array()
	f.resize(m * m)
	for j in m:
		for i in m:
			var xs: Array[int] = []
			var zs: Array[int] = []
			if i % 2 == 1:
				xs.append((i - 1) / 2)
			else:
				xs.append(clampi(i / 2 - 1, 0, n - 1))
				xs.append(clampi(i / 2, 0, n - 1))
			if j % 2 == 1:
				zs.append((j - 1) / 2)
			else:
				zs.append(clampi(j / 2 - 1, 0, n - 1))
				zs.append(clampi(j / 2, 0, n - 1))
			var sum := 0.0
			var cnt := 0
			var unknown := false
			for cz in zs:
				for cx in xs:
					var k := g[cz * n + cx]
					if k == Maps.UNKNOWN:
						unknown = true
					elif k == Maps.WATER:
						sum += 1.0
					cnt += 1
			f[j * m + i] = -1.0 if unknown else sum / cnt
	var half := cs * 0.5
	var segs := PackedVector2Array()
	for j in m - 1:
		for i in m - 1:
			var a := f[j * m + i]
			var b := f[j * m + i + 1]
			var c := f[(j + 1) * m + i + 1]
			var d := f[(j + 1) * m + i]
			if minf(minf(a, b), minf(c, d)) < 0.0:
				continue
			var idx := (8 if a > WATER_T else 0) | (4 if b > WATER_T else 0) | (2 if c > WATER_T else 0) | (1 if d > WATER_T else 0)
			if idx == 0 or idx == 15:
				continue
			var p0 := r.position + Vector2(i, j) * half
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
## tree (a round crown on a stem).
func _tree(ci: CanvasItem, at: Vector2, s: float, fir: bool, ink: Color, lip: Color, lw: float, aa: bool) -> void:
	var w := maxf(1.0, lw * 0.9)
	var foot := at + Vector2(0, s * 0.5)
	var tip := at - Vector2(0, s * 0.5)
	var lines := PackedVector2Array([foot, tip])
	if fir:
		for b in 3:
			var y := tip.lerp(foot, 0.2 + b * 0.22)
			var span := s * (0.16 + b * 0.09)
			lines.append_array([y, y + Vector2(-span, span * 0.7), y, y + Vector2(span, span * 0.7)])
		var lips := PackedVector2Array()
		for p in lines:
			lips.append(p + Vector2(w, w) * 0.6)
		ci.draw_multiline(lips, lip, w, aa)
		ci.draw_multiline(lines, ink, w, aa)
	else:
		var cr := s * 0.3
		var cc := tip + Vector2(0, cr)
		ci.draw_line(foot + Vector2(w, w) * 0.6, cc + Vector2(w, w) * 0.6, lip, w, aa)
		ci.draw_line(foot, cc, ink, w, aa)
		# A cloud of a crown: three lobes.
		for lobe in [Vector2(-0.5, 0.2), Vector2(0.5, 0.2), Vector2(0, -0.35)]:
			ci.draw_circle(cc + lobe * cr + Vector2(w, w) * 0.6, cr * 0.62, lip, true, -1.0, aa)
		for lobe in [Vector2(-0.5, 0.2), Vector2(0.5, 0.2), Vector2(0, -0.35)]:
			ci.draw_circle(cc + lobe * cr, cr * 0.62, ink, true, -1.0, aa)


## Worn trails (Block, question 72): dashed lines joining neighbouring trail
## squares, heavier where the ground is packed; a lone square gets a dash.
func _draw_trails(ci: CanvasItem, r: Rect2, n: int, cs: float, g: PackedByteArray, col: Color, lip: Color, lw: float) -> void:
	var tr: PackedByteArray = view.get("tr", PackedByteArray())
	if tr.size() != n * n:
		return
	for i in tr.size():
		if tr[i] == 0 or g[i] == Maps.UNKNOWN:
			continue
		var cx := i % n
		var cz := i / n
		var mid := r.position + (Vector2(cx, cz) + Vector2(0.5, 0.5)) * cs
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
			var to := r.position + (Vector2(nx, nz) + Vector2(0.5, 0.5)) * cs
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

## Local position of a world point on the page (or null for a blank page).
func to_local_pt(sz: Vector2, x: float, z: float) -> Vector2:
	var r := MapSurface.inner(sz)
	var side := float(view["side"])
	var origin := Vector2(float(view["c"][0]), float(view["c"][1])) - Vector2.ONE * side * 0.5
	return r.position + (Vector2(x, z) - origin) * (r.size.x / side)


## The world spot under a local point, or null off the page.
func to_world(local: Vector2) -> Variant:
	if view.is_empty() or not bool(view.get("anchored", false)):
		return null
	var r := MapSurface.inner(size)
	if not r.has_point(local):
		return null
	var side := float(view["side"])
	var origin := Vector2(float(view["c"][0]), float(view["c"][1])) - Vector2.ONE * side * 0.5
	return origin + (local - r.position) * (side / r.size.x)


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
	var sign_accent := OCHRE if bool(view.get("ochre", false)) else ink.lerp(surf, 0.3)
	for m in view.get("marks", []):
		var sym := str(m[2])
		MapSigns.draw(ci, sym, to_local_pt(sz, float(m[0]), float(m[1])), ps, ink, sign_accent, Color(halo, 0.85))
	var signs: Array = view.get("signs", [])
	var fs := clampi(roundi(ps * 6.0), 11, 16)
	for i in signs.size():
		var s: Dictionary = signs[i]
		var p := to_local_pt(sz, float(s["x"]), float(s["z"]))
		if not MapSurface.inner(sz).grow(ps * 4.0).has_point(p):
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
	var r := MapSurface.inner(sz)
	var cs := r.size.x / int(view["n"])
	if view.has("home"):
		_draw_home(ci, sz, ps, ink, halo, font)
	for ar in view.get("arrows", []):
		var p := to_local_pt(sz, float(ar["x"]), float(ar["z"]))
		var yaw := float(ar["yaw"])
		var fwd := Vector2(-sin(yaw), -cos(yaw))
		var sd := Vector2(-fwd.y, fwd.x)
		var ln := clampf(cs * 0.9, 14.0, 26.0)
		var c: Color = ar["color"]
		if not bool(ar["now"]):
			c = c.lerp(surf, 0.35)
		# A leaf-shaped flint point, base notched.
		var pts := PackedVector2Array([p + fwd * ln * 0.62, p + fwd * ln * 0.1 + sd * ln * 0.3, p - fwd * ln * 0.38 + sd * ln * 0.22,
			p - fwd * ln * 0.22, p - fwd * ln * 0.38 - sd * ln * 0.22, p + fwd * ln * 0.1 - sd * ln * 0.3])
		ci.draw_colored_polygon(pts, c)
		ci.draw_line(p + fwd * ln * 0.5, p - fwd * ln * 0.15, c.lightened(0.3), 1.5)
		pts.append(pts[0])
		ci.draw_polyline(pts, ink, 1.6, true)


## Your camp on a live map (Block, question 2114): its sign where it is on
## the page, or an arrow at the page's edge pointing toward it, with how far.
func _draw_home(ci: CanvasItem, sz: Vector2, ps: float, ink: Color, halo: Color, font: Font) -> void:
	var h: Dictionary = view["home"]
	var r := MapSurface.inner(sz)
	var camp := to_local_pt(sz, float(h["x"]), float(h["z"]))
	if r.has_point(camp):
		for s in view.get("signs", []):
			if str(s.get("auto", "")) == "camp" or (str(s["icon"]) == "camp" and Vector2(float(s["x"]) - float(h["x"]), float(s["z"]) - float(h["z"])).length() < 4.0):
				return   # the map's own "My camp" sign shows it already
		MapSigns.draw(ci, "camp", camp, ps, ink, OCHRE, Color(halo, 0.9))
		return
	var from := r.get_center()
	for ar in view.get("arrows", []):
		if bool(ar["now"]):
			from = to_local_pt(sz, float(ar["x"]), float(ar["z"]))
	var inset := r.grow(-maxf(16.0, ps * 10.0))
	var at := home_edge(inset, from, camp)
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


func _gui_input(event: InputEvent) -> void:
	if not interactive or not (event is InputEventMouseButton) or not event.pressed:
		return
	var w = to_world(event.position)
	if w == null:
		return
	pressed.emit(w, sign_at(event.position), event.button_index)
	accept_event()
