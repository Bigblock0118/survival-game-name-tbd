class_name TechTreeView
extends Control
## The drawn tech tree (asked for by Block, 2026-12-26; the trunk tree, 2026-12-28):
## boxes joined by one line per real need, laid out left to right in one band
## per age, then by how many steps in (`TechGraph`); the turning points are
## larger with a double frame. Drag to pan, the wheel zooms, a click picks a box (its way back to what the
## player has lights up in orange and the rest dims). Draws only;
## `TechTreePanel` owns the choices and the card beside it.

signal picked(nid: String)

const NODE_W := 244.0
const NODE_H := 56.0
const GAP_X := 54.0     # between depths
const SUB_GAP := 18.0   # between the columns of one depth
const GAP_Y := 12.0
const HEAD_H := 6.0     # room over the first row, under the column names
const RADIUS := 7.0     # corners of boxes and line bends
const ZOOM_MIN := 0.12   # far enough out to see all the ages at once
const ZOOM_MAX := 2.0
const READABLE_ZOOM := 0.6   # a tree that fits at this zoom or more opens whole
const OPEN_ZOOM := 0.85      # otherwise it opens at this one, on the box to try next
const PLAIN_ZOOM := 0.45     # under this a box shows its picture only (the name on hover)
const OVERVIEW_ZOOM := 0.3   # under this the turning points are named at a readable size
const CLICK_SLOP := 5.0

const COL_MADE := Color(0.31, 0.49, 0.22)
const COL_HAVE := Color(0.52, 0.43, 0.27)
const COL_READY := Color(0.80, 0.57, 0.08)
const COL_SHORT := Color(0.66, 0.32, 0.18)
const COL_FAR := Color(0.62, 0.54, 0.40)
const FILL := {
	"made": Color(0.862, 0.858, 0.640),
	"have": Color(0.950, 0.902, 0.766),
	"ready": Color(1.000, 0.894, 0.540),
	"short": Color(0.950, 0.894, 0.756),
	"far": Color(0.866, 0.800, 0.648),
}
const PAGE := Color(0.894, 0.827, 0.671)   # the guide's page, dimmed boxes fade into it so no line shows through
const CANVAS := Color(0.845, 0.773, 0.610)   # the sheet the tree lies on, a shade under the page
const BAND_TINT := 0.075   # how much of its age's colour washes a band
const BAND_TINT_ODD := 0.14   # every other one a shade stronger, so the edge shows
const KEY_GROW := 5.0   # how far a turning point's outer frame stands out
const KEY_EDGE := Color(0.34, 0.22, 0.08)
const COL_UNREAD := Color(0.93, 0.66, 0.10)
const COL_PIN := Color(0.70, 0.16, 0.10)
const CANVAS_EDGE := Color(0.50, 0.40, 0.26)
const COL_WAY := Color(0.86, 0.38, 0.06)   # the way to the picked box

var graph: Dictionary = {}
var states: Dictionary = {}
var vis: Dictionary = {}
var lay: Dictionary = {}
var mask_far := true   # far boxes show "???" (not in the whole-tree view)
var selected := ""
var pinned := ""   # the player's pinned project (`TechPin`), marked with a pin
var unread: Dictionary = {}   # box id -> true: newly unlocked, drawn with a dot
var zoom := 1.0
var pan := Vector2.ZERO
var _chips := {}   # turning point -> its name tag's rect, far out
var _xs := {}   # grid column -> pixels
var _pos := {}  # nid -> top-left in tree pixels
var _way := {}   # the picked box and everything it is drawn joined to: {nid: true}
var _foot := 30.0   # the legend's height at the foot of the sheet
var _drag := false
var _moved := 0.0


func _init() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_DRAG


## Show a graph: its states, the boxes to draw and their layout.
func set_data(g: Dictionary, st: Dictionary, shown: Dictionary, layout: Dictionary, mask := true) -> void:
	graph = g
	states = st
	vis = shown
	lay = layout
	mask_far = mask
	if selected != "" and not vis.has(selected):
		selected = ""
	_place()
	_set_way()
	queue_redraw()


