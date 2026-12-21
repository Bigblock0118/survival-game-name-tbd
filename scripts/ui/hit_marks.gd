class_name HitMarks
extends Control
## Where a hit came from (asked for by Block, 2026-12-21, question 1112): a
## red mark at the screen edge toward whatever threw you, for about a second.
## Only a view, over the HUD with `HurtEffects`: it takes the knockback's push
## (`Knockback`, which the authority sends to the host's player and to a co-op
## client alike as `player_pushed`) and points back along it, so a wolf biting
## from behind shows a mark at the bottom, a fire to your left one on the left.
## Harm with no push (bee stings, arrows, hunger, a cave-in from above) shows
## none. Marks follow the view as you turn (`step` is given the player's yaw),
## and are drawn in screen space inside the window's content scale, so they
## grow with the HUD size and the screen height like the rest of the HUD.
## Numbers: data/survival.json "hurt_look" mark_*.

const RINGS := 8   # slices a mark is drawn in, across its width
const OUTER := 0.985   # a mark's outer edge, as a share of half the screen
const INNER := 0.80   # and its inner edge

## The marks showing: {"dir": Vector3 (flat, toward the attacker), "age": s}.
var marks: Array = []
var _yaw := 0.0   # the view's yaw at the last `step`


func _init() -> void:
	name = "HitMarks"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


static func cfg() -> Dictionary:
	return GameData.survival_cfg("hurt_look")


## Which way the attacker lies, flat, for a push that threw the player: the
## opposite way. ZERO when the push has no side to it.
static func attacker_dir(push: Vector3) -> Vector3:
	var flat := Vector3(-push.x, 0.0, -push.z)
	if flat.length() < 0.01:
		return Vector3.ZERO
	return flat.normalized()


## Where on the screen `dir` (a flat world direction) points for a view
## turned to `yaw`: x to the right, y down, so straight ahead is (0, -1).
static func screen_dir(dir: Vector3, yaw: float) -> Vector2:
	var local := Basis(Vector3.UP, -yaw) * dir
	return Vector2(local.x, local.z)


## A hit threw the player by `push`: show a mark toward the attacker, or
## renew the one already showing that way.
func add_push(push: Vector3) -> void:
	var dir := attacker_dir(push)
	if dir == Vector3.ZERO:
		return
	var c := cfg()
	var near := deg_to_rad(float(c["mark_merge_deg"]))
	for m in marks:
		if (m["dir"] as Vector3).angle_to(dir) <= near:
			m["dir"] = dir
			m["age"] = 0.0
			return
	if marks.size() >= int(c["mark_max"]):
		marks.pop_front()
	marks.append({"dir": dir, "age": 0.0})
	visible = true


## Every frame with the player's yaw: age the marks, drop the old ones.
func step(delta: float, yaw: float) -> void:
	if marks.is_empty():
		return
	var life := maxf(0.05, float(cfg()["mark_s"]))
	for i in range(marks.size() - 1, -1, -1):
		marks[i]["age"] = float(marks[i]["age"]) + delta
		if float(marks[i]["age"]) >= life:
			marks.remove_at(i)
	_yaw = yaw
	visible = not marks.is_empty()
	queue_redraw()



## How strong a mark of `age` seconds is (0..1): full at first, fading out.
static func strength(age: float) -> float:
	var life := maxf(0.05, float(cfg()["mark_s"]))
	var x := clampf(1.0 - age / life, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)   # smooth ease out


## Forget every mark (a respawn, a loaded save).
func reset() -> void:
	marks.clear()
	visible = false


func _draw() -> void:
	for q in quads(marks, size, _yaw):
		draw_polygon(q["pts"], q["cols"])


## The slices to draw for `marks` on a screen `view` big, for a view turned to
## `yaw`: each {"pts", "cols"} is one quad, bright on the screen's edge and
## clear toward the middle, thinning out toward the mark's two ends.
static func quads(shown: Array, view: Vector2, yaw: float) -> Array:
	var out := []
	var half := view * 0.5
	if shown.is_empty() or half.x <= 1.0 or half.y <= 1.0:
		return out
	var c := cfg()
	var width := deg_to_rad(float(c["mark_width_deg"]))
	var peak := float(c["mark_alpha"])
	for m in shown:
		var a := peak * strength(float(m["age"]))
		if a <= 0.01:
			continue
		var d := screen_dir(m["dir"], yaw)
		if d.length() < 0.0001:
			continue
		# Ellipse angle that points along `d` from the screen's middle, so the
		# mark sits right on a wide screen too.
		var centre := atan2(d.y / half.y, d.x / half.x)
		for i in RINGS:
			var u0 := float(i) / RINGS * 2.0 - 1.0
			var u1 := float(i + 1) / RINGS * 2.0 - 1.0
			var t0 := centre + u0 * width * 0.5
			var t1 := centre + u1 * width * 0.5
			var f0 := a * cos(u0 * PI * 0.5)
			var f1 := a * cos(u1 * PI * 0.5)
			out.append({"pts": PackedVector2Array([_ring(half, half, t0, OUTER), _ring(half, half, t1, OUTER),
				_ring(half, half, t1, INNER), _ring(half, half, t0, INNER)]),
				"cols": PackedColorArray([Color(0.85, 0.06, 0.04, f0), Color(0.85, 0.06, 0.04, f1),
				Color(0.85, 0.06, 0.04, 0.0), Color(0.85, 0.06, 0.04, 0.0)])})
	return out


static func _ring(mid: Vector2, half: Vector2, t: float, share: float) -> Vector2:
	return mid + Vector2(cos(t) * half.x * share, sin(t) * half.y * share)
