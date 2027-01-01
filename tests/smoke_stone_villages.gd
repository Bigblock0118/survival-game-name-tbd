extends RefCounted
## Smoke checks for the iron age stone villages (Block, 2026-12-30;
## StoneVillages, StoneVillageLayout, VillageSites). Found and run by itself
## (smoke_NAME.gd), in a world of its own, as smoke_villages.gd.

const SEED := 20261215
const REGION := Vector2i(2, 0)


static func run(t) -> void:
	print("-- Stone villages: the place, when they come, the building, the gate, trade")
	_layout(t)
	var w := VoxelWorld.new()
	var span := WorldGenerator.SPAN_REGIONS
	w.set_span(span, span, span, span)
	w.keep_m = 1.0
	w.generate(SEED, true, [Vector3((REGION.x + 0.5) * Camps.REGION_M, 100, (REGION.y + 0.5) * Camps.REGION_M)])
	var s := VillageSites.site(w, "sv:%d,%d" % [REGION.x, REGION.y])
	t.check(not s.is_empty(), "region %s has a place for a stone village (%s)" % [REGION, s.get("pos")])
	if s.is_empty():
		w.free()
		return
	_place(t, w, s)
	var pos: Vector3 = s["pos"]
	var ents := EntityManager.new()
	GeneratedEntities.spawn_all(w, ents)
	var clock := GameClock.new()
	var a := GameAuthority.new()
	a.setup(w, ents, clock)
	var said: Array[String] = []
	a.feedback.connect(func(_pid, text): said.append(str(text)))
	a.add_player(1, pos + Vector3(60, 0, 0))
	w.ensure_regions_near([pos], 64.0)
	for cz in range((floori(pos.z) - 32) >> 4, ((floori(pos.z) + 32) >> 4) + 1):
		for cx in range((floori(pos.x) - 32) >> 4, ((floori(pos.x) + 32) >> 4) + 1):
			for cy in w.levels(cx, cz):
				w.get_block(cx * 16, cy * 16, cz * 16)
	clock.hours = 24.0 * 3 + 10.0
	_comes(t, a, s, said)
	_builds(t, a, s)
	_people(t, a, s, said)
	_gate(t, a, s)
	_save(t, a, s)
	w.prefill_poll(true)
	a.free()
	clock.free()
	ents.free()
	w.free()


## The plan by itself: nothing overlaps, and everybody and everything has room.
static func _layout(t) -> void:
	var s := {"id": "sv:0,0", "pos": Vector3(0.5, 0, 0.5), "fwd": Vector3i(0, 0, 1)}
	var at := {}
	var twice := 0
	for p: Array in StoneVillageLayout.pieces(s):
		if at.has(p[0]):
			twice += 1
		at[p[0]] = p
	t.check(twice == 0, "no two of its %d pieces share a block (%d do)" % [at.size(), twice])
	var level := {}
	for q: Vector2i in StoneVillageLayout.ground():
		level[StoneVillageLayout.cell(s, q.x, q.y)] = true
	var off := 0
	var high := 0
	for b: Vector3i in at:
		if not level.has(Vector3i(b.x, 0, b.z)):
			off += 1
		high = maxi(high, b.y)
	t.check(off == 0 and high < StoneVillageLayout.CLEAR_UP, "all on the levelled ground and under the cleared air (%d off, %d high)" % [off, high])
	var shut := 0
	for spot: Array in StoneVillageLayout.spots(s):
		var p: Vector3 = spot[0]
		if at.has(Vector3i(floori(p.x), 1, floori(p.z))):
			shut += 1
	t.check(shut == 0, "its people stand in the open")
	var gate := StoneVillageLayout.gate(s, StoneVillageLayout.loot_table())
	t.check(gate.size() == 9 and not gate.any(func(p): return at.has(p[0])), "the gate's bars fill the gateway")
	var wet := 0
	for b: Array in StoneVillageLayout.beds(s):
		if at.has(b[0]) or at.has((b[0] as Vector3i) + (b[1] as Vector3i)):
			wet += 1
	t.check(wet == 0, "every bed (%d) has the floor to itself" % StoneVillageLayout.beds(s).size())


