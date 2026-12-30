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
signal cheats_toggled(on: bool)   # Esc → Allow debug / cheats (Cheats)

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
            N shows or hides your block coordinates;
            Shift+R touches up a worn stone or bark map
Inventory   Tab: drag to move, Ctrl+drag moves one,
            Shift+click sends hotbar <-> basket, right-click splits
Guide       G: field guide (recipes, materials, how things work),
            opened on the page for what you're looking at;
            Ctrl+F or / searches it
Hints       warnings and new-thing tips pop up on a card; H hides
            one, Esc → Options → Gameplay turns them off
Goals       G: your journal lists what to try next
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
            where it shows gold marks, sweep along them. At a step you
            may leave out it asks: right mouse does it, hold left skips it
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
Laying      Shift+right mouse lays material that has another use (clay,
            rubble, beams, slabs, a copper spear) down to craft with
            instead of placing or throwing it, in tall grass too.

Green wood seasons in 2 days; nettle rets lying on the ground for 1.
## Fire, water and food
Fire        right mouse with a tinder bundle lays a fire on the ground;
            add kindling (sticks or split kindling) and firewood or
            raw timber (fuel) the same way,
            then hold left mouse on it with a fire drill to light it
Cook        right mouse with raw food at a lit fire; E takes it off
Eat         hold right mouse with food selected (a quick click lays it down,
            or puts it on the fire or in the basket you aim at)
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
Shoot       right mouse with a bow, spear-thrower or sling: hold
            to draw, let go to loose; carry arrows, darts or
            stones. The bow needs the off-hand empty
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
const TIPS_W := 260.0        # the step and tip card, bottom right (Block, 2026-12-28)
const TIP_QUEUE := 4         # one tip shows; this many may wait, oldest dropped
const TIP_S := 6.0           # how long one tip shows at most
const MSG_W := 340.0         # a message wraps past this
const MAX_MESSAGES := 3
const ACTION_W := 300.0      # an action's words wrap past this
const WORK_BAR := Vector2(100, 6)
const HOVER_S := 0.07        # a new target waits this long before fading in
const FADE_S := 0.12
const SLIDE := 4.0

var _root: Control
var _target_box: PanelContainer
var _target: Label
var _target_sub: Label
var _heat: HeatGauge
var _actions: VBoxContainer
var _actions_key := ""
var _target_title := ""
var _target_kind := ""       # the title without its numbers: a new one fades in
var _target_age := 0.0
var _more: Label             # "hold Shift for more", while something is left out
var _digits := RegEx.create_from_string("[0-9]+")
var _tips_age := 0.0
var _gains: HudGains         # pickups, over the messages
var _thought: HudThought     # the character's thoughts, above the hotbar
## Drop the crosshair box lower, clear of a piece being knapped or carved
## under the crosshair (main sets it while one is aimed at).
var target_low := false
## Set it just above the hotbar instead: a piece worked by hand moves is as
## big as the view's middle (HandMoveHints).
var target_bottom := false
## A piece on the ground or in the hands is being looked at or worked (main
## sets it): its box sits just above the craft key strip.
var craft_box := false
var _strip: CraftKeyStrip   # the craft keys, above the item boxes
var _strip_rows: Array = [] # the target box's craft keys (CraftKeys)
var _join_cue := ""         # "R joins these", while no box is up (JoinCue)
var _hint_row: HBoxContainer
var _hint_key: Label   # "H hides", gone while a start step shows
var _step_card: StepCard        # the start step (StartTips), above the hint
var _hint: Label
var _tips_box: PanelContainer   # top right: the next-step hint and help tips
var _tips_list: VBoxContainer
var _tips: Array = []           # [label, seconds left, text]; only the first shows
var _progress: ProgressBar
var _progress_mark: ColorRect
var _bottom: HBoxContainer
var _bottom_fit := HudBottom.new()
var _row := Rect2()   # where the hotbar row is drawn (`HudBottom`)
var _hotbar: HBoxContainer
var _slots: Array[ItemSlot] = []
var _held: Label
var _held_use: Label
var _held_box: PanelContainer   # the message about what you hold, above the item boxes
var _held_time := 0.0
var _held_key := ""
var _basket_slot: ItemSlot
var _offhand_slot: ItemSlot
var _belt_box: VBoxContainer
var _belt_slots: Array[ItemSlot] = []
var _minimap: HudMinimap
var _basket_label: Label
var _load_label: Label
var _load_row: HBoxContainer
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
var _messages: Array = []    # [Label, time_left, text, times, age]
var _cheats_box: CheckButton
var pin_box: HudPin   # the pinned tech tree project, bottom right
var _clock_panel: HudDateBox   # the date and time box, bottom left
var _vitals_panel: HudMeters   # the meters, top left
var _hotbar_plate: PanelContainer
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
	_strip = CraftKeyStrip.new()
	_strip.setup(self)
	_root.add_child(_strip)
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