func _set_way() -> void:
	_way.clear()
	if selected != "" and (graph.get("nodes", {}) as Dictionary).has(selected):
		for nid in TechGraph.way_to(graph, selected):
			_way[nid] = true


func _place() -> void:
	_xs.clear()
	_pos.clear()
	var x := 0.0
	for c in lay.get("cols", []):
		for i in int(c["n"]):
			_xs[int(c["x0"]) + i] = x
			x += NODE_W + SUB_GAP
		x += GAP_X - SUB_GAP
	var pos: Dictionary = lay.get("pos", {})
	for nid in pos:
		var p: Vector2i = pos[nid]
		_pos[nid] = Vector2(float(_xs.get(p.x, 0.0)), HEAD_H + p.y * (NODE_H + GAP_Y))


## The height of the strip of age names across the top of the sheet.
func _top() -> float:
	return TextSize.px(16) + 16.0


## The bands: one per run of columns of the same age, {"era", "x0", "x1"} in
## tree pixels, the edges half way across the gap between two ages.
func _bands() -> Array:
	var out: Array = []
	for c in lay.get("cols", []):
		var x0 := float(_xs.get(int(c["x0"]), 0.0)) - GAP_X * 0.5
		var x1 := x0 + int(c["n"]) * (NODE_W + SUB_GAP) - SUB_GAP + GAP_X
		if not out.is_empty() and str(out[-1]["era"]) == str(c["era"]):
			out[-1]["x1"] = x1
		else:
			out.append({"era": str(c["era"]), "x0": x0, "x1": x1})
	return out


## Size of the drawn tree in tree pixels.
func tree_size() -> Vector2:
	var w := 0.0
	var h := 0.0
	for nid in _pos:
		var p: Vector2 = _pos[nid]
		w = maxf(w, p.x + NODE_W)
		h = maxf(h, p.y + NODE_H)
	return Vector2(w, h)


## Zoom and move to show the whole tree (or as much as the minimum zoom allows).
func fit() -> void:
	var ts := tree_size()
	if ts.x <= 0.0 or size.x <= 0.0:
		zoom = 1.0
		pan = Vector2(12.0, _top() + 4.0)
		queue_redraw()
		return
	var room := size.y - _foot - _top() - 12.0
	zoom = clampf(minf((size.x - 24.0) / ts.x, room / ts.y), ZOOM_MIN, 1.0)
	pan = Vector2(12.0, _top() + 4.0)
	if zoom < OVERVIEW_ZOOM:   # a thin strip far out: nearer the middle, with room for the names under it
		pan.y += maxf(0.0, room - ts.y * zoom) * 0.3
	queue_redraw()


## Open at a readable size on one box (the whole tree, when it fits that way).
func frame(nid: String) -> void:
	var ts := tree_size()
	if ts.x <= 0.0 or size.x <= 0.0:
		fit()
		return
	var fz := minf((size.x - 24.0) / ts.x, (size.y - _foot - _top() - 12.0) / ts.y)
	if fz >= READABLE_ZOOM or not _pos.has(nid):
		if fz >= READABLE_ZOOM:
			fit()
			return
		zoom = OPEN_ZOOM
		pan = Vector2(12.0, _top() + 4.0)
		queue_redraw()
		return
	zoom = OPEN_ZOOM
	focus_on(nid)


func zoom_by(f: float, at := Vector2(-1, -1)) -> void:
	if at.x < 0.0:
		at = size * 0.5
	var before := (at - pan) / zoom
	zoom = clampf(zoom * f, ZOOM_MIN, ZOOM_MAX)
	pan = at - before * zoom
	queue_redraw()


## Centre a box in view.
func focus_on(nid: String) -> void:
	if not _pos.has(nid):
		return
	var p: Vector2 = _pos[nid]
	pan = size * 0.5 - (p + Vector2(NODE_W, NODE_H) * 0.5) * zoom
	queue_redraw()


