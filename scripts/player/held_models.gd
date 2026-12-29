class_name HeldModels
extends RefCounted
## First-person models of held tools, built from joined parts: a haft or
## shaft, a knapped stone head (a faceted biface), lashing wound round the
## joint, carved or fire-hardened points. Each model is built in its own
## frame (the grip at the origin, the shaft along +Y) and tilted forward as a
## whole, so parts stay connected while it swings. ActionFeedback calls
## build(); a tool with no model here falls back to its simple shape.
##
## look arrays are [texture key, flat colour, tint] and become materials
## through the mat Callable (ActionFeedback._material).
##
## Tools in Block's primitive tool pack (PACK, assets/models/tools) use its
## model instead (same frame: grip at the origin, shaft along +Y, metres).
## Its chert is given the game's slight red (Block, 2026-12-17). The built
## models below stay as the fallback when a pack file is missing.

const SPINDLE_LOW := "SpindleLow"     # the part that sinks as the thread grows (SpinCue.sink)
const SPINDLE_LINE := "SpindleLine"   # the thread it hangs from
const WOOD := ["surface.wood", Color(0.62, 0.48, 0.32), Color(0.86, 0.76, 0.62)]
const PEELED := ["surface.wood", Color(0.66, 0.54, 0.38), Color(0.95, 0.86, 0.72)]
const BIRCH := ["bark.birch", Color(0.82, 0.8, 0.74), Color(0.85, 0.85, 0.85)]
const SCORCHED := ["surface.wood", Color(0.36, 0.26, 0.17), Color(0.5, 0.4, 0.3)]
const CHAR := ["surface.char", Color(0.16, 0.12, 0.1), Color(1.3, 1.25, 1.2)]
const CHERT := ["detail.stone", Color(0.4, 0.33, 0.33), Color(0.54, 0.44, 0.44)]
const CORTEX := ["detail.stone", Color(0.72, 0.66, 0.55), Color(0.9, 0.84, 0.72)]
const STONE := ["surface.stone", Color(0.45, 0.44, 0.46), Color(0.92, 0.9, 0.88)]
const CORD := ["detail.fibre", Color(0.55, 0.43, 0.3), Color(0.72, 0.58, 0.4)]
const PITCH := ["surface.char", Color(0.12, 0.09, 0.07), Color(0.9, 0.8, 0.7)]
const GRASS := ["surface.tinder", Color(0.62, 0.56, 0.36), Color(0.8, 0.76, 0.52)]
const BONE := ["detail.soft", Color(0.8, 0.75, 0.62), Color(0.88, 0.82, 0.68)]
const PYRITE := ["detail.stone", Color(0.56, 0.5, 0.32), Color(0.72, 0.64, 0.4)]
const SHELL := ["detail.stone", Color(0.22, 0.24, 0.3), Color(0.3, 0.33, 0.42)]
const NACRE := ["detail.soft", Color(0.8, 0.8, 0.84), Color(1.0, 1.0, 1.08)]
const SINEW := ["detail.fibre", Color(0.78, 0.7, 0.56), Color(1.0, 0.92, 0.76)]
const GREEN_WOOD := ["surface.wood", Color(0.5, 0.58, 0.34), Color(0.72, 0.82, 0.56)]
const TALLOW := ["detail.soft", Color(0.84, 0.78, 0.6), Color(0.95, 0.9, 0.72)]
const FAT := ["detail.soft", Color(0.9, 0.86, 0.7), Color(1.0, 0.96, 0.8)]
const LIMESTONE := ["surface.stone", Color(0.76, 0.72, 0.64), Color(1.05, 1.02, 0.95)]
const ANTLER := ["detail.soft", Color(0.7, 0.62, 0.48), Color(0.8, 0.7, 0.54)]
const TUSK := ["detail.soft", Color(0.9, 0.86, 0.74), Color(1.0, 0.96, 0.84)]
const INCISOR := ["detail.soft", Color(0.8, 0.46, 0.2), Color(0.95, 0.58, 0.28)]
const FIRED_CLAY := ["detail.soft", Color(0.72, 0.5, 0.36), Color(0.86, 0.6, 0.44)]
const YARN := ["detail.fibre", Color(0.74, 0.7, 0.56), Color(0.92, 0.88, 0.72)]

## Things worked in the hand that aren't tools with a swing of their own, drawn
## there all the same.
const IN_HAND := ["drop_spindle", "winnowing_basket", "fishing_pole"]

## Degrees a held tool's shaft leans forward in the hand (about x).
const HOLD_TILT := -35.0

const PACK_DIR := "res://assets/models/tools/"
## Item id -> model file (without _v01.glb) in Block's primitive tool pack.
const PACK := {
	"digging_stick_improvised": "digging_stick_improvised", "digging_stick_basic": "digging_stick_basic",
	"digging_stick_refined": "digging_stick_refined", "wooden_spade": "wooden_spade", "hammerstone": "hammerstone",
	"stone_hand_axe": "stone_hand_axe", "hafted_stone_axe": "hafted_stone_axe", "stone_knife": "stone_knife",
	"tongs": "wooden_tongs", "fire_drill": "fire_drill", "bow_drill": "bow_drill", "wooden_mallet": "wooden_mallet",
	"club": "club", "throwing_stick": "throwing_stick", "wooden_spear": "wooden_spear", "leister": "leister",
	"scraper": "stone_scraper", "grass_brush": "grass_brush", "stone_tipped_spear": "stone_tipped_spear",
	"bow": "bow", "spear_thrower": "spear_thrower", "bone_awl": "bone_awl", "bone_needle": "eyed_bone_needle",
	"pressure_flaker": "pressure_flaker", "chert_flake": "sharp_chert_flake", "mussel_shell": "mussel_shell",
	"pyrite": "pyrite_nodule", "antler_hammer": "antler_soft_hammer", "harpoon": "barbed_antler_harpoon",
	"harpoon_line": "barbed_antler_harpoon",   # its own voxel cells (tools/items/harpoon_line_art.py) only
	"tusk_scraper": "tusk_scraper", "arrow": "arrow", "dart": "dart",
	"sickle": "sickle",   # no pack file: its voxel model (tools/items/sickle_art.py) only
}
## The game's chert shading (Block): grey chert times this.
const CHERT_RED := Color(1.14, 0.97, 0.9)


static func has_model(tool_id: String) -> bool:
	return Weapons.has_held(tool_id) or MapModels.has_model(tool_id) or VesselModels.has_model(tool_id) or MiningModels.has_model(tool_id) or CopperModels.has_held(tool_id) or PACK.has(tool_id) or tool_id in ["digging_stick_improvised", "digging_stick_basic", "digging_stick_refined", "wooden_spade", "wooden_hoe",
		"hammerstone", "stone_hand_axe", "hafted_stone_axe", "hafted_ground_axe", "hafted_stone_adze", "stone_knife", "tongs", "fire_drill", "bow_drill",
		"wooden_mallet", "club", "flail", "throwing_stick", "wooden_spear", "leister", "scraper", "grass_brush",
		"stone_tipped_spear", "bow", "spear_thrower", "bone_awl", "bone_needle", "antler_awl", "antler_needle", "pressure_flaker",
		"chert_flake", "mussel_shell", "pyrite", "antler_hammer", "harpoon", "harpoon_line", "tusk_scraper", "incisor_chisel",
		"bark_torch", "pitch_torch", "tallow_torch", "mullein_torch", "fat_lamp", "clay_lamp", "panning_dish", "drop_spindle", "iron_shod_spade", "winnowing_basket", "fishing_pole"]