## The date and time box (bottom left) and the meters (top left), each in its
## own helper (Block, 2026-12-28: simple meters, the date box not merged in).
func _build_clock() -> void:
	_clock_panel = HudDateBox.new()
	_root.add_child(_clock_panel)


func _build_vitals() -> void:
	_vitals_panel = HudMeters.new()
	_vitals_panel.position = Vector2(14, 12)
	_root.add_child(_vitals_panel)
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
	_target_box.add_theme_stylebox_override("panel", UiStyle.pill(0.5))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_target_box.add_child(box)
	_target = _label(box, 15)
	_target.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_target_sub = _label(box, 12)
	_target_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_target_sub.modulate = Color(1, 1, 1, 0.8)
	_heat = HeatGauge.new()
	box.add_child(_heat)
	_actions = VBoxContainer.new()
	_actions.add_theme_constant_override("separation", 3)
	_actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_actions)
	_more = _label(box, 10)
	_more.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_more.modulate = Color(1, 1, 1, 0.5)
	KeyBinds.label(_more, "hold Shift for more")
	_more.visible = false
	_progress = ProgressBar.new()
	_progress.custom_minimum_size = WORK_BAR
	_progress.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_progress.max_value = 1.0
	_progress.show_percentage = false
	_progress.add_theme_stylebox_override("fill", UiStyle.meter_fill("Food"))   # the gold fill
	_progress.add_theme_stylebox_override("background", UiStyle.meter_track())
	box.add_child(_progress)
	_progress_mark = ColorRect.new()
	_progress_mark.size = Vector2(3, WORK_BAR.y + 8)
	_progress_mark.position.y = -4
	_progress_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress.add_child(_progress_mark)
	_target_box.visible = false


## The card, bottom right, away from the minimap (Block, 2026-12-28): the start
## step or the next-step hint (ProgressHints), and one help tip (`tip`).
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
	_hotbar_plate = _panel(_root)   # one leather plate behind the whole bottom row
	var bottom := HBoxContainer.new()
	_bottom = bottom
	bottom.add_theme_constant_override("separation", 14)
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	_root.add_child(bottom)
	# Off-hand (left of the hotbar; F swaps it with the held item).
	var oh := _boxes_column(bottom)
	_offhand_slot = ItemSlot.new().setup("offhand:0", false, "F")
	oh.add_child(_offhand_slot)
	var oh_label := _label(oh, 11)
	oh_label.text = "Off-hand"
	oh_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Hotbar.
	_hotbar = HBoxContainer.new()
	_hotbar.add_theme_constant_override("separation", 4)
	_hotbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hotbar.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	bottom.add_child(_hotbar)
	# Basket (right of the hotbar).
	var bk := _boxes_column(bottom)
	_basket_slot = ItemSlot.new().setup("back:0", false)
	bk.add_child(_basket_slot)
	_basket_label = _label(bk, 11)
	_basket_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Belt hang points (X draws the next one), shown only with a belt on.
	_belt_box = _boxes_column(bottom)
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
	# Load (right of the hotbar): a sack and the weight carried.
	var ld := VBoxContainer.new()
	ld.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ld.alignment = BoxContainer.ALIGNMENT_CENTER
	ld.custom_minimum_size = Vector2(90, 0)
	bottom.add_child(ld)
	_load_row = HBoxContainer.new()
	_load_row.add_theme_constant_override("separation", 6)
	_load_row.mouse_filter = Control.MOUSE_FILTER_PASS   # hover for the limits
	ld.add_child(_load_row)
	HudMeters._picture(_load_row, GlanceIcons.icon("load"), 30)
	_load_label = _label(_load_row, 17)
	# What you hold and what it does, in a see-through box of its own (Block,
	# 2026-12-29): it fades out without the item boxes changing size.
	_held_box = PanelContainer.new()
	_held_box.add_theme_stylebox_override("panel", UiStyle.pill(0.5))
	_held_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_held_box)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 2)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_held_box.add_child(words)
	_held = _label(words, 15)
	_held.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_held_use = _label(words, 12)
	_held_use.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_held_use.modulate = Color(1, 1, 1, 0.75)


