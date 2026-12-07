class_name PopupCardMesh
extends RefCounted
## Builds a cut card from a print: the outline of the print's alpha, extruded
## into a front face, a back face and a side band (the card's thickness).
##
## The card stands on its hinge line: local y = 0 is the print's lowest
## opaque row, x = 0 is the middle of that row (the stem), and the front faces
## +z. Heights and thicknesses are in metres.
##
## Usage:
##   var outline := PopupCardMesh.outline(image)
##   var mesh := PopupCardMesh.build(outline, 3.0, 0.045, 0.045)

## Alpha above this is card (the prints' alpha tops out at 254, so never test
## for 255).
const THRESHOLD := 0.5
## Face kinds, in the vertex colour (card.gdshader): a mesh without colours
## reads as white, so white is the front (the print).
const FRONT := Color(1, 1, 1)
const BACK := Color(1, 0, 1)
const SIDE := Color(0, 1, 1)


## Traces the print's alpha. Returns the largest outline (pixels), the crop
## rectangle of the opaque area, the hinge row and the stem's x.
static func outline(img: Image, epsilon := 1.2) -> Dictionary:
	var bm := BitMap.new()
	bm.create_from_image_alpha(img, THRESHOLD)
	var size := img.get_size()
	var polys := bm.opaque_to_polygons(Rect2i(Vector2i.ZERO, size), epsilon)
	var best := PackedVector2Array()
	var best_area := 0.0
	for poly in polys:
		var area := absf(_area(poly))
		if area > best_area:
			best_area = area
			best = poly
	var top := size.y
	var bottom := 0
	var left := size.x
	var right := 0
	for y in size.y:
		for x in range(0, size.x, 2):
			if bm.get_bit(x, y):
				top = mini(top, y)
				bottom = maxi(bottom, y)
				left = mini(left, x)
				right = maxi(right, x)
	var stem_l := size.x
	var stem_r := 0
	for x in size.x:
		if bm.get_bit(x, bottom):
			stem_l = mini(stem_l, x)
			stem_r = maxi(stem_r, x)
	# The outline is the silhouette: the side band must meet the front face
	# exactly, or the page shows through a hairline between them. (Cutting
	# the front face by alpha inside a grown outline left that gap.)
	return {
		"polygon": best,
		"size": size,
		"crop": Rect2(left, top, right - left + 2, bottom - top + 1),
		"hinge_y": float(bottom + 1),
		"stem_x": (stem_l + stem_r + 1) * 0.5,
		"stem_width": float(stem_r - stem_l + 1),
	}


## Builds the card. part limits it to a pixel rectangle of the print (for
## the two halves of a crossed card); mirror flips the print left to right;
## x_scale stretches it across (1 keeps the print's proportions).
## z_front and z_back place the faces (the side band joins them).
static func build(o: Dictionary, height: float, z_front: float, z_back: float,
		part := Rect2(), mirror := false, x_scale := 1.0) -> ArrayMesh:
	var hinge_y: float = o["hinge_y"]
	var crop: Rect2 = o["crop"]
	var scale := height / (hinge_y - crop.position.y)
	return _build(o, scale, o["stem_x"], hinge_y, z_front, z_back, part, mirror, x_scale)


## Builds a card at a fixed scale and anchor, for prints that must line up
## with each other: the poses of a flip-book walk, or the pinned parts of a
## paper doll. metres_per_px is shared by the whole set; anchor is the print
## pixel that becomes the card's origin (x: the figure's centre column, y: the
## ground line, or a pin). Nothing below anchor.y is kept. A pose whose lowest
## opaque row lies above the ground line (a raised foot) keeps its height off
## the ground, instead of being rescaled and re-centred on its own outline as
## build() would.
static func build_at(o: Dictionary, metres_per_px: float, anchor: Vector2, z_front: float, z_back: float,
		part := Rect2(), mirror := false) -> ArrayMesh:
	return _build(o, metres_per_px, anchor.x, anchor.y, z_front, z_back, part, mirror, 1.0)


## The scale and anchor of a set of prints, taken from its reference print
## (a standing pose): height in metres from the ground line to the top of
## its opaque area. Returns {"metres_per_px", "anchor"}.
static func sheet_frame(reference: Dictionary, height: float) -> Dictionary:
	var hinge_y: float = reference["hinge_y"]
	var crop: Rect2 = reference["crop"]
	return {
		"metres_per_px": height / (hinge_y - crop.position.y),
		"anchor": Vector2(float(reference["stem_x"]), hinge_y),
	}


