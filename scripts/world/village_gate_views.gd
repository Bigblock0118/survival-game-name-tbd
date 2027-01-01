class_name VillageGateViews
extends Node3D
## Draws a stone village's barred gate sliding smoothly down and up (Block,
## 2026-12-31: "the gate need to close smoothley"). The bars are blocks only
## while the gate is down (StoneVillages.work_gate); on the way, and for a moment
## after, one grille of the same look is drawn here instead. Up, it is out of
## sight in the stone of the gatehouse.
##
## Reads only the village records and sites, which every machine has, so it works
## the same on co-op clients. Visual only, and nothing is drawn or moved for a
## gate at rest.

const LOOK_EVERY_S := 0.5
const SHOW_M := 160.0
const HOLD_S := 0.6      # the grille stays this long after the bars stand, until the chunk is drawn with them
const EASE := 0.15       # the share of the way it takes to get going, and to settle

var authority: GameAuthority
var focus_node: Node3D
var material: Material   # the blocks' own, so the grille looks as the bars do
var _gates := {}         # village id -> {"node", "site", "gone", "down": 0 up to 1 down, "hold"}
var _timer := 0.0


func setup(a: GameAuthority, focus: Node3D, mat: Material) -> void:
	authority = a
	focus_node = focus
	material = mat


func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = LOOK_EVERY_S
		look(WorldOrigin.world_of(focus_node))
	for vid: String in _gates:
		move(vid, delta)


## The gates near `at`: those come into reach are added as they stand.
func look(at: Vector3) -> void:
	var all: Dictionary = authority.settlements.get("villages", {})
	for s: Dictionary in VillageSites.sites_of(authority.world):
		if not VillageSites.is_stone(s):
			continue
		var vid := str(s["id"])
		var rec: Dictionary = all.get(vid, {})
		var near: bool = bool(rec.get("built", false)) and at.distance_to(s["pos"]) <= SHOW_M
		if near and not _gates.has(vid):
			var node := MeshInstance3D.new()
			node.visible = false
			add_child(node)
			_gates[vid] = {"node": node, "site": s, "gone": null, "down": 1.0 if StoneVillages.coming_down(rec) else 0.0, "hold": 0.0}
		elif not near and _gates.has(vid):
			(_gates[vid]["node"] as Node).queue_free()
			_gates.erase(vid)


## Move one gate's grille on by `delta` seconds.
func move(vid: String, delta: float) -> void:
	var g: Dictionary = _gates[vid]
	var node: MeshInstance3D = g["node"]
	var rec: Dictionary = (authority.settlements.get("villages", {}) as Dictionary).get(vid, {})
	var to := 1.0 if StoneVillages.coming_down(rec) else 0.0
	var at: float = g["down"]
	if at == to and (to == 0.0 or int(rec.get("gate", 0)) == 1):
		g["hold"] = maxf(0.0, float(g["hold"]) - delta)
		if float(g["hold"]) <= 0.0:
			node.visible = false
		return
	g["hold"] = HOLD_S if to == 1.0 else 0.0
	g["down"] = move_toward(at, to, delta / StoneVillages.slide_s())
	var gone: Array = rec.get("gate_gone", [])
	if g["gone"] != gone:
		g["gone"] = gone.duplicate()
		node.mesh = grille(g["site"], gone, material)
	WorldOrigin.place(node, Vector3(StoneVillageLayout.gate(g["site"], StoneVillageLayout.loot_table())[0][0]) + Vector3(0, lift(g["down"]), 0))
	node.visible = true


## How high above its sill the grille hangs at `down` of the way: steady, with a
## soft start and stop.
static func lift(down: float) -> float:
	var d := clampf(down, 0.0, 1.0)
	var k: float
	if d < EASE:
		k = d * d / (2.0 * EASE)
	elif d > 1.0 - EASE:
		k = 1.0 - EASE - (1.0 - d) * (1.0 - d) / (2.0 * EASE)
	else:
		k = d - EASE / 2.0
	return StoneVillageLayout.GATE_H * (1.0 - k / (1.0 - EASE))


## The gate's bars as one mesh, without the `gone` ones, from its first block's
## corner.
static func grille(s: Dictionary, gone: Array, mat: Material) -> ArrayMesh:
	var bars := StoneVillageLayout.gate(s, StoneVillageLayout.loot_table())
	var blocks: Array = []
	for k in bars.size():
		if not k in gone:
			blocks.append([Vector3((bars[k][0] as Vector3i) - (bars[0][0] as Vector3i)), int(bars[k][1])])
	var mesh := ArrayMesh.new()
	if blocks.is_empty():
		return mesh
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ChunkMesher.shape_arrays(blocks))
	mesh.surface_set_material(0, mat)
	return mesh
