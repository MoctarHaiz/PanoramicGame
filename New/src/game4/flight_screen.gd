extends Screen
## World 4, Sky Pilot: the rules (FlightWorld), their picture (FlightView), its cockpit HUD (FlightHud), the sky
## behind, the controls, pause (FlightPause) and its own end: the pilot's logbook (FlightEnd).
##
## One control: HOLD (a finger anywhere, space or up) to pull the nose up, LET GO to ease it down. On a runway a press
## takes off; a stuck gear is shaken down by taps. P or Esc pauses.
## The camera runs with him, him a third of the way in from the left (what comes is on the right), the land kept in
## the frame's lower part while he is low, closer on the way in and on the runway.

## Fetched in enter() (GameArt has it ready while this world is chosen): a preload here kept this 5.5 MB picture
## alive all session, in every world, once the world had been played (the script stays loaded).
const SKY := "res://assets/art/world4/sky.png"
const CAM_EASE := 5.0  ## 1/s
const ZOOM_EASE := 1.6
const FRAME_H := 860.0  ## units the screen is tall in the air ...
const FRAME_H_IN := 760.0  ## ... on the way in, low
const FRAME_H_ROLL := 700.0  ## ... on a runway
const FRAME_H_FOLK := 1350.0  ## ... at most, to show villagers far under him
const FOLK_NEAR := 1500.0  ## villagers this far ahead of him are framed
const FOLK_HIGH := 0.27  ## him this share of the way down then (not 0.3; his target ring clear of the route bar)
const FOLK_FEET := 40.0  ## the frame's foot this far under their feet
const BOB_CLEAR := 0.14  ## the share of the screen's height the HUD's top plates take: Red Bobs ahead kept under it ...
const BOB_PAD := 44.0  ## ... their middles this far under it (him at most 65% of the way down, the land in the frame) ...
const FRAME_H_BOBS := 1050.0  ## ... the frame this tall at most for them
const AHEAD := 0.24  ## of the frame's width: how far ahead of him its middle is
const END_WIN := 2.2
## (the recordings' review, 2026-11-20: at the end of the chute's way down the picture cut in one frame from the crash
## to the runway, and at a go-around from past home to far before it) The world's picture darkens over BLINK_IN
## before the cut and clears over BLINK_OUT after it, under the HUD: a blink, not a jump.
const BLINK_IN := 0.22
const BLINK_OUT := 0.34
const END_LOSE := 1.4

var world: FlightWorld
var view: FlightView
var hud: FlightHud
var autopilot: Object  ## plays instead of the player (captures, tests): any object with act(world, screen)
var phase := &"ready"
var _sky := TextureRect.new()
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
var _height := FRAME_H
var _cam_placed := false
var _shake := 0.0
var _results := false
var _touches := {}
var _blink := ColorRect.new()  # the dark over the world's picture at a cut (BLINK_IN)
var _blink_out := 0.0  # seconds of it left after the cut