## Move only as far as needed to have a box wholly on the sheet.
func keep_in_view(nid: String) -> void:
	if not _pos.has(nid):
		return
	var r := Rect2(_to_screen(_pos[nid]), Vector2(NODE_W, NODE_H) * zoom)
	if not Rect2(Vector2(0.0, _top()), size - Vector2(0.0, _top() + _foot)).encloses(r):
		focus_on(nid)


func select(nid: String) -> void:
	selected = nid
	_set_way()
	queue_redraw()
	picked.emit(nid)


func _to_screen(p: Vector2) -> Vector2:
	return pan + p * zoom


func _node_at(screen: Vector2) -> String:
	var t := (screen - pan) / zoom
	for nid in _pos:
		var p: Vector2 = _pos[nid]
		if t.x >= p.x and t.x <= p.x + NODE_W and t.y >= p.y and t.y <= p.y + NODE_H:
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
			else:
				if _drag and mb.button_index == MOUSE_BUTTON_LEFT and _moved < CLICK_SLOP:
					var tag := landmark_at(mb.position)
					if tag != "":   # a name tag: go to that turning point
						zoom = OPEN_ZOOM
						select(tag)
						focus_on(tag)
					else:
						select(_node_at(mb.position))
				_drag = false
			accept_event()
	elif event is InputEventMouseMotion and _drag:
		var mm := event as InputEventMouseMotion
		_moved += mm.relative.length()
		pan += mm.relative
		queue_redraw()
		accept_event()


func _resized_fit() -> void:
	fit()


## The box under the mouse: its name when the boxes are too small to read, and
## where to look for what it (or what it misses) is, when that is written.
func _get_tooltip(at_position: Vector2) -> String:
	var nid := _node_at(at_position)
	if nid == "":
		return ""
	var lines := PackedStringArray()
	var st: Dictionary = states.get(nid, {})
	var state := str(st.get("s", TechGraph.FAR))
	if not _is_hidden(nid):
		if state == TechGraph.SHORT:
			for pair in TechGraph.missing_clues(graph, st.get("miss", [])):
				lines.append("%s: %s" % [pair[0], pair[1]])
		if state != TechGraph.MADE and state != TechGraph.HAVE and TechGraph.clue(nid) != "":
			lines.append(TechGraph.clue(nid))
	if lines.is_empty() and zoom >= 0.7:
		return ""
	var head := TechGraph.label("unknown") if _is_hidden(nid) else str(graph["nodes"][nid]["name"])
	return head if lines.is_empty() else head + "\n" + "\n".join(lines)


func _is_hidden(nid: String) -> bool:
	var s := str((states.get(nid, {}) as Dictionary).get("s", TechGraph.FAR))
	return s == TechGraph.FAR and mask_far and not bool(graph["nodes"][nid]["leaf"])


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
		sb.shadow_offset = Vector2(0, shadow * 0.5)
	return sb


## A line's corners rounded off (quarter curves of `r` pixels).
func _rounded(pts: PackedVector2Array, r: float) -> PackedVector2Array:
	if pts.size() < 3:
		return pts
	var out := PackedVector2Array([pts[0]])
	for i in range(1, pts.size() - 1):
		var p := pts[i]
		var into := pts[i - 1] - p
		var on := pts[i + 1] - p
		var k := minf(r, minf(into.length() * 0.5, on.length() * 0.5))
		if k < 0.5:
			out.append(p)
			continue
		var a := p + into.normalized() * k
		var b := p + on.normalized() * k
		for step in 6:
			var t := step / 5.0
			out.append(a.lerp(p, t).lerp(p.lerp(b, t), t))
	out.append(pts[pts.size() - 1])
	return out


