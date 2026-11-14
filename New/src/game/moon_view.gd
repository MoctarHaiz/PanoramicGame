class_name MoonView
extends Node2D
## World 2's own elements, drawn in the level (WorldView adds it when Level.moon; level units, it scrolls with the level):
## - the rune stones (Level.RUNE): granite monoliths with carved glyphs; a dormant one breathes a faint turquoise now and
##   then ("strike me"); a ring that strikes it (World.rune_lit) wakes every glyph at once, with a flash, a ring of
##   light and sparks, and its glow stays;
## - the spirit springs (Level.SPRING): a carved rune disc set in the grass, a soft glow and motes rising over it; when it
##   throws him (World.sprung) a shock ring runs out of it, a beam of light goes up with him, sparks fly;
## - the moon bridges (Level.BRIDGE): before their rune stone is lit, their blocks are a faint ghost where they will stand;
##   each built cell (World.bridge_built) rises into place with a flash, a glow line under the bridge from then on;
## - the Moon Masks' blinks (World.bandit_blinked, WorldView.blink()): an afterimage of the mask where it was, fading,
##   and a streak of light along its jump;
## - his mark (the owner, 2026-11-14: "something special that will be connected to the user"): where the player's best run
##   in this world ended (Save.best_progress_2), a staff in the ground with his red scarf on it, in a column of red light;
##   when he runs past it, it bursts: from here on the run is further than he has ever been.
## All the art is assets/art/world2/ (tools/art/kie/elements.py cuts it from its kie.ai sheet).

const DIR := "res://assets/art/world2/"
const GLOW := Color(0.36, 1.0, 0.9)  ## the runes' cold turquoise
const GLOW_DEEP := Color(0.1, 0.62, 0.7)
const RUNE_H := 124.0  ## units its picture stands (the rules' stone is 3 cells, 96, from its grass)
const RUNE_SINK := 6.0  ## units its foot is drawn into the grass
const RUNE_WAKE := 0.28  ## seconds its glyphs take to light from the strike
const RUNE_BREATH := 3.4  ## seconds between two breaths of a dormant stone
const SPRING_W := 74.0  ## units across its disc
const SPRING_SINK := 4.0
const SLAB_W := 35.0  ## units across a bridge block (a cell is 32: they overlap a little)
const SLAB_RISE := 0.24  ## seconds a block takes to rise into place
const SLAB_FROM := 26.0  ## units under its place it rises from
const GHOST := 0.16  ## a block not yet built: its ghost's alpha at the top of its shimmer
const GHOST_FADE := 0.5  ## seconds a ghost takes to fade once its block is built
const BEAM_TIME := 0.42
const SHOCK_TIME := 0.5
const AFTER_TIME := 0.42  ## seconds a blink's afterimage fades over
const MARK_RED := Color(0.94, 0.2, 0.17)  ## his scarf's red
const MARK_GOLD := Color(1.0, 0.62, 0.36)
const MARK_H := 118.0  ## units the staff stands
const MARK_FACE := 40.0  ## units across his face on its top (the HUD's portrait, in a gold ring)
const HEAD := preload("res://assets/art/ui/head.png")

var world: World
var view_from := 0.0  ## level x of the view's left and right (WorldView, each frame)
var view_to := 1.0e9
var _glow: Node2D  # over the elements, added light (soft glows, beams, sparks)
var _time := 0.0
var _lit := {}  # Vector2i (a rune stone's foot) -> the time it was lit
var _built := {}  # Vector2i (a bridge cell) -> the time it was built
var _sprung := {}  # Vector2i (a spring) -> the time it last threw him
var _sparks: Array = []  # [position, velocity, born, life, size, colour]
var _blinks: Array = []  # [afterimage (Node2D), born, from, to, feet y]
var mark := Vector2.INF  ## his mark's foot (level units; INF: none: set_mark())
var _mark_passed := -1.0  # the time he ran past it
static var _tex := {}  # name -> Texture2D
static var _soft: Texture2D  # a soft round light


static func texture(name: String) -> Texture2D:
	if not _tex.has(name):
		_tex[name] = load(DIR + name + ".png") if ResourceLoader.exists(DIR + name + ".png") else null
	return _tex[name]


