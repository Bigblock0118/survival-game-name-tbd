class_name PlayerFace
extends RefCounted
## The face on PlayerModel's head (character customization; Block, 2026-12-23).
## The eyes, their shading, the cheeks and mouth, stubble and a class's face
## paint are drawn on the skin (Block, 2026-12-28: "clean 2D eyes that
## blink", painted shading), by player_head.gdshader from the painted sheet's
## head and player_face.png; only the nose, the brows and the jaw's line stand
## out. The eyes blink through set_blink.

const HEAD_SHADER := "res://scripts/player/player_head.gdshader"
const FACE := "res://assets/textures/player/player_face.png"
const HEAD_NODE := "head"
## Face patches the head's shader has room for.
const MAX_PAINTS := 6

## Eye centres: x either side of the nose, y above the head's centre.
const EYE_X := 0.0605
const EYE_Y := 0.027


## The head's own material: the skin's, with this person's iris colour, the
## stubble (beard "stubble" only) and the face paint. The skin as it is when
## it isn't the body's shader (a caller's own materials).
static func head_material(skin: Material, iris: Array, stubble: Array, beard: String, paint: String) -> Material:
	var sm := skin as ShaderMaterial
	if sm == null or sm.shader == null or sm.shader.resource_path != PlayerModel.PLAYER_SHADER:
		return skin
	var stubbled := beard == "stubble"
	return PlayerMesh.shared("head|%d|%s|%s|%s" % [sm.get_instance_id(), iris[1], stubble[1] if stubbled else "", paint], func() -> Resource:
		var m := sm.duplicate() as ShaderMaterial
		m.shader = load(HEAD_SHADER)
		m.set_shader_parameter("face", load(FACE))
		var r := PlayerMesh.region("head")
		m.set_shader_parameter("head_at", Vector4(float(r[0]), float(r[1]), 2.0 * (float(r[2]) + float(r[3])), float(r[4])))
		m.set_shader_parameter("iris", iris[1])
		var sc: Color = stubble[1]
		sc.a = 0.75 if stubbled else 0.0
		m.set_shader_parameter("stubble", sc)
		var at := PackedVector4Array()
		var cols := PackedColorArray()
		for pt: Array in PAINTS.get(paint, []):
			var half := Vector2(float(pt[2]), float(pt[3])) * 0.5 * PlayerMesh.PX
			at.append(Vector4(float(pt[0]) * PlayerMesh.PX, (PlayerModel.HEAD.y * 0.5 - float(pt[1])) * PlayerMesh.PX, half.x, half.y))
			cols.append(pt[4])
		m.set_shader_parameter("paints", at.size())
		at.resize(MAX_PAINTS)
		cols.resize(MAX_PAINTS)
		m.set_shader_parameter("paint_at", at)
		m.set_shader_parameter("paint_colour", cols)
		return m) as Material


## How far the eyes of a body built by PlayerModel.build are shut: 0 open,
## 1 shut. Cheap enough for every frame of a blink, and safe on any node.
static func set_blink(model: Node3D, amount: float) -> void:
	if model == null or not is_instance_valid(model):
		return
	var head := model.get_node_or_null("hips/torso/neck/" + HEAD_NODE) as GeometryInstance3D
	if head != null:
		head.set_instance_shader_parameter("blink", clampf(amount, 0.0, 1.0))


## The brows, a low ridge in the hair's colour over each eye: hf is the
## face's z, hy the head centre's height.
static func build_brows(neck: Node3D, hair: Material, hy: float, hf: float, brow := "straight") -> void:
	var b: Array = BROWS.get(brow, BROWS["straight"])
	for sx: float in [-1.0, 1.0]:
		var bn := PlayerModel.box(neck, Vector3(sx * (EYE_X + 0.003), hy + EYE_Y + float(b[0]), hf + 0.001), Vector3(float(b[3]), float(b[1]), float(b[2])), hair)
		bn.rotation.z = sx * float(b[4])


## Brow shapes (PlayerLook.BROWS; question 3202): [height above the eye,
## thickness, depth, width, tilt (outer end down when below 0)].
const BROWS := {
	"straight": [0.026, 0.011, 0.01, 0.058, -0.08],
	"heavy": [0.0245, 0.017, 0.0128, 0.064, -0.03],
	"arched": [0.031, 0.009, 0.0094, 0.056, 0.14],
	"thin": [0.028, 0.006, 0.0086, 0.054, -0.05],
}

## Nose shapes (PlayerLook.NOSES): [height of the bridge above the head's
## centre, height of the foot below it, width at the bridge, at the foot, how
## far the bridge and the foot stand off the face, a bump on the bridge].
const NOSES := {
	"straight": [0.012, -0.055, 0.026, 0.048, 0.012, 0.036, 0.0],
	"small": [-0.008, -0.052, 0.022, 0.036, 0.006, 0.024, 0.0],
	"broad": [0.006, -0.058, 0.034, 0.072, 0.012, 0.036, 0.0],
	"hooked": [0.016, -0.058, 0.028, 0.044, 0.014, 0.036, 0.034],
}


