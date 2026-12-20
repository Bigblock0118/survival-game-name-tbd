class_name Boughs
extends RefCounted
## Boughs (early building, asked for by Block, 2026-12-20): the low branches
## of a standing tree, or the crown of a felled log, lopped off one at a time
## with E while a blade or an axe is in hand. They lay on rafters as a quick
## bough roof (roof_cover "bough", Roofs) and pile between stakes into a brush
## wall, so a lean-to goes up on the first day without felling a tree.
## A tree keeps `per_tree` boughs within reach, growing one back every
## `regrow_days` (a felled log has `per_log` and none grow back). The boughs
## are of the tree's species and green. Numbers in data/items.json "boughs"
## "lop". Called through the authority (Interactions).

const ITEM := "boughs"


static func cfg() -> Dictionary:
	return GameData.item(ITEM).get("lop", {})


## Does E on entity e with tool_id in hand lop a bough? (trees and felled logs)
static func can_lop(tool_id: String) -> bool:
	var td := ToolDefs.tool_data(tool_id)
	for act in cfg().get("tools", []):
		if td.has(str(act)):
			return true
	return false


static func lops(e: Dictionary) -> bool:
	return e.get("type", "") == "tree" or e.get("type", "") == "log"


## Boughs left on e now: a standing tree grows one back per regrow_days of
## game time since it was last lopped, up to per_tree; a log never does.
static func left(a: GameAuthority, e: Dictionary) -> int:
	var c := cfg()
	var per := int(c.get("per_tree" if e.get("type", "") == "tree" else "per_log", 0))
	if not e.has("boughs"):
		return per
	var n := int(e["boughs"])
	if e.get("type", "") == "tree" and a.clock != null:
		var hours := float(c.get("regrow_days", 12)) * 24.0
		n += floori((a.clock.hours - float(e.get("boughs_h", a.clock.hours))) / maxf(1.0, hours))
	return clampi(n, 0, per)


## E on a tree or log with a blade or axe in hand: lop one bough.
static func lop(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var ht := a.held_tool(pid)
	if not can_lop(str(ht[0])):
		return a._fail(pid, "Lopping boughs needs a sharp edge: a flake, a knife or an axe.")
	var n := left(a, e)
	if n <= 0:
		return a._fail(pid, "No boughs left within reach. %s" % ("They grow back over a couple of weeks." if e["type"] == "tree" else ""))
	var why := a._room_for(pid, ITEM)
	if why != "":
		return a._fail(pid, why)
	if not a._rate_ok(pid, float(cfg().get("seconds", 1.2)) / Quality.tool_speed(float(ht[1]))):
		return {"ok": false, "reason": "rate"}
	e["boughs"] = n - 1
	e["boughs_h"] = a.clock.hours if a.clock != null else 0.0
	var sp := str(e.get("species", "spruce"))
	if not GameData.materials().has(sp):
		sp = "spruce"
	a.give_stack(pid, Gathering.stack_of(ITEM, sp, "green"))
	a.entities.changed(id)
	var res := {"ok": true, "action": "lop", "completed": true}
	a._wear_held(pid, str(ht[0]), -1, res)
	a.feedback.emit(pid, "Lopped a %s bough (%d left within reach)." % [str(TreeLogic.SPECIES.get(sp, {}).get("name", sp)).to_lower(), n - 1])
	return res


## The crosshair line for E on a tree or log ([] when the tree has other E uses).
static func action(a: GameAuthority, e: Dictionary, tool_id: String) -> Array:
	var n := left(a, e)
	if n <= 0:
		return ["E", "No boughs left within reach", false]
	if not can_lop(tool_id):
		return ["E", "Lopping boughs needs a flake, a knife or an axe", false]
	return ["E", "Lop a bough (%d left)" % n, true]
