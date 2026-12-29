extends RefCounted
## Smoke checks for butchery worked place by place (ButcheryCuts, CarcassSpots,
## CarcassMarks; asked for by Block, 2026-12-29; docs/design/butchery.md):
## every place on every animal can be aimed at, a step takes as long and gives
## as much as before, only the skin's quality follows the cuts, and two players
## can work one carcass. A found step.


static func run(t) -> void:
	print("-- Butchery by hand")
	var a: GameAuthority = t.authority
	a.survival_frozen = true
	var saved: Dictionary = a.players[1].get("skills", {}).duplicate(true)
	a.players[1]["skills"] = {}
	_every_place(t)
	_as_long(t)
	_skinning(t, a)
	_over(t, a)
	_practice(t, a)
	_old_save(t, a)
	_together(t, a)
	_looks(t)
	_whales(t)
	t._clear_inv()
	a.players[1]["skills"] = saved
	a.survival_frozen = false


static func _carcass(species: String, step := 0, work := 0) -> Dictionary:
	return {"type": "carcass", "species": species, "kind": Animals.spec(species)["carcass"], "step": step, "work": work, "spoil": 0.0, "id": 1, "yaw": 0.7, "pos": Vector3(3, 20, 5)}


## Looking at each place from straight over it cuts that place and no other,
## in the order the places come up.
static func _every_place(t) -> void:
	var off := PackedStringArray()
	var bare := PackedStringArray()
	var most := 0.0
	var longest := ""
	var places := 0
	for sp: String in Animals.cfg("species"):
		for i in Butchery.steps(_carcass(sp)).size():
			var e := _carcass(sp, i)
			var n := ButcheryCuts.total(e)
			var t0 := Time.get_ticks_usec()
			var lay := CarcassSpots.layout(e)
			var took := (Time.get_ticks_usec() - t0) / 1000.0
			if took > most:
				most = took
				longest = sp
			if (lay["pts"] as Array).size() != n or ButcheryCuts.groups(str(ButcheryCuts.look(e)["look"]), n)[-1][1] != n:
				bare.append("%s step %d: %d of %d" % [sp, i, (lay["pts"] as Array).size(), n])
				continue
			var xf := CarcassShape.place(e)
			for k in n:
				var p: Vector3 = xf * (lay["pts"][k] as Vector3)
				var up: Vector3 = xf.basis * (lay["norms"][k] as Vector3)
				var got := CarcassMarks.aim(e, p + up.normalized() * 1.2, -up.normalized())
				if int(got.get("spot", -1)) != k:
					off.append("%s step %d place %d aims at %s" % [sp, i, k, got.get("spot", "none")])
				places += 1
				e["spots"] = range(k + 1)
				e["work"] = k + 1
	t.check(bare.is_empty(), "every step of every carcass has a place for each of its cuts (%s)" % ", ".join(bare.slice(0, 5)))
	t.check(off.is_empty(), "each of the %d places on them is cut by looking at it (%d not: %s)" % [places, off.size(), "; ".join(off.slice(0, 6))])
	print("   the longest one (%s) took %.1f ms to measure" % [longest, most])


static func _as_long(t) -> void:
	var bad := PackedStringArray()
	for tool in ["chert_flake", "stone_hand_axe", "scraper"]:
		for sp in ["hare", "red_deer", "minke_whale", "trout"]:
			var e := _carcass(sp)
			var was := Butchery.swing_seconds(tool, 50.0) * Butchery.swings_needed(e, tool)
			var now := Butchery.place_seconds(e, tool, 50.0) * ButcheryCuts.total(e)
			if absf(was - now) > 0.01:
				bad.append("%s on %s: %.1f s, was %.1f" % [tool, sp, now, was])
	t.check(bad.is_empty(), "a step takes as long place by place as it did before (%s)" % ", ".join(bad))


