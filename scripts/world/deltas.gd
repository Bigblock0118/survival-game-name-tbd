class_name Deltas
extends RefCounted
## River mouths as deltas (picked by Kyle, 2026-12-28: "River mouths: wide,
## muddy deltas with reeds, birds and lots of fish"). Where a basin's big
## river runs into the sea (Basins._add_outflow), low mudflats spread round
## its mouth, a wade deep or less, that the low tide bares; the river splits
## and two side channels run out across them. Reeds, cattails and rushes
## stand on the mud and in its shallowest water, ducks and geese gather
## there, and fish are thicker than along the open shore.
##
## A delta is a Vector4(x, z, radius, 0) kept on the river's channel
## ("delta"), from the seed alone. Workers read them from the channels the
## main thread laid (`near`); everything here is static.

const R_LO := 90.0          # a delta reaches this far round the mouth, and further...
const R_PER_HW := 6.0       # ...by this for every metre of the river's half width
const WOBBLE := 16.0        # its edge wanders this far in and out
const FULL := 0.55          # out to this share of its radius it is all flats
const MUDDY := 0.15         # from this share on there is no rock shelf, cliff or reef
const MOST_DEEP := 1.5      # the flats lie this deep at most at high water
const BRANCH_HW := 0.45     # a side channel's half width, as a share of the river's
const BRANCH_DEEP := 1.8
const BRANCH_TURN := 0.75   # radians a side channel turns away from the river


## Mark the delta of river `ri` of basin layout `bas` (it runs into the sea)
## and lay the side channels that split off where the river comes down to the
## sea's level and run out across the flats.
static func add(gen: WorldGenerator, bas: Dictionary, ri: int, key: int) -> void:
	var s := gen.seed
	var ch: Dictionary = bas["chans"][ri]
	var pts: PackedVector2Array = ch["pts"]
	var hw: float = ch["hw"]
	var at := Basins._shore_index(pts, s)
	var fork := Basins._sea_flat_index(pts, s)
	var m := pts[at]
	var r := R_LO + hw * R_PER_HW
	ch["delta"] = Vector4(m.x, m.y, r, 0.0)
	var out := (pts[pts.size() - 1] - pts[fork]).normalized()
	for side in [-1.0, 1.0]:
		var turn: float = side * BRANCH_TURN * (0.8 + 0.5 * WorldGenerator.hash3(key, 7 + int(side), 0, s))
		var end := m + out.rotated(turn) * r * 0.85
		if Basins.sea_dist_at(end.x, end.y, s) > -30.0:
			end = m + out.rotated(turn * 0.55) * r * 0.95   # the shore bends round that way: keep closer to the river
			if Basins.sea_dist_at(end.x, end.y, s) > -30.0:
				continue
		var bp := Basins._path(gen, [pts[fork], pts[fork].lerp(end, 0.4) + out * 10.0, end], 9.0, key + int(side))
		var lev := PackedInt32Array()
		lev.resize(bp.size())
		lev.fill(Basins.SEA_LEVEL)
		var bi := Basins._add(bas, Basins.RIVER, (key * 5 + int(side) + 2) & 0xFFFFF, bp, lev, hw * BRANCH_HW, hw * BRANCH_HW + 14.0, BRANCH_DEEP, ri, fork)
		(bas["chans"][bi] as Dictionary)["branch"] = true


## The deltas among these channels.
static func of(chans: Array) -> PackedVector4Array:
	var out := PackedVector4Array()
	for ch in chans:
		if (ch as Dictionary).has("delta"):
			out.append(ch["delta"])
	return out


## The deltas that can reach rect.
static func near(chans: Array, rect: Rect2) -> PackedVector4Array:
	var out := PackedVector4Array()
	for d in of(chans):
		if rect.grow(d.z + WOBBLE).has_point(Vector2(d.x, d.y)):
			out.append(d)
	return out


## How much (x, z) lies in a delta: 1 round the mouth, falling to 0 at the
## edge, which wanders.
static func share(deltas: PackedVector4Array, x: float, z: float) -> float:
	var best := 0.0
	for d in deltas:
		var off := Vector2(x - d.x, z - d.y)
		var a := off.angle()
		var edge := d.z + WOBBLE * (0.6 * sin(3.0 * a + d.x * 0.1) + 0.4 * sin(7.0 * a + d.y * 0.1))
		best = maxf(best, 1.0 - smoothstep(edge * FULL, edge, off.length()))
	return best


## `share` at a place in the world, for the game's rules (main thread; 0 where
## the land isn't laid out yet, so asking never makes any).
static func at(world: VoxelWorld, x: float, z: float) -> float:
	return 0.0 if world == null or world.gen == null else at_gen(world.gen, x, z)


## The same for a generator (workers too).
static func at_gen(gen: WorldGenerator, x: float, z: float) -> float:
	return share(of(gen._net_chan.get(Vector2i(floori(x / WorldGenerator.REGION), floori(z / WorldGenerator.REGION)), [])), x, z)


## How many times more fish bite or swim into a trap here (`fish_mult` in
## data/animals.json "deltas", at the mouth; 1 outside a delta).
static func fish_mult(world: VoxelWorld, pos: Vector3) -> float:
	return lerpf(1.0, float(GameData.animals_cfg("deltas").get("fish_mult", 1.0)), at(world, pos.x, pos.z))


## How many times more of a species gather near a player here: the birds in
## "birds" by bird_mult, fish and other water animals by fish_mult.
static func gather_mult(world: VoxelWorld, species: String, pos: Vector3) -> float:
	var c := GameData.animals_cfg("deltas")
	var most := 1.0
	if (c.get("birds", []) as Array).has(species):
		most = float(c.get("bird_mult", 1.0))
	elif WildStocks.group_of(species).contains("fish"):
		most = float(c.get("fish_mult", 1.0))
	return 1.0 if most == 1.0 else lerpf(1.0, most, at(world, pos.x, pos.z))


## `odds` ({species: chance}) with the delta's fish at `pos`.
static func odds(world: VoxelWorld, list: Dictionary, pos: Vector3) -> Dictionary:
	var m := fish_mult(world, pos)
	if m == 1.0:
		return list
	var out := list.duplicate()
	for sp in out:
		if WildStocks.group_of(str(sp)).contains("fish"):
			out[sp] = float(out[sp]) * m
	return out
