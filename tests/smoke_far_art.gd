extends RefCounted
## Smoke checks for the far looks of plants and built trees (Block,
## 2026-12-21, questions 1122, 1151, 1152): far plant sprites baked from the
## voxel models and drawn the models' own size, grass seed heads that are
## purple-brown and not straw gold, and the built trees (pine, spruce, elm,
## yew) drawn from parts near the camera and as a baked far view beyond it.
## Own file so parallel branches don't collide in smoke_test.gd; run from
## there with `t` = the smoke test.

const OlderTrees := preload("res://tests/older_trees.gd")


static func run(t) -> void:
	print("-- far plant sprites, seed heads and far trees")
	_sprites(t)
	_seed_heads(t)
	_far_trees(t)


static func _sprites(t) -> void:
	var raw := FileAccess.get_file_as_string("res://data/far_art.json")
	var d = JSON.parse_string(raw)
	t.check(d is Dictionary and d.has("sprite_frames") and d.has("far_trees"), "data/far_art.json has sprite_frames and far_trees")
	if not d is Dictionary:
		return
	var bad: Array[String] = []
	var frames: Dictionary = d.get("sprite_frames", {})
	t.check(frames.size() >= 90, "every plant stage sprite has a frame size (%d)" % frames.size())
	for file in frames:
		var f := float(frames[file])
		if f < 0.05 or f > 6.0:
			bad.append("%s %s" % [file, f])
		if not ResourceLoader.exists("res://assets/textures/entities/%s.png" % file):
			bad.append("%s missing" % file)
	t.check(bad.is_empty(), "frame sizes are sane and each sprite exists (%s)" % ", ".join(bad.slice(0, 6)))
	# Every voxel plant model with a far sprite has its frame size: a merge
	# that rewrote this file once dropped the sea plants' and meadowsweet's.
	var no_frame: Array[String] = []
	var vp = JSON.parse_string(FileAccess.get_file_as_string("res://assets/models/voxel_plants.json"))
	if vp is Dictionary:
		for k in vp:
			var file := String(k).replace("plant.", "plant_")
			if String(k).begins_with("plant.") and not frames.has(file) and ResourceLoader.exists("res://assets/textures/entities/%s.png" % file):
				no_frame.append(file)
	t.check(no_frame.is_empty(), "every voxel plant's far sprite has a frame size (missing: %s)" % ", ".join(no_frame.slice(0, 6)))
	# A modelled plant is drawn at its model's frame, as large as its near model.
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	t.get_root().add_child(ents)
	t.get_root().add_child(views)
	var id := ents.add({"type": "plant", "species": "mullein", "pos": Vector3(0.5, 0, 0.5)}, false)
	var e := ents.get_entity(id)
	var key := "plant.mullein_%s" % PlantGrowth.stage(e, GameClock.START_HOUR)
	var nv := BlockTextures.entity_variants(key)
	var fr := BlockTextures.entity_frame(key, PlantGrowth.variant(e, nv)) if nv > 0 else 0.0
	t.check(fr > 0.0, "a mullein's sprite has a frame size")
	var inst := views._plant_instance(e, Vector3(0.5, 0, 0.5), 0.0)
	var sc: Vector3 = (inst[0] as Transform3D).basis.get_scale()
	t.check(absf(sc.x - sc.y) < 0.001 and absf(sc.y - sc.z) < 0.001 and absf(sc.y * 0.6 - fr * (0.92 + 0.16 * PlantGrowth.stand_hash(e, 9))) < 0.01,
		"a far plant sprite is drawn as a square, the size of its model's frame")
	views.queue_free()
	ents.queue_free()


static func _seed_heads(t) -> void:
	# Straw cells were the seed heads' colours (like ripe grain); they are
	# purple-brown now, so ripe grain is the only gold in a meadow (Q1151).
	var straw := [[150, 150, 84], [164, 158, 94], [176, 160, 106], [190, 174, 118]]
	var found := 0
	var purple := 0
	var scenes = JSON.parse_string(FileAccess.get_file_as_string("res://assets/models/voxel_scenes.json"))
	for k in ["grass.tall_grass_meadow", "grass.tall_grass_seeded"]:
		var m: Dictionary = scenes[k]
		var list: Array = []
		for part in m.get("parts", {}).values():
			list.append_array(part.get("c", []))
		list.append_array(m.get("c", []))
		for c in list:
			if [int(c[3]), int(c[4]), int(c[5])] in straw:
				found += 1
			if int(c[3]) > int(c[4]) + 15 and int(c[5]) > int(c[4]) - 20 and int(c[3]) > 85 and int(c[4]) < 100:
				purple += 1
	t.check(found == 0, "no straw-gold cells are left in the two tall grass models (%d)" % found)
	t.check(purple >= 20, "the tall grass models carry purple-brown seed heads (%d cells)" % purple)


