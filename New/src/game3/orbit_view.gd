class_name OrbitView
extends Node2D
## World 3, the Star Weave: the picture of OrbitWorld, in the world's units (the screen places and scales it).
## Back to front:
## - each stone's pull: a faint ring of dots where its halo ends (what will catch a leap);
## - the woven loops: filled with a warm light, their threads bright, the beadwork's triangles along them;
## - the light left in each stone: a ring of beads round it going out one by one while he stands on it (a lit ring
##   of gold for good once woven);
## - the stones (stones.png: grass, beads, moonstone, the home stone, the drum, the dying stone; the Sun Gate is the
##   bead stone in the sun's disc, an arch of rays over it);
## - the thread he is laying: gold beads from stone to stone, and the leap he is in;
## - the star-beads and the sleeping ANCESTORS (a great star, dim, breathing; woken, gold and rayed);
## - the star-eaters; the leap's preview: beads along where a leap now would take him, gold onto another stone, cream
##   back onto his own, red into the void, a ring where he would land;
## - Panoramic over all of it, the threads fading out round him (the judge: "the thread passes through his body"),
##   the chakram;
## - the effects (fx).

## (the polish pass, round 13: preloaded here, the stones and the beasts sat in memory from the boot on, in the menu and
## worlds 1, 2 and 4, 5 MB: Save reads WeaverGoals, which reads OrbitHud, which reads this script) loaded when world 3
## draws them: stones_tex(), beasts_tex()
const STONES_PATH := "res://assets/art/world3/stones.png"
const BEASTS_PATH := "res://assets/art/world3/beasts.png"
const SPIN_TEX := preload("res://assets/art/fx/ring_spin.png")
const STONES_JSON := "res://assets/art/world3/stones.json"
const BEASTS_JSON := "res://assets/art/world3/beasts.json"
const BEAST_LONG := 280.0  ## units nose to tail (the judges: "the threats are tiny", "make them bigger")
const CHAKRAM := 64.0  ## units across
const BEAD_TONES: Array[Color] = [Color("ffd36b"), Color("fff4dc"), Color("3fd0c9"), Color("ff7a5c"), Color("ffd36b"),
		Color("6c8cff")]
const THREAD := Color("ffd36b")
const THREAD_DARK := Color("6b3a10")
const PREVIEW_GO := Color("ffe08a")
const PREVIEW_SAME := Color("f4ecff")
const PREVIEW_VOID := Color("ff4a4a")
const LOOP_FILL := Color(1.0, 0.86, 0.5)
const PICKUP := Color("4fe6dc")  ## the star-beads to gather: one colour, glowing (the judge: "loose beads look like decoration")
const PEARL := Color("fff4dc")  ## the thread being laid
const DANGER := Color("ff3b4a")
const HEAT := Color("ff7a2a")  ## a star-eater's glow: hot, not the beads' red
const MOON := Color(0.86, 0.92, 1.0)  ## a stone's light (gold is the path's and the thread's)
const BRONZE := Color("d9893f")  ## between a woven loop's gold beads (not turquoise: the star-beads' own colour)
const NET_TIME := 0.55  ## seconds a loop's netted star-beads take to be drawn in to its middle
const VOID_SHOWN := 9  ## a leap into the void shows this many of its path's points
const ROPE_RISE := 0.1  ## seconds the gold rope takes to rise on a stone the leap keeps landing on, and to fall
const NIGHT_INK := Color("120a24")
const LIGHT_BEADS := 12
const CLEAR := 105.0  ## units round his middle the threads and the preview fade out in

var world: OrbitWorld
var fx := Node2D.new()
var hero := OrbitHero.new()
var phase := &"ready"
var alpha := 1.0
const TELEPORT := 400.0  ## (pacing) units in a tick past which a thing jumped (thrown again): drawn there at once
var _ticks := {}  # (pacing) a star-eater or the chakram -> [the world's time last seen, place, a tick before, turn, a tick before]
var _ticks_world: OrbitWorld
var _chakram_time := 0.0  # (pacing) its throw's age last frame: younger now, it was thrown again
var _stone_info := {}
var _beast_info := {}
var _stone_sprites: Array[Sprite2D] = []
var _beast_sprites: Array[Sprite2D] = []
var _chakram := Sprite2D.new()
var _front := Node2D.new()
var _back := Node2D.new()
var _warn := Node2D.new()  ## the star-eaters' red auras, over the stones, under the star-eaters
var _lit := Node2D.new()  ## a woven loop's flash, as light (added: an alpha fill read as a grey veil on the night)
var _loops: Array = []  # per woven loop: [its simple pieces (filled), its thread, the time it was woven]
var _clock := 0.0
var _preview := {}
var _rope := Node2D.new()  ## the preview of a leap that lands: its own layer, to rise
var _rope_to := -1  ## the stone the previewed leap lands on (-1: none, or into the night)
var _rope_up := 0.0  ## 0..1, how far the rope to it has risen
var _void := {}  ## the leap into the night to show: this tick's, or the last one's while a rope rises
var _void_age := 0.0
var _shown := {}  ## the leap the rope's layer draws: the last one that landed (the rope falls after it)
var _shown_promise := {}
var _woke_at: Dictionary = {}  # ancestor -> clock when woken
var _gate_rays := 0.0
var _clear_at := Vector2(1e9, 1e9)  ## his middle (the threads keep clear of it)
var string_base := 0  ## the star-beads on his long thread before this run: its pattern is the thread he lays
var _thread: Array = WeaverThreads.tones(0)
var _nets: Array = []  # per loop that netted star-beads: [their places, the loop's middle, the time]
var _promise := {}  ## the loop the previewed leap would close: {beads (their indices), ancestors, stone}
var keep_clear := Rect2()  ## the HUD's sky dial, in the viewport's units (the screen sets it): LOOP! keeps off it
var keep_off := Rect2()  ## the HUD's moment lines ("Woven! +28"), in the viewport's units (the screen sets it): a loop's "+N" keeps off them
var keep_plates: Array[Rect2] = []  ## the HUD's top plates, in the viewport's units (the screen sets it): a lost leap's red X stops short of them
var keep_disc := Vector3()  ## ... and its sky dial's disc (middle x, y; radius z)
# (2026-12-01) Its rings, dashes, lanes, arrowheads and stars are STAMPED (Stamps): each shape made once, every use of a
# layer sent in one draw call. Drawn as arcs and polylines they were three draw calls each, up to 780 calls a frame
# (the dashed rings alone 84 a stone); and what the screen does not show is no longer drawn (it was, the whole
# level's star-eaters' lanes and every stone's halo, each frame).
var _shapes := {}  ## the shapes stamped, made on first use: [what, its sizes] -> Stamps.Shape
var _view := Rect2()  ## what the screen shows, and a little more, in the world's units (set as each layer is drawn)
var _chevron := PackedVector2Array([Vector2(13.0, -9.0), Vector2(0.0, 7.0), Vector2(-13.0, -9.0)])  ## a lane's arrowhead: x out from the stone, y its way round
var _arrow := PackedVector2Array([Vector2(34.0, 22.0), Vector2.ZERO, Vector2(34.0, -22.0)])  ## the aimed stone's: x out from it
var _cross := PackedVector2Array([Vector2(-15.0, -15.0), Vector2(15.0, 15.0)])  ## a bar of the lost leap's X


