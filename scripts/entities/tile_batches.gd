class_name TileBatches
extends RefCounted
## EntityViews' tiles drawn a block of tiles at a time (the draw call pass,
## 2026-12-21, from Block's F10 report: 20 ms of a 26 ms frame went on the
## engine's draw step, and EntityViews' tiles made most of its draws).
##
## Each 64 m tile packs its trees' far views, built tree parts and scatter
## (plant sprites, item shapes) per part. They used to be a
## MultiMeshInstance3D each: at High (300 m) that was about 1,400 MultiMeshes,
## the far views averaging four trees each, and every one is a draw of its
## own in each pass (depth, colour, shadows). Here one MultiMeshInstance3D
## per part draws a block of BLOCK x BLOCK tiles: the tiles keep their packed
## data, and a block joins them (a copy, no repacking) when one of them
## changes, at most once a frame.
##
## The look is unchanged: each tile part is still shown only while the
## camera is within `range_end` of the middle of its own bounds, as the
## engine's visibility range did for the tile's own MultiMesh (the middle of
## its instances' bounds, measured from the main camera, in every pass).
## A block leaves out the tile parts out of range and joins again when that
## changes.

const BLOCK := 4                  # tiles per block edge (4 x 64 m = 256 m)
const RECHECK_M := 0.05           # camera movement that checks the ranges again

var parent: Node3D                # the batches' nodes go under this
var range_end := 0.0              # 0: every part shown (no range)
## Far things cast no sun shadow (Block, question 1910; ShadowReach): a
## block's tiles further than this from the camera across the ground are
## drawn by a second MultiMesh on ShadowReach.FAR_LAYER, so the sun's shadow
## pass leaves them out. 0: every tile casts (one MultiMesh, as before).
var shadow_reach := 0.0
var tile_m := 64.0                # metres per tile edge (EntityViews.TILE)
var _light_v := 0                 # ShadowReach.light_version the casts were last checked with
## Part key -> {"mesh", "material", "shadow" (GeometryInstance3D cast mode),
## "stride" (floats per instance: 12 transform only, 20 with colour and custom
## data)}, set before its first part.
var looks := {}
## Part key -> {tile key -> [buffer, middle of its bounds (Vector3), shown,
## casts (within shadow_reach, or its shadow reaches it), top of its bounds]}.
var _parts := {}
## "key|block" -> MultiMeshInstance3D drawing it.
var _nodes := {}
var _dirty := {}                  # "key|block" -> [key, block]: join again
var _cam := Vector3(INF, INF, INF)   # where the ranges were last checked from
var _aabbs := {}                  # mesh -> its bounds (the engine's: custom when set)


func _init(p: Node3D) -> void:
	parent = p


static func block_of(tile: Vector2i) -> Vector2i:
	return Vector2i(floori(float(tile.x) / BLOCK), floori(float(tile.y) / BLOCK))


## Set tile `tile`'s instances of part `key` (packed, `looks[key]["stride"]`
## floats each); an empty buffer removes them.
func set_part(tile: Vector2i, key: String, buf: PackedFloat32Array) -> void:
	var by: Dictionary = _parts.get(key, {})
	if buf.is_empty():
		if by.has(tile):
			by.erase(tile)
			_mark(key, block_of(tile))
		return
	if not _parts.has(key):
		_parts[key] = by
	var box := _bounds(key, buf)
	var mid := box.get_center()
	var top := box.end.y
	by[tile] = [buf, mid, _in_range(mid), not _shadowed(key) or _casts(tile, top), top]
	_mark(key, block_of(tile))


## Tile `tile`'s instances of part `key` (empty when none).
func part(tile: Vector2i, key: String) -> PackedFloat32Array:
	var e: Array = (_parts.get(key, {}) as Dictionary).get(tile, [])
	return e[0] if not e.is_empty() else PackedFloat32Array()


## Instances of each part tile `tile` holds: {key: count}.
func parts_of(tile: Vector2i) -> Dictionary:
	var out := {}
	for key in _parts:
		var e: Array = (_parts[key] as Dictionary).get(tile, [])
		if not e.is_empty():
			out[key] = (e[0] as PackedFloat32Array).size() / int(looks[key]["stride"])
	return out


## Drop every part of tile `tile`.
func drop_tile(tile: Vector2i) -> void:
	for key in _parts:
		if (_parts[key] as Dictionary).has(tile):
			(_parts[key] as Dictionary).erase(tile)
			_mark(key, block_of(tile))


## Drop everything (a world reset).
func clear() -> void:
	for n in _nodes.values():
		(n as Node).queue_free()
	_nodes.clear()
	_parts.clear()
	_dirty.clear()


## The view distance changed: parts are shown out to `end`.
func set_range(end: float) -> void:
	range_end = end
	_cam = Vector3(INF, INF, INF)


## The reach past which tiles cast no sun shadow (ShadowReach.reach_for).
func set_shadow_reach(m: float) -> void:
	if not is_equal_approx(m, shadow_reach):
		shadow_reach = m
		_cam = Vector3(INF, INF, INF)


## Shadow casting of part `key`'s batches.
func set_shadow(key: String, mode: int) -> void:
	if looks.has(key):
		looks[key]["shadow"] = mode
	for nk in _nodes:
		if String(nk).get_slice("|", 0) == key:
			(_nodes[nk] as GeometryInstance3D).cast_shadow = mode


