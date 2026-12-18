class_name JarLids
extends RefCounted
## Lifting a lid off a carried jar to drink (Block, question 611, option c).
## A clay lid right-clicked onto a carried water jar closes and seals it
## (Pottery.close_jar keeps the lid on the stack under "lid"). While the lid
## is on, nothing can be drunk, filled or poured from the jar; E with the jar
## in hand and nothing aimed at lifts the lid off into the inventory. The jar
## is then open to the air, so mead or birch wine in it sours (Souring.closed)
## until the lid is right-clicked back on. Called through the authority.

const SEAL_WAS := "lid_seal_was"   # stack key: was the jar sealed before its lid went on?


static func has_lid(st: Variant) -> bool:
	return st is Dictionary and (st as Dictionary).has("lid")


## The line shown when something needs the lid off first, or "".
static func refuse(st: Variant) -> String:
	if not has_lid(st):
		return ""
	return "The lid is on the %s: press E with it in hand (aiming at nothing) to lift the lid off." % ItemDefs.item_name(st["item"]).to_lower()


## Remember how the jar was before its lid sealed it (Pottery.close_jar).
static func on_close(st: Dictionary) -> void:
	st[SEAL_WAS] = bool(st.get("sealed", false))


## E with a lidded jar in hand and nothing aimed at: the lid comes off into
## the inventory. Returns {} when the held item has no lid (E does nothing).
static func lift(a: GameAuthority, pid: int) -> Dictionary:
	if not a.players.has(pid):
		return {}
	var inv := a.inventory(pid)
	var st = Inventory.held(inv)
	if not has_lid(st):
		return {}
	var lid: Dictionary = st["lid"]
	if a.give_stack(pid, lid.duplicate(true)) == 0:
		return a._fail(pid, a._room_for(pid, str(lid["item"])))
	st.erase("lid")
	st["sealed"] = bool(st.get(SEAL_WAS, false))   # the pitch round the lid comes away with it
	st.erase(SEAL_WAS)
	a.inventory_changed.emit(pid)
	var tail := "."
	if Souring.sour_hours(st) > 0.0:
		tail = ": the %s in it is open to the air now and will sour until the lid goes back on." % Liquids.name_of(st)
	a.feedback.emit(pid, "You lift the lid off the %s%s Right-click the lid onto it to close it again." % [
		ItemDefs.item_name(st["item"]).to_lower(), tail])
	return {"ok": true, "action": "lift_lid"}