func setup(w: OrbitWorld) -> void:
	world = w
	hero.world = w
	_stone_info = (load(STONES_JSON) as JSON).data
	_beast_info = (load(BEASTS_JSON) as JSON).data
	_lit.draw.connect(_draw_lit)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_lit.material = add
	add_child(_lit)
	_back.draw.connect(_draw_back)
	_back.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # (BeadArt's beads, drawn small)
	add_child(_back)
	var stones := stones_tex()
	var beasts := beasts_tex()
	for s in w.stones:
		var sp := Sprite2D.new()
		var kind := String(s.kind)
		if kind == "gate":
			kind = "beads"
		var info: Dictionary = _stone_info[kind]
		var reg: Array = info.region
		sp.texture = stones
		sp.region_enabled = true
		sp.region_rect = Rect2(reg[0], reg[1], reg[2], reg[3])
		sp.centered = false
		sp.offset = -Vector2(info.ball[0], info.ball[1])
		sp.scale = Vector2.ONE * (s.r / float(info.r))
		sp.position = s.at
		add_child(sp)
		_stone_sprites.append(sp)
	_warn.draw.connect(_draw_warn)
	_warn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_warn)
	for b in w.beasts:
		var sp := Sprite2D.new()
		sp.texture = beasts
		sp.region_enabled = true
		sp.centered = false
		add_child(sp)
		_beast_sprites.append(sp)
	_front.draw.connect(_draw_front)
	_front.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_front)
	_rope.draw.connect(_draw_rope)
	_rope.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_rope)
	add_child(hero)
	_chakram.texture = SPIN_TEX
	_chakram.region_enabled = true
	_chakram.visible = false
	_chakram.scale = Vector2.ONE * (CHAKRAM / 96.0)
	add_child(_chakram)
	fx.z_index = 10
	add_child(fx)
	w.wove.connect(_on_wove)


func _on_wove(loop: PackedVector2Array, _n: int, _gain: int, woke: Array) -> void:
	_loops.append([_fills(loop), loop, _clock])
	if not world.netted.is_empty():
		var mid := Vector2.ZERO
		for p in loop:
			mid += p
		_nets.append([world.netted.duplicate(), mid / maxf(loop.size(), 1.0), _clock])
	for k: int in woke:
		_woke_at[k] = _clock


func update(delta: float) -> void:
	_clock += delta
	var w := world
	for i in w.stones.size():
		var s := w.stones[i]
		var sp := _stone_sprites[i]
		var lit := 1.0 if s.woven else lerpf(0.72, 1.0, s.light)
		var c := Color(lit, lit, lit * 1.02)
		if s.dark > 0.0:
			c = Color(0.32, 0.27, 0.48, 0.55)
		sp.modulate = c
	for i in w.beasts.size():
		_place_beast(w.beasts[i], _beast_sprites[i])
	if phase == &"play" or phase == &"ready":
		hero.show_state(alpha, delta, phase)
	else:
		hero.show_state(alpha, delta, phase)
	# just thrown: not drawn from where the last throw ended (thrown again while it skimmed the stone he left, it slid
	# 400 px across the screen in one tick)
	var thrown := w.chakram_on and (not _chakram.visible or w.chakram_time < _chakram_time)
	_chakram_time = w.chakram_time
	_chakram.visible = w.chakram_on
	if w.chakram_on:
		var f := int(_clock * 24.0) % 8
		_chakram.region_rect = Rect2(f * 96, 0, 96, 96)
		var at := _between(_chakram, w.chakram_at, 0.0, thrown)
		_chakram.position = Vector2(at.x, at.y)
	_clear_at = w.feet + w.up * OrbitWorld.HEAD
	_preview = {}
	_promise = {}
	if phase == &"play" and not w.in_air():
		_preview = w.predict(w.ang)
		if _preview.end == &"stone":
			_promise_loop(int(_preview.stone), _preview.points)
	# the rope rises while the leap keeps landing on the same stone and falls when it stops; the red X fades under it
	if _preview.is_empty():  # in the air, or not at play: nothing
		_rope_to = -1
		_rope_up = 0.0
		_void = {}
	elif _preview.end == &"void":
		_rope_up = maxf(_rope_up - delta / ROPE_RISE, 0.0)
		if _rope_up <= 0.0:
			_rope_to = -1
		_void = _preview
		_void_age = 0.0
	else:
		if int(_preview.stone) != _rope_to:
			_rope_to = int(_preview.stone)
			_rope_up = 0.0
		_rope_up = minf(_rope_up + delta / ROPE_RISE, 1.0)
		_shown = _preview
		_shown_promise = _promise
		_void_age += delta
		if _rope_up >= 1.0 or _void_age > ROPE_RISE * 2.0:
			_void = {}
	_rope.modulate.a = _rope_up * _rope_up
	_lit.queue_redraw()
	_back.queue_redraw()
	_warn.queue_redraw()
	_front.queue_redraw()
	_rope.queue_redraw()