func enter(data: Dictionary) -> void:
	world = data.get("world", null)
	if not world:
		world = FlightWorld.load_level(Worlds.level_path())
	GameArt.trim_soon(get_tree())  # (what this world never draws leaves memory once the screen left is gone)
	_sky.texture = GameArt.fetch(SKY)
	_sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sky.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sky)
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_clip)
	_clip.add_child(_stage)
	view = FlightView.new()
	_stage.add_child(view)
	view.setup(world)
	_blink.color = Color(FlightHud.INK, 0.0)
	_blink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blink.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_blink)
	hud = FlightHud.new()
	add_child(hud)
	hud.setup(world, view)
	world.took_off.connect(func() -> void:
		Audio.play_sfx(&"leap")
		view.touchdown(world.pos + Vector2(0, FlightWorld.WHEELS), false))
	world.gear_moved.connect(func(_down: bool) -> void: Audio.play_sfx(&"tick", 0.6, 0.6))
	world.touched.connect(_on_touched)
	world.bounced.connect(func() -> void:
		Audio.play_sfx(&"bump")
		_shake = maxf(_shake, 0.4))
	world.crashed.connect(_on_crashed)
	world.respawned.connect(func() -> void:
		Audio.play_sfx(&"spring")
		_blink_out = BLINK_OUT
		_cam_placed = false)
	world.bob_taken.connect(func(at: Vector2, chain: int) -> void:
		Audio.play_tuned(&"bob", mini(chain, 7))
		Haptics.pickup()
		Fx.glow(view.fx, at, Color(1.0, 0.5, 0.4, 0.8), 0.15, 0.6, 0.25)
		hud.pop_bob(at + Vector2(0, -40), FlightWorld.BOB_PAY, Color("ff8a6a")))
	world.near_miss.connect(func(at: Vector2, points: int) -> void:
		Audio.play_sfx(&"ghost_push")
		_shake = maxf(_shake, 0.35)
		hud.pop_him(tr("W4_NEAR").format([points]), Color("ffb02e"), 40))
	world.low_pass.connect(func(_i: int, points: int) -> void:
		Audio.play_sfx(&"star")
		hud.pop_him(tr("W4_LOW_PASS").format([points]), Color("7fe07a"), 40))
	world.fire_started.connect(func(_why: StringName) -> void:
		Audio.play_sfx(&"flare")
		Haptics.hurt()
		_shake = maxf(_shake, 0.5))
	world.fire_out.connect(func(points: int) -> void:
		Audio.play_sfx(&"splash")
		hud.pop_him(tr("W4_FIRE_OUT").format([points]), Color("7fe07a"), 40))
	world.problem.connect(func(_k: StringName) -> void:
		Audio.play_sfx(&"ghost_near")
		Haptics.hurt())
	world.gear_freed.connect(func(points: int) -> void:
		Audio.play_sfx(&"door")
		hud.pop_him(tr("W4_GEAR_FREE").format([points]), Color("7fe07a"), 40))
	world.fuel_out.connect(func() -> void: Audio.play_sfx(&"fell"))
	world.aimed.connect(func(s: FlightWorld.Shooter) -> void:
		if absf(s.at.x - _cam.x) < 2400.0:
			Audio.play_sfx(&"blink", 0.7))
	world.shot_fired.connect(func(s: FlightWorld.Shooter) -> void:
		view.muzzle(s)
		Audio.play_sfx(&"throw" if s.kind == &"granny" else &"musket"))
	world.shot_hit.connect(func(at: Vector2) -> void:
		view.holed(at)
		Audio.play_sfx(&"hull_hit")
		Haptics.hurt()
		hud.flash()
		hud.pop(tr("W4_HIT_POP"), view.plane_at() + Vector2(0, 210), Color("ff4a3a"), 46)  # (under him: the bobs' +10 rise above)
		_shake = maxf(_shake, 0.6))
	world.dodged.connect(func(_at: Vector2, points: int) -> void:
		Audio.play_sfx(&"ghost_push", 0.7)
		hud.pop_him(tr("W4_DODGED").format([points]), Color("ffb02e"), 36))
	world.traffic.connect(func(_j: FlightWorld.Jet, _climb: bool) -> void: Audio.play_sfx(&"blink"))
	world.lightning.connect(func(s: FlightWorld.Storm, at_him: bool) -> void:
		view.bolt(s, at_him)
		if at_him or absf(s.at.x - _cam.x) < 1600.0:
			hud.flash()
			Audio.play_sfx(&"ghost_strike", 1.0, 1.0 if at_him else 0.5))
	world.go_around.connect(func() -> void:
		Audio.play_sfx(&"wipe")
		_blink_out = BLINK_OUT
		_cam_placed = false)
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
	# (the owner's iPhone, 2026-11-22: the menu's ad banner stayed up over world 3 and this one, its strip along the
	# bottom taking the taps meant for the end card's buttons) no banner in this world: its play and its logbook use
	# the whole screen. The menu shows it again.
	Services.ads.show_banner(false)


func _layout() -> void:
	var v := get_viewport_rect().size
	_sky.size = v * 1.1