static func soft() -> Texture2D:
	if _soft == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.35, Color(1, 1, 1, 0.42))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 128
		t.height = 128
		_soft = t
	return _soft


func _init(w: World) -> void:
	world = w
	name = &"Moon"
	_glow = Node2D.new()
	_glow.name = &"MoonGlow"
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	_glow.draw.connect(_draw_glow)
	add_child(_glow)
	w.rune_lit.connect(_on_rune_lit)
	w.bridge_built.connect(_on_bridge_built)
	w.sprung.connect(_on_sprung)
	for rune in w.lit_runes:  # (a world given already lit: tests, the strip tool)
		_lit[rune] = -10.0
	for cell in w.level.bridges:
		if w.level.kind_at(cell.x, cell.y) == Level.Kind.TOP:
			_built[cell] = -10.0


## Plants his mark where a run that got `progress` (World.progress()) of the way ended: on the ground nearest it.
func set_mark(progress: float) -> void:
	mark = Vector2.INF
	if progress <= 0.02 or progress >= 0.995:  # (none yet; or he has been home: no frontier left)
		return
	var c := int((progress * World.SCROLL_END + World.HERO_START.x) / Level.TILE)
	for d in [0, -1, 1, -2, 2, -3, 3, -4, 4, -5, 5, -6, 6]:
		for r in Level.ROWS:
			var kind := world.level.kind_at(c + d, r)
			if kind == Level.Kind.TOP:
				mark = _foot(Vector2i(c + d, r))
				return
			if kind == Level.Kind.SIDE:
				break


func _process(delta: float) -> void:
	_time += delta
	if mark != Vector2.INF and _mark_passed < 0.0 and world.scroll + world.x > mark.x:
		_mark_passed = _time
		_burst(mark + Vector2(0.0, -MARK_H * 0.7), 30, 280.0, 1.0, 60.0, [MARK_RED, MARK_GOLD])
		Audio.play_sfx(&"streak", 1.0, 0.8)
	for s: Array in _sparks.duplicate():
		var age: float = _time - s[2]
		if age > s[3]:
			_sparks.erase(s)
			continue
		s[0] += s[1] * delta
		s[1] *= exp(-delta * 2.2)
		s[1].y -= 30.0 * delta  # they float up a little: spirit light, not grit
	for b: Array in _blinks.duplicate():
		var k: float = (_time - b[1]) / AFTER_TIME
		var ghost: Node2D = b[0]
		if k >= 1.0:
			ghost.queue_free()
			_blinks.erase(b)
			continue
		ghost.modulate = Color(0.55, 1.0, 0.95, 0.7 * (1.0 - k) * (1.0 - k))
		ghost.position.x = lerpf(b[2], b[2] - 10.0, k)
	queue_redraw()
	_glow.queue_redraw()


func _seen(x: float, reach: float) -> bool:
	return x + reach > view_from and x - reach < view_to


func _foot(cell: Vector2i) -> Vector2:  # the middle of the top of a cell's grass
	return Vector2((cell.x + 0.5) * Level.TILE, cell.y * Level.TILE)


# ------------------------------------------------------------------------------------------------ the elements


func _draw() -> void:
	_draw_mark()
	_draw_bridges()
	for spring in world.level.springs:
		_draw_spring(spring)
	for rune in world.level.runes:
		_draw_rune(rune)


func _draw_rune(rune: Vector2i) -> void:
	var foot := _foot(rune + Vector2i(0, 1))
	if not _seen(foot.x, 80.0):
		return
	var dormant := texture("rune_dormant")
	var awake := texture("rune_lit")
	if dormant == null:
		return
	var h := RUNE_H
	var w := h * dormant.get_width() / float(dormant.get_height())
	var r := Rect2(foot.x - w / 2.0, foot.y + RUNE_SINK - h, w, h)
	draw_texture_rect(dormant, r, false)
	var lit_k := _lit_k(rune)
	if lit_k <= 0.0:  # dormant: a faint breath through its glyphs now and then
		lit_k = 0.22 * _breath(rune.x)
	if awake and lit_k > 0.0:
		draw_texture_rect(awake, r, false, Color(1, 1, 1, lit_k))


