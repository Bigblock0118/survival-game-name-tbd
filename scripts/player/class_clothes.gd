class_name ClassClothes
extends RefCounted
## The starting tunics of the classes (Classes; Block chose that each class
## starts in its own rough clothes, 2026-12-23), drawn on PlayerModel in its
## chunky boxes: a tunic in the class's cloth with one piece of its trade on
## top. Rough and not craftable, like the rough fibre tunic they replace, and
## as warm (data/items.json "starting": {"class": ...}).
##
## hunter_vest: a hide tunic with a fur collar. forager_tunic: a bast tunic
## with a grass cape over the shoulders. toolmaker_tunic: the fibre tunic
## with a leather apron. firekeeper_tunic: a soot-dark tunic with a hide
## mantle. herder_vest: the fibre tunic with an open fleece vest.
## potter_tunic: a clay-stained tunic with a clay-stained apron.

const BAST := ["surface.player_fibre", Color(0.56, 0.52, 0.36), Color(0.95, 0.97, 0.8)]
const SOOT := ["surface.player_fibre", Color(0.36, 0.33, 0.29), Color(0.6, 0.58, 0.55)]
const SOOT_DARK := ["surface.player_fibre", Color(0.26, 0.24, 0.21), Color(0.44, 0.42, 0.4)]
const CLAY := ["surface.player_fibre", Color(0.62, 0.5, 0.4), Color(1.04, 0.9, 0.78)]
const CLAY_DARK := ["surface.player_fibre", Color(0.54, 0.4, 0.3), Color(0.92, 0.72, 0.58)]
const FLOUR := ["surface.player_fibre", Color(0.8, 0.77, 0.7), Color(1.3, 1.26, 1.18)]
const FLOUR_DARK := ["surface.player_fibre", Color(0.66, 0.62, 0.55), Color(1.06, 1.0, 0.92)]
const FLEECE := ["surface.player_fur", Color(0.84, 0.8, 0.7), Color(1.3, 1.24, 1.12)]

const SHIRTS := ["hunter_vest", "forager_tunic", "toolmaker_tunic", "firekeeper_tunic", "herder_vest", "potter_tunic",
	"smith_tunic", "miller_tunic", "carpenter_tunic"]


