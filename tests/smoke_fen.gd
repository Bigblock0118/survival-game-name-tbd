extends RefCounted
## Smoke checks for fens and raised bogs (Block's biome plan, number 2,
## docs/roadmap/biomes.md; built by Kyle's side, question 3101 (a)): fens
## round some basin lakes beyond the first map, flat wet ground with bare
## peat in its hollows, and on the wider ones a raised bog of moss over peat.
## Own file; run from smoke_test.gd with `t` = the smoke test.


const PLANTS := {"cranberry": "cranberries", "bog_myrtle": "bog_myrtle_leaves", "sedge": "cut_grass", "bogbean": ""}


static func run(t) -> void:
	print("-- fens and raised bogs")
	for sp in PLANTS:
		var d := GameData.plant(sp)
		var gives: Array = d.get("gives", [])
		t.check(not d.is_empty() and ["fen", "bog", "bog_pool"].has(str(d.get("where", ""))), "%s is a plant of the fen or the bog" % sp)
		if PLANTS[sp] == "":
			t.check(gives.is_empty() and bool(d.get("look_only", false)), "%s gives nothing yet" % sp)
		else:
			t.check(gives.size() == 1 and str(gives[0]["item"]) == PLANTS[sp], "%s gives %s" % [sp, PLANTS[sp]])
	t.check(GameData.item("cranberries").get("category", "") == "food" and float(GameData.item("cranberries")["spoil"]["keeps_h"]) > float(GameData.item("raspberries")["spoil"]["keeps_h"]) * 3.0, "cranberries are a food that keeps far longer than raspberries")
	_gather(t)
	var moss := BlockRegistry.id("bog_moss")
	t.check(moss > 0 and moss < BlockRegistry.IDENTITY_MAX, "bog moss is a state the generator can write (%d)" % moss)
	t.check(BlockRegistry.id("bog_moss_half") <= 0, "bog moss has no half block (Kyle, question 3109 (a))")
	var sd: int = t.world.world_seed
	# Which lakes: never the start basin or a sea, never reaching the first map.
	var bad := 0
	var fens := 0
	var bogs := 0
	var lakes := 0
	var pick := Vector2i.ZERO
	var pick_d := INF
	for s2 in [sd, 7919, 15838, 23757]:
		for by in range(-4, 5):
			for bx in range(-4, 5):
				var b := Vector2i(bx, by)
				var f := Fens.of_basin(b, s2)
				if not Basins.is_sea(b, s2) and b != Vector2i.ZERO:
					lakes += 1
				if f.is_empty():
					continue
				fens += 1
				var l := Basins.lake(b, s2)
				var far := l.z * (1.0 + WorldGenerator.LAKE_LOBE) + Fens.reach(f)
				if b == Vector2i.ZERO or Basins.is_sea(b, s2) or f[0] < Fens.W_LO or f[0] > Fens.W_HI \
						or (l.x > -far and l.x < Basins.FIRST + far and l.y > -far and l.y < Basins.FIRST + far) \
						or (f[1] > 0.5) != (f[0] >= Fens.BOG_FROM):
					bad += 1
				if f[1] > 0.5:
					bogs += 1
					var d := Vector2(l.x, l.y).length()
					if s2 == sd and d < pick_d:
						pick_d = d
						pick = b
	t.check(Fens.of_basin(Vector2i.ZERO, sd).is_empty(), "the start basin's lake has no fen")
	t.check(bad == 0, "no fen at a sea or reaching the first map, and only the wide ones hold a raised bog (%d bad of %d)" % [bad, fens])
	t.check(fens > lakes * 0.15 and fens < lakes * 0.5 and bogs > 0 and bogs < fens, "some basin lakes lie in a fen, and some of those hold a raised bog (%d fens, %d with a bog, %d lakes)" % [fens, bogs, lakes])
	if pick_d < INF:
		_fen(t, sd, pick)