## A box (or the belt's three) with its name under it, level with the hotbar.
func _boxes_column(row: Control) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(v)
	return v


func _build_messages() -> void:
	_msg_box = VBoxContainer.new()
	_msg_box.alignment = BoxContainer.ALIGNMENT_END
	_msg_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_msg_box)
	ShotPrivacy.mark(_msg_box)   # left out of bug report screenshots
	_gains = HudGains.new()
	_root.add_child(_gains)
	_thought = HudThought.new()
	_root.add_child(_thought)


## The minimap and the block coordinates, top right (HudMinimap).
func _build_minimap() -> void:
	_minimap = HudMinimap.new()
	_minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_minimap.position = Vector2(-290, 12)
	_root.add_child(_minimap)


## Show the map slot's map ({} hides the minimap).
func set_minimap(v: Dictionary) -> void:
	_minimap.set_map(v)


func minimap_visible() -> bool:
	return _minimap.map_shown()


## The block coordinates under the minimap (or on their own), when switched on.
func set_coords(pos: Vector3, on: bool) -> void:
	_minimap.set_coords(pos, on)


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
		if pair[0] == "Load last save (F9)":
			# This world's testing tools (Cheats), above the ways out.
			_cheats_box = CheckButton.new()
			_cheats_box.name = "AllowCheats"
			_cheats_box.text = "Allow debug / cheats"
			_cheats_box.tooltip_text = "For this world. On: the F6 debug menu, Shift+T and flying with V work. Only the host can change it."
			_cheats_box.toggled.connect(func(on: bool): cheats_toggled.emit(on))
			box.add_child(_cheats_box)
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
	if at.x < _row.end.x + 16.0:
		at.y = _bottom_fit.top_at(at.x) - pin_box.size.y - 8.0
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
		_messages[i][4] += delta
		var l: Label = _messages[i][0]
		if _messages[i][1] <= 0.0:
			l.queue_free()
			_messages.remove_at(i)
		else:
			l.modulate.a = clampf(_messages[i][1] / 0.6, 0.0, 1.0) * clampf(_messages[i][4] / FADE_S, 0.0, 1.0)
			i += 1
	_gains.step(delta)
	_thought.step(delta)
	var vs := _root.get_viewport_rect().size
	# HUD width: the edge panels keep inside a centred box on wide screens.
	var inset := GameSettings.hud_inset(vs)
	var left := 14.0 + inset
	var right := vs.x - inset
	_minimap.size = _minimap.get_combined_minimum_size()
	_minimap.position.x = right - _minimap.size.x - 12.0
	_perf.position.x = right - 420.0
	_held_box.visible = _bottom.visible and _held.text != ""
	_row = _bottom_fit.place(vs, left, _bottom, _hotbar, _held_box, _clock_panel)   # the item boxes, the held message and the date box
	if _strip.visible and _bottom.visible:
		_strip.set_max_width(CraftKeyStrip.width_for(vs, _clock_panel.position.x + _clock_panel.size.x, TIPS_W + 14.0 + inset))
		_strip.place(vs, _bottom_fit)
	_target_box.size = _target_box.get_combined_minimum_size()
	var drop := vs.y * 0.5 if target_bottom else (34.0 if not target_low else vs.y * 0.17)   # kept above the hotbar below
	var box_x := (vs.x - _target_box.size.x) * 0.5
	var floor_y := _bottom_fit.top_at(box_x)
	var box_y := vs.y * 0.5 + drop
	if _strip.visible:
		floor_y = minf(floor_y, _strip.position.y - CraftKeyStrip.GAP)
		if craft_box:
			box_y = vs.y   # a piece's box sits on the strip, so it never jumps between crafts (Block, 2026-12-28)
	_target_box.position = Vector2(roundf(box_x), roundf(minf(box_y, floor_y - _target_box.size.y)))
	# A new target waits a moment, then fades and slides in, so panning over
	# grass and pebbles doesn't flicker (Block, 2026-12-28).
	_target_age += delta
	var shown := clampf((_target_age - HOVER_S) / FADE_S, 0.0, 1.0)
	_target_box.modulate.a = shown
	_target_box.position.y += roundf((1.0 - shown) * SLIDE)
	_hotbar_plate.visible = _bottom.visible
	_hotbar_plate.position = _row.position - HudBottom.PLATE
	_hotbar_plate.size = _row.size + Vector2(28, 14)
	_vitals_panel.position = Vector2(left, 12.0)
	_vitals_panel.size = _vitals_panel.get_combined_minimum_size()
	var above_clock := maxf(_clock_panel.position.y - 8.0, minf(vs.y - 12.0, 120.0))   # chat and messages stack over it, never off a tiny window
	_msg_box.size = _msg_box.get_combined_minimum_size()
	chat_rect = Rect2(left, above_clock, _row.position.x - left - 16.0, 0.0)
	var msg_floor := minf(above_clock, _row.position.y - 16.0)
	if chat_height > 0.0:
		msg_floor = minf(msg_floor, above_clock - chat_height - 10.0)
	_msg_box.position = Vector2(left, msg_floor - _msg_box.size.y)
	if not _messages.is_empty():
		_msg_box.position.y += roundf((1.0 - clampf(float(_messages[-1][4]) / FADE_S, 0.0, 1.0)) * SLIDE)
	_gains.size = _gains.get_combined_minimum_size()
	_gains.position = Vector2(left, msg_floor - _msg_box.size.y - _gains.size.y - 4.0)
	if target_bottom and _msg_box.size.y > 8.0:
		_target_box.position.x = maxf(_target_box.position.x, left + _msg_box.size.x + 8.0)   # a small window: beside the messages, off the piece
	# A tip isn't used up unseen: paused, or behind the character creator (the
	# controls line ran out there in a new world).
	_step_tips(0.0 if (is_inside_tree() and get_tree().paused) or has_node(CharacterCreator.NODE) else delta)
	_captions.size = _captions.get_combined_minimum_size()
	_captions.position = Vector2(right - _captions.size.x - 14.0, _bottom_fit.top_at(right - _captions.size.x - 14.0) - _captions.size.y - 8.0)
	_place_pin(vs, right)
	_place_card(vs, right, delta)
	_place_thought(vs)
	# The held item stays readable; it brightens for a moment when it changes.
	_held_time = maxf(0.0, _held_time - delta)
	# The held item's name and use show when it changes, then fade out (the
	# selected slot stays highlighted).
	_held_box.modulate.a = clampf(_held_time / 0.8, 0.0, 1.0)


