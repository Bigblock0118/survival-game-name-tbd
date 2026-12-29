class_name Cheats
extends RefCounted
## "Allow debug / cheats": the world's switch for the testing tools (asked for
## by Block, 2026-12-28; docs/design/cheats.md). Off unless the world says so
## (world.cfg, SaveSlots): a new world starts with it off unless it is ticked
## on New game, and so does a world from before the switch. Esc → Allow debug /
## cheats changes it, the host's only in co-op; clients get the host's through
## NetSync's shared state ("rules"). Running main.tscn without the start screen
## (the editor, the tests' boot) has no world to ask, so it is on there.
##
## While it is off the F6 menu doesn't open, Shift+T and V do nothing, the host
## refuses a joined player's debug calls (ClientDebug) and puts back one who
## flies anyway (FlightGuard), and what the tools had left on is turned off.
## Jimbo stays as the world saved it (Block, question 2901).
##
## The authority's own debug_* methods don't ask: the keys, menus and the
## co-op gate do, so tests call them straight.

const META := "cheats_on"
const OFF := "Cheats are off in this world. Esc → Allow debug / cheats turns them on."
const HOST_OFF := "Cheats are off in this world: only the host can turn them on."


static func is_on(a: Object) -> bool:
	return a != null and bool(a.get_meta(META, false))


static func set_on(a: Object, on: bool) -> void:
	a.set_meta(META, on)


## What a world being opened starts with: its own switch, or on where there is
## no world folder. A joined client takes the host's (NetSync).
static func for_world(world_id: String, client: bool) -> bool:
	if client:
		return false
	return world_id == "" or bool(SaveSlots.info(world_id)["cheats"])


## The host (or a solo player) sets the switch: off also turns off what the
## debug tools had left on. Everyone in the game is told.
static func switch(a: GameAuthority, on: bool) -> void:
	var changed := is_on(a) != on
	set_on(a, on)
	if not on:
		clear(a)
	if changed:
		for pid in a.players:
			a.feedback.emit(pid, "Debug and cheats are %s in this world." % ("on" if on else "off"))


## Turn off god mode, the stand-in warmth, a held weather, the prank and the
## co-op debug tools. None of these is saved, so a world that opens with the
## switch off needs it too (the weather is one for the whole program).
static func clear(a: GameAuthority) -> void:
	for pid in (a.get_meta(GodMode.META, {}) as Dictionary).keys():
		GodMode.switch(a, int(pid), false)
	a.debug_warmth_c = 0.0
	Climate.set_weather_override("")
	BlockPrank.switch(a, 0, false)
	ClientDebug.set_allowed(a, false)


## V: fly on or off, when the world allows it.
static func toggle_fly(p: Player) -> void:
	if not is_on(p.authority):
		p.authority.feedback.emit(p.player_id, OFF)
		return
	p.flying = not p.flying
	p.velocity = Vector3.ZERO


## Flying ended by the switch (or a save made in the air): come down without
## fall damage.
static func land(p: Player) -> void:
	p.flying = false
	p.velocity = Vector3.ZERO
	p.soft_land = true
