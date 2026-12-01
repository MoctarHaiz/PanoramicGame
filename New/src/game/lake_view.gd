class_name LakeView
extends Node2D
## (world 2) The Moon Lake between the islands (Level.LAKE), in the level's units (it scrolls with the level):
## - behind (this node, under the ground): its inside painted (lake.gdshader), from the surface to the bed;
## - over what swims in it (front, WorldView adds it over the actors): its cold tint, deeper toward the bed, its surface a
##   crisp line rocking in small waves (lake_front.gdshader), and bubbles: a trail behind him as he strokes down, a burst
##   when he plunges, a few rising from the bed.

const DEEP_PATH := "res://assets/art/world2/lake_deep.png"  ## (loaded when it is made, not with the script: world 1)
const TRAIL_FROM := Vector2(-100.0, 18.0)  ## (polish round 64) units from his hips (lying level) to where his trail's bubbles rise: past his boots
const TOP_PAD := 8.0  ## units each rect starts above the surface (its waves)
const BANK := 64.0  ## units the inside runs on under the banks at the lake's two ends (the polish pass, round 6: it was
## 10, and the rock's side, worn narrower than its cells, left a gap there: the far plain behind showed between the
## water's straight end and the last island's rock, a seam from the surface to the bed)
const BUBBLE_RISE := 70.0  ## units a second a bubble rises
const BED_BUBBLES := 0.9  ## bubbles a second from the bed in sight
const ISLE_LIGHT := 34.0  ## units under the surface the water over an island's rock takes to go from the lake's light tint
## to its own (its grass lip, awash, stays in sight)
const ISLE_TINT := Vector2(0.7, 0.95)  ## the water's tint over an island's rock under it, at its top and at the bed: the lake
## runs on in front of the island, its surface line and all (world 2's blind rounds: "a flat, repeating stone-wall
## cross-section", then "the bottom half is a flat, empty block of stone wall": the rock is under the water now, its line
## at the lake's own height: "its water line is 30px lower than the main water")
const CRAG_W := 200.0  ## (round 30) an island this wide or wider has its flanks under the lake broken into a crag
## (terrain.gdshader; lake_front.gdshader's tint follows it)
const LIGHT := Color(0.55, 0.86, 1.0, 0.24)  ## the water lit round him as he swims (behind him: he stands out of the deep)
const LIGHT_SIZE := Vector2(230.0, 150.0)

var world: World
var front: Node2D  ## over the actors
var view_from := 0.0  ## level x of the view's left and right (WorldView, each frame)
var view_to := 1.0e9
var _mats: Array[ShaderMaterial] = []
var _spans: Array = []  # [x0, x1, surface y]
var _bubbles: Array = []  # [position (level units), born, life, radius, wobble phase]
var _time := 0.0
var _trail_clock := 0.0
var _bed_clock := 0.0
var _dots: Node2D  # the bubbles, over the tint
var _stamps := Stamps.new()
static var _dot: Stamps.Shape
var _light: Sprite2D  # the water lit round him (in the lake's inside, behind him)


