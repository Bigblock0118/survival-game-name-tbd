class_name TechTreeView
extends Control
## One page of the drawn tech tree (asked for by Block, 2026-12-26; chapter
## pages, 2026-12-28): cards on a parchment journal page joined by curved
## arrows, laid out by `TechPages`. The turning points are larger with a double
## frame, a box not yet in reach is a wax seal, and what an age takes from
## earlier ones is named in pills at the left. Drag to pan, the wheel zooms, a
## click picks a box (its way back lights up in gold and the rest dims). Draws
## only; `TechTreePanel` owns the choices and the card beside it.

signal picked(nid: String)
signal jump(nid: String)   # a pill, or a double click on the overview: show the box on its age's page

const NODE := Vector2(212.0, 54.0)
const KEY_NODE := Vector2(224.0, 64.0)   # a turning point
const OVER_NODE := Vector2(236.0, 72.0)   # one on the overview
const SEAL := 40.0   # a box not yet in reach
const COL_GAP := 44.0
const OVER_GAP := 56.0
const ROW_H := 68.0
const OVER_ROW_H := 112.0
const PILL := Vector2(172.0, 26.0)
const PILL_GAP := 5.0
const HEAD_H := 30.0   # the line of age names on the overview and over the pills
const PART := Vector2(236.0, 70.0)   # a building part, under an age's tree
const PART_GAP := 14.0
const PART_ROW := 78.0
const BUILD_GAP := 34.0   # between the tree and its building parts
const PAD := 16.0   # parchment round the tree
const ZOOM_MIN := 0.5
const ZOOM_MAX := 1.6
const OPEN_MIN := 0.8   # a page opens no smaller than this
const CLICK_SLOP := 5.0

const COL_MADE := Color(0.31, 0.49, 0.22)
const COL_HAVE := Color(0.52, 0.43, 0.27)
const COL_READY := Color(0.80, 0.57, 0.08)
const COL_SHORT := Color(0.66, 0.32, 0.18)
const COL_FAR := Color(0.62, 0.54, 0.40)
const FILL := {
	"made": Color(0.925, 0.900, 0.745),
	"have": Color(0.962, 0.920, 0.800),
	"ready": Color(1.000, 0.918, 0.640),
	"short": Color(0.962, 0.920, 0.800),
	"far": Color(0.900, 0.845, 0.710),
}
const PAGE := Color(0.898, 0.839, 0.714)   # dimmed cards fade into it
const CANVAS_EDGE := Color(0.50, 0.40, 0.26)
const SEPIA := Color(0.30, 0.19, 0.09)   # a line to a thing made
const EMBER := Color(0.87, 0.50, 0.07)   # a line that can be followed now, and the way to the picked box
const KEY_EDGE := Color(0.34, 0.22, 0.08)
const COL_UNREAD := Color(0.93, 0.66, 0.10)
const COL_PIN := Color(0.70, 0.16, 0.10)
const WAX := Color(0.52, 0.20, 0.13)
const WAX_DARK := Color(0.34, 0.11, 0.07)

var graph: Dictionary = {}
var states: Dictionary = {}
var vis: Dictionary = {}   # the boxes the Filter choices leave on, every age
var page := TechPages.OVERVIEW
var lay: Dictionary = {}
var mask_far := true   # far boxes are sealed (not in the whole-tree view)
var selected := ""
var pinned := ""   # the player's pinned project (`TechPin`), marked with a pin
var unread: Dictionary = {}   # box id -> true: newly unlocked, drawn with a dot
var zoom := 1.0
var pan := Vector2.ZERO
var _rects := {}   # nid -> its rect in tree pixels
var _pills := {}   # nid -> its pill's rect in tree pixels
var _heads: Array = []   # [[text, tree position, width, colour]]
var _takes := {}   # building part -> the line saying what it takes
var _kinds: Array = []   # [[name, tree x, how many of it are not shown, tree y of that line]]
var _build_top := -1.0   # where the building parts start, -1 with none
var _way := {}   # the picked box and everything it is made from, back to the start
var _named := {}   # names a shown box says it still needs
var _size := Vector2.ZERO
var _drag := false
var _moved := 0.0


func _init() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_DRAG