func _draw_mark() -> void:
	if mark == Vector2.INF or not _seen(mark.x, 60.0):
		return
	var top := mark + Vector2(0.0, -MARK_H)
	var ink := Color(0.07, 0.05, 0.08)
	draw_line(mark + Vector2(0.0, 4.0), top, ink, 6.0)  # the staff, inked as the characters are
	draw_line(mark + Vector2(-0.8, 2.0), top, Color(0.42, 0.31, 0.27), 2.6)
	# his scarf, knotted under his face, its tail in the night wind
	var cloth := PackedVector2Array()
	var under := PackedVector2Array()
	var root := top + Vector2(0.0, MARK_FACE * 0.5 + 6.0)
	for i in 11:
		var u := i / 10.0
		var wave := sin(_time * 4.2 - u * 5.0) * 7.0 * u
		var at := root + Vector2(u * 66.0, wave + u * 10.0)
		var half := lerpf(9.0, 3.0, u)
		cloth.append(at + Vector2(0.0, -half))
		under.append(at + Vector2(0.0, half))
	under.reverse()
	cloth.append_array(under)
	var outline := cloth.duplicate()
	outline.append(cloth[0])
	draw_colored_polygon(cloth, MARK_RED)
	draw_polyline(outline, ink, 2.0, true)
	draw_circle(root, 6.5, MARK_RED.darkened(0.25))
	draw_arc(root, 6.5, 0.0, TAU, 16, ink, 1.8, true)
	# his face in a gold ring on its top, as on the HUD's bar
	var r := MARK_FACE * 0.5
	draw_circle(top, r + 4.0, ink)
	draw_circle(top, r + 2.0, MARK_GOLD.lightened(0.15))
	draw_texture_rect(HEAD, Rect2(top - Vector2(r, r), Vector2(r, r) * 2.0), false)


func _lit_k(rune: Vector2i) -> float:
	if not _lit.has(rune):
		return 0.0
	return clampf((_time - _lit[rune]) / RUNE_WAKE, 0.0, 1.0)


func _breath(seed_x: int) -> float:
	var p := fposmod(_time / RUNE_BREATH + seed_x * 0.37, 1.0)
	return pow(sin(clampf(p / 0.45, 0.0, 1.0) * PI), 2.0)


func _draw_spring(spring: Vector2i) -> void:
	var at := _foot(spring)
	var tex := texture("spring")
	if tex == null or not _seen(at.x, SPRING_W):
		return
	var h := SPRING_W * tex.get_height() / float(tex.get_width())
	var pop := 0.0
	if _sprung.has(spring):
		var k: float = (_time - _sprung[spring]) / 0.3
		if k < 1.0:
			pop = sin(k * PI) * (1.0 - k)
	var w := SPRING_W * (1.0 + 0.12 * pop)
	draw_texture_rect(tex, Rect2(at.x - w / 2.0, at.y + SPRING_SINK - h * 0.62 + 3.0 * pop, w, h * (1.0 - 0.15 * pop)), false)


func _draw_bridges() -> void:
	for cell in world.level.bridges:
		var at := _foot(cell)
		if not _seen(at.x, SLAB_W):
			continue
		var tex := texture("slab_%d" % posmod(cell.x * 7 + cell.y, 3))
		if tex == null:
			continue
		var h := SLAB_W * tex.get_height() / float(tex.get_width())
		var r := Rect2(at.x - SLAB_W / 2.0, at.y - 3.0, SLAB_W, h)
		var built := _built.has(cell)
		var since: float = _time - _built[cell] if built else -1.0
		if not built or since < GHOST_FADE:  # its ghost: where it will stand
			var shimmer := 0.55 + 0.45 * sin(_time * 2.6 - cell.x * 0.55)
			var fade := 1.0 if not built else 1.0 - since / GHOST_FADE
			draw_texture_rect(tex, r, false, Color(0.4, 1.0, 0.95, GHOST * shimmer * fade))
		if built:
			var k := clampf(since / SLAB_RISE, 0.0, 1.0)
			var e := 1.0 - pow(1.0 - k, 3.0)  # out of the water's dark, quick then settling
			var settle := sin(clampf((since - SLAB_RISE) / 0.18, 0.0, 1.0) * PI) * 2.0
			var rr := Rect2(r.position + Vector2(0.0, (1.0 - e) * SLAB_FROM + settle), r.size * Vector2(lerpf(0.7, 1.0, e), 1.0))
			rr.position.x = at.x - rr.size.x / 2.0
			draw_texture_rect(tex, rr, false, Color(1, 1, 1, minf(k * 2.5, 1.0)))


