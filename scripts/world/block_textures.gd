class_name BlockTextures
extends RefCounted
## Loads data/textures.json and the block images it names into a
## Texture2DArray (one layer per image), the entity textures into pages of
## ENTITY_PAGE_LAYERS layers, one Texture2DArray each (entity_texture_pages),
## plus a per-material lookup table the
## mesher reads on worker threads. Item icons are loaded on demand.
## Main thread only. Tables live in Engine metadata (see GameData for why).
##
## Mesh table: PackedInt32Array of 12 ints per block state (BlockRegistry
## table size, at least 256):
## [top_first, top_count, side_first, side_count, bottom_first, bottom_count,
## top_tint, side_tint, bottom_tint, top_look, side_look, bottom_look]. A tint is 0 (none) or 1 << 24 plus
## red << 16, green << 8 and blue: the colour a wooden block of a given wood
## takes (`wood_looks`, below). A look is what the block shader does with the
## face (LOOK_*, data/block_looks.json).
##
## A block picture's alpha is the height of its surface (Block, 2026-12-28): 255
## the block's face, lower deeper into it, for the shader's relief and puddles.
## A picture drawn without one gets a height from its brightness (_heights).
## Layer 0 is plain white; a face with count 0 is untextured and keeps the
## block's flat colour from data/blocks.json (the fallback for any block
## that has no art yet).

const PATH := "res://data/textures.json"
const FAR_ART_PATH := "res://data/far_art.json"   # far plant sprite frames and the built trees' far views (tools/plants/far_sprites.py, tools/trees/bake_built_impostors.gd)
const META := "survival_block_textures"
const ENTITY_PAGES_META := "survival_entity_texture_pages"
const ENTITY_PAGES_KEY_META := "survival_entity_texture_pages_key"
const ENTITY_PAGES_BUILDS_META := "survival_entity_texture_pages_builds"
const FACES := ["top", "side", "bottom"]
const STRIDE := 12
## Where a face tint sits in a state's row of the mesh table.
const TINT_AT := 6
## Where a face's look sits there, and its bits.
const LOOK_AT := 9
const LOOK_TONE := 1    # natural ground: the slow change of tone over the land
const LOOK_STONE := 2   # stone: its raised parts are smoother
const LOOK_TURN := 4    # turned and mirrored at random per block
const LOOKS_PATH := "res://data/block_looks.json"
## The grey level (0..1, as drawn) the wood blocks' neutral grain pictures
## average; a wood's colour is reached by tinting them down from it.
const WOOD_BASE := 0.8
const KEYS := ["all", "top", "side", "bottom"]
const ENTITY_KINDS := ["bark", "foliage", "card", "plant", "endgrain", "surface", "detail", "pathdiag"]
## Entity kinds the ground shader draws: their layers are in the block array
## (texture_array), every other kind's in the entity pages (entity_texture_pages).
const BLOCK_ENTITY_KINDS := ["pathdiag"]
## Direct3D 12 (Godot's Windows default here) crashes on a texture with more
## layers x mip levels than this (BarrierRequest::MAX_SUBRESOURCES in Godot
## 4.8's D3D12 driver); Vulkan and the Linux CI never show it.
const MAX_SUBRESOURCES := 4096
## The entity textures come in pages of this many layers, one Texture2DArray
## each, so every array stays within MAX_SUBRESOURCES: 512 layers x 7 mip
## levels of 64 px art is 3,584 (and 128 px art's 8 levels would be 4,096).
## Every open pull request merged at once would have put 643 layers (4,501)
## in the one entity array (Kyle, 2026-12-24). A layer keeps the number it
## had in one array; shaders find its page through entity_pages.gdshaderinc,
## whose ENTITY_PAGE must match this.
const ENTITY_PAGE_LAYERS := 512
## The shader uniforms of the pages, one per page (entity_pages.gdshaderinc).
const ENTITY_PAGE_PARAMS: Array[String] = ["textures", "textures_2", "textures_3"]


static func _db() -> Dictionary:
	if not Engine.has_meta(META):
		reload_textures()
	return Engine.get_meta(META)


