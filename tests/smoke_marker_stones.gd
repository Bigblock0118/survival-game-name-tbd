extends RefCounted
## Smoke checks for the surface marker stones, ore lumps and rock boulders
## (Block, 2026-12-27; MarkerStones): a loose stone is the rock under the soil
## it lies on, every rock the generator can make is read (so a rock added to
## Geology.rock can't be forgotten), copper ore lumps lie over shallow ore,
## rock boulders are blocks of the local rock, and the soft stones are refused
## for knapping like limestone. A found step (tests/step_finder.gd); it reads
## the test world's generated entities and boulders, and sets nothing up.


static func run(t) -> void:
	print("-- marker stones, ore lumps and rock boulders")
	_data(t)
	_every_rock(t)
	_placed(t)
	_boulders(t)
	_soft(t)


static func _data(t) -> void:
	var by: Dictionary = GameData.item("chert_nodule").get("by_material", {})
	for m in ["sandstone", "shale"]:
		t.check(by.has(m) and BlockTextures.icon("%s_cobble" % m) != null and VoxelItems.has_model("%s_cobble" % m) and VoxelItems.has_model("%s_cobble%s" % [m, GroundLook.EGG]),
			"a %s cobble has its icon and both ground models" % m)
	t.check(MarkerStones.stone_of("granite") == "granite" and MarkerStones.stone_of("sandstone") == "sandstone"
		and MarkerStones.stone_of("chert") == "limestone" and MarkerStones.stone_of("copper_ore") == "" and MarkerStones.stone_of("bedrock") == "",
		"a rock block is read as its own stone, chert as limestone, an ore or a block with no stone as none")
	t.check(MarkerStones.ore_item("copper_ore") == "copper_ore" and MarkerStones.ore_item("granite") == "",
		"copper ore marks the copper ore item")
	t.check(MarkerStones.ore_item("hematite_ore") == "" and MarkerStones.ore_item("limonite_ore") == "", "iron ore leaves no loose lumps")
	t.check(VoxelItems.has_model("copper_ore"), "a copper ore lump has a ground model")
	# Every cobble has 3 or 4 looks that lie on the ground, all the same item (Block, 2026-12-27): a new rock's cobble
	# is added to tools/items/bank_cobble_art.py, which draws its looks, and shows up here until it has them.
	for m in by:
		var look := str((by[m] as Dictionary).get("look", ""))
		if look.ends_with("_cobble"):
			var looks := 0
			for st in [""] + GroundLook.STYLES:
				looks += 1 if VoxelItems.has_model(look + st) else 0
			t.check(looks >= 3, "the %s cobble has %d looks on the ground (3 or 4 wanted)" % [m, looks])


## Every block Geology.rock can return, over the beds, a fault, a volcanic field
## and a granite dome, has a marker stone or an ore lump: a rock added without
## one fails here.
static func _every_rock(t) -> void:
	var ids := Geology.ids()
	var seen := {}
	var base := 12 + Basins.LIFT
	for y in range(1, base + 45):
		for vol in [-1.0, -0.2, 0.0, 0.3, 0.7, 0.95]:
			for close in [0.0, 1.0]:
				for w in [0.0, 1.0, 4.0, 5.0]:   # no slate belt, a slate belt, an ironstone bed in either
					for n in 24:
						var col := Vector4(float(base + (n % 5) - 2), close, vol, w)
						var b := Geology.rock(n * 7, y, n * 13, 20261215, col, ids, base + 25)
						seen[b] = true
	var names := []
	var missing := []
	for b in seen:
		var nm := BlockRegistry.state_name(int(b))
		names.append(nm)
		if MarkerStones.stone_of(nm) == "" and MarkerStones.ore_item(nm) == "" and not (MarkerStones.cfg()["unmarked"] as Array).has(nm):
			missing.append(nm)   # unmarked: iron ore leaves no loose lumps on purpose (Block, question 107101)
	t.check(names.size() >= 6 and missing.is_empty(), "every rock the generator makes marks the ground (%s; missing %s)" % [names, missing])


