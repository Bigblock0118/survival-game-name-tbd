class_name ItemPick
extends RefCounted
## The box an item lying on the ground is aimed at by, the size and turn of
## its ground model as EntityViews draws it (asked for by Kyle, 2026-12-23:
## "the hit box to pick up some items are very weird and hard to find").
## Before, every loose item was a 0.3 m box round where it lay, whatever was
## drawn there: a thatch bundle's ends, most of a woven mat and a torch drawn
## from one end out could not be aimed at, so the look line went through
## them to the ground.
##
## A model's bounds as laid on the ground (turned 0, its GroundLook size and
## lie) are measured by tools/ground/write_ground_spots.gd into the "boxes"
## of data/ground_spots.json, for every item whose model reaches out of the
## smallest box (MIN); the smoke test fails while the table is out of date.
## A loose item's box turns with it (by its id, GroundLook.turn); a pile set
## down on spots (GroundSpots) is its spots, any model end lying past them,
## and the pile's height as heaped (GroundSpots.pile_layers).
## Used by EntityManager.raycast and aabb_of (the host's reach check) and the
## player's highlight, so what is aimed at, what is reached and what is drawn
## agree.

## The smallest box an item is aimed at by: small things stay easy to hit.
const MIN := Vector3(0.3, 0.25, 0.3)
## A pile's box never sits less than this inside the edge of its spots.
const SPOT_INSET := 0.05
const REACH_META := "survival_item_pick_reach"


## The bounds of item `item_id`'s ground model as it lies turned 0 at the
## origin, at least MIN round its middle.
static func model_box(item_id: String) -> AABB:
	var raw := measured(item_id)
	var c := raw.get_center()
	var s := Vector3(maxf(raw.size.x, MIN.x), maxf(raw.size.y, MIN.y), maxf(raw.size.z, MIN.z))
	var y0 := minf(raw.position.y, 0.0)
	return AABB(Vector3(c.x - s.x * 0.5, y0, c.z - s.z * 0.5), Vector3(s.x, maxf(s.y, raw.end.y - y0), s.z))


## The measured bounds of item `item_id`'s ground model turned 0 (the
## table's), or the MIN box round the origin when it lies inside that.
static func measured(item_id: String) -> AABB:
	return _box_in(table(), item_id)


## The measured boxes of data/ground_spots.json: item id -> [x, y, z, size x, y, z].
static func table() -> Dictionary:
	return GroundSpots.config().get("boxes", {})


static func _box_in(boxes: Dictionary, item_id: String) -> AABB:
	var b = boxes.get(item_id, null)
	if b is Array and (b as Array).size() == 6:
		return AABB(Vector3(float(b[0]), float(b[1]), float(b[2])), Vector3(float(b[3]), float(b[4]), float(b[5])))
	return AABB(Vector3(-MIN.x * 0.5, 0.0, -MIN.z * 0.5), MIN)


## True when item `item_id`'s model is longer across x than z turned 0, so a
## pile of it is turned a quarter to lie along its spots (EntityViews._long_on_x).
static func long_on_x(item_id: String) -> bool:
	var b := measured(item_id)
	return b.size.x > b.size.z + 0.001


## [where the box stands (turn and place), the box in that frame] for item
## entity `e`.
static func pick(e: Dictionary) -> Array:
	var p: Vector3 = e["pos"]
	var item := str(e.get("item", ""))
	var spot := bool(e.get("spot", false))
	if not spot and int(e.get("count", 1)) <= 1:
		return [Transform3D(Basis(Vector3.UP, GroundLook.turn(int(e.get("id", 0)))), p), model_box(item)]
	# A pile, set down on its spots or dropped loose: the spots it is heaped
	# on, any model end lying past them and the pile's height.
	var area := GroundSpots.extent(e)
	var ex := area * 0.5 - Vector2(SPOT_INSET, SPOT_INSET)
	var box := AABB(Vector3(-ex.x, 0.0, -ex.y), Vector3(2.0 * ex.x, MIN.y, 2.0 * ex.y))
	var yaw := GroundLook.turn(int(e.get("id", 0)))
	if spot:
		yaw = float(e.get("yaw", 0.0)) + (PI * 0.5 if long_on_x(item) else 0.0)
	var one: AABB = Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO) * measured(item)
	var layers := GroundSpots.pile_layers(one.size, area, int(e.get("count", 1)))
	var rise := maxf(one.size.y, 0.01) * GroundSpots.PILE_RISE * float(layers - 1)
	one.size.y += rise
	return [Transform3D(Basis(), p), box.merge(one)]


## How far from where it lies an item whose model is `raw` (measured) can
## reach with its box: alone, on its spots (`spots`), heaped (`heap`).
static func reach(raw: AABB, spots: bool, heap: bool) -> float:
	var far := Vector3(maxf(-raw.position.x, raw.end.x), raw.end.y, maxf(-raw.position.z, raw.end.z))
	if heap:
		far.y += raw.size.y * GroundSpots.PILE_RISE * float(GroundSpots.PILE_LAYERS)
	return far.length() + 0.25 + (0.75 if spots else 0.0)   # MIN round its middle; its spots


## The furthest any item's box reaches from where it lies (every box in the
## table, set down on its spots, heaped when it stacks), worked out once.
static func max_reach() -> float:
	if not Engine.has_meta(REACH_META):
		var most := reach(measured(""), true, true)
		var boxes := table()
		for id in boxes:
			most = maxf(most, reach(_box_in(boxes, str(id)), true, Inventory.stack_limit(str(id)) > 1))
		Engine.set_meta(REACH_META, most)
	return float(Engine.get_meta(REACH_META))


## The world box round item entity `e`'s pick box (reach, buckets).
static func aabb(e: Dictionary) -> AABB:
	var pk := pick(e)
	return (pk[0] as Transform3D) * (pk[1] as AABB)


## Where a ray from `origin` along `dir` (a unit vector) first meets item
## entity `e`'s box, or null (also when it starts inside it, as other
## entities do). `boxes` is table(), fetched once for many items.
static func ray_hit(e: Dictionary, origin: Vector3, dir: Vector3, boxes: Dictionary = {}) -> Variant:
	# A ray passing well clear of where it lies is turned away first: the look
	# line is tested against every item near the player every frame.
	var v: Vector3 = (e["pos"] as Vector3) - origin
	var along := v.dot(dir)
	var off2 := v.length_squared() - along * along
	var most := max_reach()
	if along < -most or off2 > most * most:
		return null
	var r := reach(_box_in(boxes if not boxes.is_empty() else table(), str(e.get("item", ""))),
		bool(e.get("spot", false)) or int(e.get("count", 1)) > 1, int(e.get("count", 1)) > 1)
	if along < -r or off2 > r * r:
		return null
	var pk := pick(e)
	var xf: Transform3D = pk[0]
	var box: AABB = pk[1]
	var inv := xf.affine_inverse()
	var lo := inv * origin
	if box.has_point(lo):
		return null
	var hit = box.intersects_ray(lo, inv.basis * dir)
	if hit == null:
		return null
	return xf * (hit as Vector3)


## The 8 corners of item entity `e`'s box in the world, indexed by bits
## x (1), y (2), z (4), for the highlight.
static func corners(e: Dictionary, grow := 0.0) -> Array:
	var pk := pick(e)
	var xf: Transform3D = pk[0]
	var b: AABB = (pk[1] as AABB).grow(grow)
	var out := []
	for i in 8:
		out.append(xf * (b.position + Vector3(b.size.x * (i & 1), b.size.y * ((i >> 1) & 1), b.size.z * ((i >> 2) & 1))))
	return out
