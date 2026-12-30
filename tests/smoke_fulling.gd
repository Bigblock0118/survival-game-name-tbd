extends RefCounted
## Smoke checks for the fulling mill (automation slice 6; Block, questions
## 100807, 101906 and 101913, and the card of 2026-12-30: "Build it, water
## only"; docs/design/fulling-mill.md): the recipes, items and clothes; a
## fulling mill set down at the end of a walked treadwheel's shaft; cloth not
## woven from wool refused by hand and by a chute; wool cloth waiting for
## water, water poured in from a pot, four woven cloth felted into three
## fulled cloth a little better, the dye kept and the splash gone; water
## beside it filling the trough by itself; taken up when empty; and its drawn
## parts. smoke_build_machines puts it up piece by piece with the other
## machines. Found by itself.


static func run(t) -> void:
	print("-- Fulling mill: wool cloth felted wet (Block, 2026-12-30)")
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	_data(t)
	var site: Vector3i = t._find_flat_site(680, 420)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the fulling mill")
	if site != Vector3i(-1, -1, -1):
		_works(t, a, site)
	_views(t)
	t._clear_inv()
	t._stand(saved_pos)


static func _wool(n: int, q := -1.0) -> Dictionary:
	var ch := {"material": "wool", "condition": "retted"}
	if q > 0.0:
		ch["q"] = q
	return Quality.make_stack("cloth", n, [ch])


static func _data(t) -> void:
	var r := GameData.recipe("fulling_mill")
	t.check(str(r.get("output", "")) == "fulling_mill" and str(r.get("kind", "")) == "steps" and Crafting.stages(r).size() == 5,
		"the fulling mill is put up in five steps")
	t.check(BuildParts.craft("fulling_mill").get("site", {}).get("as", {}).get("kind", "") == FullingMills.KIND, "it is put up piece by piece where it will stand")
	t.check(Machines.ITEMS.get("fulling_mill", "") == FullingMills.KIND and Machines.kind_name(FullingMills.KIND) == "Fulling mill", "the fulling mill is a machine")
	t.check(Crafting.stages(r).any(func(sg: Dictionary) -> bool: return (sg.get("uses", {}) as Dictionary).has("bronze_shaft")), "it needs a bronze drive shaft, so it comes with bronze (question 101906)")
	t.check(float(Machines.cfg(FullingMills.KIND)["max_w"]) <= float(DriveTrain.cfg()["tiers"]["wood"]["watts"]),
		"its greatest draw fits a wooden run")
	var en := FullingMills.entry("cloth")
	t.check(str(en.get("item", "")) == "fulled_cloth" and int(en["takes"]) == 4 and int(en["count"]) == 3, "it felts 4 woven cloth into 3 fulled cloth")
	t.check(FullingMills.entry("thread").is_empty() and FullingMills.entry("fleece").is_empty(), "it works nothing but cloth")
	t.check(float(GameData.item("fulled_cloth")["weight"]) * 3.0 <= float(GameData.item("cloth")["weight"]) * 4.0, "three fulled cloth weigh no more than the four woven ones")
	t.check(FullingMills.is_wool(_wool(1)) and not FullingMills.is_wool(Quality.make_stack("cloth", 1)), "woven wool cloth felts, nettle cloth doesn't")
	var cloak: Dictionary = GameData.item("cloth_cloak")["clothing"]
	var wool_cloak := float(cloak["comfort_c"]) * float(cloak["by_material"]["wool"]["comfort_mult"])
	var fur := float(GameData.item("fur_cloak")["clothing"]["comfort_c"])
	for id in ["fulled_coat", "fulled_hood", "fulled_mittens"]:
		var d := GameData.item(id)
		t.check(str(d.get("category", "")) == "clothing" and float(d["clothing"]["wet_keep"]) >= 0.75 and not GameData.recipe(id).is_empty() and str(GameData.recipe(id)["input"]) == "fulled_cloth",
			"%s is sewn from fulled cloth and keeps its warmth when wet" % id)
	var coat := float(GameData.item("fulled_coat")["clothing"]["comfort_c"])
	t.check(str(GameData.item("fulled_coat")["wear"]) == "jacket" and coat > wool_cloak and coat < fur, "the fulled coat is warmer than a wool cloak, a little less than a fur cloak (%.1f, %.1f, %.1f)" % [wool_cloak, coat, fur])
	t.check(str(GameData.item("fulled_hood")["wear"]) == "hat" and str(GameData.item("fulled_mittens")["wear"]) == "gloves", "a hood for the head and mittens for the hands")


## Turns the walked treadwheel and steps the mill until it has nothing it
## can do, at most `most` steps.
static func _run(a: GameAuthority, wid: int, we: Dictionary, mid: int, me: Dictionary, most: int) -> int:
	var n := 0
	while n < most and not Machines.batch(me).is_empty():
		Treadwheels.step(a, wid, we, a.clock.hours)
		Machines.step(a, mid, me, 0.02)
		n += 1
	return n