## The model for tool_id, or null when it has none.
static func build(tool_id: String, mat: Callable) -> Node3D:
	# "<tool>~<stone>": a tool knapped from flint, obsidian...: its voxel
	# model with the chert recoloured (StoneLooks); the built ones stay chert.
	var key := tool_id
	tool_id = StoneLooks.split(key)[0]
	if not has_model(tool_id):
		return null
	if MapModels.has_model(tool_id):
		return MapModels.build(tool_id, mat)
	var t := Node3D.new()
	t.rotation_degrees = Vector3(HOLD_TILT, 0, 0)
	if VesselModels.has_model(tool_id):
		# The voxel water carriers, hanging from the hand by the handle or neck.
		var v := VesselModels.build(tool_id)
		v.position.y = -VesselModels.HOLD_AT[tool_id]
		t.rotation_degrees = Vector3.ZERO
		t.add_child(v)
		return t
	# An art-pack model (data/textures.json "held.<id>", BlockTextures.model)
	# wins over the built one: grip at the origin, head up +Y, turned to face
	# forward (+Z) like the built models.
	var pack := BlockTextures.model("held." + tool_id)
	if not pack.is_empty():
		var near := str((pack["near"] as Array)[0])
		# Its blocky voxel stand-in when there is one (question 580, Block).
		var stone_sfx := key.trim_prefix(tool_id)   # "" or "~<stone>"
		var inst: Node3D = VoxelItems.node("held." + tool_id + stone_sfx)
		if inst == null and near.begins_with(VoxelItems.PATH):
			inst = VoxelItems.node(near.trim_prefix(VoxelItems.PATH) + stone_sfx)   # "voxel:<id>": its voxel model
		if inst == null and VoxelItems.is_voxelized(tool_id) and near.ends_with(VoxelItems.source(tool_id)):
			inst = VoxelItems.node(key)
		if inst == null:
			inst = ModelMeshes.instance(near)
		if inst != null:
			inst.rotation_degrees = Vector3(0, float(pack.get("turn", -90.0)), 0)   # a shield faces ahead as it is
			t.rotation_degrees.x = float(pack.get("tilt", t.rotation_degrees.x))
			inst.position.y = -float(pack.get("grip", 0.0))
			t.add_child(inst)
			if GameData.item(tool_id).has("light"):
				# Where the flame burns (LightViews.anchor): the model's top.
				var fa := Node3D.new()
				fa.name = "flame_at"
				fa.position.y = ModelMeshes.top_of(inst) * 0.97
				inst.add_child(fa)
			return t
	if MiningModels.has_model(tool_id):
		t.add_child(MiningModels.build(tool_id))   # the voxel mining tools
		return t
	if CopperModels.has_held(tool_id):
		t.add_child(CopperModels.build(tool_id, StoneLooks.split(key)[1]))   # the voxel copper tools and bellows (bronze ones recoloured)
		return t
	var packed := pack_model(key)
	if packed != null:
		t.add_child(packed)
		return t
	match tool_id:
		"digging_stick_improvised":
			# A crooked dead branch, bark on, with a knot stub and a broken end.
			var pts := [Vector3(0, -0.26, 0), Vector3(0.012, 0.1, 0.004), Vector3(-0.01, 0.42, -0.004), Vector3(0.004, 0.64, 0)]
			for i in 3:
				seg(t, pts[i], pts[i + 1], 0.022 - i * 0.002, 0.02 - i * 0.002, mat.call(BIRCH))
			seg(t, Vector3(0.012, 0.1, 0.004), Vector3(0.045, 0.14, 0.006), 0.009, 0.006, mat.call(BIRCH))
			seg(t, Vector3(0.004, 0.64, 0), Vector3(0.006, 0.665, 0), 0.016, 0.012, mat.call(WOOD), 7)
		"digging_stick_basic":
			# Bark left on the shaft; a carved, faceted point of bare wood.
			seg(t, Vector3(0, -0.26, 0), Vector3(0, 0.48, 0), 0.022, 0.021, mat.call(BIRCH))
			seg(t, Vector3(0, 0.48, 0), Vector3(0, 0.52, 0), 0.021, 0.019, mat.call(WOOD), 7)
			seg(t, Vector3(0, 0.52, 0), Vector3(0, 0.68, 0), 0.019, 0.002, mat.call(WOOD), 6)
		"digging_stick_refined":
			# Peeled and smoothed; the point fire-hardened, scorched into black.
			seg(t, Vector3(0, -0.26, 0), Vector3(0, 0.48, 0), 0.02, 0.019, mat.call(PEELED), 12)
			seg(t, Vector3(0, 0.48, 0), Vector3(0, 0.56, 0), 0.019, 0.013, mat.call(SCORCHED), 12)
			seg(t, Vector3(0, 0.56, 0), Vector3(0, 0.69, 0), 0.013, 0.001, mat.call(CHAR), 12)
		"wooden_spade":
			# One piece: a round shaft swelling into a flat carved blade.
			seg(t, Vector3(0, -0.26, 0), Vector3(0, 0.46, 0), 0.019, 0.019, mat.call(PEELED), 10)
			seg(t, Vector3(0, 0.46, 0), Vector3(0, 0.53, 0), 0.019, 0.026, mat.call(PEELED), 10)
			var blade := MeshInstance3D.new()
			blade.mesh = lens(paddle(0.13, 0.22), 0.024, false, 0)
			blade.material_override = mat.call(WOOD)
			blade.position = Vector3(0, 0.63, 0)
			t.add_child(blade)
		"wooden_hoe":
			# One piece of a crooked branch: the shaft, and the blade carved
			# from the side branch, standing out forward at the top.
			seg(t, Vector3(0, -0.26, 0), Vector3(0, 0.62, 0), 0.018, 0.02, mat.call(PEELED), 10)
			var hb := MeshInstance3D.new()
			hb.mesh = lens(paddle(0.09, 0.17), 0.022, false, 0)
			hb.material_override = mat.call(WOOD)
			hb.rotation_degrees = Vector3(80, 0, 0)
			hb.position = Vector3(0, 0.6, 0.1)
			t.add_child(hb)
		"hammerstone":
			# Pecked from a cobble into a squat loaf (Block, 2026-12-25: "clearly
			# refined" from the stone), its two flat striking ends pale from blows.
			t.rotation_degrees = Vector3(-15, 0, 20)
			var cob := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.042
			cm.bottom_radius = 0.042
			cm.height = 0.11
			cm.radial_segments = 10
			cob.mesh = cm
			cob.scale = Vector3(1.0, 1.0, 0.86)
			cob.position.y = 0.02
			cob.material_override = mat.call(STONE)
			t.add_child(cob)
			for e in [-1.0, 1.0]:
				var face := MeshInstance3D.new()
				var fm := CylinderMesh.new()
				fm.top_radius = 0.036
				fm.bottom_radius = 0.036
				fm.height = 0.006
				fm.radial_segments = 10
				face.mesh = fm
				face.scale = Vector3(1.0, 1.0, 0.86)
				face.position.y = 0.02 + e * 0.056
				face.material_override = mat.call(LIMESTONE)   # the battered, paler face
				t.add_child(face)
		"stone_hand_axe":
			# A bifacial hand axe: flake scars on both faces, cortex left on the butt.
			t.rotation_degrees = Vector3(-20, 0, 0)
			var head := MeshInstance3D.new()
			head.mesh = lens(teardrop(0.15, 0.092), 0.042, true, 11)
			head.material_override = mat.call(CHERT)
			head.position.y = 0.05
			t.add_child(head)
		"hafted_stone_axe":
			t.rotation_degrees = Vector3(-30, 55, 0)   # bit turned toward the view
			# A knapped head set through the split top of a haft, glued with
			# pitch and bound with lashing above and below it.
			seg(t, Vector3(0, -0.26, 0), Vector3(0, 0.44, 0), 0.019, 0.017, mat.call(PEELED), 10)
			var knob := MeshInstance3D.new()
			var km := SphereMesh.new()
			km.radius = 0.024
			km.height = 0.04
			knob.mesh = km
			knob.position.y = -0.26
			knob.material_override = mat.call(PEELED)
			t.add_child(knob)
			var head := MeshInstance3D.new()
			head.mesh = lens(teardrop(0.2, 0.1, true), 0.038, true, 23)
			head.material_override = mat.call(CHERT)
			# Outline length forward (the broad bit ahead of the haft, the
			# narrow butt through it), flat faces to the sides.
			head.transform = Transform3D(Basis(Vector3.UP, Vector3.FORWARD, Vector3.LEFT), Vector3(0, 0.36, -0.06))
			t.add_child(head)
			pitch_blob(t, Vector3(0, 0.36, 0), 0.021, mat.call(PITCH))
			lash(t, Vector3(0, 0.30, 0), Vector3.UP, 0.021, 0.035, 5, mat.call(CORD))
			lash(t, Vector3(0, 0.42, 0), Vector3.UP, 0.02, 0.03, 4, mat.call(CORD))
			lash(t, Vector3(0, 0.36, 0), Vector3(0, 1, 1).normalized(), 0.028, 0.012, 2, mat.call(CORD))
			lash(t, Vector3(0, 0.36, 0), Vector3(0, 1, -1).normalized(), 0.028, 0.012, 2, mat.call(CORD))
		"hafted_ground_axe":
			t.rotation_degrees = Vector3(-30, 55, 0)
			# A ground and polished head (smooth faces, no flake scars) through
			# the haft, lashed above and below it (M5 leftovers).
			seg(t, Vector3(0, -0.28, 0), Vector3(0, 0.46, 0), 0.02, 0.018, mat.call(PEELED), 10)
			var gh := MeshInstance3D.new()
			gh.mesh = lens(teardrop(0.21, 0.095, true), 0.04, false, 29)
			gh.material_override = mat.call(CHERT)
			gh.transform = Transform3D(Basis(Vector3.UP, Vector3.FORWARD, Vector3.LEFT), Vector3(0, 0.37, -0.06))
			t.add_child(gh)
			lash(t, Vector3(0, 0.31, 0), Vector3.UP, 0.022, 0.035, 5, mat.call(CORD))
			lash(t, Vector3(0, 0.43, 0), Vector3.UP, 0.021, 0.03, 4, mat.call(CORD))
		"hafted_stone_adze":
			t.rotation_degrees = Vector3(-30, 55, 0)
			# A knee haft: the handle and a short foot bent forward, the ground
			# blade lashed along the foot with its edge across the handle's line.
			seg(t, Vector3(0, -0.28, 0), Vector3(0, 0.36, 0), 0.02, 0.019, mat.call(PEELED), 10)
			seg(t, Vector3(0, 0.36, 0), Vector3(0, 0.40, -0.12), 0.024, 0.022, mat.call(PEELED), 10)
			var ah := MeshInstance3D.new()
			ah.mesh = lens(teardrop(0.15, 0.06, true), 0.03, false, 31)
			ah.material_override = mat.call(CHERT)
			# Outline length down-forward along the foot, flat faces up and down.
			ah.transform = Transform3D(Basis(Vector3.RIGHT, Vector3(0, -0.45, -1).normalized(), Vector3(0, 1, -0.45).normalized()), Vector3(0, 0.37, -0.17))
			t.add_child(ah)
			lash(t, Vector3(0, 0.39, -0.08), Vector3(0, 0.3, -1).normalized(), 0.03, 0.04, 5, mat.call(CORD))
		"stone_knife":
			# A sharp flake set in a wooden handle, bound and glued.
			t.rotation_degrees = Vector3(-60, 0, 0)
			seg(t, Vector3(0, -0.07, 0), Vector3(0, 0.055, 0), 0.016, 0.017, mat.call(PEELED), 10)
			var blade := MeshInstance3D.new()
			blade.mesh = lens(leaf(0.12, 0.034), 0.009, true, 31)
			blade.material_override = mat.call(CHERT)
			blade.position = Vector3(0, 0.1, 0)
			blade.rotation_degrees = Vector3(0, 90, 0)
			t.add_child(blade)
			pitch_blob(t, Vector3(0, 0.06, 0), 0.0165, mat.call(PITCH))
			lash(t, Vector3(0, 0.045, 0), Vector3.UP, 0.018, 0.03, 5, mat.call(CORD))
		"incisor_chisel":
			# A beaver's orange incisor set in a split stick and bound.
			t.rotation_degrees = Vector3(-60, 0, 0)
			seg(t, Vector3(0, -0.09, 0), Vector3(0, 0.05, 0), 0.013, 0.014, mat.call(PEELED), 10)
			var tooth := seg(t, Vector3(0, 0.04, 0), Vector3(0, 0.1, 0.006), 0.007, 0.006, mat.call(INCISOR), 6)
			tooth.scale = Vector3(1.0, 1.0, 0.6)
			lash(t, Vector3(0, 0.035, 0), Vector3.UP, 0.015, 0.025, 4, mat.call(SINEW))
		"wooden_mallet":
			# One piece of hardwood: a thick head left on a carved-down handle.
			t.rotation_degrees = Vector3(-30, 0, 0)
			seg(t, Vector3(0, -0.2, 0), Vector3(0, 0.12, 0), 0.016, 0.019, mat.call(PEELED), 10)
			seg(t, Vector3(0, 0.12, 0), Vector3(0, 0.15, 0), 0.019, 0.04, mat.call(PEELED), 12)
			seg(t, Vector3(0, 0.15, 0), Vector3(0, 0.3, 0), 0.05, 0.052, mat.call(WOOD), 14)
			seg(t, Vector3(0, 0.3, 0), Vector3(0, 0.305, 0), 0.052, 0.046, mat.call(WOOD), 14)
		"club":
			# A hardwood branch thickening to a root knob, bark left on the grip.
			seg(t, Vector3(0, -0.2, 0), Vector3(0, 0.08, 0), 0.017, 0.02, mat.call(BIRCH), 9)
			seg(t, Vector3(0, 0.08, 0), Vector3(0.004, 0.3, 0), 0.02, 0.03, mat.call(PEELED), 10)
			var knob := MeshInstance3D.new()
			var km := SphereMesh.new()
			km.radius = 0.048
			km.height = 0.11
			km.radial_segments = 12
			km.rings = 6
			knob.mesh = km
			knob.material_override = mat.call(WOOD)
			knob.position = Vector3(0.006, 0.34, 0)
			t.add_child(knob)
			seg(t, Vector3(0.02, 0.33, 0.02), Vector3(0.05, 0.35, 0.03), 0.012, 0.006, mat.call(WOOD), 6)
		"flail":
			# A long handle and a shorter stick hanging from its top on a cord loop.
			seg(t, Vector3(0, -0.2, 0), Vector3(0, 0.3, 0), 0.016, 0.017, mat.call(PEELED), 9)
			lash(t, Vector3(0, 0.3, 0), Vector3.UP, 0.02, 0.025, 6, mat.call(CORD))
			seg(t, Vector3(0.0, 0.32, 0.0), Vector3(0.05, 0.34, 0.0), 0.004, 0.004, mat.call(CORD), 5)
			seg(t, Vector3(0.05, 0.34, 0.0), Vector3(0.22, 0.36, 0.0), 0.019, 0.019, mat.call(WOOD), 9)
		"throwing_stick":
			# A flattened, gently bent hardwood stick, thinned to an edge.
			t.rotation_degrees = Vector3(-30, 0, 25)
			var bend := [Vector3(0, -0.2, 0), Vector3(0.02, 0.05, 0), Vector3(0.06, 0.28, 0), Vector3(0.13, 0.46, 0)]
			for i in 3:
				var piece := seg(t, bend[i], bend[i + 1], 0.016, 0.016, mat.call(PEELED), 8)
				piece.scale = Vector3(1.0, 1.0, 0.45)
		"wooden_spear":
			# A long straight pole, the point carved and fire-hardened.
			t.rotation_degrees = Vector3(-70, 0, 0)
			seg(t, Vector3(0, -0.9, 0), Vector3(0, 0.75, 0), 0.017, 0.015, mat.call(PEELED), 10)
			seg(t, Vector3(0, 0.75, 0), Vector3(0, 0.85, 0), 0.015, 0.009, mat.call(SCORCHED), 10)
			seg(t, Vector3(0, 0.85, 0), Vector3(0, 0.94, 0), 0.009, 0.001, mat.call(CHAR), 10)
		"leister":
			# A pole with two carved prongs bound on either side of a centre
			# point, the binding wound tight below them.
			t.rotation_degrees = Vector3(-70, 0, 0)
			seg(t, Vector3(0, -0.9, 0), Vector3(0, 0.62, 0), 0.016, 0.015, mat.call(PEELED), 10)
			seg(t, Vector3(0, 0.62, 0), Vector3(0, 0.8, 0), 0.012, 0.002, mat.call(WOOD), 8)
			for sx: float in [-1.0, 1.0]:
				seg(t, Vector3(0.017 * sx, 0.5, 0), Vector3(0.022 * sx, 0.7, 0), 0.008, 0.007, mat.call(WOOD), 7)
				seg(t, Vector3(0.022 * sx, 0.7, 0), Vector3(0.02 * sx, 0.77, 0), 0.007, 0.001, mat.call(WOOD), 6)
			lash(t, Vector3(0, 0.56, 0), Vector3.UP, 0.024, 0.06, 7, mat.call(CORD))
		"scraper":
			# A thick chert flake held in the hand, its end retouched into a
			# steep rounded scraping edge.
			t.rotation_degrees = Vector3(-50, 0, 0)
			var sc := MeshInstance3D.new()
			sc.mesh = lens(paddle(0.05, 0.075), 0.02, true, 47)
			sc.material_override = mat.call(CHERT)
			sc.position = Vector3(0, 0.03, 0)
			sc.rotation_degrees = Vector3(0, 90, 0)
			t.add_child(sc)
		"grass_brush":
			# A fistful of cut grass bound tight at one end, the other end
			# left loose as bristles.
			t.rotation_degrees = Vector3(-45, 0, 0)
			seg(t, Vector3(0, -0.06, 0), Vector3(0, 0.05, 0), 0.02, 0.022, mat.call(GRASS), 8)
			seg(t, Vector3(0, 0.05, 0), Vector3(0, 0.13, 0), 0.022, 0.034, mat.call(GRASS), 8)
			lash(t, Vector3(0, 0.0, 0), Vector3.UP, 0.021, 0.04, 5, mat.call(CORD))
		"stone_tipped_spear":
			# A straight pole with a knapped point set in its split end,
			# glued and bound with sinew.
			t.rotation_degrees = Vector3(-70, 0, 0)
			seg(t, Vector3(0, -0.9, 0), Vector3(0, 0.78, 0), 0.017, 0.014, mat.call(PEELED), 10)
			var pt := MeshInstance3D.new()
			pt.mesh = lens(teardrop(0.15, 0.05), 0.014, true, 61)
			pt.material_override = mat.call(CHERT)
			pt.position = Vector3(0, 0.84, 0)
			pt.rotation_degrees = Vector3(0, 90, 0)
			t.add_child(pt)
			pitch_blob(t, Vector3(0, 0.785, 0), 0.016, mat.call(PITCH))
			lash(t, Vector3(0, 0.755, 0), Vector3.UP, 0.016, 0.05, 7, mat.call(SINEW))
		"bow":
			# A self bow: a stave thick at the grip and tapering to the
			# nocks, bent by its string; the grip wrapped with cord.
			t.rotation_degrees = Vector3(-12, 0, 8)
			var limb: Array[Vector3] = []
			for i in 13:
				var u := -1.0 + i / 6.0
				limb.append(Vector3(0, u * 0.6, -0.13 * (1.0 - u * u) + 0.13))
			for i in 12:
				var u0 := absf(-1.0 + i / 6.0)
				var u1 := absf(-1.0 + (i + 1) / 6.0)
				var limb_piece := seg(t, limb[i], limb[i + 1], 0.016 - 0.009 * u0, 0.016 - 0.009 * u1, mat.call(PEELED), 8)
				limb_piece.scale = Vector3(1.25, 1.0, 0.75)
			seg(t, limb[0], limb[12], 0.0016, 0.0016, mat.call(SINEW), 4)
			lash(t, Vector3(0, 0.0, 0.0), Vector3.UP, 0.017, 0.09, 10, mat.call(CORD))
			for tip: Vector3 in [limb[0], limb[12]]:
				lash(t, tip, Vector3.UP, 0.0075, 0.012, 3, mat.call(SINEW))
		"spear_thrower":
			# A carved board with a grip at one end and a bone spur bound on
			# at the other, to seat the butt of a dart.
			t.rotation_degrees = Vector3(-55, 0, 0)
			seg(t, Vector3(0, -0.08, 0), Vector3(0, 0.03, 0), 0.016, 0.014, mat.call(PEELED), 9)
			var board := seg(t, Vector3(0, 0.03, 0), Vector3(0, 0.44, 0), 0.014, 0.012, mat.call(WOOD), 8)
			board.scale = Vector3(1.4, 1.0, 0.6)
			seg(t, Vector3(0, 0.425, -0.006), Vector3(0, 0.4, -0.03), 0.006, 0.002, mat.call(BONE), 6)
			lash(t, Vector3(0, 0.435, 0), Vector3.UP, 0.017, 0.022, 4, mat.call(SINEW))
			lash(t, Vector3(0, -0.02, 0), Vector3.UP, 0.016, 0.05, 6, mat.call(CORD))
		"winnowing_basket":
			# A shallow woven tray held level in both hands, its far side low so
			# the husks blow off it (WindToss; Block, 2026-12-29).
			t.rotation_degrees = Vector3(6, 0, 0)
			var weave: Variant = ["", Color(0.62, 0.5, 0.3), Color(1, 1, 1)]
			var dark: Variant = ["", Color(0.46, 0.36, 0.21), Color(1, 1, 1)]
			for i in 7:   # the strands across, pale and dark by turns
				_slab(t, Vector3(-0.27, 0.0, -0.18 + 0.06 * i), Vector3(0.48, 0.014, 0.06), mat.call(weave if i % 2 == 0 else dark))
			for x: float in [-0.52, -0.02]:
				_slab(t, Vector3(x, 0.025, 0.0), Vector3(0.024, 0.06, 0.42), mat.call(dark))
			_slab(t, Vector3(-0.27, 0.03, 0.2), Vector3(0.5, 0.07, 0.024), mat.call(dark))
			_slab(t, Vector3(-0.27, 0.015, -0.2), Vector3(0.5, 0.035, 0.024), mat.call(dark))
		"fishing_pole":
			FishingPole.build(t, mat)   # jointed, so it bends to the fish
		"drop_spindle":
			# A thin peeled shaft hanging from the hand by its thread, the clay
			# whorl near the foot and spun thread wound in a cone above it
			# (question 332).
			t.rotation_degrees = Vector3(-8, 0, 0)
			var low := Node3D.new()   # what sinks as the thread grows (SpinCue.sink)
			low.name = SPINDLE_LOW
			t.add_child(low)
			# Square whorl, darker shaft and a stepped cop, after Block's
			# reference sheet (2026-12-18).
			var shaft: Variant = ["surface.wood", Color(0.46, 0.32, 0.2), Color(0.66, 0.5, 0.36)]
			seg(low, Vector3(0, -0.3, 0), Vector3(0, -0.03, 0), 0.0055, 0.005, mat.call(shaft), 4)
			seg(low, Vector3(0, -0.03, 0), Vector3(0, 0.0, 0), 0.0045, 0.0035, mat.call(PEELED), 4)   # the pale notched tip
			seg(low, Vector3(0, -0.275, 0), Vector3(0, -0.258, 0), 0.032, 0.032, mat.call(["", Color(0.55, 0.27, 0.16), Color(1, 1, 1)]), 4)   # square whorl, fired red
			for i in 5:
				var y0 := -0.258 + 0.014 * float(i)
				var r := 0.024 - 0.0042 * float(i)
				seg(low, Vector3(0, y0, 0), Vector3(0, y0 + 0.014, 0), r, r, mat.call(YARN), 4)   # the cop of spun thread
			var line := seg(t, Vector3(0, 0.0, 0), Vector3(0.004, 0.14, 0.0), 0.0012, 0.0012, mat.call(YARN), 4)   # up to the fingers
			line.name = SPINDLE_LINE
			line.set_meta("at", line.position)
		"bone_awl", "antler_awl":
			# A bone splinter ground to a fine point, the joint end left as
			# the grip.
			t.rotation_degrees = Vector3(-55, 0, 0)
			seg(t, Vector3(0, -0.05, 0), Vector3(0, -0.025, 0), 0.011, 0.013, mat.call(BONE), 8)
			seg(t, Vector3(0, -0.025, 0), Vector3(0, 0.03, 0), 0.013, 0.007, mat.call(BONE), 8)
			seg(t, Vector3(0, 0.03, 0), Vector3(0, 0.11, 0), 0.007, 0.0008, mat.call(BONE), 8)
		"bone_needle", "antler_needle":
			# A thin polished sliver with a drilled eye, threaded with sinew.
			t.rotation_degrees = Vector3(-55, 0, 0)
			var shaft := seg(t, Vector3(0, -0.035, 0), Vector3(0, 0.02, 0), 0.0032, 0.0028, mat.call(BONE), 7)
			shaft.scale = Vector3(1.3, 1.0, 0.7)
			seg(t, Vector3(0, 0.02, 0), Vector3(0, 0.055, 0), 0.0028, 0.0005, mat.call(BONE), 7)
			lash(t, Vector3(0, -0.03, 0), Vector3.FORWARD, 0.0016, 0.004, 1, mat.call(CHAR))
			seg(t, Vector3(0, -0.03, 0), Vector3(0.012, -0.075, 0.004), 0.0009, 0.0009, mat.call(SINEW), 4)
			seg(t, Vector3(0.012, -0.075, 0.004), Vector3(0.004, -0.13, 0.0), 0.0009, 0.0009, mat.call(SINEW), 4)
		"antler_hammer":
			# A short length of antler beam, the burr knob at the striking end.
			t.rotation_degrees = Vector3(-30, 0, 15)
			seg(t, Vector3(0, -0.08, 0), Vector3(0.006, 0.1, 0), 0.02, 0.022, mat.call(ANTLER), 9)
			var knob := MeshInstance3D.new()
			var km := SphereMesh.new()
			km.radius = 0.032
			km.height = 0.04
			km.radial_segments = 10
			km.rings = 5
			knob.mesh = km
			knob.position = Vector3(0.006, 0.11, 0)
			knob.material_override = mat.call(ANTLER)
			t.add_child(knob)
		"harpoon":
			# A pole with a barbed antler point set in its split tip and bound.
			t.rotation_degrees = Vector3(-70, 0, 0)
			seg(t, Vector3(0, -0.9, 0), Vector3(0, 0.74, 0), 0.016, 0.014, mat.call(PEELED), 10)
			seg(t, Vector3(0, 0.7, 0), Vector3(0, 0.92, 0), 0.008, 0.001, mat.call(ANTLER), 7)
			for k in 3:
				var y := 0.76 + k * 0.045
				seg(t, Vector3(0.005, y, 0), Vector3(0.016, y - 0.025, 0), 0.004, 0.001, mat.call(ANTLER), 5)
			lash(t, Vector3(0, 0.71, 0), Vector3.UP, 0.017, 0.05, 6, mat.call(SINEW))
		"tusk_scraper":
			# A split boar tusk, a curved ivory blade held between the fingers.
			t.rotation_degrees = Vector3(-50, 0, 0)
			var pts := [Vector3(0, -0.04, 0), Vector3(0.008, 0.0, 0), Vector3(0.02, 0.035, 0), Vector3(0.04, 0.06, 0)]
			for i in 3:
				var piece := seg(t, pts[i], pts[i + 1], 0.011 - i * 0.003, 0.009 - i * 0.003, mat.call(TUSK), 7)
				piece.scale = Vector3(1.0, 1.0, 0.5)
		"pressure_flaker":
			# A whole bone, its knuckle the grip, the other end ground to a
			# blunt tip for pressing flakes off an edge.
			t.rotation_degrees = Vector3(-50, 0, 0)
			var joint := MeshInstance3D.new()
			var jm := SphereMesh.new()
			jm.radius = 0.019
			jm.height = 0.032
			jm.radial_segments = 10
			jm.rings = 5
			joint.mesh = jm
			joint.position = Vector3(0, -0.085, 0)
			joint.material_override = mat.call(BONE)
			t.add_child(joint)
			seg(t, Vector3(0, -0.08, 0), Vector3(0, 0.06, 0), 0.011, 0.009, mat.call(BONE), 9)
			seg(t, Vector3(0, 0.06, 0), Vector3(0, 0.1, 0), 0.009, 0.004, mat.call(BONE), 9)
			seg(t, Vector3(0, 0.1, 0), Vector3(0, 0.106, 0), 0.004, 0.0025, mat.call(SCORCHED), 8)
		"chert_flake":
			# A long, thin blade flake struck from a core (Block, 2026-12-25: "flakes
			# should have a more blade shape"), held between the fingers.
			t.rotation_degrees = Vector3(-50, 0, 0)
			var fl := MeshInstance3D.new()
			fl.mesh = lens(leaf(0.105, 0.03), 0.007, true, 73)
			fl.material_override = mat.call(CHERT)
			fl.position = Vector3(0, 0.03, 0)
			fl.rotation_degrees = Vector3(0, 90, 0)
			t.add_child(fl)
		"mussel_shell":
			# One valve of a river mussel: dark outside, pale mother-of-pearl
			# inside, its lip the working edge.
			t.rotation_degrees = Vector3(-50, 0, 0)
			var outer := MeshInstance3D.new()
			outer.mesh = lens(teardrop(0.1, 0.055, true), 0.02, false, 0)
			outer.material_override = mat.call(SHELL)
			outer.position = Vector3(0, 0.03, 0)
			outer.rotation_degrees = Vector3(0, 90, 0)
			t.add_child(outer)
			var inner := MeshInstance3D.new()
			inner.mesh = lens(teardrop(0.088, 0.045, true), 0.006, false, 0)
			inner.material_override = mat.call(NACRE)
			inner.position = Vector3(0.0085, 0.03, 0)
			inner.rotation_degrees = Vector3(0, 90, 0)
			t.add_child(inner)
		"pyrite":
			# A knobbly brassy nodule, one face battered from striking.
			t.rotation_degrees = Vector3(-15, 0, 20)
			var rng_off := [Vector3(0, 0.02, 0), Vector3(0.018, 0.03, 0.006), Vector3(-0.014, 0.012, 0.01), Vector3(0.004, 0.036, -0.014), Vector3(-0.006, 0.004, -0.012)]
			var radii := [0.03, 0.02, 0.021, 0.018, 0.019]
			for i in 5:
				var lump := MeshInstance3D.new()
				var lm := SphereMesh.new()
				lm.radius = radii[i]
				lm.height = float(radii[i]) * 1.8
				lm.radial_segments = 8
				lm.rings = 4
				lump.mesh = lm
				lump.position = rng_off[i]
				lump.material_override = mat.call(PYRITE)
				lump.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				t.add_child(lump)
		"tongs":
			# A green stick split down most of its length and bent apart,
			# bound at the hinge so it doesn't split further.
			for sx: float in [-1.0, 1.0]:
				var a := Vector3(0.004 * sx, -0.2, 0)
				var b := Vector3(0.028 * sx, 0.06, 0)
				var c := Vector3(0.014 * sx, 0.3, 0)
				seg(t, a, b, 0.008, 0.008, mat.call(GREEN_WOOD), 7)
				seg(t, b, c, 0.008, 0.006, mat.call(GREEN_WOOD), 7)
			seg(t, Vector3(0, -0.26, 0), Vector3(0, -0.19, 0), 0.012, 0.011, mat.call(GREEN_WOOD), 8)
			lash(t, Vector3(0, -0.2, 0), Vector3.UP, 0.013, 0.03, 4, mat.call(CORD))
		"fire_drill":
			# A straight spindle, its tip blackened from drilling.
			t.rotation_degrees = Vector3(-20, 0, 0)
			seg(t, Vector3(0, -0.2, 0), Vector3(0, 0.3, 0), 0.009, 0.009, mat.call(PEELED), 8)
			seg(t, Vector3(0, -0.23, 0), Vector3(0, -0.2, 0), 0.006, 0.009, mat.call(CHAR), 8)
		"bow_drill":
			# A bent bow with its cord taken once round the spindle.
			t.rotation_degrees = Vector3(-10, 0, 0)
			var bow: Array[Vector3] = []
			for i in 7:
				var u := -1.0 + i / 3.0
				bow.append(Vector3(u * 0.24, 0.05 * (1.0 - u * u), 0))
			for i in 6:
				seg(t, bow[i], bow[i + 1], 0.011, 0.011, mat.call(BIRCH), 7)
			var sp := Vector3(0.03, 0.0, 0.02)
			seg(t, sp + Vector3(0, -0.14, 0), sp + Vector3(0, 0.16, 0), 0.008, 0.008, mat.call(PEELED), 8)
			seg(t, bow[0], sp + Vector3(-0.009, 0.0, 0), 0.0018, 0.0018, mat.call(CORD), 4)
			seg(t, sp + Vector3(0.009, 0.0, 0), bow[6], 0.0018, 0.0018, mat.call(CORD), 4)
			lash(t, sp, Vector3.UP, 0.0095, 0.006, 1, mat.call(CORD))
		"bark_torch", "pitch_torch", "tallow_torch", "mullein_torch":
			# A stick with its head wrapped: a cone of rolled bark pinched in a
			# split end, or a cross-split head wound with bark or fibre and
			# worked with pitch or tallow. "flame_at" marks where it burns.
			seg(t, Vector3(0, -0.24, 0), Vector3(0, 0.26, 0), 0.016, 0.017, mat.call(WOOD))
			var flame_y := 0.42
			match tool_id:
				"bark_torch":
					seg(t, Vector3(0, 0.18, 0), Vector3(0, 0.4, 0), 0.02, 0.045, mat.call(BIRCH), 10)
					lash(t, Vector3(0, 0.2, 0), Vector3.UP, 0.022, 0.01, 2, mat.call(CORD))
				"pitch_torch":
					seg(t, Vector3(0, 0.24, 0), Vector3(0, 0.39, 0), 0.03, 0.034, mat.call(PITCH), 10)
					pitch_blob(t, Vector3(0, 0.39, 0), 0.03, mat.call(PITCH))
				"mullein_torch":
					# A dried mullein stalk (no stick): the knobbly seed spike dipped in fat.
					seg(t, Vector3(0, 0.2, 0), Vector3(0, 0.44, 0), 0.022, 0.016, mat.call(TALLOW), 8)
					flame_y = 0.45
				"tallow_torch":
					seg(t, Vector3(0, 0.24, 0), Vector3(0, 0.39, 0), 0.03, 0.033, mat.call(TALLOW), 10)
					lash(t, Vector3(0, 0.28, 0), Vector3.UP, 0.032, 0.008, 3, mat.call(CORD))
					flame_y = 0.4
			var fa := Node3D.new()
			fa.name = "flame_at"
			fa.position = Vector3(0, flame_y, 0)
			t.add_child(fa)
		"panning_dish":
			# A wide, shallow dish carved from one piece of wood, held tilted
			# toward you as if swirling a panful.
			t.rotation_degrees = Vector3(-20, 0, 0)
			var dish := MeshInstance3D.new()
			dish.mesh = PotModels.build([[0.0, 0.0], [0.06, 0.0], [0.15, 0.025], [0.2, 0.05], [0.205, 0.062], [0.192, 0.062],
				[0.14, 0.033], [0.055, 0.012], [0.0, 0.012]])
			dish.material_override = mat.call(WOOD)
			dish.position = Vector3(0, 0.05, 0.12)
			t.add_child(dish)
		"fat_lamp":
			# A pecked limestone bowl held flat, fat in the hollow and a wick
			# resting on the rim.
			t.rotation_degrees = Vector3(-8, 0, 0)
			var bowl := MeshInstance3D.new()
			var bm := CylinderMesh.new()
			bm.top_radius = 0.065
			bm.bottom_radius = 0.05
			bm.height = 0.045
			bm.radial_segments = 12
			bowl.mesh = bm
			bowl.material_override = mat.call(LIMESTONE)
			t.add_child(bowl)
			var fat := MeshInstance3D.new()
			var fm := CylinderMesh.new()
			fm.top_radius = 0.05
			fm.bottom_radius = 0.05
			fm.height = 0.004
			fm.radial_segments = 12
			fat.mesh = fm
			fat.material_override = mat.call(FAT)
			fat.position.y = 0.022
			t.add_child(fat)
			seg(t, Vector3(-0.01, 0.024, 0), Vector3(0.048, 0.034, 0), 0.004, 0.004, mat.call(CORD), 5)
			var fa := Node3D.new()
			fa.name = "flame_at"
			fa.position = Vector3(0.05, 0.036, 0)
			t.add_child(fa)
		"clay_lamp":
			# A square clay dish (question 244, box model), fat in it and the wick on its lug.
			t.rotation_degrees = Vector3(-8, 0, 0)
			var dish := MeshInstance3D.new()
			dish.mesh = PotModels.mesh("lamp")
			dish.material_override = mat.call(FIRED_CLAY)
			dish.scale = Vector3(0.8, 0.8, 0.8)
			t.add_child(dish)
			var fat := MeshInstance3D.new()
			var fm := BoxMesh.new()   # square, like the box-model dish
			fm.size = Vector3(0.118, 0.004, 0.118)
			fat.mesh = fm
			fat.material_override = mat.call(FAT)
			fat.position.y = 0.026
			t.add_child(fat)
			seg(t, Vector3(0.0, 0.028, 0), Vector3(0.076, 0.038, 0), 0.004, 0.004, mat.call(CORD), 5)
			var fa := Node3D.new()
			fa.name = "flame_at"
			fa.position = Vector3(0.078, 0.04, 0)
			t.add_child(fa)
	return t