## The card sits in the bottom right corner, above the pinned project when it
## shows and above the hotbar row in a window too narrow for both, and never up
## over the minimap or the F3 overlay. The sound captions keep above it.
func _place_card(vs: Vector2, right: float, delta: float) -> void:
	if not _tips_box.visible:
		return
	_tips_box.size = _tips_box.get_combined_minimum_size()
	var x := right - _tips_box.size.x - 14.0
	var floor_y := vs.y - 12.0
	if x < _row.end.x + 16.0:
		floor_y = _bottom_fit.top_at(x) - 8.0
	if pin_box.visible:
		floor_y = minf(floor_y, pin_box.position.y - 8.0)   # the pinned project keeps the corner
	var y := floor_y - _tips_box.size.y
	if _minimap.visible:
		y = maxf(y, _minimap.position.y + _minimap.size.y + 6.0)
	if _perf.visible:
		y = maxf(y, perf_bottom() + 6.0)   # the F3 overlay shares the right side (the Stone Age playtest, 2026-12-24)
	_tips_age += delta
	var shown := clampf(_tips_age / FADE_S, 0.0, 1.0)
	_tips_box.modulate.a = shown
	_tips_box.position = Vector2(x, y + roundf((1.0 - shown) * SLIDE))
	_captions.position.y = minf(_captions.position.y, y - _captions.size.y - 8.0)


## A thought sits centred just above the hotbar, or above the crosshair box
## when that reaches down there.
func _place_thought(vs: Vector2) -> void:
	if not _thought.visible:
		return
	var at := Vector2(roundf((vs.x - _thought.size.x) * 0.5), _bottom_fit.top_at((vs.x - _thought.size.x) * 0.5) - _thought.size.y - 6.0)
	if _strip.visible:
		at.y = minf(at.y, _strip.position.y - _thought.size.y - 6.0)
	if _target_box.visible and Rect2(at, _thought.size).intersects(Rect2(_target_box.position, _target_box.size)):
		at.y = _target_box.position.y - _thought.size.y - 6.0
	_thought.position = at


