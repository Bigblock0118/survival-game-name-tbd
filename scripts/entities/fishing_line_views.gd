class_name FishingLineViews
extends Node3D
## Draws each player's fishing line (LineFishing; docs/design/line-fishing.md):
## the cord from the pole's tip or the hand to the bark float, the float bobbing,
## dipping at a nibble and going under at a bite, rings and splashes on the
## water, and the pole bending. Reads only the player dicts ("fishing"), so it is
## the same for the others in co-op. Looks and sounds only.

const FLY_S := 0.55      # the float's flight out
const LINE_M := 0.012
const FIGHT_BEND := 0.55 # how far a pole is bowed by any fish on it; the strain adds the rest
const BARK := Color(0.45, 0.3, 0.19)
const PALE := Color(0.93, 0.88, 0.74)
const RING := Color(0.86, 0.93, 0.95, 0.55)
const RING_S := 0.9
const RINGS := 3         # at once per line

var authority: GameAuthority
var player: Player
var remote: RemotePlayers
var sounds: AnimalSounds   # splashes; null in tests
var _out := {}   # pid -> {"root", "float", "from", "t", "ph", "at", "dip", "bend", "ring", "next"}
static var _mats := {}
static var _box: BoxMesh


func setup(a: GameAuthority, p: Player, others: RemotePlayers, animals: AnimalSounds = null) -> void:
	authority = a
	player = p
	remote = others
	sounds = animals
	process_priority = 100   # after the hands have moved, so the cord meets the pole


static func _mat(c: Color) -> StandardMaterial3D:
	if not _mats.has(c):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.9
		if c.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mats[c] = m
	return _mats[c]


static func _part(root: Node3D, size: Vector3, at: Vector3, c: Color) -> MeshInstance3D:
	if _box == null:
		_box = BoxMesh.new()
		_box.size = Vector3.ONE
	var mi := MeshInstance3D.new()
	mi.mesh = _box
	mi.material_override = _mat(c)
	mi.scale = size
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


## A bark float: a stubby block of bark with a peeled peg through it.
static func make_float() -> Node3D:
	var f := Node3D.new()
	_part(f, Vector3(0.1, 0.09, 0.1), Vector3.ZERO, BARK)
	_part(f, Vector3(0.07, 0.03, 0.07), Vector3(0, 0.06, 0), BARK.darkened(0.2))
	_part(f, Vector3(0.028, 0.15, 0.028), Vector3(0, 0.14, 0), PALE)
	return f


func _process(dt: float) -> void:
	if authority == null:
		return
	for pid: int in authority.players:
		var f := LineFishing.shown(authority, pid)
		if not f.is_empty():
			_one(pid, f, dt)
	for pid: int in _out.keys():
		if LineFishing.shown(authority, pid).is_empty():
			var tip := FishingPole.tip_of(_hand(pid))
			if tip != null:
				FishingPole.bend(tip, 0.0)
			(_out[pid]["root"] as Node3D).queue_free()
			_out.erase(pid)


func _hand(pid: int) -> Node:
	if player != null and pid == player.player_id:
		return player.feedback.held_root()
	return null if remote == null else remote.hand_of(pid)


func _new(pid: int, at: Vector3) -> Dictionary:
	var root := Node3D.new()
	root.name = "fishing_line_%d" % pid
	add_child(root)
	var fl := make_float()
	root.add_child(fl)
	for i in HarpoonLineViews.SEGMENTS:
		_part(root, Vector3.ONE, Vector3.ZERO, HarpoonLineViews.ROPE)
	for i in RINGS * 4:
		_part(root, Vector3.ONE, Vector3.ZERO, RING).visible = false
	return {"root": root, "float": fl, "t": 0.0, "ph": "", "at": at, "dip": 0.0, "bend": 0.0, "rings": [], "next": 0.0}


