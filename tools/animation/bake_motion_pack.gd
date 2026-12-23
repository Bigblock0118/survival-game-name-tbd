extends SceneTree
## Bakes Block's motion pack (tools/animation/pack_v03: Godot 4 GLB animation
## libraries on a 28-bone humanoid) into data/motion_pack.json, retargeted
## onto the game's own rigs:
## - third person: PlayerModel's pivot joints (hips, torso, neck, shoulders,
##   elbows, hips/knees of the legs) and the right hand's tool holder "held"
##   that RemotePlayers puts under elbow_r;
## - first person: the held tool's pivot under the camera (ActionFeedback).
## Run from the repository root (tools/ is ignored by Godot's importer, the
## script still runs):
##   godot --headless --path . -s res://tools/animation/bake_motion_pack.gd
## Keys are kept where linear interpolation would miss by more than a small
## tolerance, so the file stays small. Rotations are quaternions (slerped by
## ActionMotions), positions metres.

const PACK_DIR := "res://tools/animation/pack_v03/"
const TP_FILE := "survival_third_person_motions_v03.glb"
const FP_FILE := "survival_first_person_motions_v03.glb"
const OUT := "res://data/motion_pack.json"
const FPS := 60.0
## Pack clip -> game motion, and the clip's first event (when the blow lands).
const CLIPS := {
	"axe_chop": ["chop", "chop_impact"],
	"digging_stick": ["dig", "dig_contact"],
	"knapping": ["knap", "knap_tap_1"],
	"fire_drill": ["drill", "drill_work_start"],
	"spear_throw": ["throw", "release"],
	"eat": ["eat", "consume"],
}
## Game joint -> pack bone whose world turn it copies.
const MAP := {
	"hips": "Hips", "torso": "Chest", "neck": "Head",
	"shoulder_r": "RightUpperArm", "elbow_r": "RightLowerArm",
	"shoulder_l": "LeftUpperArm", "elbow_l": "LeftLowerArm",
	"hip_r": "RightUpperLeg", "knee_r": "RightLowerLeg",
	"hip_l": "LeftUpperLeg", "knee_l": "LeftLowerLeg",
}
const PARENT := {
	"hips": "", "torso": "hips", "neck": "torso", "shoulder_r": "torso", "elbow_r": "shoulder_r",
	"shoulder_l": "torso", "elbow_l": "shoulder_l", "hip_r": "hips", "knee_r": "hip_r",
	"hip_l": "hips", "knee_l": "hip_l", "held": "elbow_r",
}
const ORDER := ["hips", "torso", "neck", "shoulder_r", "elbow_r", "shoulder_l", "elbow_l", "hip_r", "knee_r", "hip_l", "knee_l", "held"]
const LEGS := ["hip_r", "knee_r", "hip_l", "knee_l"]
## Clips whose legs (and hips) are kept: whole-body actions. The others
## (eating, knapping) drive only the upper body, so a walking, sitting or
## crouching co-op player keeps their stance's legs under the motion.
const KEEP_LEGS := ["axe_chop", "digging_stick", "fire_drill", "spear_throw"]
const TOL_DEG := 0.8
## Share of each end of a clip spent easing between the game's rest and the pack.
const BLEND := 0.1
const TOL_M := 0.003
const TOL_ARM := 0.01   # shoulder points for the first-person forearms (m)

var _rest_tp := {}     # pack bone -> rest-aligned global Basis (arms hanging)


func _init() -> void:
	var tp := _load(TP_FILE)
	var fp := _load(FP_FILE)
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PACK_DIR + "manifest.json"))
	var game := _game_rest()
	var out := {}
	for clip in CLIPS:
		var motion: String = CLIPS[clip][0]
		var info: Dictionary = (manifest["clips"] as Dictionary)[clip]
		var length: float = float(info["duration_seconds"])
		var ev: float = float((info["events"] as Dictionary)[CLIPS[clip][1]])
		var tp_keys := _bake_tp(tp, clip, length, game)
		var fp_keys := _bake_fp(fp, clip, length)
		out[motion] = {
			"source": "%s (motion pack v03)" % clip,
			"length_s": length,
			"impact": snappedf(ev / length, 0.001),
			"min_s": snappedf(length * 0.5, 0.01),
			"max_s": length,
			"fp": fp_keys,
			"tp": tp_keys,
		}
		print("%s -> %s: %d tp keys, %d fp keys" % [clip, motion, tp_keys.size(), fp_keys.size()])
	_write(out)
	tp.free()
	fp.free()
	# The game-rest probe loads these textures; free them before the renderer.
	Engine.remove_meta("player_model_textures")
	Engine.remove_meta(BlockTextures.META)
	quit()


