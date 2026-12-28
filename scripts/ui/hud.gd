class_name HUD
extends CanvasLayer
## In-game HUD: crosshair, clock, target box with work progress, hotbar with
## the held item's name, basket and load meters, message feed, controls help
## (F1), perf overlay (F3), pause menu (Esc).
## Placeholder art; layout and information are meant to last into the visual
## pass.

signal resume_pressed
signal save_pressed
signal load_pressed
signal quit_pressed
signal menu_pressed   # Esc → Main menu: save and go back to the start screen (StartMenu)
signal coop_pressed
signal world_pause_pressed

const HELP := """## Moving and your kit
Move        WASD, Space jump, Shift sprint, Ctrl sneak, V fly
Hotbar      1-8 or mouse wheel: choose what you hold
Use         hold left mouse (empty slot = bare hands)
Use / place Right mouse: uses the held item on what you aim at.
            On clear ground, it places equipment or lays crafting material.
            Read the crosshair action; Q only drops loose items.
Scoop       hold E on loose material (by hand, whatever you hold)
Pick up     right click on a pile on the ground takes one (E does
            too), Shift+E a stack's worth; hold E takes the whole pile.
            Shift+right click is the old right click: it places or lays.
            E on nettles or tall grass gathers them.
            Hold E on anything you set down (a basket, rack, tub,
            trap, laid material, woodpile...) picks it up whole, with
            what's in it, as far as you have room
Inspect     I at anything, or at nothing for what you hold: your own
            thoughts on it, given what you carry. Hover an item in
            Tab for the same
Set down    Q sets one down where you aim, Ctrl+Q all of it you
            carry (Ctrl+Q at a pile adds all you carry like it);
            like things pile up on a spot, 4 spots to a block top
Off-hand    F swaps what you hold with your off-hand; two-handed work
            (knapping, felling, bows, long tools) needs it empty
Belt        tools hang on a worn belt (drag them onto its loops in
            Tab); X draws the next one into your hand. A bark, grass
            or leather pouch on a loop holds small things
Maps        hold R with a map in hand to mark what's around you;
            M reads it (click it to mark a named sign); a bark or
            wooden slab map in the map slot (F, or Tab) is a
            minimap and stays with you when you die;
            Shift+R touches up a worn stone or bark map
Inventory   Tab: drag to move, Ctrl+drag moves one,
            Shift+click sends hotbar <-> basket, right-click splits
Guide       G: field guide (recipes, materials, how things work),
            opened on the page for what you're looking at;
            Ctrl+F or / searches it
Hints       a note at the top right says what the next early step
            could be; H hides it, Esc → Options → Gameplay turns them off
Goals       Tab: "Current goals" (click to fold)
Units       Esc → Options... → Accessibility: metric (Celsius, kilograms, metres) or US
Bug report  F8 or Esc → Report a bug...: saved on this computer
            only, to share if you like
Options     Esc → Options...: graphics, sound, HUD size, text size;
            for wide screens the HUD width (keeps the corner panels
            nearer the middle) and whether the HUD grows on big screens
Co-op       Esc menu → Co-op...: host this game, or join one by
            address (port 7777); the host saves for everyone
Emotes      hold B, point at a gesture (wave, come here, yes, no...)
            and let go, or press its number; others see you do it
Chat        T (in co-op) opens the chat line: Enter sends to everyone,
            Esc closes; Page Up/Down or the wheel scroll back while it's
            open. /mute Name hides a player's lines on your screen
Debug       F6 debug menu (items, test kit, time, saves)
            F3 performance   F2 graphics   Shift+T +1 hour
            F5 save   F9 load last save   F10 benchmark

Digging is two steps: loosen or break the ground, then scoop it up.
Tools wear out with use; better quality lasts longer.
## Crafting
Craft       right mouse with material (stick, knapping stone, raw timber, stalks,
            bark, axe head) lays it on a rock, stump, log or the ground;
            E on it: pick what to make from the list by the crosshair;
            knap/carve it where it lies: R turns the outline, right
            mouse moves it, left mouse strikes the aimed cell off
            Assembly: hold left mouse on it, one step after another;
            where it shows gold marks, sweep along them
Repair      right mouse with a worn stone tool or digging stick lays it
            down; hold left mouse on it to re-edge (a bit worse each time)
Resin       hold left mouse on a spruce with a sharp flake to scrape
            resin; warm it with wood ash beside a fire into pitch, an
            optional glue step when hafting that raises quality
Birch sap   right mouse a carved sap spout onto a birch (with an awl
            or flake carried), then a container: sap fills it; boil
            it down in a pot on the fire into birch syrup

Felling: notch the side it should fall toward, then back-cut opposite.
Logs: hold left mouse with an axe to cut raw timber. Birch: peel bark with a flake.
## Wood and drying
Firewood    drop raw timber (Q) and hold left mouse on it with an axe
            to split it; an axe or sharp flake on firewood or a stick
            makes kindling (and scraps: dry scraps are tinder)
Woodpile    right mouse with firewood starts one; stack any wood on it.
            Shift+right mouse stacks as much of what you hold as fits.
            Wood dries only in a woodpile; E takes a piece, or with
            several kinds on it opens a list to pick which wood to take
Rack        right mouse with a drying rack sets it up; hang birch bark
            on it to dry (bark dries only on a rack); E takes it back
Harden      right mouse a digging stick onto embers to fire-harden its
            point; E takes it off after about 10 minutes, before it chars
Beams       right mouse with a hewn beam where it starts, then where it
            ends: a preview follows your aim, and one beam per metre
            comes out of your inventory. End it higher up (or use a
            rafter) for a rafter; C fixes the pitch
Panels      wall panels, doors and shutters face away from you; C puts
            them across the middle of the block or flush on its far side
Cords       right mouse cordage on a beam hangs a cord; hang fish or
            meat on it. In a smokehouse (a room with a firebox and a
            chimney block opposite) it smokes fastest
Torches     right mouse a torch onto a burning fire to light it; hold it
            or put it in the off-hand (F) to see by. C snuffs it and keeps
            the rest; right mouse on the ground pushes it in. Under water
            it goes out. A lit one lights laid tinder
Lamps       set a fat lamp down, right mouse tallow, fat or beeswax onto
            it, then light it from a fire or a torch: small, steady light
Laying      Shift+right mouse lays dual-use building material such as clay
            or rubble down to craft with instead of placing it as a block or cell.

Green wood seasons in 2 days; nettle rets lying on the ground for 1.
## Fire, water and food
Fire        right mouse with a tinder bundle lays a fire on the ground;
            add kindling (sticks or split kindling) and firewood or
            raw timber (fuel) the same way,
            then hold left mouse on it with a fire drill to light it
Cook        right mouse with raw food at a lit fire; E takes it off
Eat         right mouse with food selected (at a fire it cooks instead)
Drink       hold E while looking at water
Container   right mouse with a bark water container: at water it fills,
            anywhere else you drink a sip from it
Boil        right mouse a filled bark container onto embers, then raw
            food into it; E takes the boiled food, then the pot
Stones      right mouse a hammerstone or chert onto a fire to heat it;
            set a filled bark tub down, add raw food, then with tongs
            hold left mouse on the fire and then on the tub to move
            hot stones across until it boils

Fire: only dry wood (seasoned, or from dead fallen logs) catches from tinder.
## Hunting, traps and storage
Strike      left mouse on an animal in reach: a club, throwing stick
            or spear hits hardest; anything else, or bare hands, less.
            A near miss on a moving animal still lands
Thrust      left mouse with a spear, leister or harpoon: jab where
            you look, further than a club reaches; a thrust at a
            sprint hits harder but takes longer to recover from
Throw       right mouse with a throwing stick or spear: hold to
            keep it drawn back, let go to throw (pick it up again)
Shoot       right mouse with a bow or spear-thrower; carry arrows or
            darts. The bow needs the off-hand empty
Butcher     hold left mouse on a carcass with a flake, knife, scraper
            or hand axe: skin, gut, joint
Traps       right mouse a snare, deadfall or pit cover onto the ground,
            a fish trap, net or gorge line onto water; E takes the catch
Bees        right mouse a smouldering ember onto a bee tree or hive to
            calm the bees, then E for a honeycomb
Storage     aim at clear ground and press Tab → Set it down on your
            worn basket; or hold a box/basket and right-click the ground.
            Pull or cut tall grass first. Q drops it as an item, not storage.
            E opens it, right mouse puts the held stack in
Weave       woven where it lies: left mouse passes the weft over the
            aimed crossing, right mouse under (gold bar: over, blue: under)
Coil pot    built where the clay lies: aim beside it at the next coil's
            height, as far out as the gold outline; left mouse lays the
            coil, right mouse smooths it into the one below
## Staying alive
Sleep       Z to lie down (and Z to get up); time runs x10 asleep.
            Leaf litter (E under oaks and birches) or a woven mat
            laid down makes a bed; E on it lies you down to sleep
Swim        Space rises, Ctrl sinks; hold your breath under water

Survival: keep warm, dry, watered, fed and rested (top left). Nights are
near freezing; wading soaks you and wet clothes chill you fast.
A meter that is fine fades back; one that has reached a stage lights up.
The badges under the meters say what is acting on you now: losing heat,
a fire's warmth, a heavy load, a nutrient running low. Tab spells out
what each one means and what to do about it."""

