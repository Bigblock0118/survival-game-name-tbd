class_name FishingHints
extends RefCounted
## What the box says with a hook line or fishing pole in hand and no line out
## (LineFishing; docs/design/line-fishing.md): throwing it, setting a hook line as
## a trap, and what is missing. While a line is out FishCue has the box.


## The lines for what is in hand, [] when it isn't fished with.
static func rows(c: HintCtx) -> Array:
	var st: Variant = c.held()
	if st == null or not LineFishing.fishes(str(st["item"])):
		return []
	var item := str(st["item"])
	var why := lacks(c.authority, c.pid)
	if not Canoes.riding(c.authority, c.pid).is_empty():
		return [["LMB", "Let the line down over the side" if why == "" else why, why == ""]]
	var out := [["Hold LMB", "Draw back, let go to throw the line" if why == "" else why, why == ""]]
	if item != LineFishing.POLE:
		out.append(["RMB", "Set it in the water as a trap", HandLines.bait_of(c.authority, c.pid, item) != ""])
	return out


## What a throw needs that isn't carried, "" for nothing.
static func lacks(a: GameAuthority, pid: int) -> String:
	var addr := LineFishing.line_addr(a, pid)
	if addr == "":
		return "Needs a shell, bone or copper hook line carried"
	var kind := str(Inventory.get_slot(a.inventory(pid), addr)["item"])
	return "" if HandLines.bait_of(a, pid, kind) != "" else "Needs bait carried: %s" % HandLines.bait_names(kind)


## The box with nothing aimed at in reach: out over the water, say.
static func far(c: HintCtx) -> Array:
	var r := rows(c)
	return ["", "", []] if r.is_empty() else [ItemDefs.item_name(str(c.held()["item"])), "", r.slice(0, 1)]
