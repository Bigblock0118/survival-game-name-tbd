class_name WeedTufts
extends RefCounted
## Weed tufts drawn on weedy farm plots (Block, question 2243 (a),
## 2026-12-23: the player sees a plot needs weeding without reading it).
## TallGrassView draws them with its own tall grass tuft meshes: a tilled
## block with a plot record is laid out as a stand like a grass block's
## (`plots_in`, in the view's scan), and each time the column is drawn the
## stand shows only as many of its tufts, and as tall, as the plot's weeds
## have grown (`look`). A sown plot shows them among its crop. Numbers in
## data/soil.json "weeds" "tufts": `height` (the tufts' height share of tall
## grass at the first weeds and at full weeds) and `density` (how thick the
## stand is laid out, at full weeds).


static func cfg() -> Dictionary:
	return Weeds.cfg().get("tufts", {})


## The farm plots of chunk column cc whose top is open to the air:
## Vector2i(x, z) -> y of the tilled block. Read from the chunks' per-block
## data (a plot keeps its record there), so a column with no plots costs a
## look at each chunk's small data dictionary.
static func plots_in(world: VoxelWorld, cc: Vector2i) -> Dictionary:
	var out := {}
	world.chunk_at(Vector3i(cc.x, 0, cc.y))   # filled first, so `levels` knows its top
	for cy in world.levels(cc.x, cc.y):
		var c := world.chunk_at(Vector3i(cc.x, cy, cc.y))
		if c == null or c.data.is_empty():
			continue
		for key: int in c.data:
			if key >= ChunkData.CELL_KEY_BASE or not (c.data[key] as Dictionary).has(Farming.KEY):
				continue
			var x := cc.x * VoxelDefs.CHUNK + (key & 15)
			var z := cc.y * VoxelDefs.CHUNK + ((key >> 4) & 15)
			var y := cy * VoxelDefs.CHUNK + ((key >> 8) & 15)
			if Farming.is_tilled(world.get_block(x, y, z)) and world.get_block(x, y + 1, z) == VoxelDefs.AIR:
				out[Vector2i(x, z)] = y
	return out


## How a weed stand on plot (x, y, z) is drawn now: [height share of the
## tufts, share of its tufts shown], both 0 when its weeds don't show yet.
static func look(a: GameAuthority, x: int, y: int, z: int) -> Array:
	var weed := Weeds.at(a, Vector3i(x, y, z))
	if not Weeds.shows(weed):
		return [0.0, 0.0]
	var h: Array = cfg().get("height", [0.25, 0.75])
	return [lerpf(float(h[0]), float(h[1]), weed), clampf(weed, 0.0, 1.0)]


## The site density a weed stand is laid out with (its most tufts).
static func density() -> float:
	return clampf(float(cfg().get("density", 0.98)), 0.02, 0.98)
