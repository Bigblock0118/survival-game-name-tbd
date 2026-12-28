class_name StartTips
extends RefCounted
## The tips a new world opens with, in the tips box at the top right: the
## basic controls first, then the numbered steps towards the first night, in
## Block's outline (2026-12-25: the old tips were "too vague and don't start
## you directly towards first night survival"; "Top right hints start with
## basic controls for 45s, then 1- find 3 solid stones ... 2- strike one on a
## solid rock face to shape it into a hammerstone 3 use your hammerstone to
## knap one stone into a hand axe and the other into a crude knife...").
## Steps 4 and 5 carry the outline on to the fire.
##
## The controls tip shows in every new world for 45 s (`HUD.tip`). With
## Options → Gameplay "Tips at the start" on, the steps follow it one at a
## time, each in its own row at the top of the tips box (`HUD.set_step`), and
## "Each tip 1- should stay up until that task is completed, or skipped"
## (Block, 2026-12-25): a step stays until what it asks for is done (`done`),
## or until H skips it. While a step shows, the next-step hint gives way to it
## (main), since it would say the same thing.
##
## The step reached is kept per world in the settings file (section
## "start_tips", the world id as key), so a world saved and loaded again picks
## up at the same step. A world with no entry (made before the steps, or
## joined in co-op) shows none.
## Read-only like ProgressHints: it looks at the local player's facts and
## inventory and never changes anything, so it needs no request_*.

const SECTION := "start_tips"
const CONTROLS := ["Early spring, day 1. You start with nothing, and the night will be near freezing. Move with WASD. Right click picks things up (E does too), left mouse works, right click on the ground or a thing uses what you hold (Shift+right click lays it down to craft with), and 1-8 choose it. Tab is your inventory, G the field guide, F1 every control.", 45.0]
const STEPS_AT := 45.0   # seconds after the world opens, when the controls tip fades
const STEPS := [
	{"id": "stones", "text": "1. Find 3 hard stones along a stream or river and pick them up (right click): a grey cobble of granite, quartzite or basalt (not pale limestone; a few lie by bare rock near where you woke) and 2 chert stones. Chert also lies on limestone hills."},
	{"id": "hammerstone", "text": "2. Make a Hammerstone: hold the cobble, look at solid rock or a boulder and hold left mouse. A few blows shape it."},
	{"id": "knap", "text": "3. With the hammerstone in hand, lay a chert stone on rock, press E and knap it into a Stone hand axe. Knap the other into Sharp flakes: a flake is your first knife."},
	{"id": "fire_kit", "text": "4. Before dark, make fire. Gather 5 dry fallen sticks: 2 for a fire drill and 3 to lay on the tinder. Only dry wood lights; green or rotting wood won't. Peel birch bark with a flake and press E on it to shred it into tinder. Lay a stick down, press E and make a Fire drill (2 dry sticks)."},
	{"id": "fire", "text": "5. Right-click the tinder onto the ground, lay 3 dry sticks on it and hold left mouse on it with the drill. Sticks burn out in minutes: once they burn, add raw timber cut from a dead fallen log with the hand axe, which burns for hours, and sleep beside it (Z)."},
	{"id": "shelter", "text": "6. The nights freeze, so build a shelter before night 3. Fastest: carve a wooden spade, cut sod or dirt blocks (hold left mouse) and right-click them into walls two high round you, then roof over. Or stand brush walls on three sides of a one-block space (each 2 stakes cut from a pole, 4 sticks, 6 boughs) and, from outside each side wall, right-click boughs onto its top, then onto one roof piece for a closed bough roof. A door can come later. G opens the guide."},
]
const KNIFE_ITEMS := ["chert_flake", "stone_knife"]
const DRILLS := ["fire_drill", "bow_drill", "pyrite"]

var step := -1         # index into STEPS of the step shown; -1 before they begin, STEPS.size() when over
var world := ""        # the world's id, the key its step is kept under ("" keeps nothing)
var persist := true    # tests pass false so the settings file is left alone
var _begun := false    # the 45 s have passed (or the world was loaded part way)


func _init(load_settings := true) -> void:
	persist = load_settings


## A world opens. `is_new`: made just now (the controls tip shows, and the
## steps begin after it); otherwise the step kept for `world_id` carries on at
## once. `steps`: the "Tips at the start" option.
func start(hud: HUD, world_id: String, is_new: bool, steps: bool) -> void:
	world = world_id
	step = STEPS.size()
	_begun = false
	if is_new:
		hud.tip(str(CONTROLS[0]), float(CONTROLS[1]))
		if not steps:
			return
		step = 0
		_keep()
		if hud.is_inside_tree():
			var wait := STEPS_AT * GameSettings.message_mult()
			hud.get_tree().create_timer(wait, false).timeout.connect(begin)
		return
	if steps:
		step = kept(world_id)
		_begun = true


