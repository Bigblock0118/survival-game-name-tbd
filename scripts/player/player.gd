class_name Player
extends Node3D
## First-person controller. Reads input, moves with VoxelMover, and turns
## clicks into requests to GameAuthority. It never edits the world itself.

## I pressed at `target` (or at nothing): main shows an inspect thought.
signal inspected(target: Dictionary)
signal target_changed(target: Dictionary)
signal swing_result(result: Dictionary, target: Dictionary)
## Something other players see (co-op): placing, throwing, eating, drinking,
## marking a map. Swings and scoops go through swing_result.
signal acted(method: String, result: Dictionary, target: Dictionary)
signal workpiece_opened(id: int)
signal storage_opened(id: int)
signal woodpile_opened(id: int)
signal trade_opened(id: int)

const WALK := 4.3
const SPRINT := 6.8
const FLY := 14.0
const JUMP := 6.2          # apex ~1.2 m: clears a full 1 m block
const OVER_S := 0.8         # s a scraper stays on a patch that is done before it counts as a stroke (HandMoves.wear)
const GRAVITY := 16.0
const EYE := 1.62
const MOUSE_SENS := 0.0022

var player_id := 1
var authority: GameAuthority
var world: VoxelWorld
var entities: EntityManager
var mover: VoxelMover
var camera: Camera3D
var velocity := Vector3.ZERO
var on_floor := false
var flying := false
var soft_land := false   # flying was switched off in the air: come down unhurt (Cheats.land)
var yaw := 0.0
var pitch := 0.0
## Getting hurt (HurtEffects): the view jolts down and tilts, then settles.
var _flinch := Vector2.ZERO    # (pitch, roll) in radians at full strength
var _flinch_t := 0.0           # 1 at the hit, down to 0
var _flinch_s := 0.35
## Dizzy from fly agaric (DizzyView, question 2027): the view's sway, (pitch, roll) in radians.
var sway := Vector2.ZERO
var target := {}
var input_enabled := true
var _apart_hold := 0.0
var _cooldown := 0.0
var _guard_held := false   # right click held to raise the shield in the off-hand (Guard)
var _guard_told := true    # what the authority was last told (true at first, so a loaded game starts with it down)
var _sprinting := false   # moving at a sprint this frame (a sprint thrust's recovery; question 911)
var move_feel := MoveFeel.new()   # step easing, forgiving jumps, sprint and load view angle
var _highlight: MeshInstance3D
var _hl_mesh: ImmediateMesh
var _fill_mesh: ImmediateMesh   # the see-through copy of the piece a right click would place (PlaceGhost.fill)
var _fill_node: MeshInstance3D
var _last_hl_key := ""
var _beam_start := {}   # first click of a beam or rafter run: {block, level, item}
var _beam_pitch := ""   # "" = automatic, or a fixed 1_2, 1_1, 2_1 (C cycles)
var _inset := "middle"  # wall panels, doors, shutters: "middle" or "flush" (C toggles)
var _fitted := false   # rubble: tipped loose, or fitted by hand as dry stone (C toggles; Block, 2026-12-20)
var _marker := false   # a stone or stick: set as a trail marker (C; TrailMarkers, Block, 2026-12-22)
var _roof_pitch := "1_1"   # roof coverings laid straight onto a wall rise at this pitch (C cycles; Block, question 2106)
var _flip := false   # a big thing that goes up either way round: the other way (C toggles; BuildFlip)
var _mark := "hand"     # paint: which mark a right-click daubs (C cycles, Paint.MARKS)
var _beam_why := ""
var _ghost := {}   # where a right-click would place the held building piece (PlaceGhost)
var _held_key := ""
var _sweep_id := -1      # the piece worked by hand moves that left click is held on, or -1
var _over_at := -1
var _over_t := 0.0       # seconds it has stayed on a patch that is done and wears thin
var _no_spot_t := 0.0    # seconds a held left click has been on none of its marks
## The outline of the recipe highlighted in the pick list, drawn on the stone
## while the list is open (CraftPicker.preview; question 780).
var outline_preview := {}
## One click on a crossing or coil made while the last one was still being
## worked: done as soon as it ends ({"id", "cell", "first"}), so a quick
## second click isn't lost.
var _queued_work := {}
var _e_hold_id := -1     # the placed thing E is being held on (TakeUp), or -1
var _e_shift := false     # Shift was down when E went down: a tap takes a stack off a pile (question 1160)
var _e_hold_t := 0.0
var _e_hold_bed := false  # E is held on bedding: make camp there (HomeCamp)
var _e_pump_id := -1     # the placed thing holding E works again and again (Systems "hold_e": pot bellows), or -1
var _e_pump_t := 0.0     # seconds to the next beat of it
var _e_bed := Vector3i.ZERO
## A held left click or E that the authority stopped (already burning,
## nothing to do, no room): nothing more is sent until it is pressed again
## (HeldStop; vault task T-0137).
var held_stop := HeldStop.new()
var holds := HoldToggle.new()   # "Toggle hold actions": presses that stay down until pressed again
var _applying := Vector2i(-1, -1)   # the workpiece and stage right click is held on (_apply_optional)
var throw_windup := ThrowWindup.new()   # the spear drawn back while right click is held
var eat_hold := EatHold.new()   # food eaten while right click is held, or a tap that lays it down (Block, 2026-12-28)
var climbing := false   # holding on to a rope ladder (Climbing; Block, question 1560)
var _let_go_t := 0.0     # just let go of a ladder: don't take hold again at once
var _climb_sent := -1    # climbing as last told the authority (-1: not yet)
var _climb_why_t := 0.0  # the last "can't climb" message, so it isn't repeated every frame
var boating := false   # sitting in a dugout canoe (Canoes; Block, question 3531)
var _boat_id := -1        # the canoe sat in, as last seen
var _boat_heading := 0.0  # its bow's heading, stepped here and sent to the authority
var _boat_spin := 0.0     # how fast it is turning, radians a second (Canoes.step)
var _boat_carry := Vector2.ZERO   # the current's push on the boat, gliding on over still gaps (RiverRuns)
var _boat_speed := 0.0    # m/s along the heading (it glides on when you stop paddling)
var _boat_left_t := 0.0   # just got out: don't sit down again before the authority hears
var treading := false   # walking a treadwheel (Treadwheels; Block, question 100805 (a))
var _tread_left_t := 0.0   # just stepped out: don't stand on the treads again before the authority hears
var _boat_space := false  # Space was let go since sitting down (so the press that gets out is a new one)
var _steer_sent := 0.0
var _steer_t := 0.0
var _paddle_sent := false   # a boat's crew: told the authority we're paddling (Canoes.paddle)
var _fall := {}   # the fall going on now (FallDamage.track; Block, question 330)
var sneaking := false   # Ctrl held on land (Block, question 216): slow, low, nearly still to animals
var _wind_open := false    # open to the wind here (rechecked every _wind_t s)
var _wind_t := 0.0
var _wind_where: Dictionary = {}   # Weather.place here (rechecked with _wind_open)
var feedback: ActionFeedback
var _kick := Vector2.ZERO   # your blow's dip and roll of the view (HitFeel), radians
var hand_join: HandJoinView   # a piece held up and worked in the hands (HandMoves; Block, question 109101)


func setup(a: GameAuthority, w: VoxelWorld, e: EntityManager) -> void:
	authority = a
	world = w
	entities = e
	mover = VoxelMover.new(w, e)
	name = "Player"
	camera = Camera3D.new()
	camera.position = Vector3(0, EYE, 0)
	camera.fov = 75.0
	camera.near = 0.05
	camera.far = 600.0
	add_child(camera)
	_hl_mesh = ImmediateMesh.new()
	_highlight = MeshInstance3D.new()
	_highlight.mesh = _hl_mesh
	_highlight.top_level = true
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED   # the see-through copy shows from any side
	_highlight.material_override = mat
	_fill_mesh = ImmediateMesh.new()
	_fill_node = MeshInstance3D.new()
	_fill_node.mesh = _fill_mesh
	_fill_node.top_level = true
	_fill_node.material_override = mat   # unshaded, vertex colours, alpha
	_fill_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_highlight.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_highlight)
	add_child(_fill_node)
	feedback = ActionFeedback.new()
	add_child(feedback)
	feedback.setup(camera)
	feedback.kicked.connect(_set_kick)
	hand_join = HandJoinView.new()
	camera.add_child(hand_join)


func tool_id() -> String:
	return authority.held_tool(player_id)[0]


## Eye height standing: taller players see from higher (BodyBuild, question 3203).
func eye_m() -> float:
	return EYE * BodyBuild.reach_mult(authority, player_id)


func eye_position() -> Vector3:
	return WorldOrigin.world_of(self) + Vector3(0, camera.position.y if camera != null else eye_m(), 0)


func look_dir() -> Vector3:
	var dir := -camera.global_transform.basis.z
	if _kick.x != 0.0:   # a blow's dip is only seen: the aim stays where it was
		dir = dir.rotated(global_transform.basis.x.normalized(), -_kick.x)
	return dir