# ------------------------------------------------------------------------------------------------ the light


func _draw_glow() -> void:
	var s := soft()
	for rune in world.level.runes:
		var foot := _foot(rune + Vector2i(0, 1))
		if not _seen(foot.x, 260.0):
			continue
		var heart := foot + Vector2(0.0, -RUNE_H * 0.55)
		var k := _lit_k(rune)
		if k > 0.0:
			var pulse := 0.8 + 0.2 * sin(_time * 2.2 + rune.x)
			_light(s, heart, Vector2(90.0, 120.0), Color(GLOW, 0.32 * k * pulse))
			_light(s, foot + Vector2(0.0, -6.0), Vector2(120.0, 26.0), Color(GLOW, 0.26 * k))  # its light on the grass
			var since: float = _time - _lit[rune]
			if since < 0.7:  # the wake: a flash and a ring of light
				var f := since / 0.7
				_light(s, heart, Vector2.ONE * lerpf(60.0, 300.0, f), Color(GLOW, 0.7 * (1.0 - f) * (1.0 - f)))
				_glow.draw_arc(heart, lerpf(20.0, 170.0, sqrt(f)), 0.0, TAU, 48, Color(GLOW, 0.8 * (1.0 - f)), lerpf(6.0, 1.0, f))
		else:
			_light(s, heart, Vector2(60.0, 90.0), Color(GLOW_DEEP, 0.16 * _breath(rune.x)))
	for spring in world.level.springs:
		var at := _foot(spring)
		if not _seen(at.x, 200.0):
			continue
		var pulse := 0.75 + 0.25 * sin(_time * 3.0 + spring.x)
		_light(s, at + Vector2(0.0, -8.0), Vector2(SPRING_W * 1.3, 34.0), Color(GLOW, 0.3 * pulse))
		_light(s, at + Vector2(0.0, -40.0), Vector2(34.0, 70.0), Color(GLOW, 0.08 * pulse))
		for i in 3:  # motes rising off it
			var p := fposmod(_time * 0.55 + i / 3.0 + spring.x * 0.13, 1.0)
			var mx := sin((p + i) * 5.0) * 14.0 + (i - 1) * 16.0
			_glow.draw_circle(at + Vector2(mx, -6.0 - p * 70.0), 2.2 * (1.0 - p) + 0.6, Color(GLOW, 0.75 * sin(p * PI)))
		if _sprung.has(spring):
			var since: float = _time - _sprung[spring]
			if since < SHOCK_TIME:
				var f := since / SHOCK_TIME
				_glow.draw_set_transform(at + Vector2(0.0, -4.0), 0.0, Vector2(1.0, 0.28))
				_glow.draw_arc(Vector2.ZERO, lerpf(20.0, 150.0, sqrt(f)), 0.0, TAU, 48, Color(GLOW, 0.9 * (1.0 - f)), lerpf(7.0, 1.5, f))
				_glow.draw_set_transform(Vector2.ZERO)
			if since < BEAM_TIME:
				var f := since / BEAM_TIME
				var w := lerpf(26.0, 6.0, f)
				var top := at.y - lerpf(120.0, 560.0, sqrt(f))
				_glow.draw_texture_rect(s, Rect2(at.x - w, top, w * 2.0, at.y - top), false, Color(GLOW, 0.45 * (1.0 - f)))
	for cell in world.level.bridges:
		if not _built.has(cell):
			continue
		var at := _foot(cell)
		if not _seen(at.x, 60.0):
			continue
		var since: float = _time - _built[cell]
		_light(s, at + Vector2(0.0, 22.0), Vector2(30.0, 12.0), Color(GLOW, 0.22))  # the bridge's underglow
		if since < 0.4:
			var f := since / 0.4
			_light(s, at + Vector2(0.0, 6.0), Vector2(70.0, 50.0) * (0.6 + f), Color(GLOW, 0.6 * (1.0 - f)))
	for b: Array in _blinks:
		var f: float = (_time - b[1]) / AFTER_TIME
		var y: float = b[4] - 60.0
		var a := 0.8 * (1.0 - f)
		_glow.draw_line(Vector2(b[2], y), Vector2(b[3], y), Color(GLOW, a * 0.5), 20.0 * (1.0 - f) + 2.0)
		_glow.draw_line(Vector2(b[2], y), Vector2(b[3], y), Color(1, 1, 1, a * 0.6), 3.0)
		_light(s, Vector2(b[3], y), Vector2(60.0, 90.0), Color(GLOW, a * 0.6))
	if mark != Vector2.INF and _seen(mark.x, 120.0):  # his mark's column of light
		var pulse := 0.8 + 0.2 * sin(_time * 1.7)
		var flare := 0.0
		if _mark_passed >= 0.0:
			flare = maxf(1.0 - (_time - _mark_passed) / 0.8, 0.0)
		_glow.draw_texture_rect(s, Rect2(mark.x - 26.0, mark.y - 640.0, 52.0, 650.0), false, Color(MARK_RED, 0.34 * pulse + 0.5 * flare))
		_glow.draw_texture_rect(s, Rect2(mark.x - 7.0, mark.y - 640.0, 14.0, 650.0), false, Color(MARK_GOLD, 0.22 * pulse + 0.4 * flare))
		_light(s, mark + Vector2(0.0, -MARK_H), Vector2(70.0, 70.0) * (1.0 + flare * 2.0), Color(MARK_GOLD, 0.3 * pulse + 0.6 * flare))
		_light(s, mark + Vector2(0.0, -4.0), Vector2(70.0, 16.0), Color(MARK_RED, 0.3 * pulse))
		for i in 3:  # embers rising
			var p := fposmod(_time * 0.4 + i / 3.0, 1.0)
			_glow.draw_circle(mark + Vector2(sin((p + i) * 6.0) * 10.0, -10.0 - p * 160.0), 2.0 * (1.0 - p) + 0.6, Color(MARK_GOLD, 0.8 * sin(p * PI)))
	for sp: Array in _sparks:
		var f: float = (_time - sp[2]) / sp[3]
		var c: Color = sp[5]
		_glow.draw_circle(sp[0], sp[4] * (1.0 - f * 0.6), Color(c, c.a * (1.0 - f)))