## (Re)load the texture data and images. Returns true when there were no errors.
static func reload_textures() -> bool:
	var errors: Array[String] = []
	var table := PackedInt32Array()
	table.resize(int(BlockRegistry.tables()["size"]) * STRIDE)
	var images: Array[Image] = []
	var names: Array[String] = ["(white)"]
	var icons := {}
	var tile := 64
	var data := {}
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		errors.append("cannot open %s" % PATH)
	else:
		var json := JSON.new()
		if json.parse(f.get_as_text()) != OK:
			errors.append("textures.json line %d: %s" % [json.get_error_line(), json.get_error_message()])
		elif typeof(json.data) != TYPE_DICTIONARY:
			errors.append("textures.json: top level must be an object")
		else:
			data = json.data
		f.close()
	DataParts.merge_textures(data, errors)   # data/textures/*.json (Block, 2026-12-24)
	Mods.merge_textures(data, errors)   # the loaded mods' item icons, as full paths (Block, 2026-12-24)
	tile = int(data.get("tile_size", 64))
	var white := Image.create(tile, tile, false, Image.FORMAT_RGBA8)
	white.fill(Color.WHITE)
	images.append(white)
	var block_dir := String(data.get("block_dir", "res://assets/textures/blocks/"))
	var ranges := {}   # "a,b" -> Vector2i(first, count), so shared lists share layers
	var blocks: Dictionary = data.get("blocks", {})
	for key in blocks:
		var m := GameData.voxel_id(key)
		if m <= 0:
			errors.append("textures.json: unknown block %s" % key)
			continue
		var def: Dictionary = blocks[key]
		for k in def:
			if not KEYS.has(k):
				errors.append("textures.json: %s has unknown face %s" % [key, k])
		for fi in FACES.size():
			var face: String = FACES[fi]
			var list = def.get(face, def.get("all", []))
			if typeof(list) != TYPE_ARRAY or (list as Array).is_empty():
				errors.append("textures.json: %s has no %s texture" % [key, face])
				continue
			var rk := ",".join(PackedStringArray(list))
			if not ranges.has(rk):
				var first := images.size()
				for n in list:
					var img := _load_block_image(block_dir + String(n) + ".png", tile, errors)
					images.append(img if img != null else white)
					names.append(String(n))
				ranges[rk] = Vector2i(first, (list as Array).size())
			var r: Vector2i = ranges[rk]
			for st in BlockRegistry.states_of_type(BlockRegistry.type_name(m)):   # every state of the type
				table[st * STRIDE + fi * 2] = r.x
				table[st * STRIDE + fi * 2 + 1] = r.y
	_wood_looks(data, table, images, names, ranges, block_dir, tile, white, errors)
	_looks(table, names, errors)
	# Entity textures (bark, foliage, plant sprites) have an array of their
	# own, cut into pages (entity_texture_pages), its layer 0 plain white too; only the
	# ground's own kinds (BLOCK_ENTITY_KINDS, the diagonal path drawings)
	# go in the block array, since the ground shader reads them there.
	# One array for everything passed Direct3D 12's limit of 4096 layers
	# times mip levels per texture and crashed Windows (MAX_SUBRESOURCES), and
	# the entity array is cut into pages (ENTITY_PAGE_LAYERS) for the same reason.
	var entity_images: Array[Image] = [white]
	var entity_names: Array[String] = ["(white)"]
	var entity_layers := {}
	var entity_variants := {}
	var entity_dir := String(data.get("entity_dir", "res://assets/textures/entities/"))
	var ents: Dictionary = data.get("entities", {})
	for key in ents:
		var parts := String(key).split(".")
		if parts.size() != 2 or not ENTITY_KINDS.has(parts[0]):
			errors.append("textures.json: entity texture %s must be named kind.species (kinds: %s)" % [key, ", ".join(ENTITY_KINDS)])
			continue
		var in_blocks := BLOCK_ENTITY_KINDS.has(parts[0])
		var dest: Array[Image] = images
		var dest_names: Array[String] = names
		if not in_blocks:
			dest = entity_images
			dest_names = entity_names
		# A list of files gives look variants on consecutive layers.
		var files: Array = ents[key] if ents[key] is Array else [ents[key]]
		var first := dest.size()
		for fname in files:
			var img := _load_block_image(entity_dir + String(fname) + ".png", tile, errors)
			if img == null:
				continue
			dest.append(img)
			dest_names.append(String(fname))
		if dest.size() > first:
			entity_layers[key] = first
			entity_variants[key] = dest.size() - first
	var item_dir := String(data.get("item_dir", "res://assets/textures/items/"))
	var items: Dictionary = data.get("items", {})
	var looks := ItemDefs.material_looks()
	for iid in items:
		if not GameData.has_item(iid) and not looks.has(iid) and iid != "meadwort":
			errors.append("textures.json: unknown item %s" % iid)
			continue
		var p := String(items[iid]) + ".png"
		if not p.contains("://"):
			p = item_dir + p
		if not (FileAccess.file_exists(p) if p.begins_with("user://") else ResourceLoader.exists(p)):
			errors.append("textures.json: missing icon %s" % p)
			continue
		icons[iid] = p
	# 3D models from art packs (.glb), drawn instead of a sprite or shape near
	# the camera: "plant.<species>_<stage>" {"near": [files], "far": [files]}
	# (one file per look variant; far = lighter meshes), "tree.<species>" the
	# same for standing trees near the camera (plus an optional "impostor",
	# their baked far view), "item.<id>" lying on the
	# ground and "held.<id>" in the hand, each a file under model_dir.
	var models := {}
	var model_dir := String(data.get("model_dir", "res://assets/models/"))
	var mdefs: Dictionary = data.get("models", {})
	for key in mdefs:
		var kind := String(key).get_slice(".", 0)
		var rest := String(key).get_slice(".", 1)
		if not kind in ["plant", "tree", "item", "held"] or rest == "":
			errors.append("textures.json: model %s must be named plant.<species>_<stage>, tree.<species>, item.<id> or held.<id>" % key)
			continue
		if kind in ["item", "held"] and not GameData.has_item(rest):
			errors.append("textures.json: model %s names an unknown item" % key)
			continue
		var entry = mdefs[key]
		var lists := {}
		if kind in ["plant", "tree"]:
			if typeof(entry) != TYPE_DICTIONARY or (entry.get("near", []) as Array).is_empty():
				errors.append("textures.json: model %s needs a near list" % key)
				continue
			for lod in ["near", "far"]:
				var paths: Array[String] = []
				for fname in entry.get(lod, []):
					paths.append(_model_path(model_dir, String(fname)))
				lists[lod] = paths
			if (lists["far"] as Array).is_empty():
				lists["far"] = lists["near"]
			# A tree's far view (tools/trees/bake_impostors.gd): albedo and
			# normal atlases of `frames` views and the quad's size in model
			# units. Kept as a dictionary, its atlas paths made full.
			if kind == "tree" and entry.has("impostor"):
				var imp: Dictionary = (entry["impostor"] as Dictionary).duplicate()
				var imp_ok := true
				for k in ["albedo", "normal"]:
					var ip := model_dir + String(imp.get(k, ""))
					if not ResourceLoader.exists(ip):
						errors.append("textures.json: model %s impostor %s missing (%s)" % [key, k, ip])
						imp_ok = false
					imp[k] = ip
				if not _bare_path(imp, model_dir):
					errors.append("textures.json: model %s impostor bare missing (%s)" % [key, imp["bare"]])
					imp_ok = false
				for k in ["frames", "cols", "half_w", "y0", "y1"]:
					if not imp.has(k):
						errors.append("textures.json: model %s impostor needs %s" % [key, k])
						imp_ok = false
				if imp_ok:
					lists["impostor"] = imp
			# A voxel tree's trunk as cut (VoxelTrees): its middle x and z and
			# its radius, so nothing has to look for it among the points.
			if kind == "tree" and entry.has("trunk"):
				lists["trunk"] = [float(entry["trunk"][0]), float(entry["trunk"][1]), float(entry["trunk"][2])]
			# Where its trunk may be widened (TreeGirth): full below the first
			# height, none above the second, in model units.
			if kind == "tree" and entry.has("girth"):
				var g: Array = entry["girth"] if typeof(entry["girth"]) == TYPE_ARRAY else []
				if g.size() != 2 or float(g[0]) >= float(g[1]):
					errors.append("textures.json: model %s girth must be [full_below_m, none_above_m]" % key)
				else:
					lists["girth"] = [float(g[0]), float(g[1])]
		else:
			# An item or held model is a file name, or {"file", "lie", "grip"}:
			# "lie" lays a model made standing up flat on the ground, raised by
			# that many metres; "grip" is how far up the model the hand holds it;
			# "turn" and "tilt" are its degrees in the hand (a shield faces ahead).
			var fname := str(entry)
			if typeof(entry) == TYPE_DICTIONARY:
				fname = String(entry.get("file", ""))
				for k in ["lie", "grip", "turn", "tilt"]:
					if entry.has(k):
						lists[k] = float(entry[k])
			var one: Array[String] = [_model_path(model_dir, fname)]
			lists["near"] = one
			lists["far"] = one
		var ok := true
		for lod in ["near", "far"]:
			for mp in lists[lod]:
				if String(mp).begins_with(VoxelItems.PATH):
					var vk := String(mp).trim_prefix(VoxelItems.PATH)
					if not VoxelItems.has_model(vk) and not VoxelItems.has_scene(vk):
						errors.append("textures.json: missing voxel model %s" % mp)
						ok = false
				elif not ResourceLoader.exists(mp):
					errors.append("textures.json: missing model %s" % mp)
					ok = false
		if ok:
			models[key] = lists
	_even_edges(table, images)
	_heights(images)
	var far := _load_far_art(String(data.get("model_dir", "res://assets/models/")), ents, errors)
	for list in [images, entity_images]:
		for im in list:
			if im.get_format() != Image.FORMAT_RGBA8:
				im.convert(Image.FORMAT_RGBA8)
			if not im.has_mipmaps():
				im.generate_mipmaps()
	if entity_images.size() > ENTITY_PAGE_LAYERS * ENTITY_PAGE_PARAMS.size():
		errors.append("%d entity texture layers, over the %d that %d pages of %d hold (add a page: ENTITY_PAGE_PARAMS and entity_pages.gdshaderinc)"
			% [entity_images.size(), ENTITY_PAGE_LAYERS * ENTITY_PAGE_PARAMS.size(), ENTITY_PAGE_PARAMS.size(), ENTITY_PAGE_LAYERS])
	var lists: Array = [images]
	lists.append_array(_pages(entity_images))
	for list in lists:
		var subres := _subresources(list)
		if subres > MAX_SUBRESOURCES:
			errors.append("a texture array has %d layers x mip levels, over Direct3D 12's %d (split it further)" % [subres, MAX_SUBRESOURCES])
	for e in errors:
		push_warning("BlockTextures: " + e)
	var rev := (int(Engine.get_meta(META).get("entity_rev", 0)) if Engine.has_meta(META) else 0) + 1
	clear_entity_pages()
	Engine.set_meta(META, {"table": table, "images": images, "entity_images": entity_images, "entity_names": entity_names,
		"entity_layers": entity_layers, "entity_variants": entity_variants, "names": names, "icons": icons,
		"tile": tile, "errors": errors, "models": models, "entity_rev": rev,
		"entity_frames": far["entity_frames"], "far_trees": far["far_trees"]})
	return errors.is_empty()