func _init(w: World) -> void:
	world = w
	name = &"Lake"
	front = Node2D.new()
	front.name = &"LakeFront"
	var first := -1  # the first and the last lake column (the islands between them stand in it)
	var last := -1
	for col in Level.COLS:
		if w.level.lake_row(col) >= 0:
			last = col
			if first < 0:
				first = col
	if first < 0:
		return
	# its inside under the whole run of lakes and islands (the islands' rock is drawn over it, it shows under their foot)
	var surface := w.lake_top(first * Level.TILE + 1.0)
	var deep: Texture2D = load(DEEP_PATH)
	_add_rect(self, first * Level.TILE - BANK, (last + 1) * Level.TILE + BANK, surface, preload("res://src/game/lake.gdshader"), {
		"deep_tex": deep, "tile_w": (World.VIEW_H + 40.0 - surface) * deep.get_width() / deep.get_height(),
		"open_x": Vector2(first * Level.TILE, (last + 1) * Level.TILE)})
	_spans.append([first * Level.TILE - BANK, (last + 1) * Level.TILE + BANK, surface])
	var c := first
	while c <= last:
		var row := w.level.lake_row(c)
		if row < 0:  # an island in the lake: its rock under the surface in the water's tint (no surface line on it)
			var isle := c
			while c <= last and w.level.lake_row(c) < 0:
				c += 1
			# (polish round 61) a narrow one is a spire, drawn wider than its cells: the island's deeper tint, cut to its
			# cells, darkened only the middle of its rock, a dark band with straight edges down a lit pillar. It takes the
			# lake's own tint, as its flanks out in the lake's cells already did.
			var wide := (c - isle) * Level.TILE >= CRAG_W
			_add_rect(front, isle * Level.TILE, c * Level.TILE, surface, preload("res://src/game/lake_front.gdshader"), {
				"soft_top": ISLE_LIGHT, "tint_top": ISLE_TINT.x, "tint_bed": ISLE_TINT.y, "tint": Color(0.05, 0.13, 0.24),
				"crag": 1.0} if wide else {})
			_spans.append([isle * Level.TILE, c * Level.TILE, surface])
			continue
		var start := c
		while c < Level.COLS and w.level.lake_row(c) == row:
			c += 1
		var top := w.lake_top(start * Level.TILE + 1.0)
		_spans.append([start * Level.TILE, c * Level.TILE, top])
		_add_rect(front, start * Level.TILE, c * Level.TILE, top, preload("res://src/game/lake_front.gdshader"), {})
	_light = Sprite2D.new()
	_light.name = &"SwimLight"
	_light.texture = MoonView.soft()
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_light.material = add
	_light.modulate = Color(LIGHT, 0.0)
	_light.scale = LIGHT_SIZE / Vector2(_light.texture.get_size())
	add_child(_light)
	_dots = Node2D.new()
	_dots.name = &"Bubbles"
	_dots.draw.connect(_draw_bubbles)
	front.add_child(_dots)
	w.plunged.connect(func(lx: float) -> void: _burst(Vector2(lx, w.lake_top(lx) + 20.0), 14, 46.0))
	w.dove.connect(func() -> void: _burst(Vector2(w.scroll + w.x, w.y), 6, 20.0))


func _add_rect(parent: Node, x0: float, x1: float, top: float, shader: Shader, params: Dictionary) -> void:
	var rect := ColorRect.new()
	rect.position = Vector2(x0, top - TOP_PAD)
	rect.size = Vector2(x1 - x0, World.VIEW_H + 40.0 - top + TOP_PAD)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter(&"rect_size", rect.size)
	m.set_shader_parameter(&"x_offset", rect.position.x)
	m.set_shader_parameter(&"y_offset", rect.position.y)
	m.set_shader_parameter(&"top_pad", TOP_PAD)
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	rect.material = m
	_mats.append(m)
	parent.add_child(rect)