# --- the clock -------------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_clock += delta
	if autopilot and phase == &"ready":
		_start()
	_countdown = maxf(_countdown - delta, 0.0)
	if not _paused and _countdown <= 0.0:  # (during the count after Resume the stick already answers: held, she climbs at GO)
		if phase == &"play":
			if autopilot:
				autopilot.call(&"act", world, self)
			_acc += delta
			var n := 0
			while _acc >= FlightWorld.TICK and n < 6:
				world.step()
				_acc -= FlightWorld.TICK
				n += 1
			view.alpha = clampf(_acc / FlightWorld.TICK, 0.0, 1.0)
		elif phase == &"won" or phase == &"dead":
			_end_time += delta
			view.alpha = 1.0
			if world.state == FlightWorld.State.RUNNING:  # (rolling to a stop at home)
				world.step()
			if not _results and _end_time > (END_WIN if phase == &"won" else END_LOSE):
				_show_end()
		view.phase = phase
		_place_camera(delta)
		view.update(delta)
		_blink_out = maxf(_blink_out - delta, 0.0)
		_blink.color.a = maxf(_cut_near(), _blink_out / BLINK_OUT)
	else:
		_place_camera(0.0)


## How dark the world's picture is before a cut, 0 to 1: the last BLINK_IN of the chute's way down when another
## racer waits, and of the way past home before the go-around.
func _cut_near() -> float:
	if phase != &"play":
		return 0.0
	if world.mode == FlightWorld.Mode.CHUTE:
		if world.planes <= 0:
			return 0.0
		return smoothstep(FlightWorld.CHUTE_TIME - BLINK_IN, FlightWorld.CHUTE_TIME, world.chute_time)
	var h := world.home()
	if world.mode == FlightWorld.Mode.FLY and h.grade == &"" and world.vel.x > 1.0:
		var left := (h.x1 + FlightWorld.AROUND_PAST - world.pos.x) / world.vel.x
		return 1.0 - smoothstep(0.0, BLINK_IN, left)
	return 0.0


func _place_camera(delta: float) -> void:
	var v := get_viewport_rect().size
	var p := view.plane_at()
	if world.mode == FlightWorld.Mode.CHUTE:
		p = world.prev_chute.lerp(world.chute, view.alpha)
	var want_h := FRAME_H
	var nxt := world.next_airport()
	var g := world.ground_y(p.x)
	if world.mode == FlightWorld.Mode.ROLL or phase == &"won":
		want_h = FRAME_H_ROLL
	elif nxt >= 0 and world.airports[nxt].x0 - p.x < 1800.0 and g - p.y < 520.0:
		want_h = FRAME_H_IN
	var aspect := v.x / v.y
	var width := want_h * aspect
	var ahead := p.x + width * AHEAD
	if phase == &"ready":
		ahead = p.x + width * 0.28  # (the start card's words on the right)
	# villagers far below him (near, ahead): the frame grows to show them, him kept FOLK_HIGH of the way down (the
	# tour: high over them, only their "!" showed at the frame's foot, the shots came from nowhere)
	var high := 0.3
	var folk := _folk_under(p)
	if folk > p.y + want_h * 0.7 - FOLK_FEET:
		high = FOLK_HIGH
		want_h = clampf((folk + FOLK_FEET - p.y) / (1.0 - FOLK_HIGH), want_h, FRAME_H_FOLK)
	# the land kept low in the frame while he is low; him between 30% and 65% of the way down
	var land := minf(world.ground_y(ahead), g)
	var cy := clampf(land - want_h * 0.36, p.y - want_h * 0.15, p.y + want_h * 0.2)
	if high < 0.3 and _cam_placed:  # (the villagers' foot over the frame's, the frame as tall as it is now: the zoom
		var h := lerpf(_height, want_h, 1.0 - exp(-delta * ZOOM_EASE))  # eases slower than the camera moves)
		cy = clampf(maxf(land - h * 0.36, folk + FOLK_FEET - h * 0.5), p.y - h * 0.15, p.y + h * (0.5 - high))
	# Red Bobs ahead over him: the frame rises to show them under the HUD's top plates (the tour: an arc of them ran
	# under the score's and the route's plates, out of sight)
	if high >= 0.3 and world.mode == FlightWorld.Mode.FLY:
		var top := _bobs_over(p, ahead + width * 0.5)
		if top < INF:  # (the frame grows only when rising is not enough: him low, the land kept in it)
			want_h = clampf(maxf((p.y - top + BOB_PAD) / (0.65 - BOB_CLEAR), (land - top + BOB_PAD) / (0.95 - BOB_CLEAR)),
					want_h, maxf(want_h, FRAME_H_BOBS))
			var h := _height if _cam_placed else want_h
			var lift := top - BOB_PAD + h * (0.5 - BOB_CLEAR)
			cy = minf(cy, maxf(lift, maxf(p.y - h * 0.15, land - h * 0.45)))
	var want := Vector2(ahead, cy)
	if not _cam_placed or _cam.distance_to(want) > 4000.0:
		_cam = want
		_height = want_h
		_cam_placed = true
	_cam = _cam.lerp(want, 1.0 - exp(-delta * CAM_EASE))
	_height = lerpf(_height, want_h, 1.0 - exp(-delta * ZOOM_EASE))
	_shake = maxf(_shake - delta * 2.5, 0.0)
	var k := v.y / _height
	var jolt := Vector2(sin(_clock * 53.0), cos(_clock * 47.0)) * 18.0 * _shake * _shake * Prefs.shake()
	_stage.scale = Vector2(k, k)
	_stage.position = v * 0.5 - _cam * k + jolt
	view.cam = _cam
	view.view_rect = Rect2(_cam - v / k * 0.5, v / k)
	hud.stage_at = _stage.position
	hud.stage_k = k
	view.sights_top = (hud.top_foot() + 8.0 - _stage.position.y) / k  # (the reticle round him under the HUD's plates)
	view.hud_rects.clear()  # (the left column in level units: what he left behind fades before it slides under it)
	for r: Rect2 in hud.left_rects():
		view.hud_rects.append(Rect2((r.position - _stage.position) / k, r.size / k))
	var drift := Vector2(fposmod(_cam.x * 0.02 * k, v.x * 0.1), clampf((_cam.y + 600.0) * 0.03 * k, -v.y * 0.05, v.y * 0.05))
	_sky.position = -(v * 0.05) - Vector2(drift.x * 0.5, drift.y)


