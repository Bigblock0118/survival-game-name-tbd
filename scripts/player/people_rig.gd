class_name PeopleRig
extends RefCounted
## The rigged people (Block, 2026-12-28, question 114501: "Rebuild everyone
## now"): both bodies, every garment, the heads, hair and beards are skinned
## layers on one skeleton, so skirts and cloaks follow the legs and an elbow
## or knee bends as one surface. PlayerModel.build picks the layers a person
## wears; this file loads them and puts them on.
##
## The layers come from assets/models/people/people_male.glb and
## people_female.glb, made in Blockbench from the projects in
## tools/players/rig (make_people.js there; docs/design/character-look.md).
## Anything cut for the trunk is in both files; heads, hair, shoes and mitts
## fit both bodies and are only in the male one. A surface's material is named
## for its slot (skin, cloth, trim, cord, ...) and the look for each slot is
## chosen here in the game, so one mesh serves every colour and dye.
##
## The layers' meshes and skins are kept on the scene tree for the session
## and shared by everyone. Not in Engine metadata like the data tables: that
## outlives the renderer, so each mesh would report an error as the game quits.

const FILES := {"male": "res://assets/models/people/people_male.glb", "female": "res://assets/models/people/people_female.glb"}
const META := "people_rig"
const RIG := "rig"           ## the Skeleton3D's name under PlayerModel's root
## The bones and where each joint is under PlayerModel's root.
const JOINTS := {
	"hips": "hips", "torso": "hips/torso", "neck": "hips/torso/neck",
	"shoulder_l": "hips/torso/shoulder_l", "elbow_l": "hips/torso/shoulder_l/elbow_l",
	"shoulder_r": "hips/torso/shoulder_r", "elbow_r": "hips/torso/shoulder_r/elbow_r",
	"hip_l": "hips/hip_l", "knee_l": "hips/hip_l/knee_l", "hip_r": "hips/hip_r", "knee_r": "hips/hip_r/knee_r",
}


## body ("male" or "female") -> layer -> {"mesh": Mesh, "skin": Skin, "slots": Array of names}.
static func layers(body: String) -> Dictionary:
	var keeper: Object = Engine.get_main_loop()
	if keeper == null:   # a script that builds people before its tree runs
		keeper = Engine
	var all: Dictionary = keeper.get_meta(META) if keeper.has_meta(META) else {}
	if not all.has(body):
		var out := {}
		var scene: Node = (load(FILES[body]) as PackedScene).instantiate()
		for n in scene.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			var slots: Array = []
			for i in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(i)
				slots.append(m.resource_name if m != null else "")
			out[str(mi.name)] = {"mesh": mi.mesh, "skin": mi.skin, "slots": slots}
		scene.free()
		all[body] = out
		keeper.set_meta(META, all)
	return all[body]


## The layer for a body: its own cut, or the one that fits both. {} if none.
static func layer(body: String, name: String) -> Dictionary:
	var own: Dictionary = layers(body).get(name, {})
	return own if not own.is_empty() or body == "male" else layers("male").get(name, {})


## The skeleton under a PlayerModel whose joints are already made.
static func skeleton(root: Node3D) -> PeopleSkeleton:
	var sk := PeopleSkeleton.new()
	sk.name = RIG
	for j: String in JOINTS:
		var node := root.get_node(JOINTS[j]) as Node3D
		var i := sk.add_bone(j)
		var up := str(JOINTS[j]).get_slice("/", str(JOINTS[j]).get_slice_count("/") - 2)
		if j != "hips":
			sk.set_bone_parent(i, sk.find_bone(up))
		sk.set_bone_rest(i, node.transform)
		sk.joints.append(node)
	for d: String in PeopleSkeleton.DRAPES:   # what cloth over the legs hangs on
		var i := sk.add_bone(d)
		sk.set_bone_parent(i, 0)
		var hip := root.get_node(JOINTS["hip_r" if d.ends_with("_r") else "hip_l"]) as Node3D
		sk.set_bone_rest(i, Transform3D(Basis(), hip.position * (Vector3.ONE if d != "back" else Vector3(0, 1, 1))))
	root.add_child(sk)
	return sk


## Puts a layer on. looks: slot -> Material. node_name: the layer's own name
## when not given.
static func wear(sk: Skeleton3D, body: String, name: String, looks: Dictionary, node_name := "") -> MeshInstance3D:
	var l := layer(body, name)
	if l.is_empty():
		push_error("PeopleRig: no layer %s for the %s body" % [name, body])
		return null
	var mi := MeshInstance3D.new()
	mi.name = name if node_name == "" else node_name
	mi.mesh = l["mesh"]
	mi.skin = l["skin"]
	mi.skeleton = NodePath("..")
	var slots: Array = l["slots"]
	for i in slots.size():
		mi.set_surface_override_material(i, looks.get(slots[i]) as Material)
	sk.add_child(mi)
	return mi


## The layer called name on a body built by PlayerModel.build, or null.
static func worn_layer(model: Node, name: String) -> MeshInstance3D:
	return null if model == null else model.get_node_or_null(RIG + "/" + name) as MeshInstance3D


## Where every corner of a layer is in PlayerModel's space as the body stands
## now: [corners, normals, corner index per triangle] a surface. The renderer
## does this on the graphics card; tests and pictures that measure ask here.
static func posed(model: Node3D, name: String) -> Array:
	var mi := worn_layer(model, name)
	var out: Array = []
	if mi == null:
		return out
	var sk := mi.get_parent() as PeopleSkeleton
	sk.follow()
	# From its own poses: a skeleton outside the tree doesn't refresh its bones.
	var at := {}
	for i in sk.poses.size():
		var up := sk.get_bone_parent(i)
		at[sk.get_bone_name(i)] = sk.poses[i] if up < 0 else (at[sk.get_bone_name(up)] as Transform3D) * sk.poses[i]
	var turn: Array[Transform3D] = []
	for b in mi.skin.get_bind_count():
		turn.append((at[str(mi.skin.get_bind_name(b))] as Transform3D) * mi.skin.get_bind_pose(b))
	for s in mi.mesh.get_surface_count():
		var a := mi.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var per := bones.size() / v.size()
		var pv := PackedVector3Array()
		var pn := PackedVector3Array()
		for i in v.size():
			var q := Vector3.ZERO
			var m := Vector3.ZERO
			for k in per:
				var x := w[i * per + k]
				if x > 0.0:
					q += turn[bones[i * per + k]] * v[i] * x
					m += turn[bones[i * per + k]].basis * n[i] * x
			pv.append(q)
			pn.append(m.normalized())
		out.append([pv, pn, a[Mesh.ARRAY_INDEX]])
	return out


## The box round everything drawn of the person as they stand now, in
## PlayerModel's space (a skinned mesh's own box is where it was modelled).
## Belts, packs and other stiff things are left out.
static func bounds(model: Node3D) -> AABB:
	var out := AABB()
	var any := false
	for n in model.get_node(RIG).get_children():
		for s: Array in posed(model, str(n.name)):
			for v: Vector3 in s[0]:
				out = out.expand(v) if any else AABB(v, Vector3.ZERO)
				any = true
	return out
