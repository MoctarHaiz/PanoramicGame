extends Screen
## World 3, the Star Weave: the rules (OrbitWorld), their picture (OrbitView), its HUD (OrbitHud), the sky behind,
## the controls, pause and its own end: the night's star chart (OrbitEnd).
##
## Controls: swipe up to LEAP (where he is on his stone is where he goes: watch the dotted path), tap to throw the
## chakram, swipe left or right to run that way, swipe down in the air to DIVE back to the nearest stone. Keys: up or
## W, space, left and right, down or S, P or Esc.
## The camera is not turned: it frames the stone he is on, where a leap now would take him (or, in the air, the stone
## pulling him and the next), easing between them, closer on a small sky (CAM_ZOOM).

## Fetched in enter() (GameArt has it ready while this world is chosen): a preload here kept this 5.5 MB picture
## alive all session, in every world, once the world had been played (the script stays loaded).
const SKY := "res://assets/art/world3/sky.png"
const SKY_DRIFT := 0.05  ## the sky moves this share of the camera's moves
const CAM_ZOOM := Vector2(0.55, 1.0)  ## the camera's zoom at its widest and its closest (1: 640 units tall)
const CAM_MARGIN := 120.0  ## units kept round what it frames
const CAM_EASE := 3.2  ## 1/s
const ZOOM_EASE := 2.0
## (pacing, 2026-11-22) 1/s: what it frames is eased first (then the camera eases to that): running round a stone, where
## a leap would take him changed every tick (stone 5, 4, 7, none, 6 ...) and the camera's pace and zoom with it, a pulse
## of up to 25 px a frame and back
const AIM_EASE := 10.0
const KEEP_IN := 0.62  ## his body stays within this share of the way from the frame's middle to its edges
const HAIR := 200.0  ## his feet to the top of his hair (drawn OrbitHero.SIZE big): all of him stays in the frame ...
const EDGE := 24.0  ## ... this far in from its sides ...
const EDGE_FOOT := 92.0  ## ... over its foot (a gap over the coach's line there, which steps aside if he nears) ...
const FOOT_EASE := 6.0  ## how fast that foot room grows to a goal's banner and back (1/s)
const HUD_BAND := 140.0  ## ... and under the HUD's top plates (the sky dial's foot, or this before it is drawn)
const START_TOP := 126.0  ## the start card's plate's top under the safe area's: under the score's disc and the pause's
const START_PAD := 26.0  ## its sides' padding
const END_WIN := 2.4  ## seconds of his cheer on the Sun Gate before the chart
const END_LOSE := 1.6
const TWINKLES := 70

var world: OrbitWorld
var view: OrbitView
var hud: OrbitHud
var autopilot: Object  ## plays instead of the player (captures, tests): any object with act(world, screen)
var phase := &"ready"
var _reader := TouchReader.new()
var _sky := TextureRect.new()
var _twinkle := Control.new()
var _stage := Node2D.new()
var _clip := Control.new()
var _overlay: Control
var _start_card: Control
var _acc := 0.0
var _clock := 0.0
var _end_time := 0.0
var _paused := false
var _countdown := 0.0  # after Resume: seconds before the world moves again (ResumeCount)
var _count_id := 0  # which Resume the countdown's numbers belong to
var _cam := Vector2.ZERO
var _zoom := 0.6
var _aim := Vector3.ZERO  # (pacing) what the camera goes to, eased (AIM_EASE): its middle (x, y) and zoom (z)
var _foot_room := EDGE_FOOT  # (EDGE_FOOT, or over a goal's banner while one shows)
var _cam_placed := false
var _shake := 0.0
var _seeds: PackedVector3Array = []
var _results := false


