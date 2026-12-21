class_name TwistModels
extends RefCounted
## The look of cord, twine or rope being twisted by hand where it lies
## (Twisting; Block, 2026-12-21, question 1493). It uses the weave's frame,
## aiming and marks (HandWorkModels): each row of the grid is one strand
## lying along the mat's x axis, each cell one turn of it. A turn not yet
## twisted is loose fibre (two thin pale wisps); a twisted turn is a thick
## blocky rod with a slanting band round it, a wrapped turn the same with the
## band slanting the other way and a short tuck reaching toward the next
## strand. A wrong turn is red, like a wrong crossing. Vertex coloured; the
## material tints it by the fibre (WorkpieceModels.tint_of), as weaves are.

const ROD := 0.022          # a twisted strand's thickness
const WISP := 0.007         # loose fibre
const Y := 0.016            # the strands' middle height above the ground
const LOOSE_COL := Color(0.9, 0.9, 0.9)
const ROD_COL := Color(0.78, 0.78, 0.78)
const BAND_COL := Color(0.6, 0.6, 0.6)
const WRONG_COL := Color(0.95, 0.42, 0.36)


static func mesh(e: Dictionary) -> ArrayMesh:
	var w := int(e["w"])
	var h := int(e["h"])
	var cs := HandWorkModels.weave_cell(e)
	var woven: String = e.get("woven", "")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in h:
		var z := (y + 0.5 - h * 0.5) * cs
		for x in w:
			var i := y * w + x
			var cx := (x + 0.5 - w * 0.5) * cs
			var c := woven[i] if i < woven.length() else " "
			if c == " ":
				for s: float in [-1.0, 1.0]:
					_box(st, Vector3(cx, Y * 0.5, z + s * WISP), Vector3(cs * 1.02, WISP, WISP), Basis.IDENTITY, LOOSE_COL)
				continue
			var wrong := c == "x" or c == "o"
			var twist := c == "X" or c == "x"
			_box(st, Vector3(cx, Y, z), Vector3(cs * 1.02, ROD, ROD), Basis.IDENTITY, WRONG_COL if wrong else ROD_COL)
			var lean := 0.6 if twist else -0.6
			_box(st, Vector3(cx, Y, z), Vector3(ROD * 0.45, ROD * 1.25, ROD * 1.25), Basis(Vector3.UP, lean), WRONG_COL if wrong else BAND_COL)
			if not twist and y < h - 1:
				_box(st, Vector3(cx, Y + ROD * 0.3, z + cs * 0.3), Vector3(ROD * 0.6, ROD * 0.6, cs * 0.5), Basis.IDENTITY, WRONG_COL if wrong else BAND_COL)
	var m := st.commit()
	return m if m.get_surface_count() > 0 else ArrayMesh.new()


## A box of size `sz` turned by `b` round its middle `c`.
static func _box(st: SurfaceTool, c: Vector3, sz: Vector3, b: Basis, col: Color) -> void:
	var hx := b.x * (sz.x * 0.5)
	var hy := b.y * (sz.y * 0.5)
	var hz := b.z * (sz.z * 0.5)
	var faces := [[hx, hy, hz], [-hx, hz, hy], [hy, hz, hx], [-hy, hx, hz], [hz, hx, hy], [-hz, hy, hx]]
	st.set_color(col)
	for f in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var o := c + n
		var p0 := o - u - v
		var p1 := o + u - v
		var p2 := o + u + v
		var p3 := o - u + v
		var nn := n.normalized()
		# Wind each face so it faces out along nn.
		if (p1 - p0).cross(p2 - p0).dot(nn) > 0.0:
			for p in [p0, p2, p1, p0, p3, p2]:
				st.set_normal(nn)
				st.add_vertex(p)
		else:
			for p in [p0, p1, p2, p0, p2, p3]:
				st.set_normal(nn)
				st.add_vertex(p)
