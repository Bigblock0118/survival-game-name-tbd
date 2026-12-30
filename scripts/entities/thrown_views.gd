class_name ThrownViews
extends Node3D
## Draws a thrown spear or throwing stick on its way (Block, 2026-12-28:
## throwing had nothing to see between the hand and the ground). The throw is
## already decided when its result arrives; this only shows it: from the
## thrower's hand to where it flew, point first (a throwing stick turning end
## over end), and on down to the ground, where the item on the ground is drawn
## once it gets there. Works from the result alone, so it is the same for your
## own throw, the host's answer to yours and another player's. Visual only.
## A harpoon on a line is drawn by HarpoonLineViews.

var authority: GameAuthority
var player: Player
var entity_views: EntityViews
var _flights: Array = []


func setup(a: GameAuthority, p: Player, views: EntityViews) -> void:
	name = "ThrownViews"
	authority = a
	player = p
	entity_views = views


## The result `res` of pid's request_throw.
func show_throw(pid: int, res: Dictionary) -> void:
	var item := str(res.get("thrown", ""))
	if item == "" or not res.has("fly_end") or not authority.players.has(pid) or HarpoonLines.is_line_tool(StoneLooks.split(item)[0]):
		return
	var model := HeldModels.build(item, PlayerModel.material)
	if model == null:
		return
	model.rotation = Vector3.ZERO   # its shaft along +Y, the point up
	var node := Node3D.new()
	node.add_child(model)
	add_child(node)
	var from := _hand_of(pid)
	var to: Vector3 = res["fly_end"]
	if res.has("target"):
		to += Vector3(0, 0.45, 0)   # into the body, not at its feet
	var cfg: Dictionary = GameData.motions().get("throw_flight", {})
	var speed := maxf(1.0, float(cfg.get("speed_mps", 22.0)))
	var flight := {
		"node": node, "from": from, "to": to, "t": 0.0,
		"s": maxf(float(cfg.get("min_s", 0.15)), from.distance_to(to) / speed),
		"rise": from.distance_to(to) * float(cfg.get("arc", 0.035)),
		"spin": StoneLooks.split(item)[0] == "throwing_stick",
		"id": int(res.get("landed", -1)),
	}
	# Short of anything to hit, it drops from the end of its reach.
	var land: Vector3 = res.get("land", to)
	flight["down"] = Vector3(land.x, land.y + 0.05, land.z)
	flight["fall_s"] = sqrt(maxf(0.0, to.y - land.y - 0.5) * 2.0 / 9.8)
	if flight["id"] >= 0 and entity_views != null:
		entity_views.set_in_flight(flight["id"], true)
	_flights.append(flight)
	_place(flight)
	if res.has("target") and authority.entities != null:
		flight["hit"] = int(res["target"])   # it reels as the spear arrives
		WoundLook.hold(authority.entities, int(res["target"]), float(flight["s"]) + 1.0)


## Where pid's throwing hand is when it lets go.
func _hand_of(pid: int) -> Vector3:
	if player != null and pid == player.player_id and player.is_inside_tree():
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			var at_v: Array = (GameData.motions().get("throw_flight", {}) as Dictionary).get("from", [0.6, -0.25, -1.15])
			return WorldOrigin.world_of(cam) + cam.global_basis * Vector3(float(at_v[0]), float(at_v[1]), float(at_v[2]))
	var p: Dictionary = authority.players[pid]
	var yaw := float(p.get("yaw", 0.0))
	var ahead := Vector3(-sin(yaw), 0, -cos(yaw))
	return (p["pos"] as Vector3) + Vector3(0, 1.6, 0) + ahead * 0.5 + ahead.cross(Vector3.UP) * 0.3


## How many are in the air (tests).
func in_air() -> int:
	return _flights.size()


func _process(delta: float) -> void:
	for i in range(_flights.size() - 1, -1, -1):
		var f: Dictionary = _flights[i]
		f["t"] = float(f["t"]) + delta
		if f.has("hit") and float(f["t"]) >= float(f["s"]):
			WoundLook.release(authority.entities, int(f["hit"]))
			f.erase("hit")
		if float(f["t"]) >= float(f["s"]) + float(f["fall_s"]):
			(f["node"] as Node3D).queue_free()
			_flights.remove_at(i)
			if int(f["id"]) >= 0 and entity_views != null:
				entity_views.set_in_flight(int(f["id"]), false)
		else:
			_place(f)


## Where a flight is `t` seconds in: along a shallow arc to its end, then
## falling to the ground.
static func at(f: Dictionary, t: float) -> Vector3:
	var s := float(f["s"])
	if t < s:
		var k := t / s
		return (f["from"] as Vector3).lerp(f["to"], k) + Vector3(0, float(f["rise"]) * 4.0 * k * (1.0 - k), 0)
	var fall := clampf((t - s) / maxf(0.001, float(f["fall_s"])), 0.0, 1.0)
	var to: Vector3 = f["to"]
	var down: Vector3 = f["down"]
	return Vector3(lerpf(to.x, down.x, fall), lerpf(to.y, down.y, fall * fall), lerpf(to.z, down.z, fall))


func _place(f: Dictionary) -> void:
	var t := float(f["t"])
	var here := at(f, t)
	var way := at(f, t + 0.03) - here
	if way.length() < 0.001:
		way = here - at(f, maxf(0.0, t - 0.03))
	var node: Node3D = f["node"]
	WorldOrigin.place(node, here)
	if way.length() < 0.001:
		return
	var turn := Basis(Quaternion(Vector3.UP, way.normalized()))
	if bool(f["spin"]):
		var side := way.cross(Vector3.UP)
		if side.length() > 0.001:
			turn = Basis(side.normalized(), -t * 22.0) * turn
	node.basis = turn
