extends RefCounted
## Use the same known floodplain as smoke_floodplain, in a fresh region.
const REGION := preload("res://tests/smoke_floodplain.gd").REGION


static func run(t) -> void:
	var w := VoxelWorld.new()
	t.root.add_child(w)
	w.set_span(4, 2, 4, 2)
	w.keep_m = 10.0
	var at := Vector3(REGION.x + 0.5, 0, REGION.y + 0.5) * WorldGenerator.REGION
	w.generate(t.world.world_seed, true, [at])
	var found := Floodplains.nearest(w, Vector2(at.x, at.z))
	t.check(found.x != INF, "the floodplain jump finds the oxbow region")
	var marsh := {}
	for e in w.generated_entities:
		if e["type"] != "plant" or e["species"] not in ["rushes", "reeds"]:
			continue
		var p: Vector3 = e["pos"]
		var bank := Vector2i(floori(p.x), floori(p.z))
		if not WorldGenerator.on_floodplain(w, bank.x, bank.y):
			continue
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var water := bank + d
			if w.water_surface(water.x, water.y) >= 0 and w.flow_at(water.x, water.y) == Vector2.ZERO:
				marsh[e["species"]] = true
				break
	for species in ["rushes", "reeds"]:
		t.check(marsh.has(species), "%s grow beside still oxbow water on the floodplain" % species)
	w.queue_free()