## Fill in each face's look bits (LOOK_*) from data/block_looks.json.
static func _looks(table: PackedInt32Array, names: Array[String], errors: Array[String]) -> void:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(LOOKS_PATH)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		errors.append("block_looks.json line %d: %s" % [json.get_error_line(), json.get_error_message()])
		return
	var bits := PackedInt32Array()   # per layer
	bits.resize(names.size())
	var at := {}   # picture -> its layers
	for i in names.size():
		if not at.has(names[i]):
			at[names[i]] = []
		(at[names[i]] as Array).append(i)
	for look in [["tone", LOOK_TONE], ["stone", LOOK_STONE], ["turn", LOOK_TURN]]:
		for n in (json.data as Dictionary).get(look[0], []):
			if not at.has(n):
				errors.append("block_looks.json %s: no block picture %s" % [look[0], n])
				continue
			for i in at[n]:
				bits[i] |= int(look[1])
	for row in range(0, table.size(), STRIDE):
		for fi in FACES.size():
			var count: int = table[row + fi * 2 + 1]
			if count <= 0:
				continue
			var b := 7
			for k in count:
				b &= bits[table[row + fi * 2] + k]
			table[row + LOOK_AT + fi] = b


## Even out the light and dark patches toward the edges of the pictures that
## are turned at random (LOOK_TURN), so any side meets any other without a step
## in brightness that would draw the grid of blocks. Only the slow change over
## a quarter of a metre and more goes; pebbles and blades stay as drawn.
static func _even_edges(table: PackedInt32Array, images: Array[Image]) -> void:
	var done := {}
	var todo: Array[Image] = []
	var means: Array[Color] = []
	for row in range(0, table.size(), STRIDE):
		for fi in FACES.size():
			var first: int = table[row + fi * 2]
			if table[row + LOOK_AT + fi] & LOOK_TURN == 0 or done.has(first):
				continue
			done[first] = true
			var mean := Color(0, 0, 0)
			var count: int = table[row + fi * 2 + 1]
			for k in count:
				var one: Image = images[first + k].duplicate()
				one.resize(1, 1, Image.INTERPOLATE_TRILINEAR)
				mean += one.get_pixel(0, 0) / float(count)
			for k in count:
				todo.append(images[first + k])
				means.append(mean)
	if todo.is_empty():
		return
	var gid := WorkerThreadPool.add_group_task(func(k: int) -> void: _even_edge(todo[k], means[k]),
		todo.size(), WorkerThreads.count(), true, "block edges")
	WorkerThreadPool.wait_for_group_task_completion(gid)


