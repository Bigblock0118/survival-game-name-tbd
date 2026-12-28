class_name SmithySites
extends RefCounted
## The copper smith's workplace at a band camp (Block, 2026-12-28: "a smith
## casts and mends your tools"; docs/roadmap/traders-and-smiths.md): a thatched
## shed open at the front, a stone anvil and charcoal under it, and a furnace
## with its bellows in the open before it.
##
## It isn't made with the world: the band puts it up once a smith lives with
## them (Smithies), between two visits, on the flattest free ground to one side
## of the fire. The record keeps where: {"o": the front row's middle block,
## "r": the way along the ridge, "f": the way from the front to the back}, and
## every piece and spot below follows from that. The shed's pieces are the
## lean-tos' own (each keeps its item), so taking one is theft like theirs.
## Numbers in data/trade.json "smith".

const HALF := 2       # blocks from the middle of the ridge to its ends
const DEEP := 4       # blocks from the front posts to the back wall
const FURNACE := 2    # blocks from the front posts out to the furnace
const UP := Vector3i.UP


## The shed as [[block, kind (Camps' lean_to_pieces), state], ...]: two rows of
## posts, a taller post under each end of the ridge, thatch on rafters rising
## from the post tops to the ridge, right over the rows so that no daylight
## shows under the eaves (Block, 2026-12-28: "the roofs shouldn't have gaps"),
## and wattle closing the back and the back half of both ends.
static func pieces(sm: Dictionary) -> Array:
	var o: Vector3i = sm["o"]
	var r: Vector3i = sm["r"]
	var f: Vector3i = sm["f"]
	var axis := "x" if r.x != 0 else "z"
	var post := BlockRegistry.state_of("post")
	var ridge := BlockRegistry.state_of("thatch_cap", {"axis": axis, "level": "low"})
	var panel := ItemDefs.places_shape("wattle_panel")
	var front := Beams._facing_of(f)
	var back := Beams._facing_of(-f)
	var out: Array = []
	for i in range(-HALF, HALF + 1):
		var a := o + r * i
		for y in 2:
			if i % 2 == 0:
				out.append([a + UP * y, "post", post])
				out.append([a + f * DEEP + UP * y, "post", post])
			else:
				out.append([a + f * DEEP + UP * y, "wall", Shapes.state_for(panel, Vector3(f))])
		if absi(i) == HALF:
			for y in 3:
				out.append([a + f * 2 + UP * y, "post", post])
			for y in 2:
				out.append([a + f * 3 + UP * y, "wall", Shapes.state_for(panel, Vector3(r * signi(i)))])
	for i in range(-HALF, HALF + 1):
		var a := o + r * i + UP * 2
		var frame := "rafter" if i % 2 == 0 else "none"
		out.append([a + f * 2 + UP, "roof", ridge])
		for side in [[0, "low", front], [1, "high", front], [DEEP - 1, "high", back], [DEEP, "low", back]]:
			out.append([a + f * int(side[0]), "roof", BlockRegistry.state_of("thatch_roof",
				{"facing": side[2], "pitch": "1_2", "part": side[1], "frame": frame, "corner": "none"})])
	return out


## The ground it stands on: the shed's floor and the yard in front of it, as
## [block above the ground, is the floor under the roof].
static func floor_blocks(sm: Dictionary) -> Array:
	var out: Array = []
	for j in range(-FURNACE - 1, DEEP + 1):
		for i in range(-HALF, HALF + 1):
			if j >= 0 or absi(i) < HALF or j == -FURNACE:
				out.append([(sm["o"] as Vector3i) + (sm["r"] as Vector3i) * i + (sm["f"] as Vector3i) * j, j >= 0])
	return out


## A point `along` the ridge and `deep` into the shed from the front row.
static func at(sm: Dictionary, along: float, deep: float) -> Vector3:
	return Vector3(sm["o"]) + Vector3(0.5, 0.0, 0.5) + Vector3(sm["r"]) * along + Vector3(sm["f"]) * deep