## A loop's inside as simple pieces that can be filled (a loop crosses itself where his flights cross: unmerged it
## could not be triangulated, and nothing was drawn).
static func _fills(loop: PackedVector2Array) -> Array:
	var fills: Array = []
	for p: PackedVector2Array in Geometry2D.merge_polygons(loop, PackedVector2Array()):
		if Geometry2D.triangulate_polygon(p).size() > 0:
			fills.append(p)
	return fills


## The loop a leap now would close, told before he leaps (the judges: "a new player cannot tell what a loop is or why
## it scores"): the star-beads it would net ringed, the sleeping stars it would wake bright, LOOP! over
## the stone.
func _promise_loop(target: int, pts: PackedVector2Array) -> void:
	var loop := world.loop_onto(target, pts)
	if loop.size() < 3:
		return
	var beads := PackedInt32Array()
	for k in world.beads.size():
		if world.bead_taken_mask[k] == 0 and Geometry2D.is_point_in_polygon(world.beads[k], loop):
			beads.append(k)
	var stars := PackedInt32Array()
	for k in world.ancestors.size():
		if world.ancestor_awake[k] == 0 and Geometry2D.is_point_in_polygon(world.ancestors[k], loop):
			stars.append(k)
	_promise = {beads = beads, ancestors = stars, stone = target}


func _place_beast(b: OrbitWorld.Beast, sp: Sprite2D) -> void:
	var fresh := not sp.visible  # (pacing: come back, it is drawn where it is, not slid there from where it died)
	sp.visible = b.alive
	if not b.alive:
		return
	var name := "pounce" if b.pounce else ("crawl_a" if int(b.t * 6.0) % 2 == 0 else "crawl_b")
	var info: Dictionary = _beast_info[name]
	var reg: Array = info.region
	sp.region_rect = Rect2(reg[0], reg[1], reg[2], reg[3])
	sp.offset = -Vector2(info.feet[0], info.feet[1] - 6.0)
	var k := BEAST_LONG / 250.0
	var face := 1.0 if b.w > 0.0 else -1.0
	sp.scale = Vector2(k * face, k)
	var at := _between(b, world.beast_at(b), b.ang + PI / 2.0, fresh)
	sp.position = Vector2(at.x, at.y)
	sp.modulate = Color(1.3, 1.18, 1.1)  # (lifted off the night: "dark red on dark purple")
	sp.rotation = at.z


## (pacing, 2026-11-22) Where a star-eater (or the chakram) is drawn in this frame, and its turn: between a tick before
## and now (alpha), as he is (his feet's prev_feet to feet). Drawn at their ticks they moved every other frame on a
## 120 Hz screen (the rules run at 60) and stood still between: they shuddered round the stones. (x, y, turn)
func _between(key: Object, now: Vector2, turn: float, fresh: bool) -> Vector3:
	if _ticks_world != world:
		_ticks.clear()
		_ticks_world = world
	var t := world.time
	var rec: Array = _ticks.get(key, [])
	if rec.is_empty() or fresh:
		rec = [t, now, now, turn, turn]
		_ticks[key] = rec
	elif t != rec[0]:
		var n := maxf(roundf((t - float(rec[0])) / OrbitWorld.TICK), 1.0)
		var was: Vector2 = rec[1]
		var jumped := now.distance_to(was) > TELEPORT * n
		# a tick before (more than one went by in this frame: along the way it came)
		rec[2] = now if jumped else now - (now - was) / n
		rec[4] = turn if jumped else turn - angle_difference(float(rec[3]), turn) / n
		rec[0] = t
		rec[1] = now
		rec[3] = turn
	var at := (rec[2] as Vector2).lerp(now, alpha)
	return Vector3(at.x, at.y, lerp_angle(float(rec[4]), turn, alpha))


## Where a star-eater is drawn now (its sprite: _between()).
func _beast_drawn(b: OrbitWorld.Beast) -> Vector2:
	var i := world.beasts.find(b)
	return _beast_sprites[i].position if i >= 0 and i < _beast_sprites.size() else world.beast_at(b)


# --- behind the stones -----------------------------------------------------------------------------------------------

func _draw_back() -> void:
	var w := world
	var c := _back
	var ci := c.get_canvas_item()
	var st := Stamps.new()
	_look(c)
	# the halos: where each stone's pull ends
	for s in w.stones:
		if s.dark > 0.0:
			continue
		var hr := s.r + OrbitWorld.HALO
		if not _seen(s.at, hr + 4.0):
			continue
		var n := int(TAU * hr / 46.0)
		for k in n:
			var a := TAU * k / n + _clock * 0.05
			BeadArt.dot(c, s.at + Vector2.from_angle(a) * hr, 2.6, Color(0.75, 0.8, 1.0, 0.16))
	# the gold rings of the woven stones, then every bead (the beads batch)
	for s in w.stones:
		if s.woven and _seen(s.at, s.r + 24.0):
			var here := Transform2D(0.0, s.at)
			st.put(_arc_shape(s.r + 15.0, 0.0, TAU, 72, 11.0), here, Color(NIGHT_INK, 0.7))
			st.put(_arc_shape(s.r + 15.0, 0.0, TAU, 72, 6.0), here, Color(1.0, 0.82, 0.4, 0.9))
	st.flush(ci)
	for L: Array in _loops:
		_draw_beads_along(c, L[1], 26.0, 5.6, 0.55, true)
	# the stones a landing would close a loop on: a gold dashed ring turning round each (the judges: "which planet is
	# a valid loop target?"; the aimed one has the preview's bold ring besides)
	if phase == &"play":
		var beat := 0.5 + 0.5 * sin(_clock * 5.0)
		for i in w.stones.size():
			if i == w.stone or w.loop_from(i) < 0:
				continue
			var s := w.stones[i]
			var rr := s.r + 34.0
			if not _seen(s.at, rr + 12.0):
				continue
			var turned := Transform2D(_clock * 0.5, s.at)
			st.put(_dashes_shape(rr, 15.0), turned, Color(NIGHT_INK, 0.75))
			st.put(_dashes_shape(rr, 8.0), turned, Color(PREVIEW_GO, 0.6 + 0.4 * beat))
		st.flush(ci)
	# the light left in each stone
	for s in w.stones:
		if s.woven or not _seen(s.at, s.r + 26.0):
			continue
		var rr := s.r + 15.0
		for k in LIGHT_BEADS:
			var a := -PI / 2.0 + TAU * k / LIGHT_BEADS
			var on := s.light * LIGHT_BEADS > float(k) and s.dark <= 0.0
			var p := s.at + Vector2.from_angle(a) * rr
			if on:
				BeadArt.shiny(c, p, 8.5, MOON)
			else:
				BeadArt.bead(c, p, 8.5, Color(0.3, 0.26, 0.45))