func _set_kick(angles: Vector2) -> void:
	_kick = angles * GameSettings.camera_motion()   # scaled here, so look_dir takes off the same dip
	_aim_camera()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		holds.clear()   # nothing latched carries on behind a menu


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		var sens := MOUSE_SENS * GameSettings.mouse_scale()   # Options → Accessibility
		if hand_join != null and hand_join.working():
			hand_join.nudge(event.relative * sens)   # the hand moves over the piece, the view stays
			return
		var dy: float = -event.relative.y if GameSettings.invert_y() else event.relative.y
		yaw -= event.relative.x * sens
		pitch = clampf(pitch - dy * sens, -1.55, 1.55)
		_apply_look()
	elif event is InputEventMouseButton and event.pressed and not KeyBinds.is_press(event):   # an extra mouse button can be a key (KeyBinds)
		if event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			HeldWork.chord(self)
		if event.button_index == MOUSE_BUTTON_LEFT and Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_LEFT and holds.press_ends(HoldToggle.LMB):
			get_viewport().set_input_as_handled()   # stopped: this click does nothing else
		elif event.button_index == MOUSE_BUTTON_RIGHT and holds.press_ends(HoldToggle.RMB):
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_LEFT and _work_cell(true):
			holds.release_work()
			get_viewport().set_input_as_handled()   # a crossing over, or a coil laid (one per click)
		elif event.button_index == MOUSE_BUTTON_RIGHT and _apply_optional():
			get_viewport().set_input_as_handled()   # the optional step it waits at (Workpieces.asks)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			holds.release_work()
			if HeldWork.can_latch_swing(self):
				holds.latch(HoldToggle.LMB, _slot())
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			holds.release_work()
			_place()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			select_slot(Inventory.selected(authority.inventory(player_id)) - 1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			select_slot(Inventory.selected(authority.inventory(player_id)) + 1)
	elif KeyBinds.is_press(event):
		var act := KeyBinds.action(event)
		var slot := KeyBinds.hotbar_slot(event)
		if act == "sprint" or act == "sneak":
			if not event.has_meta(PadInput.META_SENT):   # a pad's sprint and sneak are toggles already
				holds.flip(act)
		elif not KeyBinds.WALK.has(act) and act != "jump":
			HeldWork.chord(self)
		if authority.vitals(player_id).get("asleep", false):
			if act == "sleep":
				authority.request_wake(player_id)
			return
		if act == "sleep":
			authority.request_sleep(player_id)
		elif slot >= 0 and slot < Inventory.hotbar_size(authority.inventory(player_id)):
			select_slot(slot)
		elif act == "use":
			# Mark the press as used before anything opens: otherwise the same
			# event reaches the craft panel that just opened, which closes on E.
			get_viewport().set_input_as_handled()
			if holds.press_ends(HoldToggle.USE):
				return   # stopped: this press does nothing else
			holds.release_work()
			_e_shift = event.shift_pressed   # Shift+E: a stack's worth off a pile (question 1160)
			if _e_shift and _shift_drag():
				pass   # Shift+E hitched up or let go of a hauler or boat (Kyle, 2026-12-26)
			elif target.get("kind", "") == "entity" and TakeUp.holds(entities.get_entity(int(target["id"]))):
				# Hold E picks it up whole (TakeUp): a tap acts when E comes up.
				_e_hold_id = int(target["id"])
				_e_hold_t = 0.0
			elif target.get("kind", "") == "entity" and Systems.holds_e(entities.get_entity(int(target["id"]))):
				# Hold E works it beat by beat while held (pot bellows; Block,
				# question 3971): the first beat now, the rest in _step_e_pump.
				_e_pump_id = int(target["id"])
				_e_pump_t = 0.0
				holds.latch(HoldToggle.USE, _slot(), HoldToggle.thing_of(target))
				_step_e_pump(0.0)
			elif _bed_target() != null:
				# Tap E lies down on it, hold E makes camp there (HomeCamp;
				# Block, 2026-12-20): the tap acts when E comes up.
				_e_hold_bed = true
				_e_bed = _bed_target()
				_e_hold_t = 0.0
			elif not _is_loose_target() and target.get("kind", "") != "water":
				_tap_e(_e_shift)   # loose: scooped in _process
			else:
				holds.latch(HoldToggle.USE, _slot(), HoldToggle.thing_of(target))
		elif act == "inspect":
			# Inspect (Block, question 141): the character's thought on the aimed
			# thing, or on the held item when aiming at nothing (Thoughts).
			inspected.emit(target.duplicate())
		elif act == "drop":
			_drop(event.ctrl_pressed)
		elif act == "offhand":
			authority.request_offhand_swap(player_id)
			_tool_changed()
		elif act == "belt":
			authority.request_quick_draw(player_id)
			_tool_changed()
		elif act == "pitch":
			if _holds_light():
				authority.request_snuff(player_id)
			else:
				_cycle_pitch()
		elif act == "work" and holds.press_ends(HoldToggle.WORK):
			pass   # stopped: this press does nothing else
		elif act == "work" and _turn_outline(event.shift_pressed):
			pass   # R at a piece before the first strike: turn (Shift: mirror) its outline
		elif act == "work" and CraftAgain.offer(authority, player_id, target) != "":
			acted.emit("request_craft_again", authority.request_craft_again(player_id, target), target)   # the same again (Block, 2026-12-28)
		elif act == "work":
			holds.release_work()
			_say_why_not_joined(event.shift_pressed)
			if HeldWork.can_latch_work(self):
				holds.latch(HoldToggle.WORK, _slot())
		elif act == "fly":
			Cheats.toggle_fly(self)


## The aimed knapping or carving piece whose outline can still be placed
## (no strike yet), or {}.
func _placeable_outline() -> Dictionary:
	if target.get("kind", "") != "entity":
		return {}
	var e := entities.get_entity(int(target["id"]))
	if e.get("type", "") != "workpiece" or str(Crafting.recipe_of(e).get("kind", "")) != "pattern" or Crafting.started(e):
		return {}
	return e


## R at a piece before the first strike: turn its outline a quarter turn,
## Shift+R mirrors it; either slides it to the nearest place it fits
## (Crafting.WORLD_OPS). False when R isn't for that here (a held map).
func _turn_outline(mirror: bool) -> bool:
	var held = Inventory.held(authority.inventory(player_id))
	if held != null and Maps.is_map(str(held["item"])):
		return false
	var e := _placeable_outline()
	if e.is_empty() and target.get("kind", "") == "entity" and Smithing.handles(entities.get_entity(int(target["id"]))):
		e = entities.get_entity(int(target["id"]))   # hot metal stood on end or hung over the edge (Smithing)
	if e.is_empty():
		return false
	var res := authority.request_craft_orient(player_id, int(target["id"]), "flip_fit" if mirror else "turn_fit")
	if res.get("ok", false):
		feedback.play("place", e["pos"], -14.0)
	_last_hl_key = ""
	return true


## A fresh R press that joins nothing says what is missing (CraftWhy, through
## the authority). A map and a piece to take apart have R to themselves.
func _say_why_not_joined(shift: bool) -> void:
	var held = Inventory.held(authority.inventory(player_id))
	var slot_map = Inventory.get_slot(authority.inventory(player_id), Inventory.MAP_SLOT)
	if (held != null and Maps.is_map(str(held["item"]))) or (shift and slot_map != null and Maps.tier_cfg(str(slot_map["item"])).has("touch")):
		return
	if target.get("kind", "") == "entity":
		var e := entities.get_entity(int(target["id"]))
		if e.get("type", "") == "workpiece" and Crafting.recipe_of(e).get("kind", "") == "pattern" and Crafting.started(e):
			authority.feedback.emit(player_id, "The outline stays where it is once the first cell is struck.")
			return
	if HandAssembly.can_take_apart(authority, player_id) or HandAssembly.match_recipe(authority, player_id) != "":
		return   # held R does it (_process)
	authority.request_hand_work(player_id)


## Right click on a cell of a piece before the first strike: the outline's
## middle goes there, or as near as it fits.
func _move_outline() -> bool:
	if not target.has("cell"):
		return false
	var e := _placeable_outline()
	if e.is_empty():
		return false
	var c := int(target["cell"])
	var res := authority.request_craft_orient(player_id, int(target["id"]), "at:%d,%d" % [c % int(e["w"]), c / int(e["w"])])
	if res.get("ok", false):
		feedback.play("place", e["pos"], -14.0)
	_last_hl_key = ""
	return true


## Right click on a piece waiting at an optional step: do that step (glue,
## pitch, stuffing; Block, 2026-12-28). Held on, it works the step through.
func _apply_optional() -> bool:
	if authority.vitals(player_id).get("asleep", false):
		return false
	if target.get("kind", "") != "entity":
		# The same question about a job in the two hands (HandAssembly.asks).
		var sg := HandAssembly.asks(authority, player_id)
		if sg.is_empty() or HandAssembly.ask_refusal(authority, player_id, sg) != "":
			return false
		authority.request_hand_work(player_id, HandAssembly.APPLY)
		return true
	var id := int(target["id"])
	var e := entities.get_entity(id)
	if e.get("type", "") != "workpiece" or not Workpieces.asks(authority, player_id, e):
		return false
	var at := int(e.get("stage", 0))
	var res := authority.request_craft_orient(player_id, id, Workpieces.APPLY)
	if res.get("ok", false) or res.get("pending", false):
		_applying = Vector2i(id, at)
		holds.release_work()
		holds.latch(HoldToggle.RMB, _slot(), HoldToggle.thing_of(target))
	return true


## Is right click still held on the optional step it said yes to?
func _applies_on() -> bool:
	if _applying.x < 0:
		return false
	if not _rmb_down() or int(target.get("id", -1)) != _applying.x \
			or int(entities.get_entity(_applying.x).get("stage", -1)) != _applying.y:
		_applying = Vector2i(-1, -1)
		holds.release(HoldToggle.RMB)
		return false
	return true


## A save was loaded: what the hands were in the middle of was in the world
## before it. The C choices (pitch, inset, paint mark) stay as set.
func forget() -> void:
	_beam_start = {}
	_queued_work = {}
	outline_preview = {}
	_applying = Vector2i(-1, -1)
	_e_hold_id = -1
	_e_hold_bed = false
	_e_pump_id = -1
	_sweep_id = -1
	held_stop = HeldStop.new()
	eat_hold = EatHold.new()
	_last_hl_key = ""


func set_outline_preview(wp: Dictionary) -> void:
	outline_preview = wp
	_last_hl_key = ""


## The aimed weave or coil pot, when the crosshair is on one of its cells
## (worked by hand where it lies; Block, questions 781 and 782), or {}.
func _hand_work_target() -> Dictionary:
	if target.get("kind", "") != "entity" or not target.has("cell"):
		return {}
	var e := entities.get_entity(int(target["id"]))
	return e if e.get("type", "") == "workpiece" and (HandWorkModels.handles(e) or ClayForm.applies(e)) else {}


## A click on a weave, a coil pot or clay being formed: left passes the weft over the aimed
## crossing or lays the next coil out to the aimed cell (`first`), right
## passes it under or smooths the last coil in. One per click, as each needs
## its own choice. False when the crosshair isn't on one.
func _work_cell(first: bool) -> bool:
	var e := _hand_work_target()
	if e.is_empty():
		return false
	if authority.vitals(player_id).get("asleep", false):
		return true
	if _cooldown > 0.0:
		_queued_work = {"id": int(target["id"]), "cell": int(target["cell"]), "first": first}
		return true
	_do_work_cell(int(target["id"]), int(target["cell"]), first)
	return true


func _do_work_cell(id: int, cell: int, first: bool) -> void:
	_queued_work = {}
	var e := entities.get_entity(id)
	if e.is_empty():
		return
	var r := Crafting.recipe_of(e)
	var ht := authority.held_tool(player_id)
	var clay_s := ClayForm.seconds(authority, player_id, e) if ClayForm.applies(e) else 0.0   # before the click: it can end the stage
	var move := CraftStance.move_of(e)   # before the click too
	if move == "":
		move = "tie" if HandWorkModels.is_weave(e) else ("fit" if first else "rub")
	var res := authority.request_craft_weave(player_id, id, cell, first)
	if res.get("reason", "") == "rate":
		_cooldown = 0.05
		_queued_work = {"id": id, "cell": cell, "first": first}
		return
	var secs := clay_s if clay_s > 0.0 else Crafting.strike_seconds(r, ht[0], ht[1], ht[2])
	var went: bool = res.get("ok", false) or res.get("pending", false)
	_cooldown = secs if went else 0.3
	if went:
		feedback.craft_stroke(move, secs, target.get("position", e["pos"]), id)
		ProcessSounds.play(feedback, res, e["pos"])   # a client's comes with the host's answer (main)
		acted.emit("request_craft_weave", res, {})
	_last_hl_key = ""


## E pressed (or tapped on something hold E picks up): the thing's own E.
func _tap_e(stack := false) -> void:
	var t := target
	if stack and t.get("kind", "") == "entity":
		t = t.merged({"stack": true})   # Shift+E on a pile: one inventory stack's worth (Interactions.take_count)
	var r := authority.request_interact(player_id, t)
	MaterialCues.after(feedback, r, t.get("position", position))   # a fired pot rings or thuds
	ProcessSounds.acted(feedback, r, ProcessSounds.place_of(r, t, eye_position() + look_dir() * 0.5))
	if r.get("action", "") == "workpiece":
		workpiece_opened.emit(int(r["id"]))
	elif r.get("action", "") == "open_storage":
		storage_opened.emit(int(r["id"]))
	elif r.get("action", "") == "open_woodpile":
		woodpile_opened.emit(int(r["id"]))
	elif r.get("action", "") == "open_trade":
		trade_opened.emit(int(r["id"]))
	elif r.has("lie_at"):
		lie_at(r["lie_at"])
	_tool_changed()


## The co-op host's answer to a held request (main's `_on_net_result`): a
## "stop" ends the held left click or E as in solo (HeldStop), if it is still held.
func held_stopped(method: String, res: Dictionary) -> void:
	if HeldStop.BUTTON_OF.has(method):
		held_stop.note(str(HeldStop.BUTTON_OF[method]), res, HeldStop.in_hand_of(authority.inventory(player_id)))


## Lie down on a bed the authority put you on (E on bedding).
func lie_at(p: Vector3) -> void:
	position = p
	velocity = Vector3.ZERO


## Hold E on a placed thing (TakeUp): E let go early is a tap, looking away
## cancels, held for TakeUp.HOLD_S it picks the thing up whole.
func _step_e_hold(delta: float) -> void:
	if _e_hold_bed:
		_step_bed_hold(delta)
		return
	if _e_hold_id < 0:
		return
	var on_it: bool = target.get("kind", "") == "entity" and int(target.get("id", -1)) == _e_hold_id
	if not input_enabled or authority.vitals(player_id).get("asleep", false):
		_e_hold_id = -1
	elif not KeyBinds.held("use"):
		_e_hold_id = -1
		if on_it:
			_tap_e(_e_shift)
	elif not on_it:
		_e_hold_id = -1
	else:
		_e_hold_t += delta
		if _e_hold_t >= TakeUp.HOLD_S:
			_e_hold_id = -1
			var t := target
			var r := authority.request_take_up(player_id, t)
			if r.get("ok", false):
				feedback.play("place", t.get("position", position), -6.0)
				feedback.play_motion("gather", 0.4)
			acted.emit("request_take_up", r, t)
			_tool_changed()


## Hold E on a thing holding works again and again (Systems "hold_e"): a
## beat every PotBellows.stroke_s while E is held and the aim stays on it.
func _step_e_pump(delta: float) -> void:
	if _e_pump_id < 0:
		return
	var on_it: bool = target.get("kind", "") == "entity" and int(target.get("id", -1)) == _e_pump_id
	if not input_enabled or not on_it or not _use_down() or authority.vitals(player_id).get("asleep", false):
		_e_pump_id = -1
		return
	_e_pump_t -= delta
	if _e_pump_t > 0.0:
		return
	var t := target
	var r := authority.request_hold_e(player_id, t)
	holds.answered(HoldToggle.USE, r)
	_e_pump_t = 0.05 if r.get("reason", "") == "rate" else PotBellows.stroke_s()
	if r.get("ok", false):
		feedback.play_motion(ActionMotions.pick("hands", "gather"), _e_pump_t)
		acted.emit("request_hold_e", r, t)
	elif r.get("reason", "") != "rate":
		_e_pump_id = -1   # nothing burning, or too far: stop until E is pressed again


## The bedding block aimed at, or null.
func _bed_target():
	if target.get("kind", "") != "voxel" or not target.has("micro"):
		return null
	var b := GameAuthority.block_of(target["micro"])
	return b if Shapes.is_bedding(world.get_block(b.x, b.y, b.z)) else null


## Hold E on bedding: E let go early lies down, held for TakeUp.HOLD_S it
## makes camp there (HomeCamp).
func _step_bed_hold(delta: float) -> void:
	var on_it: bool = _bed_target() == _e_bed
	if not input_enabled or authority.vitals(player_id).get("asleep", false):
		_e_hold_bed = false
	elif not KeyBinds.held("use"):
		_e_hold_bed = false
		if on_it:
			_tap_e()
	elif not on_it:
		_e_hold_bed = false
	else:
		_e_hold_t += delta
		if _e_hold_t >= TakeUp.HOLD_S:
			_e_hold_bed = false
			var r := authority.request_make_camp(player_id, _e_bed)
			acted.emit("request_make_camp", r, target.duplicate())


## How far a hold of E has got (0 when not holding), for the HUD bar.
func take_up_progress() -> float:
	return clampf(_e_hold_t / TakeUp.HOLD_S, 0.0, 1.0) if _e_hold_id >= 0 or _e_hold_bed else 0.0


func _apply_look() -> void:
	rotation = Vector3(0, yaw, 0)
	_aim_camera()
	if authority != null:
		authority.update_player_facing(player_id, yaw, pitch)


## Set the dizzy sway (DizzyView) and aim the camera with it.
func set_sway(s: Vector2) -> void:
	if s == sway:
		return
	sway = s
	_aim_camera()


func _aim_camera() -> void:
	var motion := GameSettings.camera_motion()   # Options → Accessibility
	var k := _flinch_t * _flinch_t * motion
	camera.rotation = Vector3(pitch - _flinch.x * k + sway.x * motion + _kick.x, 0, _flinch.y * k + sway.y * motion + _kick.y)


## Thrown a little by a hit (Knockback): the push joins the body's velocity, and
## its hop lifts you off the ground so it carries.
func knockback(push: Vector3) -> void:
	if flying or not push.is_finite():
		return
	velocity += push
	if push.y > 0.0:
		on_floor = false
		move_feel.forget_jump()   # thrown off your feet: no late jump


## Flinch the view by `deg` over `seconds` (a hit; HurtEffects), with a thud.
func flinch(deg: float, seconds: float) -> void:
	var side := -1.0 if randf() < 0.5 else 1.0
	_flinch = Vector2(deg_to_rad(deg) * 0.6, deg_to_rad(deg) * side)
	_flinch_t = 1.0
	_flinch_s = maxf(0.05, seconds)
	feedback.play("hurt", eye_position(), clampf(-8.0 + deg * 2.0, -8.0, 0.0))


func _tool_changed() -> void:
	_cooldown = 0.0
	_last_hl_key = ""
	var st = Inventory.held(authority.inventory(player_id))
	if not _beam_start.is_empty() and (st == null or st["item"] != _beam_start["item"]):
		_beam_start = {}


## C with a hewn beam or rafter pole in hand: the pitch it is placed at
## (automatic, or fixed at 1:2, 1:1 or 2:1; asked for by Block).
func _cycle_pitch() -> void:
	var st = Inventory.held(authority.inventory(player_id))
	if st != null and BuildFlip.ways(authority, player_id, str(st["item"])).size() > 1:
		_flip = not _flip
		_last_hl_key = ""
		authority.feedback.emit(player_id, "Putting it up with the %s." % BuildFlip.words(authority, player_id, str(st["item"]), _flip))
		return
	if st != null and _takes_inset(str(st["item"])):
		_toggle_inset()
		return
	if st != null and Roofs.is_cover_item(str(st["item"])) and not Roofs.cover_of(str(st["item"])).has("over"):
		# C picks the pitch a roof starts at on a wall (Block, question 2106).
		var pitches := ["1_1", "2_1", "1_2"]
		if Roofs.cover_of(str(st["item"])).has("flat"):
			pitches.append(Roofs.FLAT)   # boughs can also lie level on the wall (Block, 2026-12-29)
		_roof_pitch = pitches[(pitches.find(_roof_pitch) + 1) % pitches.size()]
		_last_hl_key = ""
		if _roof_pitch == Roofs.FLAT:
			authority.feedback.emit(player_id, "Roofing %s: a roof laid on a wall lies level on it." % Beams.pitch_words(_roof_pitch))
		else:
			authority.feedback.emit(player_id, "Roofing pitch %s: a roof laid on a wall rises at that." % Beams.pitch_words(_roof_pitch))
		return
	if st != null and TrailMarkers.marks_with(str(st["item"])):
		_cycle_marker(str(st["item"]))
		return
	if st != null and DryStone.fits(str(st["item"])):
		_fitted = not _fitted
		_last_hl_key = ""
		authority.feedback.emit(player_id, DryStone.mode_text(str(st["item"]), _fitted))
		return
	if st != null and Paint.is_paint(str(st["item"])):
		_mark = Paint.next_mark(_mark, authority, player_id)
		_last_hl_key = ""
		authority.feedback.emit(player_id, "Paint: %s." % Paint.mark_name(_mark))
		return
	if st == null or not Beams.is_run_item(st["item"]):
		return
	var order := ["", "1_2", "1_1", "2_1"]
	_beam_pitch = order[(order.find(_beam_pitch) + 1) % order.size()]
	_beam_start = {}
	_last_hl_key = ""
	if _beam_pitch != "":
		authority.feedback.emit(player_id, "Rafter at %s: right-click its foot, then where it ends (a level end still makes a beam)." % Beams.pitch_words(_beam_pitch))
	elif Beams.can_level(str(st["item"])):
		authority.feedback.emit(player_id, "Level beam: one right-click lays it to the next thing it can rest on.")
	else:
		authority.feedback.emit(player_id, "Pitch: automatic (from where you click).")


## C with rubble: tipped loose, fitted as dry stone (DryStone), then stacked
## as a trail cairn; with a knapping stone or a stick: as a trail marker or
## not (TrailMarkers).
func _cycle_marker(item: String) -> void:
	_last_hl_key = ""
	if DryStone.fits(item):
		if not _fitted and not _marker:
			_fitted = true
		elif _fitted:
			_fitted = false
			_marker = true
		else:
			_marker = false
		var text := DryStone.mode_text(item, _fitted)
		if _marker:
			text = "Stones: stacked into a trail cairn (right-click the ground, then more stones onto it)."
		authority.feedback.emit(player_id, text)
		return
	_marker = not _marker
	if TrailMarkers.is_stick(item):
		authority.feedback.emit(player_id, "Stick: pushed into the ground as a trail marker." if _marker else "Stick: used as usual.")
	else:
		authority.feedback.emit(player_id, "Stones: stacked into a trail cairn." if _marker else "Stones: used as usual.")


## A torch or lamp in the hand or off-hand: C snuffs it (Lights).
## C with rubble: fitted as dry stone, or tipped loose (DryStone).
func fitted() -> bool:
	return _fitted


## C with a stone or stick: set as a trail marker (TrailMarkers).
func marking() -> bool:
	return _marker


## The target with the trail marker choice in it, when it applies.
func _with_marker(st: Dictionary, t: Dictionary) -> Dictionary:
	if not _marker or not TrailMarkers.marks_with(str(st["item"])) or Input.is_key_pressed(KEY_SHIFT):
		return t
	var out := t.duplicate()
	out["marker"] = true
	return out


## What C is set to, for the right-click line (CKeyHints;
## Block, question 2104).
func c_settings() -> Dictionary:
	var held = Inventory.held(authority.inventory(player_id))
	return {"inset": _inset, "roof_pitch": _roof_pitch,
		"fitted": _fitted, "marker": _marker, "mark": _mark, "beam_pitch": _beam_pitch,
		"flip": "" if held == null else BuildFlip.words(authority, player_id, str(held["item"]), _flip)}


## True when C is for the light carried: one in the main hand, or one in the
## off hand while the main hand holds nothing C sets (a beam's pitch, how
## rubble is laid...), so building by torchlight doesn't put the torch out.
func _holds_light() -> bool:
	var inv := authority.inventory(player_id)
	var st = Inventory.held(inv)
	if st != null and Lights.is_light(str(st["item"])):
		return true
	var off = Inventory.get_slot(inv, "offhand:0")
	if off == null or not Lights.is_light(str(off["item"])):
		return false
	return st == null or not CKeyHints.sets(str(st["item"]), c_settings())


## A wall panel, door or shutter in hand: placed across the middle of its
## block or flush against the far face (Block, question 82).
func _takes_inset(item: String) -> bool:
	var first := ItemDefs.places_shape(item)
	return first >= 0 and BlockRegistry.property(first, "inset") != ""


## C with a wall panel, door or shutter in hand toggles middle and flush.
func _toggle_inset() -> void:
	_inset = "flush" if _inset == "middle" else "middle"
	_last_hl_key = ""
	authority.feedback.emit(player_id, "Panels go flush against the far side of the block (lines up with a full wall)." if _inset == "flush" else "Panels go across the middle of the block.")


## Right click with a hewn beam or rafter pole. With a hewn beam and the
## pitch on automatic, one click lays a level beam (Block, question 2107).
## Otherwise the first click picks the start and the second places the run
## to where you aim (Block's two clicks); aiming at nothing cancels.
func _place_run(item: String) -> void:
	if _beam_start.is_empty() and _beam_pitch == "" and Beams.can_level(item):
		# One click: a level beam to the next thing it can rest on (Block, question 2107).
		var lt := target.duplicate()
		lt["beam_pitch"] = ""
		var lr := authority.request_place(player_id, "", lt)
		if lr.get("ok", false):
			feedback.play("place", place_sound_at(lr, lt, position), -4.0)
			feedback.play_motion("place", 0.3)
			acted.emit("request_place", lr, lt)
		_last_hl_key = ""
		return
	if _beam_start.is_empty():
		var r := Beams.pick_start(authority, player_id, target)
		if not r["ok"]:
			authority.feedback.emit(player_id, str(r["why"]))
			return
		_beam_start = {"block": r["block"], "level": r["level"], "item": item}
		_last_hl_key = ""
		authority.feedback.emit(player_id, "Start set. Right-click where it should end (aim at nothing to cancel; C changes the pitch).")
		return
	if target.get("kind", "") != "voxel":
		_beam_start = {}
		_last_hl_key = ""
		authority.feedback.emit(player_id, "Cancelled.")
		return
	var t := target.duplicate()
	t["beam_start"] = _beam_start["block"]
	t["beam_level"] = _beam_start["level"]
	t["beam_pitch"] = _beam_pitch
	var res := authority.request_place(player_id, "", t)
	if res.get("ok", false):
		_beam_start = {}
		feedback.play("place", place_sound_at(res, t, position), -4.0)
		feedback.play_motion("place", 0.3)
		acted.emit("request_place", res, t)
	_last_hl_key = ""


## Keys 1-8 / mouse wheel: hold another hotbar slot.
func select_slot(i: int) -> void:
	authority.request_select(player_id, i)
	_tool_changed()


func _physics_process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	_physics_process_step(delta)
	FrameTimes.add("player physics step", t0)   # F10 report: where frame time goes


func _physics_process_step(delta: float) -> void:
	if not input_enabled:
		return
	var input := Vector2.ZERO
	var asleep: bool = authority.vitals(player_id).get("asleep", false)
	if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED and not asleep:
		input = Vector2(
			float(KeyBinds.held("right")) - float(KeyBinds.held("left")),
			float(KeyBinds.held("back")) - float(KeyBinds.held("forward")))
		input = PadInput.with_stick(input)   # a gamepad's left stick, analog (PadInput)
	var basis_yaw := Basis(Vector3.UP, yaw)
	var wish := basis_yaw * Vector3(input.x, 0, input.y)
	if wish.length() > 1.0:
		wish = wish.normalized()
	_sprinting = false
	var on_land := false
	var in_water := false
	var stepped := 0.0   # m the body was lifted up a step this frame
	var boat := {} if flying else _boat_seat(delta)
	boating = not boat.is_empty()
	var tread := {} if flying or boating else _tread_hold(delta)
	treading = not tread.is_empty()
	var ladder := {} if flying or boating or treading else _ladder_hold(wish, delta)
	climbing = not ladder.is_empty()
	if flying:
		var vert := float(KeyBinds.held("jump")) - float(KeyBinds.held("sneak"))
		velocity = (wish + Vector3(0, vert, 0)) * FLY * (2.5 if KeyBinds.held("sprint") else 1.0)
		position += velocity * delta
	elif boating:
		# Dugout canoes (Block, question 3531): W and S paddle, A and D turn, Space gets out.
		var keys := Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED and not asleep
		_step_boat(boat, input if keys else Vector2.ZERO, keys and KeyBinds.held("jump"), delta)
	elif treading:
		# A treadwheel (Block, question 100805 (a)): you walk the treads in
		# place while the wheel turns under you; Space steps out.
		position = Treadwheels.seat_pos(tread)
		velocity = Vector3.ZERO
		on_floor = true
		if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED and not asleep and KeyBinds.held("jump"):
			authority.request_tread(player_id, false)
			_tread_left_t = 1.0
			var out_dir := Vector3(0, 0, 1) if str(tread.get("axis", "x")) == "x" else Vector3(1, 0, 0)
			position = (tread["pos"] as Vector3) + out_dir * 1.8 + Vector3(0, 0.05, 0)
	elif climbing:
		# Rope ladders (Block, question 1560): W up, S down, Space lets go.
		var keys := Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED and not asleep
		var cr := Climbing.step(mover, ladder, position, -input.y, basis_yaw * Vector3(input.x, 0, 0),
			keys and KeyBinds.held("jump"), Climbing.speed_factor(authority, player_id), delta)
		position = cr["pos"]
		velocity = cr["vel"]
		on_floor = cr["on_floor"]
		if cr["let_go"]:
			_let_go_t = 0.4
			climbing = false
	elif Swimming.is_swimming(Swimming.surface_at(world, position), position, on_floor):
		# Moving water and swimming (asked for by Block): float, Space swims up,
		# Ctrl dives, the current carries you, and Space at a bank pulls you out.
		var keys := Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED and not asleep
		in_water = true
		# Numb arms in cold water and heavy clothes slow swimming (ColdWater).
		var vit := authority.vitals(player_id)
		var sr := Swimming.step(mover, world, position, velocity, on_floor, wish,
			keys and KeyBinds.held("jump"), keys and KeyBinds.held("sneak"),
			authority.speed_factor(player_id) * ColdWater.swim_mult(vit, Inventory.worn_stacks(authority.inventory(player_id))),
			delta, ColdWater.can_climb(vit), authority.swim_drift(position))
		position = sr["pos"]
		velocity = sr["vel"]
		on_floor = sr["on_floor"]
	else:
		on_land = true
		var sneak := Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED and not asleep and holds.down(HoldToggle.SNEAK, KeyBinds.held("sneak"))
		_set_sneak(sneak)
		var sprint := holds.down(HoldToggle.SPRINT, KeyBinds.held("sprint")) and authority.can_sprint(player_id) and not sneak
		_sprinting = sprint and wish.length() > 0.1
		var speed := (SPRINT if sprint else WALK) * authority.speed_factor(player_id)
		if sneak:
			speed = WALK * AnimalSenses.sneak_speed() * authority.speed_factor(player_id)
		# A strong wind holds you back walking into it out in the open (Wind).
		_wind_t -= delta
		if _wind_t <= 0.0:
			_wind_t = 0.5
			_wind_open = authority.clock != null and Weather.exposed(world, position + Vector3(0, 1.0, 0))
			_wind_where = Weather.place(world, position)
		if _wind_open:
			speed *= Wind.walk_mult(authority.clock.hours, wish, _wind_where)
		if on_floor:
			speed *= SnowTrails.walk_ease(authority, position, wish)   # a path trodden in deep snow is easier going
		var accel := 12.0 if on_floor else 3.0
		var target_v := wish * speed
		velocity.x = lerpf(velocity.x, target_v.x, clampf(accel * delta, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, target_v.z, clampf(accel * delta, 0.0, 1.0))
		velocity.y -= GRAVITY * delta
		var may_jump := not asleep and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED
		if move_feel.jump(KeyBinds.held("jump"), may_jump, on_floor, velocity.y, delta):
			# Wading at a high bank, Space pulls you out; elsewhere it's a jump.
			velocity.y = maxf(JUMP, Swimming.climb_velocity(mover, world, position, wish, ColdWater.can_climb(authority.vitals(player_id))))
		var r := mover.move(position, velocity * delta + Swimming.wading_drift(world, position, delta), on_floor)
		position = r["pos"]
		stepped = r["stepped"]
		on_floor = r["on_floor"]
		if on_floor and velocity.y < 0.0:
			velocity.y = 0.0
		if r["hit_ceiling"] and velocity.y > 0.0:
			velocity.y = 0.0
	# The hands bob with the steps and lag behind a turn (HandCarry).
	feedback.carry.moving(yaw, pitch, Vector2(velocity.x, velocity.z).length() if on_land and on_floor else 0.0, _sprinting and on_land)
	# Falls (FallDamage): the drop from the top of the time in the air to the
	# ground or the water, but no more than the most the player was above the
	# ground under them (running down a slope), goes to the authority, which
	# works out the harm.
	var airborne := not (flying or climbing or in_water or on_floor)
	var gap := FallDamage.ground_gap(world, position, mover.half_width, FallDamage.gap_look_m()) if airborne else INF
	var drop := FallDamage.track(_fall, position, airborne, flying or climbing or soft_land, velocity.length(), delta, gap)
	soft_land = soft_land and not (on_floor or in_water or flying)
	if drop >= FallDamage.report_min_m():
		camera.position.y -= FallDamage.dip_m(drop) * GameSettings.camera_motion()   # the view dips on a hard landing and rises back
		authority.request_land(player_id, drop, position)
	if not on_land:
		_set_sneak(false)   # no sneaking while flying, climbing or swimming
		move_feel.forget_jump()
		holds.release(HoldToggle.SNEAK)
	if int(climbing) != _climb_sent:
		_climb_sent = int(climbing)   # the first frame also clears a "climbing" left in a save
		authority.request_climb(player_id, climbing)   # meters and others' view (questions 1744, 1745)
	# The eye drops while sneaking or sitting in a canoe and rises again after.
	var eye := (Canoes.eye_m(Canoes.riding(authority, player_id)) if boating else AnimalSenses.sneak_eye_m() if sneaking else EYE) * BodyBuild.reach_mult(authority, player_id)
	camera.position.y = move_feel.eye_y(camera.position.y, eye, stepped, delta)
	camera.fov = move_feel.fov(camera.fov, _sprinting, authority.load_speed_factor(player_id),
		float(GameData.carry_cfg()["slowest_speed"]), delta)
	authority.update_player_position(player_id, position)


## The treadwheel the player walks in this frame, or {} (Treadwheels).
func _tread_hold(delta: float) -> Dictionary:
	_tread_left_t = maxf(_tread_left_t - delta, 0.0)
	if _tread_left_t > 0.0:
		return {}
	return Treadwheels.riding(authority, player_id)


## The canoe the player sits in this frame, or {} (Canoes). Sitting down
## puts them on its seat, facing along it.
func _boat_seat(delta: float) -> Dictionary:
	_boat_left_t = maxf(_boat_left_t - delta, 0.0)
	if _boat_left_t > 0.0:
		return {}
	var e := Canoes.riding(authority, player_id)
	if e.is_empty():
		_boat_id = -1
		return {}
	var seat := Canoes.seat_pos(e, player_id)
	if int(e["id"]) != _boat_id:
		_boat_id = int(e["id"])
		_boat_heading = float(e.get("yaw", 0.0))
		_steer_sent = _boat_heading
		_boat_speed = 0.0
		_boat_spin = 0.0
		_boat_carry = Vector2.ZERO
		_boat_space = false
		_paddle_sent = false
		position = seat
		velocity = Vector3.ZERO
	elif not Canoes.steers(e, player_id):
		position = seat   # a boat's crew sit where it carries them (Kyle, 2026-12-24)
	elif Vector2(position.x - seat.x, position.z - seat.z).length() > 3.0:
		# Moved away some other way (a respawn): leave the canoe behind.
		authority.request_board(player_id, false)
		_boat_left_t = 1.0
		_boat_id = -1
		return {}
	return e


## One step sitting in canoe `e` (Canoes.step), or getting out with Space.
func _step_boat(e: Dictionary, input: Vector2, space: bool, delta: float) -> void:
	if not space:
		_boat_space = true
	elif _boat_space:
		var out := Canoes.exit_spot(world, mover, position, look_dir())
		authority.request_board(player_id, false)
		position = out["pos"]
		velocity = Vector3.ZERO
		on_floor = bool(out["bank"])
		boating = false
		_boat_left_t = 1.0
		_boat_id = -1
		return
	if not Canoes.steers(e, player_id):
		# A boat's crew: W paddles with the steerer, who moves the boat.
		var pad := input.y < -0.5
		if pad != _paddle_sent:
			_paddle_sent = pad
			authority.request_paddle(player_id, pad)
		velocity = Vector3.ZERO
		on_floor = true
		return
	var mult := Canoes.paddle_mult(Canoes.held_item(authority, player_id), e) * Canoes.load_mult(e) * Canoes.crew_mult(e) * HideBoats.leak_mult(e)
	var r := Canoes.step(world, e, position, _boat_heading, _boat_speed, -input.y, -input.x, mult, delta, _boat_spin, _boat_carry)
	position = r["pos"]
	_boat_heading = r["heading"]
	_boat_spin = r["spin"]
	_boat_carry = r["carry"]
	_boat_speed = r["speed"]
	velocity = Vector3(sin(_boat_heading), 0.0, cos(_boat_heading)) * _boat_speed
	on_floor = true
	_steer_t = maxf(_steer_t - delta, 0.0)
	if _steer_t <= 0.0 and absf(angle_difference(_steer_sent, _boat_heading)) > 0.02:
		_steer_t = 0.2
		_steer_sent = _boat_heading
		authority.request_steer(player_id, _boat_heading)


## The rope ladder the player holds on to this frame, or {} (Climbing).
func _ladder_hold(wish: Vector3, delta: float) -> Dictionary:
	_let_go_t = maxf(_let_go_t - delta, 0.0)
	_climb_why_t = maxf(_climb_why_t - delta, 0.0)
	if _let_go_t > 0.0:
		return {}
	var e := RopeLadders.at(entities, position)
	if e.is_empty() or ((not climbing or on_floor) and not Climbing.takes_hold(e, position, on_floor, wish)):
		return {}
	if not climbing:
		var why := Climbing.refuse(authority, player_id)
		if why != "":
			if _climb_why_t <= 0.0:
				_climb_why_t = 3.0
				authority.feedback.emit(player_id, why)
			return {}
	return e


func _lmb_down() -> bool:
	return holds.down(HoldToggle.LMB, Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))


func _rmb_down() -> bool:
	return holds.down(HoldToggle.RMB, Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))