## Where the smith works, each with what the smith faces there: at the anvil,
## at the furnace, and by the charcoal.
static func bench(sm: Dictionary) -> Array:
	return [[at(sm, 0.1, 2.0), at(sm, 1.0, 2.0)], [at(sm, 1.0, -0.9), at(sm, 1.0, -2.0)], [at(sm, -0.6, 2.5), at(sm, -1.0, 3.0)]]


## The furnace, bellows, anvil and stores, as entities still to be added; each
## carries "smithy": the band's id, so nobody walks off with them.
static func things(sm: Dictionary, sid: String) -> Array:
	var fire_at := at(sm, 1.0, -float(FURNACE))
	var fire := Fires.make_fire(fire_at)
	fire["ash"] = 0.3
	fire["furnace"] = {"st": Quality.make_stack("furnace_lining"), "tuyere": Quality.make_stack("tuyere"),
		"shaft": {"st": Quality.make_stack("furnace_shaft"), "charge": [], "pool": 0.0, "pool_q": 50.0, "cakes": 0, "cake_q": 50.0,
			"t": float(Smelting.cfg()["ambient_c"])}}
	var blow_at := at(sm, 2.0, -float(FURNACE))
	var r := Vector3(sm["r"])
	var basket := Quality.make_stack("storage_basket")
	basket["contents"][0] = Quality.make_stack("charcoal", 40)
	var out: Array = [fire,
		{"type": PotBellows.TYPE, "pos": blow_at, "yaw": atan2(fire_at.x - blow_at.x, fire_at.z - blow_at.z), "stack": Quality.make_stack("pot_bellows"), "by": 0, "lit": false},
		{"type": Anvils.TYPE, "pos": at(sm, 1.0, 2.0), "yaw": atan2(r.x, r.z), "stack": Quality.make_stack("stone_anvil"), "by": 0},
		{"type": "storage", "pos": at(sm, -1.0, 3.0), "item": basket, "by": 0}]
	for e in out:
		e["smithy"] = sid
	return out


# --- finding room and building ---------------------------------------------------

## The best free ground for band camp `s`'s smithy, or {}: to either side of
## the fire (the lean-tos stand before and behind it), nearest and flattest first.
static func find_place(a: GameAuthority, s: Dictionary) -> Dictionary:
	var g: Vector3 = s["pos"]
	var fwd: Vector3i = s["fwd"]
	var fire := Vector3i(floori(g.x), floori(g.y + 0.5), floori(g.z))
	var best := {}
	var least := INF
	for dist in [6, 7, 8, 11, 12]:   # the last two past the lean-tos a grown band adds
		for shift in [0, 2, -2]:
			for sign in [1, -1]:
				var f := Vector3i(-fwd.z, 0, fwd.x) * int(sign)
				var sm := {"o": fire + f * int(dist) + fwd * int(shift), "r": fwd, "f": f}
				var rough := _rough(a, sm)
				if rough + float(dist) * 0.5 < least:
					least = rough + float(dist) * 0.5
					best = sm
	return best


