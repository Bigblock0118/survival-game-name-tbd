class_name EntityManager
extends Node
## Server-side entity state: plain dictionaries with stable integer ids.
## Views listen to the signals; nothing visual lives here.

signal entity_added(id: int, animate: bool)
signal entity_removed(id: int)
signal entity_changed(id: int)
signal entities_reset()
## A load changed only the entities that differ from the save (GeneratedEntities.from_save):
## each of those sent its own added, changed or removed signal first.
signal entities_reloaded()
## Generated entities of a region just made (world generation phase 2): views
## show them; the co-op host doesn't send them (every peer makes the same).
signal generated_added(ids: Array)
## Generated entities nobody changed, of a region far from every player, let
## go to give memory back (FarEntities): views drop them like removed ones,
## but they aren't gone (a save doesn't list them, the co-op host doesn't
## tell clients) and come back through `generated_added`.
signal generated_unloaded(ids: Array)

const BUCKET := 8.0

## A wild plant's box (plant_aabb): half its width and its height, at least
## and at most.
const PLANT_MIN_R := 0.15
const PLANT_MAX_R := 0.4
const PLANT_MIN_H := 0.25
const PLANT_MAX_H := 0.7
## A plant or a walking person further than this to the side of the look line
## isn't met by it (raycast).
const PLANT_BROAD_M := 0.75
const PERSON_BROAD_M := 40.0
## How far behind where the look line enters a plant's box something else
## still wins the aim over the plant (raycast).
const PLANT_SOFT_M := 0.9
const HOT_PAD_M := 0.025   # metal being forged is aimed at this much past its edges: a rod is thin (raycast)

var entities := {}       # id -> Dictionary (has "id" and "type")
var next_id := 1
var clock: GameClock     # set by the authority: a plant's stage, where a walking person is (aim_box)
var world: VoxelWorld    # and the water over seaweed
var _buckets := {}       # Vector2i -> Array of ids
var _solid := {}         # tree or stump id -> its AimShapes.solid boxes, worked out when someone is near
var _plant_fit := {}     # plant id -> its aim_box this game hour
var _plant_fit_hour := -1
var _keys := {}          # id -> Array of bucket keys
## Items again on their own (FloatingItems looks only at items, among the
## thousands of trees and plants around a player).
var _item_buckets := {}  # Vector2i -> Array of item ids
var _item_keys := {}     # item id -> Array of bucket keys
## Every entity type is indexed (`typed`, `of_type`), so a step that wants
## one type (fires every game minute, lights, beehives) doesn't scan the
## ~28,000 trees, plants and items of a 1024 m map.
var _typed := {}         # type -> {id: true}
var _made := {}          # type -> {id: true}: the ones the generator didn't make (made_ids)
## Counts entities added or removed (any type). It goes up all the time while
## new land's entities join, so a cache of a few types keys on
## `type_version` instead.
var adds_removes := 0
## Chunk columns (GeneratedEntities.column_of) whose generated entities were
## changed, moved or removed through this manager, so a quick save compares
## only those with the seed's copies (GeneratedEntities.to_save).
var gen_touched := {}
## type -> how often an entity of that type was added, removed or replaced by
## a co-op update (only ever goes up, also across `replace_all`), so a cache
## of a few types (power networks, wild fires) is worked out again only when
## one of them changes (the efficiency audit, Block, question 1600).
var _type_ver := {}
var _typed_cache := {}   # type -> [type version, Array in id order] (typed_shared)
## Bucket -> how often an entity was added to or removed from it (only ever
## goes up, also across `replace_all`; `moved` leaves it alone), so a cache
## of what lies in a square is kept until something there changes
## (`square_version`; the curing pass, Gathering.cure_cell).
var _bucket_ver := {}


func add(data: Dictionary, animate := false) -> int:
	var id := next_id
	next_id += 1
	data["id"] = id
	entities[id] = data
	_bucket_add(id)
	_index_add(data)
	entity_added.emit(id, animate)
	return id