static func _lay(t, a: GameAuthority, species: String) -> int:
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("chert_flake"))
	t._select("chert_flake")
	var e := Butchery.make(Animals.make(species, (a.players[1]["pos"] as Vector3) + Vector3(1.0, 0, 0)))
	return a.entities.add(e, true)


static func _cut(t, a: GameAuthority, id: int, spot: int, pid := 1, over := false) -> Dictionary:
	t.tick(5000)
	var held = Inventory.held(a.inventory(pid))
	if held != null and held.has("dur"):
		held["dur"] = float(Durability.max_of(held))
	return a.request_swing(pid, {"kind": "entity", "id": id, "spot": spot, "over": over})


static func _held_of(a: GameAuthority, item: String) -> Dictionary:
	for pair in Inventory.stacks(a.inventory(1)):
		if str(pair[1]["item"]) == item:
			return pair[1]
	return {}


## Skin a red deer in `order`, and give the hide.
static func _skin(t, a: GameAuthority, order: Array) -> Dictionary:
	a.players[1]["skills"] = {}
	var id := _lay(t, a, "red_deer")
	for k in order:
		_cut(t, a, id, k)
	var hide := _held_of(a, "red_deer_hide")
	t.check(int(a.entities.get_entity(id).get("step", 0)) == 1 and a.count_item(1, "red_deer_hide") == 1 and a.count_item(1, "hide_scraps") == 2,
		"skinning a red deer gives its hide and 2 scraps, however it was cut")
	t.check(not a.entities.get_entity(id).has("spots") and not a.entities.get_entity(id).has("rough"), "the next step starts with nothing cut")
	a.entities.remove(id)
	return hide


static func _skinning(t, a: GameAuthority) -> void:
	var n := ButcheryCuts.total(_carcass("red_deer"))
	var line := ButcheryCuts.line_of(n)
	var plain := float(Quality.make_stack("red_deer_hide")["q"])
	var clean := _skin(t, a, range(n))
	t.check(float(clean["q"]) > plain and float(clean["q"]) < plain * 1.08, "a hide cut cleanly is a little better (%.1f, plain %.1f)" % [float(clean["q"]), plain])
	# The cut's second place before its first, twice over, then the rest.
	var ragged := _skin(t, a, [1, 0, 3, 2] + range(4, n))
	t.check(float(ragged["q"]) < plain and float(ragged["q"]) > plain * 0.85, "one cut out of turn twice is a little worse (%.1f)" % float(ragged["q"]))
	var patches := range(line, n)
	patches.reverse()
	var back := _skin(t, a, range(line) + patches)
	t.check(is_equal_approx(float(back["q"]), float(clean["q"])), "the patches of a skin come loose in any order")
	t.check(ButcheryCuts.open_spots("skin", n, []) == range(line) and ButcheryCuts.open_spots("skin", n, range(line)) == range(line, n)
		and ButcheryCuts.open_spots("open", 6, [0, 1]) == [2], "the patches come up once the cut round them is made; a belly opens from one end on")
	# What it was cut like goes on into the leather.
	var made := []
	for h in [clean, ragged]:
		var wp := {"type": "workpiece", "recipe": "scrape_red_deer", "src": h, "taken": {}, "stage": 0, "hits": 0, "surface": "ground"}
		made.append(float(Crafting.preview(wp, "scraper", 50.0).get("final", 0.0)))
		if made.size() == 2:
			var next := Crafting.output_stack(wp, {}, "scraper", 50.0)
			t.check(is_equal_approx(float(next[ButcheryCuts.CUT]), float(ragged[ButcheryCuts.CUT])), "the scraped hide still has its nicks, for the leather")
			t.check(not Inventory.same_kind(next, Crafting.output_stack(wp.merged({"src": clean}, true), {}, "scraper", 50.0)), "a nicked hide and a clean one don't make one pile")
	t.check(made.size() == 2 and made[0] > made[1], "and a clean hide makes a better scraped one (%s)" % str(made))