## The 45 s of controls are over: the first step shows.
func begin() -> void:
	_begun = true


## The text of the step to show now, after moving past every step that is
## done ("" when none shows). f: ProgressHints.facts, with "asleep" added;
## inv: the local player's inventory.
func update(f: Dictionary, inv: Dictionary) -> String:
	if not _begun or step < 0 or step >= STEPS.size():
		return ""
	var moved := false
	while step < STEPS.size() and done(str(STEPS[step]["id"]), f, inv):
		PlaytestLog.event("start_step", {"step": STEPS[step]["id"], "how": "done"})
		step += 1
		moved = true
	if moved:
		_keep()
	return "" if step >= STEPS.size() else str(STEPS[step]["text"])


## The next-step hint to show beside the start step `step_text` ({} none).
## The hints wait while the steps run, since they would say the same, except
## beside the shelter step: that one stays until a shelter stands, and the
## hafted tool, night fire and hand-crafting hints must not wait that long (the
## early hurdles check, 2026-12-28). The hints are asked every time, so what was
## reached during the steps (a fire, raw timber) is remembered.
func hint_beside(hints: ProgressHints, f: Dictionary, step_text: String) -> Dictionary:
	var shelter := showing() and str(STEPS[step]["id"]) == "shelter"
	f["shelter_step"] = shelter
	var shown := shelter or (step_text == "" and not pending())
	f["quiet"] = not shown   # a first-time tip isn't used up unseen
	var hint := hints.hint(f)
	return hint if shown else {}


## H while a step shows: on to the next one.
func skip() -> void:
	if not showing():
		return
	PlaytestLog.event("start_step", {"step": STEPS[step]["id"], "how": "skipped"})
	step += 1
	_keep()


## The start steps are on and not over, even in the 45 s of controls before the
## first shows: the next-step hints wait for them, so the older hint for a
## stick doesn't show beside the new tips (Block's playtest, 2026-12-26).
func pending() -> bool:
	return step >= 0 and step < STEPS.size()


func showing() -> bool:
	return _begun and step >= 0 and step < STEPS.size()


## Whether step `id` is done, from what the player carries and has near.
## A step counts as done when what it makes is carried, or what the next
## step makes from it (a hammerstone means the stones were found).
static func done(id: String, f: Dictionary, inv: Dictionary) -> bool:
	var have: Dictionary = f.get("have", {})
	match id:
		"stones":
			return done("hammerstone", f, inv) or has_stones(inv)
		"hammerstone":
			return have.has("hammerstone") or ProgressHints._has_action(have, "knap")
		"knap":
			return have.has("stone_hand_axe") and ProgressHints._has_any(have, KNIFE_ITEMS)
		"fire_kit":
			return (have.has("tinder_bundle") and ProgressHints._has_any(have, DRILLS)) or bool(f.get("fire", false))
		"fire":
			return bool(f.get("fire", false)) and bool(f.get("asleep", false))
		"shelter":
			return bool(f.get("sheltered", false))
	return false


## Step 1's stones carried: a cobble a hammerstone can be struck from and two
## stones that knap (the recipes' own stone lists, so they stay in step).
static func has_stones(inv: Dictionary) -> bool:
	if not inv.has("hotbar"):
		return false
	var hard: Array = GameData.recipe("strike_hammerstone").get("stones", [])
	var knaps: Array = GameData.recipe("hand_axe").get("stones", [])
	var n_hard := 0
	var n_knap := 0
	for st in ProgressHints.carried_stacks(inv):
		if str(st["item"]) != "chert_nodule":
			continue
		var m := ItemDefs.stone_of(st)
		var n := int(st.get("count", 1))
		if hard.has(m):
			n_hard += n
		elif m == "" or knaps.has(m):
			n_knap += n
	return n_hard >= 1 and n_knap >= 2


## The step kept for world `id` (STEPS.size(), none, when there is no entry).
static func kept(id: String) -> int:
	if id == "":
		return STEPS.size()
	var cf := ConfigFile.new()
	if cf.load(Units.SETTINGS_PATH) != OK:
		return STEPS.size()
	return int(cf.get_value(SECTION, id, STEPS.size()))


func _keep() -> void:
	if not persist or world == "":
		return
	var cf := ConfigFile.new()
	cf.load(Units.SETTINGS_PATH)
	if step >= STEPS.size():
		if cf.has_section_key(SECTION, world):
			cf.erase_section_key(SECTION, world)
	else:
		cf.set_value(SECTION, world, step)
	cf.save(Units.SETTINGS_PATH)
