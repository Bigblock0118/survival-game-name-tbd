class_name CropStands
extends RefCounted
## A crop drawn so that it fills its plot (Block, 2026-12-29: "crops should fill
## out the tilled fields more"; docs/design/farm-work-by-hand.md). A sown plot is
## a metre across and a wild stand about half that, so close up each patch that
## was cast (SeedCast) grows a stand of its own, turned its own way, and a bare
## patch stays bare. Past NEAR_M, and as a far sprite, the crop is one stand
## widened to the same ground, so a big field costs little. Looks only.

const NEAR_M := 14.0      # a stand on each patch within this, one wide stand beyond
const FADE_M := 3.0       # the one hands over to the other over this
const PATCH_W := 0.54     # the ground a patch's stand covers
const PLOT_W := 0.96      # and a whole plot's
const PATCH_MOST := 1.5   # how far a stand is widened at most
const PLOT_MOST := 2.4
const OFF := 0.045        # how far off its patch's middle a stand may be


static func is_crop(e: Dictionary) -> bool:
	return bool(e.get("crop", false)) and e.get("type", "") == "plant" and not e.has("wall")


## How many times wider model `path` is drawn to cover `want` metres.
static func widen(path: String, want: float, most: float) -> float:
	var m: Mesh = VoxelItems.mesh(path.trim_prefix(VoxelItems.PATH)) if path.begins_with(VoxelItems.PATH) else ModelMeshes.mesh(path)
	if m == null:
		return 1.0
	var s := m.get_aabb().size
	return clampf(want / maxf((s.x + s.z) * 0.5, 0.05), 1.0, most)


## The patches of crop `e` that were sown.
static func patches(e: Dictionary) -> Array:
	return e[SeedCast.KEY] if e.has(SeedCast.KEY) else range(SeedCast.N)


## Patch `k`'s stand: `one` is the crop's own (EntityViews._scatter_model_xf).
static func stand_xf(e: Dictionary, k: int, one: Transform3D, wide: float) -> Transform3D:
	var h := func(salt: int) -> float: return WorldGenerator.hash3(int(e["id"]), salt, k, 7919)
	var s := one.basis.get_scale()
	var tall := 0.9 + 0.16 * float(h.call(1))
	var b := Basis(Vector3.UP, TAU * float(h.call(2))).scaled(Vector3(s.x * wide, s.y * tall, s.z * wide))
	var at := SeedCast.spot(Vector3i.ZERO, k) - Vector3(0.5, 1.0, 0.5)
	return Transform3D(b, one.origin + at + Vector3(float(h.call(3)) - 0.5, 0.0, float(h.call(4)) - 0.5) * OFF * 2.0)


## The crop as one stand over the ground that was sown.
static func whole_xf(e: Dictionary, one: Transform3D, wide: float) -> Transform3D:
	var st := SeedCast.stand(e)
	var w := wide * float(st[1])
	return Transform3D(one.basis * Basis.from_scale(Vector3(w, 1.0, w)), one.origin + (st[0] as Vector3))


## The close-up parts of crop `e`, as PlantLooks.find_near keeps them. `paths`:
## the models of its stage, `path`: the one it is drawn with as a whole.
static func near_parts(e: Dictionary, paths: Array, path: String, one: Transform3D) -> Array:
	var swap := Vector2(NEAR_M - FADE_M, NEAR_M)
	var close := ModelFade.band(ModelFade.NO_FADE_IN, swap)
	var parts: Array = []
	for k: int in patches(e):
		var p := str(paths[(k + int(e["id"])) % paths.size()])
		parts.append([p, [stand_xf(e, k, one, widen(p, PATCH_W, PATCH_MOST)), Color.WHITE, close, Vector3.INF], 0.0, NEAR_M])
	var beyond := ModelFade.band(swap, Vector2(EntityViews.MODEL_FAR_M - EntityViews.MODEL_FADE_M, EntityViews.MODEL_FAR_M))
	parts.append([path, [whole_xf(e, one, widen(path, PLOT_W, PLOT_MOST)), Color.WHITE, beyond, Vector3.INF], swap.x, EntityViews.MODEL_FAR_M])
	return parts
