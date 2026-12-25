class_name WorldUses
extends RefCounted
## What an item leads to outside the crafting recipes (copper path check,
## asked for by Block, 2026-12-18): smelted in a crucible, washed in a pan,
## cast in a mould, pit-fired, ground in a mortar, burned as fuel or built
## into a furnace. The field guide's item pages, the inventory's details and
## the craft panel's "Leads to" line read it, so items whose uses are all
## out in the world no longer show none. Built from the game data only.
## Static and read-only.


## The item's uses outside recipes, most direct first:
## [{"name": short lower-case name of what it leads to, "text": the use as
## BBCode, links made by `linker(page, text)`}]. `linker` defaults to the
## field guide's link colour.
static func leads(iid: String, linker := Callable()) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var d := GameData.item(iid)
	if d.is_empty():
		return out
	var ln := linker if linker.is_valid() else func(p: String, t: String) -> String: return GuideBook.link(p, t)
	var sm := Smelting.cfg()
	# Smelting charge (question 653): ore, grains, nuggets and cakes melt to copper.
	if (sm.get("charge", {}) as Dictionary).has(iid):
		out.append({"name": "copper", "text": "smelted to copper in a %s on a charcoal fire, or in a %s (see %s)" % [
			ln.call("item:crucible", "crucible"), ln.call("entry:furnaces", "shaft furnace"), ln.call("entry:smelting", "smelting")]})
	# Washing crushed ore (question 601): in a pan or a sluice, into grains and now and then a nugget.
	if str(GameData.metal_cfg("crushed").get("item", "")) == iid:
		out.append({"name": ItemDefs.item_name("malachite_grains").to_lower(), "text": "washed in a %s or a %s into %s, now and then with a %s (see %s)" % [
			ln.call("item:panning_dish", "panning dish"), ln.call("item:plank_sluice", "plank sluice"),
			ln.call("item:malachite_grains", "malachite grains"), ln.call("item:native_copper", "native copper nugget"), ln.call("entry:mining", "mining")]})
	# A crucible melts copper; a mould shapes it.
	if Smelting.is_crucible(iid):
		out.append({"name": "molten copper", "text": "set in a fire pit, melts up to %s of copper on a charcoal fire for pouring into a mould (see %s)" % [
			Units.mass(float(d["crucible"].get("holds_kg", 0.5))), ln.call("entry:smelting", "smelting")]})
	if Smelting.is_mould(iid):
		var casts := str(d["mould"].get("casts", ""))
		out.append({"name": ItemDefs.item_name(casts).to_lower(), "text": "casts a %s from %s of molten copper poured from a crucible (see %s)" % [
			ln.call("item:" + casts, ItemDefs.item_name(casts).to_lower()), Units.mass(float(d["mould"].get("kg", 0.5))), ln.call("entry:smelting", "smelting")]})
	if Smelting.is_bellows(iid):
		out.append({"name": "a hotter fire", "text": "pumped at a fire, blows it hotter, so copper melts sooner (see %s)" % ln.call("entry:smelting", "smelting")})
	# Furnace parts (question 690).
	var fu: Dictionary = d.get("furnace", {})
	if bool(fu.get("lining", false)):
		out.append({"name": "a bowl furnace", "text": "set into a fire pit, makes it a %s that holds the heat round the crucible" % ln.call("entry:furnaces", "bowl furnace")})
	if bool(fu.get("tuyere", false)):
		out.append({"name": "a stronger blast", "text": "set through a %s's lining, the bellows blow straight into the charcoal" % ln.call("entry:furnaces", "bowl furnace")})
	if bool(fu.get("shaft", false)):
		out.append({"name": "a shaft furnace", "text": "stacked on a bowl furnace, makes a %s that smelts ore without a crucible" % ln.call("entry:furnaces", "shaft furnace")})
	# Pottery: greenware fires into the finished piece.
	var fires := str(d.get("greenware", {}).get("fires_into", ""))
	if fires != "":
		out.append({"name": ItemDefs.item_name(fires).to_lower(), "text": "dried, then pit-fired into a %s (see %s)" % [
			ln.call("item:" + fires, ItemDefs.item_name(fires).to_lower()), ln.call("entry:pottery", "pit firing")]})
	# Ground in a mortar.
	var grinds := str(d.get("grinds_into", ""))
	if grinds != "":
		out.append({"name": ItemDefs.item_name(grinds).to_lower(), "text": "ground in a mortar into %s" % ln.call("item:" + grinds, ItemDefs.item_name(grinds).to_lower())})
	# Threshed, winnowed or crushed (Pounding; Block, questions 1480 and 1485).
	for pk in [["threshes_into", "beaten on a threshing floor into %s"], ["winnows_into", "tossed in a basket into %s"],
			["crushes_into", "crushed on a crushing stone into %s"], ["rubs_into", "ground on a saddle quern into %s"]]:
		var hw: Dictionary = Pounding.how(iid, str(pk[0]))
		if not hw.is_empty():
			var mk := str(hw["item"])
			var also := []
			for x in hw.get("also", {}):
				also.append(ln.call("item:" + str(x), ItemDefs.item_name(str(x)).to_lower()))
			var what: String = ln.call("item:" + mk, ItemDefs.item_name(mk).to_lower())
			if not also.is_empty():
				what += " and " + " and ".join(also)
			out.append({"name": ItemDefs.item_name(mk).to_lower(), "text": str(pk[1]) % what})
	# Hung on a drying rack, or on one beside a fire to smoke (DryingRacks; the
	# fish and pelt path reviews, 2026-12-24: "Leads to" never named the rack).
	for rk in [["dries_into", "hung on a %s, dries into %s"], ["smokes_into", "hung on a %s beside a fire, smokes into %s"]]:
		var into := str(d.get(str(rk[0]), ""))
		if into != "":
			out.append({"name": ItemDefs.item_name(into).to_lower(), "text": str(rk[1]) % [
				ln.call("item:drying_rack", "drying rack"), ln.call("item:" + into, ItemDefs.item_name(into).to_lower())]})
	# Drawn out under a trip hammer (Machines; Block, question 1901 (b)).
	var draws := str(d.get("draws_into", {}).get("item", ""))
	if draws != "":
		out.append({"name": ItemDefs.item_name(draws).to_lower(), "text": "drawn out under a %s into %s" % [
			ln.call("item:trip_hammer", "trip hammer"), ln.call("item:" + draws, ItemDefs.item_name(draws).to_lower())]})
	# Mash squeezed through a strainer into juice (Juicing).
	var strains: Dictionary = d.get("strains_into", {})
	if not strains.is_empty():
		var jn := str((Liquids.defs().get(str(strains.get("liquid", "")), {}) as Dictionary).get("name", "juice"))
		out.append({"name": jn, "text": "squeezed through a cloth or grass basket into a set-down container: %s (see %s)" % [jn, ln.call("entry:juicing", "juicing")]})
	# Fuel that burns hot enough to melt copper.
	if str(d.get("fuel_material", "")) != "" and float(sm.get("charcoal_c", 0.0)) >= float(sm.get("melt_c", INF)) and str(d["fuel_material"]) == "charcoal":
		out.append({"name": "molten copper", "text": "fed to a %s, burns hot enough to melt copper in a crucible (see %s)" % [
			ln.call("entry:fire", "fire"), ln.call("entry:smelting", "smelting")]})
	return out


## The uses as one sentence ("" when there are none), for a "Leads to:" line.
static func sentence(iid: String, linker := Callable()) -> String:
	var ls := PackedStringArray()
	for u in leads(iid, linker):
		ls.append(str(u["text"]))
	if ls.is_empty():
		return ""
	var s := "; ".join(ls) + "."
	return s.substr(0, 1).to_upper() + s.substr(1)