## A woven loop's inside flashing as it closes, as light added to the night (the loop a leap would close is not
## filled: any lasting fill, even as light, read as a flat veil over the sky).
func _draw_lit() -> void:
	var c := _lit
	# his thread as a rope of light under its beads, light flowing along it to him (the judges: "the thread is a thin
	# dotted line that vanishes into the background dots", "one thick, glowing, animated rope")
	var tone: Color = _thread[2]
	# ... burning hot while the streak's fuse is lit (the next loop pays one x more): warmer, brighter, quicker,
	# cooling over its last third, flickering its last three seconds
	var heat := 0.0
	if world.streak > 0:
		heat = clampf(world.fuse / OrbitWorld.FUSE * 1.5, 0.0, 1.0)
		if world.fuse < 3.0:
			heat *= 0.55 + 0.45 * sin(_clock * 22.0)
	tone = tone.lerp(Color("ffb347"), 0.65 * heat)
	var ropes: Array = []
	for k in range(1, world.chain.size()):
		ropes.append(world.chain[k].path)
	if world.in_air() and world.flight.size() > 1:
		# (the live one stops 80 units short of his feet: in his flying poses they are drawn behind that point, and a
		# glowing band poked out past him, "a dark smudge")
		var live := world.flight.duplicate()
		var cut := 80.0
		while live.size() > 1 and cut > 0.0:
			var a := live[live.size() - 2]
			var b := live[live.size() - 1]
			var seg := a.distance_to(b)
			if seg > cut:
				live[live.size() - 1] = b.move_toward(a, cut)
				break
			cut -= seg
			live.remove_at(live.size() - 1)
		ropes.append(live)
	var run := 0.0
	for path: PackedVector2Array in ropes:
		if path.size() < 2:
			continue
		c.draw_polyline(path, tone * (0.16 + 0.1 * heat), 46.0 + 12.0 * heat, true)
		c.draw_polyline(path, tone * (0.26 + 0.22 * heat), 18.0 + 4.0 * heat, true)
		# the flow: soft lights every 150 units, moving along it
		var d := fposmod(_clock * (220.0 + 330.0 * heat) - run, 150.0)
		var along := 0.0
		for i in range(1, path.size()):
			var seg := path[i - 1].distance_to(path[i])
			while d < along + seg:
				var q := path[i - 1].lerp(path[i], (d - along) / maxf(seg, 0.001))
				c.draw_circle(q, 22.0 + 6.0 * heat, tone * (0.22 + 0.1 * heat))
				c.draw_circle(q, 11.0, tone * (0.3 + 0.2 * heat))
				d += 150.0
			along += seg
		run += along
	for L: Array in _loops:
		var age := _clock - float(L[2])
		var flash := clampf(1.0 - age / 0.5, 0.0, 1.0)
		if flash <= 0.0:
			continue  # (a lasting fill read as a grey veil over the sky: only the flash of its closing)
		# (the recordings' fourth pass: the whole inside flashed one flat tone, a grey sheet cut to the loop's shape
		# over the stars for four pictures: now the thread round it flares, and the inside only a breath of it)
		for p: PackedVector2Array in L[0]:
			c.draw_colored_polygon(p, Color(0.55, 0.4, 0.14) * (0.36 * flash * flash))
			var rim := p.duplicate()
			rim.append(p[0])
			c.draw_polyline(rim, Color(0.6, 0.44, 0.16) * (0.55 * flash), 54.0, true)
			c.draw_polyline(rim, Color(0.62, 0.5, 0.26) * flash, 20.0, true)


# --- the star-eaters' auras ------------------------------------------------------------------------------------------

## Each live star-eater in a red glow and its DANGER LANE: a red band on its stone's rim from just behind it to where
## it is crawling, red arrowheads sliding along it its way round; longer, quicker and brighter when he is on its stone
## (the judges: "a dark-red sprite ringed by faint red dots ... does not read as a threat"; a ground cue, as the
## bandits' red ring is).
func _draw_warn() -> void:
	var w := world
	var ci := _warn.get_canvas_item()
	var st := Stamps.new()
	_look(_warn)
	for b in w.beasts:
		if not b.alive:
			continue
		var s := w.stones[b.stone]
		if not _seen(s.at, s.r + 220.0):  # (its lane lies on its stone's rim, its glow within 205 units of it)
			continue
		var at := _beast_drawn(b)
		var up := (at - s.at).normalized()
		var body := at + up * 42.0
		var near := not w.in_air() and w.stone == b.stone
		var beat := 0.5 + 0.5 * sin(_clock * (9.0 if near else 4.0))
		BeadArt.glow(_warn, body, 150.0 + 12.0 * beat, Color(HEAT, 0.5 + 0.25 * beat + (0.2 if near else 0.0)))
		var way := signf(b.w)
		var ahead := (OrbitWorld.POUNCE_NEAR + 40.0 if near else 150.0) / s.r
		var r := s.r + 7.0
		var a1 := b.ang + way * ahead
		var al := 0.75 + 0.25 * beat
		if way == 0.0:
			continue
		# (the lane: an arc from 0.22 behind it to `ahead` of it, turned to where it is and mirrored its way round)
		var lane := Transform2D(b.ang, Vector2(1.0, way), 0.0, s.at)
		st.put(_arc_shape(r, -0.22, ahead, 40, 17.0), lane, Color(NIGHT_INK, 0.85 * al))
		st.put(_arc_shape(r, -0.22, ahead, 40, 9.0), lane, Color(DANGER, al))
		for j in 3:
			var u := fmod(_clock * (1.5 if near else 0.6) + j / 3.0, 1.0)
			var a := lerpf(b.ang, a1, u)
			var n := Vector2.from_angle(a)
			var t := Vector2.from_angle(a + PI / 2.0) * way
			var fade := sin(u * PI)
			var there := Transform2D(n, t, s.at + n * r)
			st.put(_line_shape(&"chevron", _chevron, 10.0), there, Color(NIGHT_INK, fade))
			st.put(_line_shape(&"chevron", _chevron, 5.0), there, Color(Color("ffb3a8"), fade))
		st.flush(ci)  # (a star-eater's lane under the next one's glow, as it was)


