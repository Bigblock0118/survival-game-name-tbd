extends RefCounted
## Smoke checks for bronze as a trade good and what it does for a band's
## growth (Block, 2026-12-28; BronzeTrade, SettlementGrowth). A found step.


static func run(t) -> void:
	print("-- Bronze in trade: its worth, a fed camp growing into a village, its shelters")
	var a: GameAuthority = t.authority
	_worth(t)
	var growth: GDScript = load("res://tests/smoke_settlement_growth.gd")
	var sites := SettlementSites.sites_of(a.world)
	t.check(not sites.is_empty(), "test world has a band site for the bronze checks")
	if sites.is_empty():
		return
	var s: Dictionary = sites[0]
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_hours := a.clock.hours
	var saved_set: Dictionary = a.settlements.duplicate(true)
	var blocks: Dictionary = growth._snapshot_area(a.world, s["pos"], 14)
	_trade(t, a, s)
	_village(t, a, s)
	for e in a.entities.typed(Settlements.TYPE):
		a.entities.remove(int(e["id"]))
	growth._restore_area(a.world, blocks)
	a.settlements = saved_set
	a.clock.hours = saved_hours
	a.update_player_position(1, saved_pos)


static func _of(item: String, metal: String, n := 1) -> Dictionary:
	var st := Quality.make_stack(item, n)
	for p in (st["state"] as Dictionary)["parts"]:
		if str((p as Dictionary).get("material", "")) in ["copper", "bronze"]:
			p["material"] = metal
	return st


static func _worth(t) -> void:
	var cu := _of("copper_knife", "copper")
	var br := _of("copper_knife", "bronze")
	t.check(Settlements.kind_of_stack(cu) == "metal" and Settlements.kind_of_stack(br) == "bronze", "a bronze knife counts as bronze, a copper one as metal")
	t.check(Settlements.unit_worth(br) > Settlements.unit_worth(cu) * 1.3, "bronze is worth well more than the same thing in copper (%.1f, %.1f)" % [Settlements.unit_worth(br), Settlements.unit_worth(cu)])
	t.check(Settlements.kind_of_stack(Quality.make_stack("bronze_sickle")) == "bronze", "things only cast in bronze are bronze")
	t.check(Settlements.kind_of_stack(Quality.make_stack("stick")) == "" and Settlements.kind_of_stack(Quality.make_stack("fish_dried")) == "food", "everything else counts as it did")
	for id in ["copper_axe", "copper_pick", "copper_hammer", "copper_adze", "copper_chisel", "copper_hoe", "socketed_axe", "bronze_saw", "cast_axe_head", "cast_pick_head", "copper_cake", "copper_bar"]:
		t.check(Settlements.kind_of_stack(_of(id, "bronze")) == "bronze", "a band takes %s in bronze" % id)


## A real trade through the authority: bronze given counts, bronze bought back
## comes off again.
static func _trade(t, a: GameAuthority, s: Dictionary) -> void:
	a.settlements = {}
	a.clock.hours = 24.0
	var sid := str(s["id"])
	var rec := Settlements.record(a, sid)
	Settlements.catch_up(a, rec)
	for e in a.entities.typed(Settlements.TYPE):
		a.entities.remove(int(e["id"]))
	var who: Dictionary = Settlements._come_out(a, s, rec, 1)[0]
	a.update_player_position(1, (who["pos"] as Vector3) + Vector3(1.0, 0.0, 0.0))
	t._clear_inv()
	var inv := a.inventory(1)
	Inventory.add(inv, _of("copper_knife", "bronze"))
	var addr := ""
	for ad in Inventory.addresses(inv):
		var st = Inventory.get_slot(inv, ad)
		if st != null and str(st["item"]) == "copper_knife":
			addr = ad
	var knife: Dictionary = Inventory.get_slot(inv, addr)
	var h := Settlements.unit_worth(knife)
	var r := a.request_trade(1, int(who["id"]), [[addr, 1, Storage.selection_key(knife)]], [])
	t.check(bool(r.get("ok", false)) and absf(float(rec.get("bronze_h", 0.0)) - h) < 0.01, "a bronze knife given to a band counts %.1f hours toward its growing" % h)
	var at := -1
	for i in (rec["stores"] as Array).size():
		if str(rec["stores"][i]["item"]) == "copper_knife":
			at = i
	var had := float(rec["bronze_h"])
	Settlements.receive(rec, [_of("copper_bar", "bronze")])
	t.check(float(rec["bronze_h"]) > had, "bronze paid to a band's smith counts too")
	rec["bronze_h"] = had
	r = a.request_trade(1, int(who["id"]), [], [[at, 1, Storage.selection_key(rec["stores"][at])]])
	if not bool(r.get("ok", false)):   # their standing with the player covers only half of it
		BronzeTrade.record(rec, [], [rec["stores"][at]])
	t.check(float(rec.get("bronze_h", -1.0)) < 0.01, "bronze they no longer have doesn't count")
	t._clear_inv()


