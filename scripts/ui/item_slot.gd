class_name ItemSlot
extends Control
## One inventory slot, drawn by hand: a placeholder icon by item kind, the
## count, a quality-tier strip and a durability bar. Used by the HUD hotbar
## (display only) and the inventory screen (drag and drop, clicks, hover).

signal slot_clicked(addr: String, button: int, shift: bool, ctrl: bool)
signal slot_dropped(from_addr: String, to_addr: String, count: int, selection: Dictionary)
signal slot_hovered(addr: String)

const SIZE := 64.0
const TIER_COLORS := {"Poor": Color(0.55, 0.45, 0.4), "Crude": Color(0.75, 0.58, 0.35),
	"Fair": Color(0.85, 0.85, 0.8), "Good": Color(0.45, 0.8, 0.4), "Fine": Color(0.45, 0.7, 1.0)}

var addr := ""
var stack: Variant = null
var store_id := -1         # which open storage these inventory slots show
var shown_key := ""         # frozen at the last refresh, not a live stack reference
var selected := false
var key_hint := ""         # "1".."6" on hotbar slots
var interactive := false  # inventory screen: drag, drop and click
var dim := false          # e.g. pack slots when no basket is worn
var slot_px := SIZE          # how big it is drawn (set_side)
var drag_hint := DragHints.NONE   # what this slot would do with the carried stack
var heavy := false           # one of the heaviest carried (LoadCulprits)
var heavy_tag := ""          # its weight, when it is really heavy


func _init() -> void:
	custom_minimum_size = Vector2(SIZE, SIZE)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## A bigger or smaller slot than the usual SIZE.
func set_side(px: float) -> void:
	slot_px = px
	custom_minimum_size = Vector2(px, px)
	size = custom_minimum_size


func setup(a: String, is_interactive: bool, hint := "") -> ItemSlot:
	addr = a
	interactive = is_interactive
	key_hint = hint
	mouse_filter = Control.MOUSE_FILTER_STOP if interactive else Control.MOUSE_FILTER_IGNORE
	if interactive:
		mouse_entered.connect(_on_enter)
	return self


## What the slot last drew (a hash of the stack, selection and dim): the HUD
## shows the hotbar every frame, and a redraw only when it changed saves
## re-recording every slot's drawing each frame (the trim pass, 2026-12-20).
var _drawn_key := 0
var _drawn := false


func show_stack(st: Variant, is_selected := false) -> void:
	stack = st
	shown_key = Storage.selection_key(st) if interactive and store_id >= 0 else ""
	selected = is_selected
	tooltip_text = ""
	var k := hash([st, is_selected, dim, key_hint, KeyBinds.stamp() if key_hint != "" else 0])
	if _drawn and k == _drawn_key:
		return
	_drawn = true
	_drawn_key = k
	queue_redraw()


func _on_enter() -> void:
	slot_hovered.emit(addr)


func _gui_input(event: InputEvent) -> void:
	if not interactive:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		UiSounds.play(self, "ui_click", -14.0)
		if event.button_index == MOUSE_BUTTON_RIGHT or event.shift_pressed:
			slot_clicked.emit(addr, event.button_index, event.shift_pressed, event.ctrl_pressed)
			accept_event()


func _get_drag_data(_at: Vector2) -> Variant:
	if not interactive or stack == null:
		return null
	var one := Input.is_key_pressed(KEY_CTRL)
	var preview := ItemSlot.new()
	var shown: Dictionary = (stack as Dictionary).duplicate()
	if one:
		shown["count"] = 1
	preview.set_side(slot_px)
	preview.show_stack(shown)
	preview.modulate = Color(1, 1, 1, 0.8)
	var holder := Control.new()
	holder.add_child(preview)
	preview.position = -Vector2(slot_px, slot_px) * 0.5
	set_drag_preview(holder)
	return {"slot_from": addr, "count": 1 if one else -1, "store": store_id, "from_key": shown_key, "preview": preview}


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return interactive and data is Dictionary and data.has("slot_from") and data["slot_from"] != addr


func _drop_data(_at: Vector2, data: Variant) -> void:
	UiSounds.play(self, "ui_click", -12.0)
	slot_dropped.emit(data["slot_from"], addr, int(data["count"]), {"store": int(data.get("store", -1)),
		"target_store": store_id, "from": str(data.get("from_key", "")), "to": shown_key})


