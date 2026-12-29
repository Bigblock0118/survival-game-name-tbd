class_name WhaleCuts
extends RefCounted
## Whales and the basking shark cut up on the beach (Block, 2026-12-29: "looks
## good for animals whales need improvement"; docs/design/butchery.md). They
## lie on their bellies and are cut down both flanks, strip beside strip, and
## what shows is the animal's own voxels one layer deeper: skin, the red flesh
## under the blubber, then the ribs, and at last nothing. Fins and head keep
## their skin. When a step comes twice, the first takes the front half and the
## next the rear.
##
## Measured from the model once a species and kept; drawn from what the carcass
## keeps (ButcheryCuts), so every player sees the same. Looks only.

const SPECIES := ["minke_whale", "orca", "basking_shark"]
const META := "survival_whale_cuts"
const SHADER := "res://scripts/entities/whale_cuts.gdshader"
const FIN_M := 1.5       # what is shorter than this along the body is a fin
const BULGE := 3.0     # voxels
const NODE := "Fold"
## How deep each step's cuts go.
const DEEP := {"Flense the blubber": 1, "Cut the meat": 2, "Cut the flesh": 2, "Take the bones": 3, "Cut out the liver": 4}


static func has(sp: String) -> bool:
	return sp in SPECIES


static func _cache() -> Dictionary:
	if not Engine.has_meta(META):
		Engine.set_meta(META, {})
	return Engine.get_meta(META)


# --- the flanks -------------------------------------------------------------

## The two flanks in voxels: {"v", "o" (the first voxel; x the middle line),
## "nz", "ny", "wide" (how far out each voxel of [side][up][along] is, 0 off the
## body), "low", "top" (the body's rows in each slice), "a", "b" (slices broad
## enough to cut)}.
static func flanks(sp: String) -> Dictionary:
	if _cache().has(sp):
		return _cache()[sp]
	var shape := SeaModels._shape(sp)
	var v: float = shape["v"]
	var mesh: Mesh = shape["parts"][0][2]
	var box := mesh.get_aabb()
	var nz := roundi(box.size.z / v)
	var ny := roundi(box.size.y / v)
	var o := Vector3(v * 0.5, box.position.y, box.position.z)
	var wide := PackedFloat32Array()
	wide.resize(nz * ny * 2)
	var f := mesh.get_faces()
	for i in range(0, f.size(), 3):
		if absf(f[i].x - f[i + 1].x) > 0.001 or absf(f[i].x - f[i + 2].x) > 0.001:
			continue
		var t := AABB(f[i], Vector3.ZERO).expand(f[i + 1]).expand(f[i + 2])
		var s := 1 if f[i].x > o.x else 0
		var x := absf(f[i].x - o.x) / v
		for y in range(roundi((t.position.y - o.y) / v), roundi((t.end.y - o.y) / v)):
			for z in range(roundi((t.position.z - o.z) / v), roundi((t.end.z - o.z) / v)):
				var at := (s * ny + y) * nz + z
				wide[at] = maxf(wide[at], x)
	var drawn := wide
	wide = _no_fins(wide, nz, ceili(FIN_M / v))
	for r in ny * 2:   # the one row standing on the body's back is still its back
		for z in nz:
			var at := r * nz + z
			if r % ny > 0 and wide[at] == 0.0 and drawn[at] > 0.0 and wide[at - nz] > 0.0 and wide[at - nz] == drawn[at - nz]:
				wide[at] = -drawn[at]
	for at in wide.size():
		wide[at] = absf(wide[at])
	var low := []
	var top := []
	var most := 0
	for z in nz:
		var a := ny
		var b := -1
		for y in ny:
			if wide[y * nz + z] > 0.0 and wide[(ny + y) * nz + z] > 0.0:
				a = mini(a, y)
				b = maxi(b, y)
		low.append(a)
		top.append(b)
		most = maxi(most, b - a + 1)
	var from := nz
	var to := -1
	for z in nz:
		if int(top[z]) - int(low[z]) + 1 >= most * 0.55:
			from = mini(from, z)
			to = maxi(to, z)
	to -= roundi((to - from) * 0.14)   # the head is left
	var out := {"v": v, "o": o, "nz": nz, "ny": ny, "wide": wide, "low": low, "top": top, "a": from, "b": to + 1}
	_cache()[sp] = out
	return out