static func _place(t, w: VoxelWorld, s: Dictionary) -> void:
	var c := VillageSites.cfg("stone")
	var pos: Vector3 = s["pos"]
	t.check(Vector2(pos.x, pos.z).length() >= float(c["min_m"]) - 200.0, "a long way from where a new game starts (%.0f m)" % Vector2(pos.x, pos.z).length())
	var all := VillageSites.sites_of(w)
	w.set_meta(VillageSites.META, all.filter(func(x): return not VillageSites.is_stone(x)))
	var st := VillageSites.stone_begin(w.gen, REGION)
	var steps := 1
	while not VillageSites.stone_some(w.gen, st, 0.0):
		steps += 1
	t.check(steps > 3 and VillageSites.find_stone(w.gen, REGION, st) == s and VillageSites.find_stone(w.gen, REGION) == s,
		"looked for over %d frames or in one go, it is the same place" % steps)
	w.set_meta(VillageSites.META, all)


static func _comes(t, a: GameAuthority, s: Dictionary, said: Array[String]) -> void:
	Villages.sown(a)
	t.check(not Villages.come(a.settlements, s), "a sown field doesn't bring it")
	StoneVillages.iron_made(a)
	t.check(not Villages.come(a.settlements, s), "nor does iron alone")
	said.clear()
	StoneVillages.machine_ran(a)
	t.check(Villages.come(a.settlements, s) and said.any(func(x): return x.contains("tall dark smoke")), "iron and a working machine do, and the player hears of it")
	t.check(Villages.smoke_sites(a.world, a.settlements).has(s) or Villages.smoke_sites(a.world, a.settlements).any(func(x): return x.get("id", "") == s["id"]),
		"its smoke can be seen")
	t.check(StoneVillages.news(a, s["pos"] + Vector3(300, 0, 0)).contains("dark stone stands"), "and bands tell the way")


static func _builds(t, a: GameAuthority, s: Dictionary) -> void:
	Villages.step(a)
	var frames := 0
	var slow := 0.0
	while a.has_meta(Villages.BUILDING) and frames < 100000:
		var t0 := Time.get_ticks_usec()
		Villages.build_some(a, 1500)
		slow = maxf(slow, (Time.get_ticks_usec() - t0) / 1000.0)
		frames += 1
	var rec: Dictionary = a.settlements["villages"].get(str(s["id"]), {})
	t.check(bool(rec.get("built", false)), "with a player near it is built, over %d frames (slowest %.1f ms)" % [frames, slow])
	var missing := 0
	for p: Array in StoneVillageLayout.pieces(s):
		var b: Vector3i = p[0]
		if a.world.get_block(b.x, b.y, b.z) != int(p[1]):
			missing += 1
	t.check(missing == 0, "every piece stands (%d missing)" % missing)
	var well := StoneVillageLayout.well(s)
	t.check(a.world.get_block(well.x, well.y, well.z) == VoxelDefs.WATER, "with water in its well")
	var c := Villages.cfg("stone")
	var kept := a.entities.typed("animal").filter(func(e): return str(e.get("village", "")) == str(s["id"]))
	t.check(kept.size() == int(c["goats"]) + int(c["sheep"]), "goats and sheep in the pen (%d)" % kept.size())
	var bar := StoneVillageLayout.cell(s, StoneVillageLayout.PEN.position.x, StoneVillageLayout.PEN.position.y + 3)
	t.check(Animals.fenced_off(a, "goat", Vector3(bar) + Vector3(0.5, 0, 0.5)), "which its iron bars keep in")
	var crops := a.entities.typed("plant").filter(func(e): return str(e.get("village", "")) == str(s["id"]))
	t.check(crops.size() == StoneVillageLayout.plots(s).size(), "crops in every plot (%d)" % crops.size())


static func _people(t, a: GameAuthority, s: Dictionary, said: Array[String]) -> void:
	a.players[1]["pos"] = s["pos"] + Vector3(5, 0, 5)
	said.clear()
	var mine: Array = Villages.step(a).get(str(s["id"]), [])
	t.check(mine.size() >= 10, "its people come out (%d)" % mine.size())
	t.check(said.any(func(x): return x.contains("Dark stone walls")) and Journal.has(a, 1, "stone_village"), "the first sight is told and noted")
	var rec: Dictionary = a.settlements["villages"][str(s["id"])]
	var held := {}
	for st in rec["stores"]:
		held[str(st["item"])] = st
	t.check(held.has("dark_stone_block") and held.has("grain_flour"), "they trade dark stone and flour (%s)" % str(held.keys()))
	t.check(held.has("copper_bar") and Bloomery.is_iron(held["copper_bar"]), "and bars of wrought iron")