static func _even_edge(im: Image, mean: Color) -> void:
	var n := im.get_width()
	var reach := n / 4
	# Its slow changes: the picture beside itself on every side, made small and
	# large again, and the middle one taken out.
	var slow := Image.create(n * 3, n * 3, false, im.get_format())
	for y in 3:
		for x in 3:
			slow.blit_rect(im, Rect2i(0, 0, n, n), Vector2i(x * n, y * n))
	slow.resize(n * 3 / 8, n * 3 / 8, Image.INTERPOLATE_TRILINEAR)
	slow.resize(n * 3, n * 3, Image.INTERPOLATE_CUBIC)
	for y in n:
		for x in n:
			var edge := mini(mini(x, n - 1 - x), mini(y, n - 1 - y))
			if edge >= reach:
				continue
			var c := im.get_pixel(x, y)
			var off := (slow.get_pixel(n + x, n + y) - mean) * smoothstep(float(reach), 0.0, float(edge))
			im.set_pixel(x, y, Color(c.r - off.r, c.g - off.g, c.b - off.b, c.a))


## Give every block picture drawn without a height (its alpha 255 all over)
## one from its brightness: the darker a spot is than the picture's brightest
## parts, the deeper it lies. On the worker threads: a picture is 4,096 pixels
## and there are a few hundred.
static func _heights(images: Array[Image]) -> void:
	var todo: Array[int] = []
	var grey: Array[PackedByteArray] = []
	var out: Array[PackedByteArray] = []
	for i in range(1, images.size()):
		var im := images[i]
		if im.detect_alpha() != Image.ALPHA_NONE:
			continue
		var g: Image = im.duplicate()
		g.convert(Image.FORMAT_L8)
		if im.get_format() != Image.FORMAT_RGBA8:
			im.convert(Image.FORMAT_RGBA8)
		todo.append(i)
		grey.append(g.get_data())
		out.append(im.get_data())
	if todo.is_empty():
		return
	var gid := WorkerThreadPool.add_group_task(func(k: int) -> void: out[k] = _with_height(out[k], grey[k]),
		todo.size(), WorkerThreads.count(), true, "block heights")
	WorkerThreadPool.wait_for_group_task_completion(gid)
	for k in todo.size():
		var im := images[todo[k]]
		images[todo[k]] = Image.create_from_data(im.get_width(), im.get_height(), false, Image.FORMAT_RGBA8, out[k])