## Each row of voxels along the body without what juts out for less than `n`.
static func _no_fins(wide: PackedFloat32Array, nz: int, n: int) -> PackedFloat32Array:
	var out := wide.duplicate()
	for r in wide.size() / nz:
		var least := []
		for z in nz - n + 1:
			var w := INF
			for k in n:
				w = minf(w, wide[r * nz + z + k])
			least.append(w)
		for z in nz:
			var w := 0.0
			for k in range(maxi(0, z - n + 1), mini(least.size(), z + 1)):
				w = maxf(w, least[k])
			var full := wide[r * nz + z]
			# A bulge of the body itself is short too, but doesn't stand far out.
			out[r * nz + z] = full if full - w <= BULGE and (w > 0.0 or full >= BULGE) else w
	return out


# --- the places ---------------------------------------------------------------

## The slices step `i` is cut over: a share of the body when its verb comes
## more than once.
static func _part(e: Dictionary, i: int) -> Array:
	var ss := Butchery.steps(e)
	var verb := str(ss[i]["verb"])
	var same := range(ss.size()).filter(func(k: int) -> bool: return str(ss[k]["verb"]) == verb)
	var m := flanks(e["species"])
	var l := float(int(m["b"]) - int(m["a"])) / same.size()
	var at: int = same.find(i)
	return [int(m["b"]) - roundi(l * (at + 1)), int(m["b"]) - roundi(l * at)]


## Step `i`'s places as [side, slice from, slice to, row from, row to], the
## rows from the lowest; the head end first, each strip from the back down.
static func _cells(e: Dictionary, i: int) -> Array:
	var key := "c|%s|%d" % [e["species"], i]
	if _cache().has(key):
		return _cache()[key]
	var verb := str(Butchery.steps(e)[i]["verb"])
	var n := int(Butchery.steps(e)[i]["swings"])
	var m := flanks(e["species"])
	var part := _part(e, i)
	var out := []
	var lk := str(ButcheryCuts.look_of(verb)["look"])
	if lk == "open":   # one long slit low on the flank
		for k in n:
			var z0 := roundi(lerpf(part[1], part[0], float(k) / n))
			var z1 := roundi(lerpf(part[1], part[0], float(k + 1) / n))
			var mid := clampi((z0 + z1) / 2, 0, int(m["nz"]) - 1)
			var y := int(m["low"][mid]) + roundi((int(m["top"][mid]) - int(m["low"][mid])) * 0.35)
			out.append([1, z1, maxi(z0, z1 + 1), y, y + 1])
	else:
		var gs := ButcheryCuts.groups(lk, n)
		var bands := ceili(gs.size() / 2.0)
		for g in gs.size():
			var size := int(gs[g][1]) - int(gs[g][0])
			var z0 := roundi(lerpf(part[1], part[0], float(g / 2) / bands))
			var z1 := roundi(lerpf(part[1], part[0], float(g / 2 + 1) / bands))
			var mid := (z0 + z1) / 2
			var low := int(m["low"][mid])
			var top := int(m["top"][mid]) + 1
			for k in size:
				out.append([1 - g % 2, z1, z0, 0 if k == size - 1 else roundi(lerpf(top, low, float(k + 1) / size)),
					int(m["ny"]) if k == 0 else roundi(lerpf(top, low, float(k) / size))])
	_cache()[key] = out
	return out


