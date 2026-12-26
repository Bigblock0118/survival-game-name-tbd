class_name InkClouds
extends Node3D
## Clouds of ink left in the water by a squid or octopus that bolts (asked
## for by Kyle, 2026-12-24: squid and octopus "with ink"). Visual only: it
## watches the animals near the player whose species "inks"
## (data/animals.json) and, when one turns to flee, leaves a dark cloud
## where it was that swells and thins over CLOUD_S seconds. Reads only
## entity state, so it works the same on co-op clients.
##
## One shared box mesh and material, a few boxes a cloud and at most MAX
## clouds at once (each box is a MeshInstance3D with the same mesh and
## material, drawn instanced; question 1551's rule).

const LOOK_M := 40.0
const CHECK_S := 0.25
const CLOUD_S := 6.0
const MAX := 6
const PUFFS := 5

var authority: GameAuthority
var focus_node: Node3D
var _timer := 0.0
var _state := {}     # animal id -> its state at the last look
var _clouds := []    # [Node3D, age_s]
var _mesh: BoxMesh
var _mat: StandardMaterial3D


func setup(a: GameAuthority, focus: Node3D) -> void:
	authority = a
	focus_node = focus
	_mesh = BoxMesh.new()
	_mesh.size = Vector3.ONE
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(0.08, 0.06, 0.05, 0.75)
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED


func _process(delta: float) -> void:
	if authority == null or authority.entities == null or focus_node == null:
		return
	var t0 := Time.get_ticks_usec()
	_age(delta)
	_timer -= delta
	if _timer <= 0.0:
		_timer = CHECK_S
		_look()
	FrameTimes.add("ink clouds", t0)


## Look at the inking animals near the player for one that has just bolted.
func _look() -> void:
	var now := {}
	for e in authority.entities.within_xz(WorldOrigin.world_of(focus_node), LOOK_M, ["animal"]):
		if not bool(Animals.spec(str(e.get("species", ""))).get("inks", false)):
			continue
		var id := int(e["id"])
		var st := str(e.get("state", ""))
		now[id] = st
		if st == "flee" and _state.has(id) and str(_state[id]) != "flee":
			puff(e["pos"], str(e["species"]))
	_state = now


## A cloud of ink at `at`, sized to the animal.
func puff(at: Vector3, species: String) -> Node3D:
	if _clouds.size() >= MAX:
		(_clouds[0][0] as Node3D).queue_free()
		_clouds.remove_at(0)
	var size: Array = Animals.spec(species).get("size", [0.5, 0.1, 0.1])
	var r := maxf(float(size[0]), 0.3) * 0.6
	var cloud := Node3D.new()
	add_child(cloud)
	cloud.position = at - position   # this node sits at the world origin
	for i in PUFFS:
		var mi := MeshInstance3D.new()
		mi.mesh = _mesh
		mi.material_override = _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ang := float(i) * TAU / float(PUFFS) + at.x
		mi.position = Vector3(cos(ang) * r * 0.5, (float(i % 2) - 0.5) * r * 0.4, sin(ang) * r * 0.5)
		mi.scale = Vector3.ONE * r * (0.7 + 0.15 * float(i % 3))
		cloud.add_child(mi)
	_clouds.append([cloud, 0.0])
	return cloud


## Clouds swell and thin away (shrinking to nothing at the end, as the
## shared material can't fade one cloud alone).
func _age(delta: float) -> void:
	var i := 0
	while i < _clouds.size():
		var c: Array = _clouds[i]
		c[1] = float(c[1]) + delta
		var node: Node3D = c[0]
		var k := float(c[1]) / CLOUD_S
		if k >= 1.0:
			node.queue_free()
			_clouds.remove_at(i)
			continue
		node.scale = Vector3.ONE * (1.0 + k * 1.5) * (1.0 - k * k)
		i += 1
