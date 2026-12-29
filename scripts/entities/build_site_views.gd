class_name BuildSiteViews
extends RefCounted
## How a big thing put up piece by piece is drawn (BuildSites; Block,
## question 109104 and the plan of 2026-12-29): what is set as it will look
## when the thing stands, and what is still to come as the same faces
## see-through (BuildPieces). Looks only: nothing here reads or changes game
## state.

const FAINT := Color(1.0, 1.0, 1.0, 0.1)      # what comes later
const NEXT := Color(1.0, 0.8, 0.3, 0.42)      # what goes in now


## The keys of site `e`: {"done": [...], "next": [...], "later": [...]}.
static func shown(e: Dictionary, keys: Array) -> Dictionary:
	var now := int(e.get("stage", 0))
	var did := HandMoves.done(e, int(e.get("hits", 0)), int(Crafting.current_stage(e).get("hits", 0)))
	var here: Array = e.get("set", [])
	var out := {"done": [], "next": [], "later": []}
	for k: String in keys:
		var w := k.split(":")
		if w.size() < 3:
			continue
		var i := int(w[1])
		if w[0] == "x":
			if now <= i:
				out["done"].append(k)
			continue
		if w[0] == "p" and now > int((BuildParts.sets(BuildParts.key(e), i)[int(w[2])] as Dictionary).get("until", now)):
			continue   # it is in its real place by now
		var on := i < now or (i == now and (here if w[0] == "p" else did).has(int(w[2])))
		out["done" if on else ("next" if i == now else "later")].append(k)
	return out


## Site `e` as it stands now, turned the way it faces, into `root`: a node for
## each piece, all sharing the recipe's meshes, so a stroke only makes nodes.
static func draw(ev: EntityViews, e: Dictionary, root: Node3D) -> void:
	if not BuildPieces.ready(ev, BuildParts.key(e)):
		var w := Later.new()
		w.views = ev
		w.site = e
		root.add_child(w)
		return
	var ps := BuildPieces.pieces(ev, BuildParts.key(e))
	var look := shown(e, ps.keys())
	var turn := Basis(Vector3.UP, float(e.get("yaw", 0.0)))
	for made: Array in [["done", Color(0, 0, 0, 0)], ["next", NEXT], ["later", FAINT]]:
		for k: String in look[made[0]]:
			add_piece(root, ps[k], made[1]).basis = turn


static func add_piece(root: Node3D, m: Mesh, ghost: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	if ghost.a > 0.0:
		mi.material_override = ghost_material(ghost)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


## Waits for a site's pieces to be cut, then draws it.
class Later extends Node3D:
	var views: EntityViews
	var site: Dictionary

	func _process(_dt: float) -> void:
		if BuildPieces.ready(views, BuildParts.key(site)):
			set_process(false)
			BuildSiteViews.draw(views, site, self)


## One see-through material for each tint, shared by every site.
static func ghost_material(c: Color) -> StandardMaterial3D:
	var key := BuildPieces.META + "_" + c.to_html()
	if not Engine.has_meta(key):
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = c
		Engine.set_meta(key, m)
	return Engine.get_meta(key)