func remove(id: int) -> void:
	if not entities.has(id):
		return
	var gone: Dictionary = entities[id]
	if gone.has("pulls") or gone.has("ox"):
		Draft.on_removed(self, gone)   # an ox or its load: the other is let loose
	_touch(id)
	_bucket_remove(id)
	(_typed.get(entities[id]["type"], {}) as Dictionary).erase(id)
	(_made.get(entities[id]["type"], {}) as Dictionary).erase(id)
	bump_type(entities[id]["type"])
	entities.erase(id)
	adds_removes += 1
	entity_removed.emit(id)


func changed(id: int) -> void:
	if entities.has(id):
		_touch(id)
		_bucket_remove(id)
		_bucket_add(id)
		entity_changed.emit(id)


## An animal moved: re-bucket it without rebuilding its view (views read
## animal positions every frame). Animals only: it doesn't change
## `square_version`, which would otherwise go up wherever animals walk.
func moved(id: int) -> void:
	if entities.has(id):
		_touch(id)
		_bucket_remove(id, false)
		_bucket_add(id, false)


## Co-op client (NetSync): add or update an entity under the host's id. An
## existing dictionary is updated in place, so views holding it stay valid.
func put(data: Dictionary) -> void:
	var id := int(data["id"])
	if entities.has(id):
		var e: Dictionary = entities[id]
		var was: String = e["type"]
		bump_type(was)   # a co-op update can turn or link a piece (a belt)
		e.clear()
		e.merge(data)
		if was != e["type"]:
			(_typed.get(was, {}) as Dictionary).erase(id)
			(_made.get(was, {}) as Dictionary).erase(id)
			_index_add(e)
		changed(id)
		return
	entities[id] = data
	if id < GeneratedEntities.GEN_BASE:
		next_id = maxi(next_id, id + 1)
	_bucket_add(id)
	_index_add(data)
	entity_added.emit(id, false)


## Add a region's generated entities (copies, ids kept) in one go.
func add_generated(list: Array) -> void:
	var ids: Array = []
	for e in list:
		var d: Dictionary = e
		var id := int(d["id"])
		if entities.has(id):
			continue
		entities[id] = d
		_bucket_add(id)
		_index_add(d)
		ids.append(id)
	if not ids.is_empty():
		generated_added.emit(ids)


## Let go of generated entities as the seed made them (FarEntities): like
## `remove`, but quietly (`generated_unloaded`) and not counted as touched.
func unload_generated(ids: Array) -> void:
	if ids.is_empty():
		return
	for id in ids:
		var e = entities.get(id)
		if e == null:
			continue
		_bucket_remove(id)
		(_typed.get(e["type"], {}) as Dictionary).erase(id)
		bump_type(e["type"])
		entities.erase(id)
		adds_removes += 1
	generated_unloaded.emit(ids)


func get_entity(id: int) -> Dictionary:
	return entities.get(id, {})


## Ids of every entity of a type, unsorted (cheaper than `typed` when the
## order doesn't matter). Read only.
func ids_of_type(t: String) -> Array:
	return (_typed.get(t, {}) as Dictionary).keys()


## Entities of a type, in id order (same as `typed`).
func of_type(t: String) -> Array:
	return typed(t)


func replace_all(list: Array, p_next_id: int) -> void:
	for key in _buckets:   # emptied squares change too (square_version)
		_bucket_ver[key] = int(_bucket_ver.get(key, 0)) + 1
	entities.clear()
	_buckets.clear()
	_solid.clear()
	_plant_fit.clear()
	_keys.clear()
	_item_buckets.clear()
	_item_keys.clear()
	_typed.clear()
	_made.clear()
	_typed_cache.clear()   # a type with none left keeps its version
	gen_touched.clear()
	adds_removes += 1
	next_id = p_next_id
	for e in list:
		var d: Dictionary = (e as Dictionary).duplicate(true)
		entities[int(d["id"])] = d
		if int(d["id"]) < GeneratedEntities.GEN_BASE:
			next_id = maxi(next_id, int(d["id"]) + 1)
		_bucket_add(int(d["id"]))
		_index_add(d)
	entities_reset.emit()


func _touch(id: int) -> void:
	if id >= GeneratedEntities.GEN_BASE:
		gen_touched[GeneratedEntities.column_of(id)] = true


## Ids of every entity the world generator didn't make, any type.
func all_made_ids() -> Array:
	var out: Array = []
	for t in _made:
		out.append_array((_made[t] as Dictionary).keys())
	return out