func _step_tips(delta: float) -> void:
	if not _tips.is_empty():
		_tips[0][1] -= delta
		if _tips[0][1] <= 0.0:
			_drop_tip(0)
		else:
			(_tips[0][0] as Label).modulate.a = clampf(_tips[0][1] / 0.6, 0.0, 1.0)
	_sync_card()


func _drop_tip(i: int) -> void:
	var l := _tips[i][0] as Label
	_tips_list.remove_child(l)
	l.queue_free()
	_tips.remove_at(i)


## One card: the start step or else the hint, and the first waiting tip.
func _sync_card() -> void:
	for i in _tips.size():
		var l := _tips[i][0] as Label
		if l.visible != (i == 0):
			l.visible = i == 0
			_tips_age = 0.0
	_tips_list.visible = not _tips.is_empty()
	_hint_row.visible = _hint.text != "" and not _step_card.visible
	var on := _hint_row.visible or _step_card.visible or _tips_list.visible
	if on and not _tips_box.visible:
		_tips_age = 0.0
		_tips_box.modulate.a = 0.0
	_tips_box.visible = on


## `l` as wide as its own words, wrapping past `max_w`.
static func fit_label(l: Label, max_w: float) -> void:
	var font := l.get_theme_font("font")
	var px := l.get_theme_font_size("font_size")
	var widest := 0.0
	for line in l.text.split("\n"):
		widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	var wrap := widest > max_w
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	l.custom_minimum_size.x = max_w if wrap else 0.0


## A line bottom left that fades out. `warn`: a refusal or warning, with a
## coloured edge (`GameAuthority.refusing`; a co-op host marks its text).
func message(text: String, seconds := 4.0, warn := false) -> void:
	if text.begins_with(GameAuthority.WARN_MARK):
		warn = true
		text = text.substr(GameAuthority.WARN_MARK.length())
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
		fit_label(last[0], MSG_W)
		return
	var l := _label(_msg_box, 14, false)
	l.text = text
	l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN   # the chip hugs its words
	fit_label(l, MSG_W)
	l.add_theme_stylebox_override("normal", UiStyle.warn_chip() if warn else UiStyle.chip(0.85))
	l.modulate.a = 0.0
	_messages.append([l, seconds, text, 1, 0.0])
	while _messages.size() > MAX_MESSAGES:
		var old := _messages[0][0] as Label
		_msg_box.remove_child(old)
		old.queue_free()
		_messages.remove_at(0)


## The character's own remark (inspect thoughts): apart from the messages,
## above the hotbar with no box (HudThought).
func thought(text: String) -> void:
	if text == "":
		return
	_thought.show_thought(PadPrompts.words(text))


## The thought showing ("" when none), for tests.
func thought_text() -> String:
	return _thought.text if _thought.visible else ""


## A load or a join: what is carried now was not picked up.
func reset_gains() -> void:
	_gains.reset()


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


## What the pause menu's "Allow debug / cheats" shows; greyed on a joined client.
func show_cheats(on: bool, client: bool) -> void:
	_cheats_box.set_pressed_no_signal(on)
	_cheats_box.disabled = client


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
	_held_box.visible = on
	if not on:
		_target_box.visible = false
		_strip.show_rows([], "")


func set_clock(text: String, hour := -1.0) -> void:
	_clock_panel.set_clock(text, hour)


## The pictures and words for the season and the sky (Weather.report).
func set_sky(w: Dictionary, hours: float, lat := 0.0) -> void:
	_clock_panel.set_sky(w, hours, lat)


## Status badges under the meters (see HudStatus.badges).
func belt_slots_shown() -> int:
	var n := 0
	if _belt_box.visible:
		for bs in _belt_slots:
			if bs.visible:
				n += 1
	return n


## Status badges: the urgent ones show under the meters (HudMeters.urgent);
## Tab lists them all.
func set_status(badges: Array) -> void:
	_vitals_panel.set_status(badges)


func status_count() -> int:
	return _vitals_panel.chips.get_child_count()


func vital_faded(key: String) -> bool:
	var row := (_vitals_panel.rows[key] as Array)[3] as Control
	return not row.visible or row.modulate.a < 0.99


