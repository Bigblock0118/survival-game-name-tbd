extends RefCounted
## Smoke checks for the worksites of the changes of age (asked for by Block,
## 2026-12-28; OldSites): a caved-in firing pit where clay lies, an old panning
## place on a tin stream below a granite moor, and a ruined bloomery with a
## trench down to the bog iron. A found step; run from smoke_test.gd with `t` =
## the smoke test. Each is made in a world of its own, in country the first map
## doesn't have.

## Regions of seed 20261215 that hold each kind's ground.
const PIT := Vector2i(2, 0)
## None fits round either moor of that seed since the rivers run to the sea
## (Kyle, 2026-12-28), as in about half of all worlds: the panning place is
## looked at in another world.
const PAN_SEED := 12345
const PAN := Vector2i(-7, 0)
const IRON := Vector2i(5, -3)
## Nothing lying at these sites may be iron (iron takes bronze: Block, 2026-12-28).
const IRON_ITEMS: Array[String] = ["bog_iron_ore", "roasted_bog_iron", "hematite_ore", "limonite_ore", "iron_bloom", "copper_bar"]


static func run(t) -> void:
	print("-- worksites of the ages: a firing pit, a panning place and a ruined bloomery")
	var sd: int = t.world.world_seed
	t.check(OldSites.try_kind(t.world.gen, Vector2i(0, 0), [], [], "panning_spot").is_empty(), "no panning place in the first map")
	_pit(t, sd)
	_panning(t, PAN_SEED)
	Climate.set_seed(sd)   # back to the test world's weather
	_bloomery(t, sd)
	_spread(t, sd)
	_build_on(t)


## A world round region r with one site of `kind` made in it: [world, site,
## entities], or [] when none fits.
static func _make(t, sd: int, r: Vector2i, kind: String) -> Array:
	var at := Vector3((r.x + 0.5) * WorldGenerator.REGION, 0.0, (r.y + 0.5) * WorldGenerator.REGION)
	var w := VoxelWorld.new()
	w.set_span(maxi(1, 1 - r.x), maxi(1, 1 - r.y), maxi(1, r.x + 2), maxi(1, r.y + 2))
	w.generate(sd, true, [at])
	w.gen.build_region(r, true)
	var mine: Array = []
	for s in OldSites.sites_of(w):
		if _region(s["pos"]) == r and str(s["kind"]) != kind:
			mine.append(s)
	var ents: Array = []
	var site := {}
	var natural := false
	for s in OldSites.sites_of(w):
		if _region(s["pos"]) == r and str(s["kind"]) == kind:
			site = s   # the region rolled it by itself
			natural = true
	if site.is_empty():
		ents = OldSites.try_kind(w.gen, r, [], mine, kind)
		if not ents.is_empty():
			site = mine[-1]
	else:
		for e in w.generated_entities:
			if (e["pos"] as Vector3).distance_to(site["pos"]) < 8.0:
				ents.append(e)
	t.check(not site.is_empty(), "a %s fits in region %s" % [kind, r])
	if site.is_empty():
		w.free()
		return []
	t.check(_region(site["pos"]) == r, "the %s lies in its own region (%s)" % [kind, site["pos"]])
	# What lies there is in the world, not only in what the search gave back.
	var there := 0
	for e in w.generated_entities:
		if e is Dictionary and str(e["type"]) == "fire" and (e["pos"] as Vector3).distance_to(site["pos"]) < 6.0:
			there += 1
	if OldSites.sites_of(w).has(site) and not ents.is_empty() and natural:
		t.check(there > 0, "the %s's hearth is among the region's entities" % kind)
	var cols: Array = w.columns_near(site["pos"], 16.0)
	if site.has("trench"):
		var tr: Vector3i = site["trench"]
		cols.append_array(w.columns_near(Vector3(tr), 8.0))
	w.prefill(cols)
	_laid(t, w, site)
	for e in ents:
		if str(e["type"]) == "item" and str(e["item"]) in IRON_ITEMS:
			t.check(false, "no iron lies free at a %s (%s)" % [kind, e["item"]])
	var kc := OldSites.kind_cfg(kind)
	t.check(GuideBook.exists(str(kc["page"])) and OldSites.journal_text(kind).contains(str(kc["page"])), "a %s's journal line links its guide page" % kind)
	return [w, site, ents]