func enter(data: Dictionary) -> void:
	world = data.get("world", null)
	if not world:
		world = OrbitWorld.load_level(Worlds.level_path())
	GameArt.trim_soon(get_tree())  # (what this world never draws leaves memory once the screen left is gone)
	_sky.texture = GameArt.fetch(SKY)
	_sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sky.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky.modulate = Color(0.8, 0.8, 0.86)  # (a step darker: the threads, stones and star-eaters read over it)
	add_child(_sky)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for k in TWINKLES:
		_seeds.append(Vector3(rng.randf(), rng.randf(), rng.randf()))
	_twinkle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_twinkle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_twinkle.draw.connect(_draw_twinkles)
	_twinkle.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_twinkle)
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_clip)
	_clip.add_child(_stage)
	view = OrbitView.new()
	_stage.add_child(view)
	view.string_base = Save.string_3
	view.setup(world)
	hud = OrbitHud.new()
	hud.z_index = 11  # over the world's effects (view.fx, z 10: a woven loop's ring washed over "Woven!" and the dial, polish round 38), under the cards (20)
	add_child(hud)
	hud.string_base = Save.string_3
	hud.setup(world)
	hud.pause_pressed.connect(pause_game)
	world.leapt.connect(func() -> void:
		view.hero.leapt()
		Audio.play_sfx(&"jump"))
	world.landed.connect(_on_landed)
	world.thrown.connect(func() -> void:
		view.hero.threw()
		Audio.play_sfx(&"throw"))
	world.bead_taken.connect(_on_bead)
	world.beast_hit.connect(_on_beast_hit)
	world.wove.connect(_on_wove)
	world.hurt.connect(_on_hurt)
	world.lost.connect(_on_lost)
	world.respawned.connect(func() -> void:
		Audio.play_sfx(&"spring")
		Fx.ring(view.fx, world.feet + world.up * 60.0, 20.0, 160.0, 0.5, Color(1.0, 0.86, 0.5, 0.9), 8.0))
	world.shrugged.connect(func(i: int) -> void:
		Audio.play_sfx(&"bump")
		Fx.dust(view.fx, world.stones[i].at + Vector2.from_angle(world.ang) * world.stones[i].r, 10, 200.0, 0.0, 1.2))
	world.dived.connect(func() -> void: Audio.play_sfx(&"dive"))
	world.won.connect(_on_won)
	world.died.connect(func() -> void:
		phase = &"dead"
		_end_time = 0.0
		Audio.play_sfx(&"death")
		Haptics.death())
	_start_card = _make_start_card()
	_start_card.z_index = 20
	add_child(_start_card)
	resized.connect(_layout)
	_layout()
	Audio.play_music(&"game")
	# (the owner's iPhone, 2026-11-22: the menu's ad banner stayed up over this world, and its strip along the bottom
	# took the taps meant for the end card's home button) no banner in this world: its play and its cards use the
	# whole screen. The menu shows it again.
	Services.ads.show_banner(false)


func _layout() -> void:
	_reader.swipe_min = 30.0
	var v := get_viewport_rect().size
	_sky.size = v * 1.12


# --- the clock -------------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_clock += delta
	if autopilot and phase == &"ready":
		_start()
	_countdown = maxf(_countdown - delta, 0.0)
	if not _paused and _countdown <= 0.0:
		if phase == &"play":
			if autopilot:
				autopilot.call(&"act", world, self)
			_acc += delta
			var n := 0
			while _acc >= OrbitWorld.TICK and n < 6:
				world.step()
				_acc -= OrbitWorld.TICK
				n += 1
			view.alpha = clampf(_acc / OrbitWorld.TICK, 0.0, 1.0)
		elif phase == &"won" or phase == &"dead":
			_end_time += delta
			view.alpha = 1.0
			if not _results and _end_time > (END_WIN if phase == &"won" else END_LOSE):
				_show_end()
		view.phase = phase
		view.update(delta)
	_place_camera(delta)
	_twinkle.queue_redraw()