static func _village(t, a: GameAuthority, s: Dictionary) -> void:
	a.settlements = {}
	a.clock.hours = 24.0
	var rec := Settlements.record(a, str(s["id"]))
	Settlements.catch_up(a, rec)
	var c := SettlementGrowth.cfg()
	var year_h := Calendar.year_days() * 24.0
	var full := int(c["max_people"])
	var food := [Quality.make_stack("meat_dried", ceili(float(c["supply_goal_h"])))]
	t.check(BronzeTrade.wish(rec) == "", "a small band doesn't ask for bronze to grow")
	for y in full:
		SettlementGrowth.record_supply(rec, food)
		a.clock.hours += year_h
		Settlements.catch_up(a, rec)
	t.check((rec["people"] as Array).size() == full and not BronzeTrade.is_village(rec), "food alone takes a band to %d people and no further" % full)
	t.check(BronzeTrade.wish(rec).contains("bronze") and Settlements.says(a, rec).contains("bronze"), "then its people say bronze would bring others")
	# Bronze without food does nothing; with it, one person a year for each share.
	var per := float(BronzeTrade.cfg()["person_h"])
	rec["bronze_h"] = per * 1.5
	a.clock.hours += year_h
	Settlements.catch_up(a, rec)
	t.check((rec["people"] as Array).size() == full and float(rec["bronze_h"]) == per * 1.5, "bronze can't feed a camp: a hungry winter brings no one")
	SettlementGrowth.record_supply(rec, food)
	a.clock.hours += year_h
	Settlements.catch_up(a, rec)
	t.check((rec["people"] as Array).size() == full + 1 and BronzeTrade.is_village(rec) and str(rec["last_change"]) == "village", "fed and given bronze it grows into a village")
	t.check(absf(float(rec["bronze_h"]) - per * 0.5) < 0.01, "the new family used up its share of the bronze")
	SettlementGrowth.record_supply(rec, food)
	a.clock.hours += year_h
	Settlements.catch_up(a, rec)
	t.check((rec["people"] as Array).size() == full + 1, "too little bronze left brings no one more")
	rec["bronze_h"] = per * 100.0
	for y in 10:
		SettlementGrowth.record_supply(rec, food)
		a.clock.hours += year_h
		Settlements.catch_up(a, rec)
	t.check((rec["people"] as Array).size() == int(BronzeTrade.cfg()["max_people"]) and BronzeTrade.wish(rec) == "", "a village stops at %d people" % (rec["people"] as Array).size())
	t.check(int(rec["pending_shelters"]) == int(BronzeTrade.cfg()["max_extra_shelters"]), "it wants %d more shelters" % int(rec["pending_shelters"]))
	_shelters(t, a, s, rec)
	var back := {"settlements": bytes_to_var(var_to_bytes(a.settlements))}
	t.check(float(back["settlements"]["bands"][str(s["id"])]["bronze_h"]) == float(rec["bronze_h"]), "the bronze a band holds is saved with it")


## The shelters it raises stand clear of the fire, of each other and of where
## its people work, each on level ground.
static func _shelters(t, a: GameAuthority, s: Dictionary, rec: Dictionary) -> void:
	for p in a.world.columns_near(s["pos"], 16.0):
		a.world.prefill([p])
	var sm := SmithySites.find_place(a, s)
	t.check(not sm.is_empty(), "there is room for a smithy at the camp")
	if not sm.is_empty():
		rec["smithy"] = sm
	SettlementGrowth.apply_camp_changes(a, s, rec)
	var leans := SettlementGrowth.all_lean_tos(s, rec)
	t.check(leans.size() == 6, "a village raises four more shelters round its fire (%d found level ground)" % (leans.size() - 2))
	var used := {}
	var clash := 0
	for l in leans:
		for b in Camps.lean_to_footprint(l):
			var q := Vector2i(b.x, b.z)
			clash += 1 if used.has(q) else 0
			used[q] = true
	t.check(clash == 0, "no two shelters stand on the same ground (%d)" % clash)
	var fire := Vector2i(floori((s["pos"] as Vector3).x), floori((s["pos"] as Vector3).z))
	var near := 99.0
	for q in used:
		near = minf(near, Vector2(q - fire).length())
	t.check(near >= 2.0, "none crowds the fire (%.1f blocks off)" % near)
	# (Each of the first two has a spot under its open front.)
	used.clear()
	for l in leans.slice(2):
		for b in Camps.lean_to_footprint(l):
			used[Vector2i(b.x, b.z)] = true
	var inside := 0
	for sp in SettlementSites.work_spots(s):
		inside += 1 if used.has(Vector2i(floori(sp.x), floori(sp.z))) else 0
	var on_smithy := 0
	for fb in (SmithySites.floor_blocks(sm) if not sm.is_empty() else []):
		on_smithy += 1 if used.has(Vector2i(fb[0].x, fb[0].z)) else 0
	t.check(on_smithy == 0, "no added shelter runs into the smithy (%d)" % on_smithy)
	rec.erase("smithy")
	t.check(inside == 0, "no added shelter stands on a spot where the people work (%d)" % inside)
