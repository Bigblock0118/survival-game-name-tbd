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
##
## Since 2026-12-21 (Kyle's honeycomb plan, Block's answers; BeeNests): a
## wild nest's hollow is cut open with an axe or adze before E takes comb,
## E lifts a kept hive's cap before it takes comb, brood comb comes after
## the honey combs, and stings and what keeps them off are in Stings. Hive
## raiders (HiveRaiders) can leave a kept hive tipped over: it builds no
## comb until E sets it upright.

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


## A wild hive tree or a kept hive: something bees can live in. A felled
## bee tree's log with its broken hollow can be smoked too (BeeNests).
static func is_home(e: Dictionary) -> bool:
	return e.get("type", "") == "beehive" or has_hive(e) or not BeeNests.log_nest(e).is_empty()


static func max_combs(e: Dictionary) -> int:
	return int(hive_cfg(e)["max_combs"]) if e["type"] == "beehive" else int(cfg()["per_hive"])


static func comb_hours(e: Dictionary) -> float:
	if e["type"] == "beehive":
		return float(hive_cfg(e)["comb_hours"]) * float(e.get("forage_mult", 1.0))
	return float(cfg()["regrow_hours"])


static func forage_cfg() -> Dictionary:
	return cfg().get("forage", {})


## Flowering patches near a kept hive set how fast it makes comb: rich_mult
## with rich_count or more in range, poor_mult with none. Stored on the hive
## (recomputed once a game day) so it isn't counted every frame.
static func forage_mult(a: GameAuthority, pos: Vector3) -> float:
	var c := forage_cfg()
	var r := float(c["range_m"])
	var n := 0
	for p in a.entities.within_xz(pos, r, ["plant"]):
		if bool(GameData.plant(p["species"]).get("bee_forage", false)) and not Gathering.plant_picked(p) \
				and (p["pos"] as Vector3).distance_to(pos) <= r:
			n += 1
	if n >= int(c["rich_count"]):
		return float(c["rich_mult"])
	if n == 0:
		return float(c["poor_mult"])
	return 1.0


## A colony (wild or kept) within forage range of this flowering patch: it
## gets pollinated and grows back sooner after picking.
static func pollinated(a: GameAuthority, e: Dictionary) -> bool:
	if not bool(GameData.plant(e["species"]).get("bee_forage", false)):
		return false
	var r := float(forage_cfg()["range_m"])
	var pos: Vector3 = e["pos"]
	for h in a.entities.within_xz(pos, r, ["beehive"]):
		if bool(h["bees"]) and (h["pos"] as Vector3).distance_to(pos) <= r:
			return true
	for t in a.entities.within_xz(pos, r, ["tree"]):
		if has_hive(t) and bees_in(a, t) and (t["pos"] as Vector3).distance_to(pos) <= r:
			return true
	return false


## Is a colony living there now? A wild hollow holds bees only in the bee
## years whose swarms chose it (BeeForecast: the nests move each late spring,
## Kyle's question 3010), and a wild colony that left comes back after
## abscond_hours; a kept hive stays empty until a swarm finds it.
static func bees_in(a: GameAuthority, e: Dictionary) -> bool:
	if e.get("type", "") == "beehive":
		return bool(e.get("bees", false))
	if not has_hive(e) or not BeeForecast.occupied(e, bee_year(a), latitude(a, e)):
		return false
	return stale(a, e) or a.clock.hours >= float(e.get("gone_until", -1.0e9))


## The bee year now (BeeForecast.bee_year).
static func bee_year(a: GameAuthority) -> int:
	return BeeForecast.bee_year(a.clock.hours)


static func latitude(a: GameAuthority, e: Dictionary) -> float:
	return Climate.latitude_at(a.world, e["pos"])


## Was a wild hollow's comb and colony state written in an earlier bee year?
## A new swarm lives there now (or none does): what was taken or left before
## no longer counts. A hollow with no year on it (older saves) is this year's.
static func stale(a: GameAuthority, e: Dictionary) -> bool:
	return e.get("type", "") == "tree" and e.has("bee_year") and int(e["bee_year"]) != bee_year(a)


## Note this bee year on a wild hollow whose state is being written.
static func mark_year(a: GameAuthority, e: Dictionary) -> void:
	if e.get("type", "") == "tree":
		e["bee_year"] = bee_year(a)


## Combs now: one more per comb_hours since the count was last set.
static func combs(a: GameAuthority, e: Dictionary) -> int:
	if not is_home(e) or not bees_in(a, e):
		return 0
	var per := max_combs(e)
	if not e.has("combs") or stale(a, e):
		return per
	if bool(e.get("tipped", false)):
		return int(e["combs"])   # knocked over (HiveRaiders): no comb till it's set upright
	var back := floori((a.clock.hours - float(e.get("combs_h", a.clock.hours))) / comb_hours(e))
	return mini(per, int(e["combs"]) + maxi(0, back))