## The lowest feet of the villagers near him and ahead (FOLK_NEAR; behind him they never shoot), or -INF.
func _folk_under(p: Vector2) -> float:
	var low := -INF
	if world.mode != FlightWorld.Mode.FLY:
		return low
	for s in world.shooters:
		if s.at.x > p.x - 200.0 and s.at.x < p.x + FOLK_NEAR and s.at.y > p.y:
			low = maxf(low, s.at.y)
	return low


## The highest of the Red Bobs not yet taken over him, from just behind him to `x1` (the frame's right edge), or INF.
func _bobs_over(p: Vector2, x1: float) -> float:
	var top := INF
	for k in world.bobs.size():
		var b := world.bobs[k]
		if b.x > p.x - 60.0 and b.x < x1 and b.y < p.y and world.bob_taken_at[k] < 0.0:
			top = minf(top, b.y)
	return top


# --- the controls ----------------------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if _paused or _results:
		return
	if phase == &"won" or phase == &"dead":
		var tap := event as InputEventScreenTouch
		if tap and tap.pressed:
			_show_end()
		return
	var touch := event as InputEventScreenTouch
	if not touch:
		return
	if touch.pressed:
		if hud.pause_hit(touch.position):
			pause_game()
			return
		_touches[touch.index] = true
		if phase == &"ready":
			_start()
		world.press()
	else:
		_touches.erase(touch.index)
		if _touches.is_empty():
			world.release()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not key or key.echo:
		return
	if _paused:
		if key.pressed and key.keycode in [KEY_P, KEY_ESCAPE]:
			resume_game()
		return
	if phase == &"won" or phase == &"dead":
		if key.pressed:
			_show_end()
		return
	match key.keycode:
		KEY_SPACE, KEY_UP, KEY_W:
			if key.pressed:
				if phase == &"ready":
					_start()
				world.press()
			else:
				world.release()
		KEY_P, KEY_ESCAPE:
			if key.pressed:
				pause_game()