var _hover := false


## Slot boxes, built once per look for this slot (textures are shared by the
## resource cache; never kept in Engine metadata, see UiStyle).
var _boxes := {}


func _box(look: String) -> StyleBox:
	if not _boxes.has(look):
		_boxes[look] = UiStyle.art_box(look)
	return _boxes[look]


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_ENTER or what == NOTIFICATION_MOUSE_EXIT:
		_hover = what == NOTIFICATION_MOUSE_ENTER
		queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	# Block's slot art: normal, hover, selected (gold edge) and disabled.
	var look := "slot_selected" if selected else ("slot_disabled" if dim else ("slot_hover" if _hover else "slot_normal"))
	draw_style_box(_box(look), r)
	var font := get_theme_default_font()
	if key_hint != "":
		# On the inventory screen an empty wear slot or loop says what goes in it in the middle.
		if interactive and stack == null and not key_hint.is_valid_int():
			draw_string(font, Vector2(0, slot_px * 0.5 + 4), KeyBinds.badge(key_hint), HORIZONTAL_ALIGNMENT_CENTER, slot_px, 11, Color(1, 1, 1, 0.45))
		else:
			draw_string(font, Vector2(4, 13), KeyBinds.badge(key_hint), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.55))
	if stack == null:
		_draw_hints(font)
		return
	var st: Dictionary = stack
	var id: String = st["item"]
	var d := GameData.item(id)
	# The inventory screen shows a painted icon alone and larger: names cut off at
	# slot width read badly, and hovering gives the whole name. The HUD keeps them.
	if interactive and BlockTextures.icon(ItemDefs.look_id(st)) != null:
		_draw_icon(d, id, st, Rect2(Vector2(9, 9), Vector2(slot_px - 18, slot_px - 18)))
	else:
		_draw_icon(d, id, st, Rect2(Vector2(12, 8), Vector2(slot_px - 24, slot_px - 28)))
		# Name (small, bottom).
		var short := ItemDefs.stack_name(st)
		if short.length() > 11:
			short = short.substr(0, 10) + "."
		draw_string(font, Vector2(3, slot_px - 8), short, HORIZONTAL_ALIGNMENT_LEFT, slot_px - 6, 10, Color(1, 1, 1, 0.85))
	# Count.
	if int(st["count"]) > 1:
		var c := str(int(st["count"]))
		draw_string_outline(font, Vector2(slot_px - 4 - 7 * c.length(), 24), c, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color.BLACK)
		draw_string(font, Vector2(slot_px - 4 - 7 * c.length(), 24), c, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
	# Quality tier strip (left edge).
	var q := float(st.get("q", -1.0))
	if q >= 0.0:
		draw_rect(Rect2(1, 16, 3, slot_px - 34), TIER_COLORS.get(Quality.tier(q), Color.WHITE))
	# Durability bar.
	var f := Durability.fraction(st)
	if f >= 0.0:
		draw_rect(Rect2(4, slot_px - 5, slot_px - 8, 3), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(4, slot_px - 5, (slot_px - 8) * f, 3), Color(0.9, 0.2, 0.15).lerp(Color(0.3, 0.85, 0.3), f) if f < 0.5 \
			else Color(0.95, 0.8, 0.2).lerp(Color(0.3, 0.85, 0.3), (f - 0.5) * 2.0))
	# Freshness bar (top edge) for food that spoils: green while fresh,
	# amber as it nears the turn, red once it is spoiling.
	if Spoilage.perishable(id):
		var sp := clampf(Spoilage.frac(st), 0.0, 2.0)
		var left := 1.0 - sp * 0.5
		var col := Color(0.3, 0.85, 0.3).lerp(Color(0.95, 0.8, 0.2), clampf(sp, 0.0, 1.0)) if sp < 1.0 else Color(0.9, 0.25, 0.15)
		draw_rect(Rect2(14, 2, slot_px - 28, 3), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(14, 2, (slot_px - 28) * left, 3), col)
	# Container fill.
	if st.has("contents"):
		var used := Inventory.used_slots(st)
		var total := (st["contents"] as Array).size()
		draw_string(font, Vector2(slot_px - 26, 24), "%d/%d" % [used, total], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1, 1, 1, 0.8))
	# Wet or rotting wood, damp clay, a soak part done, a container's contents.
	# The corner mark sits above the name where the slot shows one.
	SlotMarks.draw(self, st, slot_px, slot_px - (14 if interactive else 24))
	_draw_hints(font)


