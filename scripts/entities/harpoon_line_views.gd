class_name HarpoonLineViews
extends Node3D
## Draws the line of a harpoon fast in an animal (HarpoonLines; Kyle,
## 2026-12-24): a thin rope from the holder's hands to the animal, sagging
## when slack and drawn straight when the animal pulls at its end. Reads
## only the player dicts ("line_to") and the animals, so it works the same on
## co-op clients. Visual only.
##
## Few players ever hold a line, so each frame it looks at the players (not
## the animals) and draws at most one line each, as SEGMENTS boxes that share
## one mesh and one material.

const SEGMENTS := 8
## Thicker than a real line (about a centimetre) so it reads at 15 m.
const THICK_M := 0.028
## How far the slack line hangs at its middle, per metre of line let out
## beyond the straight distance.
const SAG_PER_M := 0.35
const ROPE := Color(0.66, 0.58, 0.42)

var authority: GameAuthority
var focus_node: Node3D
var _lines := {}   # pid -> Node3D holding its segments
static var _mesh: BoxMesh
static var _mat: StandardMaterial3D


func setup(a: GameAuthority, focus: Node3D) -> void:
	authority = a
	focus_node = focus


static func _shared() -> void:
	if _mesh == null:
		_mesh = BoxMesh.new()
		_mesh.size = Vector3.ONE
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.albedo_color = ROPE
		_mat.roughness = 0.95


## Where the line leaves the holder: about chest height, a little ahead.
static func hand_at(p: Dictionary) -> Vector3:
	var pos: Vector3 = p["pos"]
	var yaw := float(p.get("yaw", 0.0))
	return pos + Vector3(0, 1.2, 0) + Vector3(-sin(yaw), 0, -cos(yaw)) * 0.35


## The points of a line from `from` to `to` that has `length` metres let
## out: a shallow sag below the straight line, none once it is taut.
static func points(from: Vector3, to: Vector3, length: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var sag := maxf(0.0, length - from.distance_to(to)) * SAG_PER_M
	for i in SEGMENTS + 1:
		var t := float(i) / SEGMENTS
		out.append(from.lerp(to, t) + Vector3(0, -sag * 4.0 * t * (1.0 - t), 0))
	return out


func _process(_dt: float) -> void:
	if authority == null:
		return
	var seen := {}
	for pid in authority.players:
		var p: Dictionary = authority.players[pid]
		if not p.has("line_to"):
			continue
		var e := authority.entities.get_entity(int(p["line_to"]))
		if e.is_empty() or not e.has("line"):
			continue
		seen[pid] = true
		var from := hand_at(p)
		if focus_node is Player and int(pid) == (focus_node as Player).player_id:
			from = focus_node.global_position + Vector3(0, 1.2, 0)
		var to: Vector3 = (e["pos"] as Vector3) + Vector3(0, Animals.size_of(e).y * 0.5, 0)
		_draw(int(pid), points(from, to, float((e["line"] as Dictionary).get("len", 0.0))))
	for pid in _lines.keys():
		if not seen.has(pid):
			(_lines[pid] as Node3D).queue_free()
			_lines.erase(pid)


func _draw(pid: int, pts: PackedVector3Array) -> void:
	_shared()
	if not _lines.has(pid):
		var root := Node3D.new()
		root.name = "harpoon_line_%d" % pid
		for i in SEGMENTS:
			var mi := MeshInstance3D.new()
			mi.mesh = _mesh
			mi.material_override = _mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
		add_child(root)
		_lines[pid] = root
	var root2: Node3D = _lines[pid]
	for i in SEGMENTS:
		var a := pts[i]
		var b := pts[i + 1]
		var mi := root2.get_child(i) as MeshInstance3D
		var len := a.distance_to(b)
		if len < 0.001:
			mi.visible = false
			continue
		mi.visible = true
		var mid := (a + b) * 0.5
		var z := (b - a) / len
		var x := z.cross(Vector3.UP)
		if x.length() < 0.001:
			x = z.cross(Vector3.RIGHT)
		x = x.normalized()
		var y := x.cross(z).normalized()
		mi.transform = Transform3D(Basis(x * THICK_M, y * THICK_M, z * len), mid)