static func _region(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / WorldGenerator.REGION), floori(p.z / WorldGenerator.REGION))


## Every block of the site is laid once its column has filled.
static func _laid(t, w: VoxelWorld, s: Dictionary) -> void:
	var why := ""
	for pair in s["blocks"]:
		var b: Vector3i = pair[0]
		var name := str(pair[1])
		var cur := w.get_block_raw(b.x, b.y, b.z)
		var ok := false
		if name == "air":
			ok = cur == VoxelDefs.AIR
		elif name.begins_with(OldSites.GROUND):
			var g := name.trim_prefix(OldSites.GROUND)
			ok = cur == BlockRegistry.state_of(g) or cur == BlockRegistry.state_of(g + "_half")
		else:
			ok = cur == BlockRegistry.state_of(name)
		if not ok:
			why = "%s at %s is %d, not %s" % [s["kind"], b, cur, name]
	t.check(why == "", "the %s's blocks are laid as generated (%s)" % [s["kind"], why])


static func _items(ents: Array) -> Dictionary:
	var out := {}
	for e in ents:
		var key := str(e["item"] if str(e["type"]) == "item" else e["type"])
		out[key] = e
	return out


static func _pit(t, sd: int) -> void:
	var made := _make(t, sd, PIT, "pit_kiln")
	if made.is_empty():
		return
	var w: VoxelWorld = made[0]
	var s: Dictionary = made[1]
	var y0: int = s["y0"]
	var g: Vector3 = s["pos"]
	var holes := 0
	var slumped := 0
	for q in OldSites._pit_cells(floori(g.x), floori(g.z), s["fwd"]):
		if w.get_block(q.x, y0 - 2, q.y) == VoxelDefs.AIR:
			continue
		if w.get_block(q.x, y0 - 1, q.y) == VoxelDefs.AIR:
			holes += 1
		elif w.is_half_block(q.x, y0 - 1, q.y):
			slumped += 1
	t.check(holes == 5 and slumped == 1, "the firing pit is a pit one block deep with a floor, a corner slumped in (%d open, %d slumped)" % [holes, slumped])
	var got := _items(made[2])
	t.check(got.has("fire") and got.has("potsherd") and got.has("charcoal") and got.has("wood_ash"), "a cold fire, sherds, charcoal and ash (%s)" % [got.keys()])
	if got.has("fire") and got.has("potsherd"):
		t.check(str(got["fire"]["stage"]) == "out" and absf((got["fire"]["pos"] as Vector3).y - float(y0 - 1)) < 0.01
			and absf((got["potsherd"]["pos"] as Vector3).y - float(y0 - 1)) < 0.01, "the hearth and the sherds lie on the pit's floor")
	w.free()


static func _panning(t, sd: int) -> void:
	var made := _make(t, sd, PAN, "panning_spot")
	if made.is_empty():
		return
	var w: VoxelWorld = made[0]
	var s: Dictionary = made[1]
	var bed: Vector2i = s["bed"]
	var tin := Panning.tin_richness(w, bed.x, bed.y)
	t.check(tin >= float(OldSites.kind_cfg("panning_spot")["min_tin"]), "its stream carries tin (%.2f)" % tin)
	var g: Vector3 = s["pos"]
	var dome := Geology.domes_near(sd, Vector2(g.x, g.z), 500.0)
	var strata: FastNoiseLite = Geology.noises(sd)[0]
	var off := true
	for i in range(0, dome.size(), 3):
		off = off and Geology.moor_in(dome.slice(i, i + 3), floori(g.x), floori(g.z), strata) <= 0.0
	t.check(dome.size() >= 3 and off, "it lies below a granite moor, not on it")
	var got := _items(made[2])
	t.check(got.has("panning_dish") and got.has("tin_sand") and got.has("fire"), "a worn dish, a little tin sand and a cold hearth (%s)" % [got.keys()])
	if got.has("panning_dish"):
		var full := float(GameData.item("panning_dish")["durability"])
		t.check(float(got["panning_dish"].get("dur", full)) < 0.2 * full, "the dish is nearly worn through")
	w.free()


