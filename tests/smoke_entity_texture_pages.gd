extends RefCounted
## Smoke check for shared entity texture pages (Block's answer 81900;
## BlockTextures.entity_texture_pages, clear_entity_pages, entity_page_builds).
## Verifies that EntityViews, AnimalModels, PlayerModel and ActionFeedback all
## bind the identical Texture2DArray instances built once per session, that
## changing the entity registry key drops and rebuilds the shared set, and that
## clear_entity_pages() removes the cached metadata cleanly.


static func run(t) -> void:
	print("-- shared entity texture pages (BlockTextures, answer 81900)")
	var b0 := BlockTextures.entity_page_builds()
	var pages_a := BlockTextures.entity_texture_pages()
	var b1 := BlockTextures.entity_page_builds()
	var pages_b := BlockTextures.entity_texture_pages()
	var b2 := BlockTextures.entity_page_builds()
	t.check(pages_a.size() == BlockTextures.ENTITY_PAGE_PARAMS.size(),
		"entity_texture_pages returns %d pages (expected %d)" % [pages_a.size(), BlockTextures.ENTITY_PAGE_PARAMS.size()])
	t.check(is_same(pages_a, pages_b) and _same_pages(pages_a, pages_b),
		"repeated entity_texture_pages() calls return identical array and Texture2DArray instances")
	t.check(b1 == b2 and b1 <= b0 + 1,
		"entity_texture_pages() builds once across repeated calls (before=%d, first=%d, second=%d)" % [b0, b1, b2])

	# Layer counts and sizes match BlockTextures' registry.
	var en := BlockTextures.entity_layer_count()
	var page_n := BlockTextures.ENTITY_PAGE_LAYERS
	var tile := BlockTextures.tile_size()
	var total_layers := 0
	var sizes_ok := true
	for i in pages_a.size():
		var want := clampi(en - i * page_n, 0, page_n)
		var arr := pages_a[i]
		sizes_ok = sizes_ok and arr != null and arr.get_width() == tile and arr.get_height() == tile and arr.get_layers() == maxi(want, 1)
		total_layers += want
	t.check(sizes_ok and total_layers == en,
		"shared pages match layer count (%d across %d pages of %d) and size (%dx%d)" % [total_layers, pages_a.size(), page_n, tile, tile])

	# Every caller receives the identical Texture2DArray instances.
	var em := EntityManager.new()
	var ev := EntityViews.new(em)
	var ev_mat_pages := BlockTextures.entity_pages_of(ev._material)
	var ev_scatter_pages := BlockTextures.entity_pages_of(ev._scatter_material)
	var ev_fade_pages := BlockTextures.entity_pages_of(ev._scatter_fade_material)
	var ev_tree_pages := BlockTextures.entity_pages_of(ev._tree_near_mat)
	var ev_surf_mat := ev._surf("surface.wood", Color.WHITE) as ShaderMaterial
	var ev_surf_pages := BlockTextures.entity_pages_of(ev_surf_mat)
	var ev_wood_mat := ev._wood_material("oak", Color.WHITE) as ShaderMaterial
	var ev_wood_pages := BlockTextures.entity_pages_of(ev_wood_mat)
	t.check(_same_pages(pages_a, ev_mat_pages)
		and _same_pages(pages_a, ev_scatter_pages)
		and _same_pages(pages_a, ev_fade_pages)
		and _same_pages(pages_a, ev_tree_pages)
		and _same_pages(pages_a, ev_surf_pages)
		and _same_pages(pages_a, ev_wood_pages),
		"EntityViews materials all bind the shared entity texture pages")
	ev.free()
	em.free()

	var am_mat := AnimalModels._tex("surface.coat_hare", Color.WHITE, Color.WHITE, 1.0) as ShaderMaterial
	t.check(am_mat != null and _same_pages(pages_a, BlockTextures.entity_pages_of(am_mat)),
		"AnimalModels binds the shared entity texture pages")
	t.check(not AnimalModels._cache().has("array"),
		"AnimalModels keeps no separate cached copy of the entity texture pages")

	var pm_mat := PlayerModel.material(["surface.wood", Color.WHITE, Color.WHITE]) as ShaderMaterial
	var pm_body_mat := PlayerModel.body_material(PlayerModel.SKIN) as ShaderMaterial
	t.check(pm_mat != null and pm_body_mat != null
		and _same_pages(pages_a, BlockTextures.entity_pages_of(pm_mat))
		and _same_pages(pages_a, BlockTextures.entity_pages_of(pm_body_mat)),
		"PlayerModel material() and body_material() bind the shared entity texture pages")
	t.check(not Engine.has_meta("player_model_textures"),
		"PlayerModel keeps no separate player_model_textures Engine metadata copy")

	var fb := ActionFeedback.new()
	var fb_mat := fb._material(["surface.wood", Color.WHITE, Color.WHITE]) as ShaderMaterial
	t.check(fb_mat != null and _same_pages(pages_a, BlockTextures.entity_pages_of(fb_mat)),
		"ActionFeedback binds the shared entity texture pages")
	fb.free()

	t.check(BlockTextures.entity_page_builds() == b1,
		"all four callers reused the single shared set without rebuilding (builds=%d)" % BlockTextures.entity_page_builds())

	# Changing the entity registry key drops and rebuilds the shared set.
	var db := BlockTextures._db()
	var orig_rev := int(db.get("entity_rev", 0))
	db["entity_rev"] = orig_rev + 1
	var pages_rebuilt := BlockTextures.entity_texture_pages()
	var b_rebuilt := BlockTextures.entity_page_builds()
	t.check(b_rebuilt == b1 + 1 and not is_same(pages_rebuilt[0], pages_a[0]),
		"changing the entity registry key triggers a rebuild with new Texture2DArray instances")
	db["entity_rev"] = orig_rev

	# clear_entity_pages() drops both metadata entries cleanly, and the next call rebuilds.
	BlockTextures.clear_entity_pages()
	t.check(not Engine.has_meta(BlockTextures.ENTITY_PAGES_META) and not Engine.has_meta(BlockTextures.ENTITY_PAGES_KEY_META),
		"clear_entity_pages() removes cached entity page and key metadata")
	var pages_after := BlockTextures.entity_texture_pages()
	var b_after := BlockTextures.entity_page_builds()
	t.check(b_after == b_rebuilt + 1 and pages_after.size() == pages_a.size() and not is_same(pages_after[0], pages_rebuilt[0]),
		"entity_texture_pages() rebuilds cleanly after clear_entity_pages()")
	var pages_after2 := BlockTextures.entity_texture_pages()
	t.check(BlockTextures.entity_page_builds() == b_after and _same_pages(pages_after, pages_after2),
		"rebuilt pages are shared again on subsequent calls")


static func _same_pages(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if not is_same(a[i], b[i]):
			return false
	return true
