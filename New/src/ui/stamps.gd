class_name Stamps
extends RefCounted
## Shapes made once, then drawn many times a frame, each placed by a transform and in one colour: all of them in ONE
## draw call. In the compatibility renderer a smoothed line, arc or polyline is three draw calls (its body and its two
## soft edges) and a polygon one: the dashed rings round world 3's stones, 28 arcs a stone, were 400 of a frame's 780
## calls (perf.tscn --draws, 2026-12-01). Building those triangles in GDScript every frame (Tris) would cost more than
## the calls it saves: a 72-point ring is ~0.3 ms of script. So a shape's triangles are made once (a Tris drawn in
## white: Stamps.of), kept as a plain triangle list, and each use is three bulk copies: its points through the
## transform, its texture coordinates, its colour.
## One colour a use, so a smoothed edge's fade cannot ride on the vertex colours: it rides on the texture, a 2 x 1
## ramp from solid white to clear white (a solid vertex reads the first texel, a faded one the second, the renderer
## blends between them as it would the colours).

const SOLID := Vector2(0.25, 0.5)
const CLEAR := Vector2(0.75, 0.5)

static var _ramp: ImageTexture

var points := PackedVector2Array()
var colours := PackedColorArray()
var uvs := PackedVector2Array()
var _tint := PackedColorArray()
## Without the ramp picture: flat shapes only (every point solid). For a canvas item whose shader reads the picture
## round each point (the ink shader: on the ramp it would find the clear texel beside the solid one, an edge everywhere).
var plain := false


## A shape to stamp: a triangle list, each point solid or faded out.
class Shape:
	extends RefCounted
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()


static func ramp() -> ImageTexture:
	if _ramp == null:
		var img := Image.create(2, 1, false, Image.FORMAT_RGBA8)
		img.set_pixel(0, 0, Color(1, 1, 1, 1))
		img.set_pixel(1, 0, Color(1, 1, 1, 0))
		_ramp = ImageTexture.create_from_image(img)
	return _ramp


## The shape drawn in `tris`, which must be drawn in WHITE: what is solid there is solid in the shape, what fades
## there (a smoothed line's edges) fades in it.
static func of(tris: Tris) -> Shape:
	var s := Shape.new()
	var n := tris.indices.size()
	s.pts.resize(n)
	s.uvs.resize(n)
	for k in n:
		var i := tris.indices[k]
		s.pts[k] = tris.points[i]
		s.uvs[k] = SOLID if tris.colours[i].a > 0.5 else CLEAR
	return s


## The shape `s` drawn through `xf` in `colour`, over what was put before it.
func put(s: Shape, xf: Transform2D, colour: Color) -> void:
	points.append_array(xf * s.pts)
	if not plain:
		uvs.append_array(s.uvs)
	_tint.resize(s.pts.size())
	_tint.fill(colour)
	colours.append_array(_tint)


func is_empty() -> bool:
	return points.is_empty()


## Everything put so far into the canvas item `ci`, as one draw call; then empty again.
func flush(ci: RID) -> void:
	if points.is_empty():
		return
	if plain:
		RenderingServer.canvas_item_add_triangle_array(ci, PackedInt32Array(), points, colours)
	else:
		RenderingServer.canvas_item_add_triangle_array(ci, PackedInt32Array(), points, colours, uvs, PackedInt32Array(),
				PackedFloat32Array(), ramp().get_rid())
	points = PackedVector2Array()
	colours = PackedColorArray()
	uvs = PackedVector2Array()