static func smoked(a: GameAuthority, e: Dictionary) -> bool:
	return e.has("smoked_h") and a.clock.hours - float(e["smoked_h"]) <= float(cfg()["smoke_hours"])


## Right-click a smouldering ember onto a hive: the smoke calms the bees.
## The ember keeps smouldering.
static func smoke(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if not bees_in(a, e) and not BeeNests.angry(a, e):
		return a._fail(pid, "No bees live there to smoke.")
	e["smoked_h"] = a.clock.hours
	a.entities.changed(id)
	a.feedback.emit(pid, "You hold the smouldering ember to the entrance: the bees go quiet. Take the comb soon (about %s)." % Fires.game_time(float(cfg()["smoke_hours"])))
	return {"ok": true, "action": "smoke_bees"}


## E on a colony: take one comb. Unsmoked bees sting; the last comb drives
## the colony out.
static func gather(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if e.get("type", "") == "tree" and not BeeNests.is_open(e):
		return a._fail(pid, "The bees come and go through a narrow crack: cut it wider with an axe or adze to get at the comb (smoke them first).")
	if e.get("type", "") == "beehive" and not BeeNests.cap_open(a, e):
		return BeeNests.lift_cap(a, pid, id, e)
	var n := combs(a, e)
	if n <= 0 and BeeNests.brood_left(a, e):
		return BeeNests.take_brood(a, pid, id, e)
	if n <= 0:
		if not bees_in(a, e):
			return a._fail(pid, "The bees have left this hive.")
		return a._fail(pid, "The bees have no comb to spare yet. They build it back over a few days.")
	var why := a._room_for(pid, "honeycomb")
	if why != "":
		return a._fail(pid, why)
	a.give_stack(pid, Quality.make_stack("honeycomb"))
	var pp := int(cfg().get("propolis_per_comb", 0))
	if pp > 0:
		var ps := Quality.make_stack("propolis", pp)
		if a.give_stack(pid, ps) <= 0:
			a._spawn_item(ps, a.players[pid]["pos"])
	e["combs"] = n - 1
	e["combs_h"] = a.clock.hours
	mark_year(a, e)
	var msg := "You break off a honeycomb and a lump of propolis (%d combs left)." % (n - 1)
	var stung := false
	if not Stings.calm(a, e, BeeNests._bees_at(e)):
		stung = true
		msg += "  " + Stings.line(a, pid, Stings.sting(a, pid, float(Stings.cfg().get("health", cfg()["sting_health"]))))
	var left := n - 1 == 0
	if left:
		_abscond(a, e)
		msg += "  That was the last comb: with no stores left the colony leaves. Leave at least one comb to keep the bees. The comb with bee grubs is still there for the taking."
	a.entities.changed(id)
	a.feedback.emit(pid, msg)
	return {"ok": true, "action": "gather_honey", "left": n - 1, "stung": stung, "absconded": left}


static func _abscond(a: GameAuthority, e: Dictionary) -> void:
	e["combs"] = 0
	e["left_h"] = a.clock.hours   # its brood stays a while (BeeNests.brood_left)
	e.erase("smoked_h")
	if e["type"] == "beehive":
		e["bees"] = false
		e["checked_day"] = floori(a.clock.hours / 24.0)
	else:
		e["gone_until"] = a.clock.hours + float(cfg()["abscond_hours"])
		e["combs_h"] = e["gone_until"]
		mark_year(a, e)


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
	if not PlacedThings.is_free(a, pos, 0.6):   # one list for every placed thing (Block, question 1651)
		return a._fail(pid, "There's something there already.")
	var st := Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	var id := a.entities.add({"type": "beehive", "pos": pos, "stack": st, "bees": false, "combs": 0,
		"combs_h": a.clock.hours, "baited": false, "checked_day": floori(a.clock.hours / 24.0), "forage_mult": forage_mult(a, pos),
		"raised": HiveRaiders.raised(a, mc + Vector3i(0, 1, 0))}, true)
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


## E on a kept hive: set it upright if raiders knocked it over, lift its cap
## or take comb if bees live there, else pick it up.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if bool(e.get("tipped", false)):
		return HiveRaiders.set_upright(a, pid, id, e)
	if bool(e["bees"]) or BeeNests.brood_left(a, e):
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
	for t in a.entities.within_xz(pos, r, ["tree"]):
		if has_hive(t) and bees_in(a, t) and (t["pos"] as Vector3).distance_to(pos) <= r:
			return true
	return false


## Once a game day per empty kept hive: does a swarm move in? A seeded roll
## per hive and day, so it doesn't depend on when the pass runs. Called
## from the curing pass.
static func check_swarm(a: GameAuthority, id: int, e: Dictionary) -> void:
	var today := floori(a.clock.hours / 24.0)
	var from := int(e["checked_day"]) + 1
	if from > today:
		return
	e["checked_day"] = today
	if bool(e["bees"]):
		# Re-count the flowers once a day; keep the combs already made.
		var fm := forage_mult(a, e["pos"])
		if not is_equal_approx(fm, float(e.get("forage_mult", 1.0))):
			e["combs"] = combs(a, e)
			e["combs_h"] = a.clock.hours
			e["forage_mult"] = fm
		return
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
			e["arrived_h"] = float(d) * 24.0   # a new colony: brood of its own (BeeNests)
			a.entities.changed(id)
			return


static func describe(a: GameAuthority, e: Dictionary) -> String:
	var name := ItemDefs.item_name(str((e["stack"] as Dictionary)["item"]))
	var fm := float(e.get("forage_mult", 1.0))
	var flowers := "  ·  " + ("plenty of flowers nearby" if fm < 1.0 else ("no flowers nearby: slow" if fm > 1.0 else "some flowers nearby"))
	var extra := HiveRaiders.describe(a, e)
	if bool(e["bees"]):
		var sealed := BeeForecast.seal_text(BeeForecast.seal(a.clock.hours, e, latitude(a, e)))   # Kyle, question 3013
		return "%s: bees at work, %d of %d combs%s%s%s%s" % [name, combs(a, e), max_combs(e), " (smoked calm)" if Stings.calm(a, e, e["pos"]) else "",
			"" if sealed == "" else ", " + sealed, flowers, extra]
	return "%s: empty%s%s%s" % [name, ", baited with beeswax" if bool(e["baited"]) else "", "" if wild_bees_near(a, e["pos"]) else ", no wild bees nearby", extra]


# --- mead ------------------------------------------------------------------------------

static func mead_cfg() -> Dictionary:
	return cfg().get("mead", {})


## A full, watertight container the player carries, for honey water.
static func mead_vessel(a: GameAuthority, pid: int) -> Dictionary:
	for pair in Inventory.stacks(a.inventory(pid)):
		var st: Dictionary = pair[1]
		if WaterContainers.holds_water(st["item"]) and not Sealing.leaks(st) \
				and WaterContainers.water_l(st) >= WaterContainers.capacity(st["item"]) - 0.001 \
				and float(st.get("brew_combs", 0.0)) < float(mead_cfg()["max_combs"]) - 0.001 \
				and Liquids.kind(st) in [Liquids.WATER, Liquids.MEAD]:
			return st
	return {}


## Right-click with a honeycomb, not aimed at anything, while carrying a full
## watertight container: dissolve the honey into it (the wax is kept).
static func wants_mead(a: GameAuthority, pid: int, target: Dictionary) -> bool:
	return target.get("kind", "") == "" and not mead_vessel(a, pid).is_empty()


static func start_mead(a: GameAuthority, pid: int, addr: String) -> Dictionary:
	var st := mead_vessel(a, pid)
	if st.is_empty():
		return a._fail(pid, "Fill a watertight container to the brim first.")
	Inventory.remove(a.inventory(pid), addr, 1)
	var wax := Quality.make_stack("beeswax")
	if a.give_stack(pid, wax) <= 0:
		a._spawn_item(wax, a.players[pid]["pos"])
	st["brew_combs"] = float(st.get("brew_combs", 0.0)) + 1.0
	st["brew_kcal"] = float(st.get("brew_kcal", 0.0)) + float(Survival.food_of("honeycomb").get("kcal", 0.0))
	st["brew_h"] = a.clock.hours
	st.erase(Souring.AIR_KEY)   # more honey starts the brew again
	a.inventory_changed.emit(pid)
	a.feedback.emit(pid, "You squeeze the honey into the %s and keep the wax. Leave it sealed for about %s and it ferments into mead." % [
		ItemDefs.item_name(st["item"]).to_lower(), Fires.game_time(float(mead_cfg()["ferment_hours"]))])
	return {"ok": true, "action": "start_mead"}


## Liquid honey poured into a full container of water starts mead by measure
## (Block's answer to question 1332, 2026-12-21; the comb route above is the
## same brew by whole combs). `from` holds drained honey, `to` is a full
## watertight container of water or mead that can take more honey.
static func honey_brewable(from: Dictionary, to: Dictionary) -> bool:
	return Liquids.kind(from) == BeeNests.HONEY and WaterContainers.holds_water(str(to.get("item", ""))) \
		and not Sealing.leaks(to) and Liquids.room(to) <= 0.0001 and Liquids.kind(to) in [Liquids.WATER, Liquids.MEAD] \
		and float(to.get("brew_combs", 0.0)) < float(mead_cfg()["max_combs"]) - 0.001


## Pour what honey fits (up to max_combs combs' worth in all, honey_l a comb)
## from `st` (yours) into the set-down vessel `v`: the water takes it, the
## brew restarts, and each sip gives the honey's food energy.
static func pour_honey(a: GameAuthority, pid: int, id: int, v: Dictionary, st: Dictionary) -> Dictionary:
	var to: Dictionary = v["stack"]
	var per := float(BeeNests.cfg().get("honey_l", 0.15))
	var room_l := (float(mead_cfg()["max_combs"]) - float(to.get("brew_combs", 0.0))) * per
	var moved := minf(Liquids.amount(st), room_l)
	var what := ItemDefs.item_name(str(to["item"])).to_lower()
	if moved <= 0.001:
		return a._fail(pid, "The %s already holds all the honey its water will take." % what)
	to["brew_combs"] = float(to.get("brew_combs", 0.0)) + moved / per
	to["brew_kcal"] = float(to.get("brew_kcal", 0.0)) + moved * float((Liquids.defs().get("honey", {}) as Dictionary).get("kcal_per_l", 0.0))
	to["brew_h"] = a.clock.hours
	to.erase(Souring.AIR_KEY)   # more honey starts the brew again
	st["water_l"] = Liquids.amount(st) - moved
	if Liquids.amount(st) <= 0.0001:
		Liquids.empty(st)
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You stir %s of honey into the %s. Leave it sealed for about %s and it ferments into mead." % [
		Units.volume(moved, 2), what, Fires.game_time(float(mead_cfg()["ferment_hours"]))])
	return {"ok": true, "action": "brew_honey", "id": id, "moved_l": moved}


