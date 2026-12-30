class_name Journal
extends RefCounted
## The personal journal (asked for by Block, 2026-12-17; the fourth immersive
## progression aid): a tab in the field guide that records what the player
## has made, found and done ("First fire, day 1") and suggests a next step
## from their own history. Every page of the guide stays open (Block); the
## journal only adds.
##
## State: players[pid]["journal"] = [{"k": key, "h": game hours}], oldest
## first, one entry per key: "made:ID", "found:ID", "kill:SPECIES", "fire",
## "shelter", "camp". The authority writes it from the places where those
## things happen (Workpieces, pickup, Fires, Hunting, the survival step), so
## it is saved with the player and reaches co-op clients with the player's
## state. Text is worked out when shown, from data/discovery.json "journal".

const MAX_ENTRIES := 400


static func cfg() -> Dictionary:
	return GameData.discovery().get("journal", {})


static func entries(a: GameAuthority, pid: int) -> Array:
	return a.players.get(pid, {}).get("journal", [])


static func has(a: GameAuthority, pid: int, key: String) -> bool:
	for en in entries(a, pid):
		if str(en["k"]) == key:
			return true
	return false


## Record `key` once for player pid (the first time only). True if new.
static func note(a: GameAuthority, pid: int, key: String) -> bool:
	if not a.players.has(pid) or has(a, pid, key):
		return false
	var p: Dictionary = a.players[pid]
	if not p.has("journal"):
		p["journal"] = []
	var j: Array = p["journal"]
	if j.size() >= MAX_ENTRIES:
		return false
	j.append({"k": key, "h": a.clock.hours})
	return true


## Something made (a finished workpiece's output).
static func made(a: GameAuthority, pid: int, item_id: String) -> void:
	note(a, pid, "made:" + item_id)


## Something picked up for the first time (unless made before).
static func found(a: GameAuthority, pid: int, item_id: String) -> void:
	if not has(a, pid, "made:" + item_id):
		note(a, pid, "found:" + item_id)


## Once a survival step: the first shelter, and old camps walked into.
static func step(a: GameAuthority, pid: int) -> void:
	var p: Dictionary = a.players[pid]
	var pos: Vector3 = p["pos"]
	# The room check runs only while there is something left for it to note: the
	# first shelter, or a timber house once anyone here has made a framed wall.
	var house := not has(a, pid, "timber_house") and _framed_made(a)
	if house or not has(a, pid, "shelter"):
		var st := Shelters.evaluate(a.world, pos)
		if str(st.get("class", "")) in ["shelter", "solid_shelter"]:
			note(a, pid, "shelter")
		if house and bool((st.get("timber", {}) as Dictionary).get("done", false)):
			note(a, pid, "timber_house")
	var near := float(cfg().get("camp_m", 8.0))
	for s in Camps.sites_of(a.world):
		if (s["pos"] as Vector3).distance_to(pos) <= near:
			note(a, pid, "camp")
			break
	_winter(a, pid)
	CaveCamps.step(a, pid)
	OldSites.step(a, pid)
	Ruins.step(a, pid)
	TinCamps.step(a, pid)
	GreatCavern.step(a, pid)
	Carvings.step(a, pid)


## The first spring after a winter lived through: one who was here before it
## began, and has not died since then (the first winter plan, step 3).
static func _winter(a: GameAuthority, pid: int) -> void:
	var h: float = a.clock.hours
	if Calendar.season_index(h) != 0 or Calendar.year(h) < 2 or has(a, pid, "first_winter"):
		return
	var winter_day := (Calendar.year(h) - 2) * Calendar.year_days() + 3.0 * Calendar.season_days()
	var from := (winter_day - float(Calendar.cfg()["start_day"])) * 24.0
	if float(a.players[pid].get("life_start_h", 0.0)) > from:
		return
	for en: Dictionary in entries(a, pid):
		if float(en["h"]) < from:
			note(a, pid, "first_winter")
			return


static func _framed_made(a: GameAuthority) -> bool:
	for id in a.players:
		for wall in TimberHouse.WALLS:
			if has(a, int(id), "made:" + str(wall)):
				return true
	return false


# --- showing it (read-only; the guide panel, on host and clients) ---------------

