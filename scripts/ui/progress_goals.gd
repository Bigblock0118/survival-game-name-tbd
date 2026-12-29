class_name ProgressGoals
extends RefCounted
## A small list of early goals (decided by Block, M6
## playtest, priority 3 after the hints and "Leads to" lines): the next 2-3 of
## a fixed set of early goals, listed on the journal page under "Early goals"
## (Block, 2026-12-28; it was on the Tab screen before). Read-only like ProgressHints: it watches the
## local player's facts (`ProgressHints.facts`) every frame and never changes
## anything. A goal reached stays done for the session, even if the tool that
## did it breaks later.

const GOALS := [
	["stone_tool", "Make a stone tool"],
	["hafted", "Make a hafted tool"],
	["fire", "Light a fire"],
	["night_fire", "Keep a fire going through the night"],
	["shelter", "Build an enclosed shelter"],
	["solid_shelter", "Build a Solid shelter"],
	["water", "Make a water container"],
	["snare", "Make a snare for food"],
	["clothes", "Wear warm clothes"],
	["pottery", "Fire a clay pot"],
	["copper", "Find copper"],
	["charcoal", "Make charcoal"],
	["casting", "Cast a copper tool"],
	["timber_house", "Raise a timber house with a copper chisel"],
	["tin", "Find tin on a granite moor"],
	["furnace", "Smelt tin in a shaft furnace"],
	["bronze", "Cast a bronze tool"],
	["iron_bloom", "Pull an iron bloom"],
	["iron_tools", "Forge an iron bar or tool"],
]
## Goals reached by carrying what a next-step hint's step makes (the copper
## age; asked for by Block, 2026-12-18).
## The bronze goals come the same way (the spawn-to-bronze path page, 2026-12-24).
## The iron goals follow bronze (asked for by Block, 2026-12-28).
const STEP_GOALS := ["pottery", "copper", "charcoal", "casting", "tin", "furnace", "bronze", "iron_bloom", "iron_tools"]
const SHOWN := 3
const NIGHT_FROM := 21.0     # a fire seen burning from this hour...
const NIGHT_TO := 5.0        # ...to this one counts as burning at night
const MORNING_TO := 10.0     # still burning before this hour: kept through the night

var done := {}               # goal id -> true (sticky this session)
var night_fires := {}        # fire id -> true: burning near the player tonight


## A hafted tool: a tool whose parts include a haft and a binding (axe, knife,
## spear, leister, harpoon, chisel).
static func is_hafted(item_id: String) -> bool:
	if not ToolDefs.is_tool_item(item_id):
		return false
	var roles := []
	for p in GameData.item(item_id).get("parts", []):
		roles.append(str(p.get("role", "")))
	return roles.has("haft") and roles.has("binding")


static func is_night(h: float) -> bool:
	return h >= NIGHT_FROM or h < NIGHT_TO


## A save was loaded: what was reached in the world before it isn't here yet.
func forget() -> void:
	done.clear()
	night_fires.clear()


## Take in this frame's facts (ProgressHints.facts).
func observe(f: Dictionary) -> void:
	var have: Dictionary = f.get("have", {})
	for id in have:
		var iid := str(id)
		if ToolDefs.tool_data(iid).has("carve") or ToolDefs.tool_data(iid).has("chop"):
			done["stone_tool"] = true
		if is_hafted(iid):
			done["hafted"] = true
			done["stone_tool"] = true
	if bool(f.get("fire", false)):
		done["fire"] = true
	if bool(f.get("sheltered", false)):
		done["shelter"] = true
	# A house for winter (Block, question 85702): standing in a room the
	# Surroundings line calls a Solid shelter, after the first closed room.
	if bool(f.get("solid", false)):
		done["solid_shelter"] = true
		done["shelter"] = true
	# Food, water and hides (the spawn-to-bronze path page, 2026-12-24): a
	# vessel for water, a snare for meat, and clothes warmer than the ones a
	# game starts in each tick off once carried or worn.
	for id in have:
		var d := GameData.item(str(id))
		if d.has("holds_water_l"):
			done["water"] = true
		if str(id) == "snare":
			done["snare"] = true
	if bool(f.get("dressed", false)):
		done["clothes"] = true
	if bool(f.get("timber_house", false)):
		done["timber_house"] = true
	var steps := ProgressHints.done_steps(f)
	for g in STEP_GOALS:
		if bool(steps.get(g, false)):
			done[g] = true
	var h := float(f.get("hour", 12.0))
	var ids: Array = f.get("fire_ids", [])
	if is_night(h):
		for id in ids:
			night_fires[int(id)] = true
	elif h < MORNING_TO:
		for id in ids:
			if night_fires.has(int(id)):
				done["night_fire"] = true
				done["fire"] = true
	else:
		night_fires.clear()


## [[text, done]] for the goals to show: the first SHOWN not yet done, in
## order ([] once every goal is done).
func current() -> Array:
	var out := []
	for g in GOALS:
		if not done.has(g[0]):
			out.append([str(g[1]), false])
		if out.size() >= SHOWN:
			break
	return out


func done_count() -> int:
	var n := 0
	for g in GOALS:
		if done.has(g[0]):
			n += 1
	return n


## The list as text for the journal page.
func text() -> String:
	var cur := current()
	if cur.is_empty():
		return "Every early goal is done (%d of %d)." % [GOALS.size(), GOALS.size()]
	var lines := PackedStringArray()
	for g in cur:
		lines.append("•  " + str(g[0]))
	lines.append("%d of %d early goals done" % [done_count(), GOALS.size()])
	return "\n".join(lines)