## A flat-sided slab, middle at `at`.
static func _slab(root: Node3D, at: Vector3, size: Vector3, m: Material) -> void:
	var b := BoxMesh.new()
	b.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.material_override = m
	mi.position = at
	root.add_child(mi)


## A tapered round part from a to b (radii r0 at a, r1 at b).
static func seg(root: Node3D, a: Vector3, b: Vector3, r0: float, r1: float, m: Material, sides := 9) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.bottom_radius = r0
	cm.top_radius = r1
	cm.height = a.distance_to(b)
	cm.radial_segments = sides
	cm.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = m
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	mi.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


## Lashing: `turns` cord rings wound side by side round a part, over `width`
## along axis.
static func lash(root: Node3D, center: Vector3, axis: Vector3, r: float, width: float, turns: int, m: Material) -> void:
	var cord_r := maxf(0.0018, width / float(maxi(1, turns)) * 0.5)
	var y := axis.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var basis := Basis(x, y, x.cross(y))
	for i in turns:
		var tm := TorusMesh.new()
		tm.inner_radius = r
		tm.outer_radius = r + cord_r * 2.0
		tm.rings = 14
		tm.ring_segments = 5
		var mi := MeshInstance3D.new()
		mi.mesh = tm
		mi.material_override = m
		var off := (float(i) - float(turns - 1) * 0.5) * cord_r * 2.0
		mi.transform = Transform3D(basis, center + y * off)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)