func _use_down() -> bool:
	return holds.down(HoldToggle.USE, KeyBinds.held("use"))


func _slot() -> int:
	return Inventory.selected(authority.inventory(player_id))


## The shield in the off-hand stays up while the right click that raised it
## is held (Guard; Kyle, 2026-12-28).
func _step_guard() -> void:
	if _guard_held and (not input_enabled or Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED \
			or not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or not Guard.able(authority, player_id)):
		_guard_held = false
	if _guard_held != _guard_told:
		_guard_told = _guard_held
		authority.request_guard(player_id, _guard_held)
	feedback.guard_up = _guard_held and _cooldown <= 0.0


## Tell the authority when the sneak key is pressed or let go.
func _set_sneak(on: bool) -> void:
	if on == sneaking:
		return
	sneaking = on
	authority.request_sneak(player_id, on)


func _is_loose_target() -> bool:
	if target.get("kind", "") != "voxel":
		return false
	var mc: Vector3i = target["micro"]
	return VoxelDefs.is_loose(world.get_micro(mc.x, mc.y, mc.z))


func _process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_step(delta)
	FrameTimes.add("player", t0)   # F10 report: where frame time goes


func _process_step(delta: float) -> void:
	LiftViews.sync(camera, Lifting.held(authority, player_id), LiftViews.FIRST_PERSON)   # a basket or box in both hands (Lifting)
	if _flinch_t > 0.0:
		_flinch_t = maxf(0.0, _flinch_t - delta / _flinch_s)
		_aim_camera()
	var inv := authority.inventory(player_id)
	var held = Inventory.held(inv)
	var tid := tool_id()
	if held != null and str(held["item"]) == tid:
		tid = ItemDefs.look_id(held)   # a tool knapped from flint or obsidian is drawn in it (StoneLooks)
	var pigment := "" if held == null else str(held.get("tint", ""))
	if pigment != "" and tid == ToolDefs.HAND:
		tid = str(held["item"])
	var off = Inventory.get_slot(inv, "offhand:0")
	if tid == ToolDefs.HAND and held != null and (off != null or HandAssembly.is_piece(held)):
		tid = ItemDefs.look_id(held)   # a part held to join in the hands shows in the hand (Block, 2026-12-27)
	var stone := StoneStriking.held_look(authority, player_id)
	if stone != "":
		tid = stone   # a knapping stone shows in the hand, rougher shaped with each blow (Block, 2026-12-28)
	var work := {} if held == null or not held.has("smith") else held as Dictionary
	if not work.is_empty():
		tid = Smithing.grip(authority, player_id)   # the tongs grip the metal (Block, 2026-12-28)
	feedback.set_tool(str(held["item"]) if held != null and (Maps.is_map(str(held["item"])) or Lights.is_light(str(held["item"]))) else tid, FpHands.look_of(inv, PlayerLook.skin_look(authority.look_of(player_id))), pigment, Color.WHITE if held == null else MaterialLook.tint(held))
	feedback.set_work(work, 0.0 if work.is_empty() else Smithing.now_c(authority, work["smith"]["wp"]))
	feedback.set_offhand("" if off == null else ItemDefs.look_id(off), "" if off == null else str(off.get("tint", "")), Color.WHITE if off == null else MaterialLook.tint(off))
	feedback.set_lights(Lights.glow(authority, held), Lights.glow(authority, off))
	feedback.set_wet(WetLook.share(authority.vitals(player_id)))
	_update_target()
	HeldWork.step_holds(self, delta, inv)
	if _lmb_down() or _rmb_down():
		feedback.keep_motion()   # a held job's motion runs on (MotionFlow)
	_step_guard()
	throw_windup.step(self, Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT), delta)
	eat_hold.step(self, Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT), delta)
	_step_e_hold(delta)
	_step_e_pump(delta)
	_cooldown = maxf(0.0, _cooldown - delta)
	var in_hand := HeldStop.in_hand_of(inv)
	held_stop.step(HeldStop.LMB, _lmb_down(), in_hand)
	held_stop.step(HeldStop.E, _use_down(), in_hand)
	if not _queued_work.is_empty() and _cooldown <= 0.0:
		if input_enabled and int(target.get("id", -1)) == int(_queued_work["id"]):
			_do_work_cell(int(_queued_work["id"]), int(_queued_work["cell"]), bool(_queued_work["first"]))
		else:
			_queued_work = {}
	# A fresh hold only: finishing a join while R stays down must never undo it.
	var work_down := holds.down(HoldToggle.WORK, KeyBinds.held("work"))
	held_stop.step(HeldStop.R, work_down, in_hand)
	if not work_down:
		_apart_hold = 0.0
	elif not input_enabled or Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED or not HandAssembly.can_take_apart(authority, player_id) or authority.vitals(player_id).get("asleep", false):
		_apart_hold = -1.0
	hand_join.step(authority, player_id, input_enabled and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED \
		and work_down and _apart_hold <= 0.0 and not authority.vitals(player_id).get("asleep", false), feedback, delta)
	var active: bool = input_enabled and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED and _cooldown <= 0.0 \
		and not target.is_empty() and not authority.vitals(player_id).get("asleep", false)
	if input_enabled and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED and _cooldown <= 0.0 and work_down \
			and not authority.vitals(player_id).get("asleep", false):
		# Hold R: mark the map in hand, stroke by stroke (Maps). Shift+R with
		# no map in hand touches up a worn map in the map slot.
		var slot_map = Inventory.get_slot(authority.inventory(player_id), Inventory.MAP_SLOT)
		var touch_slot: bool = Input.is_key_pressed(KEY_SHIFT) and slot_map != null and Maps.tier_cfg(str(slot_map["item"])).has("touch")
		if (held != null and Maps.is_map(str(held["item"]))) or touch_slot:
			var rm: Dictionary
			if Input.is_key_pressed(KEY_SHIFT):
				rm = authority.request_map_touch(player_id)   # Shift+R: touch up a worn map
			else:
				rm = authority.request_map_stroke(player_id)
			holds.answered(HoldToggle.WORK, rm)
			_cooldown = float(Maps.settings()["stroke_s"]) if rm.get("ok", false) else 1.5
			if rm.get("ok", false):
				feedback.play_motion(ActionMotions.pick(tool_id(), "map"), _cooldown)
				acted.emit("request_map_stroke", rm, {})
			return
		# Hold R with one part in each hand (a head and a haft): join them
		# in the hands, no workpiece and no list (HandAssembly; Block).
		if _apart_hold >= 0.0 and HandAssembly.can_take_apart(authority, player_id):
			_apart_hold += delta
			if _apart_hold >= 0.65:
				var result := authority.request_hand_take_apart(player_id)
				holds.answered(HoldToggle.WORK, result)
				if result.get("reason", "") != "rate":
					_apart_hold = -1.0
					acted.emit("request_hand_take_apart", result, {})
			return
		if HandAssembly.match_recipe(authority, player_id) != "" and not held_stop.blocks(HeldStop.R):
			var spot := hand_join.spot()
			var asked := not HandAssembly.asks(authority, player_id).is_empty()   # held on, R leaves the optional step out
			if hand_join.working() and spot < 0 and not asked:
				return   # the hand is between the marked places: no swing until it is on one
			var hs := HandAssembly.swing_seconds(authority, player_id)
			var move := CraftStance.move_of(hand_join.piece if hand_join.working() else HandAssembly.moving_piece(authority, player_id))
			var hw := authority.request_hand_work(player_id, -1 if asked else spot)
			holds.answered(HoldToggle.WORK, hw)
			held_stop.note(HeldStop.R, hw, in_hand)
			_cooldown = 0.05 if hw.get("reason", "") in ["rate", "spot"] else (maxf(hs, 0.3) if hw.get("ok", false) or hw.get("pending", false) else 1.5)
			if asked:
				acted.emit("request_hand_work", hw, {})
			elif hw.get("ok", false) or hw.get("pending", false):
				if hand_join.working():
					feedback.joint_stroke()
					feedback.stance.stroke(move, hs, hand_join.hand_at(), Basis.IDENTITY, false)
					feedback.stance.jolt(func() -> Node3D: return hand_join)
					feedback.effects(hw, {"position": eye_position() + look_dir() * 0.5})
					hand_join.refresh()
				else:
					feedback.play_motion(ActionMotions.pick("hands", "join"), _cooldown)
					ProcessSounds.play(feedback, hw, eye_position() + look_dir() * 0.5)
				acted.emit("request_hand_work", hw, {})
			return
	if HeldWork.rmb(self, held):
		return   # held right click: wheel, grindstone, harpoon line, spindle
	if input_enabled and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED and _cooldown <= 0.0 \
			and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and _lmb_down() and not holds.latched(HoldToggle.LMB) \
			and not _use_down() and not target.has("cell") and _wants_line_strike() \
			and not authority.vitals(player_id).get("asleep", false):
		_thrust(held)
		return
	if active and _use_down() and target.get("kind", "") == "water":
		# Hold E at water: drink sip by sip.
		var rd := authority.request_drink(player_id, target["micro"])
		holds.answered(HoldToggle.USE, rd)
		_cooldown = float(Survival.cfg("hydration")["sip_seconds"])
		if rd.get("ok", false):
			feedback.play("place", target["position"], -10.0)
			feedback.play_motion("drink", _cooldown)
			acted.emit("request_drink", rd, {})
	elif active and _use_down() and not _lmb_down() \
			and _is_loose_target() and not held_stop.blocks(HeldStop.E) and not held_stop.moved(HeldStop.E, target, in_hand):
		# Hold E: scoop loose material with the free hand, whatever is held.
		var wait_h := authority.swing_seconds(player_id, target, true)
		var th := target
		var rh := authority.request_scoop(player_id, th)
		holds.answered(HoldToggle.USE, rh)
		held_stop.note(HeldStop.E, rh, in_hand)   # no room: say it once and stop (T-0137)
		_cooldown = wait_h if wait_h > 0.0 else 0.3
		feedback.on_swing(rh, th, _cooldown, "scoop")
		swing_result.emit(rh, th)
		_last_hl_key = ""
	elif active and _lmb_down() and target.has("cell") and not _hand_work_target().is_empty():
		pass   # weaving and coiling go one click at a time (_work_cell)
	elif active and _lmb_down() and target.has("cell") and not held_stop.blocks(HeldStop.LMB) \
			and not held_stop.moved(HeldStop.LMB, target, in_hand):
		# Strike the aimed cell of a workpiece where it lies (Block).
		var tw := target
		var wwait := authority.swing_seconds(player_id, tw)
		var rw := authority.request_craft_strike(player_id, int(tw["id"]), int(tw["cell"]))
		holds.answered(HoldToggle.LMB, rw)
		held_stop.note(HeldStop.LMB, rw, in_hand)
		_cooldown = wwait if wwait > 0.0 else 0.3
		if rw.get("reason", "") == "rate":
			_cooldown = 0.05
		var we := entities.get_entity(int(tw["id"]))
		if not we.is_empty():
			rw["look"] = CraftLook.kind_of(we)
			rw["color"] = EntityViews.item_color(we["src"])
		feedback.on_swing(rw, tw, _cooldown)
		swing_result.emit(rw, tw)
		_last_hl_key = ""
	elif active and (_applies_on() or (_lmb_down() and not held_stop.blocks(HeldStop.LMB) \
			and not held_stop.moved(HeldStop.LMB, target, in_hand))):   # aim moved to another thing: a fresh press for it (2026-12-24 playtest)
		if int(target.get("spot", 0)) < 0:
			_between_spots(delta)   # sweeping between the marked places: no swing, and the hold goes on
			return
		_no_spot_t = 0.0
		_over_at = -1
		var wait := authority.swing_seconds(player_id, target)
		var t := target
		var move := CraftStance.move_of(entities.get_entity(int(t["id"]))) if t.get("kind", "") == "entity" else ""
		var res := authority.request_swing(player_id, t)
		holds.answered(HoldToggle.RMB if _applying.x >= 0 else HoldToggle.LMB, res)
		held_stop.note(HeldStop.LMB, res, in_hand)   # already burning, nothing to do: say it once and stop (T-0137)
		_cooldown = wait if wait > 0.0 else 0.3
		if res.get("reason", "") in ["spot", "rate"]:
			_cooldown = 0.05   # that place was just done (a co-op client hears it a moment later), or the next step's swing is slower than the last
			return
		if not feedback.craft_swing(move, res, t, _cooldown):
			feedback.on_swing(res, t, _cooldown)
		swing_result.emit(res, t)
		_last_hl_key = ""   # redraw highlight with new damage