## The meters from the player's vitals, and in the date box how warm the air
## feels. The exact temperatures, hours and food figures are on the inventory
## screen (Block, 2026-12-28).
func set_vitals(v: Dictionary, _air_c: float, felt_c: float, _warmth: Dictionary, worn: Variant = null) -> void:
	_vitals_panel.set_vitals(v)
	_clock_panel.set_temp(felt_c, Survival.comfort_c(v, worn))


## The structure class where the player stands (Shelters.evaluate result).
func set_structure(st: Dictionary) -> void:
	_clock_panel.set_structure(st)


func structure_text() -> String:
	return _clock_panel.shelter_text()


func set_sleeping(asleep: bool, text := "") -> void:
	_sleep_shade.visible = asleep
	_sleep_label.text = PadPrompts.words(text)


## Target box under the crosshair: what you look at (title), its state
## (detail) and what you can do with it: one row per action, [key, text,
## possible]. An impossible action is greyed and its text says why.
func set_target(title: String, detail := "", actions: Array = []) -> void:
	_target_title = title
	var kind := _digits.sub(title, "", true)
	if title != "" and (not _target_box.visible or kind != _target_kind):
		_target_age = 0.0
		_target_box.modulate.a = 0.0
	_target_kind = kind
	_target_box.visible = title != ""
	var split := CraftKeys.split(actions)   # craft keys go to the strip above the hotbar
	_strip_rows = split[0]
	actions = split[1]
	_show_strip()
	# Everything while Shift is held, and while working a piece (its lines say how).
	var full := target_low or target_bottom or KeyBinds.held("sprint") or _heat.visible   # and at the forge
	var first := detail.get_slice("\n", 0)
	var shown := detail if full else first
	var list := actions if full else compact_actions(actions)
	if target_bottom:   # hands at work: only what can be done, or the box hides the work
		list = actions.filter(func(a: Array) -> bool: return bool(a[2]))
	_more.visible = title != "" and (shown != detail or (list.size() < actions.size() and not target_bottom))
	_target.visible = title != ""
	if _target.text != title:
		_target.text = title
		fit_label(_target, ACTION_W + 60.0)
	_target_sub.visible = shown != ""
	if _target_sub.text != shown:
		_target_sub.text = shown
		fit_label(_target_sub, ACTION_W + 40.0)
	var key := str(list) + str(PadPrompts.active()) + PadPrompts.style() + str(KeyBinds.stamp())   # pad pictures follow the pad, key badges a changed key
	if key == _actions_key:
		return
	_actions_key = key
	for c in _actions.get_children():
		_actions.remove_child(c)   # at once: counted with the new ones, they made the box jump up for a frame
		c.queue_free()
	var line: HBoxContainer = null
	var used := 0
	for a in list:
		var long := str(a[1]).length()
		if line == null or line.get_child_count() >= 2 or used + long > 44:
			line = HBoxContainer.new()
			line.alignment = BoxContainer.ALIGNMENT_CENTER
			line.add_theme_constant_override("separation", 14)
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_actions.add_child(line)
			used = 0
		used += long
		line.add_child(_action_row(str(a[0]), str(a[1]), bool(a[2])))
	_actions.visible = not list.is_empty()


## The strip's rows: the box's craft keys, or else the join cue.
func _show_strip() -> void:
	var rows := _strip_rows
	if rows.is_empty() and _join_cue != "" and not _target_box.visible:
		rows = [CraftKeys.row("Hold R", _join_cue, true)]
	_strip.show_rows(rows, _target_kind)


## The join cue while no box is up ("" for none; JoinCue).
func set_join_cue(words: String) -> void:
	if words == _join_cue:
		return
	_join_cue = words
	_show_strip()


## The craft keys showing, as [key, possible] each.
func craft_keys() -> Array:
	return _strip.shown() if _strip.visible else []


## Fills the hold bar under `key` in the strip (0 empties it). False when the
## strip has no such key, so the caller shows the box's own bar.
func set_craft_progress(value: float, key: String) -> bool:
	return _strip.set_progress(value, key)


## What the box shows without Shift: the first two things you can do now, or,
## when nothing can be done, the first one with its reason.
static func compact_actions(actions: Array) -> Array:
	var can := actions.filter(func(a): return bool(a[2]))
	return actions.slice(0, 1) if can.is_empty() else can.slice(0, 2)