func _load(file: String) -> Node:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var err := doc.append_from_file(ProjectSettings.globalize_path(PACK_DIR + file), st)
	assert(err == OK, "can't read " + file)
	var root := doc.generate_scene(st)
	get_root().add_child(root)
	return root


func _skel(root: Node) -> Skeleton3D:
	return root.find_child("Skeleton3D", true, false) as Skeleton3D


## Every bone's global pose (skeleton space) at time t of a clip.
func _sample(root: Node, clip: String, t: float) -> Dictionary:
	var ap := root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap.current_animation != clip:
		ap.play(clip)
	ap.seek(t, true)
	var sk := _skel(root)
	var g := {}
	for b in sk.get_bone_count():
		var local := sk.get_bone_pose(b)
		var p := sk.get_bone_parent(b)
		g[b] = local if p < 0 else (g[p] as Transform3D) * local
	var out := {}
	for b in sk.get_bone_count():
		out[sk.get_bone_name(b)] = g[b]
	return out


## The pack's rest pose with the arms let down to the sides, as PlayerModel
## stands (the pack's own rest is a T-pose).
func _aligned_rest(sk: Skeleton3D) -> Dictionary:
	var out := {}
	for b in sk.get_bone_count():
		var n := sk.get_bone_name(b)
		var r := sk.get_bone_global_rest(b).basis
		if n.begins_with("Right") and (n.contains("Arm") or n.contains("Hand") or n.contains("Grip")):
			r = Basis(Vector3.BACK, -PI / 2.0) * r
		elif n.begins_with("Left") and (n.contains("Arm") or n.contains("Hand") or n.contains("Grip")):
			r = Basis(Vector3.BACK, PI / 2.0) * r
		out[n] = r
	return out


## PlayerModel's joints at rest: local and global bases, and the hips height.
func _game_rest() -> Dictionary:
	var model := PlayerModel.build({}, Callable(), "male")
	var el: Node3D = model.get_node("hips/torso/shoulder_r/elbow_r")
	var hand := Node3D.new()
	hand.name = "held"
	hand.position = RemotePlayers.HELD_POS
	hand.rotation_degrees = RemotePlayers.HELD_ROT
	el.add_child(hand)
	var local := {}
	var glob := {}
	for j in ORDER:
		var n := model.find_child(j, true, false) as Node3D
		local[j] = n.basis
		var par: String = PARENT[j]
		glob[j] = n.basis if par == "" else (glob[par] as Basis) * n.basis
	var hips_y: float = (model.get_node("hips") as Node3D).position.y
	model.free()
	return {"local": local, "global": glob, "hips_y": hips_y}


