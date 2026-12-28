extends RefCounted
## Smoke checks for coal and coke (Block, 2026-12-28, questions 100601 to
## 100603; docs/roadmap/coal-seams.md, docs/design/coal.md): coal basins with
## seams in the coal measures over the limestone, one reaching into the first
## map; coal lumps over shallow seams and on a basin's stream banks; coal and
## coke as fuels (charcoal's heat and reducing bed, raw coal's smoke and
## sulphur, coke hotter); coal baked to coke in the kiln. Found by itself
## (`static func run(t)`).


static func run(t) -> void:
	print("-- Coal basins and coke (Block, 2026-12-28)")
	_blocks(t)
	_basins(t)
	_fuel(t)
	_kiln(t)


static func _blocks(t) -> void:
	var gen: WorldGenerator = t.world.gen
	var coal := BlockRegistry.id("coal")
	t.check(coal > 0 and Geology.ids()[10] == coal and gen._geo_ids[10] == coal, "coal is a block, last in Geology.ids() (state %d)" % coal)
	var tabs := BlockRegistry.tables()
	t.check(int(tabs["breaks_to"][coal]) == BlockRegistry.id("coal_rubble") and gen._half_variant[coal] == BlockRegistry.id("coal_half"),
		"coal breaks to broken coal and has a half block for the half-metre steps")
	t.check(float(tabs["toughness"][coal]) < float(tabs["toughness"][VoxelDefs.LIMESTONE]),
		"coal is soft, softer than limestone (a hammerstone breaks it)")
	t.check(MarkerStones.ore_item("coal") == "coal", "coal lumps mark a shallow seam like the ore lumps (question 100602)")
	t.check(Fires.cfg()["pieces"].get("coal", "") == "fuel" and Fires.cfg()["pieces"].get("coke", "") == "fuel",
		"coal and coke go on a fire as fuel")


static func _basins(t) -> void:
	var w: VoxelWorld = t.world
	var gen: WorldGenerator = w.gen
	var sd := gen.seed
	var nz := Geology.noises(sd)
	var first := Geology.coal_basin_of(0, 0, sd)
	var far := Vector2(first[0], first[1]).distance_to(Mountains.START)
	t.check(far >= float(Geology.COAL_FIRST[0]) - 0.01 and far <= float(Geology.COAL_FIRST[1]) + 0.01,
		"the first map's basin lies %d m from the start" % roundi(far))
	var a := Geology.coal_basin_of(3, -2, sd)
	var b := Geology.coal_basin_of(4, -2, sd)
	var gap := Vector2(a[0], a[1]).distance_to(Vector2(b[0], b[1]))
	t.check(gap > 2.0 * float(Geology.COAL_R[1]) and gap < 2.0 * Geology.COAL_CELL, "basins lie apart, one in each square (%d m)" % roundi(gap))
	# A share of the first map lies in a basin; its columns carry it in their bed bits.
	var inside := 0
	var tot := 0
	var bits_ok := true
	var iron_ok := true
	for k in 3000:
		var x := int(WorldGenerator.hash3(k, 61, 0, 7) * float(Basins.FIRST - 20)) + 10
		var z := int(WorldGenerator.hash3(k, 62, 0, 7) * float(Basins.FIRST - 20)) + 10
		tot += 1
		var col := Geology.column(x, z, sd, nz[0], nz[1], nz[2])
		var c := Geology.coal(x, z, sd, nz[0])
		if col.z != 0.0:
			bits_ok = bits_ok and Geology.coal_in(col) == 0.0
			continue
		if c > 0.0:
			inside += 1
		bits_ok = bits_ok and absf(Geology.coal_in(col) - c) <= 0.5 / 15.0 + 0.001
		iron_ok = iron_ok and ((int(col.w) >> 1) & 3) <= 2
	t.check(inside > tot / 50 and inside < tot / 2, "the first map's basin covers part of it (%d of %d columns)" % [inside, tot])
	t.check(bits_ok, "a column's beds carry how deep into a basin it lies, never over a volcanic field or a dome")
	t.check(iron_ok, "the ironstone bed's thickness still reads right beside the basin bits")
	# The rock: coal seams only in the coal measures over the limestone, in basins; none outside.
	var coal := BlockRegistry.id("coal")
	var seams := 0
	var measures := 0
	var placed_ok := true
	var outside := 0
	var cols := 0
	for k in 1200:
		var x := int(WorldGenerator.hash3(k, 63, 0, 7) * float(Basins.FIRST - 20)) + 10
		var z := int(WorldGenerator.hash3(k, 64, 0, 7) * float(Basins.FIRST - 20)) + 10
		var col := Geology.column(x, z, sd, nz[0], nz[1], nz[2])
		var cin := Geology.coal_in(col)
		var h := w.gen_height(x, z)
		if h < 0:
			continue
		if cin <= 0.0 and k % 4 != 0:
			continue
		cols += 1
		var lim0 := ceili(col.x + Geology.LIMESTONE_FROM)
		for y in range(maxi(1, lim0 - 2), h + 1):
			var bk := gen.gen_block(x, y, z)
			if bk == coal:
				if cin <= 0.0:
					outside += 1
				else:
					seams += 1
					var kk := y - lim0
					placed_ok = placed_ok and kk >= 0 and (Geology.COAL_SEAMS as Array).any(func(s): return kk >= int(s) and kk < int(s) + 2)
			elif cin > 0.0 and y >= lim0 and (bk == gen._geo_ids[0] or bk == gen._geo_ids[1]):
				measures += 1
	t.check(seams > 30 and measures > seams, "basins hold coal seams in shale and sandstone (%d coal, %d measures blocks in %d columns)" % [seams, measures, cols])
	t.check(placed_ok, "every seam lies at its height over the limestone, a block or two thick")
	t.check(outside == 0, "no coal outside a basin (%d)" % outside)
	# Lumps: washed-down coal on a basin's stream banks, and only in a basin.
	var lumps := 0
	var stray := 0
	for k in 4000:
		var x := int(WorldGenerator.hash3(k, 65, 0, 7) * float(Basins.FIRST - 20)) + 10
		var z := int(WorldGenerator.hash3(k, 66, 0, 7) * float(Basins.FIRST - 20)) + 10
		if CoalFuel.bank_lump(gen, x, z, k, 57, 1):
			if Geology.coal(x, z, sd, nz[0]) > 0.0:
				lumps += 1
			else:
				stray += 1
	t.check(lumps > 0 and stray == 0, "some stream-bank cobbles in a basin are coal lumps, none outside (%d)" % lumps)


