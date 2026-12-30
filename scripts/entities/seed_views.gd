class_name SeedViews
extends MultiMeshInstance3D
## The seed lying on plots just sown (SeedCast; docs/design/
## farm-work-by-hand.md), patch by patch, so what is still bare shows. Gone once
## the crop is up. Read from the crops, so every player sees the same; looked at
## a few times a second and drawn again only when something changed.

const FAR_M := 18.0
const EVERY_S := 0.15
const PER_PATCH := 13
const SIZE := 0.026

var authority: GameAuthority
var player: Player
var _next := 0.0
var _sig := 0


func setup(a: GameAuthority, p: Player) -> void:
	authority = a
	player = p
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var box := BoxMesh.new()
	box.size = Vector3(SIZE, SIZE * 0.6, SIZE * 1.5)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	box.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = box


func _process(dt: float) -> void:
	if position != -WorldOrigin.at():
		position = -WorldOrigin.at()
	_next -= dt
	if _next > 0.0:
		return
	_next = EVERY_S
	refresh(WorldOrigin.world_of(player))


## The crops near `at` whose seed still lies on the soil.
func refresh(at: Vector3) -> void:
	var sown: Array = authority.entities.within_xz(at, FAR_M, ["plant"]).filter(SeedCast.unsprouted)
	var sig := hash(sown.map(func(e: Dictionary) -> Array: return [e["id"], (e[SeedCast.KEY] as Array).size()]))
	if sig == _sig:
		return
	_sig = sig
	var n := 0
	for e: Dictionary in sown:
		n += (e[SeedCast.KEY] as Array).size() * PER_PATCH
	multimesh.instance_count = n
	var i := 0
	for e: Dictionary in sown:
		var b := Farming.plot_under(e)
		var col := ItemDefs.color(str(Farming.crop_cfg(str(e["species"])).get("seed", ""))).lightened(0.25)
		for k: int in e[SeedCast.KEY]:
			for s in PER_PATCH:
				var r := WorldGenerator.hash3(b.x * 4 + k, b.z, s, 71)
				var q := WorldGenerator.hash3(b.x * 4 + k, b.z, s, 72)
				var p := SeedCast.spot(b, k) + Vector3((r - 0.5) * 0.46, SIZE * 0.3, (q - 0.5) * 0.46)
				multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, (r + q) * TAU), p))
				multimesh.set_instance_color(i, col.darkened(0.2 * r))
				i += 1
