extends RefCounted
## Smoke checks for the frame hitches pass (asked for by Block, 2026-12-18):
## each cut keeps the same result as the slow way. Own file so parallel
## branches don't collide in smoke_test.gd; run from there with `t` = the
## smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- frame hitches: same results, spread over frames")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = a.world
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the hitch tests")

	# Snow's series anchor: steady as the clock moves (it flipped an hour
	# either way and restarted the series), and the old formula's hour.
	var flips := 0
	var off := 0
	var prev := Snow.anchor_hour(200.0)
	var h := 200.0
	for i in 20000:
		h += 0.013
		var an := Snow.anchor_hour(h)
		var yd := Calendar.year_days()
		var back := fposmod(Calendar.day_of_year(h) - float(Calendar.cfg()["longest_day"]), yd)
		if absf(float(an) - (h - back * 24.0)) > 0.01:
			off += 1
		if an != prev and absf(float(an - prev)) < 24.0:
			flips += 1
		prev = an
	t.check(flips == 0 and off == 0, "the snow series' midsummer stays put as the clock runs (%d flips, %d off)" % [flips, off])

	# Trails laid like the generator are quiet: no water, dam or regrowth
	# checks and edit_count unchanged, but the ground still changes.
	var x := site.x + 3
	var z := site.z + 3
	var y := w.surface_block_y(x, z)
	var was := w.ground_block(x, y, z)
	var ec := w.edit_count
	w.take_edits()
	w.take_growth_edits()
	var to := VoxelDefs.DIRT if was != VoxelDefs.DIRT else VoxelDefs.GRASS
	Trails.lay_generated(w, x, y, z, to)
	t.check(w.ground_block(x, y, z) == to, "a generated trail still changes the ground")
	t.check(w.edit_count == ec and w.take_edits().is_empty() and w.take_growth_edits().is_empty(),
		"a generated trail isn't logged as a player's edit")
	t.check(not w.quiet_edits, "quiet edits are switched off again afterwards")
	Trails.lay_generated(w, x, y, z, was)

	# Ground under the sky: passing empty chunks whole finds the same height
	# as stepping cell by cell.
	var same := 0
	var tried := 0
	for i in 40:
		var px := float(site.x) + 0.25 + float(i % 8) * 1.5
		var pz := float(site.z) + 0.75 + float(i / 8) * 1.5
		var top := float(w.size_blocks.y) - 1.0
		var fast := w.ground_height_at(px, pz, top)
		var slow := 0.0
		var my := floori(top * 2.0)
		while my >= 0:
			if VoxelDefs.solid(w.get_micro(floori(px * 2.0), my, floori(pz * 2.0))):
				slow = (my + 1) * 0.5
				break
			my -= 1
		tried += 1
		if is_equal_approx(fast, slow):
			same += 1
	t.check(same == tried, "ground_height_at skipping empty sky matches the cell-by-cell scan (%d of %d)" % [same, tried])

	# Items have their own spatial index: the same items, in the same order,
	# as filtering every entity in the square.
	var corner := Vector2(site.x - 32, site.z - 32)
	var e := a.entities
	var item_id := e.add({"type": "item", "item": "stick", "pos": Vector3(site.x + 1.5, site.y + 1.0, site.z + 1.5), "count": 1})
	var all := e.ids_in_square(corner, 64.0)
	var want: Array = []
	for id in all:
		if e.get_entity(id)["type"] == "item":
			want.append(id)
	var got := e.item_ids_in_square(corner, 64.0)
	t.check(got == want and got.has(item_id), "items in a square from the item index match every entity filtered (%d)" % got.size())
	e.remove(item_id)
	t.check(not e.item_ids_in_square(corner, 64.0).has(item_id), "a removed item leaves the item index")

	# The flow map built a little at a time is the same as built at once.
	var r: ChunkRenderer = t.renderer
	var c := Vector3(site.x, 0, site.z)
	r.refresh_flow(c)
	var tex: Texture2D = r.water_material.get_shader_parameter("flow")
	var at_once := tex.get_image().get_data() if tex != null else PackedByteArray()
	r._start_flow(c)
	var frames := 0
	while not r._flow_step(500) and frames < 100000:
		frames += 1
	tex = r.water_material.get_shader_parameter("flow")
	var stepped := tex.get_image().get_data() if tex != null else PackedByteArray()
	t.check(not at_once.is_empty() and at_once == stepped and frames > 1,
		"the flow map built over %d frames is byte for byte the one built at once" % frames)
	var key := r._flow_region_key(r._flow_origin)
	t.check(not key.is_empty() and key == r._flow_regions and not r._flow_stale(c),
		"a finished flow map isn't stale until a region over it is made, the focus moves or the flow changes")