func _one(pid: int, f: Dictionary, dt: float) -> void:
	var to := Vector3(float(f["at"][0]), float(f["at"][1]), float(f["at"][2]))
	if not _out.has(pid):
		_out[pid] = _new(pid, to)
	var o: Dictionary = _out[pid]
	o["t"] = float(o["t"]) + dt
	var t: float = o["t"]
	var hand := _hand(pid)
	var tip := FishingPole.tip_of(hand)
	var from := _start(pid, hand, tip)
	var ph := str(f["ph"])
	var at: Vector3 = (o["at"] as Vector3).lerp(to, minf(1.0, dt * 6.0))
	o["at"] = at
	if t < FLY_S:   # on its way out
		var k := t / FLY_S
		at = from.lerp(to, k) + Vector3(0, 4.0 * k * (1.0 - k) * minf(2.2, from.distance_to(to) * 0.18), 0)
	elif t - dt < FLY_S:
		_splash(o, to, 0.5, -10.0)
	if ph != str(o["ph"]):
		if ph == LineFishing.NIBBLE:
			_splash(o, to, 0.35, -99.0)
		elif ph == LineFishing.UNDER:
			_splash(o, to, 0.9, -4.0)
		elif ph == LineFishing.FIGHT:
			_splash(o, to, 1.2, 0.0)
		o["ph"] = ph
	var want := 0.0
	match ph:
		LineFishing.NIBBLE:
			want = 0.1
		LineFishing.UNDER:
			want = 0.4
		LineFishing.FIGHT:
			want = 0.25
	o["dip"] = move_toward(float(o["dip"]), want, dt * (1.4 if want > float(o["dip"]) else 0.7))
	var strain := float(f.get("strain", 0.0))
	if ph == LineFishing.FIGHT:
		o["next"] = float(o["next"]) - dt
		if float(o["next"]) <= 0.0:   # it thrashes as it runs
			_splash(o, at, 1.0 if f.get("run", false) else 0.5, -3.0 if f.get("run", false) else -99.0)
			o["next"] = 0.55 if f.get("run", false) else 1.1
	if t >= FLY_S:
		at.y += sin(t * 2.3) * 0.012 - float(o["dip"])
	var fl: Node3D = o["float"]
	WorldOrigin.place(fl, at)
	fl.rotation = Vector3(sin(t * 1.7) * 0.12, 0.4, cos(t * 1.9) * 0.12) if t >= FLY_S else Vector3(t * 9.0, 0.4, 0)
	if tip != null:
		var pull := clampf(FIGHT_BEND + strain, 0.0, 0.95) if ph == LineFishing.FIGHT else (0.35 if ph == LineFishing.UNDER else 0.03)
		o["bend"] = move_toward(float(o["bend"]), pull, dt * 2.0)
		_bow(tip, float(o["bend"]), at)
		from = _start(pid, hand, tip)
	var slack := 0.0 if ph == LineFishing.FIGHT and (strain > 0.25 or f.get("run", false)) else 0.35
	_cord(o["root"], HarpoonLineViews.points(from, at + Vector3(0, 0.05, 0), from.distance_to(at) + slack))
	_rings(o, dt)


## Bows the pole that ends at `tip` toward the float at world place `at`.
func _bow(tip: Node3D, k: float, at: Vector3) -> void:
	var pole: Node = tip
	while pole != null and (pole == tip or str(pole.name).begins_with(FishingPole.JOINT)):
		pole = pole.get_parent()
	var held := (pole.get_parent() as Node3D) if pole != null else null
	if held == null or not held.is_inside_tree():
		FishingPole.bend(tip, k)
		return
	FishingPole.bend(tip, k, held.global_transform.affine_inverse() * WorldOrigin.drawn(at))


## Where the cord leaves the player: the pole's tip, else the hand.
func _start(pid: int, hand: Node, tip: Node3D) -> Vector3:
	if tip != null and tip.is_inside_tree():
		return WorldOrigin.world_of(tip)
	if hand is Node3D and (hand as Node3D).is_inside_tree():
		return WorldOrigin.world_of(hand as Node3D)
	return HarpoonLineViews.hand_at(authority.players[pid])


func _cord(root: Node3D, pts: PackedVector3Array) -> void:
	for i in HarpoonLineViews.SEGMENTS:
		var mi := root.get_child(1 + i) as MeshInstance3D
		var a := pts[i]
		var b := pts[i + 1]
		var long := a.distance_to(b)
		mi.visible = long > 0.001
		if not mi.visible:
			continue
		var z := (b - a) / long
		var x := z.cross(Vector3.UP)
		x = x.normalized() if x.length() > 0.001 else Vector3.RIGHT
		WorldOrigin.place(mi, (a + b) * 0.5)
		mi.basis = Basis(x * LINE_M, x.cross(z).normalized() * LINE_M, z * long)


## A ring on the water, `size` metres at its widest, with a splash heard at `db`.
func _splash(o: Dictionary, at: Vector3, size: float, db: float) -> void:
	var rings: Array = o["rings"]
	rings.append({"at": at, "t": 0.0, "m": size})
	if rings.size() > RINGS:
		rings.pop_front()
	if db > -90.0 and sounds != null:
		sounds.play_at("fish_splash", at, db)


func _rings(o: Dictionary, dt: float) -> void:
	var rings: Array = o["rings"]
	for r: Dictionary in rings:
		r["t"] = float(r["t"]) + dt
	while not rings.is_empty() and float(rings[0]["t"]) > RING_S:
		rings.pop_front()
	var root: Node3D = o["root"]
	for i in RINGS:
		for s in 4:
			var mi := root.get_child(1 + HarpoonLineViews.SEGMENTS + i * 4 + s) as MeshInstance3D
			mi.visible = i < rings.size()
			if not mi.visible:
				continue
			var r: Dictionary = rings[i]
			var k := float(r["t"]) / RING_S
			var w := lerpf(0.12, float(r["m"]), k)
			var side := Vector3(1, 0, 0) if s < 2 else Vector3(0, 0, 1)
			var off := (Vector3(0, 0, 1) if s < 2 else Vector3(1, 0, 0)) * w * 0.5 * (1.0 if s % 2 == 0 else -1.0)
			var thin := 0.035 * (1.0 - k) + 0.004
			WorldOrigin.place(mi, (r["at"] as Vector3) + off + Vector3(0, 0.02, 0))
			mi.scale = Vector3(thin, 0.006, thin) + side * w * 0.8
