class_name BuildPreview
extends Node3D
## The see-through copy of a big thing the player chose to build (BuildSites),
## where a right click would start it: green when it can stand there, red when
## it can't. PlaceGhost works out the place and the reason; the shape is the
## finished thing's own faces (BuildSiteViews). Looks only.

const TINT := 0.3

var _views: EntityViews
var _player: Player
var _shown := ""


func setup(views: EntityViews, player: Player) -> void:
	name = "BuildPreview"
	_views = views
	_player = player
	visible = false


func _process(_dt: float) -> void:
	var g := _player.place_ghost()
	visible = str(g.get("kind", "")) == "site"
	if not visible:
		return
	if not BuildSiteViews.ready(_views, str(g["layout"])):
		visible = false
		return
	var good := bool(g["ok"])
	var key := "%s:%s" % [g["layout"], good]
	if key != _shown:
		_shown = key
		for n in get_children():
			n.queue_free()
		var c := OutlineColours.ok() if good else OutlineColours.no()
		var ps := BuildSiteViews.pieces(_views, str(g["layout"]))
		for k: String in ps:
			if k.begins_with("x:"):
				continue   # a stand, not part of it
			BuildSiteViews.add_piece(self, ps[k], Color(c.r, c.g, c.b, TINT))
	basis = Basis(Vector3.UP, float(g["yaw"]))
	WorldOrigin.place(self, g["pos"])