## The nose under neck, by the look's nose shape: narrow at the bridge and
## widest over the nostrils.
static func build_nose(neck: Node3D, skin: Material, hy: float, hf: float, nose: String) -> void:
	var n: Array = NOSES.get(nose, NOSES["straight"])
	var top := float(n[0])
	var foot := float(n[1])
	var sink := 0.01   # into the face, so no gap shows
	var row := func(y: float, w: float, out: float) -> Array: return [hy + y, w, out + sink, hf + (out - sink) * 0.5]
	var rows: Array = [row.call(top, float(n[2]), float(n[4]))]
	if float(n[6]) > 0.0:
		rows.append(row.call(lerpf(top, foot, 0.35), float(n[2]) + 0.004, float(n[6])))
	rows.append(row.call(foot + 0.018, float(n[3]), float(n[5])))
	rows.append(row.call(foot, float(n[3]) * 0.9, float(n[5]) * 0.82))
	PlayerMesh.part(neck, "", Vector3.ZERO, rows, skin)


## The head under neck, by the look's jaw (PlayerLook.JAWS): it narrows to
## the chin; a square jaw stays wide, a long or pointed chin reaches lower.
## The face stays flat, for the eyes and the beards. Returns [how far the
## jaw's sides stand out, how far the chin reaches down] for the beards.
static func build_head(neck: Node3D, m: Material, hy: float, head: Vector3, jaw: String) -> Array:
	var foot := -head.y * 0.5
	# [height above the head's centre, width, depth], the face kept in one plane.
	var shape: Array = [[-foot, head.x - 0.02, head.z - 0.02], [-foot - 0.02, head.x, head.z], [-0.055, head.x, head.z]]
	var out := [0.0, 0.0]
	match jaw:
		"square":
			shape[2] = [-0.045, head.x, head.z]
			shape.append_array([[-0.07, head.x + 0.02, head.z], [-0.12, head.x + 0.016, head.z - 0.01], [foot, head.x - 0.004, head.z - 0.03]])
			out = [0.011, 0.0]
		"long":
			shape.append_array([[-0.12, head.x - 0.03, head.z - 0.03], [foot - 0.028, head.x - 0.096, head.z - 0.08]])
			out = [0.0, 0.028]
		"pointed":
			shape.append_array([[-0.11, head.x - 0.05, head.z - 0.03], [foot - 0.012, head.x - 0.15, head.z - 0.09]])
		_:
			shape.append_array([[-0.115, head.x - 0.024, head.z - 0.02], [foot, head.x - 0.066, head.z - 0.06]])
	var rows: Array = []
	for r: Array in shape:
		rows.append([hy + float(r[0]), float(r[1]), float(r[2]), 0.01 + (head.z - float(r[2])) * 0.5])
	PlayerMesh.part(neck, "head", Vector3.ZERO, rows, m).name = HEAD_NODE
	return out


## Face paint by class (Classes, data/classes.json "paint"; Block chose a
## mark per class, 2026-12-23): [x, y above the head's centre, width, height,
## colour] patches in ochre, charcoal, chalk white or ash, rubbed on the skin
## by the head's shader, mirrored where x is not 0.
const RED_OCHRE := Color(0.56, 0.2, 0.12)
const YELLOW_OCHRE := Color(0.74, 0.56, 0.2)
const CHARCOAL := Color(0.08, 0.075, 0.07)
const CHALK := Color(0.86, 0.85, 0.8)
const ASH := Color(0.46, 0.45, 0.43)
const PAINTS := {
	"ash": [[0.06, -0.008, 0.05, 0.012, ASH]],
	"hunter": [[0.075, -0.03, 0.06, 0.01, RED_OCHRE], [0.075, -0.05, 0.06, 0.01, RED_OCHRE]],
	"forager": [[0.0, 0.085, 0.016, 0.016, YELLOW_OCHRE], [0.04, 0.078, 0.016, 0.016, YELLOW_OCHRE], [0.08, -0.035, 0.016, 0.016, YELLOW_OCHRE]],
	"toolmaker": [[0.0, 0.076, 0.008, 0.03, CHARCOAL], [0.022, 0.074, 0.008, 0.026, CHARCOAL]],
	"firekeeper": [[0.0, 0.08, 0.2, 0.02, CHARCOAL], [0.0, 0.065, 0.2, 0.008, CHALK]],
	"herder": [[0.07, -0.035, 0.014, 0.05, CHALK]],
	"potter": [[0.0, 0.08, 0.16, 0.025, RED_OCHRE]],
	"smith": [[0.07, -0.045, 0.05, 0.03, CHARCOAL]],
	"miller": [[0.05, 0.082, 0.08, 0.016, CHALK], [0.075, -0.02, 0.03, 0.02, CHALK]],
	"carpenter": [[0.0, -0.06, 0.02, 0.012, YELLOW_OCHRE], [0.075, -0.04, 0.012, 0.04, YELLOW_OCHRE]],
}