## Mark a type changed for `type_version`, for a change that is no add or
## remove (a belt joining two pulleys joins their networks).
func bump_type(t: String) -> void:
	_type_ver[t] = int(_type_ver.get(t, 0)) + 1


## A number that changes whenever an entity of one of `types` is added,
## removed or replaced by a co-op update (or `bump_type` is called).
func type_version(types: Array) -> int:
	var v := 0
	for t in types:
		v += int(_type_ver.get(t, 0))
	return v


func _index_add(e: Dictionary) -> void:
	adds_removes += 1
	bump_type(e["type"])
	if not _typed.has(e["type"]):
		_typed[e["type"]] = {}
	_typed[e["type"]][int(e["id"])] = true
	if int(e["id"]) < GeneratedEntities.GEN_BASE:
		if not _made.has(e["type"]):
			_made[e["type"]] = {}
		_made[e["type"]][int(e["id"])] = true


## Ids of the entities of a type that the world generator didn't make
## (placed, dropped, grown or born while playing), in no order: a few among
## a map's tens of thousands of plants and trees.
func made_ids(t: String) -> Array:
	return (_made.get(t, {}) as Dictionary).keys()


## `typed(t)` kept until an entity of that type is added, removed or changes
## type (`type_version`), for scans many times a frame (animals: herds, wolf
## packs, alarms, spawning; the efficiency audit, 2026-12-21: `typed` sorted
## and copied every animal at each call). Shared: read it, never change it.
## Entities removed while it is iterated stay in it until the loop ends.
func typed_shared(t: String) -> Array:
	var v := int(_type_ver.get(t, 0))
	var c = _typed_cache.get(t)
	if c != null and int(c[0]) == v:
		return c[1]
	var arr := typed(t)
	_typed_cache[t] = [v, arr]
	return arr


func typed(t: String) -> Array:
	var ids: Array = (_typed.get(t, {}) as Dictionary).keys()
	ids.sort()
	var out := []
	for id in ids:
		out.append(entities[id])
	return out


func to_save() -> Dictionary:
	var ids := entities.keys()
	ids.sort()
	var list := []
	for id in ids:
		list.append(entities[id])
	return {"list": list, "next_id": next_id}