## A lump of pitch glue round a joint.
static func pitch_blob(root: Node3D, at: Vector3, r: float, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 1.2
	sm.radial_segments = 10
	sm.rings = 5
	mi.mesh = sm
	mi.position = at
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


## A biconvex slab from a closed outline in the XY plane, thick along Z and
## thin at the edge. knapped: flat-shaded with a ring of irregular flake
## scars between edge and ridge (seeded), else smooth.
static func lens(outline: PackedVector2Array, thick: float, knapped: bool, seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var n := outline.size()
	var c := Vector2.ZERO
	for p in outline:
		c += p
	c /= float(n)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1 if knapped else 0)
	for side: float in [1.0, -1.0]:
		var mid: Array[Vector3] = []
		for i in n:
			var k := 0.55 + (rng.randf_range(-0.12, 0.12) if knapped else 0.0)
			var p := c + (outline[i] - c) * k
			var z := thick * 0.5 * (0.72 + (rng.randf_range(-0.12, 0.12) if knapped else 0.0)) * side
			mid.append(Vector3(p.x, p.y, z))
		var top := Vector3(c.x, c.y, thick * 0.5 * side)
		for i in n:
			var j := (i + 1) % n
			var e0 := Vector3(outline[i].x, outline[i].y, 0)
			var e1 := Vector3(outline[j].x, outline[j].y, 0)
			_tri(st, e0, e1, mid[j], side)
			_tri(st, e0, mid[j], mid[i], side)
			_tri(st, mid[i], mid[j], top, side)
	st.generate_normals()
	return st.commit()


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, side: float) -> void:
	# Wind so the front faces outward on both faces of the slab.
	if side > 0.0:
		for v in [a, c, b]:
			st.add_vertex(v)
	else:
		for v in [a, b, c]:
			st.add_vertex(v)