static func _bloomery(t, sd: int) -> void:
	var made := _make(t, sd, IRON, "bloomery_ruin")
	if made.is_empty():
		return
	var w: VoxelWorld = made[0]
	var s: Dictionary = made[1]
	var tr: Vector3i = s["trench"]
	t.check(w.get_block(tr.x, tr.y, tr.z) == VoxelDefs.AIR and w.get_block(tr.x, tr.y - 2, tr.z) == VoxelDefs.AIR
		and w.get_block(tr.x, tr.y - 3, tr.z) == BlockRegistry.id("bog_iron"), "the trench ends on the bed of bog iron, three down")
	var got := _items(made[2])
	t.check(got.has("fire") and got.has("charcoal") and got.has("potsherd"), "a hearth, charcoal and sherds by it (%s)" % [got.keys()])
	if got.has("fire"):
		var e: Dictionary = got["fire"]
		t.check(Bloomery.built(e) and not Bloomery.walls_done(e) and not Bloomery.complete(e) and str(e["stage"]) == "out",
			"the stump of a clay shaft stands on a cold pit")
		var look := BloomeryModels.node(e)
		t.check(look != null and look.mesh != null and BloomeryModels.key(e).ends_with(".1"), "drawn as a broken stump")
		if look != null:
			look.free()
	w.free()


## Looked for over many frames, a region gets the same sites as all at once.
static func _spread(t, sd: int) -> void:
	var at := Vector3((IRON.x + 0.5) * WorldGenerator.REGION, 0.0, (IRON.y + 0.5) * WorldGenerator.REGION)
	var seen: Array = []
	var steps := 0
	for spread in [false, true]:
		var w := VoxelWorld.new()
		w.set_span(1, 1 - IRON.y, IRON.x + 2, 1)
		w.generate(sd, true, [at])
		OldSites.reset(w)
		var st := {}
		if spread:
			while not OldSites.place_some(w.gen, IRON, [], {}, st, 0.0) and steps < 2000:
				steps += 1
		else:
			OldSites.place_region(w.gen, IRON, [], {}, st)
		seen.append(OldSites.sites_of(w).map(func(s: Dictionary) -> String: return "%s %s" % [s["kind"], s["pos"]]))
		w.free()
	t.check(seen[0] == seen[1] and steps > OldSites.KINDS.size() / 2 and steps < 2000,
		"work sites looked for over %d steps come out as all at once (%s)" % [steps, seen[1]])


## The stump can be built on, and knocked down it gives back only the clay
## the player laid (no free items).
static func _build_on(t) -> void:
	var a: GameAuthority = t.authority
	var site: Vector3i = t._find_flat_site(300, 420)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the old stump")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	t._stand(Vector3(site.x + 1.5, site.y + 1, site.z + 2.4))
	var pit := Fires.make_fire(Vector3(site.x + 1.5, site.y + 1, site.z + 0.5))
	pit["bloomery"] = Bloomery.ruin(2)
	var fid := int(t.entities.add(pit))
	var e := a.entities.get_entity(fid)
	var r := Bloomery.take_down(a, 1, fid, e)
	t.check(r.get("ok", false) and a.count_item(1, "straw_clay") == 0 and not Bloomery.built(e), "knocked down, the old stump gives no clay")
	e["bloomery"] = Bloomery.ruin(2)
	var lumps := int(Bloomery.cfg()["course_clay"])
	a.give(1, "straw_clay", lumps)
	t._select("straw_clay")
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
	r = a.request_place(1, "", {"kind": "entity", "id": fid})
	t.check(r.get("ok", false) and Bloomery.courses(e) == 3 and not BloomeryModels.key(e).ends_with(".1"), "a course laid on it builds it up (%s)" % r.get("reason", ""))
	Bloomery.take_down(a, 1, fid, e)
	var back := 0
	for it in a.entities.near(Vector3(site.x + 1.5, site.y + 1, site.z + 1.0), 4.0, "item"):
		if str(it["item"]) == "straw_clay":
			back += int(it["count"])
	back += a.count_item(1, "straw_clay")
	t.check(back == lumps, "and knocking it down gives back only that course's clay (%d of %d)" % [back, lumps])
	a.entities.remove(fid)
	for it in a.entities.near(Vector3(site.x + 1.5, site.y + 1, site.z + 1.0), 4.0, "item"):
		a.entities.remove(int(it["id"]))
	t._clear_inv()
	a.update_player_position(1, saved_pos)