## The upright box round `e`: for buckets, reach and set-downs. What is aimed
## at and hit follows the drawn shape instead (AimShapes, raycast).
static func aabb_of(e: Dictionary) -> AABB:
	var p: Vector3 = e["pos"]
	var turned := AimShapes.placed(e)
	if not turned.is_empty():
		return (turned[0] as Transform3D) * (turned[1] as AABB)
	match e["type"]:
		"tree", "stump":
			var r: float = e["radius"]
			return AABB(p - Vector3(r, 0, r), Vector3(2 * r, float(e["height"]), 2 * r))
		"log":
			return TreeLogic.log_aabb(e)
		"item":
			return ItemPick.aabb(e)   # its ground model's size and turn, or its spots (Kyle, 2026-12-23)
		"workpiece":
			if HandWorkModels.handles(e):
				return HandWorkModels.aabb(e)   # a woven mat or a coil pot growing (questions 781, 782)
			if Smithing.shaped(e):
				return SmithModels.aabb(e)   # metal being forged (Smithing)
			if BuildSites.is_site(e):
				return BuildParts.aabb(e)   # a big thing going up piece by piece (question 109104)
			if HandMoves.applies(e):
				return HandMoveModels.aabb(e)   # worked place by place (question 109101)
			return WorkpieceModels.aabb(e)   # the shaped piece, or its stock as it lies
		"plant":
			return plant_aabb(e)
		"fire":
			if e.has("kiln"):
				return Kiln.aabb(e)   # an updraft kiln built round the pit
			if e.has("bloomery") and Bloomery.courses(e) >= 1:
				return Bloomery.aabb(e)   # a bloomery's clay shaft round the pit (Block, 2026-12-27)
			if e.has("forge") and Forge.courses(e) >= 1:
				return Forge.aabb(e)   # a forge hearth round the pit (question 99801)
			if Oven.stage(e) >= 1:
				return Oven.aabb(e)   # a clay oven over the pit (question 2213)
			return AABB(p - Vector3(0.47, 0, 0.47), Vector3(0.94, 0.33, 0.94))   # its ring of stones
		"woodpile":
			return AABB(p - Vector3(0.45, 0, 0.3), Vector3(0.9, Woodpiles.height(e) + (0.15 if Charcoal.has_cover(e) else 0.0), 0.6))
		"vessel":
			if str(GameData.item(str(e.get("stack", {}).get("item", ""))).get("vessel_look", "")) == "trough":
				return AABB(p - Vector3(0.5, 0, 0.21), Vector3(1.0, 0.32, 0.42))
			if SoakingJars.is_jar(e):
				return AABB(p - Vector3(0.22, 0, 0.22), Vector3(0.44, 0.48, 0.44))   # the soaking jar (question 3534 (b))
			return AABB(p - Vector3(0.22, 0, 0.22), Vector3(0.44, 0.3, 0.44))
		"rack":
			if FishFrames.is_frame(e):
				return FishFrameViews.aabb(e)
			return AABB(p - Vector3(0.5, 0, 0.2), Vector3(1.0, 1.0, 0.4))
		"storage":
			if Canoes.is_canoe(e):
				return Canoes.aabb(e)   # a dugout canoe along its heading
			if Carts.is_cart(e):
				return Carts.aabb(e)
			if Storage.rack_of(e) != "":
				var hs := RackModels.size_of(Storage.rack_of(e))
				var yaw := float(e.get("yaw", 0.0))
				var ex := absf(cos(yaw)) * hs.x + absf(sin(yaw)) * hs.z
				var ez := absf(sin(yaw)) * hs.x + absf(cos(yaw)) * hs.z
				return AABB(p - Vector3(ex, 0, ez), Vector3(2.0 * ex, hs.y, 2.0 * ez))
			var g := Storage.grid_of(e)
			var w := 0.3 + 0.07 * g.x
			return AABB(p - Vector3(w * 0.5, 0, w * 0.5), Vector3(w, 0.2 + 0.06 * g.y, w))
		"mortar":
			return AABB(p - Vector3(0.25, 0, 0.25), Vector3(0.5, 0.25, 0.5))
		"light":
			return AABB(p - Vector3(0.12, 0, 0.12), Vector3(0.24, 0.6 if Lights.is_torch(str(e["stack"]["item"])) else 0.12, 0.24))
		"animal":
			return Animals.aabb_of(e)
		"trap":
			return AABB(p - Vector3(0.25, 0, 0.25), Vector3(0.5, 0.3, 0.5))
		"carcass":
			var s := Animals.size_of(e)   # a young one's carcass is small
			var r := maxf(s.x, s.z) * 0.5
			return AABB(p - Vector3(r, 0, r), Vector3(2.0 * r, maxf(0.12, s.y * 0.5), 2.0 * r))
		"beehive":
			return AABB(p - Vector3(0.2, 0, 0.2), Vector3(0.4, 0.6, 0.4))
		_:
			if Systems.owns(str(e["type"])):
				return Systems.aabb_of(e)   # a registered system's box (mills, shafts, machines, the press)
	return AABB(p, Vector3.ONE * 0.1)


## A wild plant's box: about its full height across and tall, between a
## small item's (0.3 m) and the 0.8 by 0.7 m box every plant had before. The
## second Stone Age playtest (2026-12-24) found a yarrow's box far bigger than
## the yarrow, hiding a pot set down beside it and the fire pit next to it.
## The look line is tested against every plant near the player each frame, so
## the size is worked out once per species (from its height_m, the middle of a
## [min, max]) and kept in `_plant_box` (only a cache: losing it costs nothing).
static var _plant_box := {}


static func plant_aabb(e: Dictionary) -> AABB:
	var p: Vector3 = e["pos"]
	var sp := str(e.get("species", ""))
	var sz = _plant_box.get(sp)
	if sz == null:
		var hm = GameData.plant(sp).get("height_m", 0.6)
		var h := (float(hm[0]) + float(hm[1])) * 0.5 if hm is Array else float(hm)
		var r := clampf(h * 0.5, PLANT_MIN_R, PLANT_MAX_R)
		sz = Vector3(2.0 * r, clampf(h, PLANT_MIN_H, PLANT_MAX_H), 2.0 * r)
		var box = GameData.plant(sp).get("box_m")   # [across, tall]: a flat patch in the rock (ochre, pyrite)
		if box != null:
			sz = Vector3(float(box[0]), float(box[1]), float(box[0]))
		_plant_box[sp] = sz
	var v: Vector3 = sz
	if e.has("wall"):   # growing out from the side of a boulder
		return AABB(p + PlantPlacement.WALL_OUT[int(e["wall"])] * v.y * 0.5 - v * 0.5, v)
	return AABB(p - Vector3(v.x * 0.5, 0, v.z * 0.5), v)