static func _gate(t, a: GameAuthority, s: Dictionary) -> void:
	var rec: Dictionary = a.settlements["villages"][str(s["id"])]
	var gate := StoneVillageLayout.at(s, 0.0, StoneVillageLayout.R)
	var bars := StoneVillageLayout.gate(s, StoneVillageLayout.loot_table())
	var up := func() -> int: return bars.filter(func(p): return a.world.get_block(p[0].x, p[0].y, p[0].z) == int(p[1])).size()
	var work := func() -> void:
		for i in StoneVillages.slide_s() + 2:
			StoneVillages.work_gate(a, s, rec)
	work.call()
	t.check(up.call() == 0, "by day the gate is up")
	a.clock.hours = 24.0 * 3 + 23.0
	StoneVillages.work_gate(a, s, rec)
	t.check(up.call() == 0 and StoneVillages.coming_down(rec), "at night it starts on its way down")
	a.players[1]["pos"] = Vector3(bars[1][0]) + Vector3(0.5, 0, 0.5)
	rec["goodwill"] = {"1": -20.0}
	work.call()
	t.check(up.call() == 0 and not StoneVillages.coming_down(rec), "but never on someone in the gateway")
	a.players[1]["pos"] = s["pos"]
	rec["goodwill"] = {}
	work.call()
	t.check(up.call() == 9, "and is shut %d s after the way is clear" % StoneVillages.slide_s())
	_slides(t, a, s, rec)
	a.players[1]["pos"] = gate + Vector3(s["fwd"]) * 3.0
	work.call()
	t.check(up.call() == 0, "but opens for someone they don't mind")
	var had: Dictionary = (rec["goodwill"] as Dictionary).duplicate()
	rec["goodwill"] = {"1": -20.0}
	a.clock.hours = 24.0 * 4 + 12.0
	a.players[1]["pos"] = gate + Vector3(s["fwd"]) * 15.0
	work.call()
	t.check(up.call() == 9, "and is shut by day on someone they are angry with")
	var b: Vector3i = bars[0][0]
	a.world.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	rec["goodwill"] = had
	work.call()
	a.clock.hours = 24.0 * 4 + 23.5
	a.players[1]["pos"] = s["pos"]
	work.call()
	t.check(up.call() == 8, "a bar that was taken is not handed out again the next night (%d)" % up.call())
	Villages.mend(a, s, rec)
	a.clock.hours = 24.0 * 5 + 12.0
	work.call()
	a.clock.hours = 24.0 * 5 + 23.5
	work.call()
	t.check(up.call() == 9, "until they mend it")


## The grille drawn on the way: one steady movement, then the blocks take over.
static func _slides(t, a: GameAuthority, s: Dictionary, rec: Dictionary) -> void:
	var v := VillageGateViews.new()
	v.authority = a
	t.root.add_child(v)
	v.set_process(false)
	var was: int = rec["gate"]
	rec["gate"] = 0
	v.look(s["pos"])
	var vid := str(s["id"])
	var node: MeshInstance3D = v._gates[vid]["node"]
	v.move(vid, 0.1)
	t.check(not node.visible, "a gate at rest draws nothing")
	rec["gate_in"] = 1
	var last := 1000.0
	var step := 0.0
	var back := 0
	var frames := 0
	while float(v._gates[vid]["down"]) < 1.0 and frames < 1000:
		v.move(vid, 1.0 / 60.0)
		var y := WorldOrigin.world_of(node).y
		if last < 1000.0:
			step = maxf(step, last - y)
			back += 1 if y > last + 0.0001 else 0
		last = y
		frames += 1
	t.check(node.visible and back == 0 and step < 0.03 and absi(frames - StoneVillages.slide_s() * 60) <= 2,
		"it slides down over %d frames, never more than %.1f cm in one" % [frames, step * 100.0])
	t.check(absf(last - StoneVillageLayout.gate(s, StoneVillageLayout.loot_table())[0][0].y) < 0.001 and node.mesh.get_surface_count() == 1, "and ends where its bars stand")
	rec.erase("gate_in")
	rec["gate"] = 1
	v.move(vid, 0.1)
	t.check(node.visible, "it stays until the bars are drawn")
	v.move(vid, 1.0)
	v.move(vid, 1.0)
	t.check(not node.visible, "then leaves the gateway to them")
	rec["gate"] = was
	v.queue_free()


static func _save(t, a: GameAuthority, s: Dictionary) -> void:
	var saved: Variant = bytes_to_var(var_to_bytes(Settlements.to_save(a)))
	var kept: Dictionary = a.settlements.duplicate(true)
	a.settlements = {}
	Settlements.from_save(a, saved)
	t.check(a.settlements == kept and Villages.come(a.settlements, s), "a save keeps the village, its gate and that it has come")
