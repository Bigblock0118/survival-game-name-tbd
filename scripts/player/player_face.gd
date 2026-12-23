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