## One entry as a line: "First fire, day 1".
static func line(en: Dictionary) -> String:
	var key := str(en["k"])
	var texts: Dictionary = cfg().get("texts", {})
	var kind := key.get_slice(":", 0)
	var id := key.get_slice(":", 1)
	var what := ""
	match kind:
		"made", "found":
			what = str(texts.get(kind, "%s")) % ItemDefs.item_name(id).to_lower()
		"kill":
			what = str(texts.get("kill", "%s")) % Animals.name_of({"species": id}).to_lower()
		"carving":
			what = str(texts.get("carving", "%s")) % str(Carvings.motif(id).get("title", id)).to_lower()
		"old_site":
			what = OldSites.journal_text(id)
		"ruin":
			what = Ruins.journal_text(id)
		"tin_camp":
			what = TinCamps.journal_text(id)
		"great_cavern":
			what = GreatCavern.journal_text(id)
		TinWord.KEY:
			what = TinWord.journal_text(id)
		CampLessons.KEY:
			what = CampLessons.journal_text(id)
		_:
			what = str(texts.get(key, key))
	return "%s, day %d" % [what, int(float(en["h"]) / 24.0) + 1]


## A next step from the player's own history: something the newest thing
## they made or found could become that they haven't made yet; else the
## next-step hint's observation.
static func suggestion(a: GameAuthority, pid: int) -> String:
	var from_history := history_suggestion(a, pid)
	return from_history if from_history != "" else ladder_suggestion(a, pid)


## Something the newest thing made or found could become that hasn't been
## made yet ("" when nothing has an unmade recipe).
static func history_suggestion(a: GameAuthority, pid: int) -> String:
	var j := entries(a, pid)
	for i in range(j.size() - 1, -1, -1):
		var key := str(j[i]["k"])
		if not (key.begins_with("made:") or key.begins_with("found:")):
			continue
		var id := key.get_slice(":", 1)
		for rid in GameData.recipes_for_input(id):
			var out := str(GameData.recipe(rid).get("output", ""))
			if out == "" or out == id or has(a, pid, "made:" + out):
				continue
			return str(cfg().get("suggest", "%s could become %s.")) % [ItemDefs.item_name(id), GuideBook.link("recipe:" + rid, ItemDefs.item_name(out).to_lower())]
	return ""


## The next-step hint's line for the player's next step on the early road
## (ProgressHints), "" when it is walked. `reached` is the HUD hints' steps
## reached this session (`ProgressHints.reached`: the fire, a hafted tool,
## the shelter), so the journal and the tips box agree after a tool is put
## away or a fire left behind.
static func ladder_suggestion(a: GameAuthority, pid: int, reached := {}) -> String:
	var f := ProgressHints.facts(a, pid, {}, {})
	var done := ProgressHints.done_steps(f)
	for s in reached:
		done[s] = true
	var step_id := ProgressHints.next_step(done)
	return "" if step_id == "" else ProgressHints.text_for(step_id, f)


## The journal page as BBCode: the next step on the early road, then what
## the newest thing made or found could become, then what has been made,
## found and done, newest first. The road's step leads, so picking up a side
## find (a shell, a herb) never hides the way to tools, fire and shelter
## (the night-3 path review, 2026-12-24; it used to show only the history's
## suggestion whenever there was one).
static func page_text(a: GameAuthority, pid: int, reached := {}, goals := "") -> String:
	var out := ""
	var road := ladder_suggestion(a, pid, reached)
	var from_history := history_suggestion(a, pid)
	if road != "":
		out += "[i]%s[/i] %s\n" % [str(cfg().get("next", "Next, perhaps:")), road]
	if from_history != "":
		out += "[i]%s[/i] %s\n" % [str(cfg().get("also", "From what you've found:") if road != "" else cfg().get("next", "Next, perhaps:")), from_history]
	if out != "":
		out += "\n"
	if goals != "":
		out += "[b]%s[/b]\n%s\n\n" % [str(cfg().get("goals", "Early goals")), goals]
	var j := entries(a, pid)
	if j.is_empty():
		return out + str(cfg().get("empty", "Nothing written yet."))
	var lines := PackedStringArray()
	for i in range(j.size() - 1, -1, -1):
		lines.append("• " + line(j[i]))
	out += "\n".join(lines)
	var drawings := Carvings.journal_section(a, pid)
	if drawings != "":
		out += "\n\n[b]%s[/b]\n%s" % [str(cfg().get("drawings", "Rock drawings copied")), drawings]
	return out