static func _placed(t) -> void:
	var gen: WorldGenerator = t.world.gen
	var stones := 0
	var ore := 0
	var wrong := ""
	var soft := 0
	for e in t.world.generated_entities:
		if not (e is Dictionary) or str(e.get("type", "")) != "item":
			continue
		var p: Vector3 = e["pos"]
		var x := floori(p.x)
		var z := floori(p.z)
		var it := str(e.get("item", ""))
		if it == "copper_ore":
			ore += 1
			if MarkerStones.ore_under(gen, x, z) != "copper_ore":
				wrong = "a copper ore lump at %d,%d has no ore under it" % [x, z]
		elif it == "chert_nodule":
			var mat := str(((e.get("state", {}) as Dictionary).get("parts", [{}]) as Array)[0].get("material", ""))
			if mat == "sandstone" or mat == "shale":
				soft += 1
				if MarkerStones.stone_of(BlockRegistry.state_name(MarkerStones.rock_under(gen, x, z))) != mat:
					wrong = "a %s cobble at %d,%d lies over %s" % [mat, x, z, BlockRegistry.state_name(MarkerStones.rock_under(gen, x, z))]
			if mat in ["granite", "limestone", "sandstone", "shale"]:
				stones += 1
	t.check(wrong == "", "a marker stone or ore lump lies over its own rock (%s)" % wrong)
	t.check(soft > 0 and stones > soft, "the first map has sandstone and shale marker stones among the others (%d soft, %d in all)" % [soft, stones])
	t.check(ore > 0, "the first map has copper ore lumps over shallow ore (%d)" % ore)
	# The same column makes the same stones each time.
	var r := Rect2i(160, 160, 16, 16)
	var a := MarkerStones.place(gen, r)
	var b := MarkerStones.place(gen, r)
	t.check(JSON.stringify(a) == JSON.stringify(b), "a column gets the same marker stones each time")


static func _boulders(t) -> void:
	var gen: WorldGenerator = t.world.gen
	var granite := 0
	var local := 0
	var bad := ""
	for col in t.world.erratics:
		var span: Vector3i = t.world.erratics[col]
		if span.z == VoxelDefs.GRANITE:
			granite += 1
			continue
		local += 1
		var under := MarkerStones.stone_of(BlockRegistry.state_name(MarkerStones.rock_under(gen, col.x, col.y)))
		if gen.gen_block(col.x, span.x, col.y) != span.z or gen.gen_block(col.x, span.y, col.y) != span.z:
			bad = "boulder block at %s isn't laid" % str(col)
		elif under != "" and BlockRegistry.id(under) < 0:
			bad = "boulder at %s has no block for %s" % [str(col), under]
	t.check(granite > 0, "the granite erratics are still there (%d columns)" % granite)
	_shapes(t)
	t.check(local > 0 and bad == "", "the first map has rock boulders of the local rock (%d columns; %s)" % [local, bad])


static func _soft(t) -> void:
	for rid in ["hand_axe", "sharp_flakes", "strike_hammerstone"]:
		var r := GameData.recipe(rid)
		for m in ["sandstone", "shale", "limestone"]:
			t.check(Crafting.stone_refusal(r, {"state": {"parts": [{"material": m}]}}) != "", "%s is refused for %s" % [m, rid])
		t.check(Crafting.stone_refusal(r, {"state": {"parts": [{"material": "granite" if rid != "sharp_flakes" else "chert"}]}}) == "", "a hard stone is taken for %s" % rid)


## Boulders come in varied shapes and sizes, not one cube (Block, 2026-12-27):
## joined columns are grouped into boulders, and their footprints and heights
## differ.
static func _shapes(t) -> void:
	var seen := {}
	var sizes := {}
	var heights := {}
	for col in t.world.erratics:
		if seen.has(col):
			continue
		var stack := [col]
		seen[col] = true
		var n := 0
		var tallest := 0
		var lo := Vector2i(col)
		var hi := Vector2i(col)
		while not stack.is_empty():
			var c: Vector2i = stack.pop_back()
			n += 1
			var sp: Vector3i = t.world.erratics[c]
			tallest = maxi(tallest, sp.y - sp.x + 1)
			lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
			hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nb: Vector2i = c + d
				if t.world.erratics.has(nb) and not seen.has(nb):
					seen[nb] = true
					stack.append(nb)
		sizes[n] = int(sizes.get(n, 0)) + 1
		heights[tallest] = int(heights.get(tallest, 0)) + 1
	print("   boulder footprints (columns: count): ", sizes, " heights: ", heights)
	t.check(sizes.size() >= 8 and heights.size() >= 4, "boulders vary in size and height (%d footprints, %d heights)" % [sizes.size(), heights.size()])
	var big := 0
	var small := 0
	for n in sizes:
		if int(n) >= 20:
			big += int(sizes[n])
		if int(n) <= 4:
			small += int(sizes[n])
	t.check(big > 0 and small > 0, "there are small boulders and large ones (%d small, %d large)" % [small, big])
