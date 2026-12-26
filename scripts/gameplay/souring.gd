class_name Souring
extends RefCounted
## Mead and birch wine souring into vinegar (Block, question 445: a lid
## seals a jar like pitch and keeps mead from souring). Static helpers,
## called from the authority's curing pass.
##
## A liquid with "sour_h" in data/survival.json hydration "liquids" (mead,
## birch wine) counts the hours it stands open to the air in the stack's
## "air_h": every hour of game time in a container whose mouth is open.
## A container is closed when a lid is on it (stack "lid", Pottery.close_jar)
## or its item is "stoppered" (a waterskin or bladder flask, tied shut).
## Pitch on the seams stops leaks but leaves the mouth open, so mead in a
## pitch-sealed bark container still sours (first draft, question 610).
## Mead counts only once it has fermented. When air_h reaches sour_h it
## turns into "sours_into" (vinegar).

const AIR_KEY := "air_h"


static func def_of(st: Dictionary) -> Dictionary:
	return Liquids.defs().get(Liquids.kind(st), {})


## Hours open to the air before this liquid sours (0 when it never does).
static func sour_hours(st: Dictionary) -> float:
	return float(def_of(st).get("sour_h", 0.0))


## Is the container closed against the air (a lid, or a stoppered skin)?
static func closed(st: Dictionary) -> bool:
	return st.has("lid") or bool(GameData.item(str(st.get("item", ""))).get("stoppered", false))


## The game hour mead finished fermenting (Bees), or -1 for other liquids.
static func _mead_done_h(st: Dictionary) -> float:
	if not st.has("brew_h"):
		return -1.0
	return float(st["brew_h"]) + float(Bees.mead_cfg().get("ferment_hours", 168.0))


## Let `hours` of game time (ending at `now`) pass for one container.
## Returns true when its liquid turned sour.
static func step(st: Dictionary, hours: float, now: float) -> bool:
	if hours <= 0.0 or closed(st):
		return false
	var limit := sour_hours(st)
	if limit <= 0.0:
		return false
	var open_h := hours
	var done := _mead_done_h(st)
	if done >= 0.0:
		open_h = minf(hours, now - done)   # honey water still fermenting doesn't count
		if open_h <= 0.0:
			return false
	st[AIR_KEY] = float(st.get(AIR_KEY, 0.0)) + open_h
	if float(st[AIR_KEY]) < limit:
		return false
	var into := str(def_of(st).get("sours_into", ""))
	var l := Liquids.amount(st)
	Liquids.empty(st)
	Liquids.add(st, into, l)
	return true


## How soured a container's drink is, 0..1 (for its description).
static func share(st: Dictionary) -> float:
	var limit := sour_hours(st)
	if limit <= 0.0:
		return 0.0
	return clampf(float(st.get(AIR_KEY, 0.0)) / limit, 0.0, 1.0)


## A note for a container's line: open mead or wine that will sour.
static func tag(st: Dictionary) -> String:
	if sour_hours(st) <= 0.0 or closed(st):
		return ""
	if share(st) >= 0.5:
		return " (open: turning sour)"
	return " (open to the air: it will sour)"


## Step the containers players carry, set-down vessels and placed storage
## (from the authority's curing pass, `hours` since the last pass).
static func step_all(a: GameAuthority, hours: float, placed := true) -> void:
	if hours <= 0.0:
		return
	var now := a.clock.hours
	for pid in a.players:
		var turned := false
		for pair in Inventory.stacks(a.inventory(pid)):
			if step(pair[1], hours, now):
				turned = true
		if turned:
			a.inventory_changed.emit(pid)
			a.feedback.emit(pid, "A drink you carry has stood open too long and soured into vinegar. A lid or a stoppered skin keeps it.")
	if placed:
		for v in a.entities.typed("vessel"):
			if step(v["stack"], hours, now):
				a.entities.changed(int(v["id"]))
		for e in a.entities.typed("storage"):
			var any := false
			for st in Storage.contents(e):
				if st is Dictionary and step(st, hours, now):
					any = true
			if any:
				a.entities.changed(int(e["id"]))
