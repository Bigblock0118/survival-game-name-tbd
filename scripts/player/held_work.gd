class_name HeldWork
extends RefCounted
## Work that goes on while a button stays down, taken out of Player: the held
## right-click jobs (great wheel, grindstone, harpoon line, drop spindle) and
## what "Toggle hold actions" needs to know about the player to latch or let go
## (HoldToggle keeps the latches themselves).
## Design: docs/design/comfort-options.md.


## One beat of whatever held right click is doing. True when it took the frame.
static func rmb(p: Player, held: Variant) -> bool:
	if not p.input_enabled or Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED or p._cooldown > 0.0 \
			or not p._rmb_down() or p.authority.vitals(p.player_id).get("asleep", false):
		return false
	var a := p.authority
	var pid := p.player_id
	if held == null and wheel(p) >= 0:
		# Hold right click at a great wheel with an empty hand: turn it and
		# spin (SpinningWheels; Block, question 1490).
		var wid := wheel(p)
		var rw := a.request_wheel_spin(pid, wid)
		p.holds.answered(HoldToggle.RMB, rw)
		var wturn := float(SpinningWheels.cfg(p.entities.get_entity(wid)).get("stroke_s", 0.45))
		p._cooldown = 0.05 if rw.get("reason", "") == "rate" else (wturn if rw.get("ok", false) else 1.5)
		if rw.get("ok", false):
			p.feedback.play_motion(ActionMotions.pick("hands", "gather"), wturn)
			p.acted.emit("request_wheel_spin", rw, {})
		return true
	if held != null and grindstone(p) >= 0:
		# Hold right click at a grindstone with a worn tool in hand: grind its
		# edge a stroke at a time (Grindstones; Block, question 101917).
		var gid := grindstone(p)
		var rg := a.request_grind(pid, gid)
		p.holds.answered(HoldToggle.RMB, rg)
		var gs := float(Grindstones.cfg(str(p.entities.get_entity(gid).get("kind", "treadle"))).get("stroke_s", 0.6))
		p._cooldown = 0.05 if rg.get("reason", "") == "rate" else (gs if rg.get("ok", false) else 1.5)
		if rg.get("ok", false):
			p.feedback.play_motion(ActionMotions.pick("hands", "gather"), gs)
			p.acted.emit("request_grind", rg, {})
		return true
	if held != null and HarpoonLines.is_line_tool(str(held["item"])) and HarpoonLines.holding(a, pid):
		# Hold right click with a harpoon fast in an animal: haul it in on
		# the line, a beat at a time (HarpoonLines; Kyle, 2026-12-24).
		var rh := a.request_haul_line(pid)
		p.holds.answered(HoldToggle.RMB, rh)
		var beat := float(HarpoonLines.cfg().get("haul_s", 0.35))
		p._cooldown = 0.05 if rh.get("reason", "") == "rate" else (beat if rh.get("ok", false) else 1.0)
		if rh.get("ok", false):
			p.feedback.play_motion(ActionMotions.pick("hands", "gather"), beat)
			p.acted.emit("request_haul_line", rh, {})
		return true
	if held != null and Spinning.is_spindle(str(held["item"])) and RightClick.target_type(a, p.target) != "storage":
		# Hold right click with a drop spindle: spin carried fibre into thread,
		# a turn at a time, walking or standing (Spinning).
		var rs := a.request_spin(pid)
		p.holds.answered(HoldToggle.RMB, rs)
		var turn := float(Spinning.spindle_cfg(str(held["item"])).get("stroke_s", 0.7))
		p._cooldown = turn if rs.get("ok", false) else 1.5
		if rs.get("reason", "") == "rate":
			p._cooldown = 0.05
		if rs.get("ok", false):
			p.feedback.play_motion(ActionMotions.pick(str(held["item"]), "spin"), turn)
			p.acted.emit("request_spin", rs, {})
		return true
	return false


## The id of the great wheel aimed at, or -1 (SpinningWheels).
static func wheel(p: Player) -> int:
	if p.target.get("kind", "") != "entity":
		return -1
	return int(p.target["id"]) if SpinningWheels.is_wheel(p.entities.get_entity(int(p.target["id"]))) else -1


## The grindstone aimed at, or -1 (Grindstones).
static func grindstone(p: Player) -> int:
	if p.target.get("kind", "") != "entity":
		return -1
	return int(p.target["id"]) if Grindstones.is_grindstone(p.entities.get_entity(int(p.target["id"]))) else -1


## A key or click made with Shift or Ctrl held was that chord, not a sprint or
## sneak toggle (HoldToggle.chord).
static func chord(p: Player) -> void:
	p.holds.chord(HoldToggle.SPRINT, KeyBinds.held("sprint"))
	p.holds.chord(HoldToggle.SNEAK, KeyBinds.held("sneak"))


## Whether this left click starts work worth keeping up: the ground or a
## thing, not the air, an animal, a person, or a knapping or carving piece
## (each strike there is a choice).
static func can_latch_swing(p: Player) -> bool:
	if p.target.is_empty() or p._wants_line_strike():
		return false
	match str(p.target.get("kind", "")):
		"voxel":
			return true
		"entity":
			var e := p.entities.get_entity(int(p.target["id"]))
			if str(e.get("type", "")) in ["animal", Settlements.TYPE]:
				return false
			return e.get("type", "") != "workpiece" or str(Crafting.recipe_of(e).get("kind", "")) != "pattern"
	return false


## Whether held R has something to go on with: parts to join or take apart, or
## a map to mark.
static func can_latch_work(p: Player) -> bool:
	var held = Inventory.held(p.authority.inventory(p.player_id))
	return (held != null and Maps.is_map(str(held["item"]))) \
		or HandAssembly.match_recipe(p.authority, p.player_id) != "" \
		or HandAssembly.can_take_apart(p.authority, p.player_id)


## Once a frame: latched holds end when a menu opens, you fall asleep, another
## slot is taken in hand or the work is over (HoldToggle.step).
static func step_holds(p: Player, delta: float, inv: Dictionary) -> void:
	var playing: bool = p.input_enabled and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED \
		and not p.authority.vitals(p.player_id).get("asleep", false)
	var moving := KeyBinds.WALK.any(func(a: String) -> bool: return KeyBinds.held(a)) \
		or PadInput.move_vector() != Vector2.ZERO
	var piece := false
	if p.target.get("kind", "") == "entity":
		var e := p.entities.get_entity(int(p.target["id"]))
		piece = e.get("type", "") == "workpiece" and HandMoves.applies(e)
	p.holds.step(delta, playing, Inventory.selected(inv), moving, HoldToggle.thing_of(p.target), piece)
	if p.held_stop.blocks(HeldStop.LMB):
		p.holds.release(HoldToggle.LMB)   # nothing left to do with it (HeldStop)
	if p.held_stop.blocks(HeldStop.E):
		p.holds.release(HoldToggle.USE)
	if p.held_stop.blocks(HeldStop.R):
		p.holds.release(HoldToggle.WORK)