## Holding left click on a piece worked by hand moves with the aim on none of
## its marks: after a second say what to do, once a hold.
func _between_spots(delta: float) -> void:
	if target.has("over"):   # a scraper held on clean skin (question 109103)
		_no_spot_t = 0.0
		if int(target["over"]) != _over_at:
			_over_at = int(target["over"])
			_over_t = 0.0
		_over_t += delta
		if _over_t >= OVER_S:
			_over_t = 0.0
			var t := {"kind": "entity", "id": int(target["id"]), "spot": _over_at, "over": true, "position": target["position"], "normal": Vector3i.UP}
			var move := CraftStance.move_of(entities.get_entity(int(t["id"])))
			var res := authority.request_swing(player_id, t)
			if res.get("ok", false):
				if not feedback.craft_swing(move, res, t, 0.4):
					feedback.on_swing(res, t, 0.4)
				_last_hl_key = ""
		return
	_over_at = -1
	var was := _no_spot_t
	_no_spot_t += delta
	if was < 1.0 and _no_spot_t >= 1.0:
		authority.feedback.emit(player_id, "Aim at the gold mark on the piece and sweep along from there.")


## A piece worked by hand moves: put the marked place under the look line in
## the target ("spot", -1 for none). A sweep that slips off the piece for a
## moment while left click is held stays on it (question 109101).
func _aim_spot(t: Dictionary, origin: Vector3, dir: Vector3) -> Dictionary:
	var held := _lmb_down() or _applying.x >= 0
	if not held:
		_sweep_id = -1
		_no_spot_t = 0.0
	var id := int(t["id"]) if t.get("kind", "") == "entity" else -1
	var e := entities.get_entity(id) if id >= 0 else {}
	if e.get("type", "") == "workpiece" and Workpieces.asks(authority, player_id, e):
		_sweep_id = -1
		return t   # an optional step to say yes or no to first: no marks yet
	if ClayForm.applies(e):
		return t   # one click a piece, not a sweep
	if e.get("type", "") != "workpiece" or not HandMoves.applies(e):
		if _sweep_id < 0:
			return t
		id = _sweep_id
		e = entities.get_entity(id)
		if e.is_empty() or not HandMoves.applies(e) or not HandMoveModels.near(e, origin, dir):
			_sweep_id = -1
			return t
		t = {"kind": "entity", "id": id, "distance": origin.distance_to(e["pos"]), "position": e["pos"], "normal": Vector3i.UP}
	_sweep_id = id if held else -1
	if held:
		feedback.stance.keep(0.15)   # the hands stay at the work between strokes
	var got := HandMoveModels.aim(e, HandMoveModels.place(e), origin, dir)
	t["spot"] = int(got.get("spot", -1))
	if got.has("over"):
		t["over"] = int(got["over"])
	t["position"] = got.get("pos", t["position"])
	return t


