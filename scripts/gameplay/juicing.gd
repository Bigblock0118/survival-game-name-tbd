class_name Juicing
extends RefCounted
## Berry juice (asked for by Block, 2026-12-21; question 1495: mash, then
## strain). Static helpers, called through the authority.
##
## Berries grind in the mortar into mash (their item's grinds_into). Mash
## right-clicked onto a set-down vessel, with a cloth or a grass basket
## carried to strain it through, gives juice into the vessel (a liquid in
## data/survival.json hydration "liquids") and pulp back (the mash item's
## "strains_into": {"liquid", "litres", "pulp", "unsafe"}). How much juice
## a strainer lets through is in survival.json "juicing" "strainers".
##
## Juice keeps the game hour it was pressed in the stack's "juice_h"
## (mixed by litres when poured, Liquids.AGE_KEYS). Juice whose liquid has
## "ferments_into" turns into that (berry wine) after "ferment_h" hours in a
## container that doesn't leak, like birch sap; berry wine left open sours
## into vinegar (Souring). Elderberry juice is pressed "unsafe": a sip
## upsets the stomach like pond water until it has boiled (UnsafeWater).

const AGE_KEY := "juice_h"


static func cfg() -> Dictionary:
	return Survival.cfg("juicing")


static func how(item_id: String) -> Dictionary:
	return GameData.item(item_id).get("strains_into", {})


## Mash that a cloth or basket can strain (an item with `strains_into`, not one
## that is `press_only`, like oil seeds).
static func is_mash(item_id: String) -> bool:
	return not how(item_id).is_empty() and not bool(how(item_id).get("press_only", false))


## Anything the screw press can squeeze: mash, and oil seeds (Q1501).
static func pressable(item_id: String) -> bool:
	return not how(item_id).is_empty()


## How many of `item_id` make one pressing (its `takes`, 1 for mash).
static func takes(item_id: String) -> int:
	return maxi(1, int(how(item_id).get("takes", 1)))


## The strainers and the share of the juice each lets through.
static func strainers() -> Dictionary:
	return cfg().get("strainers", {})


## The best strainer a player carries ("" for none).
static func strainer(inv: Dictionary) -> String:
	var best := ""
	var share := 0.0
	for it: String in strainers():
		var s := float(strainers()[it])
		if s > share and Inventory.count_item(inv, it) > 0:
			best = it
			share = s
	return best


## Would right-clicking `item` onto entity `v` strain it?
static func wants(item: String, v: Dictionary) -> bool:
	if not is_mash(item) or v.get("type", "") != "vessel":
		return false
	return WaterContainers.holds_water(str((v.get("stack", {}) as Dictionary).get("item", "")))


## Why mash can't be strained into vessel `v` by player `pid` ("" when it can).
static func refuse(a: GameAuthority, pid: int, item: String, v: Dictionary) -> String:
	var vs: Dictionary = v["stack"]
	var what := ItemDefs.item_name(str(vs["item"])).to_lower()
	if strainer(a.inventory(pid)) == "":
		return str(cfg().get("no_strainer", "Carry a cloth or a grass basket to strain it through."))
	if JarLids.has_lid(vs):
		return JarLids.refuse(vs)
	if not (v.get("food", []) as Array).is_empty() or not (v.get("stones", []) as Array).is_empty():
		return "Take what's in the %s out first." % what
	var liquid := str(how(item).get("liquid", ""))
	var k := Liquids.kind(vs)
	if k != "" and k != liquid:
		return "The %s holds %s: empty it first." % [what, Liquids.name_of(vs)]
	if Liquids.room(vs) <= 0.0001:
		return "The %s is full." % what
	return ""


