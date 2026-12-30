class_name SpotAim
extends RefCounted
## Sweeping over the marked places of a piece worked by hand moves (HandMoves,
## question 109101), of a carcass being cut up (ButcheryCuts) or on a mortar,
## stone, quern or threshing floor (StationWork): which place
## the look line is on, and what a held left click does between two of them.
## One for the player (Player.spots); the host decides what a stroke does.

const OVER_S := 0.8         # s a tool stays on a patch that is done before it counts as a stroke (HandMoves.wear)
const LOST_S := 1.0         # s on none of the marks before a word about them

var _p: Player
var _id := -1            # the piece left click is held on, or -1
var _over_at := -1
var _over_t := 0.0       # seconds it has stayed on a patch that is done and wears thin
var _lost_t := 0.0       # seconds a held left click has been on none of its marks


func _init(p: Player) -> void:
	_p = p


## The hold is over, or on something else.
func let_go() -> void:
	_id = -1


## A stroke is about to land on a place.
func on_place() -> void:
	_lost_t = 0.0
	_over_at = -1


## The hands' move for a stroke at target `t`, or "" for the tool's own swing.
func move_of(t: Dictionary) -> String:
	if t.get("kind", "") != "entity":
		return ""
	var e := _p.entities.get_entity(int(t["id"]))
	if t.has("spot") and ButcheryCuts.applies(e):
		return ButcheryCuts.move_at(e, int(t["spot"]))
	return CraftStance.move_of(e)


## Is `e` a carcass the tool in hand can cut up?
func _cuts(e: Dictionary) -> bool:
	return ButcheryCuts.applies(e) and Butchery.can_butcher(_p.tool_id())


## Put the marked place under the look line in target `t` ("spot", -1 for
## none, and "over" on a patch that is done and wears). A sweep that slips off
## the piece for a moment while left click is held stays on it.
func aim(t: Dictionary, origin: Vector3, dir: Vector3) -> Dictionary:
	var held: bool = _p._lmb_down() or _p._applying.x >= 0
	if not held:
		_id = -1
		_lost_t = 0.0
	var id := int(t["id"]) if t.get("kind", "") == "entity" else -1
	var e := _p.entities.get_entity(id) if id >= 0 else {}
	if e.get("type", "") == "workpiece" and Workpieces.asks(_p.authority, _p.player_id, e):
		_id = -1
		return t   # an optional step to say yes or no to first: no marks yet
	if ClayForm.applies(e):
		return t   # one click a piece, not a sweep
	if not _marked(e):
		if _id < 0:
			return t
		id = _id
		e = _p.entities.get_entity(id)
		if not _marked(e) or not _near(e, origin, dir):
			_id = -1
			return t
		t = {"kind": "entity", "id": id, "distance": origin.distance_to(e["pos"]), "position": e["pos"], "normal": Vector3i.UP}
	_id = id if held else -1
	if held:
		_p.feedback.stance.keep(0.15)   # the hands stay at the work between strokes
	var got: Dictionary
	match str(e["type"]):
		"carcass":
			got = CarcassMarks.aim(e, origin, dir)
		"workpiece":
			got = HandMoveModels.aim(e, HandMoveModels.place(e), origin, dir)
		_:
			got = StationMarks.aim(e, origin, dir)
	t["spot"] = int(got.get("spot", -1))
	if got.has("over"):
		t["over"] = int(got["over"])
	t["position"] = got.get("pos", t["position"])
	return t


func _marked(e: Dictionary) -> bool:
	match str(e.get("type", "")):
		"carcass":
			return _cuts(e)
		"workpiece":
			return HandMoves.applies(e)
		"mortar", Pounding.TYPE:
			return StationWork.applies(e, Pounding.held_item(_p.authority, _p.player_id))
	return false


static func _near(e: Dictionary, origin: Vector3, dir: Vector3) -> bool:
	match str(e["type"]):
		"carcass":
			return CarcassMarks.near(e, origin, dir)
		"workpiece":
			return HandMoveModels.near(e, origin, dir)
	return StationMarks.near(e, origin, dir)


## The marks of `e` in `im`, for the highlight.
func draw(im: ImmediateMesh, e: Dictionary, aimed: int) -> void:
	match str(e.get("type", "")):
		"carcass":
			CarcassMarks.draw_marks(im, e, _p.eye_position(), aimed)
		"workpiece":
			HandMoveModels.draw_marks(im, e, HandMoveModels.place(e), aimed)
		_:
			StationMarks.draw_marks(im, e, aimed)


## Holding left click with the aim on none of the marks: after a second say
## what to do, once a hold. On a patch that is done already it counts as
## working it too long (question 109103).
func between(delta: float) -> void:
	var target := _p.target
	if target.has("over"):
		_lost_t = 0.0
		if int(target["over"]) != _over_at:
			_over_at = int(target["over"])
			_over_t = 0.0
		_over_t += delta
		if _over_t >= OVER_S:
			_over_t = 0.0
			var t := {"kind": "entity", "id": int(target["id"]), "spot": _over_at, "over": true, "position": target["position"], "normal": Vector3i.UP}
			var move := move_of(t)
			var res := _p.authority.request_swing(_p.player_id, t)
			if res.get("ok", false):
				if not _p.feedback.craft_swing(move, res, t, 0.4):
					_p.feedback.on_swing(res, t, 0.4)
				_p._last_hl_key = ""
		return
	_over_at = -1
	var was := _lost_t
	_lost_t += delta
	if was < LOST_S and _lost_t >= LOST_S:
		var what := str({"carcass": "carcass", "workpiece": "piece", "mortar": "mortar"}.get(str(_p.entities.get_entity(int(target["id"])).get("type", "")), "heap"))
		_p.authority.feedback.emit(_p.player_id, "Aim at the gold mark on the %s and sweep along from there." % what)


## How far a piece or carcass is, so its marks are drawn again when a stroke
## lands (a co-op client's a moment later, a friend's too).
func state(id: int) -> int:
	var e := _p.entities.get_entity(id)
	if e.get("type", "") == "carcass":
		return int(e.get("step", 0)) * 1000 + int(e.get("work", 0)) * 10
	if StationWork.station(e) != "":
		return hash([StationWork.done(e), StationWork.places(e).size()])
	return int(e.get("stage", 0)) * 1000 + int(e.get("hits", 0)) * 10 + int(e.get("lay", 0))
