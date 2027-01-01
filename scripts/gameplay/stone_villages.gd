class_name StoneVillages
extends RefCounted
## What only the iron age stone villages do (Block, 2026-12-30; spec OK'd the
## same day; docs/design/villages.md): they come once someone has made their
## first wrought iron and run their first machine on power, and their gate of
## iron bars is lowered at night. Everything else is Villages' (the building,
## the people, trade, theft), with the numbers in data/villages.json
## "stone_village", and the shape StoneVillageLayout's.

const IRON := "iron_made"        # settlements keys: someone has smelted iron,
const MACHINE := "machine_ran"   # and someone's machine has run on power
const CHECKED := "iron_checked"


## Checked at startup (Villages.validate).
static func validate(errors: Array[String]) -> void:
	var c := Villages.cfg("stone")
	if VillageSites.cfg("stone").is_empty() or not c.has("gate"):
		errors.append("villages.json: needs stone_sites, and stone_village with its gate")
	if (c.get("people", []) as Array).size() != 2 or (c.get("roles", []) as Array).is_empty():
		errors.append("villages.json: stone_village needs people [lo, hi] and roles")


static func known(settlements: Dictionary) -> bool:
	return bool(settlements.get(IRON, false)) and bool(settlements.get(MACHINE, false))


## A bloom is pulled (Bloomery.interact).
static func iron_made(a: GameAuthority) -> void:
	_learn(a, IRON)


## A machine works on power from a mill (Machines.step).
static func machine_ran(a: GameAuthority) -> void:
	_learn(a, MACHINE)


static func _learn(a: GameAuthority, key: String) -> void:
	if bool(a.settlements.get(key, false)):
		return
	a.settlements[key] = true
	if known(a.settlements):
		for pid in a.players:
			a.feedback.emit(pid, "Word of your iron and your machines travels. Somewhere beyond the land you know, tall dark smoke stands over a village of stone.")


## A save from before these villages may already have iron: looked for once,
## in what the players carry.
static func check_old_iron(a: GameAuthority) -> void:
	if a.has_meta(CHECKED):
		return
	a.set_meta(CHECKED, true)
	for pid in a.players:
		if ProgressHints.iron_carried(a.inventory(pid)):
			iron_made(a)
			return


static func greet(a: GameAuthority, rec: Dictionary, pid: int) -> void:
	Journal.note(a, pid, "stone_village")
	a.feedback.emit(pid, "Dark stone walls, slate roofs and a barred gate: this is %s. Press E by one of its people to trade. They lower the gate at night." % str(rec["name"]))


## What a band's people say of the nearest stone village, seen from `from`.
static func news(a: GameAuthority, from: Vector3) -> String:
	if not known(a.settlements):
		return ""
	var to := Villages.nearest_site(a, from, "stone")
	if to.is_empty():
		return "People who work iron build in dark stone, they say, a long walk past the land we know: look for their tall smoke."
	return "A village of dark stone stands %s of here, a long walk: look for its tall smoke." % ProgressHints.direction_word(from, Vector2(to["pos"].x, to["pos"].z))


# --- the gate --------------------------------------------------------------------

static func _gate_cfg() -> Dictionary:
	return Villages.cfg("stone").get("gate", {})


static func is_gate(s: Dictionary, blocks: Array) -> bool:
	for p: Array in StoneVillageLayout.gate(s, StoneVillageLayout.loot_table()):
		if p[0] in blocks:
			return true
	return false


## Whether the village is angry with player `pid`.
static func angry(rec: Dictionary, pid: int) -> bool:
	return TraderAnger.is_angry(rec, pid) or Settlements.goodwill(rec, pid) <= -float(_gate_cfg().get("angry_h", 8.0))