const PANEL_BG := UiStyle.LEATHER
const TIPS_W := 340.0
const MAX_TIPS := 4          # tips shown at once; a new one pushes out the oldest

var _root: Control
var _clock: Label
var _target_box: PanelContainer
var _target: Label
var _target_sub: Label
var _heat: HeatGauge
var _actions: VBoxContainer
var _actions_key := ""
var _target_title := ""
## Drop the crosshair box lower, clear of a piece being knapped or carved
## under the crosshair (main sets it while one is aimed at).
var target_low := false
## Set it just above the hotbar instead: a piece worked by hand moves is as
## big as the view's middle (HandMoveHints).
var target_bottom := false
var _hint_row: HBoxContainer
var _hint_key: Label   # "H hides", gone while a start step shows
var _step_card: StepCard        # the start step (StartTips), above the hint
var _hint: Label
var _tips_box: PanelContainer   # top right: the next-step hint and help tips
var _tips_list: VBoxContainer
var _tips: Array = []           # [label, seconds left, text]
var _progress: ProgressBar
var _bottom: HBoxContainer
var _hotbar: HBoxContainer
var _slots: Array[ItemSlot] = []
var _held: Label
var _held_use: Label
var _held_time := 0.0
var _held_key := ""
var _basket_slot: ItemSlot
var _offhand_slot: ItemSlot
var _belt_box: VBoxContainer
var _belt_slots: Array[ItemSlot] = []
var _minimap: PanelContainer
var _minimap_canvas: MapCanvas
var _minimap_label: Label
var _basket_label: Label
var _load_label: Label
var _load_bar: ProgressBar
var _load_fill: StyleBoxFlat
var _msg_box: VBoxContainer
## The text chat's corner (ChatBox): x = the HUD's left edge, y = its bottom
## line, w = the room beside the hotbar; set each frame. chat_height is what
## the chat box takes there now, and lifts the messages above it.
var chat_rect := Rect2()
var chat_height := 0.0
var _perf: Label
var _help: PanelContainer
var _pause: PanelContainer
var _world_pause_btn: Button
var _world_pause_note: Label
var pin_box: HudPin   # the pinned tech tree project, bottom right
var _messages: Array = []    # [Label, time_left]
var _air: Label
var _shelter: Label   # structure class where the player stands (Shelters)
var _clock_panel: PanelContainer
var _vitals_panel: PanelContainer
var _vitals_box: VBoxContainer
var _vital_rows := {}        # key -> [ProgressBar, Label, Label (the same reading), row]
var _diet: Label
var _status_box: HFlowContainer
var _status_key := ""
var _day_bar: DayBar
var _help_label: Label
var _help_page := -1         # -1 = closed
var _sleep_shade: ColorRect
var _sleep_label: Label
var _paused := false
var _captions: Label   # sound captions (GameSettings accessibility)
var options: OptionsPanel
var bug_report: BugReportPanel
var death: DeathScreen   # shown when the local player dies (main._on_died)


func _ready() -> void:
	UiStyle.apply(get_tree().root)
	UiStyle.apply_layer(self)
	UiScale.apply(get_tree().root)
	TextSize.watch(get_tree())