## E on a plant that gives nothing yet takes nothing and says so; sedge gives cut grass.
static func _gather(t) -> void:
	var a: GameAuthority = t.authority
	var at: Vector3 = a.players[1]["pos"]
	var bean: Dictionary = Gathering.make_plant("bogbean", at + Vector3(1, 0, 0))
	var sedge: Dictionary = Gathering.make_plant("sedge", at + Vector3(0, 0, 1))
	var bid: int = a.entities.add(bean)
	var sid: int = a.entities.add(sedge)
	t._clear_inv()
	var r: Dictionary = a.request_interact(1, {"kind": "entity", "id": bid})
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("nothing on it"), "E on bogbean gathers nothing (%s)" % r.get("reason", ""))
	r = a.request_interact(1, {"kind": "entity", "id": sid})
	t.check(r.get("ok", false) and a.count_item(1, "cut_grass") == 4, "E on tussock sedge gathers 4 cut grass")
	a.entities.remove(bid)
	a.entities.remove(sid)
	t._clear_inv()


## The nearest fen with a raised bog, made in a world of its own.
static func _fen(t, sd: int, b: Vector2i) -> void:
	var f := Fens.of_basin(b, sd)
	var l := Basins.lake(b, sd)
	var w := VoxelWorld.new()
	w.set_span(16, 16, 16, 16)
	w.generate(sd, true, [Vector3(l.x, 0, l.y)])
	var gen := w.gen
	var made: Array = w.generated_entities
	var moss := BlockRegistry.id("bog_moss")
	var peat := BlockRegistry.id("peat")
	var lvl := w.water_surface(floori(l.x), floori(l.y))
	t.check(lvl > 0, "the fen's lake holds water (level %d)" % lvl)
	var near := gen.fens_near(l.x, l.y)
	t.check(near.size() == 1, "placement finds the lake's fen (%d)" % near.size())
	var n := {"fen": 0, "flat": 0, "grass": 0, "peat": 0, "moss": 0, "moss_out": 0, "moss_over_peat": 0, "moss_up": 0, "other": 0}
	var reach := int(l.z * (1.0 + WorldGenerator.LAKE_LOBE) + Fens.reach(f))
	var mosses: Array[Vector2i] = []
	for dz in range(-reach, reach + 1, 3):
		for dx in range(-reach, reach + 1, 3):
			var x := floori(l.x) + dx
			var z := floori(l.y) + dz
			if not w.in_map_xz(x, z):
				continue
			var y := gen._surface(x, z)
			var g := gen.gen_ground(x, y, z)
			var share := Fens.share_in(near, x, z)
			if g == moss:
				n["moss"] += 1
				mosses.append(Vector2i(x, z))
				if share < 0.5:
					n["moss_out"] += 1
				if gen.gen_block(x, y - 1, z) == peat and gen.gen_block(x, y - 3, z) == peat:
					n["moss_over_peat"] += 1
				if y >= lvl + 1 and y <= lvl + 3:
					n["moss_up"] += 1
				continue
			if share < 0.99 or gen._wdist(x, z) < 12.0:
				continue
			n["fen"] += 1
			if absi(y - (lvl + 1)) <= 1:
				n["flat"] += 1
			if g == VoxelDefs.GRASS:
				n["grass"] += 1
			elif g == peat:
				n["peat"] += 1
			else:
				n["other"] += 1
	print("   fen of basin %s: lake (%d, %d) r %d, width %d: %s" % [str(b), int(l.x), int(l.y), int(l.z), int(f[0]), str(n)])
	var fen: int = maxi(1, n["fen"])
	t.check(n["fen"] > 300 and n["flat"] > fen * 0.85, "the fen's ground lies flat by the lake's level (%d of %d)" % [n["flat"], fen])
	t.check(n["grass"] > fen * 0.5 and n["peat"] > fen * 0.03 and n["peat"] < fen * 0.4, "it is wet grass with bare peat in its hollows (%d grass, %d peat of %d)" % [n["grass"], n["peat"], fen])
	var m: int = maxi(1, n["moss"])
	t.check(n["moss"] > 100 and n["moss_out"] == 0, "its raised bog is a lobe of bog moss inside the fen (%d columns, %d outside)" % [n["moss"], n["moss_out"]])
	t.check(n["moss_over_peat"] > m * 0.95, "the moss lies over deep peat (%d of %d)" % [n["moss_over_peat"], m])
	t.check(n["moss_up"] > m * 0.9, "and stands a little above the fen (%d of %d)" % [n["moss_up"], m])
	# The same block whichever way it is read: the filled chunk and the generator's answer.
	var same := 0
	for i in mini(40, mosses.size()):
		var c := mosses[i * mosses.size() / mini(40, mosses.size())]
		var y := gen._surface(c.x, c.y)
		if w.get_block(c.x, y, c.y) == moss and w.get_block(c.x, y - 1, c.y) == peat:
			same += 1
	t.check(same == mini(40, mosses.size()), "filled chunks hold the same moss over peat (%d of %d)" % [same, mini(40, mosses.size())])
	# Soft ground is the bog's moss, not the fen's grass.
	if not mosses.is_empty():
		var c := mosses[mosses.size() / 2]
		var top := float(gen._surface(c.x, c.y)) + 1.0
		t.check(SoftGround.is_soft_at(w, Vector3(c.x + 0.5, top, c.y + 0.5)), "the generated bog's moss is soft ground")
	# Trees: none on the moss or the bare peat, few on the fen.
	var on_soft := 0
	var in_fen := 0
	var tall := 0
	for e in made:
		if str(e.get("type", "")) != "tree":
			continue
		var p: Vector3 = e.get("pos", Vector3.ZERO)
		var x := floori(p.x)
		var z := floori(p.z)
		var g := gen.gen_ground(x, gen._surface(x, z), z)
		if g == moss or g == peat:
			on_soft += 1
		if Fens.share_in(near, x, z) > 0.99:
			in_fen += 1
			if str(e.get("species", "")) != "birch":
				tall += 1
	print("   trees: %d in the fen, %d of them not birch, %d on moss or peat" % [in_fen, tall, on_soft])
	t.check(on_soft == 0, "no tree stands on the bog's moss or the bare peat (%d)" % on_soft)
	t.check(in_fen < fen * 9 / 25 and tall == 0, "the fen is open: a few small birches (%d trees on about %d m2)" % [in_fen, fen * 9])
	# The bog's plants (what they give: Kyle, question 3104 (a)): sedge and bog
	# myrtle on the fen's grass, cranberry on the moss, bogbean by the lake.
	var count := {}
	var wrong := 0
	for e in made:
		if str(e.get("type", "")) != "plant" or not PLANTS.has(str(e.get("species", ""))):
			continue
		var sp := str(e["species"])
		var p: Vector3 = e.get("pos", Vector3.ZERO)
		var x := floori(p.x)
		var z := floori(p.z)
		var g := gen.gen_ground(x, gen._surface(x, z), z)
		count[sp] = int(count.get(sp, 0)) + 1
		var ok := Fens.share_in(near, x, z) > 0.5
		match sp:
			"cranberry":
				ok = g == moss
			"bogbean":
				ok = Fens.shore_in(near, x, z) < Fens.POOL_EDGE and (g == VoxelDefs.GRASS or g == VoxelDefs.CLAY or g == BlockRegistry.id("mud"))
			_:
				ok = ok and g == VoxelDefs.GRASS
		if not ok:
			wrong += 1
	print("   bog plants: %s" % str(count))
	for sp in PLANTS:
		t.check(int(count.get(sp, 0)) > 5, "%s grows in the fen (%d)" % [sp, int(count.get(sp, 0))])
	t.check(wrong == 0, "each stands on its own ground (%d wrong)" % wrong)
	t.check(int(count.get("sedge", 0)) < fen * 9 / 20, "sedge doesn't flood the fen with entities (%d)" % int(count.get("sedge", 0)))