## Show one page of a graph: its states and the boxes the choices leave on.
func set_data(g: Dictionary, st: Dictionary, shown: Dictionary, on_page: String, mask := true) -> void:
	graph = g
	states = st
	vis = shown
	page = on_page
	mask_far = mask
	_named.clear()
	for nid in shown:
		var s: Dictionary = st.get(nid, {})
		if str(s.get("s", TechGraph.FAR)) == TechGraph.SHORT:
			for name_text in s.get("miss", []):
				_named[str(name_text)] = true
	lay = TechPages.layout(g, shown, on_page)
	_place()
	if selected != "" and not _rects.has(selected) and not _pills.has(selected):
		selected = ""
	_set_way()
	queue_redraw()


## Is box `nid` drawn on this page (as a card, a seal or a pill)?
func has(nid: String) -> bool:
	return _rects.has(nid) or _pills.has(nid)


func _set_way() -> void:
	_way.clear()
	if selected != "" and (graph.get("nodes", {}) as Dictionary).has(selected):
		for nid in TechGraph.way_to(graph, selected):
			_way[nid] = true


func _overview() -> bool:
	return page == TechPages.OVERVIEW


func _place() -> void:
	_rects.clear()
	_pills.clear()
	_heads.clear()
	_takes.clear()
	_kinds.clear()
	_build_top = -1.0
	var over := _overview()
	var wide := OVER_NODE.x if over else NODE.x
	var pitch := wide + (OVER_GAP if over else COL_GAP)
	var row_h := OVER_ROW_H if over else ROW_H
	var left := 0.0
	var top := HEAD_H if over else 0.0
	var bottom := 0.0
	var pill_y := 0.0
	for group: Dictionary in lay.get("pills", []):
		var era := str(group["era"])
		_heads.append([TechGraph.label("pill_from") % TechGraph.era_tab(era), Vector2(0.0, pill_y), PILL.x, TechGraph.era_color(era)])
		pill_y += HEAD_H - 6.0
		for nid: String in group["ids"]:
			_pills[nid] = Rect2(Vector2(0.0, pill_y), PILL)
			pill_y += PILL.y + PILL_GAP
		pill_y += 8.0
	if not _pills.is_empty():
		left = PILL.x + COL_GAP
		bottom = pill_y
	var pos: Dictionary = lay.get("pos", {})
	for nid: String in pos:
		var cell: Vector2 = pos[nid]
		var mid := Vector2(left + cell.x * pitch + wide * 0.5, top + cell.y * row_h + row_h * 0.5)
		var sz := OVER_NODE if over else (KEY_NODE if TechGraph.is_keystone(nid) else NODE)
		if _is_hidden(nid):
			sz = Vector2(SEAL, SEAL)
		_rects[nid] = Rect2(mid - sz * 0.5, sz)
		bottom = maxf(bottom, mid.y + row_h * 0.5)
	var right := PILL.x if not _pills.is_empty() else 0.0
	if not pos.is_empty():
		right = left + (int(lay["cols"]) - 1) * pitch + (OVER_NODE.x if over else KEY_NODE.x)
	if over:
		var order := TechGraph.era_order()
		for i in order.size():
			_heads.append([TechGraph.era_name(order[i]), Vector2(i * pitch, 0.0), wide, TechGraph.era_color(order[i])])
	_size = Vector2(right, bottom)
	_place_parts(lay.get("building", []))


## The building parts under the tree, a column a kind.
func _place_parts(cols: Array) -> void:
	if cols.is_empty():
		return
	_build_top = _size.y + BUILD_GAP
	var top := _build_top + HEAD_H * 2.0
	var foot := top
	for i in cols.size():
		var kind: Dictionary = cols[i]
		var x := i * (PART.x + PART_GAP)
		var y := top
		for nid: String in kind["ids"]:
			var sz := Vector2(SEAL, SEAL) if _is_hidden(nid) else PART
			_rects[nid] = Rect2(Vector2(x, y) + (PART - sz) * 0.5, sz)
			_takes[nid] = TechBuilding.takes(nid)
			y += PART_ROW
		_kinds.append([str(kind["name"]), x, int(kind["more"]), y])
		if int(kind["more"]) > 0:
			y += HEAD_H
		foot = maxf(foot, y)
	_size = Vector2(maxf(_size.x, cols.size() * (PART.x + PART_GAP) - PART_GAP), foot)