func _bake_tp(root: Node, clip: String, length: float, game: Dictionary) -> Array:
	var sk := _skel(root)
	if _rest_tp.is_empty():
		_rest_tp = _aligned_rest(sk)
	var turn := Basis(Vector3.UP, PI)   # the pack faces -Z, PlayerModel +Z
	var tool_tilt := Basis.from_euler(Vector3(deg_to_rad(-35), 0, 0))   # HeldModels.build's tilt
	var hips_rest: Vector3 = sk.get_bone_global_rest(sk.find_bone("Hips")).origin
	var scale: float = float(game["hips_y"]) / hips_rest.y
	var frames := []
	var n := int(ceil(length * FPS))
	for i in range(1, n):
		var t := float(i) / FPS
		var g := _sample(root, clip, t)
		var tgt := {}
		var key := {}
		for j in ORDER:
			var want: Basis
			if j == "held":
				want = turn * (g["RightGrip"] as Transform3D).basis * tool_tilt.inverse()
			else:
				var bone: String = MAP[j]
				var d: Basis = (g[bone] as Transform3D).basis * (_rest_tp[bone] as Basis).inverse()
				want = turn * d * turn.inverse() * (game["global"][j] as Basis)
			want = want.orthonormalized()
			tgt[j] = want
			var par: String = PARENT[j]
			var loc: Basis = want if par == "" else (tgt[par] as Basis).inverse() * want
			var off := Quaternion((game["local"][j] as Basis).orthonormalized()).inverse() * Quaternion(loc.orthonormalized())
			key[j] = Quaternion.IDENTITY.slerp(off.normalized(), _blend(t / length))
		var hp: Vector3 = turn * (((g["Hips"] as Transform3D).origin - hips_rest) * scale)
		key["hips_pos"] = hp * _blend(t / length)
		frames.append([t / length, key])
	if clip == "eat":
		# Q473 (Block): smooth the source's two rapid lower-arm flips.
		# The held item's world orientation is preserved as the elbow eases.
		_smooth_eat(frames, Quaternion(game["local"]["held"]))
	if not clip in KEEP_LEGS:
		for f in frames:
			for j in LEGS + ["hips", "hips_pos"]:
				(f[1] as Dictionary).erase(j)
	return _thin(frames)


## Smooth the retargeted forearm across the two source discontinuities.
## Recalculate the local tool holder so its authored world turn stays intact.
func _smooth_eat(frames: Array, held_rest: Quaternion) -> void:
	for span in [Vector2(0.33, 0.53), Vector2(1.63, 1.85)]:
		var first := int(ceil(span.x * FPS)) - 1
		var last := mini(frames.size() - 1, int(floor(span.y * FPS)) - 1)
		var start: Quaternion = frames[first][1]["elbow_r"]
		var end: Quaternion = frames[last][1]["elbow_r"]
		for i in range(first + 1, last):
			var key: Dictionary = frames[i][1]
			var old: Quaternion = key["elbow_r"]
			var w := float(i - first) / float(last - first)
			var eased := start.slerp(end, smoothstep(0.0, 1.0, w))
			key["held"] = (held_rest.inverse() * eased.inverse() * old * held_rest * (key["held"] as Quaternion)).normalized()
			key["elbow_r"] = eased


func _bake_fp(root: Node, clip: String, length: float) -> Array:
	# The pack frames the tool itself (camera-relative), so the pivot copies
	# the grip's pose under the camera: pivot = tool root^-1 * grip * tilt^-1,
	# eased in from and out to the game's own rest at the ends.
	var tool_tilt := Basis.from_euler(Vector3(deg_to_rad(-35), 0, 0))
	var rest_r := FpHands._v(FpHands.cfg().get("elbow"), Vector3.ZERO)
	var rest_l: Vector3 = FpHands.layout("hafted_stone_axe")["left_elbow"]
	var rest_hl: Vector3 = FpHands.layout("hafted_stone_axe")["left"]
	var frames := []
	var n := int(ceil(length * FPS))
	for i in range(1, n):
		var t := float(i) / FPS
		var g := _sample(root, clip, t)
		var l: Transform3D = (g["View_Camera"] as Transform3D).affine_inverse() * (g["RightGrip"] as Transform3D)
		var pos := l.origin - ActionFeedback.TOOL_ROOT
		var rot := Quaternion((l.basis * tool_tilt.inverse()).orthonormalized()).normalized()
		var w := _blend(t / length)
		var key := {"pos": pos * w, "rot": Quaternion.IDENTITY.slerp(rot, w)}
		# Where the forearms reach: the pack's shoulders under the tool root,
		# eased from FpHands' own elbows at rest. FpHands draws one straight
		# arm from the wrist, so it runs off screen the way the whole arm would.
		var cam_inv := (g["View_Camera"] as Transform3D).affine_inverse()
		for side in [["arm_r", "Right", rest_r], ["arm_l", "Left", rest_l]]:
			var sh: Vector3 = cam_inv * (g[side[1] + "UpperArm"] as Transform3D).origin - ActionFeedback.TOOL_ROOT
			key[side[0]] = (side[2] as Vector3).lerp(sh, w)
		var lh: Vector3 = cam_inv * (g["LeftGrip"] as Transform3D).origin - ActionFeedback.TOOL_ROOT
		key["hand_l"] = rest_hl.lerp(lh, w)
		frames.append([t / length, key])
	return _thin(frames)