## Left click with a spear, leister or harpoon thrusts (Thrust) when an
## animal is on the thrust line, or nothing else is aimed at (the air, water);
## at a block or another thing in reach it swings as before. Any other tool,
## or bare hands, strikes along the same line (Block, question 912) at the
## air, or at an animal within the aim slack that is nearer than what the
## crosshair is on; with the crosshair on the animal itself it strikes it as
## before (request_swing).
func _wants_line_strike() -> bool:
	var item := tool_id()
	if not Thrust.can_strike_line(item):
		return false
	var thrusts := Thrust.can_thrust(item)
	var kind := str(target.get("kind", ""))
	if kind == "" or (kind == "water" and thrusts):
		return true
	if kind == "entity" and entities.get_entity(int(target["id"])).get("type", "") == "animal":
		return thrusts or Weapons.own_reach(item)   # an axe or knife swings short of an animal too far off
	var f := Thrust.find(world, entities, eye_position(), look_dir(), item)
	if not f.is_empty() and float(f["distance"]) <= float(target.get("distance", INF)) + 0.5:
		return true
	# PvP (Kyle, 2026-12-28): another player in front of what is aimed at takes the blow.
	var pf := Pvp.find(authority, player_id, eye_position(), look_dir(), minf(Thrust.reach_m(item), float(target.get("distance", INF)) + 0.5))
	return not pf.is_empty()