## How far the ground at `sm` is from flat, in blocks summed over it, or INF
## where it can't stand: land not made yet, more than a block of slope, water,
## trees, or anything a player has built or set down.
static func _rough(a: GameAuthority, sm: Dictionary) -> float:
	var w := a.world
	var sum := 0.0
	for fb in floor_blocks(sm):
		var b: Vector3i = fb[0]
		if not w.in_bounds_block(b.x, b.y, b.z) or not w.filled.has(Vector2i(b.x >> 4, b.z >> 4)):
			return INF
		var y := w.surface_block_y(b.x, b.z)
		var top := y + (0.5 if w.is_half_block(b.x, y, b.z) else 1.0)
		var off := absf(top - float(b.y))
		if off > 1.0 or not _is_ground(w, Vector3i(b.x, y, b.z)):
			return INF
		for up in range(y + 1, b.y + 5):
			if VoxelDefs.is_shape(w.get_block(b.x, up, b.z)):
				return INF
		sum += off
		var c := Vector3(b) + Vector3(0.5, 0.0, 0.5)
		if Animals._wet_for_land(a, Vector3(c.x, top + 0.1, c.z)) or not PlacedThings.is_free(a, Vector3(c.x, top, c.z), 0.7):
			return INF
	for e in a.entities.within_xz(at(sm, 0.0, 1.0), 6.0, ["tree", "log", "stump", "boulder"]):
		var p: Vector3 = e["pos"]
		for fb in floor_blocks(sm):
			if Vector2(p.x - float(fb[0].x) - 0.5, p.z - float(fb[0].z) - 0.5).length() < float(Smithies.cfg().get("tree_clear_m", 1.6)):
				return INF
	return sum


static func _is_ground(w: VoxelWorld, b: Vector3i) -> bool:
	return BlockRegistry.type_name(w.ground_block(b.x, b.y, b.z)) in (Smithies.cfg().get("ground", []) as Array)


## The band puts the smithy up at `sm`: the ground levelled, the floor bare
## earth, the shed and everything in it (host). Plants on the spot go.
static func build(a: GameAuthority, s: Dictionary, sm: Dictionary) -> void:
	var w := a.world
	var earth := BlockRegistry.state_of("dirt")
	for fb in floor_blocks(sm):
		var b: Vector3i = fb[0]
		var turf := w.ground_block(b.x, w.surface_block_y(b.x, b.z), b.z)
		for up in 5:
			if w.get_block(b.x, b.y + up, b.z) != VoxelDefs.AIR:
				w.set_block(b.x, b.y + up, b.z, VoxelDefs.AIR)
		var under := earth if fb[1] else turf
		if fb[1] or w.is_half_block(b.x, b.y - 1, b.z) or w.get_block(b.x, b.y - 1, b.z) == VoxelDefs.AIR:
			if not fb[1] and w.get_block(b.x, b.y - 2, b.z) != VoxelDefs.AIR and w.is_half_block(b.x, b.y - 2, b.z):
				w.set_block(b.x, b.y - 2, b.z, earth)
			w.set_block(b.x, b.y - 1, b.z, under)
		for e in a.entities.within_xz(Vector3(b) + Vector3(0.5, 0.0, 0.5), 0.75, ["plant"]):
			a.entities.remove(int(e["id"]))
	put_back(a, sm)
	for e in things(sm, str(s["id"])):
		a.entities.add(e)


## Every piece of the shed that is missing, where nothing else stands, put
## back. Returns how many.
static func put_back(a: GameAuthority, sm: Dictionary) -> int:
	var w := a.world
	var kinds: Dictionary = Camps.cfg().get("lean_to_pieces", {})
	var n := 0
	for piece in pieces(sm):
		var b: Vector3i = piece[0]
		if not w.in_bounds_block(b.x, b.y, b.z) or not w.filled.has(Vector2i(b.x >> 4, b.z >> 4)) or w.get_block(b.x, b.y, b.z) != VoxelDefs.AIR:
			continue
		w.set_block(b.x, b.y, b.z, int(piece[2]))
		w.set_block_data(b, Shapes.DATA_KEY, Camps._loot(kinds[str(piece[1])]), 0.0)
		n += 1
	return n


## Would a lean-to at `p` run into the band's smithy, in use or standing empty?
static func near(rec: Dictionary, p: Vector3) -> bool:
	for k in ["smithy", "old_smithy"]:
		if rec.has(k):
			var c := at(rec[k], 0.0, 1.0)
			if Vector2(c.x - p.x, c.z - p.z).length() < 8.0:
				return true
	return false


static func is_piece(sm: Dictionary, blocks: Array) -> bool:
	for piece in pieces(sm):
		if piece[0] in blocks:
			return true
	return false