func _init() -> void:
	name = "HUD"
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var cross := Crosshair.new()
	cross.set_anchors_preset(Control.PRESET_CENTER)
	_root.add_child(cross)
	_build_clock()
	_build_vitals()
	_build_target()
	_build_tips()
	_build_hotbar()
	_build_messages()
	_build_minimap()
	pin_box = HudPin.new()
	_root.add_child(pin_box)
	_perf = _label(_root, 13)
	_perf.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_perf.position = Vector2(-420, 12)
	_perf.size = Vector2(404, 400)
	_perf.visible = false
	_captions = _label(_root, 13)
	_captions.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_captions.visible = false
	_build_help()
	_world_pause_note = _label(_root, 22)
	ShotPrivacy.mark(_world_pause_note)   # names who paused
	_world_pause_note.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_world_pause_note.position = Vector2(-260, 90)
	_world_pause_note.custom_minimum_size = Vector2(520, 0)
	_world_pause_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_world_pause_note.visible = false
	_build_pause()
	death = DeathScreen.new()
	_root.add_child(death)


# --- building ---------------------------------------------------------------

static func panel_style(bg := PANEL_BG) -> StyleBox:
	return UiStyle.leather(bg)


func _label(parent: Control, size: int, outline := true) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	if outline:
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _panel(parent: Control) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", panel_style())
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p


func _build_clock() -> void:
	var p := _panel(_root)
	p.position = Vector2(14, 12)
	_clock_panel = p
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	p.add_child(box)
	_clock = _label(box, 17, false)
	_clock.add_theme_font_override("font", UiStyle.heading_font())
	_day_bar = DayBar.new()
	box.add_child(_day_bar)
	_air = _label(box, 13, false)
	_shelter = _label(box, 13, false)
	KeyBinds.tooltip(_shelter, "How sheltered you are here (Tab shows what would make it better)")
	var hint := _label(box, 12, false)
	KeyBinds.label(hint, "F1 controls   Tab inventory   G field guide")
	hint.modulate = Color(1, 1, 1, 0.6)


## Survival meters, top left under the clock: a bar and the current stage
## for each, so every hidden number has a visible reading.
func _build_vitals() -> void:
	var p := _panel(_root)
	p.position = Vector2(14, 86)
	_vitals_panel = p
	_vitals_box = VBoxContainer.new()
	_vitals_box.add_theme_constant_override("separation", 2)
	p.add_child(_vitals_box)
	for key in ["Health", "Body", "Water", "Food", "Exhaustion", "Clothes", "Breath"]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_vitals_box.add_child(row)
		var ic := TextureRect.new()
		ic.texture = UiStyle.icon(str(UiStyle.METER_ART.get(key, "")))
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.custom_minimum_size = Vector2(14, 14)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(ic)
		var name_l := _label(row, 12, false)
		name_l.text = key
		name_l.custom_minimum_size = Vector2(52, 0)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(90, 9)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.max_value = 1.0
		bar.show_percentage = false
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# Block's art: each meter has its own fill; its stage colour goes
		# on the reading beside it (green fine, amber started, red hard).
		bar.custom_minimum_size = Vector2(90, 10)
		bar.add_theme_stylebox_override("fill", UiStyle.meter_fill(key))
		bar.add_theme_stylebox_override("background", UiStyle.meter_track())
		row.add_child(bar)
		var val := _label(row, 12, false)
		_vital_rows[key] = [bar, val, val, row]
		row.visible = key != "Breath"   # Breath shows only while it's short
	_diet = _label(_vitals_box, 11, false)
	_diet.modulate = Color(1, 1, 1, 0.75)
	# Status badges: what is acting on you now (HudStatus).
	_status_box = HFlowContainer.new()
	_status_box.add_theme_constant_override("h_separation", 4)
	_status_box.add_theme_constant_override("v_separation", 3)
	_status_box.custom_minimum_size = Vector2(250, 0)
	_status_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vitals_box.add_child(_status_box)
	_sleep_shade = ColorRect.new()
	_sleep_shade.color = Color(0, 0, 0.02, 0.82)
	_sleep_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sleep_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sleep_shade.visible = false
	_root.add_child(_sleep_shade)
	_sleep_label = _label(_sleep_shade, 22)
	_sleep_label.set_anchors_preset(Control.PRESET_CENTER)
	_sleep_label.position = Vector2(-260, -40)
	_sleep_label.custom_minimum_size = Vector2(520, 0)
	_sleep_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sleep_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _build_target() -> void:
	_target_box = _panel(_root)
	_target_box.custom_minimum_size = Vector2(380, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	_target_box.add_child(box)
	_target = _label(box, 15, false)
	_target.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_target_sub = _label(box, 12, false)
	_target_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_target_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_target_sub.custom_minimum_size = Vector2(360, 0)
	_target_sub.modulate = Color(1, 1, 1, 0.75)
	_heat = HeatGauge.new()
	box.add_child(_heat)
	_actions = VBoxContainer.new()
	_actions.add_theme_constant_override("separation", 3)
	_actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_actions)
	_progress = ProgressBar.new()
	_progress.custom_minimum_size = Vector2(360, 8)
	_progress.max_value = 1.0
	_progress.show_percentage = false
	_progress.custom_minimum_size = Vector2(360, 10)
	_progress.add_theme_stylebox_override("fill", UiStyle.meter_fill("Food"))   # the gold fill
	_progress.add_theme_stylebox_override("background", UiStyle.meter_track())
	box.add_child(_progress)
	_target_box.visible = false


## The tips box, top right (asked for by Block): the next-step hint
## (ProgressHints) and help tips (`tip`), kept off the crosshair.
func _build_tips() -> void:
	_tips_box = _panel(_root)
	_tips_box.custom_minimum_size = Vector2(TIPS_W, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tips_box.add_child(box)
	# The start step (StartTips), first: it stays until done or skipped.
	_step_card = StepCard.new(TIPS_W - 20)
	box.add_child(_step_card)
	_hint_row = HBoxContainer.new()
	_hint_row.add_theme_constant_override("separation", 8)
	_hint_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_hint_row)
	_hint = _label(_hint_row, 13, false)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size = Vector2(TIPS_W - 80, 0)
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.add_theme_color_override("font_color", Color(0.86, 0.8, 0.62))
	_hint_key = _label(_hint_row, 11, false)
	KeyBinds.label(_hint_key, "H hides")
	_hint_key.modulate = Color(1, 1, 1, 0.45)
	_hint_row.visible = false
	_tips_list = VBoxContainer.new()
	_tips_list.add_theme_constant_override("separation", 6)
	_tips_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_tips_list)
	_tips_list.visible = false
	_tips_box.visible = false


