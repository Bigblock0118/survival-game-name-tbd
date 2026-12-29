class_name ChannelHints
extends RefCounted
## What the box under the crosshair says of water in ground the player dug
## (Block, question 116203; WaterRaces): how it runs, or how to make it run.


## Block (x, y, z) is water in ground dug by the player, not the world's own
## stream, pond or a dam's pool.
static func is_dug(w: VoxelWorld, x: int, y: int, z: int) -> bool:
	return w.has_column_data() and w.in_map_xz(x, z) and w.water_surface(x, z) < 0 and y <= w.gen_height(x, z) \
		and WaterFlow._wet(w, Vector3i(x, y, z))


## One sentence on it, "" for other water.
static func line(w: VoxelWorld, x: int, y: int, z: int) -> String:
	if not is_dug(w, x, y, z):
		return ""
	if w.spill_at(x, z) > 0.0 and w.spill_info(x, z).y >= 0.5:
		return "Falls here: the best place for a wheel."
	var v := w.flow_at(x, z).length()
	if v < 0.05:
		return "Still. Lead its far end somewhere lower and it runs."
	return "Runs slowly." if v < 0.4 else ("Runs steadily." if v < 0.7 else "Runs fast.")