## Each frame (WorldView.refresh): the waves' clock, the bubbles.
func update(scroll: float, delta: float) -> void:
	front.position.x = -scroll
	var playing := world.state == World.State.RUNNING
	if playing:
		_time += delta
	for m in _mats:
		m.set_shader_parameter(&"time", _time)
	for i in range(1, _mats.size()):  # (only the water in sight is drawn)
		var s: Array = _spans[i]
		front.get_child(i - 1).visible = s[1] > view_from and s[0] < view_to
	if not playing:
		_dots.queue_redraw()
		return
	var p := world.draw_hero()
	var at := Vector2(scroll + p.x, p.y)
	_light.position = at + Vector2(-6.0, 0.0)
	_light.modulate.a = move_toward(_light.modulate.a, LIGHT.a if world.swimming else 0.0, delta * 1.5)
	if world.swimming and world.move_phase() == &"swim":
		_trail_clock += delta * (2.0 if world.vy > 4.0 or world.vy < -8.0 else 1.0)
		if _trail_clock > 0.09:
			_trail_clock = 0.0
			# (polish round 64: the blind judge, "the bubbles clustered on his scarf and skirt read as little eyes or rings
			# stuck to the sprite": they rose at his hips, over him) from his kicking feet, in the water past his boots,
			# turned with him along his way (HeroView's swim tilt)
			var way := clampf(atan2(world.vy, World.SCROLL_SPEED) * HeroView.SWIM_TURN, HeroView.SWIM_WAY.x, HeroView.SWIM_WAY.y)
			_add_bubble(at + (TRAIL_FROM + Vector2(randf_range(-8.0, 8.0), randf_range(-6.0, 6.0))).rotated(way), randf_range(1.6, 3.4))
	_bed_clock += delta * BED_BUBBLES
	if _bed_clock > 1.0:
		_bed_clock = 0.0
		for s: Array in _spans:
			if s[1] > view_from and s[0] < view_to:
				var x := randf_range(maxf(s[0], view_from), minf(s[1], view_to))
				_add_bubble(Vector2(x, World.VIEW_H - randf_range(10.0, 40.0)), randf_range(1.4, 2.6))
				break
	var now := _time
	_bubbles = _bubbles.filter(func(b: Array) -> bool:
		var q := _bubble_at(b, now - float(b[1]))
		return now - float(b[1]) < float(b[2]) and q.y > world.lake_top(q.x) + 3.0)
	_dots.queue_redraw()


func _burst(at: Vector2, n: int, spread: float) -> void:
	for i in n:
		_add_bubble(at + Vector2(randf_range(-spread, spread), randf_range(-spread * 0.4, spread * 0.6)), randf_range(1.6, 4.2))


func _add_bubble(at: Vector2, r: float) -> void:
	if _bubbles.size() < 60:
		_bubbles.append([at, _time, randf_range(1.2, 2.6), r, randf() * TAU, bubble_ring(r)])


## A bubble's ring, `r` in radius, as a shape to stamp: made once, as the bubble is (its line is 0.9 wide whatever its
## radius: not one ring scaled).
static func bubble_ring(r: float) -> Stamps.Shape:
	var ring := PackedVector2Array()
	for i in 9:
		ring.append(Vector2.from_angle(i * TAU / 9.0) * r)
	var tris := Tris.new()
	tris.loop(ring, Color.WHITE, 0.9)
	return Stamps.of(tris)


## A bubble's dot of light for a radius of 1 (scaled by the bubble's).
static func bubble_dot() -> Stamps.Shape:
	if _dot == null:
		var dot := PackedVector2Array()
		for i in 9:
			dot.append(Vector2(-0.35, -0.35) + Vector2.from_angle(i * TAU / 9.0) * 0.3)
		var tris := Tris.new()
		tris.poly(dot, Color.WHITE)
		_dot = Stamps.of(tris)
	return _dot


func _bubble_at(b: Array, age: float) -> Vector2:
	return b[0] + Vector2(sin(age * 5.0 + float(b[4])) * 2.5, -BUBBLE_RISE * age * (0.7 + float(b[3]) * 0.1))


## Each bubble a thin smoothed ring with a dot of light, all in one triangle array: one draw call (an arc and a circle
## each were two, up to 120 a frame: perf.tscn --draws, 2026-11-24). Its ring and its dot are shapes made once and
## stamped where it is now (they were built point by point every frame: 0.24 ms of script, --redraws, 2026-12-01).
func _draw_bubbles() -> void:
	var dot := bubble_dot()
	for b: Array in _bubbles:
		var age := _time - float(b[1])
		var pos := _bubble_at(b, age)
		var k := clampf(1.0 - age / float(b[2]), 0.0, 1.0)
		var r: float = b[3]
		_stamps.put(b[5], Transform2D(0.0, pos), Color(0.82, 0.93, 1.0, 0.75 * k))
		_stamps.put(dot, Transform2D(0.0, Vector2(r, r), 0.0, pos), Color(1, 1, 1, 0.8 * k))
	_stamps.flush(_dots.get_canvas_item())