func _build_hotbar() -> void:
	var bottom := HBoxContainer.new()
	_bottom = bottom
	bottom.add_theme_constant_override("separation", 14)
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	_root.add_child(bottom)
	# Basket (left of the hotbar).
	var bk := VBoxContainer.new()
	bk.add_theme_constant_override("separation", 2)
	bk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(bk)
	_basket_slot = ItemSlot.new().setup("back:0", false)
	bk.add_child(_basket_slot)
	_basket_label = _label(bk, 11)
	_basket_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Hotbar.
	var mid := VBoxContainer.new()
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_theme_constant_override("separation", 4)
	bottom.add_child(mid)
	_held = _label(mid, 15)
	_held.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_held_use = _label(mid, 12)
	_held_use.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_held_use.modulate = Color(1, 1, 1, 0.75)
	_hotbar = HBoxContainer.new()
	_hotbar.add_theme_constant_override("separation", 4)
	_hotbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(_hotbar)
	# Off-hand (right of the hotbar; F swaps it with the held item).
	var oh := VBoxContainer.new()
	oh.add_theme_constant_override("separation", 2)
	oh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	oh.alignment = BoxContainer.ALIGNMENT_END
	bottom.add_child(oh)
	_offhand_slot = ItemSlot.new().setup("offhand:0", false, "F")
	oh.add_child(_offhand_slot)
	var oh_label := _label(oh, 11)
	oh_label.text = "Off-hand"
	oh_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Belt hang points (X draws the next one), shown only with a belt on.
	_belt_box = VBoxContainer.new()
	_belt_box.add_theme_constant_override("separation", 2)
	_belt_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_belt_box.alignment = BoxContainer.ALIGNMENT_END
	bottom.add_child(_belt_box)
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 2)
	brow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_belt_box.add_child(brow)
	for i in 3:
		var bs := ItemSlot.new().setup("belt:%d" % i, false, "X" if i == 0 else "")
		brow.add_child(bs)
		_belt_slots.append(bs)
	var b_label := _label(_belt_box, 11)
	b_label.text = "Belt"
	b_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_belt_box.visible = false
	# Load (right of the hotbar).
	var ld := VBoxContainer.new()
	ld.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ld.alignment = BoxContainer.ALIGNMENT_END
	ld.custom_minimum_size = Vector2(130, 0)
	bottom.add_child(ld)
	_load_label = _label(ld, 12)
	_load_bar = ProgressBar.new()
	_load_bar.custom_minimum_size = Vector2(130, 10)
	_load_bar.show_percentage = false
	_load_bar.max_value = 1.0
	_load_fill = StyleBoxFlat.new()
	_load_fill.set_corner_radius_all(3)
	_load_bar.add_theme_stylebox_override("fill", _load_fill)
	_load_bar.add_theme_stylebox_override("background", UiStyle.meter_track())
	ld.add_child(_load_bar)


func _build_messages() -> void:
	_msg_box = VBoxContainer.new()
	_msg_box.custom_minimum_size = Vector2(520, 0)
	_msg_box.alignment = BoxContainer.ALIGNMENT_END
	_msg_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_msg_box)
	ShotPrivacy.mark(_msg_box)   # left out of bug report screenshots


## The minimap, top right: a live map in the map slot (Maps).
func _build_minimap() -> void:
	_minimap = _panel(_root)
	_minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_minimap.position = Vector2(-236, 12)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	_minimap.add_child(box)
	_minimap_canvas = MapCanvas.new()
	_minimap_canvas.custom_minimum_size = Vector2(210, 210)
	_minimap_canvas.names = false
	_minimap_canvas.pixel = MapCanvas.look_pixel(true)
	_minimap_canvas.follow_m = float(Maps.settings().get("minimap_m", 256.0))   # about 256 m round you (Block, question 2801)
	box.add_child(_minimap_canvas)
	_minimap_label = _label(box, 11, false)
	_minimap_label.modulate = Color(1, 1, 1, 0.7)
	_minimap.visible = false


## Show the map slot's map ({} hides the minimap).
func set_minimap(v: Dictionary) -> void:
	_minimap.visible = not v.is_empty()
	if v.is_empty():
		return
	if v != _minimap_canvas.view:   # redraw the map only when what it shows changed
		_minimap_canvas.show_view(v)
	var nm := str(v.get("name", ""))
	_minimap_label.text = "%s%s  ·  %s to open" % [nm + "  ·  " if nm != "" else "", Units.length(float(v["side"]), 0), KeyBinds.shown("map")]


func minimap_visible() -> bool:
	return _minimap.visible


func _build_help() -> void:
	_help = _panel(_root)
	_help.add_theme_stylebox_override("panel", panel_style(Color(0.05, 0.05, 0.04, 0.85)))
	_help.set_anchors_preset(Control.PRESET_CENTER)
	_help.position = Vector2(-300, -230)
	_help_label = _label(_help, 14, false)
	_help.visible = false


