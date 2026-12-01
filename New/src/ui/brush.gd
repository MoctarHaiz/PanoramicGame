class_name Brush
extends Tris
## A CanvasItem's draw calls, the few world 4's picture makes (FlightView), gathered into one triangle array on one
## picture: one draw call where each polygon, each line and each change of picture was one. Its hills drew ~600 calls
## a frame that way (perf.tscn --draws, 2026-11-24). Pass a Brush where a CanvasItem was: the same calls, drawn in the
## order made, then flush() them into the canvas item. Every picture drawn with it must be its own `texture`; a flat
## shape takes the colour of its `white_uv`, a texel of solid white in it (the round dot's middle).


func _init(picture: Texture2D = null, white := Vector2(0.5, 0.5)) -> void:
	texture = picture
	white_uv = white


func draw_set_transform(at: Vector2, turn := 0.0, scale := Vector2.ONE) -> void:
	xform = Transform2D(turn, scale, 0.0, at)


func draw_rect(r: Rect2, colour: Color, _filled := true, _width := -1.0, _antialiased := false) -> void:
	poly(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), colour)


func draw_colored_polygon(pts: PackedVector2Array, colour: Color, _uvs := PackedVector2Array(), _tex: Texture2D = null) -> void:
	poly(pts, colour)


func draw_polygon(pts: PackedVector2Array, cols: PackedColorArray, _uvs := PackedVector2Array(), _tex: Texture2D = null) -> void:
	if cols.size() == 1:
		poly(pts, cols[0])
	else:
		shade(pts, cols)


func draw_line(a: Vector2, b: Vector2, colour: Color, width := -1.0, antialiased := false) -> void:
	if antialiased:
		line(PackedVector2Array([a, b]), colour, maxf(width, 1.0))
	else:
		bar(a, b, colour, width if width > 0.0 else 1.0)


func draw_polyline(pts: PackedVector2Array, colour: Color, width := -1.0, antialiased := false) -> void:
	if antialiased and pts.size() > 3 and pts[0].is_equal_approx(pts[pts.size() - 1]):
		loop(pts, colour, maxf(width, 1.0))  # (its last point its first: a closed outline, as Godot draws it)
	elif antialiased:
		line(pts, colour, maxf(width, 1.0))
	else:
		hard_line(pts, colour, width if width > 0.0 else 1.0)


func draw_texture_rect(picture: Texture2D, r: Rect2, _tile := false, modulate := Color.WHITE, _transpose := false) -> void:
	if picture != texture:
		push_error("Brush: a picture not its own")
		return
	quad(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
			PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]), modulate)


func draw_texture_rect_region(picture: Texture2D, r: Rect2, src: Rect2, modulate := Color.WHITE, _transpose := false,
		_clip_uv := true) -> void:
	if picture != texture:
		push_error("Brush: a picture not its own")
		return
	var px := picture.get_size()
	var u0 := src.position / px
	var u1 := src.end / px
	quad(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
			PackedVector2Array([u0, Vector2(u1.x, u0.y), u1, Vector2(u0.x, u1.y)]), modulate)