func _draw_part_heads() -> void:
	if _build_top < 0.0:
		return
	var heading := UiStyle.heading_font()
	var fs := maxi(8, roundi(TextSize.px(17) * zoom))
	var fs_kind := maxi(8, roundi(TextSize.px(13.5) * zoom))
	var at := _screen(Rect2(0.0, _build_top, _size.x, HEAD_H))
	draw_line(at.position, Vector2(at.end.x, at.position.y), Color(UiStyle.INK_DIM, 0.45), 1.5)
	draw_string(heading, at.position + Vector2(0.0, fs + 7.0 * zoom), TechGraph.label("building"), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiStyle.INK_HEAD)
	for k: Array in _kinds:
		var r := _screen(Rect2(float(k[1]), _build_top + HEAD_H, PART.x, HEAD_H))
		draw_string(heading, r.position + Vector2(0.0, fs_kind + 6.0 * zoom), str(k[0]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs_kind, UiStyle.INK_HEAD)
		if int(k[2]) > 0:
			var m := _screen(Rect2(float(k[1]), float(k[3]), PART.x, HEAD_H))
			draw_string(UiStyle.font(), m.position + Vector2(0.0, fs_kind), TechGraph.label("building_more") % int(k[2]), HORIZONTAL_ALIGNMENT_CENTER, m.size.x, fs_kind, UiStyle.INK_DIM)


## Is there a building section on this page?
func has_parts() -> bool:
	return _build_top >= 0.0


## Bring the building parts to the top of the view.
func show_parts() -> void:
	if _build_top >= 0.0:
		pan.y = PAD - _build_top * zoom
		queue_redraw()


## Size of the drawn page in tree pixels.
func tree_size() -> Vector2:
	return _size


## Open the page: at full size (a little smaller when that shows it all), in
## the middle of the parchment, from the top when it is taller than the view.
func fit() -> void:
	var room := size - Vector2(PAD, PAD) * 2.0
	zoom = 1.0
	if _size.x > 0.0 and room.x > 0.0:
		zoom = clampf(room.x / _size.x, OPEN_MIN, 1.0)
	var drawn := _size * zoom
	pan = Vector2(PAD + maxf(0.0, (room.x - drawn.x) * 0.5), PAD + maxf(0.0, (room.y - drawn.y) * 0.4))
	queue_redraw()


## Open the page with box `nid` in view.
func frame(nid: String) -> void:
	fit()
	keep_in_view(nid)


func zoom_by(f: float, at := Vector2(-1, -1)) -> void:
	if at.x < 0.0:
		at = size * 0.5
	var before := (at - pan) / zoom
	zoom = clampf(zoom * f, ZOOM_MIN, ZOOM_MAX)
	pan = at - before * zoom
	queue_redraw()


## Centre a box in view.
func focus_on(nid: String) -> void:
	if not has(nid):
		return
	pan = size * 0.5 - _rect_of(nid).get_center() * zoom
	queue_redraw()


## Move only as far as needed to have a box wholly on the sheet.
func keep_in_view(nid: String) -> void:
	if not has(nid):
		return
	var r := _screen(_rect_of(nid)).grow(8.0)
	var shift := Vector2.ZERO
	for axis in 2:
		if r.position[axis] < 0.0:
			shift[axis] = -r.position[axis]
		elif r.end[axis] > size[axis]:
			shift[axis] = size[axis] - r.end[axis]
	pan += shift
	queue_redraw()


func select(nid: String) -> void:
	selected = nid
	_set_way()
	queue_redraw()
	picked.emit(nid)


func _rect_of(nid: String) -> Rect2:
	return _rects[nid] if _rects.has(nid) else _pills.get(nid, Rect2())


func _screen(r: Rect2) -> Rect2:
	return Rect2(pan + r.position * zoom, r.size * zoom)


## The card or seal at a screen point, "" if none.
func node_at(at: Vector2) -> String:
	var t := (at - pan) / zoom
	for nid in _rects:
		if (_rects[nid] as Rect2).has_point(t):
			return str(nid)
	return ""


## The pill at a screen point, "" if none.
func pill_at(at: Vector2) -> String:
	var t := (at - pan) / zoom
	for nid in _pills:
		if (_pills[nid] as Rect2).has_point(t):
			return str(nid)
	return ""


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom_by(1.15, mb.position)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom_by(1.0 / 1.15, mb.position)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_MIDDLE or mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				_drag = true
				_moved = 0.0
				if mb.double_click and mb.button_index == MOUSE_BUTTON_LEFT and _overview() and node_at(mb.position) != "":
					_drag = false
					jump.emit(node_at(mb.position))
			else:
				if _drag and mb.button_index == MOUSE_BUTTON_LEFT and _moved < CLICK_SLOP:
					var pill := pill_at(mb.position)
					if pill != "":
						jump.emit(pill)
					else:
						select(node_at(mb.position))
				_drag = false
			accept_event()
	elif event is InputEventMouseMotion and _drag:
		var mm := event as InputEventMouseMotion
		_moved += mm.relative.length()
		pan += mm.relative
		queue_redraw()
		accept_event()


## The box under the mouse: a sealed one says it is unknown, a card with
## something missing says where to look, when that is written.
func _get_tooltip(at_position: Vector2) -> String:
	var nid := node_at(at_position)
	if nid == "":
		nid = pill_at(at_position)
	if nid == "":
		return ""
	if _is_hidden(nid):
		return TechGraph.label("state_far")
	var lines := PackedStringArray()
	var st: Dictionary = states.get(nid, {})
	var state := str(st.get("s", TechGraph.FAR))
	if state == TechGraph.SHORT:
		for pair in TechGraph.missing_clues(graph, st.get("miss", [])):
			lines.append("%s: %s" % [pair[0], pair[1]])
	if state != TechGraph.MADE and state != TechGraph.HAVE and TechGraph.clue(nid) != "":
		lines.append(TechGraph.clue(nid))
	if lines.is_empty():
		return ""
	return str(graph["nodes"][nid]["name"]) + "\n" + "\n".join(lines)


## Is box `nid` named by a shown box that is one thing short? Then it is never
## sealed (Block, 2026-12-28).
func named(nid: String) -> bool:
	return _named.has(str(graph["nodes"][nid]["name"]))


func _is_hidden(nid: String) -> bool:
	return _state(nid) == TechGraph.FAR and mask_far and not bool(graph["nodes"][nid]["leaf"]) and not named(nid)


func _state(nid: String) -> String:
	return str((states.get(nid, {}) as Dictionary).get("s", TechGraph.FAR))


func _done(nid: String) -> bool:
	var s := _state(nid)
	return s == TechGraph.MADE or s == TechGraph.HAVE


## A name that does not fit one line, split at a space into two that do (empty when it fits, or cannot be split).
func _two_lines(font: Font, text: String, fsize: int, max_w: float) -> PackedStringArray:
	if max_w <= 4.0 or not text.contains(" ") or font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x <= max_w:
		return PackedStringArray()
	var best := -1
	var at := text.find(" ")
	while at != -1:
		if font.get_string_size(text.left(at), HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x <= max_w:
			best = at
		at = text.find(" ", at + 1)
	if best == -1:
		return PackedStringArray()
	return PackedStringArray([text.left(best), text.substr(best + 1)])


## Text wrapped at spaces into at most `most` lines; the last is cut short.
func _lines(font: Font, text: String, fsize: int, max_w: float, most: int) -> PackedStringArray:
	var out := PackedStringArray()
	var rest := text
	while out.size() < most - 1:
		var two := _two_lines(font, rest, fsize, max_w)
		if two.is_empty():
			break
		out.append(two[0])
		rest = two[1]
	out.append(_fit_text(font, rest, fsize, max_w))
	return out


func _fit_text(font: Font, text: String, fsize: int, max_w: float) -> String:
	if max_w <= 4.0 or font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x <= max_w:
		return text
	var n := text.length()
	while n > 1 and font.get_string_size(text.left(n) + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x > max_w:
		n -= maxi(1, n / 8)
	return text.left(n).strip_edges() + "…"


func _box(fill: Color, edge: Color, width: float, radius: float, shadow := 0.0, shade := Color(0.25, 0.16, 0.05, 0.22)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = edge
	sb.set_border_width_all(maxi(1, roundi(width)) if width > 0.0 else 0)
	sb.set_corner_radius_all(roundi(radius))
	sb.anti_aliasing = true
	if shadow > 0.0:
		sb.shadow_size = maxi(1, roundi(shadow))
		sb.shadow_color = shade
		sb.shadow_offset = Vector2(0, shadow * 0.3)
	return sb


## The curve from one box to the box made from it, on screen: across from
## side to side, down for one straight under, round the left for one further
## down the same column.
func _curve(a: Rect2, b: Rect2) -> PackedVector2Array:
	var p0 := Vector2(a.end.x, a.get_center().y)
	var p3 := Vector2(b.position.x, b.get_center().y)
	var h := maxf(24.0 * zoom, (p3.x - p0.x) * 0.5)
	var p1 := p0 + Vector2(h, 0.0)
	var p2 := p3 - Vector2(h, 0.0)
	if absf(a.get_center().x - b.get_center().x) < 1.0:
		if b.position.y - a.end.y < ROW_H * zoom * 0.7:
			p0 = Vector2(a.get_center().x, a.end.y)
			p3 = Vector2(b.get_center().x, b.position.y)
			p1 = p0 + Vector2(0.0, (p3.y - p0.y) * 0.5)
			p2 = p3 - Vector2(0.0, (p3.y - p0.y) * 0.5)
		else:
			p0 = Vector2(a.position.x, a.get_center().y)
			p3 = Vector2(b.position.x, b.get_center().y)
			p1 = p0 - Vector2(34.0 * zoom, 0.0)
			p2 = p3 - Vector2(34.0 * zoom, 0.0)
	var out := PackedVector2Array()
	for i in 25:
		var t := i / 24.0
		out.append(p0.bezier_interpolate(p1, p2, p3, t))
	return out


## One arrow for each real need: dark sepia to what is made, ember gold to
## what can be made now and along the way to the picked box, faint dots to
## what is not in reach.
func _draw_edges() -> void:
	var dim_others := selected != ""
	var cell: Dictionary = lay.get("pos", {})
	for pass_hot in [false, true]:
		for e: Array in lay.get("edges", []):
			var a := str(e[0])
			var b := str(e[1])
			var hot: bool = _way.has(a) and _way.has(b)
			if hot != pass_hot or not (_rects.has(a) and _rects.has(b)):
				continue
			var s := _state(b)
			var col := Color(0.47, 0.35, 0.18, 0.6)
			var w := 1.8
			var dotted := false
			if s == TechGraph.MADE or s == TechGraph.HAVE:
				col = Color(SEPIA, 0.85)
				w = 2.2
			elif s == TechGraph.READY:
				col = EMBER
				w = 2.6
			elif s == TechGraph.FAR:
				col = Color(SEPIA, 0.38)
				dotted = true
			if hot:
				col = EMBER
				w = 3.4
				dotted = false
			elif dim_others:
				col.a *= 0.3
			if not hot and cell.has(a) and cell.has(b) and (cell[b] as Vector2).x - (cell[a] as Vector2).x > 1.5:
				# it passes behind other cards: faint until its way is picked
				col.a *= 0.4
				w *= 0.7
			w *= clampf(zoom, 0.6, 1.3)
			var pts := _curve(_screen(_rects[a]), _screen(_rects[b]))
			if dotted:
				var walked := 0.0
				var step := 7.0 * zoom
				for i in pts.size() - 1:
					var seg := pts[i + 1] - pts[i]
					while walked < seg.length():
						draw_circle(pts[i] + seg.normalized() * walked, w * 0.6, col, true, -1.0, true)
						walked += step
					walked -= seg.length()
			else:
				draw_polyline(pts, col, w, true)
			var tip := pts[pts.size() - 1]
			var dir := (tip - pts[pts.size() - 4]).normalized()
			var side := Vector2(-dir.y, dir.x)
			var head := 7.5 * clampf(zoom, 0.6, 1.3)
			draw_colored_polygon(PackedVector2Array([tip, tip - dir * head + side * head * 0.55, tip - dir * head - side * head * 0.55]), col)


## A box not in reach yet: a small wax seal with a question mark.
func _draw_seal(r: Rect2, alpha: float, lit: bool) -> void:
	var mid := r.get_center()
	var rad := r.size.x * 0.5
	var rim := PackedVector2Array()
	for i in 22:
		var ang := TAU * i / 22.0
		rim.append(mid + Vector2.from_angle(ang) * rad * (1.0 if i % 2 == 0 else 0.9))
	var shadow := PackedVector2Array()
	for p in rim:
		shadow.append(p + Vector2(0.0, 2.0 * zoom))
	draw_colored_polygon(shadow, Color(0.2, 0.1, 0.02, 0.22 * alpha))
	draw_colored_polygon(rim, Color(WAX_DARK.lerp(PAGE, 0.18), alpha))
	draw_circle(mid, rad * 0.72, Color(WAX.lerp(PAGE, 0.18), alpha), true, -1.0, true)
	draw_arc(mid, rad * 0.55, 0.0, TAU, 24, Color(WAX_DARK, 0.7 * alpha), maxf(1.0, 1.5 * zoom), true)
	if lit:
		draw_arc(mid, rad * 1.18, 0.0, TAU, 32, EMBER, maxf(1.5, 2.5 * zoom), true)
	var fs := maxi(7, roundi(TextSize.px(17) * zoom))
	draw_string(UiStyle.heading_font(), Vector2(r.position.x, mid.y + fs * 0.36), "?", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, Color(0.96, 0.86, 0.68, alpha))


## A card: its picture in a dark slot (as in the inventory), its name and a
## small line under it.
func _draw_card(nid: String, r: Rect2, related: bool) -> void:
	var n: Dictionary = graph["nodes"][nid]
	var st: Dictionary = states.get(nid, {})
	var s := _state(nid)
	var key := TechGraph.is_keystone(nid)
	var ring: Color = {TechGraph.MADE: COL_MADE, TechGraph.HAVE: COL_HAVE, TechGraph.READY: COL_READY,
		TechGraph.SHORT: COL_SHORT}.get(s, COL_FAR)
	var dim := selected != "" and not related
	var fill: Color = FILL.get(s, FILL["far"])
	var alpha := 0.5 if dim else 1.0
	if dim:
		fill = fill.lerp(PAGE, 0.55)
		ring = ring.lerp(PAGE, 0.55)
	var edge: Color = EMBER if nid == selected or (selected != "" and _way.has(nid)) else ring
	var thick := (3.0 if nid == selected or s == TechGraph.READY else 1.5) * clampf(zoom, 0.6, 1.4)
	var lift := 0.0 if dim else 4.0 * zoom
	var shade := Color(0.25, 0.16, 0.05, 0.25)
	if not dim and (s == TechGraph.READY or nid == selected):
		# what can be made now, and the picked box, glow amber
		lift = 13.0 * zoom
		shade = Color(1.0, 0.66, 0.08, 0.6)
	if key:
		# a turning point: a heavy outer frame, a gap of page, then the card
		var frame := KEY_EDGE.lerp(PAGE, 0.55) if dim else KEY_EDGE
		draw_style_box(_box(PAGE.lightened(0.12), frame, 3.0 * zoom, 10.0 * zoom, lift, shade), r)
		draw_style_box(_box(fill, edge, thick, 7.0 * zoom), r.grow(-5.0 * zoom))
	else:
		draw_style_box(_box(fill, edge, thick, 7.0 * zoom, lift, shade), r)
	var inner := r.grow(-(7.0 if key else 4.0) * zoom)
	# (a building part is taller, for its second line; its picture is not)
	var side := minf(inner.size.y - 2.0 * zoom, NODE.y * zoom - 6.0 * zoom)
	var well := Rect2(Vector2(inner.position.x + 2.0 * zoom, inner.get_center().y - side * 0.5), Vector2.ONE * side)
	var slot := UiStyle.art("slot_normal")
	if slot != null:
		var sb := UiStyle.art_box("slot_normal")
		(sb as StyleBoxTexture).modulate_color = Color(1, 1, 1, alpha)
		draw_style_box(sb, well)
	else:
		draw_style_box(_box(Color(UiStyle.LEATHER_SOLID, alpha), UiStyle.LEATHER_EDGE, 1.0, 4.0 * zoom), well)
	var tex := BlockTextures.icon(str(n["icon"]))
	if tex != null:
		draw_texture_rect(tex, well.grow(-5.0 * zoom), false, Color(1, 1, 1, alpha))
	var font := UiStyle.font()
	var bold := UiStyle.font(true)
	var fs := maxi(7, roundi(TextSize.px(16 if _overview() else 14) * zoom))
	var fs_small := maxi(6, roundi(TextSize.px(12) * zoom))
	var ink := UiStyle.INK.darkened(0.2)
	ink.a = alpha
	var tx := well.end.x + 8.0 * zoom
	var tw := inner.end.x - tx - 3.0 * zoom
	var label := str(n["name"])
	var sub := ""
	var subcol := Color(UiStyle.INK_DIM, alpha)
	match s:
		TechGraph.SHORT:
			sub = "needs " + ", ".join(PackedStringArray(st.get("miss", [])))
			subcol = Color(COL_SHORT, alpha)
		TechGraph.READY:
			sub = str(n.get("ready", TechGraph.label("sub_ready")))
			subcol = Color(COL_READY.darkened(0.45), alpha)
		TechGraph.MADE:
			sub = TechGraph.label("state_made")
			subcol = Color(COL_MADE.darkened(0.2), alpha)
	if sub == "" and not (n["common"] as Array).is_empty():
		sub = "+ " + ", ".join(PackedStringArray(n["common"]))
	var mid := r.get_center().y
	if _takes.has(nid):
		var line := str(_takes[nid])
		var more := _lines(font, line, fs_small, tw, 3)
		var top := mid - (fs + more.size() * (fs_small + 3.0)) * 0.5 + fs * 0.82
		draw_string(bold, Vector2(tx, top), _fit_text(bold, label, fs, tw), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
		var col := Color(COL_SHORT, alpha) if s == TechGraph.SHORT else Color(UiStyle.INK.darkened(0.05), alpha * 0.85)
		for i in more.size():
			draw_string(font, Vector2(tx, top + (i + 1) * (fs_small + 3.0)), more[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs_small, col)
		_draw_tick(nid, r, s, dim)
		return
	var two := _two_lines(bold, label, fs, tw)
	if not two.is_empty():
		# a name too long for one line takes two and the small line goes
		draw_string(bold, Vector2(tx, mid - fs * 0.22), two[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
		draw_string(bold, Vector2(tx, mid + fs * 0.98), _fit_text(bold, two[1], fs, tw), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	elif sub == "":
		draw_string(bold, Vector2(tx, mid + fs * 0.36), _fit_text(bold, label, fs, tw), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	else:
		draw_string(bold, Vector2(tx, mid - fs * 0.22), _fit_text(bold, label, fs, tw), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
		draw_string(font, Vector2(tx, mid + fs * 0.98), _fit_text(font, sub, fs_small, tw), HORIZONTAL_ALIGNMENT_LEFT, -1, fs_small, subcol)
	_draw_tick(nid, r, s, dim)


## The tick on the corner of a box that was made.
func _draw_tick(nid: String, r: Rect2, s: String, dim: bool) -> void:
	if s == TechGraph.MADE and not dim and not unread.has(nid):
		# a tick on the corner: made
		var c2 := Vector2(r.end.x - 3.0 * zoom, r.position.y + 3.0 * zoom)
		var rr := 8.0 * zoom
		draw_circle(c2, rr, COL_MADE, true, -1.0, true)
		draw_polyline(PackedVector2Array([c2 + Vector2(-rr * 0.5, 0.0), c2 + Vector2(-rr * 0.12, rr * 0.38), c2 + Vector2(rr * 0.52, -rr * 0.34)]), Color(1, 0.97, 0.88), maxf(1.0, 2.0 * zoom), true)


func _draw_marks(nid: String, r: Rect2) -> void:
	if nid == pinned:
		# the player's own pin, standing in the top left corner
		var head := r.position + Vector2(3.0, -2.0) * zoom
		var pr := maxf(4.0, 7.0 * zoom)
		draw_line(head, head + Vector2(pr * 0.7, pr * 1.6), KEY_EDGE, maxf(1.0, 2.0 * zoom), true)
		draw_circle(head, pr, COL_PIN, true, -1.0, true)
		draw_circle(head - Vector2(pr, pr) * 0.3, pr * 0.3, Color(1, 0.9, 0.8), true, -1.0, true)
	if unread.has(nid):
		draw_circle(Vector2(r.end.x - 3.0 * zoom, r.position.y + 3.0 * zoom), maxf(4.0, 5.0 * zoom), COL_UNREAD, true, -1.0, true)


func _draw_pills() -> void:
	var bold := UiStyle.font(true)
	var fs := maxi(7, roundi(TextSize.px(12.5) * zoom))
	for nid: String in _pills:
		var r := _screen(_pills[nid])
		var done := _done(nid)
		var on: bool = nid == selected or (selected != "" and _way.has(nid))
		var fill: Color = FILL["made"] if done else FILL["have"]
		draw_style_box(_box(fill, EMBER if on else (COL_MADE if done else COL_HAVE), (2.5 if on else 1.2) * zoom, r.size.y * 0.5), r)
		var name_text := TechGraph.label("unknown") if _is_hidden(nid) else str(graph["nodes"][nid]["name"])
		var c := Vector2(r.position.x + 13.0 * zoom, r.get_center().y)
		var rr := 6.0 * zoom
		if done:
			draw_circle(c, rr, COL_MADE, true, -1.0, true)
			draw_polyline(PackedVector2Array([c + Vector2(-rr * 0.5, 0.0), c + Vector2(-rr * 0.12, rr * 0.4), c + Vector2(rr * 0.55, -rr * 0.36)]), Color(1, 0.97, 0.88), maxf(1.0, 1.6 * zoom), true)
		else:
			draw_arc(c, rr, 0.0, TAU, 20, COL_HAVE, maxf(1.0, 1.6 * zoom), true)
		draw_string(bold, Vector2(c.x + 12.0 * zoom, r.get_center().y + fs * 0.36), _fit_text(bold, name_text, fs, r.size.x - 32.0 * zoom), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiStyle.INK.darkened(0.2))


## The age names: over the overview's columns, and over each group of pills.
func _draw_heads() -> void:
	var heading := UiStyle.heading_font()
	for h: Array in _heads:
		var r := _screen(Rect2(h[1], Vector2(float(h[2]), HEAD_H - 8.0)))
		var fs := maxi(8, roundi(TextSize.px(16 if _overview() else 13) * zoom))
		var align := HORIZONTAL_ALIGNMENT_CENTER if _overview() else HORIZONTAL_ALIGNMENT_LEFT
		draw_string(heading, Vector2(r.position.x, r.position.y + fs), str(h[0]), align, r.size.x, fs, UiStyle.INK_HEAD)
		var under := r.position.y + fs + 5.0 * zoom
		if _overview():
			draw_line(Vector2(r.position.x + r.size.x * 0.25, under), Vector2(r.position.x + r.size.x * 0.75, under), Color(h[3], 0.9), 3.0 * zoom, true)


func _draw() -> void:
	# one sheet of parchment with a ruled border
	draw_style_box(UiStyle.page(), Rect2(Vector2.ZERO, size))
	draw_style_box(_box(Color(0, 0, 0, 0), Color(CANVAS_EDGE, 0.55), 1.0, 6.0), Rect2(Vector2.ZERO, size).grow(-7.0))
	if graph.is_empty():
		return
	if _rects.is_empty():
		draw_string(UiStyle.font(), Vector2(0.0, size.y * 0.45), TechGraph.label("page_empty"), HORIZONTAL_ALIGNMENT_CENTER, size.x, TextSize.px(16), UiStyle.INK_DIM)
		return
	var related := {}
	if selected != "":
		related = _way.duplicate()
		for o in graph["nodes"][selected]["outs"]:
			related[o] = true
	_draw_heads()
	_draw_part_heads()
	_draw_edges()
	_draw_pills()
	var view := Rect2(Vector2.ZERO, size).grow(40.0)
	for nid: String in _rects:
		var r := _screen(_rects[nid])
		if not view.intersects(r):
			continue
		if _is_hidden(nid):
			_draw_seal(r, 0.5 if selected != "" and not related.has(nid) else 1.0, nid == selected)
		else:
			_draw_card(nid, r, related.has(nid))
		_draw_marks(nid, r)