## Is the box under the crosshair up?
func target_shown() -> bool:
	return _target_box.visible


## The heat of the metal being forged, in the target box ({} for none; Smithing.gauge_for).
func set_heat(gauge: Dictionary) -> void:
	_heat.show_heat(gauge)


## The next-step hint in the card, bottom right ("" hides it).
func set_hint(text: String) -> void:
	text = PadPrompts.words(text)   # keys named as the pad's buttons while it is in use
	_hint.text = text
	_sync_card()


## The start step in the card, in place of the hint ("" hides it): it stays
## until its task is done or H skips it (StartTips; Block, 2026-12-25). `card`
## is its pictures and keys (StepNeeds.card), `more` the line for a player who
## is stuck (StepGuide).
func set_step(text: String, card: Dictionary = {}, number := 0, total := 0, more := "") -> void:
	if text != _step_card.text and text != "":
		PlaytestLog.event("tip", {"text": text})
	_step_card.show_step(text, card, number, total, more)
	_sync_card()


func step_text() -> String:
	return _step_card.text if _step_card.visible else ""


## A help tip in the card, bottom right, under the step or hint. One shows at
## a time and the others wait, so none is lost under a newer one; it fades out
## after `seconds`, at most TIP_S (scaled by the message-time option). The same
## tip again while it shows or waits only keeps it longer.
func tip(text: String, seconds := 12.0) -> void:
	if text == "":
		return
	text = PadPrompts.words(text)
	seconds = minf(seconds, TIP_S) * GameSettings.message_mult()
	for t in _tips:
		if t[2] == text:
			t[1] = maxf(float(t[1]), seconds)
			return
	PlaytestLog.event("tip", {"text": text})   # a new tip, not one kept longer (above)
	var l := _label(_tips_list, 13, false)
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(TIPS_W - 20, 0)
	l.visible = false
	_tips.append([l, seconds, text])
	while _tips.size() > 1 + TIP_QUEUE:
		_drop_tip(1)   # the oldest still waiting; the one being read stays
	_sync_card()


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
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pad := PadPrompts.badge(key, 12, possible) if PadPrompts.active() else null
	if pad != null:   # a gamepad in use: its button pictures (PadPrompts)
		badge.add_child(pad)
		row.add_child(badge)
		var pl := _label(row, 13)
		pl.text = PadPrompts.words(text)
		fit_label(pl, ACTION_W)
		if not possible:
			pl.modulate = Color(1, 1, 1, 0.5)
		return row
	var kl := _label(badge, 12, false)
	kl.text = UiStyle.key_words(KeyBinds.badge(key))
	kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kl.add_theme_color_override("font_color", Color(0.08, 0.07, 0.05) if possible else UiStyle.TEXT_DIM)
	row.add_child(badge)
	var tl := _label(row, 13, false)
	tl.text = PadPrompts.words(text)
	fit_label(tl, ACTION_W)
	if not possible:
		tl.modulate = Color(1, 1, 1, 0.5)
	return row


## `mark`: a line across the bar (0-1, -1 none), green once `lit` (SpinCue);
## `danger` turns the bar red (FishCue).
func set_progress(value: float, mark := -1.0, lit := false, danger := false) -> void:
	_progress.self_modulate = Color(1.0, 0.42, 0.34) if danger else Color.WHITE
	_progress_mark.visible = mark >= 0.0
	_progress_mark.position.x = _progress.size.x * mark - 1.5
	_progress_mark.color = Color(0.55, 0.95, 0.45) if lit else Color(1, 1, 1)
	_progress.visible = value > 0.0 and value < 1.0
	_progress.value = value


## Hotbar, held-item caption and basket from the player's inventory.
func set_inventory(inv: Dictionary) -> void:
	_gains.watch(inv)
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
	HudBottom.write(_held_use, GuideBook.purpose("" if held == null else str(held["item"]), {} if held == null else held))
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
	var text := Units.mass(kg, 0)
	var col := UiStyle.TEXT
	if not sprint_ok:
		text += "  no sprint"
		col = HudMeters.BAD
	elif speed < 0.999:
		text += "  slowed"
		col = HudMeters.WARN
	if _load_label.text != text:
		_load_label.text = text
		_load_label.add_theme_color_override("font_color", col)
	_load_row.tooltip_text = load_text(kg, speed, sprint_ok, heavy_kg)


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