static func is_mead(a: GameAuthority, st: Dictionary) -> bool:
	return st.has("brew_h") and a.clock.hours - float(st["brew_h"]) >= float(mead_cfg()["ferment_hours"])


## Called for each sip from a container: honey water and mead feed you too.
static func sip_extra(a: GameAuthority, v: Dictionary, st: Dictionary, sip: float) -> String:
	if not st.has("brew_h"):
		return ""
	var cap := WaterContainers.capacity(st["item"])
	var kcal := float(st["brew_kcal"]) * sip / maxf(cap, 0.001)
	v["kcal"] = minf(float(Survival.cfg("nutrition")["max_kcal"]), float(v["kcal"]) + kcal)
	if Liquids.kind(st) == "meadwort":
		return "Meadwort: fragrant and warming (%+d kcal)." % roundi(kcal) if is_mead(a, st) else "Meadowsweet honey water, still fermenting (%+d kcal)." % roundi(kcal)
	return "Mead: sweet and warming (%+d kcal)." % roundi(kcal) if is_mead(a, st) else "Honey water (%+d kcal). It isn't mead yet." % roundi(kcal)


## Emptied or refilled: the brew is gone.
static func clear_brew(st: Dictionary) -> void:
	if st.get("liquid") == "meadwort":
		st.erase("liquid")
	st.erase("brew_h")
	st.erase("brew_kcal")
	st.erase("brew_combs")
	st.erase(Souring.AIR_KEY)