## Over everything else: what a carried stack would do here, and the heaviest
## stacks while the Load line is pointed at.
func _draw_hints(font: Font) -> void:
	var r := Rect2(Vector2.ZERO, size)
	if drag_hint == DragHints.NO:
		draw_rect(r, Color(0, 0, 0, 0.55))
	elif drag_hint == DragHints.GOOD:
		draw_rect(r, Color(1.0, 0.93, 0.70, 0.16))
		draw_rect(r.grow(-1.5), Color(1.0, 0.90, 0.55, 0.95), false, 2.0)
	if heavy:
		draw_rect(r, Color(1.0, 0.62, 0.20, 0.14))
		draw_rect(r.grow(-1.5), Color(1.0, 0.62, 0.20, 0.90), false, 2.0)
	if heavy_tag != "":
		var w := font.get_string_size(heavy_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var at := Vector2((slot_px - w) * 0.5, slot_px - 8)
		draw_string_outline(font, at, heavy_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 5, Color.BLACK)
		draw_string(font, at, heavy_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.86, 0.55))


func set_drag_hint(hint: int) -> void:
	if drag_hint != hint:
		drag_hint = hint
		queue_redraw()


func set_heavy(on: bool, tag := "") -> void:
	if heavy != on or heavy_tag != tag:
		heavy = on
		heavy_tag = tag
		queue_redraw()


