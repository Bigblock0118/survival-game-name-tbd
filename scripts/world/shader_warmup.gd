class_name ShaderWarmup
extends Node3D
## Draws, once, behind the loading screen, the effects that would otherwise be
## drawn for the first time in the middle of play: rain and its splashes, snow,
## blizzard flakes, the cloud deck, the ground map the drops stop on, and a lit
## campfire with its flames, smoke, sparks and light. The graphics card builds
## the shader pipeline for a thing the first time it draws it, which can hold
## that one frame for a long time, above all on Windows with Direct3D 12
## (Block, 2026-12-28). Everything here shares the real effects' meshes and
## materials, so they are the same pipelines, and it is gone a few frames later.
## Design: docs/design/comfort-options.md.

## Frames drawn before it goes: the loading screen stays up this long after it
## lets the world be drawn (LoadingScreen.SETTLE_FRAMES).
const FRAMES := 3
## Where it stands, in front of the camera.
const AT := Vector3(0.0, -0.8, -3.0)

var weather: WeatherView
var views: EntityViews
var _built := false
var _drawn := 0


## A campfire well alight, as far as its looks go.
static func sample_fire() -> Dictionary:
	return {"id": 0, "type": "fire", "pos": Vector3.ZERO, "stage": "fuel", "stage_h": 0.0, "tinder": {}, "cook": [],
		"lay": [], "fuel_kg": 3.0, "ash_kg": 0.0}   # a fire on its fuel is drawn with sticks even so


func _process(_delta: float) -> void:
	if get_tree().root.disable_3d:
		return   # the loading screen is still making the world: nothing is drawn yet
	if not _built:
		_built = true
		build()
		return
	_drawn += 1
	if _drawn >= FRAMES:
		queue_free()


func build() -> void:
	position = AT
	var fire := Node3D.new()
	FireMeshes._fire_mesh(views, sample_fire(), fire, StandardMaterial3D.new())
	add_child(fire)
	var drops: Array[Node] = [weather.rain, weather.snow, weather.splash]
	drops.append_array(weather.blizzard.get_children())
	for n in drops:
		if not n is GPUParticles3D:
			continue
		var p := n.duplicate() as GPUParticles3D
		p.position = Vector3.ZERO
		p.sub_emitter = NodePath()
		p.visible = true
		p.amount_ratio = 1.0
		p.emitting = true
		add_child(p)
	var ground := weather.collider.duplicate() as GPUParticlesCollisionHeightField3D
	ground.visible = true
	ground.follow_camera_enabled = false
	ground.update_mode = GPUParticlesCollisionHeightField3D.UPDATE_MODE_ALWAYS
	add_child(ground)
	for n in weather.far_rain.get_children():
		var far := n.duplicate() as GeometryInstance3D
		far.position = Vector3.ZERO
		far.visible = true
		if far is MultiMeshInstance3D:   # no roof yet: one drop to draw
			var mm := (far as MultiMeshInstance3D).multimesh.duplicate() as MultiMesh
			mm.instance_count = 1
			(far as MultiMeshInstance3D).multimesh = mm
		else:
			far.scale = Vector3.ONE * 0.05   # the ring, small enough to be in front
		add_child(far)
	var sky := weather.clouds.duplicate() as MeshInstance3D
	sky.visible = true
	sky.scale = Vector3.ONE * 20.0
	add_child(sky)
