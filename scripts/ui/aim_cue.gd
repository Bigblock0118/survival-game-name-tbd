class_name AimCue
extends Control
## The aim tension cue (Block, 2026-12-28): while a spear or stick is drawn back
## or a bow is drawn, four small ticks close in on the crosshair as it comes to
## full draw. Aimed at an animal they also tell the range: closed with a dot in
## the middle is a sure hit, held a little apart is a chancier one, and faded is
## out of reach. Visual only.

const WIDE := 20.0      # ticks this far from the middle as the draw starts
const CLOSE := 9.0      # and this near at full draw on a sure hit
const MISS := 8.0       # this much further apart at the chanciest
const TICK := 4.0

var player: Player
var _gap := WIDE
var _dot := false
var _far := false


func _init() -> void:
	name = "AimCue"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


func _process(_delta: float) -> void:
	if player == null:
		return
	var ready := player.throw_windup.readiness(player)
	visible = ready >= 0.0
	if not visible:
		return
	var at := AimCue.aim(player.authority, player.player_id, player.eye_position(), player.look_dir())
	_gap = AimCue.gap(ready, float(at["chance"]))
	_dot = ready >= 1.0 and bool(at["on"]) and not bool(at["far"]) and float(at["chance"]) >= 1.0
	_far = bool(at["far"])
	queue_redraw()


func _draw() -> void:
	var mid := (size * 0.5).floor()
	var a := 0.35 if _far else 0.85
	for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var from: Vector2 = mid + (d as Vector2).normalized() * _gap
		var to: Vector2 = mid + (d as Vector2).normalized() * (_gap + TICK)
		draw_line(from, to, Color(0, 0, 0, a * 0.7), 3.0)
		draw_line(from, to, Color(1, 1, 1, a), 1.5)
	if _dot:
		draw_circle(mid, 2.5, Color(0, 0, 0, 0.6))
		draw_circle(mid, 1.5, Color(1, 1, 1, 0.95))


## How far out the ticks sit at `ready` (0 to 1) drawn, on a shot with
## `chance` of hitting.
static func gap(ready: float, chance: float) -> float:
	return lerpf(WIDE, CLOSE + MISS * (1.0 - clampf(chance, 0.0, 1.0)), clampf(ready, 0.0, 1.0))


## What the held throw or shot would meet along `dir`: "on" an animal, "far"
## (on the line but out of reach) and the "chance" of hitting it (1 with none).
static func aim(a: GameAuthority, pid: int, eye: Vector3, dir: Vector3) -> Dictionary:
	var res := {"on": false, "far": false, "chance": 1.0}
	var st = Inventory.held(a.inventory(pid))
	if st == null:
		return res
	var tool_id := str(st["item"])
	var rng := Hunting.reach_m(tool_id)
	if rng <= 0.0:
		return res
	var kind := "shoot" if Hunting.can_shoot(tool_id) else "throw"
	var d := Wind.deflect(a.clock.hours, dir, kind, Weather.place(a.world, a.players[pid]["pos"])) if a.clock != null else dir.normalized()
	var ground := VoxelRaycast.cast(a.world, eye, d, rng * 2.0)
	var best: float = float(ground["distance"]) if ground.get("hit", false) else rng * 2.0
	var target := {}
	var slack := float(Hunting.cfg().get("aim_slack_m", 0.25))
	for e in a.entities.typed_shared("animal"):
		var hit = Animals.aabb_of(e).grow(slack).intersects_ray(eye, d)
		if hit != null and (hit as Vector3).distance_to(eye) < best:
			best = (hit as Vector3).distance_to(eye)
			target = e
	if target.is_empty():
		return res
	res["on"] = true
	if best > rng:
		res["far"] = true
		res["chance"] = 0.0
	else:
		res["chance"] = Hunting.hit_chance(tool_id, best, str(target["state"]) in ["flee", "hunt"])
	return res
