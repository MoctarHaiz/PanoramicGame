class_name BeadArt
extends RefCounted
## World 3's beads and dots, drawn from one small texture made once (not draw_circle: each circle was ~100
## triangles and its own draw call; the Star Weave draws a thousand beads a frame, 23 ms of drawing at 2556 x 1179).
## Every bead and dot of a canvas item comes from the same texture, so they batch into a few draw calls.
## Its cells, CELL px each:
## - 0, a bead: an ink rim (the outer RIM share) round a white face shaded from its upper left (tinted by the
##   colour it is drawn in);
## - 1, a dot: a soft-edged white disc (halo dots, a bead's shine, plain dots);
## - 2, a glow: white fading smoothly from its middle to nothing at its edge (the star-beads' and the star-eaters'
##   lights).

const CELL := 48
const RIM := 0.27  ## the bead's ink rim, a share of its radius
const INK := Color("120a24")

static var _tex: ImageTexture


static func texture() -> ImageTexture:
	if _tex:
		return _tex
	var img := Image.create(CELL * 3, CELL, false, Image.FORMAT_RGBA8)
	var c := CELL * 0.5
	var big := c - 0.75
	var face := big * (1.0 - RIM)
	for y in CELL:
		for x in CELL:
			var dx := x + 0.5 - c
			var dy := y + 0.5 - c
			var d := sqrt(dx * dx + dy * dy)
			var cover := clampf(big - d + 0.5, 0.0, 1.0)
			# the bead: ink rim, the face shaded from its upper left
			var shade := lerpf(1.0, 0.7, clampf((dx + dy) / (face * 2.4) + 0.5, 0.0, 1.0))
			var on_face := clampf(face - d + 0.5, 0.0, 1.0)
			var col := INK.lerp(Color(shade, shade, shade), on_face)
			img.set_pixel(x, y, Color(col, cover))
			img.set_pixel(CELL + x, y, Color(1, 1, 1, cover))
			var fall := clampf(1.0 - d / c, 0.0, 1.0)
			img.set_pixel(CELL * 2 + x, y, Color(1, 1, 1, fall * fall))
	img.generate_mipmaps()
	_tex = ImageTexture.create_from_image(img)
	return _tex


## A bead of outer radius `r` (its ink rim included) in `col`.
static func bead(c: CanvasItem, at: Vector2, r: float, col: Color) -> void:
	c.draw_texture_rect_region(texture(), Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), Rect2(0, 0, CELL, CELL), col)


## A plain disc of radius `r` in `col`.
static func dot(c: CanvasItem, at: Vector2, r: float, col: Color) -> void:
	c.draw_texture_rect_region(texture(), Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), Rect2(CELL, 0, CELL, CELL), col)


## A bead with its shine: the glint of light on its upper left.
static func shiny(c: CanvasItem, at: Vector2, r: float, col: Color, shine := 0.85) -> void:
	bead(c, at, r, col)
	dot(c, at + Vector2(-r, -r) * 0.28, r * 0.26, Color(1, 1, 1, shine))


## A soft light of radius `r` in `col` (its alpha at the middle).
static func glow(c: CanvasItem, at: Vector2, r: float, col: Color) -> void:
	c.draw_texture_rect_region(texture(), Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), Rect2(CELL * 2, 0, CELL, CELL), col)
