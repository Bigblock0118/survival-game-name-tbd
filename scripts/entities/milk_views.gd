class_name MilkViews
extends Node3D
## What everyone sees of a milking (HandMilking; docs/design/
## farm-work-by-hand.md): the vessel stood under the udder while someone milks,
## and a squirt into it with each squeeze on the beat. Looks only: read from the
## animal, whose milk goes down with each squeeze, so it is the same on a co-op
## client. The boxes share one mesh and one material a colour.

const LOOK_M := 16.0
const CHECK_S := 0.06
const KEEP_S := 1.4       # the vessel stays this long after the last squeeze
const SQUIRT_S := 0.32
const DROPS := 9
const DROP := 0.026
const AHEAD := 0.17        # it stands a little before the udder, so the squirt slants in and shows
const MOUTH := 0.17        # how high its mouth is
const POT := 0.8          # the vessel, a little smaller than it lies on the ground, to fit between the legs
const PLAIN := "bark_container"   # when nobody is seen holding one

var authority: GameAuthority
var player: Player
var _next := 0.0
var _had := {}     # animal id -> litres at the last look
var _set := {}     # animal id -> {"node", "drops", "since", "squirt"}
var _box: BoxMesh
var _white: StandardMaterial3D
var _skin: StandardMaterial3D


func setup(a: GameAuthority, p: Player) -> void:
	authority = a
	player = p
	_box = BoxMesh.new()
	_box.size = Vector3.ONE
	_white = _flat(Color(0.95, 0.93, 0.86))
	_skin = _flat(Color(0.8, 0.62, 0.55))


static func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	return m


func _process(dt: float) -> void:
	if position != -WorldOrigin.at():
		position = -WorldOrigin.at()
	_next -= dt
	if _next <= 0.0:
		_next = CHECK_S
		look(WorldOrigin.world_of(player))
	_move(dt)


## Whose milk went down since the last look, and whom anyone squeezes now.
func look(at: Vector3) -> void:
	var now := {}
	for e: Dictionary in authority.entities.within_xz(at, LOOK_M, ["animal"]):
		if not e.has("birth_h"):
			continue
		var id := int(e["id"])
		now[id] = float(e.get("milk_l", 0.0))
		var fell: bool = _had.has(id) and now[id] < float(_had[id]) - 0.01
		if fell or milker(id) >= 0:
			_show(id, e, fell)
	_had = now


## Who has a hand closed on animal `id` now: this player first, -1 when nobody.
## Asked by the player's own id each time, since a joined player gets theirs
## after this is made.
func milker(id: int) -> int:
	var me := player.player_id if player != null else 1
	var by := -1
	for pid: int in authority.players:
		var w: Dictionary = (authority.players[pid] as Dictionary).get(HandMilking.KEY, {})
		if w.has("at") and int(w["id"]) == id:
			if pid == me:
				return pid
			by = pid
	return by


func _show(id: int, e: Dictionary, squirt: bool) -> void:
	if not _set.has(id):
		_set[id] = _make(e, _vessel(id))
		add_child(_set[id]["node"])
	_set[id]["since"] = 0.0
	if squirt:
		_set[id]["squirt"] = 0.0


## The stack milked into: what whoever milks it holds.
func _vessel(id: int) -> Dictionary:
	var by := milker(id)
	var st = Inventory.held(authority.inventory(by)) if by >= 0 else null
	return st if st != null and WaterContainers.holds_water(str(st["item"])) else {"item": PLAIN}


## Where the milk comes from, in the animal's own frame: under the belly by the
## hind legs.
static func udder(e: Dictionary) -> Vector3:
	var size := EntityManager.aabb_of(e).size
	return Vector3(0, size.y * UDDER_UP, -maxf(size.x, size.z) * UDDER_BACK)


const UDDER_UP := 0.42
const UDDER_BACK := 0.17


func _make(e: Dictionary, st: Dictionary) -> Dictionary:
	var node := Node3D.new()
	node.transform = WoolTufts.place(e)
	var u := udder(e)
	var item := str(st["item"])
	var pot := VoxelItems.build(item) if VoxelItems.has_model(item) else LiftViews.model(st)
	pot.position = Vector3(0, 0, u.z + AHEAD)
	pot.rotation.y = PI * 0.5   # its long side to whoever kneels beside the animal
	pot.scale = Vector3.ONE * POT
	node.add_child(pot)
	_put(node, u, Vector3(0.12, 0.07, 0.13), _skin)
	for s: float in [-1.0, 1.0]:
		_put(node, u + Vector3(0.03 * s, -0.055, 0), Vector3(0.022, 0.05, 0.022), _skin)
	var drops: Array[MeshInstance3D] = []
	for i in DROPS:
		var d := _put(node, u, Vector3(DROP, DROP * 1.8, DROP), _white)
		d.visible = false
		drops.append(d)
	return {"node": node, "drops": drops, "since": 0.0, "squirt": 9.0, "from": u + Vector3(0, -0.08, 0)}


func _put(node: Node3D, at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _box
	mi.material_override = mat
	mi.position = at
	mi.scale = size
	node.add_child(mi)
	return mi


func _move(dt: float) -> void:
	for id: int in _set.keys():
		var s: Dictionary = _set[id]
		s["since"] += dt
		s["squirt"] += dt
		if float(s["since"]) > KEEP_S or authority.entities.get_entity(id).is_empty():
			(s["node"] as Node3D).queue_free()
			_set.erase(id)
			continue
		var from: Vector3 = s["from"]
		for i in DROPS:
			# Drop i leaves a little after the one before it, and falls faster and faster.
			var u := (float(s["squirt"]) - i * SQUIRT_S * 0.07) / (SQUIRT_S * 0.5)
			var d: MeshInstance3D = s["drops"][i]
			d.visible = u >= 0.0 and u <= 1.0
			d.position = Vector3(from.x + (0.03 if i % 2 == 0 else -0.03) * (1.0 - u), lerpf(from.y, MOUTH, u * u * 0.6 + u * 0.4), from.z + AHEAD * u)
