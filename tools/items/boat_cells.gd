extends SceneTree
## Writes the log raft's and hide boat's ground models (their cells, as
## RaftMeshes and HideBoatMeshes build them) to a JSON file, for
## tools/items/boat_cells.py to merge into assets/models/voxelized.json.
## godot --headless --path . -s res://tools/items/boat_cells.gd -- OUT.json


func _init() -> void:
	var out := "/tmp/boat_cells.json"
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	var all := {
		"log_raft": RaftMeshes.shape(5, 2.5, 0.15, Color(0.55, 0.42, 0.27)),
		"hide_boat": HideBoatMeshes.shape(4.5, 1.3, Color(0.76, 0.62, 0.43)),
	}
	var d := {}
	for id in all:
		var g: VoxelShapes = all[id]
		var lo := Vector3i(1 << 30, 1 << 30, 1 << 30)
		for k in g.cells:
			lo = lo.min(k)
		var cells := []
		for k in g.cells:
			var c: Color = g.cells[k]
			var q: Vector3i = k - lo
			cells.append([q.x, q.y, q.z, c.r8, c.g8, c.b8])
		cells.sort()
		d[id] = {"v": g.v, "o": [snappedf(lo.x * g.v, 0.001), snappedf(lo.y * g.v, 0.001), snappedf(lo.z * g.v, 0.001)],
			"c": cells, "src": "tools/items/boat_cells.gd"}
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	print("wrote ", out)
	quit()
