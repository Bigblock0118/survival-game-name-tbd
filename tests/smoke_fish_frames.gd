extends RefCounted
## Smoke checks for fish drying frames, split fish, stockfish and the beach
## seine (asked for by Kyle, 2026-12-24; FishFrames, Seines). Own file so
## parallel branches don't collide in smoke_test.gd; run from there with
## `t` = the smoke test.


static func run(t) -> void:
	print("-- fish frames: big racks for fish, species kept, split fish, stockfish; the beach seine")
	var a: GameAuthority = t.authority
	a.survival_frozen = true
	var saved: Vector3 = a.players[1]["pos"]
	_species(t, a)
	_split(t, a)
	_frames(t, a)
	_stockfish(t, a)
	_views(t, a)
	_seine(t, a)
	a.update_player_position(1, saved)
	t._clear_inv()


## A gutted fish keeps its species; raw fish of two species stay apart.
static func _species(t, a: GameAuthority) -> void:
	t._clear_inv()
	var trout := Quality.make_stack("fish_raw", 1)
	FishFrames.mark_species(trout, "trout")
	var cod := Quality.make_stack("fish_raw", 1)
	FishFrames.mark_species(cod, "cod")
	var trout2 := Quality.make_stack("fish_raw", 1)
	FishFrames.mark_species(trout2, "trout")
	t.check(FishFrames.species_of(trout) == "trout" and not Inventory.same_kind(trout, cod) and Inventory.same_kind(trout, trout2),
		"gutted fish keep their species: two trout stack, a trout and a cod don't")
	t.check(Inventory.label(trout).to_lower().contains("brown trout"), "the label names the species (%s)" % Inventory.label(trout))
	var dried := Quality.make_stack("fish_dried", 1)
	FishFrames.mark_species(dried, "trout")
	t.check(not dried.has(FishFrames.KEY), "only raw fish carry the species")
	# Butchering a fish carcass gives a raw fish of its species.
	var c := Butchery.make(Animals.make("perch", a.players[1]["pos"] + Vector3(0.8, 0, 0)))
	var cid := a.entities.add(c, true)
	a.give(1, "chert_flake", 1)
	t._select("chert_flake")
	for i in 20:
		if a.entities.get_entity(cid).is_empty():
			break
		a.players[1]["last_swing"] = -100000000
		Butchery.swing(a, 1, cid, a.entities.get_entity(cid), "chert_flake", 50.0)
	var got := {}
	for pair in Inventory.stacks(a.inventory(1)):
		if str(pair[1]["item"]) == "fish_raw":
			got = pair[1]
	t.check(FishFrames.species_of(got) == "perch", "butchering a perch gives a raw fish that is a perch (%s)" % Inventory.label(got))
	t._clear_inv()


## A blade with a whole raw fish in the off hand splits it; split fish dry faster.
static func _split(t, a: GameAuthority) -> void:
	t._clear_inv()
	var inv := a.inventory(1)
	var fish := Quality.make_stack("fish_raw", 2)
	FishFrames.mark_species(fish, "cod")
	Inventory._put(inv, "offhand:0", fish)
	a.give(1, "chert_flake", 1)
	t._select("chert_flake")
	var held = Inventory.held(inv)
	t.check(FishFrames.wants(a, 1, held, {"kind": "none"}), "a blade at nothing with a raw fish in the off hand wants to split it")
	t.check(RightClick.sends(a, 1, "chert_flake", {"kind": "none"}), "the right-click is sent")
	a.players[1]["last_swing"] = -100000000
	var r := a.request_place(1, Inventory.selected_addr(inv), {"kind": "none"})
	var split := {}
	for pair in Inventory.stacks(inv):
		if FishFrames.is_split(pair[1]):
			split = pair[1]
	t.check(r.get("action", "") == "split_fish" and not split.is_empty() and FishFrames.species_of(split) == "cod"
		and int((Inventory.get_slot(inv, "offhand:0") as Dictionary)["count"]) == 1,
		"one fish is split open and keeps its species, one still whole in the off hand (%s)" % r.get("reason", ""))
	t.check(not Inventory.same_kind(split, Inventory.get_slot(inv, "offhand:0")), "split fish stay apart from whole ones")
	t.check(DryingRacks.need_hours(split) < DryingRacks.need_hours(Inventory.get_slot(inv, "offhand:0")) - 0.5,
		"split fish dry faster (%.0f h against %.0f h)" % [DryingRacks.need_hours(split), DryingRacks.need_hours(Inventory.get_slot(inv, "offhand:0"))])
	t.check(not FishFrames.wants(a, 1, held, {"kind": "voxel"}), "aimed at the ground the blade doesn't split")
	t._clear_inv()