func _thrust(held) -> void:
	var item := tool_id()
	var q := float(held.get("q", -1.0)) if held != null else -1.0
	var rt := authority.request_thrust(player_id, look_dir())
	# A sprint thrust takes longer to recover from (question 911): the host
	# says how long; a co-op client guesses from its own sprint until it hears.
	_cooldown = float(rt.get("recover_s", Thrust.recover_seconds(item, q, rt.get("pending", false) and _sprinting)))
	if rt.get("reason", "") == "rate":
		_cooldown = 0.05
	elif not rt.get("ok", false) and not rt.get("pending", false):
		_cooldown = 0.5
	var at: Vector3 = rt.get("position", eye_position() + look_dir() * Thrust.reach_m(item))
	var tt := {"position": at, "normal": Vector3i(roundi(-look_dir().x), 0, roundi(-look_dir().z))}
	feedback.on_swing(rt, tt, _cooldown)
	acted.emit("request_thrust", rt, tt)
	_last_hl_key = ""   # redraw the highlight


func _update_target() -> void:
	var origin := eye_position()
	var dir := look_dir()
	var reach := BodyBuild.reach_m(authority, player_id)   # taller, further (BodyBuild)
	var vt := VoxelRaycast.cast(world, origin, dir, reach)
	var et := entities.raycast(origin, dir, reach)
	if not et.is_empty() and Mushrooms.hidden(entities.get_entity(et["id"]), authority.clock.hours):
		et = {}   # a mushroom stand out of season: nothing there to aim at
	# (the sea's top cells that the tide has left are no water to aim at)
	var wt := VoxelRaycast.cast(world, origin, dir, reach, true, true)
	var t := {}
	var water_first: bool = wt.get("hit", false) and wt["material"] == VoxelDefs.WATER \
		and (not vt.get("hit", false) or wt["distance"] < vt["distance"]) \
		and (et.is_empty() or wt["distance"] < et["distance"]) \
		and not _reach_under_water(et, vt)
	if water_first:
		t = {"kind": "water", "micro": wt["micro"], "normal": wt["normal"], "distance": wt["distance"],
			"position": wt["position"]}
	elif not et.is_empty() and (not vt.get("hit", false) or et["distance"] < vt["distance"]):
		t = {"kind": "entity", "id": et["id"], "distance": et["distance"], "position": et["position"],
			"normal": Vector3i(roundi(-dir.x), 0, roundi(-dir.z))}
		var we := entities.get_entity(et["id"])
		if we.get("type", "") == "item":
			t["ground_item"] = true   # Q sets a thing down on this pile (set_down_at)
		if we.get("type", "") == "workpiece" and ClayForm.applies(we):
			t["clay"] = true
			t["cell"] = ClayMoveModels.cell_at(we, origin, dir)   # clay formed as a coil pot is (ClayForm)
		elif we.get("type", "") == "workpiece" and HandWorkModels.handles(we):
			# Weaving and coil pots where they lie (Block, questions 781 and
			# 782): the aimed crossing, or the cell beside the pot.
			var hc := HandWorkModels.cell_at(we, origin, dir)
			if hc >= 0:
				t["cell"] = hc
				t["position"] = HandWorkModels.cell_center(we, hc, dir)
		elif we.get("type", "") == "workpiece" and Smithing.handles(we):
			# Hot metal: the part of it aimed at (Smithing; Block, 2026-12-28).
			var sc := SmithModels.cell_at(we, origin, dir)
			if sc >= 0:
				t["cell"] = sc
				t["position"] = SmithModels.cell_center(we, sc)
		elif we.get("type", "") == "workpiece":
			# Knapping and carving where it lies (Block): the aimed cell.
			var wc := WorkpieceModels.cell_at(we, origin, dir)
			if wc >= 0:
				t["cell"] = wc
				t["position"] = WorkpieceModels.cell_box(we, wc).get_center()
	elif vt.get("hit", false):
		t = {"kind": "voxel", "micro": vt["micro"], "normal": vt["normal"], "distance": vt["distance"],
			"material": vt["material"], "position": vt["position"]}
	t = _aim_spot(t, origin, dir)
	var key := str(t.get("kind", "")) + str(t.get("micro", "")) + str(t.get("id", "")) + str(t.get("normal", "")) + str(t.get("cell", "")) + (":s%d:%d" % [int(t["spot"]), _spot_state(int(t["id"]))] if t.has("spot") else "")
	if t.has("cell") and ClayForm.applies(entities.get_entity(int(t["id"]))):
		key += ":f%d" % _spot_state(int(t["id"]))
	if _coil_in_view(t):
		key += ":%d" % roundi(atan2(dir.x, dir.z) * 12.0)   # the pot's outline turns to face you
	if t.get("kind", "") == "voxel" and Tamping.wants(authority, player_id, t["micro"]):
		key += ":" + str(Tamping.patch(authority, player_id, t))   # the rammer's patch moves with the look line
	target = t
	var st = Inventory.held(authority.inventory(player_id))
	_ghost = {}
	if st != null and _beam_start.is_empty() and not t.is_empty():
		_ghost = PlaceGhost.plan(authority, player_id, st, place_target(st))
		if not _ghost.is_empty():
			key += ":" + str(_ghost["sig"])   # redrawn when where it goes, or whether it can, changes
	var hk := "" if st == null else str(st["item"]) + ":" + str(Inventory.count_item(authority.inventory(player_id), str(st["item"])))
	_highlight.visible = not hand_join.working()   # no outline on the ground behind a piece held up
	if _highlight.position != -WorldOrigin.at():
		_highlight.position = -WorldOrigin.at()   # the floating origin moved under an outline that stays as it is
	if key != _last_hl_key or hk != _held_key:
		var moved := key != _last_hl_key
		_last_hl_key = key
		_held_key = hk
		_draw_highlight()
		if moved:
			target_changed.emit(t)


## How far a piece worked by hand moves is, so its marks are drawn again when
## a stroke lands (a co-op client's a moment later, a friend's too).
func _spot_state(id: int) -> int:
	var e := entities.get_entity(id)
	return int(e.get("stage", 0)) * 1000 + int(e.get("hits", 0)) * 10 + int(e.get("lay", 0))


## True when the aim goes through the water's surface to a thing in the water
## (a plant growing in it, an item lying on the bed, a fish) instead of
## stopping at the water (asked for by Kyle, 2026-12-23): fish and carcasses
## always, anything else unless the hand holds something that works the water
## itself (a container to fill, a pan or a sluice). The thing must be nearer
## than the bed, so nothing beyond the ground is reached.
func _reach_under_water(et: Dictionary, vt: Dictionary) -> bool:
	if et.is_empty() or (vt.get("hit", false) and float(et["distance"]) >= float(vt["distance"])):
		return false
	if entities.get_entity(et["id"]).get("type", "") in ["animal", "carcass"]:
		return true   # fish under the surface stay targetable (M4.1 spearing)
	var st = Inventory.held(authority.inventory(player_id))
	if st == null:
		return true
	var item := str(st["item"])
	return not (WaterContainers.holds_water(item) or Panning.is_pan(item) or Sluices.is_sluice_item(item))