## A teardrop outline (point up along +Y), centred on the origin; flipped
## puts the round end up.
static func teardrop(length: float, width: float, flipped := false) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 16:
		var a := float(i) / 16.0 * TAU
		var y := -cos(a)
		var w := sin(a) * width * 0.5 * (0.55 + 0.45 * (1.0 - y) * 0.5) * sqrt(maxf(0.0, 1.0 - 0.15 * y))
		pts.append(Vector2(w, y * length * 0.5 * (-1.0 if flipped else 1.0)))
	return pts


## A long, narrow flake blade: straight back, curved edge, pointed tip.
static func leaf(length: float, width: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 14:
		var a := float(i) / 14.0 * TAU
		var y := -cos(a)
		var w := sin(a) * width * 0.5 * (1.15 - 0.6 * maxf(0.0, y))
		if w < 0.0:
			w *= 0.45   # the thick back
		pts.append(Vector2(w, y * length * 0.5))
	return pts


## A spade blade: rounded shoulders, slightly narrowing to a rounded edge.
static func paddle(width: float, length: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 20:
		var a := float(i) / 20.0 * TAU
		var y := -cos(a)
		var w := signf(sin(a)) * pow(absf(sin(a)), 0.6) * width * 0.5 * (0.92 - 0.12 * y)
		pts.append(Vector2(w, signf(y) * pow(absf(y), 0.8) * length * 0.5))
	return pts


## Block's primitive tool pack model for tool_id (its scene, chert reddened),
## or null when the tool isn't in the pack or the file is missing.
static func pack_model(tool_id: String) -> Node3D:
	var key := tool_id   # "<tool>~<stone>" draws its chert in that stone
	tool_id = StoneLooks.split(key)[0]
	if not PACK.has(tool_id):
		return null
	# The blocky voxel stand-in of the pack model (question 580, Block): same
	# frame, chert already reddened by the voxelizer.
	var vox := VoxelItems.node(key)
	if vox != null and VoxelItems.source(tool_id).begins_with("tools/"):
		return vox
	if vox != null:
		vox.free()
	var path := PACK_DIR + String(PACK[tool_id]) + "_v01.glb"
	if not ResourceLoader.exists(path):
		return null
	var ps := load(path) as PackedScene
	if ps == null:
		return null
	var root := ps.instantiate() as Node3D
	if root == null:
		return null
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for si in m.mesh.get_surface_count():
			var src := m.get_active_material(si) as StandardMaterial3D
			if src != null:
				m.set_surface_override_material(si, _pack_material(src))
	return root


## A pack material with its chert given the game's red (Block), built once
## per source material and shared through Engine metadata. Its textures stay
## as the pack made them while question 140 (texture size in model packs) is
## open.
static func _pack_material(src: StandardMaterial3D) -> StandardMaterial3D:
	var cache: Dictionary = Engine.get_meta("held_pack_mats", {})
	var key := src.get_instance_id()
	if cache.has(key):
		return cache[key]
	var m := src.duplicate() as StandardMaterial3D
	if src.resource_name.begins_with("chert"):
		m.albedo_color = m.albedo_color * CHERT_RED
	cache[key] = m
	Engine.set_meta("held_pack_mats", cache)
	return m


## Painted hides and other items without a grip model use their ground mesh.
## An item with no held model, as held in a hand in first person (a part
## held to join in the hands, HandAssembly; Block, 2026-12-27): its voxel
## item model, a long thin one (a haft, a pole) stood up through the fist
## and leaning with it (long_m long, its grip a third of the way up), any
## other turned up toward the eye (size across), since its model is made to
## lie on the ground. null when it has no voxel model.
static func in_hand(item_id: String, size: float, long_m: float, lean_deg: float, face_deg: float) -> Node3D:
	if not VoxelItems.has_model(item_id):
		return null
	var obj := Node3D.new()
	var part := MeshInstance3D.new()
	part.mesh = VoxelItems.mesh(item_id)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var b := part.mesh.get_aabb()
	var dims := [b.size.x, b.size.y, b.size.z]
	var longest := maxf(b.size.x, b.size.z)
	var others: Array = dims.duplicate()
	others.erase(longest)
	var long := longest > 2.5 * maxf(0.001, maxf(float(others[0]), float(others[1])))
	var turn := Basis.IDENTITY
	if long:
		# Stand the long side up (y), then lean it forward like a held shaft.
		turn = Basis(Vector3.BACK, PI * 0.5) if b.size.x >= b.size.z else Basis(Vector3.RIGHT, -PI * 0.5)
		turn = Basis(Vector3.RIGHT, deg_to_rad(lean_deg)) * turn
	else:
		turn = Basis(Vector3.RIGHT, deg_to_rad(face_deg))
	var fit := (long_m if long else size) / maxf(0.01, longest if long else b.get_longest_axis_size())
	var centre := turn * (b.get_center() * fit)
	part.transform = Transform3D(turn.scaled(Vector3.ONE * fit), -centre)
	if long:
		part.position += Basis(Vector3.RIGHT, deg_to_rad(lean_deg)) * Vector3(0, long_m / 6.0, 0)
	else:
		part.position += Vector3(0, size * 0.4, 0)   # sat on the fist, not inside it
	obj.add_child(part)
	return obj


static func painted_fallback(item_id: String, size := 0.24) -> Node3D:
	var obj := Node3D.new()
	var part := MeshInstance3D.new()
	part.mesh = VoxelItems.mesh(item_id) if VoxelItems.has_model(item_id) else EntityViews._shape_mesh(EntityViews.shape_of(item_id))
	if not VoxelItems.has_model(item_id):
		var surface := StandardMaterial3D.new()
		surface.albedo_color = ItemDefs.color(item_id)
		part.material_override = surface
	var bounds := part.mesh.get_aabb()
	var fit := size / maxf(0.01, bounds.get_longest_axis_size())
	part.scale = Vector3.ONE * fit
	part.position = -bounds.get_center() * fit
	obj.add_child(part)
	return obj
