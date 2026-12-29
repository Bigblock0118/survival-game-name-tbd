class_name InventoryPad
extends Node
## The inventory screen with a gamepad (controller support stage 3; Block,
## 2026-12-28; docs/design/controller.md). The D-pad jumps the cursor from slot
## to slot (and to the drop zone and the panel's buttons), so hover details, X
## (right click: split) and the buttons work where it lands. A picks a stack up
## and puts it down, with no button held; while carrying, X puts one down and
## B puts the stack back. LB or RB sends a stack across (Shift+click).
## Every change goes through the panel's own handlers, so through
## GameAuthority. Mouse and keyboard play is untouched: only the pad's clicks
## (PadInput.SYNTH_DEVICE) are read here.

const GROUP := "pad_panel"
## A target with nothing straight in the D-pad's direction is taken only when
## no target is, so rows and columns are walked first.
const OFF_LINE := 10000.0

var panel: InventoryPanel
var carry := ""          # the address of the stack picked up ("" when none)
var _sel := {}           # {"store", "from", "item"}: what was picked up
var _stale := false      # the source changed by our own move: take its key again
var _press_on: Control   # what a pad press of A went down on
var _preview: ItemSlot
var _frame: Panel
var _place := false      # put the cursor on the held slot once laid out
var _pad_hint := ""
var _mouse_hint := ""


func _init(p: InventoryPanel = null) -> void:
	name = "InventoryPad"
	panel = p
	add_to_group(GROUP)
	if panel == null:
		return
	panel.visibility_changed.connect(_on_visibility)
	_mouse_hint = str(panel._hint.get_meta("key_text", panel._hint.text))   # as written, with the default keys (KeyBinds.label)
	_preview = ItemSlot.new()
	_preview.top_level = true
	_preview.visible = false
	_preview.modulate = Color(1, 1, 1, 0.85)
	panel.add_child(_preview)
	_frame = Panel.new()
	_frame.top_level = true
	_frame.visible = false
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.draw_center = false
	box.set_border_width_all(2)
	box.border_color = UiStyle.ACCENT
	box.set_corner_radius_all(3)
	_frame.add_theme_stylebox_override("panel", box)
	panel.add_child(_frame)


## Whether the pad's D-pad and buttons belong to the inventory now.
func takes_pad() -> bool:
	if panel == null or not panel.is_visible_in_tree():
		return false
	var hud := panel.get_parent() as HUD
	return hud == null or not (hud.death.visible or hud.options_open() or hud.bug_report_open())


## Everything the D-pad can land on.
func targets() -> Array[Control]:
	var out: Array[Control] = []
	var stack: Array[Node] = [panel]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n == _preview or n == _frame or (n is CanvasItem and not (n as CanvasItem).is_visible_in_tree()):
			continue
		if n is ItemSlot or n is InventoryPanel.DropZone or (n is BaseButton and not (n as BaseButton).disabled):
			out.append(n as Control)
			continue
		for c in n.get_children():
			stack.append(c)
	return out


func target_at(at: Vector2) -> Control:
	for c in targets():
		if c.get_global_rect().has_point(at) and _shown(c, at):
			return c
	return null


## Not scrolled out of the pack's or the box's list at `at`.
func _shown(c: Control, at: Vector2) -> bool:
	var list := _list_of(c)
	return list == null or list.get_global_rect().has_point(at)


func _list_of(c: Control) -> FitScroll:
	for list: FitScroll in [panel._pack_scroll, panel._store_scroll]:
		if list != null and list.is_ancestor_of(c):
			return list
	return null


## The slot of what is in the hand.
func held_slot() -> ItemSlot:
	return panel._slots.get(Inventory.selected_addr(panel.authority.inventory_view(panel.pid))) as ItemSlot


## Where a D-pad press from `from` puts the cursor: the next target that way,
## the same one when there is none, or the held hotbar slot when the cursor is
## on nothing.
func pad_move(dir: Vector2, from: Vector2) -> Vector2:
	var here := target_at(from)
	if here == null:
		var held := held_slot()
		return held.get_global_rect().get_center() if held != null else from
	# Inside a scrolled list, the rest of that list comes first; from outside,
	# only what of a list shows can be landed on.
	var list := _list_of(here)
	var to: Control = here
	if list != null:
		to = _next_of(targets().filter(func(c: Control) -> bool: return list.is_ancestor_of(c)), here, dir)
	if to == here:
		to = _next_of(targets().filter(func(c: Control) -> bool:
			return c == here or (_shown(c, c.get_global_rect().get_center()) and (list == null or not list.is_ancestor_of(c)))), here, dir)
	var rect := to.get_global_rect()
	return rect.get_center() + panel.reveal(to)   # it may be scrolled out of view


func _next_of(all: Array[Control], here: Control, dir: Vector2) -> Control:
	var rects: Array[Rect2] = []
	for c in all:
		rects.append(c.get_global_rect())
	return all[next_rect(rects, all.find(here), dir)]


## The index of the rect next from `at` toward `dir` (a unit axis), or `at`.
static func next_rect(rects: Array[Rect2], at: int, dir: Vector2) -> int:
	var a := rects[at]
	var across := Vector2(absf(dir.y), absf(dir.x))
	var best := at
	var best_score := INF
	for i in rects.size():
		var b := rects[i]
		var d := b.get_center() - a.get_center()
		var along := d.dot(dir)
		if i == at or along <= 1.0:
			continue
		var gap := maxf(b.position.dot(across), a.position.dot(across)) - minf(b.end.dot(across), a.end.dot(across))
		var score := along if gap < 0.0 else OFF_LINE + along + 3.0 * gap
		score += 0.01 * absf(d.dot(across))
		if score < best_score:
			best_score = score
			best = i
	return best