func _build_pause() -> void:
	_pause = PanelContainer.new()
	MenuSkin.dress(_pause, Color(0.05, 0.05, 0.04, 0.9))
	_pause.set_anchors_preset(Control.PRESET_CENTER)
	_pause.custom_minimum_size = Vector2(290, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_pause.add_child(box)
	box.add_child(UiStyle.title("Paused"))
	# Main menu and Quit game save first (main._leave_game).
	for pair in [["Resume", resume_pressed, "resume"], ["Co-op...", coop_pressed, "coop"], ["Save (F5)", save_pressed, "save"],
			["Load last save (F9)", load_pressed, "reload"], ["Main menu", menu_pressed, "home"], ["Quit game", quit_pressed, "quit"]]:
		var b := Button.new()
		b.text = pair[0]
		b.pressed.connect(pair[1].emit)
		UiStyle.menu_button(b, pair[2])
		box.add_child(b)
		if pair[0] == "Co-op...":
			# Host only, while hosting (Block, question 88).
			_world_pause_btn = Button.new()
			_world_pause_btn.text = "Pause for everyone"
			_world_pause_btn.pressed.connect(world_pause_pressed.emit)
			_world_pause_btn.visible = false
			UiStyle.menu_button(_world_pause_btn, "coop")
			box.add_child(_world_pause_btn)
		if pair[0] == "Resume":
			# Graphics, sound, accessibility (units, HUD size) and gameplay
			# options, kept in user://settings.cfg (GameSettings).
			var ob := Button.new()
			ob.text = "Options..."
			ob.pressed.connect(open_options)
			UiStyle.menu_button(ob, "options")
			box.add_child(ob)
			# Esc → Report a bug... (F8 too; Block, 2026-12-23): saved on
			# this PC only (BugReport).
			var bb := Button.new()
			bb.text = "Report a bug..."
			bb.pressed.connect(open_bug_report)
			UiStyle.menu_button(bb, "bug")
			box.add_child(bb)
	_pause.visible = false
	_root.add_child(_pause)
	options = OptionsPanel.new()
	options.closed.connect(func():
		_pause.visible = _paused
		_center_pause())   # the menu look may have changed its size
	_root.add_child(options)
	bug_report = BugReportPanel.new()
	bug_report.closed.connect(func():
		_pause.visible = _paused
		_center_pause())   # the menu look may have changed its size
	_root.add_child(bug_report)


## The pinned project sits in the bottom right corner, above the hotbar row in
## a window too narrow for both; the sound captions keep above it.
func _place_pin(vs: Vector2, right: float) -> void:
	if not pin_box.visible:
		return
	pin_box.size = pin_box.get_combined_minimum_size()
	var at := Vector2(right - pin_box.size.x - 14.0, vs.y - pin_box.size.y - 12.0)
	if at.x < _bottom.position.x + _bottom.size.x + 16.0:
		at.y = _bottom.position.y - pin_box.size.y - 16.0
	pin_box.position = at
	_captions.position.y = minf(_captions.position.y, at.y - _captions.size.y - 8.0)


# --- per frame ---------------------------------------------------------------

func _process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_step(delta)
	FrameTimes.add("HUD (hud.gd)", t0)   # F10 report: where frame time goes


func _process_step(delta: float) -> void:
	var i := 0
	while i < _messages.size():
		_messages[i][1] -= delta
		var l: Label = _messages[i][0]
		if _messages[i][1] <= 0.0:
			l.queue_free()
			_messages.remove_at(i)
		else:
			l.modulate.a = clampf(_messages[i][1] / 0.6, 0.0, 1.0)
			i += 1
	var vs := _root.get_viewport_rect().size
	# HUD width: the edge panels keep inside a centred box on wide screens.
	var inset := GameSettings.hud_inset(vs)
	var left := 14.0 + inset
	var right := vs.x - inset
	_clock_panel.position.x = left
	_minimap.position.x = right - _minimap.size.x - 12.0
	_perf.position.x = right - 420.0
	_bottom.size = _bottom.get_combined_minimum_size()
	_bottom.position = Vector2(roundf((vs.x - _bottom.size.x) * 0.5), vs.y - _bottom.size.y - 12.0)
	_target_box.size = _target_box.get_combined_minimum_size()
	var drop := vs.y * 0.5 if target_bottom else (34.0 if not target_low else vs.y * 0.17)   # kept above the hotbar below
	_target_box.position = Vector2(roundf((vs.x - _target_box.size.x) * 0.5), roundf(minf(vs.y * 0.5 + drop, vs.y - _target_box.size.y - _bottom.size.y - 16.0)))
	_clock_panel.size = _clock_panel.get_combined_minimum_size()
	_vitals_panel.position = Vector2(left, _clock_panel.position.y + _clock_panel.size.y + 6.0)
	_msg_box.size = _msg_box.get_combined_minimum_size()
	chat_rect = Rect2(left, vs.y - 12.0, _bottom.position.x - left - 16.0, 0.0)
	var msg_floor := _bottom.position.y - 16.0
	if chat_height > 0.0:
		msg_floor = minf(msg_floor, vs.y - 12.0 - chat_height - 10.0)
	_msg_box.position = Vector2(left, msg_floor - _msg_box.size.y)
	if target_bottom and _msg_box.size.y > 8.0:
		_target_box.position.x = maxf(_target_box.position.x, left + _msg_box.size.x + 8.0)   # a small window: beside the messages, off the piece
	_step_tips(delta)
	_tips_box.size = _tips_box.get_combined_minimum_size()
	var tips_y := 12.0
	if _minimap.visible:
		tips_y = _minimap.position.y + _minimap.size.y + 6.0
	if _perf.visible:
		# Below the F3 overlay, which shares the top right (the Stone Age playtest, 2026-12-24).
		tips_y = maxf(tips_y, perf_bottom() + 6.0)
	_tips_box.position = Vector2(right - _tips_box.size.x - 14.0, tips_y)
	_captions.size = _captions.get_combined_minimum_size()
	_captions.position = Vector2(right - _captions.size.x - 14.0, _bottom.position.y - _captions.size.y - 16.0)
	_place_pin(vs, right)
	# The held item stays readable; it brightens for a moment when it changes.
	_held_time = maxf(0.0, _held_time - delta)
	# The held item's name and use show when it changes, then fade out (the
	# selected slot stays highlighted).
	_held.modulate.a = clampf(_held_time / 0.8, 0.0, 1.0)
	_held_use.modulate.a = 0.75 * _held.modulate.a


func _step_tips(delta: float) -> void:
	var i := 0
	while i < _tips.size():
		_tips[i][1] -= delta
		var l: Label = _tips[i][0]
		if _tips[i][1] <= 0.0:
			l.queue_free()
			_tips.remove_at(i)
		else:
			l.modulate.a = clampf(_tips[i][1] / 0.6, 0.0, 1.0)
			i += 1
	_tips_list.visible = not _tips.is_empty()
	_tips_box.visible = _hint_row.visible or _step_card.visible or _tips_list.visible


func message(text: String, seconds := 4.0) -> void:
	if text == "":
		return
	text = PadPrompts.words(text)
	seconds *= GameSettings.message_mult()
	# The same message again while it is still showing stacks ("x3").
	if not _messages.is_empty() and _messages[-1][2] == text:
		var last: Array = _messages[-1]
		last[3] = int(last[3]) + 1
		last[1] = maxf(float(last[1]), seconds)
		(last[0] as Label).text = "%s  x%d" % [text, int(last[3])]
		return
	var l := _label(_msg_box, 14, false)
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(520, 0)
	l.add_theme_stylebox_override("normal", UiStyle.chip(0.85))
	_messages.append([l, seconds, text, 1])
	while _messages.size() > 5:
		(_messages[0][0] as Label).queue_free()
		_messages.remove_at(0)


## The character's own remark (inspect thoughts): a message in a warmer,
## quieter style so it reads as a thought, not a system line.
func thought(text: String) -> void:
	if text == "":
		return
	message(text, 7.0)
	if not _messages.is_empty() and _messages[-1][2] == text:
		var l: Label = _messages[-1][0]
		l.add_theme_color_override("font_color", Color(0.93, 0.86, 0.68))


func message_count() -> int:
	return _messages.size()


## F1 steps through the help pages, then closes.
func toggle_help() -> void:
	var pages := help_pages(PadPrompts.active())   # a pad in use: its page first
	_help_page += 1
	if _help_page >= pages.size():
		_help_page = -1
	_help.visible = _help_page >= 0
	if _help.visible:
		var pg: Array = pages[_help_page].duplicate()
		if _help_page < HELP.count("## "):
			pg[1] = KeyBinds.words(pg[1])   # the keys the player put them on
		_help_label.text = "%s   (page %d of %d, F1 next)\n\n%s" % [str(pg[0]).to_upper(), _help_page + 1, pages.size(), pg[1]]
		_help.size = Vector2.ZERO


func help_page() -> int:
	return _help_page


## The F1 help split into pages: [[title, text], ...] at each "## " line, and
## the pad's buttons as pages of their own (PadHelp), first or last.
static func help_pages(pad_first := false) -> Array:
	var out := []
	for chunk in HELP.split("## ", false):
		var nl := chunk.find("\n")
		out.append([chunk.substr(0, nl).strip_edges(), chunk.substr(nl + 1).strip_edges()])
	var pad := PadHelp.pages()
	return pad + out if pad_first else out + pad


func toggle_perf() -> void:
	_perf.visible = not _perf.visible


func perf_visible() -> bool:
	return _perf.visible


## The bottom of the F3 overlay's text on screen (its label is sized larger).
func perf_bottom() -> float:
	return _perf.position.y + _perf.get_combined_minimum_size().y


func set_perf(text: String) -> void:
	_perf.text = text


func set_paused(p: bool) -> void:
	_paused = p
	_pause.visible = p
	_center_pause()
	if not p:
		options.visible = false
		bug_report.visible = false


## Keep the pause menu centred as its buttons come and go (the host's
## "Pause for everyone").
func _center_pause() -> void:
	var sz := _pause.get_combined_minimum_size()
	_pause.offset_left = -roundf(sz.x * 0.5)
	_pause.offset_right = roundf(sz.x * 0.5)
	_pause.offset_top = -roundf(sz.y * 0.5)
	_pause.offset_bottom = roundf(sz.y * 0.5)


## Esc → Options...: the options panel takes the pause menu's place.
func open_options() -> void:
	_pause.visible = false
	options.open()


func options_open() -> bool:
	return options.visible


## Esc → Report a bug... (or F8): the report panel takes the pause menu's
## place, after a screenshot of the game without the menu over it, and
## without names, chat or messages (ShotPrivacy; Block, 2026-12-25).
func open_bug_report() -> void:
	_pause.visible = false
	var img: Image = null
	if DisplayServer.get_name() != "headless" and is_inside_tree():
		var hidden := ShotPrivacy.hide_all(get_tree())
		await RenderingServer.frame_post_draw
		if not _paused:   # Esc was pressed again while the picture was taken
			ShotPrivacy.restore(hidden)
			return
		img = get_viewport().get_texture().get_image()
		ShotPrivacy.restore(hidden)
	bug_report.open(img)


func bug_report_open() -> bool:
	return bug_report.visible


## Sound captions (accessibility): what can be heard ("" hides them).
func set_captions(text: String) -> void:
	_captions.text = "Sounds: " + text if text != "" else ""
	_captions.visible = text != ""


func captions_text() -> String:
	return _captions.text if _captions.visible else ""


## Co-op: `hosting` shows the host's "Pause for everyone" button; `note` is
## the notice everyone sees while the host has the world paused.
func set_world_pause(hosting: bool, paused: bool, note: String) -> void:
	_world_pause_btn.visible = hosting
	_center_pause()
	_world_pause_btn.text = "Resume for everyone" if paused else "Pause for everyone"
	_world_pause_note.text = note
	_world_pause_note.visible = note != ""


func world_pause_note() -> String:
	return _world_pause_note.text if _world_pause_note.visible else ""


## Clock text, and the hour of day (0-24) for the day bar under it.
## Where the clock panel (with its day bar) is: the one-life badge sits
## beside it (OneLifeHud).
func clock_rect() -> Rect2:
	return Rect2(_clock_panel.position, _clock_panel.size)


## Hide the meters, hotbar and aim box while a player who is out of a
## one-life world watches (OneLifeHud, Spectator).
func set_play_parts_visible(on: bool) -> void:
	_vitals_panel.visible = on
	_bottom.visible = on
	if not on:
		_target_box.visible = false


func set_clock(text: String, hour := -1.0) -> void:
	_clock.text = text
	_day_bar.visible = hour >= 0.0
	if hour >= 0.0 and absf(hour - _day_bar.hour) > 0.01:
		_day_bar.hour = hour
		_day_bar.queue_redraw()


## Status badges under the meters (see HudStatus.badges).
func belt_slots_shown() -> int:
	var n := 0
	if _belt_box.visible:
		for bs in _belt_slots:
			if bs.visible:
				n += 1
	return n


func set_status(badges: Array) -> void:
	var key := str(badges)
	if key == _status_key:
		return
	_status_key = key
	for c in _status_box.get_children():
		c.queue_free()
	for b in badges:
		var chip := PanelContainer.new()
		# Hoverable for its tooltip whenever the mouse is free (Tab, Esc);
		# the Tab panel also spells every badge out (HudStatus.explained).
		chip.mouse_filter = Control.MOUSE_FILTER_PASS
		chip.add_theme_stylebox_override("panel", UiStyle.chip())
		var l := _label(chip, 11, false)
		l.text = str(b[0])
		l.add_theme_color_override("font_color", (b[1] as Color).lerp(Color.WHITE, 0.45))
		chip.tooltip_text = str(b[2])
		_status_box.add_child(chip)
	_status_box.visible = not badges.is_empty()


func status_count() -> int:
	return _status_box.get_child_count()


const GOOD := Color(0.45, 0.8, 0.45)
const WARN := Color(0.95, 0.75, 0.3)
const BAD := Color(0.9, 0.35, 0.25)


## One meter row. A meter at its normal stage fades back so the ones that
## matter stand out; the exact value always stays (Kyle, question 5).
func _vital(key: String, frac: float, text: String, col: Color, fine := false) -> void:
	var r: Array = _vital_rows[key]
	(r[0] as ProgressBar).value = clampf(frac, 0.0, 1.0)
	(r[2] as Label).text = text
	(r[2] as Label).add_theme_color_override("font_color", UiStyle.TEXT.lerp(col, 0.75))
	(r[3] as Control).modulate.a = 0.55 if fine else 1.0


func vital_faded(key: String) -> bool:
	return ((_vital_rows[key] as Array)[3] as Control).modulate.a < 0.99


## Colour for a stage: green when fine, amber when it has started, red once
## it holds you back hard (no sprinting).
static func _stage_color(st: Dictionary) -> Color:
	if st.is_empty():
		return GOOD
	return BAD if not bool(st.get("sprint", true)) else WARN


## Survival meters from the player's vitals and the air they feel.
func set_vitals(v: Dictionary, air_c: float, felt_c: float, warmth: Dictionary, worn: Variant = null) -> void:
	var b := Survival.cfg("body")
	var lo := float(b["fatal_below"])
	var hi := float(b["normal_c"])
	# Each warmth source shows as a status badge (HudStatus), so this line
	# keeps only the totals.
	var feel := "Air %s" % Units.temp(air_c, 0)
	if not warmth.is_empty():
		feel += ", feels %s" % Units.temp(felt_c, 0)
	feel += "   need %s" % Units.temp(Survival.comfort_c(v, worn), 0)
	_air.text = feel
	_vital("Health", Survival.health(v) / 100.0, "%d  %s" % [roundi(Survival.health(v)), Survival.health_name(v)],
		_stage_color(Survival.health_stage(v)), Survival.health_stage(v).is_empty())
	_vital("Body", (float(v["core"]) - lo) / (hi - lo), "%s  %s" % [Units.temp(float(v["core"]), 1), Survival.temp_name(v)],
		_stage_color(Survival.temp_stage(v)), Survival.temp_stage(v).is_empty())
	_vital("Water", float(v["water"]) / 100.0, "%d%%  %s" % [roundi(float(v["water"])), Survival.water_name(v)],
		_stage_color(Survival.water_stage(v)), Survival.water_stage(v).is_empty())
	var nu := Survival.cfg("nutrition")
	_vital("Food", float(v["kcal"]) / float(nu["max_kcal"]), "%d kcal  %s%s" % [roundi(float(v["kcal"])), Survival.food_name(v),
		"  (full)" if float(v["stomach"]) > float(nu["stomach_size"]) - 10.0 else ""], _stage_color(Survival.food_stage(v)),
		Survival.food_stage(v).is_empty())
	var fa := Survival.cfg("fatigue")
	# Exhaustion (Block, 2026-12-20: named so, not rest or tiredness): the bar
	# fills as it builds toward collapse.
	_vital("Exhaustion", float(v["awake"]) / float(fa["collapse_hours"]), "%.0f h awake  %s" % [float(v["awake"]), Survival.rest_name(v)],
		_stage_color(Survival.rest_stage(v)), Survival.rest_stage(v).is_empty() and not v.get("asleep", false))
	var ws := Survival.wet_stage(v)
	_vital("Clothes", 1.0 - float(v["wet"]) / 100.0, "%d%% wet  %s" % [roundi(float(v["wet"])), Survival.wet_name(v)], GOOD if ws.is_empty() else (Color(0.35, 0.6, 0.95)), ws.is_empty())
	var br := float(v.get("breath", 100.0))
	(_vital_rows["Breath"][3] as Control).visible = br < 99.5
	_vital("Breath", br / 100.0, "%d%%%s" % [roundi(br), "  drowning!" if br <= 0.0 else ""], GOOD if br > 30.0 else BAD)
	var groups: Dictionary = nu["groups"]
	var low := Survival.low_groups(v)
	var dl := PackedStringArray()
	for g in Survival.GROUPS:
		dl.append("%s %d%s" % [groups[g]["name"], roundi(float(v["groups"][g])), "!" if low.has(g) else ""])
	_diet.text = "Diet: " + "  ".join(dl)


## The structure class where the player stands (Shelters.evaluate result).
func set_structure(st: Dictionary) -> void:
	_shelter.text = "Here: %s" % st.get("name", "Open air")
	_shelter.modulate = Color(1, 1, 1, 0.6) if st.get("class", "none") == "none" else Color(1, 1, 1)


func structure_text() -> String:
	return _shelter.text


func set_sleeping(asleep: bool, text := "") -> void:
	_sleep_shade.visible = asleep
	_sleep_label.text = PadPrompts.words(text)


## Target box under the crosshair: what you look at (title), its state
## (detail) and what you can do with it: one row per action, [key, text,
## possible]. An impossible action is greyed and its text says why.
func set_target(title: String, detail := "", actions: Array = []) -> void:
	_target_title = title
	_target_box.visible = title != ""
	_target.visible = title != ""
	_target.text = title
	_target_sub.text = detail
	_target_sub.visible = detail != ""
	var key := str(actions) + str(PadPrompts.active()) + PadPrompts.style() + str(KeyBinds.stamp())   # pad pictures follow the pad, key badges a changed key
	if key == _actions_key:
		return
	_actions_key = key
	for c in _actions.get_children():
		_actions.remove_child(c)   # at once: counted with the new ones, they made the box jump up for a frame
		c.queue_free()
	for a in actions:
		_actions.add_child(_action_row(str(a[0]), str(a[1]), bool(a[2])))
	_actions.visible = not actions.is_empty()


## The heat of the metal being forged, in the target box ({} for none; Smithing.gauge_for).
func set_heat(gauge: Dictionary) -> void:
	_heat.show_heat(gauge)


## The next-step hint in the tips box, top right ("" hides it).
func set_hint(text: String) -> void:
	text = PadPrompts.words(text)   # keys named as the pad's buttons while it is in use
	_hint_row.visible = text != ""
	_hint.text = text
	_hint_key.visible = not _step_card.visible   # H skips the step while one shows
	_tips_box.visible = _hint_row.visible or _step_card.visible or not _tips.is_empty()


## The start step in the tips box, above the hint ("" hides it): it stays
## until its task is done or H skips it (StartTips; Block, 2026-12-25). `card`
## is its pictures and keys (StepNeeds.card), `more` the line for a player who
## is stuck (StepGuide).
func set_step(text: String, card: Dictionary = {}, number := 0, total := 0, more := "") -> void:
	if text != _step_card.text and text != "":
		PlaytestLog.event("tip", {"text": text})
	_step_card.show_step(text, card, number, total, more)
	_tips_box.visible = _hint_row.visible or _step_card.visible or not _tips.is_empty()


func step_text() -> String:
	return _step_card.text if _step_card.visible else ""


## A help tip in the tips box, top right, under the hint; it fades out after
## `seconds` (scaled by the message-time option). The same tip again while it
## still shows only keeps it longer.
func tip(text: String, seconds := 12.0) -> void:
	if text == "":
		return
	text = PadPrompts.words(text)
	seconds *= GameSettings.message_mult()
	for t in _tips:
		if t[2] == text:
			t[1] = maxf(float(t[1]), seconds)
			return
	PlaytestLog.event("tip", {"text": text})   # a new tip, not one kept longer (above)
	var l := _label(_tips_list, 13, false)
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(TIPS_W - 20, 0)
	_tips.append([l, seconds, text])
	while _tips.size() > MAX_TIPS:
		(_tips[0][0] as Label).queue_free()
		_tips.remove_at(0)
	_tips_list.visible = true
	_tips_box.visible = true


func tip_count() -> int:
	return _tips.size()


func hint_text() -> String:
	return _hint.text if _hint_row.visible else ""


## One prompt: a key badge ("E", "Hold left click", "Right-click") and what it does.
func _action_row(key: String, text: String, possible: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge := PanelContainer.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_theme_stylebox_override("panel", UiStyle.keycap(possible))
	badge.custom_minimum_size = Vector2(78, 0)
	var pad := PadPrompts.badge(key, 12, possible) if PadPrompts.active() else null
	if pad != null:   # a gamepad in use: its button pictures (PadPrompts)
		badge.add_child(pad)
		row.add_child(badge)
		var pl := _label(row, 13, false)
		pl.text = PadPrompts.words(text)
		pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pl.custom_minimum_size = Vector2(300, 0)
		if not possible:
			pl.modulate = Color(1, 1, 1, 0.5)
		return row
	var kl := _label(badge, 12, false)
	kl.text = UiStyle.key_words(KeyBinds.badge(key))
	kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kl.add_theme_color_override("font_color", Color(0.08, 0.07, 0.05) if possible else UiStyle.TEXT_DIM)
	row.add_child(badge)
	var tl := _label(row, 13, false)
	tl.text = KeyBinds.words(text)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tl.custom_minimum_size = Vector2(300, 0)
	if not possible:
		tl.modulate = Color(1, 1, 1, 0.5)
	return row


func set_progress(value: float) -> void:
	_progress.visible = value > 0.0 and value < 1.0
	_progress.value = value


## Hotbar, held-item caption and basket from the player's inventory.
func set_inventory(inv: Dictionary) -> void:
	var n := Inventory.hotbar_size(inv)
	while _slots.size() < n:
		var s := ItemSlot.new().setup("hotbar:%d" % _slots.size(), false, str(_slots.size() + 1))
		_hotbar.add_child(s)
		_slots.append(s)
	var sel := Inventory.selected(inv)
	for i in n:
		_slots[i].show_stack(inv["hotbar"][i], i == sel)
	var held = Inventory.held(inv)
	var key := "%d:%s" % [sel, "" if held == null else held["item"] + str(held.get("q", ""))]
	if key != _held_key:
		_held_key = key
		_held_time = 3.5
	_held.text = "Bare hands" if held == null else Inventory.label(held)
	_held_use.text = GuideBook.purpose("" if held == null else str(held["item"]), {} if held == null else held)
	_held_use.visible = _held_use.text != ""
	var back = inv["back"][0]
	_basket_slot.show_stack(back)
	_offhand_slot.show_stack(Inventory.get_slot(inv, "offhand:0"))
	var hangs := Belt.hangs(inv)
	_belt_box.visible = not hangs.is_empty()
	for i in _belt_slots.size():
		_belt_slots[i].visible = i < hangs.size()
		if i < hangs.size():
			_belt_slots[i].show_stack(hangs[i])
	_basket_label.text = "No basket" if back == null else "Basket %d/%d" % [Inventory.used_slots(back), (back["contents"] as Array).size()]


## Load meter: a bar for weight against the slow-down thresholds, with the
## exact weight and the heaviest load through Units (Block, Q2: bar with the
## number, like the other meters).
func set_load(kg: float, speed: float, sprint_ok: bool, heavy_kg: float) -> void:
	_load_bar.value = clampf(kg / maxf(1.0, heavy_kg), 0.0, 1.0)
	var fill := Color(0.4, 0.8, 0.4) if speed >= 0.999 else (Color(0.95, 0.75, 0.3) if sprint_ok else Color(0.9, 0.35, 0.25))
	if _load_fill.bg_color != fill:   # a stylebox change redraws the bar: only when it changes
		_load_fill.bg_color = fill
	_load_label.text = load_text(kg, speed, sprint_ok, heavy_kg)


## "Load 12.4 kg / 30 kg  (light)": the exact weight carried, the weight at
## which you are slowest, and what the load does to you.
static func load_text(kg: float, speed: float, sprint_ok: bool, heavy_kg: float) -> String:
	var state := "light" if speed >= 0.999 else ("slowed to %s speed" % Percent.of(speed))
	if not sprint_ok:
		state += ", no sprint"
	return "Load %s / %s  (%s)" % [Units.mass(kg, 1), Units.mass(heavy_kg, 0), state]


class Crosshair extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := Color(1, 1, 1, 0.85)
		var o := Color(0, 0, 0, 0.6)
		for v in [[Vector2(-7, 0), Vector2(-2, 0)], [Vector2(2, 0), Vector2(7, 0)], [Vector2(0, -7), Vector2(0, -2)], [Vector2(0, 2), Vector2(0, 7)]]:
			draw_line(v[0], v[1], o, 3.0)
			draw_line(v[0], v[1], c, 1.5)


## A strip for the time of day under the clock: night, dawn, day and dusk
## shading with a marker at the current hour.
class DayBar extends Control:
	var hour := 12.0

	func _init() -> void:
		custom_minimum_size = Vector2(150, 6)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var n := 48
		for i in n:
			var h := 24.0 * (float(i) + 0.5) / float(n)
			var light := GameClock.daylight_at(h)
			var col := Color(0.12, 0.14, 0.28).lerp(Color(0.95, 0.85, 0.5), light)
			draw_rect(Rect2(w * float(i) / float(n), 1, w / float(n) + 0.5, size.y - 2), Color(col, 0.8))
		var x := w * fposmod(hour, 24.0) / 24.0
		draw_rect(Rect2(x - 1.5, 0, 3, size.y), Color.WHITE)