static func _build(o: Dictionary, scale: float, stem: float, hinge_y: float, z_front: float, z_back: float,
		part: Rect2, mirror: bool, x_scale: float) -> ArrayMesh:
	var size: Vector2i = o["size"]
	var clip := Rect2(Vector2(-4, -4), Vector2(size) + Vector2(8, 4))
	clip.end.y = hinge_y
	if part.has_area():
		clip = clip.intersection(part)
	var pieces := Geometry2D.intersect_polygons(o["polygon"], _rect_poly(clip))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Cut outlines have no holes (a print with one would need them handled).
	for poly in pieces:
		_add_piece(st, poly, size, scale, stem, hinge_y, z_front, z_back, mirror, x_scale)
	return st.commit()


## One flat face of a box fold: a slab of card (the print in front, plain
## card behind, a side band round it), its origin at the middle of its
## bottom edge, the front facing +z. It shows uv_rect of the print (u0, v0,
## u1, v1; v0 at the top). face_knots and print_knots map heights on the face
## to heights in that rectangle (0 at the bottom, 1 at the top): the front is
## cut into strips at the knots, so the bands of neighbouring faces can be
## made to meet at the corners without a shader.
static func slab(width: float, height: float, z_front: float, z_back: float, uv_rect: Vector4,
		face_knots := PackedFloat32Array([0.0, 1.0]), print_knots := PackedFloat32Array([0.0, 1.0])) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var u0 := uv_rect.x
	var u1 := uv_rect.z
	var vb := uv_rect.w
	var vt := uv_rect.y
	var x0 := -width * 0.5
	var x1 := width * 0.5
	for i in face_knots.size() - 1:
		var ya := face_knots[i] * height
		var yb := face_knots[i + 1] * height
		var va := lerpf(vb, vt, print_knots[i])
		var vbb := lerpf(vb, vt, print_knots[i + 1])
		var q := [
			[Vector3(x0, ya, z_front), Vector2(u0, va)], [Vector3(x1, ya, z_front), Vector2(u1, va)],
			[Vector3(x1, yb, z_front), Vector2(u1, vbb)], [Vector3(x0, yb, z_front), Vector2(u0, vbb)],
		]
		_quad(st, q, Vector3(0, 0, 1), FRONT)
	var back := [
		[Vector3(x0, 0, z_back), Vector2(u0, vb)], [Vector3(x1, 0, z_back), Vector2(u1, vb)],
		[Vector3(x1, height, z_back), Vector2(u1, vt)], [Vector3(x0, height, z_back), Vector2(u0, vt)],
	]
	_quad(st, back, Vector3(0, 0, -1), BACK)
	# The side band: left, right, top and bottom, each sampling the print's
	# colour at that edge.
	var um := (u0 + u1) * 0.5
	var vm := (vb + vt) * 0.5
	var bands := [
		[Vector3(x0, 0, 0), Vector3(x0, height, 0), Vector3(-1, 0, 0), Vector2(u0, vm)],
		[Vector3(x1, 0, 0), Vector3(x1, height, 0), Vector3(1, 0, 0), Vector2(u1, vm)],
		[Vector3(x0, height, 0), Vector3(x1, height, 0), Vector3(0, 1, 0), Vector2(um, vt)],
		[Vector3(x0, 0, 0), Vector3(x1, 0, 0), Vector3(0, -1, 0), Vector2(um, vb)],
	]
	for b in bands:
		var a: Vector3 = b[0]
		var c: Vector3 = b[1]
		var uv: Vector2 = b[3]
		var q := [
			[a + Vector3(0, 0, z_back), uv], [c + Vector3(0, 0, z_back), uv],
			[c + Vector3(0, 0, z_front), uv], [a + Vector3(0, 0, z_front), uv],
		]
		_quad(st, q, b[2], SIDE)
	return st.commit()


static func _quad(st: SurfaceTool, q: Array, nrm: Vector3, color: Color) -> void:
	var vs := []
	for c in q:
		var p: Vector3 = c[0]
		vs.append([p, c[1], Vector2(p.x, p.y)])
	_tri(st, [vs[0], vs[1], vs[2]], nrm, color)
	_tri(st, [vs[0], vs[2], vs[3]], nrm, color)


## The UV rectangle (u0, v0, u1, v1) a card or half card shows, for the
## shader's uv_clip: its fold edges then draw no cut line.
static func uv_clip(o: Dictionary, part := Rect2()) -> Vector4:
	return uv_clip_at(o, float(o["hinge_y"]), part)


