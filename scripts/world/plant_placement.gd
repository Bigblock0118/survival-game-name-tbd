class_name PlantPlacement
extends RefCounted
## Natural spread of wild plants at world generation (asked for by Block;
## first draft). Plants grow in patches and clumps instead of one per scatter
## cell: a smooth patch field per species says where its colonies are, and
## each patch that is placed brings a clump of stands around it
## ("cluster": [min, max, radius_m] in data/plants.json). "patch_m" is how
## wide the colonies are and "patch_cover" the share of suitable ground they
## cover. The stand count stays about what "density" gave before.
## Static and read-only: WorldGenerator calls it while it places plants.

const OFF_PATCH := 0.08   # chance weight for a lone stand outside the colonies
## A stand growing on the side of a rock (its "wall", 0 to 3) stands straight
## out from it this way instead of up (the boulder reefs; Kyle, 2026-12-28).
const WALL_OUT: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]


## The turn that takes a stand's own up to the way it grows: straight out
## from the rock's side for one on a wall.
static func wall_basis(e: Dictionary) -> Basis:
	if not e.has("wall"):
		return Basis.IDENTITY
	return Basis(Quaternion(Vector3.UP, WALL_OUT[int(e["wall"])]))


## Smooth 0-1 value noise from WorldGenerator.hash3 on a lattice of `scale`
## blocks, two octaves, so neighbouring blocks get similar values.
static func field(x: float, z: float, scale: float, salt: int, s: int) -> float:
	var v := 0.0
	var amp := 0.0
	var sc := maxf(1.0, scale)
	var a := 1.0
	for o in 2:
		v += _lattice(x / sc, z / sc, salt + o * 17, s) * a
		amp += a
		sc *= 0.5
		a *= 0.45
	return v / amp


static func _lattice(fx: float, fz: float, salt: int, s: int) -> float:
	var x0 := floori(fx)
	var z0 := floori(fz)
	var tx := smoothstep(0.0, 1.0, fx - x0)
	var tz := smoothstep(0.0, 1.0, fz - z0)
	var h00 := WorldGenerator.hash3(x0, salt, z0, s)
	var h10 := WorldGenerator.hash3(x0 + 1, salt, z0, s)
	var h01 := WorldGenerator.hash3(x0, salt, z0 + 1, s)
	var h11 := WorldGenerator.hash3(x0 + 1, salt, z0 + 1, s)
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)


## Field value above which a block is inside a colony, for a cover share.
## Two-octave value noise bunches up around 0.5; this maps cover to a cut
## that gives about that share (measured on the test seed).
static func cut_for(cover: float) -> float:
	var c := clampf(cover, 0.02, 0.98)
	return 0.5 + 0.21 * (1.0 - 2.0 * c) / (1.0 - 0.55 * absf(1.0 - 2.0 * c))


## Chance multiplier for a parent stand at (x, z): high inside a colony, low
## outside; scaled so that, with the clump size, counts match "density".
static func parent_weight(pd: Dictionary, x: int, z: int, salt: int, s: int) -> float:
	var cover := float(pd.get("patch_cover", 1.0))
	if cover >= 1.0:
		return 1.0 / mean_clump(pd)
	var f := field(x + 0.5, z + 0.5, float(pd.get("patch_m", 24.0)), salt, s)
	var inside := f > cut_for(cover)
	var norm := cover + (1.0 - cover) * OFF_PATCH
	return (1.0 if inside else OFF_PATCH) / (norm * mean_clump(pd))


static func mean_clump(pd: Dictionary) -> float:
	var c: Array = pd.get("cluster", [1, 1, 0.0])
	return (float(c[0]) + float(c[1])) * 0.5


## Block offsets of a clump's extra stands around its first one, from hashes
## of the parent's block: [Vector2i, ...] (none for clumps of 1).
static func clump_offsets(pd: Dictionary, x: int, z: int, salt: int, s: int) -> Array:
	var c: Array = pd.get("cluster", [1, 1, 0.0])
	var lo := int(c[0])
	var hi := int(c[1])
	var r := float(c[2])
	var n := lo + int(WorldGenerator.hash3(x, 900 + salt, z, s) * float(hi - lo + 1))
	n = clampi(n, lo, hi)
	var out: Array = []
	for i in range(1, n):
		var ang := WorldGenerator.hash3(x + i, 901 + salt, z, s) * TAU
		var d := (0.6 + WorldGenerator.hash3(x, 902 + salt, z + i, s) * 0.8) * r
		var o := Vector2i(roundi(cos(ang) * d), roundi(sin(ang) * d))
		if o != Vector2i.ZERO:
			out.append(o)
	return out


## Whether a newly placed patch starts young (part of a new world is still
## growing): "young_share" of patches, each sown some way into its growth.
static func maybe_young(e: Dictionary, x: int, z: int, salt: int, s: int) -> Dictionary:
	var pd := GameData.plant(e["species"])
	if WorldGenerator.hash3(x, 903 + salt, z, s) < float(pd.get("young_share", 0.0)):
		PlantGrowth.sow_young(e, WorldGenerator.hash3(x, 904 + salt, z, s))
	return e