func _place_camera(delta: float) -> void:
	var w := world
	var v := get_viewport_rect().size
	var feet := w.prev_feet.lerp(w.feet, view.alpha)
	var box := Rect2(feet, Vector2.ZERO)
	if w.in_air():
		var near := _nearest(feet, -1)
		if near >= 0:
			var s := w.stones[near]
			box = box.expand(s.at - Vector2.ONE * s.r).expand(s.at + Vector2.ONE * s.r)
		box = box.expand(feet + w.vel * 0.35)
	else:
		var s := w.stones[w.stone]
		box = box.expand(s.at - Vector2.ONE * (s.r + 90.0)).expand(s.at + Vector2.ONE * (s.r + 90.0))
		var p := view._preview
		if not p.is_empty() and p.end == &"stone":
			var t := w.stones[int(p.stone)]
			box = box.expand(t.at - Vector2.ONE * t.r).expand(t.at + Vector2.ONE * t.r)
		else:
			var next := _nearest(s.at + Vector2(s.r + 400.0, 0.0), w.stone)
			if next >= 0:
				var t := w.stones[next]
				box = box.expand(t.at - Vector2.ONE * t.r * 0.6).expand(t.at + Vector2.ONE * t.r * 0.6)
	box = box.grow(CAM_MARGIN)
	var units := v / 640.0  # px a unit at zoom 1 (the screen is 640 units tall)
	var fit := minf(v.x / (box.size.x * units.y), v.y / (box.size.y * units.y))
	var want_zoom := clampf(fit, CAM_ZOOM.x, CAM_ZOOM.y)
	if phase == &"won":
		want_zoom = CAM_ZOOM.y
		box = Rect2(feet - Vector2(0, 60), Vector2.ZERO)
	var want := box.get_center()
	if phase == &"ready":
		want += Vector2(300.0, 40.0)  # the home stone on the left, the start card's words on the right
	if not _cam_placed:
		_cam = want
		_zoom = want_zoom
		_aim = Vector3(want.x, want.y, want_zoom)
		_cam_placed = true
	_aim = _aim.lerp(Vector3(want.x, want.y, want_zoom), 1.0 - exp(-delta * AIM_EASE))
	_cam = _cam.lerp(Vector2(_aim.x, _aim.y), 1.0 - exp(-delta * CAM_EASE))
	_zoom = lerpf(_zoom, _aim.z, 1.0 - exp(-delta * ZOOM_EASE))
	# he never leaves the frame: his feet kept KEEP_IN of the way from the middle to each edge (his body over them)
	var half := v / (2.0 * _zoom * v.y / 640.0)
	var body := feet + w.up * 60.0
	_cam = _cam.clamp(body - half * KEEP_IN, body + half * KEEP_IN)
	var k := _zoom * v.y / 640.0
	var hair := feet + Vector2.UP.rotated(view.hero.rotation) * HAIR
	# (the polish pass, round 30: a goal's banner at the foot of the screen lay over him when he was low in the frame:
	# while one shows, his feet are kept over it, the frame easing up to it)
	_foot_room = lerpf(_foot_room, maxf(EDGE_FOOT, hud.banner_room()), 1.0 - exp(-delta * FOOT_EASE))
	_cam = _keep_whole(_cam, feet, hair, v, k)
	_shake = maxf(_shake - delta * 2.5, 0.0)
	var jolt := Vector2(sin(_clock * 53.0), cos(_clock * 47.0)) * 18.0 * _shake * _shake * Prefs.shake()
	_stage.scale = Vector2(k, k)
	_stage.position = v * 0.5 - _cam * k + jolt
	hud.hero_y = (_stage.position.y + (feet.y + w.up.y * 60.0) * k) / v.y
	hud.hero_at = _stage.position + (feet + w.up * 60.0) * k
	hud.hero_hair = _stage.position + hair * k
	hud.hero_feet = _stage.position + feet * k
	hud.stage_at = _stage.position
	hud.stage_k = k
	view.keep_clear = hud.dial_rect
	view.keep_off = hud.pop_rect
	view.keep_plates = hud.plates
	view.keep_disc = hud.dial_disc
	_sky.position = -(v * 0.06) - Vector2(fposmod(_cam.x * SKY_DRIFT * k, v.x * 0.06), _cam.y * SKY_DRIFT * k * 0.3).clamp(Vector2.ZERO, v * 0.06)