static func _far_trees(t) -> void:
	OlderTrees.use(true)   # the trees the voxel ones replaced
	for sp in ["pine", "spruce", "elm", "yew"]:
		var looks := BlockTextures.far_trees(sp)
		t.check(looks.size() == 3, "%s has 3 baked far views" % sp)
		for l in looks:
			var ok: bool = float(l["half_w"]) > 1.0 and float(l["h"]) > 4.0 and int(l["frames"]) >= 8 \
				and ResourceLoader.exists(String(l["albedo"])) and ResourceLoader.exists(String(l["normal"]))
			t.check(ok, "%s far view has size, frames and atlases" % sp)
	t.check(BlockTextures.far_trees("birch").is_empty(), "birch (a pack tree) has no built far views")
	# Compressed with mipmaps, like every picture the world draws (the video
	# memory pass; five wildwood species went in uncompressed).
	for sp in ["pine", "spruce", "elm", "yew", "alder", "beech", "linden", "ash", "maple", "hornbeam", "crab_apple", "wild_cherry"]:
		var packed := BlockTextures.far_trees(sp).size() == 3
		for l in BlockTextures.far_trees(sp):
			for part in ["albedo", "normal"]:
				var img: Image = (load(String(l[part])) as Texture2D).get_image()
				packed = packed and img != null and img.is_compressed() and img.has_mipmaps()
		t.check(packed, "%s's far view pictures are compressed with mipmaps" % sp)
	# Trees that drop their leaves have a bare atlas in the same frames
	# (Kyle, 2026-12-23: far bare trees were a speckle of crown pixels).
	for sp: String in SeasonLook.cfg()["deciduous"]:
		if BlockTextures.far_trees(sp).is_empty():
			continue   # a pack tree (oak, birch): smoke_tree_pack checks its bare atlas
		var bare_ok := BlockTextures.far_trees(sp).size() == 3
		for l in BlockTextures.far_trees(sp):
			var bt: Texture2D = load(String(l["bare"])) if l.has("bare") else null
			var at: Texture2D = load(String(l["albedo"]))
			bare_ok = bare_ok and bt != null and bt.get_size() == at.get_size()
		t.check(bare_ok, "%s's far views each have a bare atlas the size of the leafy one" % sp)
	t.check(not (BlockTextures.far_trees("pine")[0] as Dictionary).has("bare"), "an evergreen's far view has no bare atlas")
	# A built tree, once a camera is known, goes to its far view's key; a
	# birch keeps its own.
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	t.get_root().add_child(ents)
	t.get_root().add_child(views)
	var pine := {"id": 7, "type": "tree", "species": "pine", "height": 14.0, "radius": 0.3, "pos": Vector3(3, 0, 3)}
	t.check(views._far_variants(pine).is_empty(), "with no camera yet a built tree keeps its parts at every distance")
	views._built_far = true
	var fv := views._far_variants(pine)
	t.check(fv.size() == 3, "with a camera a pine has its far views")
	var n := EntityViews._far_pick(pine, fv.size())
	t.check(n >= 0 and n < 3 and n == EntityViews._far_pick(pine, fv.size()), "a tree's far view is picked by its id, always the same")
	var picks := {}
	for i in 60:
		picks[EntityViews._far_pick({"id": i + 1}, 3)] = true
	t.check(picks.size() == 3, "the three far views are all used")
	var xf := views._far_tree_xf(pine, 16.0)
	t.check(absf(xf.basis.get_scale().y - 14.0 / 16.0) < 0.001, "a far tree quad is scaled to the tree's height")
	var look := views._impostor_look("pine#1")
	t.check(not look.is_empty() and look["material"] is ShaderMaterial, "a built tree's far look makes a material")
	t.check((look["material"] as ShaderMaterial).get_shader_parameter("has_bare") != true, "a pine's far look shows no bare picture")
	for key in ["elm#0", "alder#2", "beech#1", "wild_cherry#0", "oak", "birch"]:
		var bm: ShaderMaterial = views._impostor_look(key)["material"]
		t.check(bm.get_shader_parameter("has_bare") == true and bm.get_shader_parameter("bare_tex") is Texture2D,
			"%s's far look goes over to its bare picture as the leaves fall" % key)
	views.queue_free()
	ents.queue_free()
	OlderTrees.use(false)