## Placeholder icons until the visual pass: a pile for loose material, a
## cube for blocks, a hafted shape for tools, a basket for containers.
func _draw_icon(d: Dictionary, id: String, st: Dictionary, r: Rect2) -> void:
	# A painted icon from data/textures.json wins; otherwise the drawn placeholder.
	var tex := BlockTextures.icon(ItemDefs.look_id(st) if not st.is_empty() else id)   # a flint nodule, an obsidian blade
	if BerryMead.flavoured(st):
		tex = BlockTextures.icon("meadwort")
	if tex != null:
		var side := minf(r.size.x, r.size.y) + 4.0
		draw_texture_rect(tex, Rect2(r.get_center() - Vector2(side, side) * 0.5, Vector2(side, side)), false)
		return
	var col := ItemDefs.color(id)
	var c := r.get_center()
	match d.get("category", ""):
		"bulk":
			var pts := PackedVector2Array([c + Vector2(-16, 9), c + Vector2(-9, -3), c + Vector2(-2, -9),
				c + Vector2(6, -6), c + Vector2(13, 2), c + Vector2(17, 9)])
			draw_colored_polygon(pts, col)
			draw_polyline(pts, col.darkened(0.4), 1.5)
		"block":
			var s := 13.0
			var front := PackedVector2Array([c + Vector2(-s, -s * 0.3), c + Vector2(s * 0.4, -s * 0.3),
				c + Vector2(s * 0.4, s), c + Vector2(-s, s)])
			var top := PackedVector2Array([c + Vector2(-s, -s * 0.3), c + Vector2(-s * 0.4, -s), c + Vector2(s, -s),
				c + Vector2(s * 0.4, -s * 0.3)])
			var side := PackedVector2Array([c + Vector2(s * 0.4, -s * 0.3), c + Vector2(s, -s), c + Vector2(s, s * 0.4),
				c + Vector2(s * 0.4, s)])
			draw_colored_polygon(front, col)
			draw_colored_polygon(top, col.lightened(0.25) if id != "sod_block" else Color(0.3, 0.6, 0.25))
			draw_colored_polygon(side, col.darkened(0.25))
		"tool":
			var head_col := _part_color(st, 0)
			var shaft_col := Color(0.62, 0.46, 0.28)
			var parts: Array = st.get("state", {}).get("parts", [])
			if parts.size() > 1:
				shaft_col = _part_color(st, 1)
			if id == "chert_flake":
				draw_colored_polygon(PackedVector2Array([c + Vector2(-13, 11), c + Vector2(9, -12), c + Vector2(13, -10), c + Vector2(-9, 13)]), head_col)   # a blade
			elif id.begins_with("hammerstone") or id == "stone_hand_axe":
				var pts := PackedVector2Array([c + Vector2(-10, 8), c + Vector2(-12, -2), c + Vector2(-4, -11),
					c + Vector2(8, -9), c + Vector2(13, 1), c + Vector2(6, 10)])
				draw_colored_polygon(pts, head_col)
				draw_polyline(pts + PackedVector2Array([pts[0]]), head_col.darkened(0.45), 1.5)
			else:
				draw_line(c + Vector2(-13, 13), c + Vector2(11, -11), shaft_col, 4.0)
				if id == "wooden_spade":
					draw_colored_polygon(PackedVector2Array([c + Vector2(-17, 7), c + Vector2(-7, 17), c + Vector2(-1, 11), c + Vector2(-11, 1)]), head_col.darkened(0.1))
				elif "axe" in id:
					draw_colored_polygon(PackedVector2Array([c + Vector2(4, -14), c + Vector2(15, -8), c + Vector2(10, 2), c + Vector2(3, -5)]), head_col)
				else:
					draw_line(c + Vector2(-13, 13), c + Vector2(-16, 16), head_col.darkened(0.3), 3.0)
		"material", "part":
			var mc := EntityViews.item_color(st) if not st.is_empty() else col
			match EntityViews.shape_of(id):
				"rod":
					draw_line(c + Vector2(-15, 12), c + Vector2(15, -12), mc, 5.0)
					draw_line(c + Vector2(4, -3), c + Vector2(9, 4), mc, 2.5)
				"log":
					draw_rect(Rect2(c - Vector2(14, 8), Vector2(28, 16)), mc)
					draw_circle(c + Vector2(14, 0), 8.0, mc.lightened(0.25))
				"bundle":
					for k in 5:
						draw_line(c + Vector2(-14, 10 - k * 2), c + Vector2(14, -10 + k * 3), mc.lightened(k * 0.05), 2.0)
					draw_line(c + Vector2(-2, -6), c + Vector2(2, 6), Color(0.5, 0.4, 0.25), 3.0)
				"sheet":
					draw_colored_polygon(PackedVector2Array([c + Vector2(-15, -8), c + Vector2(13, -11), c + Vector2(15, 8), c + Vector2(-13, 10)]), mc)
					for k in 3:
						draw_line(c + Vector2(-10 + k * 9, -6), c + Vector2(-8 + k * 9, -4), Color(0.2, 0.2, 0.2), 2.0)
				"cord":
					for k in 3:
						draw_arc(c, 6.0 + k * 4.0, 0.0, TAU, 16, mc.darkened(k * 0.1), 2.0)
				_:
					var pts := PackedVector2Array([c + Vector2(-11, 7), c + Vector2(-12, -3), c + Vector2(-3, -11),
						c + Vector2(9, -8), c + Vector2(13, 2), c + Vector2(5, 10)])
					draw_colored_polygon(pts, mc)
					draw_polyline(pts + PackedVector2Array([pts[0]]), mc.darkened(0.45), 1.5)
		"container":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-15, -8), c + Vector2(15, -8), c + Vector2(11, 12), c + Vector2(-11, 12)]), col)
			for k in 3:
				var y := -3.0 + k * 5.0
				draw_line(c + Vector2(-14 + k, y), c + Vector2(14 - k, y), col.darkened(0.35), 1.0)
			draw_arc(c + Vector2(0, -8), 10.0, PI, TAU, 12, col.darkened(0.2), 2.0)
		_:
			draw_rect(Rect2(c - Vector2(12, 12), Vector2(24, 24)), col)


static func _part_color(st: Dictionary, i: int) -> Color:
	var parts: Array = st.get("state", {}).get("parts", [])
	if i >= parts.size():
		return Color(0.55, 0.42, 0.28)
	var md := GameData.material(parts[i]["material"])
	match md.get("category", ""):
		"stone":
			return {"chert": Color(0.45, 0.43, 0.42), "granite": Color(0.68, 0.62, 0.6), "limestone": Color(0.82, 0.8, 0.72)}.get(parts[i]["material"], Color(0.6, 0.6, 0.6))
		"wood":
			var w := Color(0.66, 0.5, 0.32)
			match parts[i]["condition"]:
				"green":
					w = Color(0.6, 0.55, 0.3)
				"punky":
					w = Color(0.45, 0.38, 0.3)
			return w
		"fibre":
			return Color(0.6, 0.62, 0.45)
	return Color(0.55, 0.42, 0.28)