## The camera's middle moved the least that keeps his feet and the top of his hair inside the frame: EDGE in from the
## sides, EDGE_FOOT over the bottom, under the HUD's top plates (the sky dial's foot, HUD_BAND at least).
## (The tour: under a stone his hair met the frame's bottom; on top of one, its top.)
func _keep_whole(cam: Vector2, feet: Vector2, hair: Vector2, v: Vector2, k: float) -> Vector2:
	var top := maxf(hud.dial_rect.end.y, HUD_BAND) + EDGE * 0.5  # (the screen's units: 640 tall, as the HUD's)
	var lo := Vector2(-INF, -INF)
	var hi := Vector2(INF, INF)
	for q: Vector2 in [feet, hair]:
		lo = lo.max(q - Vector2(v.x * 0.5 - EDGE, v.y * 0.5 - _foot_room) / k)
		hi = hi.min(q + Vector2(v.x * 0.5 - EDGE, v.y * 0.5 - top) / k)
	return Vector2(cam.x if lo.x > hi.x else clampf(cam.x, lo.x, hi.x),
			(lo.y + hi.y) * 0.5 if lo.y > hi.y else clampf(cam.y, lo.y, hi.y))


func _nearest(p: Vector2, skip: int) -> int:
	var best := -1
	var near := INF
	for i in world.stones.size():
		if i == skip:
			continue
		var d := p.distance_to(world.stones[i].at) - world.stones[i].r
		if d < near:
			near = d
			best = i
	return best


func _draw_twinkles() -> void:
	var v := get_viewport_rect().size
	var crosses: Array[Vector3] = []
	for k in _seeds.size():
		var s := _seeds[k]
		var p := Vector2(fposmod(s.x * v.x * 1.3 - _cam.x * 0.08, v.x * 1.3) - v.x * 0.15, fposmod(s.y * v.y - _cam.y * 0.05, v.y))
		var tw := 0.5 + 0.5 * sin(_clock * (1.2 + s.z * 2.0) + k)
		var r := 1.2 + 2.6 * s.z * tw
		BeadArt.dot(_twinkle, p, r, Color(1.0, 0.95, 0.85, 0.35 + 0.5 * tw))
		if s.z > 0.8:
			crosses.append(Vector3(p.x, p.y, tw))
	for q in crosses:  # (after every dot: the dots batch)
		var p := Vector2(q.x, q.y)
		var r := 1.2 + 2.6 * q.z
		_twinkle.draw_line(p - Vector2(r * 3.0, 0), p + Vector2(r * 3.0, 0), Color(1, 0.9, 0.7, 0.4 * q.z), 1.5)
		_twinkle.draw_line(p - Vector2(0, r * 3.0), p + Vector2(0, r * 3.0), Color(1, 0.9, 0.7, 0.4 * q.z), 1.5)


# --- the controls ----------------------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if _paused or _results:
		return
	if phase == &"won" or phase == &"dead":
		var tap := event as InputEventScreenTouch
		if tap and tap.pressed:
			_show_end()
		return
	if _countdown > 0.0:  # (the count after Resume: no move yet; the pause's button still answers)
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if hud.pause_hit(touch.position):
				return
			if phase == &"ready":
				_start()
			_reader.press(touch.index, touch.position, _clock)
		elif _reader.is_down(touch.index):
			_move(_reader.release(touch.index, touch.position, _clock))
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		_move(_reader.drag(drag.index, drag.position, _clock))


func _move(action: StringName) -> void:
	match action:
		&"throw":
			world.throw()
		&"jump":
			world.leap()
		&"down":
			world.dive()
		&"left":
			world.turn(Vector2.LEFT)
		&"right":
			world.turn(Vector2.RIGHT)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not key or not key.pressed or key.echo:
		return
	if _paused:
		if key.keycode in [KEY_P, KEY_ESCAPE]:
			resume_game()
		return
	if phase == &"won" or phase == &"dead":
		_show_end()
		return
	if _countdown > 0.0 and key.keycode not in [KEY_P, KEY_ESCAPE]:
		return
	if phase == &"ready":
		_start()
	match key.keycode:
		KEY_UP, KEY_W:
			world.leap()
		KEY_DOWN, KEY_S:
			world.dive()
		KEY_LEFT, KEY_A:
			world.turn(Vector2.LEFT)
		KEY_RIGHT, KEY_D:
			world.turn(Vector2.RIGHT)
		KEY_SPACE, KEY_X, KEY_J:
			world.throw()
		KEY_P, KEY_ESCAPE:
			pause_game()