## Once a frame, after the tiles were built: check the ranges from the
## camera at `cam` (null: all shown) and join the blocks that changed.
func update(cam: Variant) -> void:
	var at := Vector3(INF, INF, INF)
	if cam != null:
		at = cam
	var lv := ShadowReach.light_version() if shadow_reach > 0.0 else _light_v
	if (at != _cam and (cam == null or _cam.x == INF or at.distance_to(_cam) >= RECHECK_M)) or lv != _light_v:
		_cam = at
		_light_v = lv
		_recheck()
	for dk in _dirty:
		var kb: Array = _dirty[dk]
		_join(String(kb[0]), kb[1])
	_dirty.clear()


## Batches drawn now (tests, the F10 report).
func node_count() -> int:
	return _nodes.size()


func _mark(key: String, block: Vector2i) -> void:
	_dirty["%s|%d,%d" % [key, block.x, block.y]] = [key, block]


func _in_range(mid: Vector3) -> bool:
	return range_end <= 0.0 or _cam.x == INF or _cam.distance_to(mid) <= range_end


## Does tile `tile`, whose things reach up to `top`, cast the sun's shadows
## from here (ShadowReach.casts_xz: within shadow_reach of the camera across
## the ground, or toward the sun with a shadow that long)?
func _casts(tile: Vector2i, top: float) -> bool:
	var lo := Vector2(tile) * tile_m
	return ShadowReach.casts_xz(_cam, lo, lo + Vector2(tile_m, tile_m), top, shadow_reach)


## Does part `key` cast shadows at all (the scatter never does)?
func _shadowed(key: String) -> bool:
	return int(looks[key]["shadow"]) != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _recheck() -> void:
	for key in _parts:
		var by: Dictionary = _parts[key]
		var split := _shadowed(key)
		for tile in by:
			var e: Array = by[tile]
			var on := _in_range(e[1])
			var cast := _casts(tile, float(e[4])) if split else true
			if on != bool(e[2]) or cast != bool(e[3]):
				e[2] = on
				e[3] = cast
				_mark(key, block_of(tile))


## Join block `block`'s shown tiles of part `key` into its MultiMesh: the
## tiles that cast the sun's shadows into one, those past shadow_reach into
## a second on ShadowReach.FAR_LAYER ("|far").
func _join(key: String, block: Vector2i) -> void:
	var nk := "%s|%d,%d" % [key, block.x, block.y]
	var look: Dictionary = looks[key]
	var buf := PackedFloat32Array()
	var far := PackedFloat32Array()
	var by: Dictionary = _parts.get(key, {})
	for tx in BLOCK:
		for tz in BLOCK:
			var e: Array = by.get(Vector2i(block.x * BLOCK + tx, block.y * BLOCK + tz), [])
			if not e.is_empty() and bool(e[2]):
				if bool(e[3]):
					buf.append_array(e[0])
				else:
					far.append_array(e[0])
	_fill(nk, look, buf, false)
	_fill(nk + "|far", look, far, true)


## Node `nk` drawing `buf` (made, refilled or freed).
func _fill(nk: String, look: Dictionary, buf: PackedFloat32Array, far: bool) -> void:
	var stride: int = look["stride"]
	var mi: MultiMeshInstance3D = _nodes.get(nk)
	if buf.is_empty():
		if mi != null:
			mi.queue_free()
			_nodes.erase(nk)
		return
	if mi == null:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = stride == 20
		mm.use_custom_data = stride == 20
		mm.mesh = look["mesh"]
		mi = MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = look["material"]
		mi.cast_shadow = int(look["shadow"])
		if far:
			ShadowReach.set_far(mi, true)
		parent.add_child(mi)
		_nodes[nk] = mi
	var n := buf.size() / stride
	if mi.multimesh.instance_count != n:
		mi.multimesh.instance_count = n
	mi.multimesh.buffer = buf


## The bounds of a part's instances, as the engine works them out for a
## MultiMesh: the mesh's bounds moved by each instance, joined.
func _bounds(key: String, buf: PackedFloat32Array) -> AABB:
	var mesh: Mesh = looks[key]["mesh"]
	var box: AABB
	if _aabbs.has(mesh):
		box = _aabbs[mesh]
	else:
		var custom = mesh.get("custom_aabb")
		box = custom if custom is AABB and (custom as AABB).size != Vector3.ZERO else mesh.get_aabb()
		_aabbs[mesh] = box
	var stride: int = looks[key]["stride"]
	var c := box.get_center()
	var h := box.size * 0.5
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	var i := 0
	while i < buf.size():
		var bx := Vector3(buf[i], buf[i + 4], buf[i + 8])
		var by := Vector3(buf[i + 1], buf[i + 5], buf[i + 9])
		var bz := Vector3(buf[i + 2], buf[i + 6], buf[i + 10])
		var o := Vector3(buf[i + 3], buf[i + 7], buf[i + 11])
		var mc := o + bx * c.x + by * c.y + bz * c.z
		var mh := bx.abs() * h.x + by.abs() * h.y + bz.abs() * h.z
		lo = lo.min(mc - mh)
		hi = hi.max(mc + mh)
		i += stride
	return AABB(lo, hi - lo)
