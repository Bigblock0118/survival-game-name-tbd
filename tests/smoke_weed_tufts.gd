extends RefCounted
## Smoke checks for weed tufts drawn on weedy farm plots (Block, question
## 2243 (a); WeedTufts): the grass view lays a tilled plot out as a stand,
## draws none of it while the weeds don't show, more and taller tufts as
## they grow, and draws it again when they are pulled. Kept in its own file;
## run from smoke_test.gd with `t` = the smoke test; sets up its own plot,
## so it passes run alone (--only).


static func run(t, site: Vector3i) -> void:
	print("-- weed tufts on weedy plots (question 2243)")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the weed tuft tests")
	if site.x < 0:
		return
	a.survival_frozen = true
	t._clear_inv()
	t._stand(Vector3(site.x + 2.5, site.y + 1, site.z - 1.5))
	var b := site
	var kept := w.get_block(b.x, b.y, b.z)
	t._hold("wooden_hoe")
	for i in 10:
		var r := a.request_place(1, "", t._top_target(b))
		if bool(r.get("completed", false)) or not r.get("ok", false):
			break
	t.check(Farming.is_tilled(w.get_block(b.x, b.y, b.z)), "the hoe tills a plot for the weed tuft tests")
	var cc := Vector2i(b.x >> 4, b.z >> 4)
	var k := Vector2i(b.x, b.z)
	t.check(WeedTufts.plots_in(w, cc).get(k, -1) == b.y, "the plot is found in its chunk column's block data")

	var follow := Node3D.new()
	t.get_root().add_child(follow)
	follow.position = Vector3(b.x, b.y + 1, b.z)
	var view := TallGrassView.new()
	t.get_root().add_child(view)
	view.setup(w, a, follow)
	view._job = view._new_job(cc)
	while not view._scan_rows(Time.get_ticks_usec()):
		pass
	t.check((view._cols[cc].get("weeds", {}) as Dictionary).has(k), "the grass view lays the plot out as a weed stand")
	_set_weed(a, w, b, 0.0)
	view._draw(cc)
	t.check(view.stand_height(cc, k) == 0.0, "a clean plot shows no weed tufts")
	_set_weed(a, w, b, 0.3)
	t.check(int(view._cols[cc].get("wsig", 0)) != view._weed_sig(view._cols[cc]), "weeds growing are noticed by the grass view")
	view._draw(cc)
	var low := view.stand_height(cc, k)
	var low_n := _shown(view, cc, k)
	_set_weed(a, w, b, 1.0)
	view._draw(cc)
	var high := view.stand_height(cc, k)
	var high_n := _shown(view, cc, k)
	t.check(low > 0.0 and high > low and high_n > low_n and low_n >= 1,
		"weedier plots show more and taller tufts (%d at %.2f, then %d at %.2f)" % [low_n, low, high_n, high])
	# Pulled: gone at once.
	t._hold(ToolDefs.HAND)
	_set_weed(a, w, b, 0.06)
	a.request_interact(1, t._top_target(b))
	t.check(int(view._cols[cc].get("wsig", 0)) != view._weed_sig(view._cols[cc]), "pulling weeds is noticed by the grass view")
	view._draw(cc)
	t.check(view.stand_height(cc, k) == 0.0, "pulled, the plot's weed tufts are gone")
	view.queue_free()
	follow.queue_free()
	w.set_block(b.x, b.y, b.z, kept)
	t._clear_inv()
	a.survival_frozen = false


static func _set_weed(a: GameAuthority, w: VoxelWorld, b: Vector3i, weed: float) -> void:
	var p := Farming.plot(a, b)
	p["weed"] = weed
	p["weed_h"] = a.clock.hours
	p["weed_p"] = 0.0   # no more weeds while the test runs
	w.set_block_data(b, Farming.KEY, p, a.clock.hours)


## How many of the stand's tufts are drawn with a size.
static func _shown(view: TallGrassView, cc: Vector2i, at: Vector2i) -> int:
	var col: Dictionary = view._cols[cc]
	if not col.has("bufs"):
		return 0
	var refs: PackedInt32Array = col["tufts"][at]
	var n := 0
	for i in range(0, refs.size(), 3):
		var buf: PackedFloat32Array = col["bufs"][refs[i] if refs[i] >= 0 else -1 - refs[i]]
		if buf[refs[i + 1] * 16 + 5] > 0.0:
			n += 1
	return n