## True when a coil pot is aimed at or previewed: its outline stands on a
## plane facing the player, so it is redrawn as the view turns.
func _coil_in_view(t: Dictionary) -> bool:
	if not outline_preview.is_empty():
		return HandWorkModels.is_coil(outline_preview)
	if t.get("kind", "") != "entity":
		return false
	return HandWorkModels.is_coil(entities.get_entity(int(t["id"])))


func _draw_highlight() -> void:
	_hl_mesh.clear_surfaces()
	_fill_mesh.clear_surfaces()
	_fill_node.position = -WorldOrigin.at()
	# Drawn in world coordinates on a top-level node: moved back by the
	# floating origin (WorldOrigin), since it doesn't follow main.
	_highlight.position = -WorldOrigin.at()
	if target.is_empty() and _beam_start.is_empty() and outline_preview.is_empty():
		return
	_hl_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	if not _beam_start.is_empty():
		_draw_run_preview()
	if not outline_preview.is_empty():
		if HandWorkModels.is_weave(outline_preview):
			_lines(HandWorkModels.weave_lines(outline_preview, true)["row"], Color(1.0, 0.82, 0.3, 1.0))   # the mat's edge
		elif HandWorkModels.is_coil(outline_preview):
			_lines(HandWorkModels.coil_outline(outline_preview, look_dir()), Color(1.0, 0.82, 0.3, 1.0))   # the pot's wall
		else:
			_outline(outline_preview, true)   # the blank's edge, then the outline in it
			_outline(outline_preview)
		_hl_mesh.surface_end()
		return
	if target.is_empty():
		_hl_mesh.surface_end()
		return
	_draw_ghost()
	# What a left click works on: yellow, deepening to orange as work on it
	# accumulates (not red: red means a piece can't go there; aim-outlines.md).
	var prog := authority.work_progress(player_id, target)
	var col := OutlineColours.work(prog)
	if target["kind"] == "water":
		var wc: Vector3i = target["micro"]
		_box(AABB(Vector3(wc) * 0.5, Vector3.ONE * 0.5).grow(0.008), Color(0.5, 0.8, 1.0, 0.8))
	elif target["kind"] == "voxel":
		var mc: Vector3i = target["micro"]
		var b := Vector3(mc.x >> 1, mc.y >> 1, mc.z >> 1)
		if ToolDefs.can_cut(tool_id(), world.get_block(mc.x >> 1, mc.y >> 1, mc.z >> 1)):
			_box(AABB(b, Vector3.ONE).grow(0.012), col)
		else:
			_box(AABB(Vector3(mc) * 0.5, Vector3.ONE * 0.5).grow(0.008), col)
			if Tamping.wants(authority, player_id, mc):
				# A rammer swing packs a 2 by 2 patch: outline the other cells it will pack.
				for pc in Tamping.patch(authority, player_id, target):
					if pc != mc:
						_box(AABB(Vector3(pc) * 0.5, Vector3.ONE * 0.5).grow(0.008), col)
	else:
		var e := entities.get_entity(target["id"])
		if target.has("spot"):
			# Only its marks, a surface of their own (one with no lines can't be ended).
			_hl_mesh.surface_add_vertex(e["pos"])
			_hl_mesh.surface_add_vertex(e["pos"])
			_hl_mesh.surface_end()
			HandMoveModels.draw_marks(_hl_mesh, e, HandMoveModels.place(e), int(target["spot"]))
			return
		if target.has("cell") and ClayForm.applies(e):
			_hl_mesh.surface_add_vertex(e["pos"])
			_hl_mesh.surface_add_vertex(e["pos"])
			_hl_mesh.surface_end()
			HandMoveModels.draw_clay(_hl_mesh, e, int(target["cell"]), eye_position())
			return
		if e.get("type", "") == "workpiece" and HandWorkModels.is_weave(e):
			_weave_marks(e)
		elif e.get("type", "") == "workpiece" and HandWorkModels.is_coil(e):
			_coil_marks(e)
		elif e.get("type", "") == "workpiece" and Smithing.handles(e):
			_forge_marks(e)
		elif e.get("type", "") == "workpiece" and str(Crafting.recipe_of(e).get("kind", "")) == "pattern":
			_outline(e)
			if target.has("cell"):
				_workpiece_cell(e, int(target["cell"]))
		elif e.get("type", "") == "log":
			_corners(TreeLogic.log_corners(e), col)
		elif e.get("type", "") == "item":
			_corners(ItemPick.corners(e, 0.02), col)   # turned with its model
		elif not e.is_empty():
			var ln := AimShapes.outline(e, 0.02)   # the shape it is aimed at by, turned with it
			if ln.is_empty():
				_box(entities.aim_box(e).grow(0.02), col)
			else:
				_lines(ln, col)
	_hl_mesh.surface_end()
	RockMark.draw(_hl_mesh, authority, player_id, target)


## The aimed cell of a workpiece: white when it can be struck now (on the
## edge, outside the outline), amber or red by the risk to the outline, dim
## when it can't be struck.
func _workpiece_cell(e: Dictionary, i: int) -> void:
	var w := int(e["w"])
	var x := i % w
	var y := i / w
	var c := Color(1, 1, 1, 0.3)
	if Crafting.refuse_strike(e, i) == "" and Crafting.on_edge(e, x, y):
		c = Color(1, 1, 1, 0.95)
		var ht := authority.held_tool(player_id)
		var lv := authority.skill_level(player_id, Skills.kind_of(Crafting.recipe_of(e)))
		var risk := float(Crafting.strike_risk(e, i, ht[1], lv, ht[0])["outline"])
		if risk >= CraftInWorld.RISK_RED:
			c = OutlineColours.risk(true)
		elif risk >= CraftInWorld.RISK_AMBER:
			c = OutlineColours.risk(false)
		if Crafting.outline(e, x, y) == "#":
			c = Color(1.0, 0.85, 0.35, 0.55)   # part of the outline: striking it is a mistake
	_box(WorkpieceModels.cell_box(e, i).grow(0.004), c)


## Metal being forged: the goal's outline in gold round the parts not right
## yet, faint where they are, and the aimed place boxed: white when a blow
## there moves the metal, dim when it can't.
func _forge_marks(e: Dictionary) -> void:
	var ln := SmithModels.goal_lines(e)
	for g: float in [0.0015, 0.0085, 0.01]:
		_lines(SmithModels.goal_lines(e, g)["want"], Color(0.12, 0.06, 0.02, 1.0))   # a dark edge each side: gold alone is lost on yellow-hot metal
	for g: float in [0.0035, 0.005, 0.0065]:
		_lines(SmithModels.goal_lines(e, g)["want"], Color(1.0, 0.82, 0.3, 1.0))
	_lines(ln["want"], Color(1.0, 0.82, 0.3, 1.0))
	_lines(ln["right"], Color(1.0, 0.82, 0.3, 0.35))
	if StepGuide.helping():
		var next := Smithing.next_cell(e)
		if next >= 0:
			_lines(SmithModels.cell_lines(e, next), Color(0.55, 0.8, 1.0, 1.0))
	if not target.has("cell"):
		return
	var can := Smithing.strike_refusal(authority, e) == "" and Smithing.tool_refusal(e, Inventory.held(authority.inventory(player_id))) == "" and Smithing.would(e, int(target["cell"]), tool_id()) == ""
	_lines(SmithModels.cell_lines(e, int(target["cell"])), Color(1, 1, 1, 0.95 if can else 0.3))


## A weave where it lies: the row being worked framed in gold, the
## pattern's mark on each crossing still to weave in it (gold bar across:
## over; pale blue mark along the stake: under), and the aimed crossing boxed
## in the colour of what it wants, dim when it can't be woven now.
func _weave_marks(e: Dictionary) -> void:
	var ln := HandWorkModels.weave_lines(e)
	_lines(ln["row"], Color(1.0, 0.82, 0.3, 0.9))
	_lines(ln["over"], Color(1.0, 0.85, 0.35, 1.0))
	_lines(ln["under"], Color(0.55, 0.8, 1.0, 1.0))
	if not target.has("cell"):
		return
	var i := int(target["cell"])
	var c := Color(1, 1, 1, 0.3)
	if Weaving.refuse(e, i) == "":
		c = Color(1.0, 0.85, 0.35, 1.0) if Weaving.target(Crafting.recipe_of(e), e, i) == "X" else Color(0.55, 0.8, 1.0, 1.0)
	_box(HandWorkModels.crossing_box(e, i).grow(0.003), c)


## A coil pot where it stands: the wall's outline dashed in gold on the
## plane facing you, and the coil a left click would lay as a ring at its
## height (white when it matches the outline, amber when the wall would be
## uneven, red when it sags out over the coil below). When the last coil
## still wants smoothing in, a pale blue ring marks it.
func _coil_marks(e: Dictionary) -> void:
	var dir := look_dir()
	_lines(HandWorkModels.coil_outline(e, dir), Color(1.0, 0.82, 0.3, 0.9))
	var n := Coiling.laid_count(e)
	if Coiling.needs_join(e, n - 1):
		_lines(HandWorkModels.coil_ring(e, n - 1, int(e["laid"][n - 1]), false), Color(0.55, 0.8, 1.0, 0.9))
	if not target.has("cell"):
		return
	var i := int(target["cell"])
	if Coiling.refuse(e, i, true) != "":
		return
	var r := Crafting.recipe_of(e)
	var half := Coiling.half_at(e, i)
	var c := Color(1, 1, 1, 0.95)
	if half != Coiling.target_half(r, n):
		c = OutlineColours.risk(false)
	if n > 0 and half > int(e["laid"][n - 1]) + 1:
		c = OutlineColours.risk(true)
	_lines(HandWorkModels.coil_ring(e, n, half), c)


func _lines(pts: PackedVector3Array, c: Color) -> void:
	for p in pts:
		_hl_mesh.surface_set_color(c)
		_hl_mesh.surface_add_vertex(p)


## The outline to keep, a dashed gold line on the piece itself (knapping and
## carving in the world; WorkpieceModels.outline_lines).
func _outline(e: Dictionary, rim := false) -> void:
	var pts := WorkpieceModels.outline_lines(e, rim)
	var c := Color(1.0, 0.82, 0.3, 1.0) if not rim else Color(1, 1, 1, 0.45)
	for p in pts:
		_hl_mesh.surface_set_color(c)
		_hl_mesh.surface_add_vertex(p)


## The run that a second click would place, in green, or in red when it
## can't go there (the start alone when you aim at nothing).
func _draw_run_preview() -> void:
	var start: Vector3i = _beam_start["block"]
	var plan := Beams.plan_to(authority, player_id, str(_beam_start["item"]), start, str(_beam_start["level"]), _beam_pitch, target)
	var good: bool = plan["ok"]
	var col: Color = OutlineColours.ok() if good else OutlineColours.no()
	var blocks: Array = plan["blocks"]
	var states: Array = plan["states"]
	if blocks.is_empty():
		_ghost_box(AABB(Vector3(start), Vector3.ONE).grow(-0.3), col, good)
	for i in blocks.size():
		var parts: Array = []
		for sb in VoxelDefs.shape_boxes(int(states[i])):
			parts.append(AABB(Vector3(blocks[i]) + sb.position, sb.size))
		for bx in PlaceGhost.merged(parts):   # one box a block: a sloping run isn't one box
			_ghost_box((bx as AABB).grow(0.01), col, good)
	var why := str(plan.get("why", ""))
	if why != _beam_why:
		_beam_why = why
		if why != "":
			authority.feedback.emit(player_id, why)


## The building piece a right-click would place, outlined where it would
## go: green when it can, red when it can't (the reason is in the crosshair
## box's right-click line; PlaceGhost).
func _draw_ghost() -> void:
	if _ghost.is_empty():
		return
	var good: bool = _ghost["ok"]
	var col: Color = OutlineColours.ok() if good else OutlineColours.no()
	var solids: Array = _ghost.get("solids", [])
	var line := col
	if not solids.is_empty():
		line = Color(col.r, col.g, col.b, col.a * 0.22)   # the copy is the main look: only a faint frame round it (Block, 2026-12-28)
	for bx in _ghost["boxes"]:
		_ghost_box((bx as AABB).grow(0.01), line, good)
	if not solids.is_empty():
		var tint := Color(col.r, col.g, col.b, 0.045 if good else 0.04)
		_fill_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		PlaceGhost.fill(_fill_mesh, solids, tint)
		_fill_mesh.surface_end()


