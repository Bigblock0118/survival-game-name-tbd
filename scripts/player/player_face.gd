class_name PlayerFace
extends RefCounted
## The eyes and brows on PlayerModel's head (character customization; Block,
## 2026-12-23: "character eyes need improvement"). Each eye is a white with a
## coloured iris (PlayerLook.EYE_COLOURS, through PlayerModel.EYES) and a dark
## pupil, under a brow in the hair's colour, in PlayerModel's chunky boxes.
## Each layer stands a little further off the face than the one under it
## (white 3 mm, iris 5 mm, pupil 7 mm, brow 6 mm) and reaches a little
## deeper into the head (1 to 4 mm), so no two faces share a plane and
## flicker (the hair flicker fix, pull request 542).

const WHITE := ["", Color(0.86, 0.83, 0.77), Color(1, 1, 1)]
const PUPIL := ["", Color(0.04, 0.035, 0.03), Color(1, 1, 1)]

## Eye centres: x either side of the nose, y above the head's centre.
const EYE_X := 0.06
const EYE_Y := 0.025


## Build the eyes and brows under neck: hf is the face's z, hy the head
## centre's height; iris and hair are materials (the player's own).
static func build(neck: Node3D, mat: Callable, iris: Material, hair: Material, hy: float, hf: float) -> void:
	var white: Material = mat.call(WHITE)
	var pupil: Material = mat.call(PUPIL)
	var y := hy + EYE_Y
	for sx: float in [-1.0, 1.0]:
		var x := sx * EYE_X
		PlayerModel.box(neck, Vector3(x, y, hf + 0.001), Vector3(0.05, 0.026, 0.004), white)
		PlayerModel.box(neck, Vector3(x - sx * 0.004, y, hf + 0.0015), Vector3(0.024, 0.024, 0.007), iris)
		PlayerModel.box(neck, Vector3(x - sx * 0.004, y - 0.001, hf + 0.002), Vector3(0.012, 0.014, 0.01), pupil)
		# The brow: a little wider than the eye, its outer end lower.
		var brow := PlayerModel.box(neck, Vector3(x + sx * 0.003, y + 0.026, hf + 0.001), Vector3(0.058, 0.011, 0.01), hair)
		brow.rotation.z = sx * -0.08


## Face paint by class (Classes, data/classes.json "paint"; Block chose a
## mark per class, 2026-12-23): [x, y above the head's centre, width, height,
## colour] patches in ochre, charcoal, chalk white or ash, laid flat on the
## face just off its skin and clear of the eyes, mirrored where x is not 0.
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


## The class's face paint under neck (none for an unknown pattern).
static func build_paint(neck: Node3D, mat: Callable, paint: String, hy: float, hf: float) -> void:
	for pt: Array in PAINTS.get(paint, []):
		var look := ["", pt[4], Color(1, 1, 1)]
		var xs: Array = [0.0] if float(pt[0]) == 0.0 else [-float(pt[0]), float(pt[0])]
		for x: float in xs:
			PlayerModel.box(neck, Vector3(x, hy + float(pt[1]), hf + 0.0008), Vector3(float(pt[2]), float(pt[3]), 0.003), mat.call(look))