static func _over(t, a: GameAuthority) -> void:
	var id := _lay(t, a, "red_deer")
	var e := a.entities.get_entity(id)
	var line := ButcheryCuts.line_of(ButcheryCuts.total(e))
	for k in line + 1:
		_cut(t, a, id, k)
	t.check(not bool(_cut(t, a, id, 0).get("ok", true)) and not bool(_cut(t, a, id, 0, 1, true).get("ok", true)) and not e.has("rough"), "a cut that is made can't be made again, or nicked")
	_cut(t, a, id, line, 1, true)
	t.check(int(e.get("rough", 0)) == 0, "going on over a loose patch is said first")
	_cut(t, a, id, line, 1, true)
	_cut(t, a, id, line, 1, true)
	_cut(t, a, id, line, 1, true)
	t.check(int(e.get("rough", 0)) == 1 and (e["thin"] as Array) == [line], "then it nicks the skin, once a patch")
	t.check(ButcheryCuts.words(e).contains("1 nick so far"), "the crosshair box says so (%s)" % ButcheryCuts.words(e))
	a.entities.remove(id)


static func _practice(t, a: GameAuthority) -> void:
	var id := _lay(t, a, "red_deer")
	_cut(t, a, id, 0)
	t.check(Skills.xp(a.players[1], ButcheryCuts.SKILL) > 0.0 and Skills.kind_name(ButcheryCuts.SKILL) == "Butchery", "cutting up an animal is practice in butchery")
	a.players[1]["skills"] = {ButcheryCuts.SKILL: 400.0}
	_cut(t, a, id, 1)
	t.check(ButcheryCuts.done(a.entities.get_entity(id)) == [0, 1, 2, 3], "a practised stroke does three places")
	a.players[1]["skills"] = {}
	a.entities.remove(id)


static func _old_save(t, a: GameAuthority) -> void:
	var id := _lay(t, a, "wolf")
	var e := a.entities.get_entity(id)
	e["work"] = 14   # counted in the swings of a slow tool: more than it has places
	t.check(ButcheryCuts.done(e).size() == ButcheryCuts.total(e) - 1, "a carcass half skinned before this goes on where it was")
	_cut(t, a, id, -1)
	t.check(int(e["step"]) == 1 and a.count_item(1, "wolf_pelt") == 1, "and one more cut skins it")
	a.entities.remove(id)


static func _together(t, a: GameAuthority) -> void:
	var id := _lay(t, a, "roe_deer")
	a.add_player(2, (a.players[1]["pos"] as Vector3) + Vector3(0, 0, 0.6))
	var inv: Dictionary = a.inventory(2)
	inv["hotbar"][Inventory.selected(inv)] = Quality.make_stack("chert_flake")
	var n := ButcheryCuts.total(a.entities.get_entity(id))
	for k in n:
		_cut(t, a, id, k, 1 + k % 2)
	var e := a.entities.get_entity(id)
	t.check(int(e["step"]) == 1 and a.count_item(1, "roe_deer_hide") + a.count_item(2, "roe_deer_hide") == 1,
		"two players taking turns skin one deer, and one of them gets the hide")
	t.check(not bool(_cut(t, a, id, 0, 2).get("reason", "") == "spot") and _cut(t, a, id, 0, 1).get("reason", "") == "spot", "a place one has cut is done for the other")
	a.players.erase(2)
	a.entities.remove(id)