## `px` (RGBA8) with a height in its alpha worked out from its grey levels.
static func _with_height(px: PackedByteArray, grey: PackedByteArray) -> PackedByteArray:
	var count := PackedInt32Array()
	count.resize(256)
	for v in grey:
		count[v] += 1
	var left := grey.size() / 50   # the brightest fiftieth lies at the surface
	var top := 255
	while top > 0 and left > count[top]:
		left -= count[top]
		top -= 1
	var alpha := PackedByteArray()
	alpha.resize(256)
	for v in 256:
		alpha[v] = 255 - clampi((top - v) * 9 / 5, 0, 195)
	var at := 3
	for v in grey:
		px[at] = alpha[v]
		at += 4
	return px


## The look of wooden building blocks by wood (Block, 2026-12-28: "all wood
## building materials should have color and texture to match the tree they
## come from"). A block type with a `wood` property has one state per wood
## (data/blocks.json); `wood_looks` groups the types that look alike:
## {"types": [textures.json block keys], "top", "side", "bottom": [neutral grain
## pictures, grey about WOOD_BASE], "shade": {"top", "side", "bottom": factor on
## the wood's colour}, "side_by_wood": {wood: picture}, "faces_by_wood": {wood:
## {"top", "side", "bottom": [pictures]}} (a wood's own ready-coloured pictures,
## drawn untinted; "strip#3" is the fourth tile of a strip of tiles)}. `wood_colours` gives
## each wood's colour as drawn. A wood's states take the group's pictures and a
## per-face tint (the colour over the grey, in light, so a wood reads as that
## colour); a picture named "entities:NAME" is an entity texture (the tree's own
## bark) and is drawn untinted. The "plain" state, and anything saved before
## the property, keeps the type's own pictures from `blocks`.
static func _wood_looks(data: Dictionary, table: PackedInt32Array, images: Array[Image], names: Array[String],
		ranges: Dictionary, block_dir: String, tile: int, white: Image, errors: Array[String]) -> void:
	var colours: Dictionary = data.get("wood_colours", {})
	var groups: Dictionary = data.get("wood_looks", {})
	var entity_dir := String(data.get("entity_dir", "res://assets/textures/entities/"))
	for gname in groups:
		var g: Dictionary = groups[gname]
		var faces: Array[Vector2i] = []
		for face in FACES:
			faces.append(_wood_range(g.get(face, []), images, names, ranges, block_dir, entity_dir, tile, white, errors))
		var shade: Dictionary = g.get("shade", {})
		var by_wood: Dictionary = g.get("side_by_wood", {})
		var faces_by_wood: Dictionary = g.get("faces_by_wood", {})
		for key in g.get("types", []):
			var m := GameData.voxel_id(key)
			if m <= 0:
				errors.append("textures.json: wood_looks %s: unknown block %s" % [gname, key])
				continue
			for st in BlockRegistry.states_of_type(BlockRegistry.type_name(m)):
				var wood := BlockRegistry.property(st, "wood")
				if wood == "" or wood == "plain":
					continue
				if not colours.has(wood):
					errors.append("textures.json: wood_colours has no %s (%s)" % [wood, gname])
					continue
				var c: Array = colours[wood]
				for fi in FACES.size():
					var r: Vector2i = faces[fi]
					var tint := _wood_tint(Color(float(c[0]), float(c[1]), float(c[2])) * float(shade.get(FACES[fi], 1.0)))
					if faces_by_wood.has(wood):   # the wood's own pictures, drawn untinted
						r = _wood_range((faces_by_wood[wood] as Dictionary).get(FACES[fi], []), images, names, ranges, block_dir, entity_dir, tile, white, errors)
						tint = 0xFFFFFF | (1 << 24)
					elif fi == 1 and by_wood.has(wood):
						r = _wood_range([by_wood[wood]], images, names, ranges, block_dir, entity_dir, tile, white, errors)
						tint = 0xFFFFFF | (1 << 24)
					table[st * STRIDE + fi * 2] = r.x
					table[st * STRIDE + fi * 2 + 1] = r.y
					table[st * STRIDE + TINT_AT + fi] = tint


