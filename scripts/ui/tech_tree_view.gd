class_name TechTreeView
extends Control
## The drawn tech tree (asked for by Block, 2026-12-26; the trunk tree, 2026-12-28):
## boxes joined by one line per real need, laid out left to right by how many
## steps each is from the start (`TechGraph`), with a stripe for its age. Drag
## to pan, the wheel zooms, a click picks a box (its way back to what the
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
const ZOOM_MIN := 0.25
const ZOOM_MAX := 2.0
const READABLE_ZOOM := 0.6   # a tree that fits at this zoom or more opens whole
const OPEN_ZOOM := 0.85      # otherwise it opens at this one, on the box to try next
const PLAIN_ZOOM := 0.45     # under this a box shows its picture only (the name on hover)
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
const CANVAS_BAND := Color(0.30, 0.22, 0.10, 0.045)   # every other depth
const CANVAS_EDGE := Color(0.50, 0.40, 0.26)
const COL_WAY := Color(0.86, 0.38, 0.06)   # the way to the picked box
const STRIPE_W := 6.0

var graph: Dictionary = {}
var states: Dictionary = {}
var vis: Dictionary = {}
var lay: Dictionary = {}
var mask_far := true   # far boxes show "???" (not in the whole-tree view)
var selected := ""
var zoom := 1.0
var pan := Vector2.ZERO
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


## The height of the strip of column names across the top of the sheet.
func _top() -> float:
	return TextSize.px(12) + 12.0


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
	zoom = clampf(minf((size.x - 24.0) / ts.x, (size.y - _foot - _top() - 12.0) / ts.y), ZOOM_MIN, 1.0)
	pan = Vector2(12.0, _top() + 4.0)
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


## The box under the mouse, named when the boxes are too small to read.
func _get_tooltip(at_position: Vector2) -> String:
	if zoom >= 0.7:
		return ""
	var nid := _node_at(at_position)
	if nid == "":
		return ""
	return TechGraph.label("unknown") if _is_hidden(nid) else str(graph["nodes"][nid]["name"])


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
				if pts.size() > 4 and not hot and not fresh:
					col.a *= 0.4   # a line that crosses columns stays in the background
				var bounds := Rect2(pts[0], Vector2.ZERO)
				for p in pts:
					bounds = bounds.expand(p)
				if not view.intersects(bounds.grow(2.0)):
					continue
				var w := (3.5 if hot else 1.8) * clampf(zoom, 0.55, 1.4)
				var line := _rounded(pts, RADIUS * zoom)
				if str(n["ins"].get(src, "input")) == "tool":
					var dashes := PackedVector2Array()
					var dash := maxf(4.0, 7.0 * zoom)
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
	# every other depth a shade darker, so the eye can count the steps
	var cols: Array = lay.get("cols", [])
	for i in cols.size():
		var c: Dictionary = cols[i]
		if i % 2 == 1:
			var x0 := _to_screen(Vector2(float(_xs.get(int(c["x0"]), 0.0)) - GAP_X * 0.5, 0.0)).x
			var wide := (int(c["n"]) * (NODE_W + SUB_GAP) - SUB_GAP + GAP_X) * zoom
			draw_rect(Rect2(x0, 1.0, wide, size.y - 2.0).intersection(Rect2(Vector2.ZERO, size)), CANVAS_BAND)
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
		draw_style_box(_box(fill, edge, thick, RADIUS * zoom, lift, shade), Rect2(tl, sz))
		var stripe := TechGraph.era_color(str(n2["era"]))
		if dim:
			stripe = stripe.lerp(PAGE, 0.55)
		var band := _box(stripe, stripe, 0.0, 0.0)
		band.corner_radius_top_left = roundi(RADIUS * zoom) - 1
		band.corner_radius_bottom_left = roundi(RADIUS * zoom) - 1
		draw_style_box(band, Rect2(tl + Vector2(thick, thick), Vector2(STRIPE_W * zoom, sz.y - thick * 2.0)))
		var pad := 7.0 * zoom
		var well_px := (NODE_H - 14.0) * zoom
		var plain := zoom < PLAIN_ZOOM
		var wx := tl.x + thick + STRIPE_W * zoom + pad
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
		if s == TechGraph.MADE and not dim:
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
	_draw_column_names(bold, cols)
	_draw_legend(font)


## How far along each column is, pinned to the top of the sheet.
func _draw_column_names(bold: Font, cols: Array) -> void:
	var fs := TextSize.px(12)
	var bar := Rect2(1.0, 1.0, size.x - 2.0, _top())
	draw_rect(bar, Color(CANVAS, 0.96))
	draw_line(Vector2(1.0, bar.end.y), Vector2(size.x - 1.0, bar.end.y), Color(CANVAS_EDGE, 0.55), 1.0)
	var last_right := -INF
	for c in cols:
		var step := int(c["step"])
		var text := TechGraph.label("step_start") if step == 0 else TechGraph.label("step_n") % step
		var x0 := _to_screen(Vector2(float(_xs.get(int(c["x0"]), 0.0)), 0.0)).x
		var wide := (int(c["n"]) * (NODE_W + SUB_GAP) - SUB_GAP) * zoom
		var tw := bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var x := x0 + (wide - tw) * 0.5
		if x < last_right + 8.0 or x + tw > size.x - 4.0 or x < 4.0:
			continue
		last_right = x + tw
		draw_string(bold, Vector2(x, bar.position.y + fs + 4.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiStyle.INK_HEAD)


## What the colours and lines mean, along the foot of the sheet (two rows on a
## narrow one).
func _draw_legend(font: Font) -> void:
	var fs := TextSize.px(12)
	var entries: Array = []
	for s in ["made", "ready", "short", "far"]:
		entries.append({"kind": "box", "fill": FILL[s], "edge": {"made": COL_MADE, "ready": COL_READY, "short": COL_SHORT, "far": COL_FAR}[s], "text": TechGraph.label("state_" + s)})
	var eras: Array = TechGraph.cfg().get("eras", []).duplicate()
	eras.reverse()
	for rule in eras:
		entries.append({"kind": "stripe", "fill": Color.html(str(rule["color"])), "text": str(rule["name"])})
	entries.append({"kind": "line", "dash": false, "text": TechGraph.label("line_made_from")})
	entries.append({"kind": "line", "dash": true, "text": TechGraph.label("line_tool")})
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
				"stripe":
					draw_rect(Rect2(x + 5.0, mid - 7.0, 6.0, 14.0), e["fill"])
				"line":
					if bool(e["dash"]):
						for k in 3:
							draw_line(Vector2(x + k * 6.0, mid), Vector2(x + k * 6.0 + 4.0, mid), UiStyle.INK, 2.0)
					else:
						draw_line(Vector2(x, mid), Vector2(x + 16.0, mid), UiStyle.INK, 2.0)
			draw_string(font, Vector2(x + 22.0, mid + fs * 0.36), str(e["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiStyle.INK)
			x += float(e["w"])
