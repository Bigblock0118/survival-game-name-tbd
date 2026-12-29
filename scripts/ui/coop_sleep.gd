class_name CoopSleep
## What players are told while someone sleeps (from the outside review Block
## shared, 2026-12-28; the spec Block approved the same day). Time runs fast
## only while every player sleeps (PlayerSurvival.update_time_scale), so a
## sleeper is told how many are asleep until then, and a player who is up
## gets a chip naming who is waiting. Reads the authority only, so a joined
## game shows the same from its copy of the players.

const STATUS := "friend asleep"   # the chip's name for the first-time tips


## {"asleep": how many sleep, "of": how many can, "others": the names of the
## sleepers other than `pid`}. An out player of a one-life world can't sleep,
## so is in neither number (as PlayerSurvival.update_time_scale counts).
static func count(a: GameAuthority, pid: int) -> Dictionary:
	var asleep := 0
	var all := 0
	var others: Array[String] = []
	for id in a.players:
		if OneLife.is_out(a, id):
			continue
		all += 1
		var p: Dictionary = a.players[id]
		if not bool((p.get("vitals", {}) as Dictionary).get("asleep", false)):
			continue
		asleep += 1
		if id != pid:
			others.append(str(p.get("name", "")))
	return {"asleep": asleep, "of": all, "others": others}


## The sleeping screen's words for the local player `pid`, whose vitals are `v`.
static func sleep_text(a: GameAuthority, pid: int, clock: GameClock, v: Dictionary) -> String:
	var rest := "Rested; sleep on or get up."
	if float(v["awake"]) > 0.0:
		rest = "%.0f h of exhaustion left." % float(v["awake"])
	var c := count(a, pid)
	if int(c["asleep"]) < int(c["of"]):
		return "Sleeping...  %s\nWaiting for the others to sleep (%d of %d).\n%s  Press Z to get up." % [
			clock.label(), c["asleep"], c["of"], rest]
	return "Sleeping...  %s\nTime runs %.0f times as fast.  %s  Press Z to get up." % [clock.label(), clock.time_scale, rest]


## The status chip for a player who is up while others sleep, as
## [name, colour, what it means, true: keep it on the screen], or [] for none.
static func badge(a: GameAuthority, pid: int) -> Array:
	if not a.players.has(pid) or OneLife.is_out(a, pid) \
			or bool((a.players[pid].get("vitals", {}) as Dictionary).get("asleep", false)):
		return []
	var c := count(a, pid)
	var names: Array[String] = c["others"]
	if names.is_empty():
		return []
	var who := "%s is asleep" % names[0]
	if names.size() == 2:
		who = "%s and %s are asleep" % [names[0], names[1]]
	elif names.size() > 2:
		who = "%d are asleep" % names.size()
	return ["%s (%d/%d)" % [who, c["asleep"], c["of"]], HudStatus.GOOD,
		PadPrompts.words("Time runs fast only once everyone sleeps. Press Z to lie down."), true]