## The points of the line from one box to the box that needs it, on screen.
func _route(pa: Vector2, pb: Vector2) -> PackedVector2Array:
	var a := _to_screen(Vector2(pa.x + NODE_W, pa.y + NODE_H * 0.5))
	var d := _to_screen(Vector2(pb.x, pb.y + NODE_H * 0.5))
	if pb.x - (pa.x + NODE_W) > GAP_X + 1.0:
		# a line that skips columns leaves by the gap right of its box and
		# runs along the gap between two rows, where no box is, before it
		# comes in at the left of its box
		var lane_y := pb.y - GAP_Y * 0.5 if pa.y < pb.y else pb.y + NODE_H + GAP_Y * 0.5
		var gx := _to_screen(Vector2(pa.x + NODE_W + 9.0, 0.0)).x
		var mx2 := d.x - 18.0 * zoom
		var ly := _to_screen(Vector2(0.0, lane_y)).y
		return PackedVector2Array([a, Vector2(gx, a.y), Vector2(gx, ly), Vector2(mx2, ly), Vector2(mx2, d.y), d])
	if d.x > a.x + 6.0:
		var mx := d.x - 18.0 * zoom
		return PackedVector2Array([a, Vector2(mx, a.y), Vector2(mx, d.y), d])
	return PackedVector2Array([a, d])


## One line for each real need: solid for a thing the box is made from, dashed
## for the tool it is made with. The way back is drawn last, over the others.
func _draw_lines(nodes: Dictionary, related: Dictionary) -> void:
	var view := Rect2(Vector2.ZERO, size).grow(60.0)
	var dim_others := selected != ""
	for pass_hot in [false, true]:
		for nid in vis:
			if not _pos.has(nid):
				continue
			var n: Dictionary = nodes[nid]
			var s := str((states.get(nid, {}) as Dictionary).get("s", TechGraph.FAR))
			for src in n["main"]:
				if not vis.has(src) or not _pos.has(src):
					continue
				var hot: bool = _way.has(nid) and _way.has(src)
				if hot != pass_hot:
					continue
				var fresh: bool = dim_others and src == selected
				var col := Color(0.47, 0.38, 0.24, 0.75)
				if s == TechGraph.MADE or s == TechGraph.HAVE:
					col = Color(COL_MADE, 0.85)
				elif s == TechGraph.READY:
					col = Color(COL_READY.darkened(0.1), 0.95)
				elif s == TechGraph.FAR:
					col.a = 0.4
				if hot:
					col = COL_WAY
				elif fresh:
					col = Color(0.36, 0.26, 0.14, 0.95)
				elif dim_others:
					col.a = 0.13
				var pts := _route(_pos[src], _pos[nid])
				if TechGraph.is_keystone(str(nid)):
					pts[pts.size() - 1].x -= KEY_GROW * zoom
				if pts.size() > 4 and not hot and not fresh:
					col.a *= 0.4   # a line that crosses columns stays in the background
				var bounds := Rect2(pts[0], Vector2.ZERO)
				for p in pts:
					bounds = bounds.expand(p)
				if not view.intersects(bounds.grow(2.0)):
					continue
				var w := (3.5 if hot else 1.8) * clampf(zoom, 0.55, 1.4)
				var line := _rounded(pts, RADIUS * zoom)
				var kind := str(n["ins"].get(src, "input"))
				if kind == "tool" or kind == "process":
					var dashes := PackedVector2Array()
					var dash := maxf(4.0, 7.0 * zoom) if kind == "tool" else maxf(1.5, 2.5 * zoom)
					var left := dash
					var draw_on := true
					for i in line.size() - 1:
						var from := line[i]
						var span := line[i + 1] - from
						var length := span.length()
						var at := 0.0
						while at < length - 0.01:
							var take := minf(left, length - at)
							if draw_on:
								dashes.append(from + span * (at / length))
								dashes.append(from + span * ((at + take) / length))
							at += take
							left -= take
							if left <= 0.01:
								draw_on = not draw_on
								left = dash if draw_on else dash * 0.7
					if dashes.size() >= 2:
						draw_multiline(dashes, col, w)
				else:
					draw_polyline(line, col, w, true)
				# an arrow into the box that needs it
				var tip := pts[pts.size() - 1]
				var head := 7.0 * clampf(zoom, 0.55, 1.4) * (1.25 if hot else 1.0)
				draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-head, -head * 0.6), tip + Vector2(-head, head * 0.6)]), col)