static func build(id: String, hips: Node3D, torso: Node3D, mat: Callable, female: bool) -> void:
	var front := 0.1525 if female else 0.1225   # the tunic's front (the bust's, for the female body)
	match id:
		"hunter_vest":
			PlayerModel.tunic(hips, torso, mat.call(PlayerModel.HIDE), mat.call(PlayerModel.HIDE_DARK), female, false, "leather")
			PlayerModel.box(torso, Vector3(0, 0.475, -0.005), Vector3(0.3, 0.05, 0.27), mat.call(PlayerModel.FUR_HARE))   # fur collar
		"forager_tunic":
			PlayerModel.tunic(hips, torso, mat.call(BAST), mat.call(PlayerModel.FIBRE_DARK), female, false)
			var cape: Material = mat.call(PlayerModel.GRASS)
			PlayerModel.box(torso, Vector3(0, 0.45, -0.01), Vector3(0.5, 0.07, 0.29), cape)   # over the shoulders
			PlayerModel.box(torso, Vector3(0, 0.3, -0.14), Vector3(0.46, 0.3, 0.035), cape)   # down the back
		"toolmaker_tunic":
			PlayerModel.tunic(hips, torso, mat.call(PlayerModel.FIBRE), mat.call(PlayerModel.FIBRE_DARK), female, false)
			_apron(hips, torso, mat.call(PlayerModel.HIDE_DARK), mat.call(PlayerModel.CORD), female, front)
		"firekeeper_tunic":
			PlayerModel.tunic(hips, torso, mat.call(SOOT), mat.call(SOOT_DARK), female, false)
			var hide: Material = mat.call(PlayerModel.HIDE)
			PlayerModel.box(torso, Vector3(0, 0.46, -0.005), Vector3(0.5, 0.06, 0.29), hide)   # mantle over the shoulders
			PlayerModel.box(torso, Vector3(0, 0.39, front + 0.013), Vector3(0.32, 0.1, 0.018), hide)   # its front flap
		"herder_vest":
			PlayerModel.tunic(hips, torso, mat.call(PlayerModel.FIBRE), mat.call(PlayerModel.FIBRE_DARK), female, false)
			var fleece: Material = mat.call(FLEECE)
			PlayerModel.box(torso, Vector3(0, 0.26, -0.138), Vector3(0.45, 0.42, 0.035), fleece)   # back
			PlayerModel.box(torso, Vector3(0, 0.47, -0.005), Vector3(0.46, 0.04, 0.27), fleece)   # shoulders
			for sx: float in [-1.0, 1.0]:
				PlayerModel.box(torso, Vector3(sx * 0.14, 0.26, front + 0.014), Vector3(0.14, 0.42, 0.03), fleece)   # open fronts
		"potter_tunic":
			PlayerModel.tunic(hips, torso, mat.call(CLAY), mat.call(CLAY_DARK), female, false)
			_apron(hips, torso, mat.call(CLAY_DARK), mat.call(PlayerModel.CORD), female, front)
		"smith_tunic":
			PlayerModel.tunic(hips, torso, mat.call(SOOT), mat.call(SOOT_DARK), female, false)
			_apron(hips, torso, mat.call(PlayerModel.HIDE_DARK), mat.call(PlayerModel.HIDE_DARK), female, front)
		"miller_tunic":
			PlayerModel.tunic(hips, torso, mat.call(FLOUR), mat.call(FLOUR_DARK), female, false)
			_apron(hips, torso, mat.call(FLOUR_DARK), mat.call(PlayerModel.CORD), female, front)
		"carpenter_tunic":
			PlayerModel.tunic(hips, torso, mat.call(PlayerModel.FIBRE), mat.call(PlayerModel.FIBRE_DARK), female, false)
			var leather: Material = mat.call(PlayerModel.HIDE_DARK)
			PlayerModel.box(torso, Vector3(0.09, 0.27, front + 0.011), Vector3(0.05, 0.42, 0.014), leather)   # strap over one shoulder
			PlayerModel.box(torso, Vector3(0.09, 0.27, -0.137), Vector3(0.05, 0.42, 0.014), leather)
			PlayerModel.box(torso, Vector3(0.09, 0.47, -0.005), Vector3(0.05, 0.016, 0.27), leather)
			var p0: Vector3 = PlayerModel.dims(female)["pelvis"]
			PlayerModel.box(hips, Vector3(-0.1, -0.03, (p0.z + 0.08) * 0.5 + 0.02), Vector3(0.07, 0.08, 0.03), leather)   # tool pouch
	# The cord tie at the waist, as on the rough fibre tunic.
	var w := PlayerModel.waist(female)
	PlayerModel.box(hips, Vector3(0, 0.08, 0), Vector3(w.x, 0.02, w.y), mat.call(PlayerModel.CORD))


## An apron from the chest to the thigh with a strap round the neck, tied in
## at the waist and hanging over the skirt's flare. Its stitching and grime
## are painted (the sheet's apron_ parts).
static func _apron(hips: Node3D, torso: Node3D, cloth: Material, cord: Material, female: bool, front: float) -> void:
	var waist := PlayerModel.waist(female, 0.0).y * 0.5
	PlayerMesh.part(torso, "apron_top", Vector3.ZERO, [[0.42, 0.24, 0.014, front + 0.004], [0.34, 0.29, 0.014, front + 0.009], [0.07, 0.29, 0.014, waist + 0.006]], cloth)
	PlayerMesh.part(hips, "apron_low", Vector3.ZERO, [[0.07, 0.29, 0.014, waist + 0.006], [-0.21, 0.3, 0.014, 0.156]], cloth)
	for sx: float in [-1.0, 1.0]:
		PlayerModel._strap(torso, Vector3(sx * 0.1, 0.41, front + 0.006), Vector3(sx * 0.085, 0.497, 0.03), 0.02, 0.01, cord)