## Whether the gate should be down: at night, unless someone they don't mind
## stands by it; and in the day while someone they are angry with is about.
static func wants_down(a: GameAuthority, s: Dictionary, rec: Dictionary) -> bool:
	var c := _gate_cfg()
	var hour := fposmod(a.clock.hours, 24.0)
	var night := hour >= Settlements.night_from() or hour < Settlements.night_to()
	var gate := StoneVillageLayout.at(s, 0.0, StoneVillageLayout.R)
	var friend := false
	for pid in a.players:
		var p: Vector3 = a.players[pid]["pos"]
		var d := Vector2(p.x - gate.x, p.z - gate.z).length()
		if angry(rec, pid):
			if d <= float(c.get("shut_out_m", 30.0)):
				return true
		elif d <= float(c.get("open_m", 6.0)):
			friend = true
	return night and not friend


## Once a second (host, from Villages.step): the gate goes toward where it should
## be. A record's "gate" is 1 while its bars stand in the gateway; "gate_in" is
## the seconds left while it is on its way down. VillageGateViews draws the whole
## grille sliding, on every machine; the bars are blocks only once it is down.
## "gate_gone" are the bars someone took, not put back until the village is
## mended.
static func work_gate(a: GameAuthority, s: Dictionary, rec: Dictionary) -> void:
	var shut := int(rec.get("gate", 0)) == 1
	if not wants_down(a, s, rec):
		rec.erase("gate_in")
		if shut:
			_lift(a, s, rec)
		return
	if shut:
		return
	var bars := StoneVillageLayout.gate(s, StoneVillageLayout.loot_table())
	var way := AABB(Vector3(bars[0][0]), Vector3.ONE)
	for p: Array in bars:
		way = way.merge(AABB(Vector3(p[0]), Vector3.ONE))
	if Digging.blocked_by_bodies(a, way) != "":
		rec.erase("gate_in")   # never on anyone: it goes back up until they are through
		return
	var left := int(rec.get("gate_in", slide_s() + 1)) - 1
	if left > 0:
		rec["gate_in"] = left
		return
	rec.erase("gate_in")
	rec["gate"] = 1
	var gone: Array = rec.get("gate_gone", [])
	for k in bars.size():
		if not k in gone:
			_put_bar(a, bars[k])


## Whole seconds the gate takes to come down.
static func slide_s() -> int:
	return maxi(1, int(_gate_cfg().get("slide_s", 4)))


## Whether the gate is down or on its way down, for the view.
static func coming_down(rec: Dictionary) -> bool:
	return int(rec.get("gate", 0)) == 1 or rec.has("gate_in")


static func _put_bar(a: GameAuthority, p: Array) -> bool:
	var b: Vector3i = p[0]
	if a.world.get_block(b.x, b.y, b.z) != VoxelDefs.AIR:
		return false
	a.world.set_block(b.x, b.y, b.z, int(p[1]))
	a.world.set_block_data(b, Shapes.DATA_KEY, (p[2] as Dictionary).duplicate(true), 0.0)
	return true


## The bars leave the gateway; any that are missing were taken.
static func _lift(a: GameAuthority, s: Dictionary, rec: Dictionary) -> void:
	var gone: Array = rec.get("gate_gone", [])
	var bars := StoneVillageLayout.gate(s, StoneVillageLayout.loot_table())
	for k in bars.size():
		var b: Vector3i = bars[k][0]
		if a.world.get_block(b.x, b.y, b.z) == int(bars[k][1]):
			a.world.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
		elif not k in gone:
			gone.append(k)
	if not gone.is_empty():
		rec["gate_gone"] = gone
	rec["gate"] = 0


## The bars someone took are made again (Villages.mend): how many. They go back
## in now if the gate is down, else when it next comes down.
static func mend_gate(a: GameAuthority, s: Dictionary, rec: Dictionary) -> int:
	var gone: Array = rec.get("gate_gone", [])
	rec.erase("gate_gone")
	var n := gone.size()
	if int(rec.get("gate", 0)) == 1:
		var bars := StoneVillageLayout.gate(s, StoneVillageLayout.loot_table())
		for k in bars.size():
			if _put_bar(a, bars[k]) and not k in gone:
				n += 1
	return n
