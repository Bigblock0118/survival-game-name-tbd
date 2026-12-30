class_name PadHelp
extends RefCounted
## The F1 list's controller pages (Block, 2026-12-28): made from the layout in
## data/controls.json, so a changed layout changes the list. Lines are written
## as HUD.HELP's are ("Name" in 12 columns, then what it does), which the field
## guide's Controls chapter turns into a table. Two pages, so each fits the
## screen: the buttons, then the held View, inventory and menus.

## What each binding does, for the player.
const WIDTH := 66   # what a line holds beside the name
const DOES := {
	"Space": "jump, swim up, get out of a canoe",
	"Q": "set down what you hold",
	"E": "pick up and use; keep it down to take a thing up whole",
	"Tab": "inventory",
	"wheel_up": "previous hotbar slot",
	"wheel_down": "next hotbar slot",
	"mouse_right": "use or place what you hold, pick up off the ground",
	"mouse_left": "strike, dig and work, for as long as it is down",
	"toggle_sprint:Shift": "click: sprint until you stop; standing still, keep Shift down",
	"toggle:Ctrl": "click: sneak; click again to stop",
	"Escape": "menu",
	"G": "field guide (a tap)",
	"M": "map",
	"F": "swap with the off hand",
	"I": "inspect",
	"X": "draw from the belt",
	"Z": "sleep or wake",
	"H": "dismiss a hint",
	"R": "turn an outline, mark a map",
	"C": "snuff a light, change your grip",
	"B": "emote wheel",
	"T": "co-op chat",
	"Shift+mouse_right": "place or lay what you hold",
	"Ctrl+Q": "set down the whole stack",
	"F1": "this list (again: next page)",
}


static var _cfg: Dictionary = {}   # the layout, read once


static func pages() -> Array:
	if _cfg.is_empty():
		_cfg = PadInput.load_config()
	var play: Dictionary = _cfg.get("play", {})
	var layer := str(_cfg.get("layer_button", "back"))
	var lines: Array[String] = [_row("Sticks", "left stick walks, right stick looks")]
	for b in play:
		lines.append(_row(PadPrompts.name_of(str(b)), str(DOES.get(play[b], play[b]))))
	var wheel: Array[String] = []
	for b in _cfg.get("hotbar_wheel", []):
		wheel.append(PadPrompts.name_of(str(b)))
	lines.append(_row("Hotbar", "hold %s: it opens as a wheel; point the right stick, let go" % " or ".join(wheel)))
	var more: Array[String] = []
	var held: Array[String] = []
	var layered: Dictionary = _cfg.get("play_layer", {})
	for b in layered:
		held.append("%s: %s" % [PadPrompts.name_of(str(b)), str(DOES.get(layered[b], layered[b]))])
	more.append(_row("With " + PadPrompts.name_of(layer), "while it is down, " + "; ".join(held)))
	var n := func(b: String) -> String: return PadPrompts.name_of(b)
	more.append(_row("Inventory", "the D-pad moves between slots; %s picks a stack up and puts it down; %s splits it (carrying: puts one down); %s or %s sends it across; %s puts it back or closes" % [
		n.call("a"), n.call("x"), n.call("lb"), n.call("rb"), n.call("b")]))
	more.append(_row("Menus", "the left stick moves the pointer, %s clicks, the right stick scrolls, the D-pad steps through buttons, %s backs out" % [n.call("a"), n.call("b")]))
	return [["Controller", "\n".join(lines)], ["Controller: more", "\n".join(more)]]


## A name in its 12 columns and what it does, long text going on under it.
static func _row(what: String, does: String) -> String:
	var out := "%-12s" % what
	var used := 0
	for word in does.split(" "):
		if used > 0 and used + 1 + word.length() > WIDTH:
			out += "\n            "
			used = 0
		if used > 0:
			out += " "
			used += 1
		out += word
		used += word.length()
	return out