func _start() -> void:
	if phase != &"ready":
		return
	phase = &"play"
	world.start()
	if _start_card:
		var card := _start_card
		_start_card = null
		# (the polish pass, round 47: it faded out over 0.3 s, a see-through card over the take-off: now it flies off the
		# right edge whole and solid, the way he is going, from the touch on; a swell first read as no answer to the
		# touch, and shrunk small it read as a leftover box)
		var away := card.size.x - (card.get_meta(&"box", Rect2()) as Rect2).position.x + 40.0
		var t := card.create_tween()
		t.tween_property(card, "position:x", away, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.tween_callback(card.queue_free)


## Before the first touch: SKY PILOT, the one control (a finger pressing and lifting, the racer's nose rising and
## falling beside it), HOLD TO TAKE OFF.
func _make_start_card() -> Control:
	var card := Control.new()
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var hand := Ui.bold_icon("hand-pointing-fill", 84, Color("fff1d6"), FlightHud.INK)
	hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(hand)
	var clock := [0.0]
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(FlightHud.PLATE, 0.86)
	plate.set_corner_radius_all(26)
	plate.border_color = Color(FlightHud.BEZEL, 0.9)
	plate.set_border_width_all(3)
	plate.anti_aliasing = true
	var pill := StyleBoxFlat.new()
	pill.bg_color = FlightHud.AMBER
	pill.set_corner_radius_all(40)
	pill.border_color = FlightHud.INK
	pill.set_border_width_all(5)
	pill.anti_aliasing = true
	card.draw.connect(func() -> void:
		var v := card.get_rect().size
		var f: Font = Ui.font_slant
		var title := tr("WORLD_SKY").to_upper()
		var tw := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 72).x
		var bw := maxf(tw, 520.0) + 80.0
		# (the recording review of 2026-11-20, on an iPad: the plate lay over the racer's nose on the runway, and its top
		# edge on the HUD's plates: on a narrow screen it is drawn smaller, clear of the racer, and it starts under the HUD)
		var nose := hud.to_screen(world.pos).x + 164.0 * hud.stage_k
		var s := clampf((v.x - 16.0 - nose) / bw, 0.72, 1.0)
		var top := minf(maxf(v.y * 0.5 - 218.0, hud.band_bottom() + 8.0), v.y - 12.0 - 408.0 * s)
		var left := minf(v.x * 0.66 - bw * s * 0.5, v.x - 16.0 - bw * s)  # (an iPad: the plate whole on the screen)
		card.set_meta(&"box", Rect2(left, top, bw * s, 408.0 * s))
		var at := Transform2D(0.0, Vector2(s, s), 0.0, Vector2(left, top))  # (the plate's own space, from its top left corner)
		card.draw_set_transform_matrix(at)
		var cx := bw * 0.5
		var y := 78.0
		card.draw_style_box(plate, Rect2(0.0, 0.0, bw, 408.0))
		card.draw_string_outline(f, Vector2(cx - tw * 0.5, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 72, 16, FlightHud.INK)
		card.draw_string(f, Vector2(cx - tw * 0.5, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 72, FlightHud.AMBER)
		# the one control: a finger down, the nose up; lifted, the nose down
		var u := fposmod(clock[0], 2.4) / 2.4
		var down := u < 0.5
		var demo := Vector2(cx - 120.0, y + 92.0)
		hand.scale = Vector2(s, s)
		hand.position = at * (demo + Vector2(-56.0, -38.0 + (12.0 if down else -6.0)))
		var ring := 0.5 + 0.5 * sin(clock[0] * 9.0)
		if down:
			card.draw_arc(demo + Vector2(-12.0, -4.0), 22.0 + 8.0 * ring, 0.0, TAU, 24, Color(FlightHud.AMBER, 0.8), 4.0)
		var r: Array = view._reg[&"fly"]
		var ps := view.size_of(&"fly") * 0.42
		var tilt := lerpf(0.22, -0.3, smoothstep(0.0, 0.18, u)) if down else lerpf(-0.3, 0.22, smoothstep(0.5, 0.68, u))
		var pc := demo + Vector2(220.0, 0.0 - 30.0 * sin(u * TAU))
		card.draw_set_transform_matrix(at * Transform2D(tilt, pc))
		card.draw_texture_rect_region(view._tex[r[0]], Rect2(-ps * 0.5, ps), r[1])
		card.draw_set_transform_matrix(at)
		var how := tr("W4_HOW")
		var hf: Font = Ui.font_strong
		var hw := hf.get_string_size(how, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
		card.draw_string(hf, Vector2(cx - hw * 0.5, y + 214.0), how, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, FlightHud.CREAM)
		var go := tr("W4_HOLD")
		var gw := f.get_string_size(go, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x
		var pulse := 1.0 + 0.04 * sin(clock[0] * 5.0)
		var gb := Rect2(cx - (gw + 80.0) * 0.5 * pulse, y + 240.0, (gw + 80.0) * pulse, 74.0)
		card.draw_style_box(pill, gb)
		card.draw_string(f, Vector2(cx - gw * 0.5, y + 293.0), go, HORIZONTAL_ALIGNMENT_LEFT, -1, 44, FlightHud.INK)
		card.draw_set_transform_matrix(Transform2D.IDENTITY))
	var t := Timer.new()
	t.wait_time = 1.0 / 30.0
	t.autostart = true
	t.timeout.connect(func() -> void:
		clock[0] += t.wait_time
		card.queue_redraw())
	card.add_child(t)
	return card


# --- what happens ----------------------------------------------------------------------------------------------------

func _on_touched(grade: StringName, points: int, i: int) -> void:
	var a := world.airports[i]
	view.touchdown(world.pos + Vector2(0, FlightWorld.WHEELS), grade in [&"hard", &"belly"])
	hud.stamp(grade, points, a.marks)
	Audio.play_sfx(&"land")
	Haptics.land()
	match grade:
		&"butter":
			Audio.play_tuned(&"star", 2)
			Haptics.success()
		&"smooth":
			Audio.play_tuned(&"star", 1)
		&"hard", &"belly":
			_shake = maxf(_shake, 0.6)


func _on_crashed(at: Vector2, _why: StringName) -> void:
	view.boom(at)
	Audio.play_sfx(&"knock_out")
	Audio.play_sfx(&"heart_break")
	Haptics.death()
	_shake = maxf(_shake, 1.0)
	Fx.rays(view.fx, at, Color(1.0, 0.7, 0.3, 0.9), 14, 360.0, 0.7)
	if world.planes == 1:
		Audio.play_sfx(&"last_heart")


func _on_won() -> void:
	phase = &"won"
	_end_time = 0.0
	Audio.play_sfx(&"door")
	Haptics.success()
	# (the recordings' review, 2026-11-20, third pass: the rays of his last landing were drawn over him, a white fan
	# that hid the pilot and his racer for a second, at the one moment to look at him. A fill of light goes under
	# the hero, thin lines over him: the rays shine from behind his racer, and a ring of sparks flies out round it.)
	Fx.rays(view.fx_back, world.pos + Vector2(0, -60), Color(1.0, 0.85, 0.45, 0.9), 16, 420.0, 1.6)
	Fx.lines(view.fx, world.pos + Vector2(0, -40), Color(1.0, 0.93, 0.7, 0.95), 18, 150.0, 330.0, 0.55)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT] \
			and phase == &"play" and (not Config.is_debug or Config.is_mobile):
		pause_game.call_deferred()


# --- pause and the end -----------------------------------------------------------------------------------------------

func pause_game() -> void:
	if _paused or phase != &"play":
		return
	_paused = true
	_touches.clear()
	world.release()
	Audio.play_sfx(&"panel_open")
	_overlay = FlightPause.open(self, resume_game, _go_home)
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
			FlightHud.PLATE, FlightHud.BEZEL, FlightHud.INK, func() -> Rect2:
				var half := Vector2(150.0, 70.0) * hud.stage_k  # (his racer: the count keeps off it)
				return Rect2(hud.to_screen(world.pos) - half, half * 2.0))


func _show_end() -> void:
	if _results:
		return
	_results = true
	hud.leave()
	var news := Save.record_flight_run(world)
	_overlay = FlightEnd.open(self, world, view, news, _go_home, func() -> void: Nav.go(&"flight"))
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