## The box a plant or person is aimed at by now: a plant's by its stage
## (kept until the hour turns or it changes), lower where the tide has left
## it; a person's where they are on their walk. Others: their upright box.
func aim_box(e: Dictionary) -> AABB:
	if clock == null:
		return aabb_of(e)
	if e["type"] == "person":
		return Settlements.body_box(Settlements.pos_at(e, clock.hours))
	if e["type"] != "plant":
		return aabb_of(e)
	var hour := floori(clock.hours)
	if hour != _plant_fit_hour:
		_plant_fit_hour = hour
		_plant_fit.clear()
	var id := int(e.get("id", -1))
	if not _plant_fit.has(id):
		_plant_fit[id] = AimShapes.plant(e, clock.hours)
	var box: AABB = _plant_fit[id]
	return AimShapes.laid(box, Sea.plant_reach(world, e)) if Sea.tide_plant(e) else box


## Solid colliders (trunks, stumps, and registered systems' solid parts)
## near a position, for the mover.
func colliders_near(pos: Vector3) -> Array:
	var out := []
	var k := Vector2i(floori(pos.x / BUCKET), floori(pos.z / BUCKET))
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for id in _buckets.get(k + Vector2i(dx, dz), []):
				var e: Dictionary = entities[id]
				if e["type"] == "tree" or e["type"] == "stump":
					if not _solid.has(id):
						_solid[id] = AimShapes.solid(e)
					out.append_array(_solid[id])
				elif e["type"] == "fire" and e.has("kiln") and Kiln.stage(e) >= 1:
					out.append(aabb_of(e))   # an updraft kiln's brick walls
				elif e["type"] == "fire" and e.has("oven") and Oven.stage(e) >= 1:
					out.append(aabb_of(e))   # a clay oven's cob walls
				elif e["type"] == "fire" and e.has("bloomery") and Bloomery.courses(e) >= 1:
					out.append(aabb_of(e))   # a bloomery's clay shaft
				elif e["type"] == "fire" and e.has("forge") and Forge.courses(e) >= 1:
					out.append(aabb_of(e))   # a forge hearth
	Systems.add_colliders(self, pos, out)   # registered systems' solid parts (a rope bridge's deck)
	return out


## Nearest entity hit by a ray, or {}. A wild plant is soft: something else
## the ray meets within PLANT_SOFT_M behind where it enters the plant's box
## (a pot set down in the yarrow, the fire pit beside it) is aimed at instead
## (second Stone Age playtest, 2026-12-24).
## Metal being forged (Smithing) lies inside a fire's own box in its coals, and
## a long piece on an anvil beside the hearth pokes into it: it is aimed at
## whenever the look line meets it and only that fire is in front.
func raycast(origin: Vector3, dir: Vector3, max_dist: float) -> Dictionary:
	var best := {}
	var best_d := max_dist
	var plant := {}
	var plant_d := max_dist
	var hot := {}   # metal being forged, in a fire's box or poking into it
	var hot_d := max_dist
	var seen := {}
	var item_boxes := ItemPick.table()
	var k := Vector2i(floori(origin.x / BUCKET), floori(origin.z / BUCKET))
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for id in _buckets.get(k + Vector2i(dx, dz), []):
				if seen.has(id):
					continue
				seen[id] = true
				if entities[id]["type"] == "blood":
					continue   # blood drops (Wounds) are marks on the ground, never aimed at
				var hit = null
				if entities[id]["type"] == "log":
					hit = TreeLogic.log_ray_hit(entities[id], origin, dir)
				elif entities[id]["type"] == "item":
					hit = ItemPick.ray_hit(entities[id], origin, dir, item_boxes)   # turned with its model
				elif entities[id]["type"] == "plant" or entities[id]["type"] == "person":
					var e: Dictionary = entities[id]
					if not AimShapes._near_line(e["pos"], origin, dir, PLANT_BROAD_M if e["type"] == "plant" else PERSON_BROAD_M):
						continue
					var box := aim_box(e)
					if box.has_point(origin):
						continue
					if entities[id]["type"] == "workpiece" and Smithing.shaped(entities[id]):
						box = box.grow(HOT_PAD_M)
					hit = box.intersects_ray(origin, dir)
				else:
					hit = AimShapes.ray_hit(entities[id], origin, dir)
				if hit != null:
					var d: float = (hit as Vector3).distance_to(origin)
					if d < hot_d and entities[id]["type"] == "workpiece" and Smithing.shaped(entities[id]):
						hot_d = d
						hot = {"id": id, "distance": d, "position": hit}
					if entities[id]["type"] == "plant":
						if d < plant_d:
							plant_d = d
							plant = {"id": id, "distance": d, "position": hit}
					elif d < best_d:
						best_d = d
						best = {"id": id, "distance": d, "position": hit}
	if not hot.is_empty() and entities[best["id"]]["type"] == "fire" and aabb_of(entities[best["id"]]).intersects(aabb_of(entities[hot["id"]])):
		best = hot   # the metal in the coals, not the hearth round it
		best_d = hot_d
	if plant.is_empty():
		return best
	if best.is_empty() or best_d > plant_d + PLANT_SOFT_M:
		return plant
	return best


