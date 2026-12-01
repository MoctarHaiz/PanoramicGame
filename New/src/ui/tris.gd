class_name Tris
extends RefCounted
## Flat shapes and smoothed lines gathered into one triangle array, sent as one draw call. Each canvas_item_add_polygon
## and each antialiased polyline is a draw call of its own in the compatibility renderer: the HUD's plates, drawn that
## way, cost ~35 calls each, its three plates and bar ~140 of a frame's ~260 (perf.tscn --draws, 2026-11-24).
## Drawn in the order added: a later shape over an earlier one, as separate calls would be.
##
## A smoothed line is drawn as Godot draws an antialiased polyline: a solid core, then a band on each side fading to
## nothing (fitted to Godot 4.7's own lines drawn off screen: the band is FEATHER of the line's width, at most of
## FEATHER_CAP units, centred SPREAD past its edge; an open line's core stops at its ends, then fades over the same band;
## the old and the new HUD plate, pressed and lit plates too, differ by 0.04 at most on any pixel at a phone's scale).

const FEATHER := 0.625
const FEATHER_CAP := 2.0
const SPREAD := 0.06
## Godot draws its smoothed lines a quarter unit wider on each side from 5 units of width up, and eases into it from 4
## (measured on draw_line and draw_polyline at four times scale, 2026-12-01).
const WIDE := 0.25

var points := PackedVector2Array()
var colours := PackedColorArray()
var indices := PackedInt32Array()
## (optional) A picture the triangles are drawn with (Brush: its pieces; a flat shape takes the colour of the picture's
## `white_uv`, a texel of solid white in it), and a transform every point added is put through (draw_set_transform's).
var texture: Texture2D
var white_uv := Vector2(0.5, 0.5)
var uvs := PackedVector2Array()
var xform := Transform2D.IDENTITY
var _one_colour := PackedColorArray()
var _one_uv := PackedVector2Array()
static var _count := PackedInt32Array()  # 0, 1, 2...: a stamp's points are its triangles' indices, a slice of it


## A polygon in one colour (any simple polygon; convex ones as a fan).
func poly(pts: PackedVector2Array, colour: Color) -> void:
	if pts.size() < 3:
		return
	var tri := Geometry2D.triangulate_polygon(pts)
	if tri.is_empty():
		return
	var base := points.size()
	points.append_array(xform * pts)
	for i in pts.size():
		colours.append(colour)
		uvs.append(white_uv)
	for i in tri:
		indices.append(base + i)


## A polygon with a colour at each point, blended across it (draw_polygon's).
func shade(pts: PackedVector2Array, cols: PackedColorArray) -> void:
	if pts.size() < 3 or cols.size() != pts.size():
		return
	var tri := Geometry2D.triangulate_polygon(pts)
	var base := points.size()
	points.append_array(xform * pts)
	colours.append_array(cols)
	for i in pts.size():
		uvs.append(white_uv)
	for i in tri:
		indices.append(base + i)


## A quad of the picture: `pts` (4 corners, in order round it) showing `uv` (the same corners in it, 0..1), tinted.
func quad(pts: PackedVector2Array, uv: PackedVector2Array, colour: Color) -> void:
	var base := points.size()
	points.append_array(xform * pts)
	uvs.append_array(uv)
	for i in 4:
		colours.append(colour)
	indices.append_array([base, base + 1, base + 2, base, base + 2, base + 3])


