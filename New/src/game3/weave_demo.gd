class_name WeaveDemo
extends Control
## World 3's start card: how to play, in three little pictures played out in turn, a caption under each (the judges:
## "the core mechanic is explained in dense text only ... a short looping demo"). 1 a swipe up leaps him along the
## gold path to the next stone; 2 his thread follows him from stone to stone; 3 landing back on it closes a loop: it
## flashes and the star inside wakes.

const PANEL := Vector2(210, 132)
const GAP := 20.0
const CAPTION := 36.0
const STEP := 1.9  ## seconds each picture plays
const HERO_H := 50.0  ## his height in a picture
const GOLD := Color("ffd36b")
const CREAM := Color("fff1d6")
const KEYS := ["W3_DEMO_LEAP", "W3_DEMO_THREAD", "W3_DEMO_LOOP"]

var _clock := 0.0
var _info := {}
var _stones := OrbitView.stones_tex()  # (held while the card is up: drawn each frame)
var _heroes: Array[Sprite2D] = []
var _base := 1.0  ## the figures' scale
var _box := StyleBoxFlat.new()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(PANEL.x * 3.0 + GAP * 2.0, PANEL.y + CAPTION + 6.0)
	_info = (load(OrbitView.STONES_JSON) as JSON).data
	_box.set_corner_radius_all(24)
	_box.set_border_width_all(3)
	_box.anti_aliasing = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for k in 3:
		var s := OrbitHero.figure(&"idle", 0, HERO_H)
		_base = s.scale.y
		add_child(s)
		_heroes.append(s)


func _process(delta: float) -> void:
	_clock += delta
	queue_redraw()


func _draw() -> void:
	var act := int(_clock / STEP) % 3
	var u := fmod(_clock, STEP) / STEP
	for k in 3:
		var o := Vector2(k * (PANEL.x + GAP), 0.0)
		var on := k == act
		_box.bg_color = Color(OrbitHud.INK, 0.84)
		_box.border_color = GOLD if on else Color(0.5, 0.44, 0.8, 0.7)
		draw_style_box(_box, Rect2(o, PANEL))
		var t := u if on else 0.0
		match k:
			0: _leap(o, t, on)
			1: _thread(o, t, on)
			2: _loop(o, t, on)
		var f: Font = Ui.font_slant
		var text := tr(KEYS[k])
		var fs := 24
		var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if tw > PANEL.x + GAP - 10.0:  # (a longer line, French: smaller, never into its neighbour's)
			fs = floori(fs * (PANEL.x + GAP - 10.0) / tw)
			tw = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var at := o + Vector2(PANEL.x * 0.5 - tw * 0.5, PANEL.y + 30.0)
		draw_string_outline(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 10, OrbitHud.INK)
		draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, GOLD if on else CREAM)


# --- the three pictures (`o` the panel's corner, `u` 0..1 through its turn, 0 while another plays) -------------------

## 1: on a stone, the gold path to the next; a swipe up (chevrons) and he flies along it and lands.
func _leap(o: Vector2, u: float, on: bool) -> void:
	var a := o + Vector2(58, 98)
	var b := o + Vector2(164, 56)
	_stone(a, 34.0, "beads")
	_stone(b, 26.0, "moon")
	var p0 := a + Vector2(0, -34)
	var land := Vector2.from_angle(deg_to_rad(-150.0))
	var p1 := b + land * 26.0
	var ctrl := (p0 + p1) * 0.5 + Vector2(-6, -70)
	var fly := smoothstep(0.2, 0.75, u)
	for j in range(1, 10):
		var t := j / 10.0
		if t < fly:
			continue
		BeadArt.bead(self, _bez(p0, ctrl, p1, t), 4.6, GOLD)
	draw_arc(p1, 10.0, 0.0, TAU, 20, Color(OrbitHud.INK, 0.9), 6.0, true)
	draw_arc(p1, 10.0, 0.0, TAU, 20, GOLD, 3.0, true)
	# the swipe: chevrons rising beside him
	var rise := fmod(_clock * 1.6, 1.0) if on and u < 0.3 else 0.35
	for j in 2:
		var c := a + Vector2(-50, -20 - 26.0 * j - 18.0 * rise)
		var al := 1.0 - 0.4 * j
		var chev := PackedVector2Array([c + Vector2(-10, 7), c, c + Vector2(10, 7)])
		draw_polyline(chev, Color(OrbitHud.INK, al), 8.0, true)
		draw_polyline(chev, Color(CREAM, al), 4.0, true)
	var h := _heroes[0]
	if fly <= 0.0:
		_stand(h, p0, Vector2.UP, 1)
	elif fly >= 1.0:
		_stand(h, p1, land, 1)
	else:
		_fly(h, _bez(p0, ctrl, p1, fly), 1)


## 2: three stones, his pearl thread from the first to the second to the third; he leaps back towards the first and
## the thread follows him.
func _thread(o: Vector2, u: float, _on: bool) -> void:
	var s := _triangle(o)
	for k in 3:
		_stone(s[k], 24.0, ["moon", "drum", "beads"][k])
	_pearls(s[0], s[1], 0.0, 1.0, -1.0)
	_pearls(s[1], s[2], 0.0, 1.0, -1.0)
	var fly := smoothstep(0.15, 0.85, u)
	var h := _heroes[1]
	var from := s[2] + Vector2(0, -24)
	if fly <= 0.0:
		# the gold path back to the first stone, under the triangle
		_path_back(s, 0.0, GOLD)
		_stand(h, from, Vector2.UP, -1)
	else:
		_pearls(s[2], s[0], 0.0, fly, 1.0)
		var p := _arc_point(s[2], s[0], fly, 1.0)
		_fly(h, p, -1)