# --- over the stones -------------------------------------------------------------------------------------------------

func _draw_front() -> void:
	var w := world
	var c := _front
	var ci := c.get_canvas_item()
	var st := Stamps.new()
	_look(c)
	# the Sun Gate
	var g := w.stones[w.gate]
	_gate_rays += 0.0
	if _seen(g.at, g.r + 112.0):
		for k in 16:
			var a := TAU * k / 16.0 + _clock * 0.15
			var r0 := g.r + 30.0
			var r1 := g.r + 90.0 + 18.0 * sin(_clock * 2.0 + k)
			_ray(st, g.at, a, r0, r1, 60.0, 7.0, Color(1.0, 0.8, 0.35, 0.55))
		st.flush(ci)
	# the thread being laid, in his long thread's pattern (a new one worn the moment it is won)
	_thread = WeaverThreads.tones(WeaverThreads.worn(string_base + w.beads_got))
	for k in range(1, w.chain.size()):
		_draw_beads_along(c, w.chain[k].path, 20.0, 7.7, 1.0, false)
	if w.in_air() and w.flight.size() > 1:
		var live := w.flight.duplicate()
		live.append(w.feet)
		_draw_beads_along(c, live, 20.0, 7.7, 1.0, false)
	# the star-beads
	for k in w.beads.size():
		if w.bead_taken_mask[k] != 0:
			continue
		var p := w.beads[k]
		if not _seen(p, 46.0):
			continue
		var tw := 1.0 + 0.12 * sin(_clock * 3.0 + k * 1.7)
		BeadArt.glow(c, p, 40.0 * tw, Color(PICKUP, 0.5))
		BeadArt.shiny(c, p, 14.0 * tw, PICKUP, 0.95)
	# the ancestors (their dotted rings first, then their stars and rays in one stamp: none touches another)
	for k in w.ancestors.size():
		if _seen(w.ancestors[k], 160.0):
			_draw_ancestor(c, st, w.ancestors[k], w.ancestor_awake[k] != 0, _clock - float(_woke_at.get(k, _clock)))
	st.flush(ci)
	# a star-eater about to pounce: the bandits' red "!" over it
	for b in w.beasts:
		if b.alive and b.pounce:
			var at := _beast_drawn(b)
			var up := (at - w.stones[b.stone].at).normalized()
			BanditView.draw_alert(c, at + up * 150.0, 3.2 * (1.0 + 0.12 * sin(_clock * 18.0)), 1.0)
	# a loop's netted star-beads, drawn in to its middle, then their count bursting out of it
	var ni := 0
	while ni < _nets.size():
		var N: Array = _nets[ni]
		var age := _clock - float(N[2])
		if age > NET_TIME + 0.9:
			_nets.remove_at(ni)
			continue
		ni += 1
		var mid: Vector2 = N[1]
		var pts0: PackedVector2Array = N[0]
		if age < NET_TIME:
			var k := age / NET_TIME
			var e := k * k * k
			for p in pts0:
				var q := p.lerp(mid, e)
				c.draw_line(p.lerp(mid, e * 0.6), q, Color(PICKUP, 0.35 * (1.0 - k)), 9.0, true)
				BeadArt.glow(c, q, 36.0, Color(PICKUP, 0.45))
				BeadArt.shiny(c, q, 14.0 * (1.0 - 0.3 * k), PICKUP, 0.95)
		else:
			var k := (age - NET_TIME) / 0.9
			var r := 40.0 + 160.0 * sqrt(k)
			c.draw_arc(mid, r, 0.0, TAU, 48, Color(PICKUP, 0.7 * (1.0 - k)), 10.0 * (1.0 - k) + 2.0, true)
			var t := "+%d" % pts0.size()
			var f: Font = Ui.font_slant
			var fs := int(84.0 * (1.0 + 0.35 * exp(-k * 9.0)))
			var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var at := mid + Vector2(-tw * 0.5 + 26.0, 28.0 - 60.0 * k)
			# (kept on the screen, inside the phone's safe area and over the hint's plate: as the camera panned, the count
			# of a loop whose middle was near the edge ran off it)
			var xf := c.get_global_transform_with_canvas()
			var room := _label_room(xf)
			at.x = clampf(at.x, room.position.x + 106.0, maxf(room.position.x + 106.0, room.end.x - tw - 48.0))
			at.y = clampf(at.y, room.position.y + fs * 0.85 + 12.0, room.end.y - 110.0 / xf.get_scale().y)
			# (polish round 38: a loop woven high in the frame burst its "+4" onto the HUD's "Woven! +28", a teal 4 between
			# the words: the count steps under the HUD's lines, or over them when the loop's middle is above them)
			if keep_off.has_area():
				var on := xf * Rect2(at + Vector2(-58.0, -fs * 0.85), Vector2(tw + 58.0, fs * 1.07))
				var off := keep_off.grow(18.0)
				if on.intersects(off):
					var below := (xf * mid).y > off.get_center().y
					if not below and off.position.y - on.size.y < 12.0:  # (no room over them: under them)
						below = true
					elif below and off.end.y + on.size.y > c.get_viewport_rect().size.y - 12.0:
						below = false
					at.y += ((off.end.y - on.position.y) if below else (off.position.y - on.end.y)) / xf.get_scale().y
			var a := clampf((1.0 - k) * 2.0, 0.0, 1.0)
			BeadArt.shiny(c, at + Vector2(-34.0, -fs * 0.33), 24.0, Color(PICKUP, a))
			c.draw_string_outline(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 22, Color(NIGHT_INK, a))
			c.draw_string(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(PICKUP, a))
	# the preview: a leap into the night here; a leap that lands, on the rope's own layer (_draw_rope)
	if not _void.is_empty():
		_draw_void(c, st, _void.points, 1.0 - _rope.modulate.a)
		st.flush(ci)