static func _looks(t) -> void:
	var bad := PackedStringArray()
	var slow := 0.0
	for sp in ["red_deer", "hare", "raven", "walrus", "trout", "edible_crab", "pond_turtle"]:
		for i in Butchery.steps(_carcass(sp)).size():
			var e := _carcass(sp, i, 1)
			if ButcheryCuts.total(e) < 2:
				continue
			var m := AnimalModels.build(e, Butchery.steps(e).size())
			var t0 := Time.get_ticks_usec()
			CarcassMarks.dress(m, e)
			slow = maxf(slow, (Time.get_ticks_usec() - t0) / 1000.0)
			var cuts := m.get_node_or_null(CarcassMarks.NODE) as MeshInstance3D
			if cuts == null or cuts.mesh.get_surface_count() == 0:
				bad.append("%s step %d" % [sp, i])
			m.free()
	t.check(bad.is_empty(), "the first cut shows on the carcass (%s)" % ", ".join(bad))
	print("   the slowest one took %.1f ms to draw" % slow)
	# A joint cut through lets its part come away.
	var j := _carcass("red_deer", 2)
	var whole := AnimalModels.build(j, 3)
	j["work"] = 8
	var cut := AnimalModels.build(j, 3)
	CarcassMarks.dress(cut, j)
	var moved := 0
	for c in whole.get_node("Body").get_child_count():
		if not (whole.get_node("Body").get_child(c) as Node3D).position.is_equal_approx((cut.get_node("Body").get_child(c) as Node3D).position):
			moved += 1
	t.check(moved >= 3, "with the neck and the shoulders cut the head and the front legs lie apart (%d parts)" % moved)
	whole.free()
	cut.free()


## Whales and the basking shark (WhaleCuts): both flanks are cut, a step that
## comes twice takes one half each, and the fins keep their skin.
static func _whales(t) -> void:
	var bad := PackedStringArray()
	for sp: String in WhaleCuts.SPECIES:
		var m := WhaleCuts.flanks(sp)
		var ss := Butchery.steps(_carcass(sp))
		for i in ss.size():
			var e := _carcass(sp, i)
			var lay := CarcassSpots.layout(e)
			var sides := {}
			for v: Vector3 in lay["norms"]:
				sides[signf(v.x)] = true
			if sides.size() < 2 and str(ss[i]["verb"]) != "Cut out the liver":
				bad.append("%s step %d is cut on one side" % [sp, i])
			var part := WhaleCuts._part(e, i)
			var twice := ss.filter(func(s: Dictionary) -> bool: return s["verb"] == ss[i]["verb"]).size() > 1
			if twice and int(part[1]) - int(part[0]) > (int(m["b"]) - int(m["a"])) * 0.6:
				bad.append("%s step %d takes the whole body" % [sp, i])
			var deep := PackedByteArray()
			deep.resize(int(m["nz"]) * int(m["ny"]) * 2)
			WhaleCuts._cut(deep, m, e, i, [0])
			var cut := deep.size() - deep.count(0)
			WhaleCuts._cut(deep, m, e, i, range(int(ss[i]["swings"])))
			if cut == 0 or deep.size() - deep.count(0) <= cut:
				bad.append("%s step %d shows no work" % [sp, i])
		var fins := 0
		var wide: PackedFloat32Array = m["wide"]
		for z in int(m["nz"]):   # above the back: only the fin on it
			fins += 1 if int(m["top"][z]) < int(m["ny"]) - 3 and wide[(int(m["ny"]) - 1) * int(m["nz"]) + z] == 0.0 else 0
		if fins == 0:
			bad.append("%s has no fin left out" % sp)
	t.check(bad.is_empty(), "whales are cut down both flanks, half and half where a step comes twice, and keep their fins (%s)" % ", ".join(bad.slice(0, 5)))
	var model := AnimalModels.build(_carcass("orca", 1), 4)
	var e2 := _carcass("orca", 1)
	e2["spots"] = [0, 1]
	e2["work"] = 2
	CarcassMarks.dress(model, e2)
	var mi := model.get_node("Body/Body").get_child(0) as MeshInstance3D
	t.check((mi.material_override as ShaderMaterial).shader.resource_path == WhaleCuts.SHADER and model.get_node_or_null("Body/Body/" + WhaleCuts.NODE) != null,
		"a cut whale shows its flesh and ribs in its own voxels, the strip hanging where it is still fast")
	model.free()
