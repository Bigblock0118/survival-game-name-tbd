class_name Bees
extends RefCounted
## Wild bees (M4.1 wild animals, decided by Block): some hollow oaks hold a
## hive. Right-click a smouldering ember (amadou) onto the tree to smoke the
## bees calm for a while; then E takes a honeycomb. Taking comb from bees
## that aren't smoked stings. A robbed hive builds comb back over game time.
## Eating a comb leaves its beeswax (WildFoods). Numbers in data/items.json
## (honeycomb "hive"). Called through the authority.

const SALT := 93


static func cfg() -> Dictionary:
	return GameData.item("honeycomb").get("hive", {})


## Does this standing tree hold a hive? Stable per entity id.
static func has_hive(e: Dictionary) -> bool:
	var c := cfg()
	if e.get("type", "") != "tree" or e.get("species", "") != c.get("species", ""):
		return false
	return WorldGenerator.hash3(int(e.get("id", 0)), SALT, 0, 0) < float(c["chance"])


## Combs in the hive now: one more per regrow_hours since it was last robbed.
static func combs(a: GameAuthority, e: Dictionary) -> int:
	if not has_hive(e):
		return 0
	var c := cfg()
	var per := int(c["per_hive"])
	if not e.has("combs"):
		return per
	var back := floori((a.clock.hours - float(e.get("combs_h", a.clock.hours))) / float(c["regrow_hours"]))
	return mini(per, int(e["combs"]) + maxi(0, back))


static func smoked(a: GameAuthority, e: Dictionary) -> bool:
	return e.has("smoked_h") and a.clock.hours - float(e["smoked_h"]) <= float(cfg()["smoke_hours"])


## Right-click a smouldering ember onto a hive tree: the smoke calms the bees.
## The ember keeps smouldering.
static func smoke(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	e["smoked_h"] = a.clock.hours
	a.entities.changed(id)
	a.feedback.emit(pid, "You hold the smouldering ember to the hollow: the bees go quiet. Take the comb soon (about %s)." % Fires.game_time(float(cfg()["smoke_hours"])))
	return {"ok": true, "action": "smoke_bees"}


## E on a hive tree: take one comb. Unsmoked bees sting.
static func gather(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var n := combs(a, e)
	if n <= 0:
		return a._fail(pid, "The bees have no comb to spare yet. They build it back over a few days.")
	var why := a._room_for(pid, "honeycomb")
	if why != "":
		return a._fail(pid, why)
	a.give_stack(pid, Quality.make_stack("honeycomb"))
	e["combs"] = n - 1
	e["combs_h"] = a.clock.hours
	a.entities.changed(id)
	var msg := "You break off a honeycomb (%d left)." % (n - 1)
	var stung := false
	if not smoked(a, e):
		var v := a.vitals(pid)
		Survival.hurt(v, float(cfg()["sting_health"]))
		stung = true
		msg += "  The bees swarm out and sting you (health %d). Smoke them first with a smouldering ember." % roundi(Survival.health(v))
	a.feedback.emit(pid, msg)
	return {"ok": true, "action": "gather_honey", "left": n - 1, "stung": stung}