## A leap into the night: a few red beads fading, a red X where they give out (not the whole lost flight).
func _draw_void(c: CanvasItem, st: Stamps, pts: PackedVector2Array, alpha: float) -> void:
	var n := pts.size()
	var m := mini(n, VOID_SHOWN)
	# (the polish pass, round 48: a leap lost over the top of the frame ran its X half under the lives' tab:
	# the beads stop where the path would pass under a top plate, the X just short of its edge)
	var xf := c.get_global_transform_with_canvas()
	var pad := 22.0 * xf.get_scale().x + 4.0
	var x := pts[m - 1]  # the X
	var last := m - 1  # the last bead
	for i in range(1, m):
		if _under_plates(xf * pts[i], pad):
			var a := pts[i - 1]
			var b := pts[i]
			for _s in 8:  # (where it goes under: halved down to a pixel or so)
				var h := a.lerp(b, 0.5)
				if _under_plates(xf * h, pad):
					b = h
				else:
					a = h
			x = a
			last = i - 1
			break
	for i in range(1, last + 1):
		var k := float(i) / float(m)
		BeadArt.bead(c, pts[i], 8.0 * (1.0 - 0.3 * k) + 2.0, Color(PREVIEW_VOID, (1.0 - k * 0.6) * alpha))
	if m > 1:
		for flip: float in [1.0, -1.0]:  # (its two bars, the second over the first)
			var bar := Transform2D(0.0, Vector2(1.0, flip), 0.0, x)
			st.put(_line_shape(&"cross", _cross, 13.0), bar, Color(NIGHT_INK, 0.9 * alpha))
			st.put(_line_shape(&"cross", _cross, 7.0), bar, Color(PREVIEW_VOID, alpha))


## A leap that lands: the gold rope to its stone, and what the loop it would close wins. On its own layer, which
## rises (ROPE_RISE) while the leap keeps landing on the same stone and falls when it stops. (The recordings' fifth
## pass: a leap that lands for one tick of his run flashed its whole rope, ring and LOOP! for one picture, some six
## times a minute; a leap that misses for one tick blinked them off.)
func _draw_rope() -> void:
	if _rope_to < 0:
		return
	var c := _rope
	var w := world
	var ci := c.get_canvas_item()
	var st := Stamps.new()  # (its rings and arrowheads, over the ribbon and its beads)
	var col: Color = PREVIEW_GO if _shown.end == &"stone" else PREVIEW_SAME
	var pts: PackedVector2Array = _shown.points
	var n := pts.size()
	if n > 1:
		# a thick gold ribbon, beads flowing along it to where he lands (unlike the bead rings, unlike the threads)
		var ink := PackedColorArray()
		var gold := PackedColorArray()
		var along := PackedFloat32Array([0.0])
		for j in n:
			var a := _clearing(pts[j]) * (1.0 - 0.3 * float(j) / n)
			ink.append(Color(NIGHT_INK, 0.75 * a))
			gold.append(Color(col, a))
			if j > 0:
				along.append(along[j - 1] + pts[j].distance_to(pts[j - 1]))
		c.draw_polyline_colors(pts, ink, 22.0, true)
		c.draw_polyline_colors(pts, gold, 11.0, true)
		var total := along[n - 1]
		var d := fmod(_clock * 260.0, 70.0)
		var j := 1
		while d < total:
			while j < n - 1 and along[j] < d:
				j += 1
			var k := clampf((d - along[j - 1]) / maxf(along[j] - along[j - 1], 0.001), 0.0, 1.0)
			var p := pts[j - 1].lerp(pts[j], k)
			var a := _clearing(p)
			if a > 0.05:
				BeadArt.shiny(c, p, 8.0, Color(1.0, 0.98, 0.9, a))
			d += 70.0
	if _shown.end == &"stone":
		# the stone it lands on: a bold gold ring breathing round it, four arrowheads closing in on it
		var t := w.stones[int(_shown.stone)]
		var beat := 0.5 + 0.5 * sin(_clock * 7.0)
		var rr := t.r + 30.0 + 8.0 * beat
		# (a ring made at the middle of its breath, stamped a little smaller or larger)
		var ring := Transform2D(0.0, Vector2.ONE * (rr / (t.r + 34.0)), 0.0, t.at)
		st.put(_arc_shape(t.r + 34.0, 0.0, TAU, 72, 20.0), ring, Color(NIGHT_INK, 0.7))
		st.put(_arc_shape(t.r + 34.0, 0.0, TAU, 72, 11.0), ring, Color(PREVIEW_GO, 0.75 + 0.25 * beat))
		for j in 4:
			var a := TAU * j / 4.0 + _clock * 0.6
			var d := Vector2.from_angle(a)
			var tip := Transform2D(d, d.orthogonal(), t.at + d * (rr + 22.0 + 14.0 * (1.0 - beat)))
			st.put(_line_shape(&"arrow", _arrow, 18.0), tip, Color(NIGHT_INK, 0.8))
			st.put(_line_shape(&"arrow", _arrow, 9.0), tip, PREVIEW_GO)
	if n > 0:
		var pulse := 1.0 + 0.15 * sin(_clock * 10.0)
		var end := Transform2D(0.0, Vector2.ONE * pulse, 0.0, pts[n - 1])
		st.put(_arc_shape(26.0, 0.0, TAU, 32, 9.0), end, Color(NIGHT_INK, 0.6))
		st.put(_arc_shape(26.0, 0.0, TAU, 32, 5.0), end, col)
	if not _shown_promise.is_empty():
		_draw_promise(c, st)
	st.flush(ci)