## As CarcassSpots.layout, for the step the carcass is at.
static func layout(e: Dictionary) -> Dictionary:
	var i := int(e.get("step", 0))
	var key := "l|%s|%d" % [e["species"], i]
	if _cache().has(key):
		return _cache()[key]
	var m := flanks(e["species"])
	var v: float = m["v"]
	var body := AnimalModels.build({"type": "carcass", "species": e["species"], "step": i, "spoil": 0.0}, Butchery.steps(e).size())
	var xf: Transform3D = (body.get_node("Body") as Node3D).transform
	body.free()
	var out := {"pts": [], "norms": [], "joints": [], "owner": PackedInt32Array(),
		"shape": {"c": v * 0.5, "l": (int(m["b"]) - int(m["a"])) * v, "w": v * int(m["ny"]), "limbs": [], "flat": true}}
	for c: Array in _cells(e, i):
		var z := clampi((int(c[1]) + int(c[2])) / 2, 0, int(m["nz"]) - 1)
		var low := maxi(int(c[3]), int(m["low"][z]))
		var top := mini(int(c[4]), int(m["top"][z]) + 1)
		var y := clampi((low + top) / 2, int(m["low"][z]), int(m["top"][z]))
		var side := 1.0 if int(c[0]) == 1 else -1.0
		var w := _wide(m, c[0], y, z)
		var lean := clampf((_wide(m, c[0], y - 1, z) - _wide(m, c[0], y + 1, z)) * 0.5, -1.0, 3.0)
		var p: Vector3 = Vector3(m["o"]) + Vector3(side * w * v, (y + 0.5) * v, (z + 0.5) * v) - Vector3.ONE * v * 0.5
		(out["pts"] as Array).append(xf * p)
		(out["norms"] as Array).append((xf.basis * Vector3(side, lean, 0)).normalized())
	_cache()[key] = out
	return out


static func _wide(m: Dictionary, side: int, y: int, z: int) -> float:
	if y < 0 or y >= int(m["ny"]):
		return 0.0
	return (m["wide"] as PackedFloat32Array)[(side * int(m["ny"]) + y) * int(m["nz"]) + z]


# --- how it looks ---------------------------------------------------------------

## Show the work done on carcass `e` on its model.
static func dress(model: Node3D, e: Dictionary) -> void:
	var i := int(e.get("step", 0))
	var did := ButcheryCuts.done(e) if ButcheryCuts.applies(e) else []
	if i == 0 and did.is_empty():
		return
	var m := flanks(e["species"])
	var deep := PackedByteArray()
	deep.resize(int(m["nz"]) * int(m["ny"]) * 2)
	for s in mini(i, Butchery.steps(e).size()):
		_cut(deep, m, e, s, range(_cells(e, s).size()))
	if not did.is_empty():
		_cut(deep, m, e, i, did)
	var body := model.get_node("Body/Body").get_child(0) as MeshInstance3D
	body.material_override = _material(m, e, deep)
	if not did.is_empty() and str(ButcheryCuts.look(e)["look"]) == "strips":
		var fold := MeshInstance3D.new()
		fold.name = NODE
		fold.mesh = _folds(m, e, deep, did)
		fold.position = body.position
		body.get_parent().add_child(fold)


static func _cut(deep: PackedByteArray, m: Dictionary, e: Dictionary, step: int, did: Array) -> void:
	var to := int(DEEP[str(Butchery.steps(e)[step]["verb"])])
	var cells := _cells(e, step)
	var nz: int = m["nz"]
	for k: int in did:
		var c: Array = cells[k]
		for y in range(int(c[3]), int(c[4])):
			for z in range(int(c[1]), int(c[2])):
				deep[(int(c[0]) * int(m["ny"]) + y) * nz + z] = to