static func _made(e: Dictionary, item: String) -> Array:
	var out := []
	for d in e.get("done", []):
		if str(d["item"]) == item:
			out.append(d)
	return out


static func _take_all(t, a: GameAuthority, mid: int, e: Dictionary) -> void:
	t._clear_inv()
	while not (e["done"] as Array).is_empty():
		if not bool(a.request_interact(1, {"kind": "entity", "id": mid}).get("ok", false)):
			break
	t._clear_inv()


static func _works(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var y := site.y
	var made := []
	t._stand(Vector3(site.x + 3.5, y + 1, site.z + 1.5))
	a.give(1, "treadwheel", 1)
	a.give(1, "line_shaft", 1)
	a.give(1, "fulling_mill", 1)
	t._select("treadwheel")
	var w := a.request_place(1, "", t._top_target(Vector3i(site.x + 1, y, site.z)))
	t.check(bool(w.get("ok", false)), "a treadwheel stands beside the site (%s)" % w.get("reason", ""))
	if not bool(w.get("ok", false)):
		return
	var wid := int(w["id"])
	made.append(wid)
	t._select("line_shaft")
	var s := a.request_place(1, "", t._top_target(Vector3i(site.x + 2, y, site.z)))
	made.append(int(s.get("id", -1)))
	t._select("fulling_mill")
	var g := a.request_place(1, "", t._top_target(Vector3i(site.x + 3, y, site.z)))
	t.check(bool(g.get("ok", false)), "a fulling mill is set down at the end of the shaft (%s)" % g.get("reason", ""))
	if not bool(g.get("ok", false)):
		_clear(a, made)
		return
	var mid := int(g["id"])
	made.append(mid)
	var me := a.entities.get_entity(mid)
	t.check(FullingMills.is_fulling(me), "it stands as a fulling mill")
	var net := DriveTrain.net_for(a, mid)
	t.check(not net.is_empty() and (net["consumers"] as Array).has(mid) and net["sources"] == [wid], "it is on the treadwheel's drive")
	var we := a.entities.get_entity(wid)
	we["walker"] = 1
	a.players[1]["tread"] = wid
	var target := {"kind": "entity", "id": mid}
	Machines.step(a, mid, me, 0.01)
	t.check(not bool(me.get("fed", false)) and FullingMills.water(me) == 0.0, "on dry ground its trough stands empty")
	# Nettle cloth won't felt, by hand or from a chute.
	a.give_stack(1, Quality.make_stack("cloth", 4))
	t._select("cloth")
	var r := a.request_place(1, t._addr_of("cloth"), target)
	t.check(not bool(r.get("ok", false)) and str(r.get("reason", "")).contains("wool") and Machines.loaded(me) == 0, "nettle cloth is refused: only wool felts (%s)" % r.get("reason", ""))
	t.check(Chutes.room_for(a, me, Quality.make_stack("cloth", 1)) == 0 and Chutes.room_for(a, me, _wool(1)) > 0, "a chute feeds it wool cloth, not nettle")
	t._clear_inv()
	# Wool cloth waits for water.
	var wool := _wool(8, 40.0)
	wool["dye"] = "madder"
	wool["dye_how"] = "dyed"
	var q_in := float(wool["q"])
	a.give_stack(1, wool)
	t._select("cloth")
	r = a.request_place(1, t._addr_of("cloth"), target)
	t.check(bool(r.get("ok", false)) and Machines.loaded(me) == 8, "woven wool cloth goes in (%s)" % r.get("reason", ""))
	t.check(Machines.batch(me).is_empty() and DriveTrain.demand(me) == [0.0, 0.0], "with a dry trough it waits and asks nothing of the drive")
	t.check(Array(Machines.describe(me)).any(func(l: String) -> bool: return l.contains("too little water")), "the target box says it needs water")
	t.check(FullingMills.look(me) == "+woven", "the cloth is drawn in the dry trough")
	t._clear_inv()
	# Water poured in from a pot.
	var pot := Quality.make_stack("clay_pot")
	pot["water_l"] = 2.0
	a.give_stack(1, pot)
	t._select("clay_pot")
	r = a.request_place(1, t._addr_of("clay_pot"), target)
	var held = Inventory.held(a.inventory(1))
	t.check(str(r.get("action", "")) == "fill_fulling" and absf(FullingMills.water(me) - 2.0) < 0.0001 and held != null and Liquids.amount(held) <= 0.0001,
		"a pot of water is poured into the trough (%s)" % r.get("reason", r.get("action", "")))
	t.check(FullingMills.look(me) == "w+woven", "water is drawn in the trough")
	t._clear_inv()
	var steps := _run(a, wid, we, mid, me, 3000)
	var out := _made(me, "fulled_cloth")
	t.check(Machines.loaded(me) == 4 and out.size() == 1 and int(out[0]["count"]) == 3 and FullingMills.water(me) < 0.0001,
		"the walked wheel felts four cloth into three, and the splash leaves too little for another (%d steps)" % steps)
	if out.size() == 1:
		var fc: Dictionary = out[0]
		t.check(float(fc["q"]) > q_in and float(fc["q"]) <= q_in * 1.06 and FullingMills.thread_of(fc) == "wool", "fulled cloth is wool, a little better than the cloth (%.1f from %.1f)" % [float(fc["q"]), q_in])
		t.check(str(fc.get("dye", "")) == "madder", "dyed cloth keeps its colour")
	# A waterskin fills it to the brim.
	var skin := Quality.make_stack("waterskin")
	skin["water_l"] = 12.0
	a.give_stack(1, skin)
	t._select("waterskin")
	r = a.request_place(1, t._addr_of("waterskin"), target)
	t.check(absf(FullingMills.water(me) - FullingMills.trough_l()) < 0.0001, "the trough takes no more than it holds (%s)" % Units.volume(FullingMills.water(me)))
	r = a.request_place(1, t._addr_of("waterskin"), target)
	t.check(not bool(r.get("ok", false)) and str(r.get("reason", "")).contains("full"), "a full trough takes no more (%s)" % r.get("reason", ""))
	t._clear_inv()
	steps = _run(a, wid, we, mid, me, 3000)
	t.check(Machines.loaded(me) == 0 and _made(me, "fulled_cloth").size() >= 1 and absf(FullingMills.water(me) - (FullingMills.trough_l() - FullingMills.splash_l())) < 0.0001,
		"with water it felts the rest (%d steps)" % steps)
	t.check(FullingMills.look(me) == "w+felt", "fulled cloth is drawn waiting in the trough")
	_take_all(t, a, mid, me)
	# Water beside it: the trough fills by itself.
	me["water_l"] = 0.0
	var wx := site.x + 3
	var wz := site.z + 1
	var was := a.world.get_block(wx, y, wz)
	a.world.set_block(wx, y, wz, VoxelDefs.WATER)
	var beside := FullingMills.beside_water(a, me)
	t.check(beside, "water dug in beside it is found (%s)" % str(WaterPower.sample(a.world, wx, wz)))
	if beside:
		Machines.step(a, mid, me, 0.01)
		t.check(bool(me.get("fed", false)) and absf(FullingMills.water(me) - FullingMills.trough_l()) < 0.0001, "beside water its trough fills by itself")
		t.check(Array(Machines.describe(me)).any(func(l: String) -> bool: return l.contains("fed from the water")), "the target box says the water beside it feeds it")
	a.world.set_block(wx, y, wz, was)
	a.players[1].erase("tread")
	we.erase("walker")
	r = a.request_interact(1, target)
	t.check(bool(r.get("ok", false)) and a.count_item(1, "fulling_mill") == 1, "once empty, E takes the fulling mill back up (%s)" % r.get("reason", ""))
	t._clear_inv()
	_clear(a, made)


static func _clear(a: GameAuthority, ids: Array) -> void:
	for id in ids:
		if int(id) >= 0 and not a.entities.get_entity(int(id)).is_empty():
			a.entities.remove(int(id))


static func _views(t) -> void:
	DriveViews.prewarm()
	for key in ["fulling.frame", "fulling.shaft", "fulling.stock", "fulling.water", "fulling.cloth.woven", "fulling.cloth.felt"]:
		var mm := DriveViews.part_mesh(key)
		t.check(mm != null and mm.get_surface_count() == 1, "the fulling mill part %s is one voxel mesh" % key)
	var dv := DriveViews.new()
	var e := {"id": 9402, "type": "machine", "kind": "fulling", "pos": Vector3(0, 10, 0), "yaw": 0.0, "axis": "x", "w": 120.0,
		"load": _wool(4), "done": [], "stack": Quality.make_stack("fulling_mill"), "water_l": 6.0}
	var root := Node3D.new()
	dv.build(e, root)
	t.check(root.find_child("fulling_shaft", true, false) != null and root.find_children("fulling_stock", "MeshInstance3D", true, false).size() == 2, "it is drawn with its shaft and two stocks")
	t.check(root.find_child("fulling_water", true, false) != null and root.find_child("fulling_cloth_woven", true, false) != null, "water and woven cloth are drawn in the trough")
	t.check(dv.update(e), "it needs no redraw while nothing changes")
	e["load"] = {}
	e["done"] = [Quality.make_stack("fulled_cloth", 3)]
	t.check(not dv.update(e), "it is drawn again once the cloth is felted")
	root.free()