static func _wood_range(list: Array, images: Array[Image], names: Array[String], ranges: Dictionary, block_dir: String,
		entity_dir: String, tile: int, white: Image, errors: Array[String]) -> Vector2i:
	var rk := ",".join(PackedStringArray(list))
	if ranges.has(rk):
		return ranges[rk]
	var first := images.size()
	for n in list:
		var path := block_dir + String(n).get_slice("#", 0) + ".png"
		if String(n).begins_with("entities:"):
			path = entity_dir + String(n).trim_prefix("entities:") + ".png"
		var img: Image
		if String(n).contains("#"):   # "strip#3": the fourth tile of a picture of tiles side by side
			img = _load_strip_tile(path, int(String(n).get_slice("#", 1)), tile, errors)
		else:
			img = _load_block_image(path, tile, errors)
		images.append(img if img != null else white)
		names.append(String(n))
	ranges[rk] = Vector2i(first, list.size())
	return ranges[rk]


static func _load_strip_tile(path: String, index: int, tile: int, errors: Array[String]) -> Image:
	if not ResourceLoader.exists(path):
		errors.append("textures.json: missing image %s" % path)
		return null
	var img = load(path)
	if not img is Image:
		errors.append("%s must be imported as Image (see its .import file)" % path)
		return null
	var src: Image = img
	if (index + 1) * tile > src.get_width() or src.get_height() != tile:
		errors.append("%s has no tile %d of %dx%d" % [path, index, tile, tile])
		return null
	var im := src.get_region(Rect2i(index * tile, 0, tile, tile))
	if im.has_mipmaps():
		im.clear_mipmaps()
	return im


## The packed tint (see the mesh table) that turns a WOOD_BASE grey into
## `colour` (both as drawn): the shader multiplies the picture by the vertex
## colour in linear light, so the ratio is taken there.
static func _wood_tint(colour: Color) -> int:
	var base := Color(WOOD_BASE, WOOD_BASE, WOOD_BASE).srgb_to_linear()
	var want := colour.srgb_to_linear()
	var t := Color(minf(want.r / base.r, 1.0), minf(want.g / base.g, 1.0), minf(want.b / base.b, 1.0)).linear_to_srgb()
	return (1 << 24) | (int(roundf(t.r * 255.0)) << 16) | (int(roundf(t.g * 255.0)) << 8) | int(roundf(t.b * 255.0))


## data/far_art.json: "sprite_frames" (the side in metres of the square a
## plant sprite file is drawn on, so far sprites made from the voxel models
## are the models' size: tools/plants/far_sprites.py) and "far_trees" (per
## built species, the baked far views of tools/trees/bake_built_impostors.gd:
## a list of {albedo, normal, frames, cols, half_w, y0, y1, h, shade}, paths
## under model_dir). Returns {"entity_frames": key -> [metres per variant, 0
## for none], "far_trees": species -> [look dictionaries with full paths]}.
static func _load_far_art(model_dir: String, ents: Dictionary, errors: Array[String]) -> Dictionary:
	var out := {"entity_frames": {}, "far_trees": {}}
	var f := FileAccess.open(FAR_ART_PATH, FileAccess.READ)
	if f == null:
		errors.append("cannot open %s" % FAR_ART_PATH)
		return out
	var json := JSON.new()
	var parsed := json.parse(f.get_as_text())
	f.close()
	if parsed != OK or typeof(json.data) != TYPE_DICTIONARY:
		errors.append("far_art.json is not an object (line %d: %s)" % [json.get_error_line(), json.get_error_message()])
		return out
	var art: Dictionary = json.data
	var frames: Dictionary = art.get("sprite_frames", {})
	for fname in frames:
		if float(frames[fname]) <= 0.0:
			errors.append("far_art.json: sprite frame %s must be above 0" % fname)
	for key in ents:
		if not (ents[key] is Array):
			continue
		var list: Array = []
		var any := false
		for fname in ents[key]:
			var fr := float(frames.get(String(fname), 0.0))
			list.append(fr)
			any = any or fr > 0.0
		if any:
			(out["entity_frames"] as Dictionary)[key] = list
	var trees: Dictionary = art.get("far_trees", {})
	for sp in trees:
		var looks: Array = []
		for entry in trees[sp]:
			var look: Dictionary = (entry as Dictionary).duplicate()
			var ok := true
			for k in ["albedo", "normal"]:
				var ip := model_dir + String(look.get(k, ""))
				if not ResourceLoader.exists(ip):
					errors.append("far_art.json: %s far view %s missing (%s)" % [sp, k, ip])
					ok = false
				look[k] = ip
			if not _bare_path(look, model_dir):
				errors.append("far_art.json: %s far view bare missing (%s)" % [sp, look["bare"]])
				ok = false
			for k in ["frames", "cols", "half_w", "y0", "y1", "h"]:
				if not look.has(k):
					errors.append("far_art.json: %s far view needs %s" % [sp, k])
					ok = false
			if ok:
				looks.append(look)
		if not looks.is_empty():
			(out["far_trees"] as Dictionary)[sp] = looks
	return out