## How far into the pack's pose a frame is: eased in over the first BLEND of
## the clip and out over the last, from and back to the game's rest.
func _blend(u: float) -> float:
	var a := clampf(minf(u, 1.0 - u) / BLEND, 0.0, 1.0)
	return a * a * (3.0 - 2.0 * a)


## Drops keys that linear interpolation between their kept neighbours
## reproduces within tolerance, then writes them as plain arrays.
func _thin(frames: Array) -> Array:
	var kept := [0]
	var i := 1
	while i < frames.size():
		var a: int = kept[-1]
		var ok := true
		# Can frame i be dropped, i.e. is a..i+1 still linear enough?
		if i + 1 < frames.size():
			var b := i + 1
			for k in range(a + 1, b):
				var w: float = (float(frames[k][0]) - float(frames[a][0])) / (float(frames[b][0]) - float(frames[a][0]))
				if not _close(frames[a][1], frames[b][1], frames[k][1], w):
					ok = false
					break
		else:
			ok = false
		if not ok:
			kept.append(i)
		i += 1
	var out := []
	for k in kept:
		var key: Dictionary = frames[k][1]
		var row := {}
		for j in key:
			var v = key[j]
			if v is Quaternion:
				var q: Quaternion = v
				row[j] = [snappedf(q.x, 0.001), snappedf(q.y, 0.001), snappedf(q.z, 0.001), snappedf(q.w, 0.001)]
			else:
				var p: Vector3 = v
				row[j] = [snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001)]
		out.append([snappedf(float(frames[k][0]), 0.0001), row])
	return out


func _close(a: Dictionary, b: Dictionary, mid: Dictionary, w: float) -> bool:
	for j in mid:
		var v = mid[j]
		if v is Quaternion:
			var q := (a[j] as Quaternion).slerp(b[j] as Quaternion, w)
			if rad_to_deg((q.inverse() * (v as Quaternion)).get_angle()) > TOL_DEG:
				return false
		else:
			var tol := TOL_ARM if str(j).begins_with("arm_") or str(j).begins_with("hand_") else TOL_M
			if ((a[j] as Vector3).lerp(b[j] as Vector3, w) - (v as Vector3)).length() > tol:
				return false
	return true


func _write(motions: Dictionary) -> void:
	var lines := PackedStringArray()
	lines.append("{")
	lines.append("\t\"_about\": \"Baked by tools/animation/bake_motion_pack.gd from Block's motion pack v03 (tools/animation/pack_v03); do not edit by hand, re-run the tool. Each motion here replaces the one of the same name in motions.json. tp keys: [t, {joint: quaternion [x, y, z, w] from the joint's rest, hips_pos: [x, y, z] m}]; fp keys: [t, {pos: [x, y, z] m, rot: quaternion}] for the held tool's pivot. Keys are interpolated linearly (slerp); rest is implied at t 0 and 1.\",")
	lines.append("\t\"motions\": {")
	var names := motions.keys()
	for mi in names.size():
		var name: String = names[mi]
		var m: Dictionary = motions[name]
		lines.append("\t\t\"%s\": {" % name)
		for k in ["source", "length_s", "impact", "min_s", "max_s"]:
			lines.append("\t\t\t\"%s\": %s," % [k, JSON.stringify(m[k])])
		lines.append("\t\t\t\"baked\": true,")
		for view in ["fp", "tp"]:
			lines.append("\t\t\t\"%s\": [" % view)
			var keys: Array = m[view]
			for ki in keys.size():
				lines.append("\t\t\t\t%s%s" % [JSON.stringify(keys[ki]), "," if ki < keys.size() - 1 else ""])
			lines.append("\t\t\t]%s" % ("," if view == "fp" else ""))
		lines.append("\t\t}%s" % ("," if mi < names.size() - 1 else ""))
	lines.append("\t}")
	lines.append("}")
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	f.close()
	print("wrote ", OUT)
