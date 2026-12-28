class_name Butchery
extends RefCounted
## Butchery (M4.1, first draft; decided by Block: a butcher action on the
## sharp flake and the hand axe, a carcass worked in ordered steps such as
## skin, gut, joint). Hold left click on a carcass with a butcher tool; each
## step takes its swings (divided by the tool's butcher speed) and gives its
## items. The carcass spoils like raw meat, and the meat and fat taken from
## it keep its freshness. Called through GameAuthority. Numbers in
## data/animals.json "carcass" and the tools' butcher entries.
##
## Entity: {"type": "carcass", "species", "kind" (carcass key), "pos", "yaw",
## "step", "work", "spoil"}, plus "young" and "yield" for a young animal's.


static func carcass_cfg(kind: String) -> Dictionary:
	return GameData.animals_cfg("carcass").get(kind, {})


static func make(animal: Dictionary) -> Dictionary:
	var kind: String = Animals.spec(animal["species"])["carcass"]
	var pos: Vector3 = WildFliers.foot(animal)   # shot in the air or up a tree, it falls to the ground
	var c := {"type": "carcass", "species": animal["species"], "kind": kind, "pos": pos,
		"yaw": float(animal.get("yaw", 0.0)), "step": 0, "work": 0, "spoil": 0.0}
	if bool(animal.get("white", false)):
		c["white"] = true   # in its winter coat (the mountain hare)
	if Husbandry.is_young(animal):
		c["young"] = true   # drawn and sized as the young one it was
		c["yield"] = Husbandry.scale_of(animal)   # a young one gives less (Husbandry)
	if Cattle.is_cattle(animal):
		c["bred"] = Cattle.bred(animal)   # drawn as the cow it was
		c["coat"] = Cattle.coat_of(animal)
	var gear := Leading.gear_stacks(animal)
	if not gear.is_empty():
		c["gear"] = gear   # what it wore, taken off at the first cut (Packs.shed)
	if animal.has(Lifting.CARGO):
		c[Lifting.CARGO] = (animal[Lifting.CARGO] as Array).duplicate(true)   # and what it carried
	return c


## The hide material of a species ("boar_hide", "deer_hide" for both deer),
## or "" when it has none.
static func hide_of(species: String) -> String:
	for m in [species + "_hide", species.get_slice("_", species.get_slice_count("_") - 1) + "_hide"]:
		if not GameData.material(m).is_empty():
			return m
	return ""


## Part choices so an organ taken from a carcass (a bladder, a stomach) is
## made of that animal's hide, not the item's default (deer): a boar's
## bladder is a boar's (Kyle, 2026-12-20).
static func hide_choices(item_id: String, species: String) -> Array:
	var hide := hide_of(species)
	var out := []
	for pd in GameData.item(item_id).get("parts", []):
		var cat := str(GameData.material(str((pd as Dictionary).get("default", ""))).get("category", ""))
		out.append({"material": hide} if hide != "" and cat == "hide" else {})
	return out


static func steps(e: Dictionary) -> Array:
	return carcass_cfg(e["kind"]).get("steps", [])


static func current(e: Dictionary) -> Dictionary:
	var s := steps(e)
	var i := int(e["step"])
	return s[i] if i < s.size() else {}


static func can_butcher(tool_id: String) -> bool:
	return ToolDefs.tool_data(tool_id).has("butcher")


static func _spec(tool_id: String) -> Dictionary:
	return ToolDefs.tool_data(tool_id).get("butcher", {})


## `edge`: the cut speed of the tool's edge (ToolDefs.cut_speed: obsidian
## cuts faster; Block, question 1040).
static func swing_seconds(tool_id: String, q: float, edge := 1.0) -> float:
	return float(_spec(tool_id).get("swing", 0.7)) / (Quality.tool_speed(q) * maxf(edge, 0.1))


static func swings_needed(e: Dictionary, tool_id: String, edge := 1.0) -> int:
	var st := current(e)
	return maxi(1, ceili(float(st.get("swings", 1)) / maxf(0.1, float(_spec(tool_id).get("speed", 1.0)) * edge) - 0.0001))