## The triangles of the polygon `pts`, one after the other (three points each): a shape to stamp().
static func triangles(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in Geometry2D.triangulate_polygon(pts):
		out.append(pts[i])
	return out


## A shape made once (triangles()) drawn through `xf` in one colour: a few copies, no loop of script. For a polygon
## drawn again every frame, the same but for its place and size (poly() cuts it into triangles each time, and adds
## its points one by one).
func stamp(shape: PackedVector2Array, xf: Transform2D, colour: Color) -> void:
	var base := points.size()
	var n := shape.size()
	points.append_array((xform * xf) * shape)
	_one_colour.resize(n)
	_one_colour.fill(colour)
	colours.append_array(_one_colour)
	_one_uv.resize(n)
	_one_uv.fill(white_uv)
	uvs.append_array(_one_uv)
	while _count.size() < base + n:
		_count.append(_count.size())
	indices.append_array(_count.slice(base, base + n))


## A convex polygon with a colour at each point, blended across it (a fan from its first point).
func fan(pts: PackedVector2Array, cols: PackedColorArray) -> void:
	var base := points.size()
	points.append_array(xform * pts)
	colours.append_array(cols)
	for i in pts.size():
		uvs.append(white_uv)
	for i in range(1, pts.size() - 1):
		indices.append_array([base, base + i, base + i + 1])


## A straight bar from `a` to `b`, `width` wide, its edges hard (as draw_line unsmoothed).
func bar(a: Vector2, b: Vector2, colour: Color, width: float) -> void:
	var n := (b - a).normalized().orthogonal() * width * 0.5
	poly(PackedVector2Array([a + n, b + n, b - n, a - n]), colour)


## A polygon in one colour, its edge smoothed by a thin line of the same colour (SlantStyle's plates: polygons are not
## antialiased).
func smooth_poly(pts: PackedVector2Array, colour: Color, edge := 1.0) -> void:
	poly(pts, colour)
	loop(pts, colour, edge)


## A smoothed line `width` wide round the closed outline `pts` (its last point joins its first, mitred).
func loop(pts: PackedVector2Array, colour: Color, width: float) -> void:
	_stroke(pts, colour, width, true)


## A smoothed line `width` wide through `pts`, open at both ends. Without `caps` its ends are cut square at its first
## and last points, not faded out past them: for a line made in pieces that meet end to end.
func line(pts: PackedVector2Array, colour: Color, width: float, caps := true) -> void:
	_stroke(pts, colour, width, false, true, caps)


## A line `width` wide through `pts` with hard edges (an unsmoothed polyline's: mitred joints, square ends at the points).
func hard_line(pts: PackedVector2Array, colour: Color, width: float) -> void:
	_stroke(pts, colour, width, false, false)


## A piece of a longer line: through `pts` but for its first and last points, which only give its ends their slant
## (the points before and after the piece). Pieces that share their end points meet exactly, mitred alike. Smoothed,
## or with hard edges.
func piece(pts: PackedVector2Array, colour: Color, width: float, smooth := true) -> void:
	_stroke(pts, colour, width, false, smooth, false, true)


## An arc as CanvasItem.draw_arc draws it, smoothed: `count` points from angle `a0` to `a1` round `centre`, a whole
## circle closed on itself.
func arc(centre: Vector2, radius: float, a0: float, a1: float, count: int, colour: Color, width: float) -> void:
	var sweep := clampf(a1 - a0, -TAU, TAU)
	var whole := absf(sweep) > TAU - 0.0001
	var pts := PackedVector2Array()
	for i in (count - 1 if whole else count):  # (a whole circle's last point is its first: left out, the loop closes it)
		pts.append(centre + Vector2.from_angle(a0 + sweep * i / (count - 1.0)) * radius)
	_stroke(pts, colour, width, whole)


func is_empty() -> bool:
	return indices.is_empty()


## Draws what was gathered into the canvas item and keeps it: for a picture made once and drawn again whenever its
## canvas item is (scenery built a stretch at a time).
func paint(ci: RID) -> void:
	if not indices.is_empty():
		if texture:
			RenderingServer.canvas_item_add_triangle_array(ci, indices, points, colours, uvs, PackedInt32Array(),
					PackedFloat32Array(), texture.get_rid())
		else:
			RenderingServer.canvas_item_add_triangle_array(ci, indices, points, colours)


## Draws what was gathered into the canvas item, and starts afresh.
func flush(ci: RID) -> void:
	paint(ci)
	points = PackedVector2Array()
	colours = PackedColorArray()
	indices = PackedInt32Array()
	uvs = PackedVector2Array()


func _stroke(pts: PackedVector2Array, colour: Color, width: float, closed: bool, smooth := true, caps := true,
		inner := false) -> void:
	var n := pts.size()
	if closed and n > 2 and pts[0].is_equal_approx(pts[n - 1]):
		n -= 1  # (an outline closed by repeating its first point)
	var first := 1 if inner else 0  # (a piece: its end points slant its ends, no more)
	var rows := n - 2 * first
	if rows < 2:
		return
	var half := width * 0.5 + (SPREAD + WIDE * clampf(width - 4.0, 0.0, 1.0) if smooth else 0.0)
	var feather := minf(width, FEATHER_CAP) * FEATHER * 0.5 if smooth else 0.0
	var offsets := [-(half + feather), -(half - feather), half - feather, half + feather]
	var faded := Color(colour, 0.0) if smooth else colour
	var base := points.size()
	for i in range(first, first + rows):
		var miter := _miter(pts, n, i, closed)
		for k in 4:
			points.append(xform * (pts[i] + miter * offsets[k]))
			colours.append(colour if k == 1 or k == 2 else faded)
			uvs.append(white_uv)
	var segments := rows if closed else rows - 1
	for i in segments:
		var a := base + i * 4
		var b := base + ((i + 1) % rows) * 4
		for k in 3:
			indices.append_array([a + k, b + k, b + k + 1, a + k, b + k + 1, a + k + 1])
	if closed or not caps or inner:
		return
	for end: Array in [[0, 1], [n - 1, n - 2]]:  # an open line's ends: its core stops there, then fades over the band
		var at: Vector2 = pts[end[0]]
		var out := (at - pts[end[1]]).normalized() * feather * 2.0
		var miter := _miter(pts, n, end[0], false)
		var row: int = base + end[0] * 4
		if not smooth:
			continue
		var cap := points.size()
		for k in 4:
			points.append(xform * (at + out + miter * offsets[k]))
			colours.append(faded)
			uvs.append(white_uv)
		for k in 3:
			indices.append_array([row + k, cap + k, cap + k + 1, row + k, cap + k + 1, row + k + 1])


## The offset of point i, out to its left: the mean of its two edges' normals, lengthened at a corner (a mitre, capped).
func _miter(pts: PackedVector2Array, n: int, i: int, closed: bool) -> Vector2:
	var prev := i - 1 if i > 0 else (n - 1 if closed else -1)
	var next := i + 1 if i < n - 1 else (0 if closed else -1)
	var n_in := (pts[i] - pts[prev]).normalized().orthogonal() if prev >= 0 else Vector2.ZERO
	var n_out := (pts[next] - pts[i]).normalized().orthogonal() if next >= 0 else Vector2.ZERO
	if n_in == Vector2.ZERO:
		return n_out
	if n_out == Vector2.ZERO:
		return n_in
	var m := (n_in + n_out).normalized()
	var d := m.dot(n_out)
	return m / maxf(d, 0.25) if m != Vector2.ZERO else n_out