## 3: the thread closed round the triangle: the loop flashes and the star inside wakes.
func _loop(o: Vector2, u: float, on: bool) -> void:
	var s := _triangle(o)
	var mid := (s[0] + s[1] + s[2]) / 3.0 + Vector2(0, 4)
	var flash := (1.0 - smoothstep(0.0, 0.6, u)) if on else 0.0
	var ring := PackedVector2Array()
	for pair: Array in [[0, 1, -1.0], [1, 2, -1.0], [2, 0, 1.0]]:
		for j in 8:
			ring.append(_arc_point(s[pair[0]], s[pair[1]], j / 8.0, pair[2]))
	draw_colored_polygon(ring, Color(1.0, 0.86, 0.5, 0.12 + 0.4 * flash))
	for k in 3:
		_stone(s[k], 24.0, ["moon", "drum", "beads"][k])
	_pearls(s[0], s[1], 0.0, 1.0, -1.0)
	_pearls(s[1], s[2], 0.0, 1.0, -1.0)
	_pearls(s[2], s[0], 0.0, 1.0, 1.0)
	# the star inside: woken (rays turning, bigger while it wakes)
	var wake := smoothstep(0.05, 0.4, u) if on else 1.0
	var grow := 1.0 + 0.35 * sin(PI * clampf(u / 0.5, 0.0, 1.0)) if on else 1.0
	for j in 8:
		var a := TAU * j / 8.0 + _clock * 0.6
		draw_line(mid + Vector2.from_angle(a) * 18.0 * grow, mid + Vector2.from_angle(a) * (26.0 + 6.0 * flash) * grow,
				Color(1.0, 0.85, 0.4, 0.75 * wake), 3.0, true)
	OrbitView._star(self, mid, 15.0 * grow, 6.0 * grow, 8, OrbitHud.INK, 4.0)
	OrbitView._star(self, mid, 15.0 * grow, 6.0 * grow, 8, Color(0.36, 0.3, 0.58).lerp(Color("ffc94a"), wake), 0.0)
	_stand(_heroes[2], s[0] + Vector2.from_angle(deg_to_rad(-120.0)) * 24.0, Vector2.from_angle(deg_to_rad(-120.0)), 1)


# --- helpers ---------------------------------------------------------------------------------------------------------

func _triangle(o: Vector2) -> Array[Vector2]:
	return [o + Vector2(44, 98), o + Vector2(104, 42), o + Vector2(168, 94)]


func _stone(at: Vector2, r: float, kind: String) -> void:
	var info: Dictionary = _info[kind]
	var reg: Array = info.region
	var k := r / float(info.r)
	var corner := at - Vector2(float(info.ball[0]), float(info.ball[1])) * k
	draw_texture_rect_region(_stones, Rect2(corner, Vector2(float(reg[2]), float(reg[3])) * k),
			Rect2(float(reg[0]), float(reg[1]), float(reg[2]), float(reg[3])))


## A point `t` along the thread from stone `a` to stone `b` (surface to surface), bowed `side` (-1 out of the
## triangle at its top, +1 under it).
func _arc_point(a: Vector2, b: Vector2, t: float, side: float) -> Vector2:
	var d := (b - a).normalized()
	var p0 := a + d * 24.0
	var p1 := b - d * 24.0
	var n := Vector2(d.y, -d.x)
	var ctrl := (p0 + p1) * 0.5 - n * 22.0 * side if side < 0.0 else (p0 + p1) * 0.5 + Vector2(0, 30)
	return _bez(p0, ctrl, p1, t)


## His pearl thread from `a` to `b`, from `t0` to `t1` of the way: a fine string and its beads.
func _pearls(a: Vector2, b: Vector2, t0: float, t1: float, side: float) -> void:
	var pts := PackedVector2Array()
	var n := maxi(2, int(10.0 * (t1 - t0)) + 1)
	for j in n:
		pts.append(_arc_point(a, b, lerpf(t0, t1, j / float(n - 1)), side))
	draw_polyline(pts, Color(OrbitView.PEARL, 0.55), 2.0, true)
	for p in pts:
		BeadArt.bead(self, p, 4.4, OrbitView.PEARL)


func _path_back(s: Array[Vector2], from: float, col: Color) -> void:
	for j in range(1, 9):
		var t := j / 9.0
		if t > from:
			BeadArt.bead(self, _arc_point(s[2], s[0], t, 1.0), 4.0, col)


static func _bez(p0: Vector2, c: Vector2, p1: Vector2, t: float) -> Vector2:
	return p0.lerp(c, t).lerp(c.lerp(p1, t), t)


## `h` standing at `feet` on a stone whose up is `up`, facing `face` (+1 right).
func _stand(h: Sprite2D, feet: Vector2, up: Vector2, face: int) -> void:
	OrbitHero._fit(h, HeroView.frames(&"idle")[0])
	h.position = feet
	h.rotation = up.angle() + PI / 2.0
	h.scale = Vector2(_base * face, _base)


## `h` in the air at `at` (his feet), upright, facing `face`.
func _fly(h: Sprite2D, at: Vector2, face: int) -> void:
	OrbitHero._fit(h, HeroView.frames(&"jump")[HeroView.JUMP_THROW])
	h.position = at + Vector2(0, HERO_H * 0.35)
	h.rotation = 0.0
	h.scale = Vector2(_base * face, _base)