## Right-click mash onto a set-down vessel: strain one mash into it.
static func strain(a: GameAuthority, pid: int, id: int, v: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	if not a._in_reach(pid, v["pos"]):
		return a._fail(pid, "Too far away.")
	var item: String = st["item"]
	var why := refuse(a, pid, item, v)
	if why != "":
		return a._fail(pid, why)
	var h := how(item)
	var through := strainer(inv)
	var vs: Dictionary = v["stack"]
	var litres := float(h.get("litres", 0.15)) * float(strainers()[through])
	var had := Liquids.amount(vs)
	var moved := Liquids.add(vs, str(h["liquid"]), litres)
	# Fresh juice: its pressing hour mixes in by litres.
	vs[AGE_KEY] = (float(vs.get(AGE_KEY, a.clock.hours)) * had + a.clock.hours * moved) / maxf(had + moved, 0.0001)
	if bool(h.get("unsafe", false)):
		vs["unsafe"] = true
	Inventory.remove(inv, addr, 1)
	var pulp := str(h.get("pulp", ""))
	if pulp != "":
		Panning.give_or_drop(a, pid, pulp, 1, a.players[pid]["pos"])
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	var what := ItemDefs.item_name(str(vs["item"])).to_lower()
	var tail := "" if moved >= litres - 0.0001 else " It's full now."
	var stain := Dyes.stain_cloth(a, pid, str(h["liquid"]), through)   # the cloth takes the colour (Q1496)
	if stain != "":
		tail += " The %s is stained %s." % [ItemDefs.item_name(through).to_lower(), stain.replace("_", " ")]
	a.feedback.emit(pid, "You squeeze the mash through the %s: %s of %s runs into the %s (%s in it).%s" % [
		ItemDefs.item_name(through).to_lower(), Units.volume(moved), Liquids.name_of(vs), what, Units.volume(Liquids.amount(vs)), tail])
	return {"ok": true, "action": "strain", "id": id, "moved_l": moved, "strainer": through, "position": v["pos"]}


# --- fermenting ------------------------------------------------------------------

## Juice that has stood its liquid's ferment_h in a container that doesn't
## leak turns into its ferments_into. Undated juice starts counting at
## `now`. Returns true when it turned.
static func ferment(st: Dictionary, now: float) -> bool:
	var d: Dictionary = Liquids.defs().get(Liquids.kind(st), {})
	if not d.has("ferments_into"):
		return false
	if not st.has(AGE_KEY):
		st[AGE_KEY] = now
		return false
	if Sealing.leaks(st) or now - float(st[AGE_KEY]) < float(d.get("ferment_h", 48.0)):
		return false
	var unsafe := bool(st.get("unsafe", false))
	var l := Liquids.amount(st)
	Liquids.empty(st)
	st["water_l"] = l   # set, not added: the press trough has no holds_water_l
	st["liquid"] = str(d["ferments_into"])
	if unsafe:
		st["unsafe"] = true   # raw elderberry juice is still raw once it has fermented
	return true


## Ferment the juice carried by players, standing in set-down vessels and
## kept in placed storage (from the authority's curing pass).
static func ferment_all(a: GameAuthority, placed := true) -> void:
	var now := a.clock.hours
	for pid in a.players:
		var turned := ""
		for st in CarriedStacks.all(a.inventory(pid)):
			if ferment(st, now):
				turned = str((Liquids.defs().get(Liquids.kind(st), {}) as Dictionary).get("name", "wine"))
		if turned != "":
			a.inventory_changed.emit(pid)
			# Names what it became, so crab apple juice doesn't say berry wine (question 3441).
			a.feedback.emit(pid, str(cfg().get("fermented", "The juice you carry has fermented into %s.")) % turned)
	if placed:
		for v in a.entities.typed("vessel"):
			if ferment(v["stack"], now):
				a.entities.changed(int(v["id"]))
		for e in a.entities.typed("storage"):
			var any := false
			for st in Storage.contents(e):
				if st is Dictionary and ferment(st, now):
					any = true
			if any:
				a.entities.changed(int(e["id"]))
	JuicePress.ferment_all(a, now)


# --- right click (RmbTable) ----------------------------------------------


static func rmb_strain() -> RmbRow:
	# Mash squeezed into juice (Q1495).
	return RmbRow.make("juice.strain",
		func(c: RmbClick) -> bool: return Juicing.wants(c.item, c.e),
		func(c: RmbClick) -> Dictionary: return Juicing.strain(c.a, c.pid, c.id, c.e, c.addr)).at("vessel")