# --- right click (RmbTable) ----------------------------------------------


static func rmb_mead() -> RmbRow:
	return RmbRow.make("bees.mead",
		func(c: RmbClick) -> bool: return c.item == "honeycomb" and Bees.wants_mead(c.a, c.pid, c.target),
		func(c: RmbClick) -> Dictionary: return Bees.start_mead(c.a, c.pid, c.addr)).sent()


static func rmb_smoke() -> RmbRow:
	return RmbRow.make("bees.smoke",
		func(c: RmbClick) -> bool: return Embers.is_ember(c.item) and Bees.is_home(c.e),
		func(c: RmbClick) -> Dictionary: return Bees.smoke(c.a, c.pid, c.id, c.e)).at(RmbRow.ANY_ENTITY)


static func rmb_bait() -> RmbRow:
	return RmbRow.make("hive.wax",
		func(c: RmbClick) -> bool: return c.item == "beeswax",
		func(c: RmbClick) -> Dictionary: return Bees.bait(c.a, c.pid, c.id, c.e, c.addr)).at("beehive").sent_when(func(c: RmbClick) -> bool: return c.type == "beehive" and c.item == "beeswax")


static func rmb_set_down() -> RmbRow:
	return RmbRow.make("hive.set_down",
		func(c: RmbClick) -> bool: return Bees.is_hive_item(c.item),
		func(c: RmbClick) -> Dictionary: return Bees.set_down(c.a, c.pid, c.addr, c.target)).sent()