## A (or a pad click) on `t`: pick up, put down, or drop on the ground.
func act(t: Control) -> void:
	if t is ItemSlot:
		var s := t as ItemSlot
		if carry == "":
			_pick(s)
		elif s.addr == carry:
			cancel()
		else:
			var to := s.addr
			panel._on_dropped(carry, to, -1, _selection(s))
			cancel()
	elif t is InventoryPanel.DropZone and carry != "":
		panel.drop_from(carry, -1)
		cancel()
	elif t is BagRow.AddButton and carry != "":
		(t as BagRow.AddButton).row.keep(carry)
		cancel()


## X while carrying: one of the stack goes down on `t`.
func put_one(t: Control) -> void:
	if carry == "":
		return
	if t is ItemSlot and (t as ItemSlot).addr != carry:
		panel._on_dropped(carry, (t as ItemSlot).addr, 1, _selection(t as ItemSlot))
	elif t is InventoryPanel.DropZone:
		panel.drop_from(carry, 1)
	else:
		return
	_stale = true
	_check_carry()


## LB or RB: the carried stack, else the one under the cursor, goes across.
func send_across(t: Control) -> void:
	var addr := carry
	if addr == "" and t is ItemSlot:
		addr = (t as ItemSlot).addr
	cancel()
	if addr != "":
		panel._on_clicked(addr, MOUSE_BUTTON_LEFT, true, false)


## Put the carried stack back where it was (nothing was moved yet).
func cancel() -> void:
	var s := panel._slots.get(carry) as ItemSlot
	if s != null:
		s.dim = false
		s.show_stack(s.stack, s.selected)
		s.queue_redraw()
	carry = ""
	_sel = {}
	_stale = false
	_preview.visible = false
	panel.show_hints("")


func _pick(s: ItemSlot) -> void:
	if s.stack == null:
		return
	carry = s.addr
	_sel = {"store": s.store_id, "from": s.shown_key, "item": str(s.stack["item"])}
	s.dim = true
	s.show_stack(s.stack, s.selected)
	_preview.show_stack(s.stack)
	_preview.visible = true
	_preview.position = s.get_global_rect().position + Vector2(10, -10)
	panel.show_hints(carry)


func _selection(to: ItemSlot) -> Dictionary:
	return {"store": int(_sel["store"]), "target_store": to.store_id, "from": str(_sel["from"]), "to": to.shown_key}


## The carried stack's slot can change under us (used up by our own moves,
## spoiled into something else, taken by a co-op partner).
func _check_carry() -> void:
	if carry == "":
		return
	var s := panel._slots.get(carry) as ItemSlot
	if s == null or s.stack == null or str(s.stack["item"]) != str(_sel["item"]) or s.store_id != int(_sel["store"]):
		cancel()
		return
	if _stale and s.shown_key != str(_sel["from"]):
		_sel["from"] = s.shown_key
		_stale = false
	_preview.show_stack(s.stack)


func _on_visibility() -> void:
	if panel.visible:
		_place = true
	else:
		cancel()
		_press_on = null
		_frame.visible = false


func _input(event: InputEvent) -> void:
	if not takes_pad():
		return
	if event is InputEventMouseButton and event.device == PadInput.SYNTH_DEVICE:
		var m := event as InputEventMouseButton
		if m.button_index == MOUSE_BUTTON_LEFT:
			# Acted on when it comes up, so holding A or RT and moving the stick
			# still drags as before; the click itself goes on to the buttons.
			if m.pressed:
				_press_on = target_at(m.position)
			else:
				var t := target_at(m.position)
				if t != null and t == _press_on and not get_viewport().gui_is_dragging():
					act(t)
				elif t == null and _press_on == null and carry != "" \
						and not panel.get_global_rect().has_point(m.position):
					panel.drop_from(carry, -1)   # put down off the screen: dropped
					cancel()
				_press_on = null
		elif m.button_index == MOUSE_BUTTON_RIGHT and carry != "":
			if m.pressed:
				put_one(target_at(m.position))
			get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		var k: int = (event as InputEventKey).keycode
		if k == KEY_ESCAPE and carry != "":
			cancel()   # B puts the stack back and leaves the inventory open
			get_viewport().set_input_as_handled()
		elif (k == KEY_PAGEUP or k == KEY_PAGEDOWN) and PadPrompts.active():
			send_across(target_at(get_viewport().get_mouse_position()))
			get_viewport().set_input_as_handled()


static func pad_hint() -> String:
	var n := func(b: String) -> String: return PadPrompts.name_of(b)
	return "D-pad or left stick: choose  ·  %s: pick up, put down  ·  %s: split (carrying: put one down)  ·  %s or %s: send across  ·  %s: put back, close" % [
		n.call("a"), n.call("x"), n.call("lb"), n.call("rb"), n.call("b")]


func _process(_delta: float) -> void:
	if panel == null or not takes_pad():
		if _frame != null:
			_frame.visible = false
		return
	var pad := PadPrompts.active()
	var want := pad_hint() if pad else KeyBinds.words(_mouse_hint)
	if panel._hint.text != want:
		panel._hint.text = want
	_check_carry()
	if _place:
		# The frame after opening, once the containers are laid out: start on the
		# held slot, so A picks it up straight away.
		_place = false
		var held := held_slot()
		var input := get_tree().root.get_node_or_null("PadInput") as PadInput
		if pad and held != null and input != null:
			input.warp(held.get_global_rect().get_center())
	var at := get_viewport().get_mouse_position()
	if carry != "":
		_preview.position = at + Vector2(10, -10)
	var t := target_at(at) if pad else null
	_frame.visible = t != null
	if t != null:
		_frame.position = t.get_global_rect().position - Vector2(2, 2)
		_frame.size = t.get_global_rect().size + Vector2(4, 4)