## One place outline: a "can't" box is drawn twice in the colour-blind sets
## (a second box a little inside), so it differs in shape, not only colour.
func _ghost_box(a: AABB, col: Color, good: bool) -> void:
	if good:
		_box(a, col)
		return
	for b in OutlineColours.no_boxes(a):
		_box(b as AABB, col)


func _box(a: AABB, c: Color) -> void:
	var p := a.position
	var s := a.size
	var corners := []
	for i in 8:
		corners.append(p + Vector3(s.x * (i & 1), s.y * ((i >> 1) & 1), s.z * ((i >> 2) & 1)))
	_corners(corners, c)


## Box edges between 8 corners, indexed by bits x (1), y (2), z (4).
func _corners(corners: Array, c: Color) -> void:
	for e in [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]]:
		_hl_mesh.surface_set_color(c)
		_hl_mesh.surface_add_vertex(corners[e[0]])
		_hl_mesh.surface_set_color(c)
		_hl_mesh.surface_add_vertex(corners[e[1]])


## An emote from the wheel (Emotes): the host checks it and shows it to the
## others (NetSession.ACTIONS); here only the held item moves, in first person.
func emote(id: String) -> void:
	var res := authority.request_emote(player_id, id)
	if not res.get("ok", false):
		return
	feedback.play_motion(Emotes.motion_of(id), Emotes.seconds(id))
	acted.emit("request_emote", res, {})


## The target a right-click with stack `st` sends: the aimed target with
## the settings C chose for the held item (panel inset, roof corners, paint
## mark, fitted stones) and Shift's lay. The place preview (PlaceGhost)
## plans with the same target.
func place_target(st: Dictionary) -> Dictionary:
	var pt := target.duplicate()
	if _flip and BuildFlip.ways(authority, player_id, str(st["item"])).size() > 1:
		pt["flip"] = true
	if _takes_inset(str(st["item"])):
		pt["inset"] = _inset
	if Paint.is_paint(str(st["item"])):
		pt["mark"] = _mark
	if Roofs.is_cover_item(str(st["item"])):
		pt["roof_pitch"] = _roof_pitch
	if _fitted and DryStone.fits(str(st["item"])) and not Input.is_key_pressed(KEY_SHIFT):
		pt["fitted"] = true
	if _marker and TrailMarkers.marks_with(str(st["item"])) and not Input.is_key_pressed(KEY_SHIFT):
		pt["marker"] = true   # a trail cairn or marker stick (TrailMarkers)
	if Beams.is_run_item(str(st["item"])):
		pt["beam_pitch"] = _beam_pitch   # "" with a hewn beam: one click lays it level (PlaceGhost)
	if Input.is_key_pressed(KEY_SHIFT):
		pt["lay"] = true   # clay or rubble: lay it down to craft with (Workpieces.wants)
	return pt


## The see-through preview of the building piece a right-click would place,
## green or red with the reason (PlaceGhost; {} when none).
func place_ghost() -> Dictionary:
	return _ghost


## Right click: place one of the selected hotbar item, or lay craftable
## stock down as a workpiece.
func _place() -> void:
	if Lifting.is_lifting(authority, player_id):
		# Right click with a basket or box in both hands sets it down where
		# you aim, or onto a hauler or boat (Lifting).
		var rd := authority.request_lift_down(player_id, target)
		if rd.get("ok", false):
			feedback.play("place", place_sound_at(rd, target, position), -4.0)
			feedback.play_motion("place", 0.3)
			acted.emit("request_place", rd, target)
			_last_hl_key = ""
		return
	if eat_hold.start(self):
		return   # held, it is eaten; let go sooner, it was a tap (EatHold; Block, 2026-12-28)
	tap_right_click()


## What one right click does with whatever is in hand, food included.
func tap_right_click() -> void:
	if _work_cell(false) or _move_outline():
		return
	if RightClick.lifts_work(authority, player_id, target):
		var rl := authority.request_take_up(player_id, target)   # metal off the anvil or out of the coals, in tongs (Block, 2026-12-28)
		if rl.get("ok", false):
			feedback.play("place", target.get("position", position), -8.0)
			feedback.play_motion("place", 0.35)
			acted.emit("request_take_up", rl, target)
			_last_hl_key = ""
		return
	if Guard.wants(authority, player_id, target, Input.is_key_pressed(KEY_SHIFT)):
		_guard_held = true   # held right click raises the shield (_step_guard)
		return
	var st = Inventory.held(authority.inventory(player_id))
	if RightClick.picks_up(authority, target, Input.is_key_pressed(KEY_SHIFT), player_id, st):
		_tap_e()   # right click on a thing lying on the ground picks it up, as E does (Block, 2026-12-26); Shift+right click is the old right click
		return
	if not Input.is_key_pressed(KEY_SHIFT) and ColdStores.wants(authority, player_id, st, target):
		var rs := authority.request_place(player_id, "", target)   # pack snow into a pit or cellar (question 4303)
		if rs.get("ok", false):
			feedback.play("place", target["position"], -4.0)
			feedback.play_motion(ActionMotions.pick("hands", "gather"), float(ColdStores.cfg()["pack_s"]))
			_cooldown = float(ColdStores.cfg()["pack_s"])
			acted.emit("request_place", rs, target)
			_last_hl_key = ""
		return
	var into := RightClick.target_takes(authority, target)   # fed, hung or put in, not thrown
	if st != null and Spinning.is_spindle(str(st["item"])) and not RightClick.target_type(authority, target) in ["fire", "woodpile", "storage"]:
		holds.latch(HoldToggle.RMB, _slot())
		return   # held right click spins (_process; Spinning)
	if st != null and HarpoonLines.is_line_tool(str(st["item"])) and HarpoonLines.holding(authority, player_id):
		holds.latch(HoldToggle.RMB, _slot())
		return   # held right click hauls the line in (_process; HarpoonLines)
	if st == null and HeldWork.wheel(self) >= 0:
		holds.latch(HoldToggle.RMB, _slot())
		return   # held right click at a great wheel spins (_process; SpinningWheels)
	if st != null and HeldWork.grindstone(self) >= 0:
		holds.latch(HoldToggle.RMB, _slot())
		return   # held right click at a grindstone grinds the tool in hand (_process; Grindstones)
	if st == null and RightClick.target_type(authority, target) == "fire" \
			and Bloomery.wants_air(entities.get_entity(int(target["id"]))):
		var ra := authority.request_place(player_id, "", target)   # the bloomery's tuyere: closed, half, wide open (question 98702)
		if ra.get("ok", false):
			feedback.play_motion("place", 0.3)
			acted.emit("request_place", ra, target)
		return
	var lays := RightClick.lays(authority, st, target, Input.is_key_pressed(KEY_SHIFT))   # laid to craft with, not built or thrown
	if st != null and (Hunting.can_throw(st["item"]) or Hunting.can_shoot(st["item"])) and not into and not lays and throw_windup.start(self, st):
		return   # the arm goes back; it flies when right click is let go (ThrowWindup)
	if st != null and (Hunting.can_throw(st["item"]) or Hunting.can_shoot(st["item"])) and not into and not lays:
		# Right-click a throwing stick or spear: throw it where you look; a bow
		# or spear-thrower shoots an arrow or dart.
		var rt := authority.request_throw(player_id, look_dir())
		if rt.get("ok", false):
			feedback.play_motion(ActionMotions.pick(str(st["item"]), "shoot" if Hunting.can_shoot(st["item"]) else "throw"), 0.6)
			acted.emit("request_throw", rt, {})
			_last_hl_key = ""
		return
	if st == null or not RightClick.sends(authority, player_id, st["item"], _with_marker(st, target)):
		authority.feedback.emit(player_id, CraftWhy.right_click(authority, player_id, st))
		return
	if RightClick.runs(authority, st, target, Input.is_key_pressed(KEY_SHIFT), not _beam_start.is_empty()):
		_place_run(st["item"])
		return
	var pt := place_target(st)
	var res := authority.request_place(player_id, "", pt)
	if res.get("ok", false):
		# Not every right-click use says where it happened (storing, treating,
		# smoking bees...): the sound then comes from what was aimed at.
		if not ProcessSounds.handles(res):   # a hand job (pouring, mixing) sounds as itself
			feedback.play("place", place_sound_at(res, pt, position), -4.0)
		MaterialCues.after(feedback, res, place_sound_at(res, pt, position))   # wood snaps or hisses
		feedback.play_motion("place", 0.3)
		acted.emit("request_place", res, pt)
		_last_hl_key = ""


## Where a successful request_place's sound plays: the result's position,
## else the aimed-at target's, else `fallback` (the player).
static func place_sound_at(res: Dictionary, target: Dictionary, fallback: Vector3) -> Vector3:
	for d: Dictionary in [res, target]:
		var p = d.get("position")
		if p is Vector3:
			return p
		if p is Vector3i:
			return Vector3(p)
	return fallback


## Q: set one of the selected item down where you aim; Ctrl+Q: all of it
## you carry, from every slot, or all you carry like an aimed pile
## (GroundSpots; Block, 2026-12-20).
func _drop(whole: bool) -> void:
	var inv := authority.inventory(player_id)
	var addr := Inventory.selected_addr(inv)
	if Inventory.get_slot(inv, addr) == null and not (whole and target.get("ground_item", false)):
		authority.feedback.emit(player_id, "Nothing selected to drop.")
		return
	authority.request_drop(player_id, addr, GroundSpots.ALL_CARRIED if whole else 1, set_down_at(target, position, look_dir()))
	_tool_changed()


## Where Q sets a thing down: the aimed block top, the ground in front of an
## aimed block side, an aimed pile on the ground, else 1 m ahead of `feet`.
static func set_down_at(t: Dictionary, feet: Vector3, dir: Vector3) -> Vector3:
	var kind := str(t.get("kind", ""))
	var p = t.get("position")
	if kind == "voxel" and p is Vector3:
		var n := Vector3(t.get("normal", Vector3i.UP))
		if n.y > 0.5:
			return p
		if n.y > -0.5:
			return p + n * 0.25   # a wall or step face: the ground before it
	if kind == "entity" and p is Vector3 and t.get("ground_item", false):
		return p
	var fwd := Vector3(dir.x, 0.0, dir.z)
	if fwd.length() < 0.01:
		fwd = Vector3.FORWARD
	return feet + fwd.normalized() * 1.0 + Vector3(0, 0.7, 0)


## Shift+E at a drag sled, sledge or boat hitches it up to drag it, with no
## panel to open (you can't walk with one open); Shift+E again, aimed
## anywhere but a pile, lets go of the one you pull (Kyle, 2026-12-26: "should
## be hold shift and e to drag it"). True when it was used.
func _shift_drag() -> bool:
	var e := entities.get_entity(int(target["id"])) if target.get("kind", "") == "entity" else {}
	# Shift+E at a storage basket, plank box or jar lifts it whole into both
	# hands; Shift+E while carrying one sets it down just ahead (Lifting;
	# Block, question 95505 (a)).
	if Lifting.is_lifting(authority, player_id):
		var rd := authority.request_lift(player_id, -1)
		if rd.get("ok", false):
			feedback.play_motion("place", 0.3)
			acted.emit("request_place", rd, {})
		return true
	if not e.is_empty() and Lifting.liftable(e) and not (authority.players.get(player_id, {}) as Dictionary).has("hauling"):
		var rl := authority.request_lift(player_id, int(e["id"]))
		if rl.get("ok", false):
			acted.emit("request_take_up", rl, target)
		return true
	if not e.is_empty() and Haulers.is_hauler(e):
		authority.request_drag(player_id, int(e["id"]))
		return true
	if (authority.players.get(player_id, {}) as Dictionary).has("hauling") and not _is_loose_target() \
			and not (not e.is_empty() and str(e.get("type", "")) == "item"):
		authority.request_drag(player_id, -1)
		return true
	return false
