extends RefCounted
## Smoke checks for FarSea, the flat sheet of sea drawn past the meshed
## chunks (Kyle's pull request 941). Its job built the sea mask by resizing
## `_job["sea"]`, which resized a copy, so the first row wrote into an empty
## array and the sheet was never made in the game. A job round the shore
## nearest the start must hold every square, work them all out and build a
## mesh.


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
	var mesh := FarSea.sheet(sea)
	t.check(mesh != null and mesh.get_surface_count() > 0, "the sheet builds a mesh from the mask")