## A far view's optional "bare" atlas (the tree without its leaves, in the
## same frames; a species that drops them): its path made full. False when
## the file is missing.
static func _bare_path(look: Dictionary, model_dir: String) -> bool:
	if not look.has("bare"):
		return true
	look["bare"] = model_dir + String(look["bare"])
	return ResourceLoader.exists(String(look["bare"]))


static func _load_block_image(path: String, tile: int, errors: Array[String]) -> Image:
	if not ResourceLoader.exists(path):
		errors.append("textures.json: missing image %s" % path)
		return null
	var img = load(path)
	if not img is Image:
		errors.append("%s must be imported as Image (see its .import file)" % path)
		return null
	var im: Image = (img as Image).duplicate()
	if im.get_width() != tile or im.get_height() != tile:
		errors.append("%s is %dx%d, expected %dx%d" % [path, im.get_width(), im.get_height(), tile, tile])
		im.resize(tile, tile, Image.INTERPOLATE_NEAREST)
	if im.has_mipmaps():
		im.clear_mipmaps()
	return im


static func ensure_loaded() -> void:
	_db()


static func errors() -> Array[String]:
	return _db()["errors"]


## Per-state layer table for the mesher (passed in the mesh snapshot).
static func mesh_table() -> PackedInt32Array:
	return _db()["table"]


## A new GPU texture array of every layer. The caller (ChunkRenderer) owns
## it; only the images are kept here, so no GPU resource outlives the
## renderer at exit.
static func texture_array() -> Texture2DArray:
	var arr := Texture2DArray.new()
	var images: Array[Image] = _db()["images"]
	var err := arr.create_from_images(images)
	if err != OK:
		push_warning("BlockTextures: could not build the texture array (error %d)" % err)
	return arr


## Shared GPU texture arrays of the entity textures (bark, foliage, plant
## sprites, animal coats...), one per page of ENTITY_PAGE_LAYERS layers (a
## page with nothing on it holds the plain white layer, so every uniform is
## set): entity_layer gives a key's layer across them, except for
## BLOCK_ENTITY_KINDS, which are in texture_array. Built once per session and
## kept in Engine metadata (Block's answer 81900) so EntityViews, AnimalModels,
## PlayerModel and ActionFeedback share one set on the graphics card. Rebuilt
## when reload_textures() runs or the entity texture registry key changes;
## dropped at exit by clear_entity_pages() (tests/exit_cleanup.gd). Do not
## mutate the returned array. Set them on a material with bind_entity_pages.
static func entity_texture_pages() -> Array[Texture2DArray]:
	var db := _db()
	# Two ints, not a hash of the registry: bodies ask for this once a textured box.
	var key := Vector2i(entity_rev(), int(db.get("tile", 0)))
	if Engine.has_meta(ENTITY_PAGES_META) and Engine.get_meta(ENTITY_PAGES_KEY_META, Vector2i(-1, -1)) == key:
		return Engine.get_meta(ENTITY_PAGES_META)
	clear_entity_pages()
	var out: Array[Texture2DArray] = []
	var images: Array[Image] = db["entity_images"]
	var pages := _pages(images)
	for i in ENTITY_PAGE_PARAMS.size():
		var arr := Texture2DArray.new()
		var page: Array[Image] = [images[0]]
		if i < pages.size():
			page = pages[i]
		var err := arr.create_from_images(page)
		if err != OK:
			push_warning("BlockTextures: could not build entity texture page %d (error %d)" % [i, err])
		out.append(arr)
	Engine.set_meta(ENTITY_PAGES_META, out)
	Engine.set_meta(ENTITY_PAGES_KEY_META, key)
	Engine.set_meta(ENTITY_PAGES_BUILDS_META, entity_page_builds() + 1)
	return out


## Drop the shared entity texture pages from Engine metadata so no GPU
## resource outlives the renderer at exit (tests/exit_cleanup.gd), or so the
## next entity_texture_pages() call rebuilds them cleanly.
static func clear_entity_pages() -> void:
	if Engine.has_meta(ENTITY_PAGES_META):
		Engine.remove_meta(ENTITY_PAGES_META)
	if Engine.has_meta(ENTITY_PAGES_KEY_META):
		Engine.remove_meta(ENTITY_PAGES_KEY_META)


## How many times the shared entity texture pages have been built this session.
static func entity_page_builds() -> int:
	return int(Engine.get_meta(ENTITY_PAGES_BUILDS_META, 0))


## Goes up each time the textures are read again (reload_textures).
static func entity_rev() -> int:
	return int(_db().get("entity_rev", 0))


## Set the entity texture pages (entity_texture_pages, or a material's own,
## copied with entity_pages_of) on a material whose shader includes
## entity_pages.gdshaderinc.
static func bind_entity_pages(m: ShaderMaterial, pages: Array) -> void:
	for i in ENTITY_PAGE_PARAMS.size():
		m.set_shader_parameter(ENTITY_PAGE_PARAMS[i], pages[i] if i < pages.size() else null)


