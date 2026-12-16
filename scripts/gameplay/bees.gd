class_name Bees
extends RefCounted
## Wild bees and kept hives (M4.1 wild animals and beekeeping, asked for by
## Block). Some hollow oaks hold a wild colony. Craftable hives in Stone Age
## forms (a hollowed log hive, a stitched birch-bark hive) are set on the
## ground within reach of wild bees; a swarm from a wild bee tree nearby
## moves in after some game days, sooner when beeswax is rubbed inside as bait.
## Colonies build comb over game time. Right-click a smouldering ember onto
## the tree or hive to smoke the bees calm; then E takes a honeycomb. Unsmoked
## bees sting. Taking the last comb leaves the colony nothing: it leaves.
## Eating a comb leaves its beeswax (WildFoods). Numbers in data/items.json
## (honeycomb "hive", and "beehive" on log_hive and bark_hive). Called
## through the authority.

const SALT := 93
const SWARM_SALT := 94


static func cfg() -> Dictionary:
	return GameData.item("honeycomb").get("hive", {})


static func is_hive_item(item_id: String) -> bool:
	return GameData.item(item_id).has("beehive")


static func hive_cfg(e: Dictionary) -> Dictionary:
	return GameData.item(str((e["stack"] as Dictionary)["item"])).get("beehive", {})


## Does this standing tree hold a wild hive (the hollow)? Stable per entity id.
static func has_hive(e: Dictionary) -> bool:
	var c := cfg()
	if e.get("type", "") != "tree" or e.get("species", "") != c.get("species", ""):
		return false
	return WorldGenerator.hash3(int(e.get("id", 0)), SALT, 0, 0) < float(c["chance"])


## A wild hive tree or a kept hive: something bees can live in.
static func is_home(e: Dictionary) -> bool:
	return e.get("type", "") == "beehive" or has_hive(e)


static func max_combs(e: Dictionary) -> int:
	return int(hive_cfg(e)["max_combs"]) if e["type"] == "beehive" else int(cfg()["per_hive"])


static func comb_hours(e: Dictionary) -> float:
	return float(hive_cfg(e)["comb_hours"]) if e["type"] == "beehive" else float(cfg()["regrow_hours"])


## Is a colony living there now? A wild colony that left comes back after
## abscond_hours; a kept hive stays empty until a swarm finds it.
static func bees_in(a: GameAuthority, e: Dictionary) -> bool:
	if e.get("type", "") == "beehive":
		return bool(e.get("bees", false))
	return has_hive(e) and a.clock.hours >= float(e.get("gone_until", -1.0e9))


## Combs now: one more per comb_hours since the count was last set.
static func combs(a: GameAuthority, e: Dictionary) -> int:
	if not is_home(e) or not bees_in(a, e):
		return 0
	var per := max_combs(e)
	if not e.has("combs"):
		return per
	var back := floori((a.clock.hours - float(e.get("combs_h", a.clock.hours))) / comb_hours(e))
	return mini(per, int(e["combs"]) + maxi(0, back))


static func smoked(a: GameAuthority, e: Dictionary) -> bool:
	return e.has("smoked_h") and a.clock.hours - float(e["smoked_h"]) <= float(cfg()["smoke_hours"])


