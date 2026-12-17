class_name RemotePlayers
extends Node3D
## Co-op: draws every other player (M6 co-op playtest). Each is a PlayerModel
## in what they wear, with their body, eased toward where the authority (or
## the host's updates, on a client) says they stand, and their name above
## them in their map colour. Visual only: nothing here changes state.

const EASE := 12.0

var authority: GameAuthority
var local_pid := 1
var _shown := {}   # pid -> {"node": Node3D, "key": String}


func setup(a: GameAuthority) -> void:
	authority = a


func _process(delta: float) -> void:
	if authority == null:
		return
	for pid in _shown.keys():
		if pid == local_pid or not authority.players.has(pid):
			(_shown[pid]["node"] as Node3D).queue_free()
			_shown.erase(pid)
	for pid in authority.players:
		if pid == local_pid:
			continue
		var p: Dictionary = authority.players[pid]
		var inv: Dictionary = p["inv"]
		var body := str(p.get("body", "male"))
		var key := body + str(Inventory.worn_ids(inv))
		var s: Dictionary = _shown.get(pid, {})
		if s.is_empty() or s["key"] != key:
			var at: Vector3 = p["pos"]
			if not s.is_empty():
				at = (s["node"] as Node3D).position
				(s["node"] as Node3D).queue_free()
			s = {"node": _build(pid, p, inv, body), "key": key}
			(s["node"] as Node3D).position = at
			_shown[pid] = s
		var n: Node3D = s["node"]
		var target: Vector3 = p["pos"]
		n.position = target if n.position.distance_to(target) > 4.0 else n.position.lerp(target, clampf(delta * EASE, 0.0, 1.0))
		var model: Node3D = n.get_node("PlayerModel")
		# The camera looks down -Z at yaw 0; the model faces +Z.
		model.rotation.y = lerp_angle(model.rotation.y, float(p.get("yaw", 0.0)) + PI, clampf(delta * EASE, 0.0, 1.0))
		var asleep := bool((p["vitals"] as Dictionary).get("asleep", false))
		model.rotation.x = -PI * 0.5 if asleep else 0.0
		model.position.y = 0.15 if asleep else 0.0


func _build(pid: int, p: Dictionary, inv: Dictionary, body: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Player%d" % pid
	root.add_child(PlayerModel.build(Inventory.worn_ids(inv), Callable(), body))
	var tag := Label3D.new()
	tag.text = str(p.get("name", "Player %d" % pid))
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position = Vector3(0, 2.05, 0)
	tag.pixel_size = 0.004
	tag.font_size = 48
	tag.outline_size = 10
	tag.modulate = Maps.player_color(pid)
	tag.no_depth_test = false
	root.add_child(tag)
	add_child(root)
	return root