func _light(s: Texture2D, at: Vector2, half: Vector2, colour: Color) -> void:
	_glow.draw_texture_rect(s, Rect2(at - half, half * 2.0), false, colour)


func _burst(at: Vector2, count: int, speed: float, life: float, up := 0.0, colours: Array = []) -> void:
	for i in count:
		var a := randf() * TAU
		var v := Vector2.from_angle(a) * speed * randf_range(0.35, 1.0) + Vector2(0.0, -up)
		var c: Color = colours.pick_random() if not colours.is_empty() else (GLOW if randf() < 0.7 else Color(0.85, 1.0, 1.0))
		_sparks.append([at, v, _time, life * randf_range(0.6, 1.0), randf_range(1.4, 3.2), c])


# ------------------------------------------------------------------------------------------------ the rules' news


func _on_rune_lit(col: int, row: int) -> void:
	var rune := Vector2i(col, row)
	_lit[rune] = _time
	_burst(_foot(rune + Vector2i(0, 1)) + Vector2(0.0, -RUNE_H * 0.55), 26, 260.0, 0.9)


func _on_bridge_built(col: int, row: int) -> void:
	var cell := Vector2i(col, row)
	_built[cell] = _time
	_burst(_foot(cell) + Vector2(0.0, 4.0), 5, 120.0, 0.5, 40.0)


func _on_sprung(col: int, row: int) -> void:
	var spring := Vector2i(col, row)
	_sprung[spring] = _time
	_burst(_foot(spring), 18, 220.0, 0.7, 120.0)


## A Moon Mask blinked from level x `from` to `to`, its feet at `feet_y`: `ghost` (its picture as it was, BanditView.
## afterimage()) fades where it stood, a streak of light along its jump.
func blink(ghost: Node2D, from: float, to: float, feet_y: float) -> void:
	ghost.position = Vector2(from, feet_y)
	add_child(ghost)
	move_child(ghost, 0)
	_blinks.append([ghost, _time, from, to, feet_y])
	_burst(Vector2(from, feet_y - 60.0), 14, 180.0, 0.5)
	_burst(Vector2(to, feet_y - 60.0), 10, 140.0, 0.4)
