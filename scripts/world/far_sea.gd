class_name FarSea
extends MeshInstance3D
## The open sea out past the drawn chunks (Kyle's picture tour, 2026-12-26:
## seen from 40 m up the drawn sea ended in a stepped edge, chunk by chunk,
## with a wide grey band of sky under the horizon beyond it).
##
## One flat sheet at the sea's height, drawn with the chunks' own water
## material, so it takes the same tide, colour, ripples and fog, and fills
## in the sea out to RADIUS_M round the camera. It is made of CELL_M squares
## that reach the sea anywhere (`Basins.sea_dist` under REACH_M at the middle,
## islands left out: past the drawn chunks no land is drawn, so a square that
## stopped short of the shore left the bare sky showing in a stepped gap round
## every coast and island; where land is drawn it stands above the sheet and
## hides it), worked out a few rows a frame from
## the frame's shared budget when the camera has moved REBUILD_M from where
## it was last made. The water shader cuts it away within `far_hole_m` of the
## eye, where the chunks draw their own water, and gives it no waves (its
## corners are too far apart to carry them). Client side only; it changes
## nothing in the world.

const CELL_M := 64.0
const RADIUS_M := 3072.0      # fog has hidden the sea by here at every view distance
const REACH_M := CELL_M * 0.71   # a square's middle at most this far inland: half its diagonal, so any square touching the sea
const FAR_M := RADIUS_M * 1.42  # the camera's far plane while the sheet is drawn: out to its corners (main.apply_graphics)
const REBUILD_M := 512.0      # the sheet is made again when the camera is this far from its middle
const HOLE_IN_M := 16.0       # the sheet starts this far inside the view distance, under the last chunks' water
const SINK_M := 0.2           # under the sea's top, so the chunks' water lies over it where both are drawn
const DEPTH_UV := 60.0        # the depth the shader is told (open, deep sea colour)
const BUDGET_US := 1500

var world: VoxelWorld
var renderer: ChunkRenderer

var _mid := Vector2(INF, INF)   # where the sheet is made round (snapped to REBUILD_M)
var _job := {}                  # rows being worked out: {mid, row, sea (PackedByteArray), seas}


func _init(w: VoxelWorld = null, r: ChunkRenderer = null) -> void:
	name = "FarSea"
	world = w
	renderer = r
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if r != null:
		material_override = r.water_material


static func cells() -> int:
	return int(RADIUS_M * 2.0 / CELL_M)


func _process(_delta: float) -> void:
	if world == null or renderer == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var cam_at := WorldOrigin.world_of(cam)   # the camera's place in the world, not where it is drawn
	var at := Vector2(cam_at.x, cam_at.z)
	renderer.water_material.set_shader_parameter("far_hole_m", FarSea.hole_m(renderer.view_distance, cam_at.y))
	var want := (at / REBUILD_M).round() * REBUILD_M
	if _job.is_empty() and want != _mid:
		_job = new_job(want)
	if _job.is_empty():
		return
	var t0 := Time.get_ticks_usec()
	var budget := FrameBudget.take(BUDGET_US)
	var done := FarSea.work_rows(_job, world.world_seed, t0 + budget)
	FrameBudget.spend(t0)
	FrameTimes.add("far sea sheet", t0)
	if done:
		_mid = _job["mid"]
		mesh = FarSea.sheet(_job["sea"])
		position = Vector3(_mid.x, Basins.SEA_LEVEL + 1.0 - ChunkMesher.WATER_DROP - SINK_M, _mid.y)
		_job = {}


## How far round the eye (across the ground) the sheet is cut away. The
## chunks stop at the view distance from the eye itself, so seen from high
## up they reach less far across the sea: the hole shrinks with the eye's
## height over the sea, or a ring of neither the chunks' water nor the sheet
## showed round the drawn sea when flying (Block's look build stills, 2026-12-26).
static func hole_m(view_m: float, eye_y: float) -> float:
	var r := maxf(0.0, view_m - HOLE_IN_M)
	var h := maxf(0.0, eye_y - float(Basins.SEA_LEVEL))
	return sqrt(maxf(0.0, r * r - h * h))


## A new job for the sheet round `mid`. The mask is sized before it goes in
## the dictionary: resizing it through `_job["sea"]` resized a copy, so the
## first row ran off an empty array and the sheet was never built.
static func new_job(mid: Vector2) -> Dictionary:
	var sea := PackedByteArray()
	sea.resize(cells() * cells())
	return {"mid": mid, "row": 0, "sea": sea, "seas": {}}


## Work out rows of the sea mask until `until_us`; true once every row is done.
## A square is sea where any of it may be (its middle within REACH_M of the
## sea, islands not counted). Static,
## so the smoke test can run it whole (until_us below 0: no limit).
static func work_rows(job: Dictionary, s: int, until_us: int) -> bool:
	var n := cells()
	var mid: Vector2 = job["mid"]
	var sea: PackedByteArray = job["sea"]
	var seas: Dictionary = job["seas"]
	var x0 := mid.x - RADIUS_M
	var z0 := mid.y - RADIUS_M
	var block := 8   # squares a side that share one list of sea sheets
	while int(job["row"]) < n:
		var j := int(job["row"])
		for i in n:
			var key := Vector2i(i / block, j / block)
			if not seas.has(key):
				seas[key] = Basins.seas_for(Rect2(x0 + key.x * block * CELL_M, z0 + key.y * block * CELL_M,
					block * CELL_M, block * CELL_M), s)
			var x := x0 + (float(i) + 0.5) * CELL_M
			var z := z0 + (float(j) + 0.5) * CELL_M
			sea[j * n + i] = 1 if Basins.sea_dist(seas[key], x, z, s, false) < REACH_M else 0
		job["row"] = j + 1
		if until_us >= 0 and Time.get_ticks_usec() >= until_us:
			break
	job["sea"] = sea
	return int(job["row"]) >= n


## The sheet's mesh round its middle: one quad for each sea square, so
## neighbours share whole edges (runs along a row met the next row's runs at
## T-junctions, which showed hairline cracks across the sea). Its UV says deep (DEPTH_UV) and marks it as the far sheet
## (UV.y 2); its colour is full depth (red) and full daylight (alpha).
static func sheet(sea: PackedByteArray) -> ArrayMesh:
	var n := cells()
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	for j in n:
		var i := 0
		while i < n:
			if sea[j * n + i] == 0:
				i += 1
				continue
			var xa := -RADIUS_M + float(i) * CELL_M
			var xb := xa + CELL_M
			var za := -RADIUS_M + float(j) * CELL_M
			var zb := za + CELL_M
			var b := v.size()
			v.append_array([Vector3(xa, 0, za), Vector3(xb, 0, za), Vector3(xb, 0, zb), Vector3(xa, 0, zb)])
			for k in 4:
				nn.append(Vector3.UP)
				uv.append(Vector2(DEPTH_UV, 2.0))
				col.append(Color(1, 1, 1, 1))
			idx.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
			i += 1
	var m := ArrayMesh.new()
	if v.is_empty():
		return m
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_INDEX] = idx
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