func _draw() -> void:
	var canvas := _box(CANVAS, CANVAS_EDGE, 1.0, 8.0)
	draw_style_box(canvas, Rect2(Vector2.ZERO, size))
	if vis.is_empty():
		return
	var font := UiStyle.font()
	var bold := UiStyle.font(true)
	var nodes: Dictionary = graph["nodes"]
	var view := Rect2(Vector2.ZERO, size).grow(60.0)
	var dim_others := selected != ""
	var related := {}
	if dim_others:
		related = _way.duplicate()
		for o in nodes[selected]["outs"]:
			related[o] = true
	# a soft band for each age, washed with its colour
	var bands := _bands()
	for i in bands.size():
		var x0 := _to_screen(Vector2(float(bands[i]["x0"]), 0.0)).x
		var x1 := _to_screen(Vector2(float(bands[i]["x1"]), 0.0)).x
		var r := Rect2(x0, 1.0, x1 - x0, size.y - 2.0).intersection(Rect2(Vector2(1.0, 0.0), size - Vector2(2.0, 0.0)))
		if r.size.x <= 0.0:
			continue
		draw_rect(r, CANVAS.lerp(TechGraph.era_color(str(bands[i]["era"])), BAND_TINT_ODD if i % 2 == 1 else BAND_TINT))
		draw_line(Vector2(r.position.x, 1.0), Vector2(r.position.x, size.y - 1.0), Color(CANVAS_EDGE, 0.35), 1.0)
	_draw_lines(nodes, related)
	var fs := maxi(7, roundi(TextSize.px(14) * zoom))
	var fs_small := maxi(6, roundi(TextSize.px(12) * zoom))
	for nid in vis:
		if not _pos.has(nid):
			continue
		var p: Vector2 = _pos[nid]
		var tl := _to_screen(p)
		var sz := Vector2(NODE_W, NODE_H) * zoom
		if not view.intersects(Rect2(tl, sz)):
			continue
		var n2: Dictionary = nodes[nid]
		var st: Dictionary = states.get(nid, {})
		var s := str(st.get("s", TechGraph.FAR))
		var hidden := _is_hidden(str(nid))
		var ring: Color = COL_FAR
		match s:
			TechGraph.MADE:
				ring = COL_MADE
			TechGraph.HAVE:
				ring = COL_HAVE
			TechGraph.READY:
				ring = COL_READY
			TechGraph.SHORT:
				ring = COL_SHORT
		var dim := dim_others and not related.has(nid)
		var fill: Color = FILL.get(s, FILL["far"])
		var alpha := 0.55 if dim else 1.0
		if dim:
			fill = fill.lerp(PAGE, 0.55)
			ring = ring.lerp(PAGE, 0.55)
		var thick := (3.0 if nid == selected or s == TechGraph.READY else (2.0 if s == TechGraph.MADE else 1.2)) * clampf(zoom, 0.6, 1.4)
		var lift := 0.0 if dim or s == TechGraph.FAR else 3.0 * zoom
		var shade := Color(0.25, 0.16, 0.05, 0.22)
		if not dim and (nid == selected or s == TechGraph.READY):
			# what can be made now, and the picked box, glow
			lift = 6.0 * zoom
			shade = Color(COL_WAY if nid == selected else COL_READY, 0.55)
		var edge: Color = COL_WAY if nid == selected else (COL_WAY if dim_others and _way.has(nid) else ring)
		if TechGraph.is_keystone(str(nid)):
			# a turning point: an outer frame round the box
			var frame_col := KEY_EDGE.lerp(PAGE, 0.55) if dim else KEY_EDGE
			var grow := KEY_GROW * zoom
			draw_style_box(_box(fill.lightened(0.1), frame_col, maxf(1.5, 3.0 * zoom), (RADIUS + KEY_GROW) * zoom, lift, shade), Rect2(tl, sz).grow(grow))
			lift = 0.0
		draw_style_box(_box(fill, edge, thick, RADIUS * zoom, lift, shade), Rect2(tl, sz))
		var pad := 7.0 * zoom
		var well_px := (NODE_H - 14.0) * zoom
		var plain := zoom < PLAIN_ZOOM
		var wx := tl.x + thick + pad
		if plain:
			well_px = sz.y - thick * 2.0
			wx = tl.x + (sz.x - well_px) * 0.5
		var well := Rect2(Vector2(wx, tl.y + (sz.y - well_px) * 0.5), Vector2(well_px, well_px))
		if not plain:
			draw_style_box(_box(Color(0.32, 0.22, 0.08, 0.05 if dim else 0.10), Color(0.32, 0.22, 0.08, 0.0), 0.0, 5.0 * zoom), well)
		var tex: Texture2D = null
		if not hidden:
			tex = BlockTextures.icon(str(n2["icon"]))
		var ir := well.grow(-3.0 * zoom)
		if tex != null:
			draw_texture_rect(tex, ir, false, Color(1, 1, 1, alpha * (0.55 if s == TechGraph.FAR else 1.0)))
		else:
			var q := maxi(8, roundi(TextSize.px(20) * zoom))
			draw_string(bold, Vector2(ir.position.x, ir.get_center().y + q * 0.36), "?", HORIZONTAL_ALIGNMENT_CENTER, ir.size.x, q, Color(COL_FAR.darkened(0.25), alpha))
		if nid == pinned:
			# the player's own pin, standing in the top left corner
			var head := tl + Vector2(5.0 * zoom, -2.0 * zoom)
			var pr := maxf(4.0, 7.0 * zoom)
			draw_line(head, head + Vector2(pr * 0.7, pr * 1.6), KEY_EDGE, maxf(1.0, 2.0 * zoom), true)
			draw_circle(head, pr, COL_PIN, true, -1.0, true)
			draw_circle(head - Vector2(pr, pr) * 0.3, pr * 0.3, Color(1, 0.9, 0.8), true, -1.0, true)
		if unread.has(nid):
			var dot := tl + Vector2(sz.x - 5.0 * zoom, 5.0 * zoom)
			draw_circle(dot, maxf(4.0, 5.0 * zoom), COL_UNREAD, true, -1.0, true)
		if s == TechGraph.MADE and not dim and not unread.has(nid):
			# a tick in the box's corner: made
			var c2 := tl + Vector2(sz.x - 4.0 * zoom, 4.0 * zoom)
			var r := 8.5 * zoom
			draw_circle(c2, r, COL_MADE, true, -1.0, true)
			draw_polyline(PackedVector2Array([c2 + Vector2(-r * 0.5, 0.0), c2 + Vector2(-r * 0.12, r * 0.38), c2 + Vector2(r * 0.52, -r * 0.34)]), Color(1, 0.97, 0.88), maxf(1.0, 2.0 * zoom), true)
		if plain:
			continue
		var ink := UiStyle.INK.darkened(0.15)
		ink.a = alpha * (0.6 if s == TechGraph.FAR else 1.0)
		var tx := well.end.x + pad + 2.0 * zoom
		var tw := tl.x + sz.x - tx - pad
		var label := TechGraph.label("unknown") if hidden else str(n2["name"])
		var sub := ""
		var subcol := Color(UiStyle.INK_DIM, alpha)
		match s:
			TechGraph.SHORT:
				sub = "needs " + ", ".join(PackedStringArray(st.get("miss", [])))
				subcol = Color(COL_SHORT, alpha)
			TechGraph.READY:
				sub = str(n2.get("ready", TechGraph.label("sub_ready")))
				subcol = Color(COL_READY.darkened(0.45), alpha)
		if hidden:
			sub = TechGraph.label("state_far")
		elif sub == "" and not (n2["common"] as Array).is_empty():
			sub = "+ " + ", ".join(PackedStringArray(n2["common"]))
		if sub == "" and s == TechGraph.MADE:
			sub = TechGraph.label("state_made")
			subcol = Color(COL_MADE.darkened(0.2), alpha)
		var two := _two_lines(bold, label, fs, tw)
		if not two.is_empty():
			# a name too long for one line takes two and the small line goes
			draw_string(bold, Vector2(tx, tl.y + sz.y * 0.42), two[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
			draw_string(bold, Vector2(tx, tl.y + sz.y * 0.76), _fit_text(bold, two[1], fs, tw), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
			continue
		if sub == "" or zoom < 0.55:
			draw_string(bold, Vector2(tx, tl.y + sz.y * 0.5 + fs * 0.36), _fit_text(bold, label, fs, tw), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
			continue
		draw_string(bold, Vector2(tx, tl.y + sz.y * 0.43), _fit_text(bold, label, fs, tw), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
		draw_string(font, Vector2(tx, tl.y + sz.y * 0.77), _fit_text(font, sub, fs_small, tw), HORIZONTAL_ALIGNMENT_LEFT, -1, fs_small, subcol)
	_draw_landmarks()
	_draw_age_names(bands)
	_draw_legend(font)


## The turning point whose name tag is at `at`, "" if none.
func landmark_at(at: Vector2) -> String:
	for nid in _chips:
		if (_chips[nid] as Rect2).has_point(at):
			return str(nid)
	return ""


## Far out the boxes are too small to read, so the turning points in view get
## their names under the tree, each on a lead from its box: the backbone of
## the whole climb at a glance.
func _draw_landmarks() -> void:
	_chips.clear()
	if zoom >= OVERVIEW_ZOOM:
		return
	var font := UiStyle.heading_font()
	var fs := TextSize.px(13)
	var h := float(fs) + 12.0
	var under := _to_screen(Vector2(0.0, tree_size().y)).y + 22.0
	var marks: Array = []
	for nid in TechGraph.cfg().get("keystones", []):
		if _pos.has(nid):
			marks.append(str(nid))
	marks.sort_custom(func(a: String, b: String) -> bool: return _pos[a].x < _pos[b].x)
	for nid in marks:
		var name_text: String = "???" if _is_hidden(nid) else str(graph["nodes"][nid]["name"])
		var w := font.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 20.0
		var mid := _to_screen(_pos[nid] + Vector2(NODE_W, NODE_H) * 0.5)
		if mid.x < 0.0 or mid.x > size.x:
			continue
		var tag := Rect2(clampf(mid.x - w * 0.5, 4.0, maxf(4.0, size.x - w - 4.0)), under, w, h)
		var clear := false
		while not clear:
			clear = true
			for other in _chips.values():
				if (other as Rect2).grow(4.0).intersects(tag):
					tag.position.y = (other as Rect2).end.y + 7.0
					clear = false
		_chips[nid] = tag
		draw_line(mid, Vector2(clampf(mid.x, tag.position.x + 4.0, tag.end.x - 4.0), tag.position.y), Color(KEY_EDGE, 0.55), 1.5, true)
		draw_circle(mid, 4.0, KEY_EDGE)
	for nid in _chips:
		var tag: Rect2 = _chips[nid]
		var state := str((states.get(nid, {}) as Dictionary).get("s", TechGraph.FAR))
		draw_style_box(_box(FILL.get(state, FILL["far"]), KEY_EDGE, 2.5, 6.0), tag)
		var name_text: String = "???" if _is_hidden(str(nid)) else str(graph["nodes"][nid]["name"])
		draw_string(font, tag.position + Vector2(10.0, (h + fs) * 0.5 - 2.0), name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiStyle.INK_HEAD)


## Each band's age, pinned to the top of the sheet: in the middle of the part
## of the band in view.
func _draw_age_names(bands: Array) -> void:
	var heading := UiStyle.heading_font()
	var fs := TextSize.px(16)
	var bar := Rect2(1.0, 1.0, size.x - 2.0, _top())
	draw_rect(bar, Color(CANVAS, 1.0))
	draw_line(Vector2(1.0, bar.end.y), Vector2(size.x - 1.0, bar.end.y), Color(CANVAS_EDGE, 0.55), 1.0)
	for b in bands:
		var x0 := maxf(1.0, _to_screen(Vector2(float(b["x0"]), 0.0)).x)
		var x1 := minf(size.x - 1.0, _to_screen(Vector2(float(b["x1"]), 0.0)).x)
		if x1 - x0 < 6.0:
			continue
		var col := TechGraph.era_color(str(b["era"]))
		draw_rect(Rect2(x0 + 2.0, bar.end.y - 5.0, x1 - x0 - 4.0, 4.0), col)
		var text := TechGraph.era_name(str(b["era"]))
		var tw := heading.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var use := fs
		if tw > x1 - x0 - 8.0:
			use = maxi(8, floori(fs * (x1 - x0 - 8.0) / tw))
			if use < TextSize.px(11):
				continue
			tw = heading.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, use).x
		draw_string(heading, Vector2((x0 + x1 - tw) * 0.5, bar.position.y + fs + 3.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, use, UiStyle.INK_HEAD)


## What the colours and lines mean, along the foot of the sheet (two rows on a
## narrow one).
func _draw_legend(font: Font) -> void:
	var fs := TextSize.px(12)
	var entries: Array = []
	for k in ["made", "ready", "short", "far"]:
		entries.append({"kind": "box", "fill": FILL[k], "edge": {"made": COL_MADE, "ready": COL_READY, "short": COL_SHORT, "far": COL_FAR}[k], "text": TechGraph.label("key_" + k)})
	entries.append({"kind": "keystone", "text": TechGraph.label("keystone")})
	for k in ["input", "tool", "process"]:
		entries.append({"kind": "line", "dash": {"input": 0.0, "tool": 4.0, "process": 1.5}[k], "text": TechGraph.label({"input": "line_made_from", "tool": "line_tool", "process": "line_process"}[k])})
	var rows: Array = [[]]
	var used := 14.0
	for e in entries:
		e["w"] = 22.0 + font.get_string_size(str(e["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 18.0
		if used + float(e["w"]) > size.x - 14.0 and not (rows[-1] as Array).is_empty():
			rows.append([])
			used = 14.0
		(rows[-1] as Array).append(e)
		used += float(e["w"])
	var line_h := fs + 8.0
	_foot = rows.size() * line_h + 8.0
	var band := Rect2(1.0, size.y - _foot - 1.0, size.x - 2.0, _foot)
	draw_rect(band, Color(CANVAS, 0.97))
	draw_line(band.position, Vector2(band.end.x, band.position.y), Color(CANVAS_EDGE, 0.55), 1.0)
	for i in rows.size():
		var x := 14.0
		var mid := band.position.y + 4.0 + line_h * (i + 0.5)
		for e in rows[i]:
			match str(e["kind"]):
				"box":
					draw_style_box(_box(e["fill"], e["edge"], 2.0, 3.0), Rect2(x, mid - 6.0, 16.0, 12.0))
				"keystone":
					draw_style_box(_box(FILL["have"], KEY_EDGE, 2.0, 4.0), Rect2(x - 1.0, mid - 8.0, 18.0, 16.0))
					draw_style_box(_box(FILL["have"], COL_HAVE, 1.0, 2.0), Rect2(x + 3.0, mid - 4.0, 10.0, 8.0))
				"line":
					var dash := float(e["dash"])
					if dash > 0.0:
						var at := 0.0
						while at < 16.0:
							draw_line(Vector2(x + at, mid), Vector2(x + minf(at + dash, 16.0), mid), UiStyle.INK, 2.0)
							at += dash * 1.7
					else:
						draw_line(Vector2(x, mid), Vector2(x + 16.0, mid), UiStyle.INK, 2.0)
			draw_string(font, Vector2(x + 22.0, mid + fs * 0.36), str(e["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiStyle.INK)
			x += float(e["w"])