## The three frames: set up, hold only fish, their own number of fish.
static func _frames(t, a: GameAuthority) -> void:
	t._clear_inv()
	var base: Vector3 = a.players[1]["pos"]
	# A flat, clear patch of its own, so what earlier steps left can't stand in the way.
	var w: VoxelWorld = a.world
	# The first patch along x where nothing stands near any of the three spots.
	var o := Vector3i(floori(base.x) - 2, 0, floori(base.z) - 8)
	for k in 12:
		var c := Vector3i(floori(base.x) - 2 + 9 * k, 0, floori(base.z) - 8)
		var free := true
		for m in 3:
			free = free and PlacedThings.is_free(a, Vector3(c.x + 4.5, base.y, c.z + 3.5 + 4 * m), 2.0)
		if free:
			o = c
			break
	o.y = w.surface_block_y(o.x + 4, o.z + 7)
	var old := {}
	for x in 9:
		for z in 14:
			for y in range(-1, 5):
				var bb := Vector3i(o.x + x, o.y + y, o.z + z)
				old[bb] = w.get_block(bb.x, bb.y, bb.z)
				w.set_block(bb.x, bb.y, bb.z, VoxelDefs.DIRT if y <= 0 else VoxelDefs.AIR)
	var n := 0
	for item in ["fish_frame_small", "fish_frame", "fish_frame_tall"]:
		var d: Dictionary = FishFrames.frames()[item]
		var spot := Vector3i(o.x + 4, o.y, o.z + 3 + 4 * n)
		a.update_player_position(1, Vector3(spot.x + 0.5, spot.y + 1.0, spot.z - 2.0))
		a.give(1, item, 1)
		t._select(item)
		var r := a.request_place(1, Inventory.selected_addr(a.inventory(1)), t._top_target(spot))
		var e := a.entities.get_entity(int(r.get("id", -1)))
		t.check(r.get("ok", false) and FishFrames.is_frame(e) and DryingRacks.max_pieces(e) == int(d["max"]) and FishFrames.bars(e) == int(d["bars"]),
			"a %s sets up and holds %d fish on %d bars (%s)" % [ItemDefs.item_name(item).to_lower(), int(d["max"]), int(d["bars"]), r.get("reason", "")])
		if e.is_empty():
			n += 1
			continue
		var aim := FishFrameViews.aabb(e)
		t.check(aim.size.x > 1.5 or aim.size.z > 1.5, "its aiming box is as wide as the frame")
		a.give(1, "meat_raw", 1)
		t._select("meat_raw")
		r = a.request_place(1, Inventory.selected_addr(a.inventory(1)), {"kind": "entity", "id": int(e["id"])})
		t.check(not r.get("ok", false) and DryingRacks.piece_count(e) == 0, "meat doesn't hang on a fish frame")
		t._clear_inv()
		var fish := Quality.make_stack("fish_raw", 8)
		FishFrames.mark_species(fish, "herring")
		a.give_stack(1, fish)
		t._select("fish_raw")
		for i in 8:
			a.request_place(1, Inventory.selected_addr(a.inventory(1)), {"kind": "entity", "id": int(e["id"])})
		t.check(DryingRacks.piece_count(e) == 8, "raw fish hang on it one by one (%d)" % DryingRacks.piece_count(e))
		# Taking it all back gives the fish and then the frame itself, nothing more.
		t._clear_inv()
		for i in 12:
			if a.entities.get_entity(int(e["id"])).is_empty():
				break
			DryingRacks.interact(a, 1, int(e["id"]), e)
		t.check(a.count_item(1, "fish_raw") == 8 and a.count_item(1, item) == 1, "E takes back the fish, then the frame")
		t._clear_inv()
		n += 1
	for bb in old:
		w.set_block(bb.x, bb.y, bb.z, int(old[bb]))
	a.update_player_position(1, base)