func _start() -> void:
	if phase != &"ready":
		return
	phase = &"play"
	world.start()
	if _start_card:
		var card := _start_card
		_start_card = null
		# (the polish pass, round 21: as it faded, its hand still followed him into his first leap and the whole card
		# shrank and slid up under him: it fades where it stood)
		card.set_meta(&"fading", true)
		# (round 50: it faded out over 0.2 s, a see-through card over his first leap: it slides off the right edge
		# whole, starting fast, as world 4's)
		var away := card.size.x - float(card.get_meta(&"left", 0.0)) + 40.0
		var t := card.create_tween()
		t.tween_property(card, "position:x", away, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.tween_callback(card.queue_free)


## Before the first touch: the world's name and its three moves, drawn as it draws (not the other worlds' card).
func _make_start_card() -> Control:
	var card := Control.new()
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# TAP TO START: the gold-beaded pill (a tap anywhere starts; it only shows where)
	var go := StarButton.make(tr("TAP_TO_START"), "play-fill", Vector2(440, 96), true)
	go.mouse_filter = Control.MOUSE_FILTER_IGNORE
	go.idle(0.05)
	var go_box := Control.new()  # (scaled down whole on a narrow screen: the pill's pulse sets its own scale)
	go_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	go_box.add_child(go)
	card.add_child(go_box)
	# a hand showing the swipe: up from his feet, again and again
	var hand := Ui.bold_icon("hand-pointing-fill", 78, Color("fff1d6"), OrbitHud.INK)
	hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(hand)
	# how to play: three little pictures played in turn (not two lines of words)
	var demo := WeaveDemo.new()
	card.add_child(demo)
	var clock := [0.0]
	var goals := WeaverGoals.set_for(Save.goals_rank_3)
	var mask := Save.goals_mask_3
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(OrbitHud.INK, 0.88)
	plate.set_corner_radius_all(30)
	plate.border_color = Color(0.5, 0.42, 0.85, 0.95)
	plate.set_border_width_all(3)
	card.draw.connect(func() -> void:
		var v := card.get_rect().size
		var swipe := fmod(clock[0], 1.3) / 1.3
		var at: Vector2 = card.get_meta(&"at") if card.has_meta(&"at") else view.hero.get_global_transform_with_canvas().origin
		if card.has_meta(&"fading") and not card.has_meta(&"at"):
			card.set_meta(&"at", at)  # (where he stood as it began to fade)
		hand.visible = not card.has_meta(&"fading")  # (round 50: the card slides away; the hand, left alone mid-screen, goes at once)
		var lift := smoothstep(0.15, 0.7, swipe)
		hand.position = at + Vector2(118.0, 30.0 - 170.0 * lift)  # beside him, never over his face
		hand.modulate.a = smoothstep(0.0, 0.12, swipe) * (1.0 - smoothstep(0.75, 0.95, swipe))
		if lift > 0.05 and lift < 0.99:
			var tip := hand.position + Vector2(hand.size.x * 0.42, 6.0)
			card.draw_line(tip, tip + Vector2(0, 150.0 * lift), Color(1.0, 0.9, 0.6, 0.35 * hand.modulate.a), 10.0, true)
		var f: Font = Ui.font_slant
		# (the recordings' review, 2026-11-20: the name stood against the score's disc and the pictures, the button
		# and the goals lay bare over the stones behind, on a soft dark pool: they stand on one plate, the pause's own,
		# under the HUD, between the hand by him and the edge; each part fitted to it on a narrow screen, an iPad)
		var lo := hand.position.x + hand.size.x + 6.0
		var hi := v.x - 24.0
		var pw := minf(demo.size.x + START_PAD * 2.0, hi - lo)
		var cx := clampf(v.x * 0.665, lo + pw * 0.5, hi - pw * 0.5)
		var inner := pw - START_PAD * 2.0
		var fit := minf(1.0, inner / demo.size.x)
		var gk := minf(1.0, inner / go.size.x)
		var top := Device.insets().y + START_TOP
		var y := top + 58.0
		var foot := y + 12.0 + demo.size.y * fit + 8.0 + go.size.y * gk + 30.0 + 3.0 * 30.0 + 16.0
		card.set_meta(&"left", minf(cx - pw * 0.5, hand.position.x))  # (its leftmost: how far it slides to be gone)
		card.draw_style_box(plate, Rect2(cx - pw * 0.5, top, pw, foot - top))
		var title := tr("WORLD_STARS").to_upper()
		var ts := 48
		var tw := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, ts).x
		if tw > inner:
			ts = floori(ts * inner / tw)
			tw = f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, ts).x
		card.draw_string_outline(f, Vector2(cx - tw * 0.5, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, ts, 14, OrbitHud.INK)
		card.draw_string(f, Vector2(cx - tw * 0.5, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, ts, Color("ffd36b"))
		# the pictures
		demo.scale = Vector2.ONE * fit
		demo.position = Vector2(cx - demo.size.x * fit * 0.5, y + 12.0)
		y += 12.0 + demo.size.y * fit + 8.0
		go_box.scale = Vector2.ONE * gk
		go_box.position = Vector2(cx - go.size.x * gk * 0.5, y)
		# the weaver's rank and its three goals (a met one ticked)
		y += go.size.y * gk + 30.0
		var head := tr("W3_RANK").format([Save.goals_rank_3 + 1]).to_upper()
		var hw := f.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
		var hx := cx - (hw + 84.0) * 0.5
		card.draw_string_outline(f, Vector2(hx, y), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, 12, OrbitHud.INK)
		card.draw_string(f, Vector2(hx, y), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color("ffd36b"))
		for k in 3:
			var b := Vector2(hx + hw + 24.0 + k * 26.0, y - 10.0)
			if mask & (1 << k):
				BeadArt.shiny(card, b, 10.0, Color("5ff0e4"))
			else:
				BeadArt.bead(card, b, 10.0, Color(0.32, 0.28, 0.5))
		var widest := 0.0
		for g: Array in goals:
			widest = maxf(widest, Ui.font_strong.get_string_size(WeaverGoals.text(g), HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x)
		var gx := cx - (widest + 40.0) * 0.5
		for k in 3:
			y += 30.0
			WeaverGoals.draw_row(card, Vector2(gx, y), WeaverGoals.text(goals[k]), mask & (1 << k) != 0, 26))
	card.set_process(true)
	var t := Timer.new()
	t.wait_time = 1.0 / 30.0
	t.autostart = true
	t.timeout.connect(func() -> void:
		clock[0] += t.wait_time
		card.queue_redraw())
	card.add_child(t)
	return card


# --- what happens ----------------------------------------------------------------------------------------------------

func _on_landed(i: int, again: bool) -> void:
	Audio.play_sfx(&"land", 1.0 if again else 1.15, 0.8)
	Haptics.land()
	view.hero.landed()
	var s := world.stones[i]
	Fx.dust(view.fx, world.feet, 8, 140.0, 0.0, 1.0)
	if s.kind == &"drum":
		Fx.ring(view.fx, s.at, s.r, s.r + 60.0, 0.3, Color(1.0, 0.8, 0.45, 0.7), 6.0)


func _on_bead(at: Vector2, chain: int) -> void:
	Audio.play_tuned(&"bob", mini(chain, 7))
	Haptics.pickup()
	Fx.glow(view.fx, at, Color(1.0, 0.9, 0.6, 0.8), 0.15, 0.5, 0.25)


func _on_beast_hit(at: Vector2, by_weave: bool) -> void:
	if by_weave:
		Fx.glow(view.fx, at, Color(0.6, 0.95, 1.0, 0.9), 0.2, 0.9, 0.4)
		Fx.ring(view.fx, at, 10.0, 120.0, 0.4, Color(0.5, 0.95, 1.0, 0.9), 8.0)
	else:
		Audio.play_sfx(&"knock_out")
		Haptics.knock()
		Fx.knock_out(view.fx, at + (at - world.stones[_nearest(at, -1)].at).normalized() * 30.0, at)
		_shake = maxf(_shake, 0.5)


func _on_wove(loop: PackedVector2Array, n: int, _gain: int, woke: Array) -> void:
	Audio.play_sfx(&"streak")
	if world.streak >= 2:  # a loop in a row, before the fuse burnt out: a chime a step higher each time
		Audio.play_tuned(&"star", world.streak - 2)
	Haptics.success()
	_shake = maxf(_shake, 0.35)
	var mid := Vector2.ZERO
	for p in loop:
		mid += p
	mid /= maxf(loop.size(), 1)
	Fx.ring(view.fx, mid, 40.0, 420.0 + 60.0 * n, 0.7, Color(1.0, 0.85, 0.45, 0.9), 14.0)
	for k: int in woke:
		var at := world.ancestors[k]
		Fx.glow(view.fx, at, Color(1.0, 0.9, 0.55, 1.0), 0.4, 3.0, 0.9)
		Fx.rays(view.fx, at, Color(1.0, 0.85, 0.45, 0.9), 14, 260.0, 1.1)
		Audio.play_tuned(&"star", 2)


func _on_hurt(lights: int) -> void:
	Audio.play_sfx(&"hurt")
	Audio.play_sfx(&"heart_break")
	Haptics.hurt()
	view.hero.hurt()
	_shake = maxf(_shake, 0.7)
	if lights == 1:
		Audio.play_sfx(&"last_heart")


func _on_lost(lights: int) -> void:
	Audio.play_sfx(&"fell")
	Audio.play_sfx(&"heart_break")
	Haptics.fall()
	_shake = maxf(_shake, 0.4)
	if lights == 1:
		Audio.play_sfx(&"last_heart")


func _on_won() -> void:
	phase = &"won"
	_end_time = 0.0
	Audio.play_sfx(&"door")
	Haptics.success()
	var g := world.stones[world.gate]
	Fx.rays(view.fx, g.at, Color(1.0, 0.85, 0.45, 0.9), 18, 420.0, 1.6)
	Fx.ring(view.fx, g.at, g.r, g.r + 500.0, 1.0, Color(1.0, 0.85, 0.45, 0.9), 16.0)


func _notification(what: int) -> void:
	# (as world 1's screen: not on a desktop debug run, the captures' window losing focus froze the bot's run)
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT] \
			and phase == &"play" and (not Config.is_debug or Config.is_mobile):
		pause_game.call_deferred()


# --- pause and the end -----------------------------------------------------------------------------------------------

func pause_game() -> void:
	if _paused or phase != &"play":
		return
	_paused = true
	Audio.play_sfx(&"panel_open")
	_overlay = OrbitPause.open(self, resume_game, _go_home, hud.goal_mask)
	_overlay.z_index = 20
	hud.visible = false


func resume_game() -> void:
	if not _paused:
		return
	_paused = false
	Audio.play_sfx(&"panel_close")
	if is_instance_valid(_overlay):
		_overlay.queue_free()
	_overlay = null
	hud.visible = true
	_acc = 0.0
	_count_id += 1
	var id := _count_id
	_countdown = ResumeCount.run(self, 0.1, 21, func() -> bool: return not _paused and id == _count_id,
			OrbitHud.INK, OrbitHud.GOLD, Color("05030c"), func() -> Rect2:
				var tall := maxf(hud.hero_hair.distance_to(hud.hero_feet), 40.0)  # (the count keeps off him)
				return Rect2((hud.hero_hair + hud.hero_feet) / 2 - Vector2(tall, tall) / 2, Vector2(tall, tall)))


func _show_end() -> void:
	if _results:
		return
	_results = true
	hud.leave()
	var news := Save.record_stars_run(world)
	var end := OrbitEnd.open(self, world, news, _go_home, func() -> void: Nav.go(&"orbit"))
	end.world_hero = view.hero
	_overlay = end
	_overlay.z_index = 20


func _go_home() -> void:
	Nav.go(&"menu")


func back() -> void:
	if _results:
		_go_home()
	elif _paused:
		resume_game()
	else:
		pause_game()
