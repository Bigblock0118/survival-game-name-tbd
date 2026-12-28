class_name ArmourClothes
extends RefCounted
## The padded tunic and hide armour as worn (Guard; Kyle, 2026-12-28), built
## from the body's boxes like the other clothes (PlayerModel). Look only.


## Padded tunic: a thick cloth tunic to the thigh, quilted in squares, with a
## stiff collar and a rope belt.
static func padded_tunic(hips: Node3D, torso: Node3D, mat: Callable, female: bool, look: Array) -> void:
	var cloth: Material = mat.call(look)
	var seam: Material = mat.call(PlayerModel.cloth_dark(look))
	var tunic := PlayerModel.tunic(hips, torso, cloth, seam, female, true)
	tunic.name = "padded_tunic"
	var c: Vector3 = Vector3(0.44, 0.45, 0.27) if not female else Vector3(0.39, 0.45, 0.27)
	PlayerModel.box(torso, Vector3(0, 0.255, 0), c, cloth)          # the padding stands off the body
	PlayerModel.box(torso, Vector3(0, 0.485, 0), Vector3(0.2, 0.05, 0.19), cloth)   # collar
	var p: Vector3 = PlayerModel.dims(female)["pelvis"]
	var lines: Array = []
	var bust := 0.158 if female else c.z * 0.5
	for i in 5:   # rows round the chest
		lines.append([Vector3(0, 0.07 + 0.09 * float(i), 0), Vector3(c.x + 0.006, 0.01, c.z + 0.006)])
	for i in 4:   # and up it, front and back
		var x := (float(i) - 1.5) * c.x * 0.27
		lines.append([Vector3(x, 0.255, bust + 0.002), Vector3(0.01, 0.44, 0.006)])
		lines.append([Vector3(x, 0.255, -c.z * 0.5 - 0.002), Vector3(0.01, 0.44, 0.006)])
	PlayerModel.merged(torso, "quilting", lines, seam)
	var skirt: Array = []
	for i in 2:
		skirt.append([Vector3(0, -0.06 - 0.09 * float(i), 0), Vector3(p.x + 0.068, 0.01, p.z + 0.063)])
	PlayerModel.merged(hips, "quilting", skirt, seam)
	PlayerModel.box(hips, Vector3(0, 0.08, 0), Vector3(p.x + 0.09, 0.035, p.z + 0.085), mat.call(PlayerModel.CORD))   # rope belt


## Hide armour: a stiff leather coat over whatever shirt is worn, rows of
## overlapping hide plates on chest and back, and shoulder pieces.
static func hide_armour(torso: Node3D, mat: Callable, female: bool, look: Array) -> void:
	var hide: Material = mat.call([look[0], (look[1] as Color).darkened(0.25), (look[2] as Color) * 0.72])
	var plate: Material = mat.call(look)
	var lace: Material = mat.call(PlayerModel.CORD)
	var coat := PlayerModel.pivot(torso, "hide_armour", Vector3.ZERO)
	var w := 0.42 if female else 0.465
	var d := 0.33 if female else 0.295
	PlayerModel.box(coat, Vector3(0, 0.2, 0.012 if female else 0.0), Vector3(w, 0.58, d), hide)
	var plates: Array = []
	var laces: Array = []
	for row in 5:
		var y := 0.42 - 0.105 * float(row)
		for i in 4:
			var x := (float(i) - 1.5) * w * 0.245
			for side: float in [1.0, -1.0]:
				var z := side * (d * 0.5 + 0.006) + (0.012 if female else 0.0)
				plates.append([Vector3(x, y - (0.008 if (i + row) % 2 == 0 else 0.0), z), Vector3(w * 0.225, 0.092, 0.014)])
				laces.append([Vector3(x, y + 0.036, z + side * 0.008), Vector3(0.024, 0.01, 0.006)])
	PlayerModel.merged(coat, "plates", plates, plate)
	PlayerModel.merged(coat, "laces", laces, lace)
	for sx: float in [-1.0, 1.0]:
		var sh: Node3D = torso.get_node("shoulder_l" if sx > 0.0 else "shoulder_r")
		PlayerModel.box(sh, Vector3(sx * 0.01, -0.02, 0), Vector3(0.175, 0.13, 0.185), plate)    # shoulder piece
		PlayerModel.box(sh, Vector3(sx * 0.012, -0.11, 0), Vector3(0.16, 0.07, 0.17), hide)