## On a frame, fish that dried mostly in the cold become stockfish.
static func _stockfish(t, a: GameAuthority) -> void:
	t.check(FishFrames.stockfish_air(2.0) and not FishFrames.stockfish_air(14.0) and not FishFrames.stockfish_air(-12.0),
		"stockfish weather is cold air just above freezing")
	var cold := {"item": "fish_raw", "count": 1, "q": 50.0, "cold_h": 40.0, "warm_h": 5.0}
	var warm := {"item": "fish_raw", "count": 1, "q": 50.0, "cold_h": 5.0, "warm_h": 30.0}
	t.check(FishFrames.stockfish_item(cold) == "stockfish" and FishFrames.stockfish_item(warm) == "",
		"a fish dried mostly in the cold becomes stockfish, one dried in warm air dried fish")
	DryingRacks._finish_drying(cold, FishFrames.stockfish_item(cold))
	t.check(str(cold["item"]) == "stockfish" and not cold.has("cold_h"), "it turns into stockfish when it has dried")
	var sf := GameData.item("stockfish")
	var df := GameData.item("fish_dried")
	t.check(float(sf["spoil"]["keeps_h"]) > float(df["spoil"]["keeps_h"]) * 2.0, "stockfish keeps far longer than dried fish")
	t.check(FishFrames.cold_dry_mult(1.0) > FishFrames.cold_dry_mult(0.0), "wind dries it faster")
	# Hung on a frame for days, raw fish finish as dried fish or stockfish.
	var fr := {"type": "rack", "pos": (a.players[1]["pos"] as Vector3) + Vector3(0, 0, 30), "rack": {"item": "fish_frame", "count": 1, "q": 50.0},
		"stacks": [{"item": "fish_raw", "count": 1, "q": 50.0, "fish": "cod"}, {"item": "fish_raw", "count": 1, "q": 50.0, "fish": "cod", "split": true}]}
	DryingRacks.dry_food(a, fr, 200.0, a.clock.hours)
	var done := 0
	for st in fr["stacks"]:
		if str(st["item"]) in ["fish_dried", "stockfish"] or Spoilage.frac(st) >= 1.0:
			done += 1
	t.check(done == 2, "fish hung on a frame for days dry, into dried fish or stockfish (%s)" % str(fr["stacks"].map(func(x): return x["item"])))
	# Taken off a rack, dried fish lose their species and stack with any.
	var off := {"item": "fish_dried", "count": 1, "q": 50.0, "fish": "pike", "split": true}
	FishFrames.taken_off(off)
	t.check(not off.has("fish") and not off.has("split"), "dried fish taken off a frame stack with any other")


## The frame draws every fish as what it is, sharing meshes.
static func _views(t, a: GameAuthority) -> void:
	var stacks := []
	for sp in ["trout", "cod", "herring", "herring", "eel", "flounder"]:
		var st := {"item": "fish_raw", "count": 1, "q": 50.0, "fish": sp}
		stacks.append(st)
	stacks.append({"item": "stockfish", "count": 1, "q": 50.0, "fish": "cod"})
	stacks.append({"item": "fish_smoked", "count": 1, "q": 50.0, "fish": "salmon", "split": true})
	var e := {"id": 5, "type": "rack", "pos": Vector3.ZERO, "rack": {"item": "fish_frame", "count": 1, "q": 50.0}, "stacks": stacks, "yaw": 0.4}
	var root := Node3D.new()
	FishFrameViews.build(e, root)
	var pivot := root.get_child(0)
	t.check(pivot.get_child_count() >= 7, "the frame and its fish are drawn (%d parts)" % pivot.get_child_count())
	var m1 := FishFrameVoxels.fish("cod", "", false)
	var m2 := FishFrameVoxels.fish("cod", "", false)
	t.check(m1 == m2 and m1 != FishFrameVoxels.fish("cod", "stockfish", false), "fish meshes are shared, one a look")
	root.free()