static func _fuel(t) -> void:
	var sc := Smelting.cfg()
	t.check(not Fires.fuel_part("coal").is_empty() and not Fires.fuel_part("coke").is_empty(),
		"coal and coke burn as their own fuel materials")
	t.check(CoalFuel.handful("coal") < int(Fires.cfg()["charcoal_handful"]) and CoalFuel.handful("charcoal") == int(Fires.cfg()["charcoal_handful"]),
		"coal goes on a couple of lumps at a time, charcoal still by the handful")
	var coal_h := Fires.piece_hours({"item": "coal", "material": "coal", "condition": "seasoned"})
	var char_h := Fires.piece_hours({"item": "charcoal", "material": "charcoal", "condition": "seasoned"}) * float(CoalFuel.handful("charcoal")) / float(CoalFuel.handful("coal"))
	t.check(coal_h > char_h * 0.5 and GameData.material("coal")["traits"]["heat_value"] >= GameData.material("charcoal")["traits"]["heat_value"],
		"coal is as hot as charcoal and a right-click of it burns about as long or longer (%.2f h vs %.2f h)" % [coal_h * CoalFuel.handful("coal"), char_h * CoalFuel.handful("coal")])
	# A fire on coal: the coal share (heat, reducing bed), the raw coal share (smoke, sulphur).
	var e := {"burn_h": 0.0, "heat_v": 0.0, "stage": "fuel"}
	Fires._burn(e, {"item": "coal", "material": "coal", "condition": "seasoned"})
	t.check(is_equal_approx(float(e.get("coal", 0.0)), 1.0) and is_equal_approx(float(e.get("raw_coal", 0.0)), 1.0),
		"burning coal counts in the fire's coal share, and as raw coal")
	t.check(float(e["coal"]) >= float(sc["reduce_coal"]), "a coal fire is a reducing bed for ore, as charcoal is")
	t.check(is_equal_approx(CoalFuel.fuel_c(e, sc), float(sc["charcoal_c"])), "a coal fire drives a crucible to charcoal's heat")
	t.check(is_equal_approx(Fires.smoke_thickness(e), 1.0), "raw coal smokes like wood")
	t.check(CoalFuel.sulphur_mult(e) < 1.0, "smelting on raw coal costs the metal some quality (x%.2f)" % CoalFuel.sulphur_mult(e))
	var k := {"burn_h": 0.0, "heat_v": 0.0, "stage": "fuel"}
	Fires._burn(k, {"item": "coke", "material": "coke", "condition": "seasoned"})
	t.check(CoalFuel.fuel_c(k, sc) > float(sc["charcoal_c"]) and Fires.smoke_thickness(k) < 0.5 and is_equal_approx(CoalFuel.sulphur_mult(k), 1.0),
		"coke burns hotter than charcoal, with little smoke, and smelts clean (%d C)" % roundi(CoalFuel.fuel_c(k, sc)))
	var ch := {"burn_h": 0.0, "heat_v": 0.0, "stage": "fuel"}
	Fires._burn(ch, {"item": "charcoal", "material": "charcoal", "condition": "seasoned"})
	t.check(is_equal_approx(CoalFuel.fuel_c(ch, sc), float(sc["charcoal_c"])) and is_equal_approx(CoalFuel.sulphur_mult(ch), 1.0) and not ch.has("raw_coal"),
		"charcoal fires are as before")
	# Half coal, half charcoal: the shares mix by burning time.
	var m := {"burn_h": 0.0, "heat_v": 0.0, "stage": "fuel"}
	Fires._burn(m, {"item": "coal", "material": "coal", "condition": "seasoned"})
	var h1 := float(m["burn_h"])
	while float(m["burn_h"]) < h1 * 2.0 - 0.0001:
		Fires._burn(m, {"item": "charcoal", "material": "charcoal", "condition": "seasoned"})
	t.check(absf(float(m["raw_coal"]) - h1 / float(m["burn_h"])) < 0.01 and CoalFuel.sulphur_mult(m) > CoalFuel.sulphur_mult(e),
		"the less of the fire is raw coal, the less the sulphur costs (x%.2f)" % CoalFuel.sulphur_mult(m))


