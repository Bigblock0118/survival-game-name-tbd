class_name TechPin
extends RefCounted
## The project a player pinned on the tech tree (Block, 2026-12-28: "Pin as
## project" on anything they choose; the game never picks it). The corner of
## the screen keeps its next one or two steps (`HudPin`).
##
## A player's own note, like the tree's other choices (`TechPrefs`): kept in the
## settings file (section "tech_pin"), one pin a world seed, never in a save,
## so a co-op client has its own. Tests pass persist = false.

const META := "tech_pins"
const SECTION := "tech_pin"
const SHOWN := 2   # next steps named at once


static func _pins() -> Dictionary:
	if not Engine.has_meta(META):
		var d := {}
		var cf := ConfigFile.new()
		if cf.load(Units.SETTINGS_PATH) == OK and cf.has_section(SECTION):
			for key in cf.get_section_keys(SECTION):
				d[str(key)] = str(cf.get_value(SECTION, key, ""))
		Engine.set_meta(META, d)
	return Engine.get_meta(META)


## The pinned box in the world of this seed, "" when none.
static func pinned(world_seed: int) -> String:
	return str(_pins().get("w%d" % world_seed, ""))


## Pin box `nid` ("" takes the pin down).
static func set_pin(world_seed: int, nid: String, persist := true) -> void:
	var key := "w%d" % world_seed
	if nid == "":
		_pins().erase(key)
	else:
		_pins()[key] = nid
	if not persist:
		return
	var cf := ConfigFile.new()
	cf.load(Units.SETTINGS_PATH)   # keep the other sections
	if nid != "":
		cf.set_value(SECTION, key, nid)
	elif cf.has_section_key(SECTION, key):
		cf.erase_section_key(SECTION, key)
	cf.save(Units.SETTINGS_PATH)


## Forget what was read (tests).
static func reset_cache() -> void:
	if Engine.has_meta(META):
		Engine.remove_meta(META)


## The next steps to box `nid` for a player who has come across `kn`: at most
## SHOWN lines ("Find Raw clay", "Make Unfired clay pot"), the ones needed
## soonest first. Empty once the player has the box (or it is no box).
static func next_lines(g: Dictionary, kn: Dictionary, nid: String) -> PackedStringArray:
	var out := PackedStringArray()
	for x in next_boxes(g, kn, nid):
		var n: Dictionary = g["nodes"][x]
		out.append(TechGraph.label("pin_find" if bool(n["leaf"]) else "pin_make") % str(n["name"]))
	return out


## The boxes of those steps.
static func next_boxes(g: Dictionary, kn: Dictionary, nid: String) -> Array[String]:
	var nodes: Dictionary = g["nodes"]
	var out: Array[String] = []
	if not nodes.has(nid):
		return out
	var way := TechGraph.way_to(g, nid)
	var done := {}
	for x in way:
		done[x] = (nodes[x]["members"] as Array).any(func(m: Variant) -> bool: return kn.has(m))
	if done[nid]:
		return out
	# What is not done and waits for nothing: every part it needs is in hand.
	var open: Array[String] = []
	var soonest := {}   # box -> the place of the first step on the way that needs it
	for x in way:
		if done[x]:
			continue
		if (nodes[x]["main"] as Array).all(func(p: Variant) -> bool: return bool(done.get(p, true))):
			open.append(x)
			soonest[x] = way.size()
	for i in way.size():
		for p in nodes[way[i]]["main"]:
			if soonest.has(p) and not done[way[i]]:
				soonest[p] = mini(int(soonest[p]), i)
	open.sort_custom(func(a: String, b: String) -> bool:
		if soonest[a] != soonest[b]:
			return int(soonest[a]) < int(soonest[b])
		return a < b)
	out.assign(open.slice(0, SHOWN))
	return out


## What the corner shows for this world's pin: {"title", "lines", "icon"}, {}
## when nothing is pinned. A pin the player now has is taken down.
static func view(kn: Dictionary, world_seed: int, persist := true) -> Dictionary:
	var nid := pinned(world_seed)
	if nid == "":
		return {}
	var g := TechGraph.graph()
	var lines := next_lines(g, kn, nid)
	if lines.is_empty():
		set_pin(world_seed, "", persist)
		return {}
	var n: Dictionary = g["nodes"][nid]
	return {"title": str(n["name"]), "lines": lines, "icon": str(n["icon"])}
