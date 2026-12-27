extends RefCounted
## Smoke checks for FarSea, the flat sheet of sea drawn past the meshed
## chunks (Kyle's pull request 941). Its job built the sea mask by resizing
## `_job["sea"]`, which resized a copy, so the first row wrote into an empty
## array and the sheet was never made in the game. A job round the shore
## nearest the start must hold every square, work them all out and build a
## mesh. Block's look build on a real card (2026-12-26) showed dark stepped
## gaps round islands and shores, where squares stopped short of the sea, and
## a straight far edge where the camera's far plane cut the sheet off: the
## square on the shore line itself is sea now, and the far plane reaches the
## sheet's corners.


static func run(t) -> void:
	print("-- far sea sheet")
	# The shore of the sea nearest the start, as smoke_snow_tide finds it:
	# the mask is worked from the seed alone, so no land is made for it.
	var seed: int = t.world.world_seed
	var lk := Basins.lake(Basins._near_sea(seed), seed)
	var toward := (Vector2(512.0, 512.0) - Vector2(lk.x, lk.y)).normalized()
	var shore := Vector2(lk.x, lk.y)
	for i in 400:
		shore = Vector2(lk.x, lk.y) + toward * (i * 4.0)
		if Basins.sea_dist_at(shore.x, shore.y, seed) >= 0.0:
			break
	var n := FarSea.cells()
	var job := FarSea.new_job(shore)
	t.check((job["sea"] as PackedByteArray).size() == n * n,
		"a new far sea job's mask holds every square (%d of %d)" % [(job["sea"] as PackedByteArray).size(), n * n])
	var done := FarSea.work_rows(job, seed, -1)
	var sea: PackedByteArray = job["sea"]
	var wet := 0
	for b in sea:
		wet += b
	t.check(done and int(job["row"]) == n and sea.size() == n * n, "every row of the mask is worked out")
	t.check(wet > 0 and wet < n * n, "round a shore some squares are sea and some are not (%d of %d)" % [wet, n * n])
	var mid: Vector2 = job["mid"]
	var at := func(p: Vector2) -> int:
		var i := int(floor((p.x - mid.x + FarSea.RADIUS_M) / FarSea.CELL_M))
		var j := int(floor((p.y - mid.y + FarSea.RADIUS_M) / FarSea.CELL_M))
		return sea[j * n + i]
	t.check(at.call(shore) == 1, "the square on the shore line is drawn as sea, so no gap opens between the shore and the sheet")
	# Every square whose middle lies well inland of the mainland's shore is
	# left out (sampled; the margin covers the seas listed per block).
	var inland := 0
	var wrong := 0
	for k in range(0, n * n, 7):
		var p := mid + Vector2(-FarSea.RADIUS_M + (float(k % n) + 0.5) * FarSea.CELL_M,
			-FarSea.RADIUS_M + (float(k / n) + 0.5) * FarSea.CELL_M)
		if Basins.sea_dist_at(p.x, p.y, seed, false) > FarSea.REACH_M + 16.0:
			inland += 1
			wrong += sea[k]
	t.check(inland > 0 and wrong == 0, "squares well inland are left out (%d of %d sampled drawn)" % [wrong, inland])
	t.check(FarSea.FAR_M >= FarSea.RADIUS_M * sqrt(2.0), "the camera's far plane while the sheet is drawn reaches its corners")
	var mesh := FarSea.sheet(sea)
	t.check(mesh != null and mesh.get_surface_count() > 0, "the sheet builds a mesh from the mask")
	if mesh != null and mesh.get_surface_count() > 0:
		var verts: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		t.check(verts.size() == wet * 4, "one quad for each sea square, so no T-junction cracks between rows (%d vertices)" % verts.size())
	t.check(t._approx(FarSea.hole_m(160.0, float(Basins.SEA_LEVEL)), 144.0, 0.01)
		and FarSea.hole_m(160.0, float(Basins.SEA_LEVEL) + 100.0) < 113.0
		and FarSea.hole_m(160.0, float(Basins.SEA_LEVEL) + 200.0) == 0.0,
		"the hole round the eye shrinks with its height over the sea, where the chunks reach less far")
