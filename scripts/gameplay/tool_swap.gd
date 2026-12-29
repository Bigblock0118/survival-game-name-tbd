class_name ToolSwap
extends RefCounted
## Working a piece on the ground with the wrong thing in hand takes the right
## tool out (Block, 2026-12-28: "visually swap/equip the highest-quality
## matching tool from hotbar or belt into main hand").
##
## The best tool for the step, by quality, on the hotbar or hanging from the
## worn belt. One on the hotbar is selected; one on the belt changes places with
## what is held when that can hang there, or goes to an empty hotbar slot. A
## held tool that does the step stays in the hand, also when a better one is
## carried, and nothing comes out of the pack or a basket by itself.


## Does this stack do the work (a recipe stage, or a pattern recipe)?
static func fits(work: Dictionary, st: Variant) -> bool:
	return st != null and Crafting.tool_ok(work, str(st["item"])) and IronGate.tool_ok(work, st)


## The tool that would be taken out: {"item", "q", "slot"} or {"item", "q",
## "hang", "slot"} ("hang": its place on the belt, "slot": the hotbar slot it is
## used from). {} when the held one fits, or there is none.
static func best(a: GameAuthority, pid: int, work: Dictionary) -> Dictionary:
	if str(work.get("tool", "")) == "":
		return {}
	var inv := a.inventory(pid)
	var held = Inventory.held(inv)
	if fits(work, held):
		return {}
	var out := {}
	var bar: Array = inv["hotbar"]
	for i in mini(bar.size(), Inventory.hotbar_size(inv)):
		if fits(work, bar[i]) and (out.is_empty() or float(bar[i].get("q", 0.0)) > float(out["q"])):
			out = {"item": str(bar[i]["item"]), "q": float(bar[i].get("q", 0.0)), "slot": i}
	var to := _slot_for_drawn(inv, held)
	if to < 0:
		return out
	var hung := Belt.hangs(inv)
	for i in hung.size():
		if fits(work, hung[i]) and (out.is_empty() or float(hung[i].get("q", 0.0)) > float(out["q"])):
			out = {"item": str(hung[i]["item"]), "q": float(hung[i].get("q", 0.0)), "hang": i, "slot": to}
	return out


## The hotbar slot a tool from the belt goes to: the held one when it is empty
## or what it holds can hang in the tool's place, else an empty one. -1: none.
static func _slot_for_drawn(inv: Dictionary, held: Variant) -> int:
	var sel := Inventory.selected(inv)
	if held == null or Belt.refuse(inv, held) == "":
		return sel
	var bar: Array = inv["hotbar"]
	for i in mini(bar.size(), Inventory.hotbar_size(inv)):
		if bar[i] == null:
			return i
	return -1


## Take the best tool for `work` in the hand. {} when there is none to take
## or none is needed; else the request's result, and the next stroke works.
static func draw(a: GameAuthority, pid: int, work: Dictionary) -> Dictionary:
	var b := best(a, pid, work)
	if b.is_empty():
		return {}
	var inv := a.inventory(pid)
	var slot := int(b["slot"])
	if b.has("hang"):
		var hung := Belt.hangs(inv)
		var tool = hung[int(b["hang"])]
		hung[int(b["hang"])] = inv["hotbar"][slot]
		inv["hotbar"][slot] = tool
	inv["sel"] = slot
	a.inventory_changed.emit(pid)
	a.feedback.emit(pid, "You take out your %s." % ItemDefs.item_name(str(b["item"])).to_lower())
	return {"ok": true, "action": "draw", "item": str(b["item"])}


## " (takes out your flint scraper)" after a target box line, or "".
static func words(b: Dictionary) -> String:
	return "" if b.is_empty() else " (takes out your %s)" % ItemDefs.item_name(str(b["item"])).to_lower()