## uv_clip for a card built with build_at: the ground line (anchor.y) is the
## fold edge. A raised foot's underside, above it, keeps its cut line.
static func uv_clip_at(o: Dictionary, ground_y: float, part := Rect2()) -> Vector4:
	var size := Vector2(o["size"])
	var r := Rect2(Vector2.ZERO, size)
	r.end.y = ground_y - 0.5
	if part.has_area():
		r = r.intersection(part)
	return Vector4(r.position.x / size.x, r.position.y / size.y, r.end.x / size.x, r.end.y / size.y)


static func _add_piece(st: SurfaceTool, poly: PackedVector2Array, size: Vector2i, scale: float,
		stem: float, hinge_y: float, z_front: float, z_back: float, mirror: bool, x_scale := 1.0, retry := true) -> void:
	var sx := (-scale if mirror else scale) * x_scale
	var local := PackedVector2Array()
	var uvs := PackedVector2Array()
	for q in poly:
		local.append(Vector2((q.x - stem) * sx, (hinge_y - q.y) * scale))
		uvs.append(Vector2(q.x / size.x, q.y / size.y))
	var tris := Geometry2D.triangulate_polygon(local)
	if tris.is_empty() and retry:
		# A clipped outline can touch itself (for example, one half of a tree
		# crown split at its stem). An inward offset of 0.2 mm cleans it into
		# simple pieces, each cut as usual. Only failed pieces come here, so
		# every outline that triangulates directly is unchanged.
		var cleaned := Geometry2D.offset_polygon(local, -0.0002)
		if not cleaned.is_empty():
			push_warning("PopupCardMesh: an outline piece of %d points did not triangulate; cut again from %d cleaned pieces" % [local.size(), cleaned.size()])
			for c in cleaned:
				var back := PackedVector2Array()
				for l in c:
					back.append(Vector2(l.x / sx + stem, hinge_y - l.y / scale))
				_add_piece(st, back, size, scale, stem, hinge_y, z_front, z_back, mirror, x_scale, false)
			return
	if tris.is_empty():
		push_warning("PopupCardMesh: an outline piece of %d points did not triangulate; it is left out" % local.size())
		return
	# Front (the print) and back (plain card).
	for face in [[z_front, Vector3(0, 0, 1), FRONT], [z_back, Vector3(0, 0, -1), BACK]]:
		for k in range(0, tris.size(), 3):
			var vs := []
			for j in 3:
				var i := tris[k + j]
				vs.append([Vector3(local[i].x, local[i].y, face[0]), uvs[i], local[i]])
			_tri(st, vs, face[1], face[2])
	# The side band, one quad per outline segment, facing outwards.
	var ccw := _area(local) > 0.0
	var n := local.size()
	for i in n:
		var a := local[i]
		var b := local[(i + 1) % n]
		var e := b - a
		if e.length_squared() < 1.0e-10:
			continue
		var out := Vector2(e.y, -e.x).normalized()
		if not ccw:
			out = -out
		var nrm := Vector3(out.x, out.y, 0.0)
		var ua := uvs[i]
		var ub := uvs[(i + 1) % n]
		var af := [Vector3(a.x, a.y, z_front), ua, a]
		var bf := [Vector3(b.x, b.y, z_front), ub, b]
		var bb := [Vector3(b.x, b.y, z_back), ub, b]
		var ab := [Vector3(a.x, a.y, z_back), ua, a]
		_tri(st, [af, bf, bb], nrm, SIDE)
		_tri(st, [af, bb, ab], nrm, SIDE)


## One triangle, wound clockwise as seen from the side its normal faces
## (Godot's front faces), so a double-sided material never flips its normal.
static func _tri(st: SurfaceTool, vs: Array, nrm: Vector3, color: Color) -> void:
	var p0: Vector3 = vs[0][0]
	var p1: Vector3 = vs[1][0]
	var p2: Vector3 = vs[2][0]
	if (p1 - p0).cross(p2 - p0).dot(nrm) > 0.0:
		vs = [vs[0], vs[2], vs[1]]
	for v in vs:
		st.set_color(color)
		st.set_normal(nrm)
		st.set_uv(v[1])
		st.set_uv2(v[2])
		st.add_vertex(v[0])


static func _rect_poly(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


static func _area(poly: PackedVector2Array) -> float:
	var s := 0.0
	var n := poly.size()
	for i in n:
		var a := poly[i]
		var b := poly[(i + 1) % n]
		s += a.x * b.y - b.x * a.y
	return s * 0.5
