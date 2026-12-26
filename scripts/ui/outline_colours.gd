class_name OutlineColours
extends RefCounted
## The colours of the aim and place outlines, with a colour-blind choice
## (asked for in the 2026-12-24 review Block went through: "implement what we
## can now"; option "accessibility/outline_colours", docs/design/aim-outlines.md).
## The standard set keeps the colours as they were: yellow deepening to
## orange for what a left click works on, green and red for where a piece
## can and can't go, amber and red for a workpiece strike's risk.
## Red against green is the pair most colour-blind players can't tell apart,
## so the other sets use blue for "can" and an orange or a magenta for
## "can't", and draw the "can't" outline twice (a second box a little
## inside) so it differs in shape as well as in colour.
## A set is {ok, no, work_a, work_b, risk_amber, risk_red, double}: `work_a`
## to `work_b` is the work progress ramp, `double` the second "can't" box.

const SETS := {
	"standard": {
		"label": "Standard (green and red)",
		"ok": Color(0.4, 1.0, 0.45, 1.0),
		"no": Color(1.0, 0.3, 0.25, 1.0),
		"work_a": Color(1, 0.9, 0.4, 0.95),
		"work_b": Color(1.0, 0.55, 0.1, 1.0),
		"risk_amber": Color(1.0, 0.7, 0.2, 1.0),
		"risk_red": Color(1.0, 0.25, 0.15, 1.0),
		"double": false,
	},
	# Blue for "can", vermillion for "can't"; the work ramp stays in the
	# yellows (pale yellow to white) so it can't be taken for the vermillion.
	"blue_vermillion": {
		"label": "Blue and orange-red",
		"ok": Color(0.3, 0.65, 1.0, 1.0),
		"no": Color(1.0, 0.4, 0.0, 1.0),
		"work_a": Color(1.0, 0.92, 0.35, 0.95),
		"work_b": Color(1.0, 1.0, 0.85, 1.0),
		"risk_amber": Color(1.0, 0.92, 0.35, 1.0),
		"risk_red": Color(1.0, 0.4, 0.0, 1.0),
		"double": true,
	},
	# Cyan for "can", magenta for "can't": more distance in lightness.
	"cyan_magenta": {
		"label": "Cyan and magenta",
		"ok": Color(0.2, 0.95, 1.0, 1.0),
		"no": Color(0.95, 0.2, 0.75, 1.0),
		"work_a": Color(1.0, 0.92, 0.35, 0.95),
		"work_b": Color(1.0, 0.65, 0.1, 1.0),
		"risk_amber": Color(1.0, 0.85, 0.3, 1.0),
		"risk_red": Color(0.95, 0.2, 0.75, 1.0),
		"double": true,
	},
}

const DEFAULT := "standard"
## How far inside a "can't" box its second box lies, in blocks.
const DOUBLE_INSET := 0.06


## The option's keys, in menu order.
static func keys() -> Array:
	return ["standard", "blue_vermillion", "cyan_magenta"]


## The set the player chose (the standard one for an unknown value).
static func current() -> Dictionary:
	return named(str(GameSettings.get_value("accessibility", "outline_colours")))


static func named(key: String) -> Dictionary:
	return SETS[key] if SETS.has(key) else SETS[DEFAULT]


static func ok(set: Dictionary = {}) -> Color:
	return (set if not set.is_empty() else current())["ok"]


static func no(set: Dictionary = {}) -> Color:
	return (set if not set.is_empty() else current())["no"]


## The colour of what a left click works on, `progress` 0 to 1 into the work.
static func work(progress: float, set: Dictionary = {}) -> Color:
	var s: Dictionary = set if not set.is_empty() else current()
	return (s["work_a"] as Color).lerp(s["work_b"], clampf(progress, 0.0, 1.0))


static func risk(red: bool, set: Dictionary = {}) -> Color:
	return (set if not set.is_empty() else current())["risk_red" if red else "risk_amber"]


## The boxes to draw for a "can't" outline: the box itself and, in the
## colour-blind sets, a second one a little inside it.
static func no_boxes(box: AABB, set: Dictionary = {}) -> Array:
	var s: Dictionary = set if not set.is_empty() else current()
	var out := [box]
	if bool(s["double"]):
		out.append(box.grow(-DOUBLE_INSET))
	return out
