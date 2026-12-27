class_name TechTreeView
extends Control
## The drawn tech tree (asked for by Block, 2026-12-26): boxes joined by lines,
## laid out left to right by making step (`TechGraph`). Drag to pan, the wheel
## zooms, a click picks a box (the lines of what it needs and opens stand out
## and the rest dims). Draws only; `TechTreePanel` owns the choices and the
## text under it.

signal picked(nid: String)

const NODE_W := 204.0
const NODE_H := 46.0
const GAP_X := 46.0     # between making steps
const SUB_GAP := 14.0   # between the columns of one step
const GAP_Y := 10.0
const HEAD_H := 34.0    # the stage headings over the columns
const ZOOM_MIN := 0.25
const ZOOM_MAX := 2.0
const READABLE_ZOOM := 0.6   # a tree that fits at this zoom or more opens whole
const OPEN_ZOOM := 0.85      # otherwise it opens at this one, on the box to try next
const CLICK_SLOP := 5.0

const COL_MADE := Color(0.33, 0.50, 0.24)
const COL_HAVE := Color(0.50, 0.42, 0.26)
const COL_READY := Color(0.77, 0.58, 0.14)
const COL_SHORT := Color(0.67, 0.33, 0.19)
const COL_FAR := Color(0.66, 0.58, 0.43)
const FILL := {
	"made": Color(0.93, 0.87, 0.67),
	"have": Color(0.91, 0.85, 0.68),
	"ready": Color(0.98, 0.92, 0.72),
	"short": Color(0.91, 0.84, 0.69),
	"far": Color(0.84, 0.77, 0.62),
}
const EDGE_COLS := {
	"input": Color(0.42, 0.33, 0.22),
	"tool": Color(0.22, 0.40, 0.52),
	"process": Color(0.34, 0.47, 0.24),
}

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
var _tool_lines := PackedVector2Array()
var _drag := false
var _moved := 0.0


func _init() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP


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
	_bundle_tools()
	queue_redraw()


## One batch in tree coordinates, reused while panning and zooming. Tools
## sharing a destination meet in its gutter. Selection traces each link.
func _bundle_tools() -> void:
	_tool_lines.clear()
	for dst: String in vis:
		var ins: Dictionary = graph["nodes"][dst]["ins"]
		var end: Vector2 = _pos[dst] + Vector2(0, NODE_H * 0.5)
		var joint := end - Vector2(8, 0)
		var low := joint.y
		var high := joint.y
		var connected := false
		for src: String in ins:
			if ins[src] != "tool" or not vis.has(src):
				continue
			if mask_far and states.get(src, {}).get("s", TechGraph.FAR) not in [TechGraph.MADE, TechGraph.HAVE]:
				continue
			var start: Vector2 = _pos[src] + Vector2(NODE_W, NODE_H * 0.5)
			var elbow := Vector2(joint.x, start.y)
			_tool_lines.append(start)
			_tool_lines.append(elbow)
			low = minf(low, start.y)
			high = maxf(high, start.y)
			connected = true
		if connected:
			_tool_lines.append_array(PackedVector2Array([Vector2(joint.x, low), Vector2(joint.x, high), joint, end]))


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
		_pos[nid] = Vector2(float(_xs.get(p.x, 0.0)), HEAD_H + 8.0 + p.y * (NODE_H + GAP_Y))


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
		pan = Vector2(12, 8)
		queue_redraw()
		return
	zoom = clampf(minf((size.x - 24.0) / ts.x, (size.y - 16.0) / ts.y), ZOOM_MIN, 1.0)
	pan = Vector2(12.0, 8.0)
	queue_redraw()


## Open at a readable size on one box (the whole tree, when it fits that way).
func frame(nid: String) -> void:
	var ts := tree_size()
	if ts.x <= 0.0 or size.x <= 0.0:
		fit()
		return
	var fz := minf((size.x - 24.0) / ts.x, (size.y - 16.0) / ts.y)
	if fz >= READABLE_ZOOM or not _pos.has(nid):
		if fz >= READABLE_ZOOM:
			fit()
			return
		zoom = OPEN_ZOOM
		pan = Vector2(12.0, 8.0)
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


func select(nid: String) -> void:
	selected = nid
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


