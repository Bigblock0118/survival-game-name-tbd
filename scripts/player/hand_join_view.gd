class_name HandJoinView
extends Node3D
## The piece held up in both hands while R is held, for joins worked by hand
## moves (HandMoves; Block, 2026-12-28, question 109101): the left hand holds
## it across the view, and the mouse or the pad's stick moves the working
## hand over it instead of turning the head, from one marked place to the
## next. A child of the camera; the parts in the hands are hidden meanwhile
## (ActionFeedback.show_joint). Looks and aim only: the place aimed at goes
## to the authority with the swing (request_hand_work).

const AT := Vector3(0.0, -0.1, -0.52)   # the middle of the piece, before the camera
const TILT := 52.0                        # degrees its top is turned up toward the eye
const SPAN_M := 0.44                      # how wide the longest rod is drawn
const LIFT := 0.07                        # a head on its haft held higher, clear of the crosshair box
const LIFT_ALL := 0.17                    # a skin, a net or a basket, as deep as it is wide, higher still
const TILT_ALL := 66.0                    # and turned further, for the eye meets it from less far above
const REACH := Vector2(0.34, 0.2)         # how far from the middle the hand goes
const LOOK_S := 0.15                      # how often what the hands hold is read again

var piece := {}      # HandAssembly.moving_piece, {} when nothing is worked
var _point := Vector2.ZERO
var _spot := -1
var _sig := ""
var _shown := ""
var _t := 0.0
var _body: MeshInstance3D
var _head: MeshInstance3D
var _marks: MeshInstance3D
var _glue: Node3D
var _glue_mats := {}
var _im: ImmediateMesh
var _tool: Node3D
var _tool_id := ""


func _init() -> void:
	name = "HandJoinView"
	visible = false
	_body = _part()
	_head = _part()
	_marks = _part()
	_glue = Node3D.new()
	add_child(_glue)
	_im = ImmediateMesh.new()
	_marks.mesh = _im
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = true
	_marks.material_override = mat


func _part() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Is a piece held up now (the view stays still and the hand moves)?
func working() -> bool:
	return not piece.is_empty()


## The place the hand is on, or -1.
func spot() -> int:
	return _spot


## Where the piece is drawn, before the camera.
func place() -> Transform3D:
	var longest := 0.1
	var rods: Array = HandMoves.craft(str(piece.get("recipe", ""))).get("rods", [])
	for r in rods:
		longest = maxf(longest, float(r["len"]))
	if rods.is_empty():   # a skin, a net or a basket: all of it in view
		var h := HandMoveModels.half(piece)
		longest = maxf(maxf(h.x, h.z) * 2.0, h.y * 1.8)
	if PieceMoveModels.handles(piece):
		var s := PieceMoveModels.size(piece)
		longest = maxf(s.x * 2.0, s.y * 4.0)   # a tall one is held smaller, so its top is in reach
	var k := SPAN_M / longest
	var at := AT + Vector3(0.0, LIFT if PieceMoveModels.handles(piece) else _raised(), 0.0)
	return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(TILT_ALL if _raised() > 0.0 else TILT)).scaled(Vector3(k, k, k)), at)


## How much higher the piece and the reach over it are, for a whole skin, net
## or basket: at the usual height the crosshair box would cover half of it.
func _raised() -> float:
	var rods: Array = HandMoves.craft(str(piece.get("recipe", ""))).get("rods", [])
	return LIFT_ALL if rods.is_empty() and not PieceMoveModels.handles(piece) else 0.0


## The hand's place before the camera.
func hand_at() -> Vector3:
	return Vector3(_point.x, AT.y + _raised() + _point.y, AT.z)


## Move the hand by a turn of the view (radians right and down).
func nudge(turn: Vector2) -> void:
	_point += Vector2(turn.x, -turn.y) * absf(AT.z)
	_point = _point.clamp(-REACH, REACH)


## Read the hands again before the next frame (after a swing).
func refresh() -> void:
	_t = 0.0


## Every frame: `on` while R is held for it.
func step(a: GameAuthority, pid: int, on: bool, fb: ActionFeedback, delta: float) -> void:
	if not on and piece.is_empty():
		_t = 0.0
		return
	_t -= delta
	if not on or _t <= 0.0:
		_t = LOOK_S
		var was := working()
		piece = HandAssembly.moving_piece(a, pid) if on else {}
		visible = working()
		if working() and not was:
			_point = _over(HandMoves.next_spot(piece["spots"], int(piece["n"])))   # it starts where the work does
	if not working():
		_sig = ""
		_spot = -1
		fb.show_joint(false)
		return
	var sig := "%s:%d:%s:%s:%s:%s" % [piece["recipe"], int(piece["stage"]), str(piece["spots"]), str(piece["worked"]), str(piece["src"]["item"]), piece.has("glued")]
	var xf := place()
	if sig != _sig:
		_sig = sig
		_shown = ""
		_body.mesh = HandMoveModels.mesh(piece)
		_body.transform = xf
		var h := HandMoveModels.head(piece)
		_head.visible = not h.is_empty()
		if not h.is_empty():
			_head.mesh = h["mesh"]
			_head.transform = xf * (h["xf"] as Transform3D)
		for c in _glue.get_children():
			_glue.remove_child(c)
			c.queue_free()
		GlueBead.add(_glue, piece, xf, _glue_mats)
		_show_tool(str(piece["tool"]))
	var got := HandMoveModels.aim(piece, xf, Vector3.ZERO, hand_at().normalized())
	_spot = int(got.get("spot", -1))
	var shown := "%d:%s" % [_spot, str(_point.snapped(Vector2(0.004, 0.004)))]
	if shown != _shown:
		_shown = shown
		_im.clear_surfaces()
		HandMoveModels.draw_marks(_im, piece, xf, _spot, hand_at())
	if _tool != null:
		_tool.position = hand_at() + Vector3(0.035, -0.01, 0.05)
	fb.show_joint(true, hand_at(), _raised())


## Where the hand is over spot `k`.
func _over(k: int) -> Vector2:
	var pts := HandMoveModels.spots(piece)
	if k < 0 or k >= pts.size():
		return Vector2.ZERO
	var p := place() * pts[k]
	p *= AT.z / p.z
	return Vector2(p.x, p.y - AT.y - _raised()).clamp(-REACH, REACH)


## The flake or knife doing the cutting, in the working hand.
func _show_tool(id: String) -> void:
	if id == _tool_id:
		return
	_tool_id = id
	if _tool != null:
		_tool.queue_free()
		_tool = null
	if id == "" or id == ToolDefs.HAND:
		return
	_tool = HeldModels.in_hand(id, 0.11, 0.2, -35.0, 50.0)
	if _tool != null:
		for mi in _tool.find_children("*", "GeometryInstance3D", true, false):
			(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_tool)