## Entities of type `t` whose position is within `radius` (horizontal and
## vertical) of `pos`, in id order. Any radius: it looks as many buckets out
## as the radius needs (before 2026-12-18 it looked only one bucket out, so a
## radius past BUCKET silently missed things; docs/design/near-checks.md).
## When few entities of the type exist at all (NEAR_FEW_TYPED), it checks
## those instead of every entity in the buckets: a woodpile search beside each
## of 300 grass-fire spots read every fire in the buckets (~17 us a call).
const NEAR_FEW_TYPED := 32


func near(pos: Vector3, radius: float, t: String) -> Array:
	var seen := {}
	var of_t: Dictionary = _typed.get(t, {})
	if of_t.size() <= NEAR_FEW_TYPED:
		for id in of_t:
			if (entities[id]["pos"] as Vector3).distance_to(pos) <= radius:
				seen[id] = true
		var few := seen.keys()
		few.sort()
		var fout := []
		for id in few:
			fout.append(entities[id])
		return fout
	var r := maxi(1, ceili(radius / BUCKET))
	var k := Vector2i(floori(pos.x / BUCKET), floori(pos.z / BUCKET))
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			for id in _buckets.get(k + Vector2i(dx, dz), []):
				if seen.has(id):
					continue
				var e: Dictionary = entities[id]
				if e["type"] == t and (e["pos"] as Vector3).distance_to(pos) <= radius:
					seen[id] = true
	var ids := seen.keys()
	ids.sort()
	var out := []
	for id in ids:
		out.append(entities[id])
	return out


## Entities of the given types within `radius` metres of `pos` measured
## across the ground (any height), in id order. Any radius (Maps).
func within_xz(pos: Vector3, radius: float, types: Array) -> Array:
	var ids := {}
	var r := ceili(radius / BUCKET)
	var k := Vector2i(floori(pos.x / BUCKET), floori(pos.z / BUCKET))
	var p2 := Vector2(pos.x, pos.z)
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			for id in _buckets.get(k + Vector2i(dx, dz), []):
				var e: Dictionary = entities[id]
				if types.has(e["type"]) and not ids.has(id):
					var ep: Vector3 = e["pos"]
					if Vector2(ep.x, ep.z).distance_to(p2) <= radius:
						ids[id] = true
	var keys := ids.keys()
	keys.sort()
	var out := []
	for id in keys:
		out.append(entities[id])
	return out