## What the previewed loop would win: each star-bead it would net in a gold ring, each sleeping star it would wake in
## a gold glow, and over the stone LOOP! with the beads' count.
func _draw_promise(c: CanvasItem, st: Stamps) -> void:
	var w := world
	var beat := 0.5 + 0.5 * sin(_clock * 6.0)
	var grow := Vector2.ONE * ((24.0 + 3.0 * beat) / 25.5)
	for k: int in _shown_promise.beads:
		var here := Transform2D(0.0, grow, 0.0, w.beads[k])
		st.put(_arc_shape(25.5, 0.0, TAU, 24, 8.0), here, Color(NIGHT_INK, 0.7))
		st.put(_arc_shape(25.5, 0.0, TAU, 24, 4.0), here, Color(LOOP_FILL, 0.9))
	st.flush(c.get_canvas_item())  # (the rings under the stars' glows and the word)
	for k: int in _shown_promise.ancestors:
		BeadArt.glow(c, w.ancestors[k], 120.0 + 14.0 * beat, Color(1.0, 0.8, 0.35, 0.55))
	# (by where he lands, on the side facing him, kept on the screen: over the stone it ran off the top)
	var t := w.stones[int(_shown_promise.stone)]
	var pts: PackedVector2Array = _shown.points
	var out := (pts[pts.size() - 1] - t.at).normalized()
	var f: Font = Ui.font_slant
	var word := tr("W3_LOOP_HERE")
	var more := "  +%d" % _shown_promise.beads.size() if not _shown_promise.beads.is_empty() else ""
	var fs := int(56.0 * (1.0 + 0.06 * beat))
	var ww := f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var mw := f.get_string_size(more, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var mid := pts[pts.size() - 1] + out * 92.0
	var xf := c.get_global_transform_with_canvas()
	# (inside the phone's safe area: at the left edge the word sat under the camera island)
	var view := _label_room(xf)
	var half := (ww + mw) * 0.5 + 30.0
	mid.x = clampf(mid.x, view.position.x + half, view.end.x - half)
	# (below the HUD's dial and score: the top 200 units of the screen)
	var under_hud := (xf.affine_inverse() * Vector2(0.0, 200.0)).y + fs * 0.75
	mid.y = clampf(mid.y, maxf(view.position.y + 170.0, under_hud), view.end.y - 130.0)
	# (and off the HUD's sky dial: pushed to its right)
	var on := xf * Rect2(mid - Vector2((ww + mw) * 0.5, fs * 0.75), Vector2(ww + mw, fs * 1.2))
	if keep_clear.has_area() and on.intersects(keep_clear):
		mid.x += (keep_clear.end.x + 24.0 - on.position.x) / xf.get_scale().x
	var at := mid + Vector2(-(ww + mw) * 0.5, fs * 0.35)
	c.draw_string_outline(f, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 18, NIGHT_INK)
	c.draw_string(f, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, PREVIEW_GO)
	if more != "":
		c.draw_string_outline(f, at + Vector2(ww, 0), more, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 18, NIGHT_INK)
		c.draw_string(f, at + Vector2(ww, 0), more, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, PICKUP)


## Where a label drawn in the world may sit, in the world's units: the screen inside the phone's safe area (xf: from
## the world to the screen).
func _label_room(xf: Transform2D) -> Rect2:
	var ins := Device.insets() / xf.get_scale().x
	return (xf.affine_inverse() * get_viewport_rect()).grow_individual(-ins.x, -ins.y, -ins.z, -ins.w)


func _draw_ancestor(c: CanvasItem, st: Stamps, at: Vector2, awake: bool, age: float) -> void:
	var breath := 0.5 + 0.5 * sin(_clock * 1.6 + at.x * 0.01)
	if not awake:
		# asleep: a dim great star, breathing, a dotted ring round it asking to be woven round
		var rr := 58.0 + 6.0 * breath
		for k in 20:
			var a := TAU * k / 20.0 - _clock * 0.3
			BeadArt.dot(c, at + Vector2.from_angle(a) * rr, 3.0, Color(0.85, 0.75, 1.0, 0.35 + 0.25 * breath))
		_stamp_star(st, at, 34.0, 12.0, Color(NIGHT_INK, 0.8), 6.0, false)
		_stamp_star(st, at, 30.0, 10.0, Color(0.55, 0.45, 0.85, 0.95), 0.0, false)
		_stamp_star(st, at, 14.0, 6.0, Color(0.82, 0.74, 1.0, 0.6 + 0.3 * breath), 0.0, false)
		return
	var pop := 1.0 + 0.6 * exp(-age * 5.0)
	var popping := pop > 1.001  # (just woken, it swells and settles: its stars made on the spot meanwhile)
	if not popping:
		pop = 1.0
	for k in 12:
		var a := TAU * k / 12.0 + _clock * 0.25
		_ray(st, at, a, 40.0 * pop, (80.0 + 14.0 * breath) * pop, 47.0, 5.0, Color(1.0, 0.85, 0.45, 0.5))
	_stamp_star(st, at, 46.0 * pop, 15.0 * pop, NIGHT_INK, 6.0, popping)
	_stamp_star(st, at, 42.0 * pop, 13.0 * pop, Color("ffc94a"), 0.0, popping)
	_stamp_star(st, at, 22.0 * pop, 8.0 * pop, Color("fff6d8"), 0.0, popping)


## What the screen shows now, in `c`'s units, and 48 units more: what lies outside it is not drawn (_seen).
func _look(c: CanvasItem) -> void:
	_view = (c.get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()).grow(48.0)


## Whether a thing within `r` units of `at` shows on the screen.
func _seen(at: Vector2, r: float) -> bool:
	return at.x > _view.position.x - r and at.x < _view.end.x + r and at.y > _view.position.y - r \
			and at.y < _view.end.y + r


## A smoothed arc round the origin, as CanvasItem.draw_arc draws it, as a shape to stamp (made on first use).
func _arc_shape(r: float, a0: float, a1: float, count: int, width: float) -> Stamps.Shape:
	var key := [r, a0, a1, count, width]
	var s: Stamps.Shape = _shapes.get(key)
	if s == null:
		var t := Tris.new()
		t.arc(Vector2.ZERO, r, a0, a1, count, Color.WHITE, width)
		s = Stamps.of(t)
		_shapes[key] = s
	return s


## The fourteen dashes of the ring round a stone a landing would close a loop on, round the origin.
func _dashes_shape(r: float, width: float) -> Stamps.Shape:
	var key := [&"dashes", r, width]
	var s: Stamps.Shape = _shapes.get(key)
	if s == null:
		var t := Tris.new()
		for k in 14:
			var a0 := TAU * k / 14.0
			t.arc(Vector2.ZERO, r, a0, a0 + TAU / 14.0 * 0.55, 8, Color.WHITE, width)
		s = Stamps.of(t)
		_shapes[key] = s
	return s


## A smoothed line through `pts`, as CanvasItem.draw_polyline draws it, as a shape to stamp.
func _line_shape(what: StringName, pts: PackedVector2Array, width: float) -> Stamps.Shape:
	var key := [what, width]
	var s: Stamps.Shape = _shapes.get(key)
	if s == null:
		var t := Tris.new()
		t.line(pts, Color.WHITE, width)
		s = Stamps.of(t)
		_shapes[key] = s
	return s


## A ray out from `at` along angle `a`, from `r0` to `r1` units off it: a line `usual` units long, stamped stretched
## to its length (its width kept; its soft ends stretch with it, by a third of a unit at most).
func _ray(st: Stamps, at: Vector2, a: float, r0: float, r1: float, usual: float, width: float, col: Color) -> void:
	var key := [&"ray", usual, width]
	var s: Stamps.Shape = _shapes.get(key)
	if s == null:
		var t := Tris.new()
		t.line(PackedVector2Array([Vector2.ZERO, Vector2(usual, 0.0)]), Color.WHITE, width)
		s = Stamps.of(t)
		_shapes[key] = s
	var d := Vector2.from_angle(a)
	st.put(s, Transform2D(d * ((r1 - r0) / usual), d.orthogonal(), at + d * r0), col)


## A star of eight points round `at` (as _star draws it), stamped from a kept shape; `live`, it is changing size:
## made on the spot.
func _stamp_star(st: Stamps, at: Vector2, outer: float, inner: float, col: Color, grow: float, live: bool) -> void:
	var key := [&"star", outer, inner, grow]
	var s: Stamps.Shape = null if live else _shapes.get(key)
	if s == null:
		var rim := PackedVector2Array([Vector2.ZERO])
		for k in 17:
			var r := (outer + grow) if k % 2 == 0 else (inner + grow * 0.5)
			rim.append(Vector2.from_angle(TAU * k / 16.0 - PI / 2.0) * r)
		var white := PackedColorArray()
		white.resize(rim.size())
		white.fill(Color.WHITE)
		var t := Tris.new()
		t.fan(rim, white)
		s = Stamps.of(t)
		if not live:
			_shapes[key] = s
	st.put(s, Transform2D(0.0, at), col)


static func _star(c: CanvasItem, at: Vector2, outer: float, inner: float, points: int, col: Color, grow: float) -> void:
	var poly := PackedVector2Array()
	for k in points * 2:
		var r := (outer + grow) if k % 2 == 0 else (inner + grow * 0.5)
		poly.append(at + Vector2.from_angle(TAU * k / (points * 2) - PI / 2.0) * r)
	c.draw_colored_polygon(poly, col)


## Beads strung along a path, every `gap` units, `r` their outer radius: beadwork's colours in turn (a woven
## loop's with bronze between the gold).
func _draw_beads_along(c: CanvasItem, path: PackedVector2Array, gap: float, r: float, a: float, woven: bool) -> void:
	if path.size() < 2:
		return
	var left := 0.0
	var count := 0
	var x0 := _view.position.x - r
	var x1 := _view.end.x + r
	var y0 := _view.position.y - r
	var y1 := _view.end.y + r
	for i in range(1, path.size()):
		var p0 := path[i - 1]
		var p1 := path[i]
		var seg := p0.distance_to(p1)
		var t := left
		if maxf(p0.x, p1.x) < x0 or minf(p0.x, p1.x) > x1 or maxf(p0.y, p1.y) < y0 or minf(p0.y, p1.y) > y1:
			while t < seg:  # (off the screen: its beads counted, the pattern goes on, none drawn)
				count += 1
				t += gap
			left = t - seg
			continue
		while t < seg:
			var p := p0.lerp(p1, t / seg)
			var tone: Color = (THREAD if count % 3 != 2 else BRONZE) if woven else _thread[count % 3]
			var clear := _clearing(p)
			if clear > 0.02:
				BeadArt.bead(c, p, r, Color(tone, a * clear))
			count += 1
			t += gap
		left = t - seg


## 0 at his middle .. 1 from CLEAR units off it: how much of a thread's bead shows there (his body kept clear).
## Whether a point on the screen (viewport units) lies under one of the HUD's top plates, grown by `pad`.
func _under_plates(q: Vector2, pad: float) -> bool:
	for r: Rect2 in keep_plates:
		if r.grow(pad).has_point(q):
			return true
	return keep_disc.z > 0.0 and q.distance_to(Vector2(keep_disc.x, keep_disc.y)) < keep_disc.z + pad


func _clearing(p: Vector2) -> float:
	var d := p.distance_squared_to(_clear_at)
	if d >= CLEAR * CLEAR:
		return 1.0
	return smoothstep(CLEAR * 0.5, CLEAR, sqrt(d))


## World 3's stones (grass, beads, moonstone...: stones.json), loaded on first use (see STONES_PATH).
static func stones_tex() -> Texture2D:
	return load(STONES_PATH)


## World 3's star-eaters (beasts.json), loaded on first use.
static func beasts_tex() -> Texture2D:
	return load(BEASTS_PATH)