## The entity texture pages set on a material (bind_entity_pages).
static func entity_pages_of(m: ShaderMaterial) -> Array:
	var out: Array = []
	for p in ENTITY_PAGE_PARAMS:
		out.append(m.get_shader_parameter(p))
	return out


## The entity images cut into pages of ENTITY_PAGE_LAYERS.
static func _pages(images: Array[Image]) -> Array:
	var out: Array = []
	var i := 0
	while i < images.size():
		var page: Array[Image] = images.slice(i, i + ENTITY_PAGE_LAYERS)
		out.append(page)
		i += ENTITY_PAGE_LAYERS
	return out


## Layers x mip levels of the block array and of each entity page (as many
## as hold layers), every one of which must stay within MAX_SUBRESOURCES.
static func subresource_counts() -> Array[int]:
	var out: Array[int] = [_subresources(_db()["images"])]
	for page in _pages(_db()["entity_images"]):
		out.append(_subresources(page))
	return out


static func _subresources(images: Array) -> int:
	return 0 if images.is_empty() else images.size() * ((images[0] as Image).get_mipmap_count() + 1)


static func entity_layer_count() -> int:
	return (_db()["entity_names"] as Array).size()


static func entity_layer_name(layer: int) -> String:
	return _db()["entity_names"][layer]


static func layer_count() -> int:
	return (_db()["names"] as Array).size()


static func layer_name(layer: int) -> String:
	return _db()["names"][layer]


static func tile_size() -> int:
	return _db()["tile"]


## Read-only first world tile, or null for a flat-colour face.
static func face_image(state: int, face: int) -> Image:
	if not is_textured(state, face):
		return null
	return _db()["images"][mesh_table()[state * STRIDE + face * 2]]


## True when face fi (0 top, 1 side, 2 bottom) of material m has art.
static func is_textured(m: int, fi: int) -> bool:
	return mesh_table()[m * STRIDE + fi * 2 + 1] > 0


## Layer for an entity texture such as "bark.oak" in the entity pages (entity_texture_pages)
## (in texture_array for BLOCK_ENTITY_KINDS), or -1 when it has none (the
## entity then keeps its flat colour).
static func entity_layer(key: String) -> int:
	return int(_db()["entity_layers"].get(key, -1))


## How many look variants an entity texture has (consecutive layers from
## entity_layer), 0 when it has none.
static func entity_variants(key: String) -> int:
	return int(_db().get("entity_variants", {}).get(key, 0))


## The side in metres of the square a plant sprite is drawn on (look variant
## `variant` of entity texture `key`), 0 when it has none: the sprite is then
## stretched to the plant's growth height as before.
static func entity_frame(key: String, variant: int) -> float:
	var l: Array = (_db().get("entity_frames", {}) as Dictionary).get(key, [])
	return float(l[variant]) if variant >= 0 and variant < l.size() else 0.0


## The baked far views of a built tree species (data/far_art.json), [] for none.
static func far_trees(species: String) -> Array:
	return (_db().get("far_trees", {}) as Dictionary).get(species, [])


## The inventory icon for an item, or null to draw the placeholder.
## Loaded textures are kept here: load()'s cache holds no reference, so a
## texture used only inside _draw() was freed as soon as _draw() returned
## and the slot showed a white square (M6 playtest bug).
static func icon(item_id: String) -> Texture2D:
	var db := _db()
	if not db.has("icon_tex"):
		db["icon_tex"] = {}
	var cache: Dictionary = db["icon_tex"]
	if cache.has(item_id):
		return cache[item_id]
	var p: String = db["icons"].get(item_id, "")
	if p == "":
		var sp := StoneLooks.split(item_id)
		if sp[1] == "":
			return null
		# A tool knapped from another stone: its chert icon in that stone.
		var rec := StoneLooks.icon(item_id, icon(sp[0]))
		cache[item_id] = rec
		return rec
	var tex: Texture2D = null
	if p.begins_with("user://"):
		# A mod's icon (`Mods`): a plain PNG in the mod's folder, not imported.
		var img := Image.load_from_file(p)
		if img != null:
			tex = ImageTexture.create_from_image(img)
	else:
		tex = load(p) as Texture2D
	cache[item_id] = tex
	return tex


## A 3D model for `key` ("plant.<species>_<stage>", "item.<id>", "held.<id>"):
## {"near": [paths], "far": [paths]} (one path per look variant), or {}.
static func model(key: String) -> Dictionary:
	return (_db().get("models", {}) as Dictionary).get(key, {})


## A model entry's path: a file under model_dir, or "voxel:<key>" for a
## blocky voxel model (VoxelItems) kept as it is.
static func _model_path(model_dir: String, fname: String) -> String:
	return fname if fname.begins_with(VoxelItems.PATH) else model_dir + fname


## Every key with a 3D model (see `model`).
static func model_keys() -> Array:
	return (_db().get("models", {}) as Dictionary).keys()
