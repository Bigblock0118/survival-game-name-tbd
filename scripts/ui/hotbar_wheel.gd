class_name HotbarWheel
extends Control
## The hotbar wheel for a gamepad (controller support stage 3; Block,
## 2026-12-28; docs/design/controller.md): hold LB or RB and the hotbar opens
## round the crosshair, point the right stick at a slot and let go to hold it.
## Letting go without pointing, or B, keeps what was held. PadInput drives it;
## the pick goes through the player's select_slot, so through GameAuthority.

const GROUP := "pad_wheel"
const RADIUS := 150.0    # from the middle to each slot's middle
const BACK := 196.0      # the round leather behind them
const POINT := 0.5       # how far the stick must lean to point at a slot

var authority: GameAuthority
var player: Player
## Callable() -> bool: whether the wheel may be open now (no panel or menu,
## mouse captured, the player awake).
var gate: Callable
var _open := false
var _sel := -1
var _held := -1
var _slots: Array[ItemSlot] = []
var _name: Label
var _hint: Label
var _button := ""


## Built with the HUD's panels (WorldStart.panels).
static func add(m: Node, hud: CanvasLayer) -> void:
	var w := HotbarWheel.new()
	hud.add_child(w)
	w.setup(m.authority, m.player, func() -> bool: return m._can_emote() and not m.emote_wheel.is_open())


func setup(a: GameAuthority, p: Player, may_open: Callable) -> void:
	authority = a
	player = p
	gate = may_open


func _init() -> void:
	name = "HotbarWheel"
	add_to_group(GROUP)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_name = _line(17, UiStyle.ACCENT)
	_hint = _line(12, UiStyle.TEXT_DIM)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)   # both, as in EmoteWheel
	resized.connect(_place)


func _line(font_size: int, colour: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", colour)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.size = Vector2(190, 0)
	add_child(l)
	return l


func is_open() -> bool:
	return _open


## The slot that letting go would hold now.
func pointed() -> int:
	return _sel


func can_open() -> bool:
	return gate.is_valid() and bool(gate.call())


## `button`: the pad button holding it open, named in the line under the item.
func open(button: String) -> void:
	_button = button
	var inv := authority.inventory_view(player.player_id)
	_held = Inventory.selected(inv)
	_sel = _held
	var n := Inventory.hotbar_size(inv)
	while _slots.size() < n:
		var s := ItemSlot.new().setup("hotbar:%d" % _slots.size(), false)
		add_child(s)
		_slots.append(s)
	for i in _slots.size():
		_slots[i].visible = i < n
	_open = true
	visible = true
	_place()
	_refresh()


## The right stick, past its dead zone: point at the slot it leans to. Back
## in the middle keeps the last one pointed at.
func aim(stick: Vector2) -> void:
	if not _open or stick.length() < POINT:
		return
	var n := Inventory.hotbar_size(authority.inventory_view(player.player_id))
	var s := EmoteWheel.pick_at(stick, n, 0.0)
	if s != _sel:
		_sel = s
		_refresh()


## Close it; `commit` holds the slot pointed at.
func close(commit: bool) -> void:
	if not _open:
		return
	_open = false
	visible = false
	if commit and _sel >= 0 and _sel != _held:
		player.select_slot(_sel)


func _process(_delta: float) -> void:
	if not _open:
		return
	if not can_open():   # a panel opened, the player fell asleep or died
		close(false)
		return
	_refresh()


func _place() -> void:
	var c := size * 0.5
	var n := 0
	for s in _slots:
		n += 1 if s.visible else 0
	for i in n:
		# Slot i is straight up for i = 0, clockwise after, as pick_at counts.
		var a := -PI * 0.5 + TAU * float(i) / float(n)
		_slots[i].position = (c + Vector2(cos(a), sin(a)) * RADIUS - _slots[i].size * 0.5).round()
	_name.position = c + Vector2(-95, -24)
	_hint.position = c + Vector2(-95, 6)
	queue_redraw()


func _refresh() -> void:
	var inv := authority.inventory_view(player.player_id)
	var n := Inventory.hotbar_size(inv)
	for i in n:
		_slots[i].show_stack(inv["hotbar"][i], i == _sel)
	var st = inv["hotbar"][_sel] if _sel >= 0 and _sel < n else null
	_name.text = ItemDefs.stack_name(st) if st != null else "Empty hand"
	_hint.text = "Let go of %s to hold it. %s cancels." % [PadPrompts.name_of(_button), PadPrompts.name_of("b")]


func _draw() -> void:
	var c := size * 0.5
	draw_circle(c, BACK, Color(UiStyle.LEATHER, 0.82))
	draw_arc(c, BACK, 0.0, TAU, 64, UiStyle.LEATHER_EDGE, 3.0, true)