static func _material(m: Dictionary, e: Dictionary, deep: PackedByteArray) -> ShaderMaterial:
	var nz: int = m["nz"]
	var ny: int = m["ny"]
	var wide: PackedFloat32Array = m["wide"]
	var px := PackedByteArray()
	px.resize(nz * ny * 2 * 3)
	var tops: Array = m["top"]
	for at in deep.size():
		var d := deep[at]
		if wide[at] == 0.0 and d != 3:
			continue   # beside the body, or a fin
		px[at * 3 + 2] = int(wide[at])
		if d == 0:
			continue
		px[at * 3] = d
		var y := (at / nz) % ny
		var z := at % nz
		if d == 1:
			if (z > 0 and deep[at - 1] == 0 and wide[at - 1] > 0.0) or (z < nz - 1 and deep[at + 1] == 0 and wide[at + 1] > 0.0) \
					or (y > 0 and deep[at - nz] == 0 and wide[at - nz] > 0.0) or (y < ny - 1 and deep[at + nz] == 0 and wide[at + nz] > 0.0):
				px[at * 3 + 1] = 1   # the blubber's edge
		elif d == 2 and y >= int(tops[z]) - 1:
			px[at * 3 + 1] = 2   # the spine
	var plain := SeaModels.material(m["v"], false, _mul(e))
	var skinned := SeaModels.material(m["v"], true, _mul(e))
	var out := ShaderMaterial.new()
	out.shader = load(SHADER)
	BlockTextures.bind_entity_pages(out, BlockTextures.entity_texture_pages())
	for k in ["layer", "tint", "tiles"]:
		out.set_shader_parameter(k, plain.get_shader_parameter(k))
	out.set_shader_parameter("flesh", skinned.get_shader_parameter("layer"))
	out.set_shader_parameter("flesh_tint", (skinned.get_shader_parameter("tint") as Vector3) * Vector3(1.45, 1.2, 1.15))
	out.set_shader_parameter("v", m["v"])
	out.set_shader_parameter("o", m["o"])
	out.set_shader_parameter("dims", Vector2i(nz, ny))
	out.set_shader_parameter("ribs", 0.0 if str(e["species"]) == "basking_shark" else 1.0)
	out.set_shader_parameter("map", ImageTexture.create_from_image(Image.create_from_data(nz, ny * 2, false, Image.FORMAT_RGB8, px)))
	return out


## Duller as it goes off, as the model is (AnimalModels.build).
static func _mul(e: Dictionary) -> Color:
	return Color.WHITE.lerp(Color(0.55, 0.58, 0.42), clampf(float(e.get("spoil", 0.0)) - 0.6, 0.0, 1.4) / 1.4)


## The strips hanging where they are still fast: rolled over, pale side out.
static func _folds(m: Dictionary, e: Dictionary, deep: PackedByteArray, did: Array) -> Mesh:
	var g := VoxelShapes.new(m["v"])
	var cells := _cells(e, int(e["step"]))
	var fat := int(DEEP[str(Butchery.current(e)["verb"])]) == 1
	var col := [Color8(222, 188, 164), Color8(212, 176, 152), Color8(230, 198, 176)] if fat else [Color8(128, 48, 42), Color8(116, 42, 38), Color8(138, 56, 48)]
	if str(e["species"]) == "basking_shark":
		col = [Color8(184, 120, 108), Color8(172, 110, 98), Color8(194, 130, 118)]
	for k: int in did:
		var c: Array = cells[k]
		if k + 1 >= cells.size() or did.has(k + 1) or cells[k + 1][0] != c[0] or cells[k + 1][1] != c[1]:
			continue   # cut right off
		var sx := 1 if int(c[0]) == 1 else -1
		for z in range(int(c[1]) + 1, int(c[2]) - 1):
			var y := int(c[3]) - 1
			var w := int(maxf(_wide(m, c[0], y, z), _wide(m, c[0], y - 1, z)))
			if w == 0:
				continue
			var x := w + 1 if sx > 0 else -w
			for d: Array in [[0, 1], [0, 0], [0, -1], [sx, 0], [sx, -1], [sx, -2]]:
				g.put(Vector3i(x + d[0], roundi(Vector3(m["o"]).y / float(m["v"])) + y + d[1], roundi(Vector3(m["o"]).z / float(m["v"])) + z), col)
	return g.mesh()