static func swing(a: GameAuthority, pid: int, id: int, e: Dictionary, tool_id: String, q: float, edge := 1.0) -> Dictionary:
	if not can_butcher(tool_id):
		return a._fail(pid, "Butcher it with a sharp edge: a sharp flake, stone knife, scraper or hand axe.")
	var st := current(e)
	if st.is_empty():
		return a._fail(pid, "")
	if not a._rate_ok(pid, swing_seconds(tool_id, q, edge)):
		return {"ok": false, "reason": "rate"}
	Packs.shed(a, e)
	var need := swings_needed(e, tool_id, edge)
	e["work"] = int(e["work"]) + 1
	var res := {"ok": true, "action": "butcher", "verb": st["verb"], "progress": float(e["work"]) / need}
	if int(e["work"]) < need:
		a.entities.changed(id)
		a._wear_held(pid, tool_id, -1, res)
		return res
	e["work"] = 0
	e["step"] = int(e["step"]) + 1
	var got := PackedStringArray()
	var dropped := false
	for g in st.get("gives", []):
		var out := Quality.make_stack(str(g[0]), maxi(1, roundi(int(g[1]) * float(e.get("yield", 1.0)))),
			hide_choices(str(g[0]), str(e["species"])))
		FishFrames.mark_species(out, str(e["species"]))   # a gutted fish keeps its species (Kyle, 2026-12-24)
		if Spoilage.perishable(out["item"]):
			out["spoil"] = float(e["spoil"])
			if Spoilage.frac(out) >= 2.0:
				Spoilage.rot(out)
		got.append("%d %s" % [int(out["count"]), ItemDefs.item_name(out["item"]).to_lower()])
		# The journal notes a first pelt, brains or sinew like a first pickup, so
		# its "could become" line points at scraping and tanning (the
		# pelt-to-clothes review, 2026-12-24: butchery wrote nothing).
		Journal.found(a, pid, str(out["item"]))
		var n := a.give_stack(pid, out)
		if n < int(out["count"]):
			var rest := out.duplicate(true)
			rest["count"] = int(out["count"]) - n
			a._spawn_item(rest, e["pos"])
			dropped = true
	res["completed"] = st["verb"]
	if int(e["step"]) >= steps(e).size():
		a.entities.remove(id)
		res["used_up"] = true
	else:
		a.entities.changed(id)
	var msg := "%s: done." % st["verb"]
	if not got.is_empty():
		msg = "%s: you get %s." % [st["verb"], ", ".join(got)]
	if not current(e).is_empty():
		msg += "  Next: %s." % str(current(e)["verb"]).to_lower()
	if dropped:
		msg += "  What didn't fit is on the ground."
	a.feedback.emit(pid, msg)
	a._wear_held(pid, tool_id, -1, res)
	return res


## Spoil a carcass lying out by `hours` (air temperature only).
static func spoil(a: GameAuthority, e: Dictionary, hours: float) -> bool:
	var before := float(e["spoil"])
	var st := {"item": carcass_cfg(e["kind"])["spoils_as"], "count": 1, "spoil": before}
	Spoilage.advance(st, hours, Spoilage.temp_mult(Survival.air_c(a.clock.hours, Climate.latitude_at(a.world, e["pos"]), Climate.cool_at(a.world, e["pos"]))))
	e["spoil"] = float(st.get("spoil", 2.0)) if st["item"] != Spoilage.cfg()["rotten_item"] else 2.0
	return int(before) != int(e["spoil"])


static func describe(e: Dictionary) -> String:
	var t := "%s carcass" % str(Animals.spec(e["species"]).get("name", e["species"]))
	if e.has("killed_by"):
		t += ", part eaten by a %s" % Animals.name_of({"species": e["killed_by"]}).to_lower()
	elif bool(e.get("fell", false)):
		t += ", killed in a fall"
	elif e.has("scavenged_by"):
		t += ", picked at by a %s" % Animals.name_of({"species": e["scavenged_by"]}).to_lower()
	var st := current(e)
	if not st.is_empty():
		t += " (next: %s)" % str(st["verb"]).to_lower()
	if float(e["spoil"]) >= 2.0:
		t += ", rotten"
	elif float(e["spoil"]) >= 1.0:
		t += ", going off"
	return t