## Ids of entities whose position lies in the square from `corner` (x, z)
## `size` metres across, in id order (ActiveArea steps the world by cells).
func ids_in_square(corner: Vector2, size: float) -> Array:
	var ids := {}
	var b0 := Vector2i(floori(corner.x / BUCKET), floori(corner.y / BUCKET))
	var b1 := Vector2i(floori((corner.x + size) / BUCKET), floori((corner.y + size) / BUCKET))
	for bz in range(b0.y, b1.y + 1):
		for bx in range(b0.x, b1.x + 1):
			for id in _buckets.get(Vector2i(bx, bz), []):
				var p: Vector3 = entities[id]["pos"]
				if p.x >= corner.x and p.x < corner.x + size and p.z >= corner.y and p.z < corner.y + size:
					ids[id] = true
	var out := ids.keys()
	out.sort()
	return out


## Ids of items (type "item") whose position lies in the square from
## `corner` (x, z) `size` metres across, in id order: `ids_in_square` for
## items alone.
func item_ids_in_square(corner: Vector2, size: float) -> Array:
	var ids := {}
	var b0 := Vector2i(floori(corner.x / BUCKET), floori(corner.y / BUCKET))
	var b1 := Vector2i(floori((corner.x + size) / BUCKET), floori((corner.y + size) / BUCKET))
	for bz in range(b0.y, b1.y + 1):
		for bx in range(b0.x, b1.x + 1):
			for id in _item_buckets.get(Vector2i(bx, bz), []):
				var p: Vector3 = entities[id]["pos"]
				if p.x >= corner.x and p.x < corner.x + size and p.z >= corner.y and p.z < corner.y + size:
					ids[id] = true
	var out := ids.keys()
	out.sort()
	return out


## A number that goes up whenever an entity in the square from `corner`
## (x, z) `size` metres across (as `ids_in_square` reads it) is added,
## removed or changed, but not when an animal `moved`.
func square_version(corner: Vector2, size: float) -> int:
	var v := 0
	for bz in range(floori(corner.y / BUCKET), floori((corner.y + size) / BUCKET) + 1):
		for bx in range(floori(corner.x / BUCKET), floori((corner.x + size) / BUCKET) + 1):
			v += int(_bucket_ver.get(Vector2i(bx, bz), 0))
	return v


## Ids of items within `radius` of `pos`, each once (an item whose box
## crosses a bucket edge is in both buckets).
func items_near(pos: Vector3, radius: float) -> Array:
	var out := []
	var seen := {}
	var k := Vector2i(floori(pos.x / BUCKET), floori(pos.z / BUCKET))
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for id in _buckets.get(k + Vector2i(dx, dz), []):
				var e: Dictionary = entities[id]
				if e["type"] == "item" and not seen.has(id) and (e["pos"] as Vector3).distance_to(pos) <= radius:
					seen[id] = true
					out.append(id)
	return out


func _bucket_add(id: int, bump := true) -> void:
	_solid.erase(id)
	_plant_fit.erase(id)
	var box := aabb_of(entities[id])
	var keys := []
	for bz in range(floori(box.position.z / BUCKET), floori(box.end.z / BUCKET) + 1):
		for bx in range(floori(box.position.x / BUCKET), floori(box.end.x / BUCKET) + 1):
			var key := Vector2i(bx, bz)
			if not _buckets.has(key):
				_buckets[key] = []
			_buckets[key].append(id)
			keys.append(key)
			if bump:
				_bucket_ver[key] = int(_bucket_ver.get(key, 0)) + 1
	_keys[id] = keys
	if entities[id]["type"] == "item":
		for key in keys:
			if not _item_buckets.has(key):
				_item_buckets[key] = []
			_item_buckets[key].append(id)
		_item_keys[id] = keys


## A bucket left empty is forgotten (read with `get(key, [])`): far regions
## letting their entities go left about 4 MB of empty lists per 1,000 blocks
## of a trip (question 91008). Its version stays, so `square_version` still
## moves.
func _bucket_remove(id: int, bump := true) -> void:
	_solid.erase(id)
	_plant_fit.erase(id)
	for key in _keys.get(id, []):
		var b: Array = _buckets[key]
		b.erase(id)
		if b.is_empty():
			_buckets.erase(key)
		if bump:
			_bucket_ver[key] = int(_bucket_ver.get(key, 0)) + 1
	_keys.erase(id)
	for key in _item_keys.get(id, []):
		var ib: Array = _item_buckets[key]
		ib.erase(id)
		if ib.is_empty():
			_item_buckets.erase(key)
	_item_keys.erase(id)