func _fit_text(font: Font, text: String, fsize: int, max_w: float) -> String:
	if max_w <= 4.0 or font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x <= max_w:
		return text
	var n := text.length()
	while n > 1 and font.get_string_size(text.left(n) + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x > max_w:
		n -= maxi(1, n / 8)
	return text.left(n).strip_edges() + "…"


func _draw() -> void:
	if vis.is_empty():
		return
	var font := UiStyle.font()
	var bold := UiStyle.font(true)
	var nodes: Dictionary = graph["nodes"]
	var view := Rect2(Vector2.ZERO, size).grow(60.0)
	var dim_others := selected != ""
	var related := {}
	if dim_others:
		related[selected] = true
		for s in nodes[selected]["ins"]:
			related[s] = true
		for o in nodes[selected]["outs"]:
			related[o] = true
	# stage headings
	var hs := maxi(8, roundi(TextSize.px(14) * clampf(zoom, 0.8, 1.2)))
	var last_band := "\u0000"
	var band_x := 0.0
	var cols: Array = lay.get("cols", [])
	for i in cols.size():
		var c: Dictionary = cols[i]
		var b := TechGraph.band_name(int(c["step"]))
		var x0: float = _xs.get(int(c["x0"]), 0.0)
		if b != last_band:
			last_band = b
			band_x = x0
			var sx := _to_screen(Vector2(x0, 4.0))
			draw_string(bold, sx + Vector2(0, hs), b, HORIZONTAL_ALIGNMENT_LEFT, -1, hs, UiStyle.INK_HEAD)
			var end_x := x0 + NODE_W
			var j := i
			while j < cols.size() and TechGraph.band_name(int(cols[j]["step"])) == b:
				end_x = float(_xs.get(int(cols[j]["x0"]) + int(cols[j]["n"]) - 1, 0.0)) + NODE_W
				j += 1
			draw_line(_to_screen(Vector2(band_x, HEAD_H - 2.0)), _to_screen(Vector2(end_x, HEAD_H - 2.0)), UiStyle.INK_DIM, 1.5)
	# The tool batch is behind the individual highlighted paths.
	if not _tool_lines.is_empty():
		draw_set_transform(pan, 0.0, Vector2.ONE * zoom)
		var ink := Color(EDGE_COLS["tool"], 0.035 if dim_others else (0.25 if mask_far else 0.085))
		draw_multiline(_tool_lines, ink, 1.2, true)
		draw_set_transform(Vector2.ZERO)
	# lines
	for nid in vis:
		if not _pos.has(nid):
			continue
		var n: Dictionary = nodes[nid]
		var pb: Vector2 = _pos[nid]
		for src in n["ins"]:
			if not vis.has(src) or not _pos.has(src):
				continue
			var pa: Vector2 = _pos[src]
			var kind := str(n["ins"][src])
			var col: Color = EDGE_COLS.get(kind, EDGE_COLS["input"])
			var hot: bool = dim_others and (nid == selected or src == selected)
			if kind == "tool" and not hot:
				continue
			# Outside the whole-tree view, only the lines out of what the player
			# has (and the picked box's own) are drawn: the branches that grew.
			if mask_far and not hot:
				var ss := str((states.get(src, {}) as Dictionary).get("s", TechGraph.FAR))
				if ss != TechGraph.MADE and ss != TechGraph.HAVE:
					continue
			col.a = 0.95 if hot else (0.10 if dim_others else (0.5 if mask_far else 0.22))
			var a := _to_screen(Vector2(pa.x + NODE_W, pa.y + NODE_H * 0.5))
			var d := _to_screen(Vector2(pb.x, pb.y + NODE_H * 0.5))
			if not view.intersects(Rect2(minf(a.x, d.x), minf(a.y, d.y), absf(a.x - d.x), absf(a.y - d.y) + 1.0)):
				continue
			var w := (2.5 if hot else 1.4) * clampf(zoom, 0.6, 1.5)
			if kind == "tool":
				# Run highlighted links between rows, even for later tools
				# pointing back to an earlier recipe or into their own column.
				var right := a.x + 6.0 * zoom
				var left := d.x - 8.0 * zoom
				var lane := a.y + (NODE_H + GAP_Y) * 0.5 * zoom
				draw_polyline(PackedVector2Array([a, Vector2(right, a.y), Vector2(right, lane),
					Vector2(left, lane), Vector2(left, d.y), d]), col, w, true)
			elif d.x > a.x + 6.0:
				var mx := (a.x + d.x) * 0.5
				draw_polyline(PackedVector2Array([a, Vector2(mx, a.y), Vector2(mx, d.y), d]), col, w, true)
			else:
				draw_line(a, d, col, w, true)
	# boxes
	var fs := maxi(7, roundi(TextSize.px(13) * zoom))
	var fs_small := maxi(6, roundi(TextSize.px(11) * zoom))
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
		var hidden := s == TechGraph.FAR and mask_far and not bool(n2["leaf"])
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
		var alpha := 0.38 if dim else 1.0
		fill.a = alpha
		ring.a = alpha
		draw_rect(Rect2(tl, sz), fill)
		var thick := (3.0 if nid == selected else (2.0 if s == TechGraph.MADE or s == TechGraph.READY else 1.2)) * clampf(zoom, 0.6, 1.4)
		draw_rect(Rect2(tl, sz), UiStyle.ACCENT if nid == selected else ring, false, thick)
		var ink := UiStyle.INK
		ink.a = alpha * (0.55 if s == TechGraph.FAR else 1.0)
		var pad := 6.0 * zoom
		var icon_px := (NODE_H - 12.0) * zoom
		var tex: Texture2D = null
		if not hidden:
			tex = BlockTextures.icon(str(n2["icon"]))
		var ir := Rect2(tl + Vector2(pad, (sz.y - icon_px) * 0.5), Vector2(icon_px, icon_px))
		if tex != null:
			draw_texture_rect(tex, ir, false, Color(1, 1, 1, alpha * (0.6 if s == TechGraph.FAR else 1.0)))
		else:
			draw_rect(ir, Color(ring.r, ring.g, ring.b, alpha * 0.5))
		var tx := ir.end.x + pad
		var tw := tl.x + sz.x - tx - pad
		var label := TechGraph.label("unknown") if hidden else str(n2["name"])
		var sub := ""
		match s:
			TechGraph.MADE:
				sub = "✓"
			TechGraph.SHORT:
				sub = "needs " + ", ".join(PackedStringArray(st.get("miss", [])))
			TechGraph.READY:
				sub = "can make now"
		draw_string(bold, Vector2(tx, tl.y + sz.y * 0.42), _fit_text(bold, label, fs, tw), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
		if sub != "" and zoom >= 0.55:
			var subcol := Color(0.5, 0.35, 0.2, alpha) if s == TechGraph.SHORT else Color(ink.r, ink.g, ink.b, alpha * 0.8)
			draw_string(font, Vector2(tx, tl.y + sz.y * 0.80), _fit_text(font, sub, fs_small, tw), HORIZONTAL_ALIGNMENT_LEFT, -1, fs_small, subcol)