## The seine: staked on the shore, waded through a pool, hauled ashore.
static func _seine(t, a: GameAuthority) -> void:
	t._clear_inv()
	var w := a.world
	var base: Vector3 = a.players[1]["pos"]
	var o := Vector3i(floori(base.x) + 6, 0, floori(base.z) + 6)
	var h := w.surface_block_y(o.x, o.z)
	# A pool 12 by 10 blocks, its water a block deep, the ground round it flat.
	var old := {}
	for x in range(-3, 16):
		for z in range(-4, 13):
			for y in range(h - 1, h + 4):
				old[Vector3i(o.x + x, y, o.z + z)] = w.get_block(o.x + x, y, o.z + z)
			w.set_block(o.x + x, h - 1, o.z + z, VoxelDefs.SAND)
			for y in range(h + 1, h + 4):
				w.set_block(o.x + x, y, o.z + z, VoxelDefs.AIR)
			var pool := x >= 0 and x < 12 and z >= 0 and z < 10
			w.set_block(o.x + x, h, o.z + z, VoxelDefs.WATER if pool else VoxelDefs.DIRT)
	var shore_y := float(h + 1)
	var bed_y := float(h)
	a.update_player_position(1, Vector3(o.x + 0.5, shore_y, o.z - 1.5))
	a.clock.hours = floor(a.clock.hours / 24.0) * 24.0 + 34.0   # mid-morning: the fish are about
	a.give(1, "beach_seine", 1)
	t._select("beach_seine")
	t.check(Systems.is_kit("beach_seine"), "the seine is set out by the system registry")
	var r := a.request_place(1, Inventory.selected_addr(a.inventory(1)), t._top_target(Vector3i(o.x, h, o.z - 2)))
	var id := int(r.get("id", -1))
	var e := a.entities.get_entity(id)
	t.check(r.get("ok", false) and int(e.get("hb", -1)) == 1 and int(e.get("ha", 0)) == Seines.FREE,
		"right-clicked onto the shore, one end is staked and you hold the other (%s)" % r.get("reason", ""))
	if e.is_empty():
		return
	# Wade out in an arc through the pool and come back ashore further along.
	var path := []
	for i in 25:
		var ang := PI * i / 24.0
		path.append(Vector3(o.x + 0.5 + 5.5 - 5.5 * cos(ang), bed_y, o.z + 0.5 + 8.0 * sin(ang)))
	path.append(Vector3(o.x + 11.5, shore_y, o.z - 1.5))
	for p in path:
		a.update_player_position(1, p)
		Seines.step(a, id, e)
	e = a.entities.get_entity(id)
	t.check(int(e.get("hauls", 0)) == 1 and float(e["swept"]) == 0.0, "wading an arc and coming ashore hauls the net in (hauls %d)" % int(e.get("hauls", 0)))
	# What a good sweep holds, worked out directly.
	var fake := e.duplicate(true)
	fake["swept"] = 600.0
	fake["sx"] = (o.x + 6.0) * 600.0
	fake["sz"] = (o.z + 5.0) * 600.0
	fake["sd"] = 1.0 * 600.0
	fake["surf"] = bed_y + 1.0
	var got := Seines.catch_of(a, id, fake)
	var total := 0
	for sp in got:
		total += int(got[sp])
	t.check(total > 0 and not got.has("cod"), "a big sweep of shallow fresh water brings in fish, but no deep-sea cod (%s)" % str(got))
	t.check(total <= int(Seines.cfg()["max_fish"]), "at most %d fish a haul" % int(Seines.cfg()["max_fish"]))
	# Walking off too far tears the staff from your hands.
	a.update_player_position(1, (e["a"] as Vector3) + Vector3(Seines.length_m() + 6.0, 0, 0))
	Seines.step(a, id, e)
	t.check(int(e["hb"]) == Seines.FREE, "walking off past the net's length lets go of the end")
	# A second player takes up a free end; then both are held.
	a.update_player_position(1, e["b"])
	t.check(a.request_interact(1, {"kind": "entity", "id": id}).get("action", "") == "take_seine_end", "E takes up a free end")
	a.add_player(2, e["a"])
	t.check(Seines.interact(a, 2, id, e).get("action", "") == "take_seine_end" and int(e["ha"]) == 2, "a second player takes the staked end")
	t.check(not Seines.take(a, 1, id, e).get("ok", false), "it can't be rolled up while another player holds an end")
	t.check(Seines.interact(a, 2, id, e).get("action", "") == "stake_seine", "E stakes the end you hold")
	a.players.erase(2)
	# Rolled up, the seine comes back as it went out, nothing more.
	a.update_player_position(1, e["a"])
	var tr := a.request_take_up(1, {"kind": "entity", "id": id})
	t.check(a.entities.get_entity(id).is_empty() and a.count_item(1, "beach_seine") == 1, "hold E rolls the seine up and gives back the net (%s)" % tr.get("reason", ""))
	# Fish the haul left: clear them, and the pool.
	for cid in a.entities.ids_of_type("carcass"):
		var ce := a.entities.get_entity(int(cid))
		if not ce.is_empty() and Vector2(ce["pos"].x - o.x, ce["pos"].z - o.z).length() < 30.0:
			a.entities.remove(int(cid))
	for b in old:
		var bb: Vector3i = b
		w.set_block(bb.x, bb.y, bb.z, int(old[b]))
	t._clear_inv()
