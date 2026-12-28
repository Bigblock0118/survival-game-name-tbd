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
static func head_material(skin: Material, iris: Array, stubble: Array, beard: String, paint: String, sex := "male") -> Material:
	var sm := skin as ShaderMaterial
	if sm == null or sm.shader == null or sm.shader.resource_path != PlayerModel.PLAYER_SHADER:
		return skin
	# A full beard has it too, so no bare skin shows between its locks.
	var stubbled := beard in ["stubble", "short", "full", "shaggy"]
	return PlayerMesh.shared("head|%s|%d|%s|%s|%s" % [sex, sm.get_instance_id(), iris[1], stubble[1] if stubbled else "", paint], func() -> Resource:
		var m := sm.duplicate() as ShaderMaterial
		m.shader = load(HEAD_SHADER)
		m.set_shader_parameter("face", load(FACE))
		var r := PlayerMesh.region("head_f" if sex == "female" else "head")
		m.set_shader_parameter("head_at", Vector4(float(r[0]), float(r[1]), 2.0 * (float(r[2]) + float(r[3])), float(r[4])))
		m.set_shader_parameter("face_row", 1.0 if sex == "female" else 0.0)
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
	var head := PeopleRig.worn_layer(model, HEAD_NODE)
	if head != null:
		head.set_instance_shader_parameter("blink", clampf(amount, 0.0, 1.0))


## Face paint by class (Classes, data/classes.json "paint"; Block chose a
## mark per class, 2026-12-23): [x, y above the head's centre, width, height,
## colour] patches in ochre, charcoal, chalk white or ash, rubbed on the skin
## by the head's shader, mirrored where x is not 0.
const RED_OCHRE := Color(0.56, 0.2, 0.12)
const YELLOW_OCHRE := Color(0.74, 0.56, 0.2)
const CHARCOAL := Color(0.08, 0.075, 0.07)
const CHALK := Color(0.86, 0.85, 0.8)
const ASH := Color(0.3, 0.29, 0.28, 0.45)   # a thumb of it, half rubbed off
const PAINTS := {
	"ash": [[0.084, -0.022, 0.026, 0.018, ASH]],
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