static func _kiln(t) -> void:
	var site: Vector3i = t._find_flat_site(420, 300)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the kiln")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	t._stand(Vector3(site.x + 1.5, site.y + 1, site.z + 2.8))
	var e := Fires.make_fire(Vector3(site.x + 1.5, site.y + 1, site.z + 0.5))
	var c := Kiln.cfg()
	e["kiln"] = {"bricks": int(c["bricks"]), "seal": int(c["seal"]), "chamber": [], "fired_n": 0}
	var fid := int(t.entities.add(e))
	e = a.entities.get_entity(fid)
	t.check(Kiln.complete(e) and Kiln.wants("coal", e) and CoalFuel.bakes_to("coal") == "coke", "a cold, finished kiln takes coal in its chamber")
	a.give(1, "coal", 3)
	var loaded := 0
	for i in 3:
		t._select("coal")
		a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
		if a.request_place(1, "", {"kind": "entity", "id": fid}).get("action", "") == "set_kiln":
			loaded += 1
	t.check(loaded == 3 and Kiln.chamber(e).size() == 3 and Kiln.describe(e).contains("coal"), "three lumps of coal go in the chamber")
	e["stage"] = "fuel"
	t.check(not Kiln.wants("coal", e), "on a lit kiln coal feeds the fire instead")
	e["heat_v"] = float(Fires.cfg()["ref_heat_value"]) * 0.3
	Kiln.step(e, CoalFuel.coke_hours() + 1.0)
	t.check(str((Kiln.chamber(e)[0] as Dictionary).get("fired", "")) == "", "a cool fire doesn't bake coal")
	e["heat_v"] = float(Fires.cfg()["ref_heat_value"]) * 1.3
	var h := 0.0
	while h < CoalFuel.coke_hours() + 0.5:
		Kiln.step(e, 0.25)
		h += 0.25
	t.check(str((Kiln.chamber(e)[0] as Dictionary).get("fired", "")) == "baked", "after a long hot firing the coal has baked")
	e["stage"] = "out"
	Kiln.step(e, float(c["cool_hours"]) + 0.5)
	t._clear_inv()
	var got := 0
	for i in 3:
		if a.request_interact(1, {"kind": "entity", "id": fid}).get("action", "") == "take_kiln":
			got += 1
	t.check(got == 3 and a.count_item(1, "coke") == 3 * CoalFuel.coke_per_coal() and a.count_item(1, "coal") == 0,
		"once cool, E takes the coke out (%d coke)" % a.count_item(1, "coke"))
	a.entities.remove(fid)
	t._clear_inv()
	a.update_player_position(1, saved_pos)