## Right-click a smouldering ember onto a hive: the smoke calms the bees.
## The ember keeps smouldering.
static func smoke(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if not bees_in(a, e):
		return a._fail(pid, "No bees live there to smoke.")
	e["smoked_h"] = a.clock.hours
	a.entities.changed(id)
	a.feedback.emit(pid, "You hold the smouldering ember to the entrance: the bees go quiet. Take the comb soon (about %s)." % Fires.game_time(float(cfg()["smoke_hours"])))
	return {"ok": true, "action": "smoke_bees"}


## E on a colony: take one comb. Unsmoked bees sting; the last comb drives
## the colony out.
static func gather(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var n := combs(a, e)
	if n <= 0:
		if not bees_in(a, e):
			return a._fail(pid, "The bees have left this hive.")
		return a._fail(pid, "The bees have no comb to spare yet. They build it back over a few days.")
	var why := a._room_for(pid, "honeycomb")
	if why != "":
		return a._fail(pid, why)
	a.give_stack(pid, Quality.make_stack("honeycomb"))
	e["combs"] = n - 1
	e["combs_h"] = a.clock.hours
	var msg := "You break off a honeycomb (%d left)." % (n - 1)
	var stung := false
	if not smoked(a, e):
		var v := a.vitals(pid)
		Survival.hurt(v, float(cfg()["sting_health"]))
		stung = true
		msg += "  The bees swarm out and sting you (health %d). Smoke them first with a smouldering ember." % roundi(Survival.health(v))
	var left := n - 1 == 0
	if left:
		_abscond(a, e)
		msg += "  That was the last comb: with no stores left the colony leaves. Leave at least one comb to keep the bees."
	a.entities.changed(id)
	a.feedback.emit(pid, msg)
	return {"ok": true, "action": "gather_honey", "left": n - 1, "stung": stung, "absconded": left}


static func _abscond(a: GameAuthority, e: Dictionary) -> void:
	e["combs"] = 0
	e.erase("smoked_h")
	if e["type"] == "beehive":
		e["bees"] = false
		e["checked_day"] = floori(a.clock.hours / 24.0)
	else:
		e["gone_until"] = a.clock.hours + float(cfg()["abscond_hours"])
		e["combs_h"] = e["gone_until"]


# --- kept hives ----------------------------------------------------------------------

## Right-click a hive item on top of the ground: set it down there.
static func set_down(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	if target.get("kind", "") != "voxel" or target.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0):
		return a._fail(pid, "Set the hive down on top of the ground.")
	var mc: Vector3i = target["micro"]
	var above := mc + Vector3i(0, 1, 0)
	if a.world.get_micro(above.x, above.y, above.z) != VoxelDefs.AIR:
		return a._fail(pid, "No room on top.")
	var c := GameAuthority.micro_center(mc)
	var pos := Vector3(c.x, (mc.y + 1) * VoxelDefs.MICRO_SIZE, c.z)
	if not a._in_reach(pid, pos):
		return a._fail(pid, "Too far away.")
	for t in ["fire", "workpiece", "woodpile", "vessel", "rack", "mortar", "storage", "trap", "beehive"]:
		for _x in a.entities.near(pos, 0.6, t):
			return a._fail(pid, "There's something there already.")
	var st := Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	var id := a.entities.add({"type": "beehive", "pos": pos, "stack": st, "bees": false, "combs": 0,
		"combs_h": a.clock.hours, "baited": false, "checked_day": floori(a.clock.hours / 24.0)}, true)
	var near := wild_bees_near(a, pos)
	if near:
		a.feedback.emit(pid, "You set the hive down. A swarm from the wild bees nearby may move in. Rub beeswax inside to draw them sooner.")
	else:
		a.feedback.emit(pid, "You set the hive down, but no wild bees live within about %s: no swarm will find it here. Set it near a wild bee tree." % Units.length(float(cfg()["swarm_range_m"])))
	return {"ok": true, "action": "set_down_hive", "id": id, "position": pos, "wild_near": near}


## Right-click beeswax onto an empty kept hive: bait it for a swarm.
static func bait(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	if bool(e["bees"]):
		return a._fail(pid, "Bees already live in it.")
	if bool(e["baited"]):
		return a._fail(pid, "It already smells of wax.")
	Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	e["baited"] = true
	a.entities.changed(id)
	a.feedback.emit(pid, "You rub beeswax inside the hive. The smell draws scouting bees.")
	return {"ok": true, "action": "bait_hive"}


## E on a kept hive: take comb if bees live there, else pick it up.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if bool(e["bees"]):
		return gather(a, pid, id, e)
	var st: Dictionary = e["stack"]
	if a.give_stack(pid, st.duplicate(true)) == 0:
		return a._fail(pid, a._room_for(pid, st["item"]))
	a.entities.remove(id)
	a.feedback.emit(pid, "You pick up the empty hive.")
	return {"ok": true, "action": "pick_up_hive"}


## Is a wild colony within swarm range? Kept hives are only found by swarms
## from wild bees nearby (decided by Block): a hive set far from any wild bee
## tree stays empty, even beside full kept hives.
static func wild_bees_near(a: GameAuthority, pos: Vector3) -> bool:
	var r := float(cfg()["swarm_range_m"])
	for t in a.entities.of_type("tree"):
		if has_hive(t) and bees_in(a, t) and (t["pos"] as Vector3).distance_to(pos) <= r:
			return true
	return false


## Once a game day per empty kept hive: does a swarm move in? A seeded roll
## per hive and day, so it doesn't depend on when the pass runs. Called
## from the curing pass.
static func check_swarm(a: GameAuthority, id: int, e: Dictionary) -> void:
	if bool(e["bees"]):
		return
	var today := floori(a.clock.hours / 24.0)
	var from := int(e["checked_day"]) + 1
	if from > today:
		return
	e["checked_day"] = today
	if not wild_bees_near(a, e["pos"]):
		return
	var c := hive_cfg(e)
	var p := float(c["colonize_chance"]) * (float(c["bait_mult"]) if bool(e["baited"]) else 1.0)
	for d in range(maxi(from, today - 30), today + 1):
		if WorldGenerator.hash3(id, SWARM_SALT, d, 0) < p:
			e["bees"] = true
			e["baited"] = false
			e["combs"] = 0
			e["combs_h"] = float(d) * 24.0
			a.entities.changed(id)
			return


static func describe(a: GameAuthority, e: Dictionary) -> String:
	var name := ItemDefs.item_name(str((e["stack"] as Dictionary)["item"]))
	if bool(e["bees"]):
		return "%s: bees at work, %d of %d combs%s" % [name, combs(a, e), max_combs(e), " (smoked calm)" if smoked(a, e) else ""]
	return "%s: empty%s%s" % [name, ", baited with beeswax" if bool(e["baited"]) else "", "" if wild_bees_near(a, e["pos"]) else ", no wild bees nearby"]
