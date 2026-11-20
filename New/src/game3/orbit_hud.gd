class_name OrbitHud
extends Control
## World 3's HUD, its own (the owner: "COMPLETELY different ... user interface"; the judges: "a recoloured X/Y UI":
## lives, a bar and the score in a row along the top, as in worlds 1 and 2). No bar and no row here:
## - top left, the SKY DIAL, one round instrument: how far he has come, in per cent, big in its middle; round it the way from
##   the home stone (its upper right) over the top and round to the Sun Gate (its lower right), a thick ring filling gold as he
##   goes (a progress ring, read at a glance: the A/B judge found a horseshoe of fine beads "nearly unreadable"), his
##   bead at its end, the three ancestors on it (hollow until woken, then gold), his BEST so far a pale tick across it
##   (passing it is told); his three LIGHTS on a tab out of the ring's opening on the dial's right, three of his own
##   faces, an arcade's lives (gold stars "read as score stars", and beside the dial "nothing shows lives"): a lost
##   one pops, flashes red and goes grey and small;
## - top right, the score in a beadwork disc (its ring of beads the streak's FUSE while one burns: amber beads going
##   out from the top, a spark where it burns), the streak's xN in an amber pill tucked under its left, one bead under
##   it for each stone in the thread he is laying (a loop needs three), and the pause button (the A/B judge: a score
##   in the middle "collides with the LOOP burst");
## - in the middle, the moments: WOVEN! with what the loop paid; an ancestor woken.

signal pause_pressed

const INK := Color("120a24")
const GOLD := Color("ffd36b")
const CREAM := Color("fff1d6")
const TOP := 18.0
const PAUSE := 80.0
const DANGER_TEXT := Color("ff6b6b")
const DISC := 54.0  ## the score's disc
const HEAD := preload("res://assets/art/ui/head.png")
const DIAL := 56.0  ## the sky dial's progress ring (its face a see-through disc DIAL + 14 round: planets show through)
const ARC0 := -PI / 3.0  ## the dial's way: from home at its upper right, over the top and down its left ...
const ARC := -PI * 4.0 / 3.0  ## ... round to the Sun Gate at its lower right (its opening, on the right, for the tab)

var world: OrbitWorld
var _score: Label
var _pause: StarButton
var _shown_score := 0.0
var _lost_at := [-10.0, -10.0, -10.0]
var _clock := 0.0
var _pops: Array = []  # [text, colour, size, born]
var _chart_ancestors: PackedFloat32Array = []
var hero_y := 0.5  ## where he is on the screen, a share of its height (the screen sets it): the moments keep off him
var hero_at := Vector2.ZERO  ## ... and his middle, in this HUD's own units (the dive's prompt is beside him)
var hero_hair := Vector2.ZERO  ## ... and the top of his hair (the coach's line steps aside for it too)
var hero_feet := Vector2.ZERO  ## ... and his feet (a star-eater's dart keeps off him)
var stage_at := Vector2.ZERO  ## where the world's origin is in this HUD's units, and its scale (the screen sets them)
var stage_k := 1.0
var _goals: Array = []  ## the weaver's three goals (WeaverGoals), and which are met: told the moment they are
var goal_mask := 0
var _goal_check := 0.0
var _dive_shown := 0.0
var _leaving := false  ## the run is over: only the top plates, sliding away (leave())
var _dive_in := false  ## the dive's prompt popping up (or shown), not shrinking away
var _dive_side := 1.0  ## (recording review, pass 8) the side of him it sits on (1: his right), chosen as it pops up
var _dive_drop := 0.0  ## (pass 9) how far it is dropped under the top's plates, he high in the frame (eased: no jump)
var string_base := 0  ## the star-beads on his long thread before this run (Save.string_3)
var _threads := 1  ## the long thread's patterns won so far (WeaverThreads)
var _banners: Array = []  # goals met, waiting their turn: [text, the time it showed (-1 while waiting)]
var _banner_box := StyleBoxFlat.new()
const BANNER_TIME := 2.6
const BANNER_IN := 0.18  ## s to pop up where it rests, from half its size a little past full and back (round 51)
const BANNER_OUT := 0.12  ## s to shrink away whole where it rests
const BANNER_GAP := 80.0  ## px kept between it and his feet (OrbitScreen raises the frame by banner_room())
var _banner_rect := Rect2()  # where the banner rests (none: no area)
var _pop_y := 0.3
static var _halo: GradientTexture2D  # a soft round shade, the moments' lines drawn on it (_draw)
var pop_rect := Rect2()  ## where the moments' lines are now, in the viewport's units (none: no area): a woven loop's "+N" keeps off them (OrbitView)
const POP_LIFE := 1.6  ## a moment's line lasts this long ...
const POP_RISE := 30.0  ## ... rising this fast (px a second) (slower high on the screen, they sat on the stones)
const POP_CAP := 0.85  ## a line's capitals stand this share of its size over its foot (its pop-in's swell too) ...
const POP_FOOT := 0.22  ## ... and its tails hang this share under it
const POP_OUT := 0.12  ## ... and at its end shrinks away whole and solid in this long (polish round 49: it faded over 0.4 s)
var _hit_at := -10.0
var _wove_at := -10.0
var _chip := 0  ## the streak's xN shown by the score
var _chip_at := -10.0
var _chip_box := StyleBoxFlat.new()
var _fuse_out_at := -10.0  ## the fuse burnt out: the pill drops away, its xN crossed
var _fuse_out_n := 0
var _fuse_tick := 0  ## the fuse's last whole second ticked (its last three tick)
var best := 0.0  ## his best way to the Sun Gate before this run (Save.best_progress_3)
var _past_best := false
var _coach := false  ## a new weaver (his long thread still short): one line at the bottom says what to do next
var _coach_box := StyleBoxFlat.new()
var _coach_shown := 0.0
var _coach_key := ""
var _coach_rect := Rect2()  ## where the line was drawn (it steps aside for him or a star-eater under it)
var _coach_hold := 0.0  ## the line stays out of his way till then (round 18)
var _coach_in := false  ## popping up (or shown), not shrinking away
const COACH_IN := 0.18  ## seconds it takes to pop up, a little past full and back (round 45)
const COACH_OUT := 0.12  ## to shrink away
var dial_rect := Rect2()  ## where the sky dial and its lights are (the world's own words keep off it)
var plates: Array[Rect2] = []  ## the top's plates as drawn (his lights' tab, the score's disc and pill), in the viewport's units
var _tab_rect := Rect2()
var dial_disc := Vector3()  ## the sky dial's disc: its middle (x, y) and radius (z), in the viewport's units
var _lives_box := StyleBoxFlat.new()


func setup(w: OrbitWorld) -> void:
	_threads = WeaverThreads.count(string_base)
	world = w
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # (BeadArt's beads)
	_score = Ui.label("0", 52, CREAM, Ui.font_slant)
	_score.add_theme_color_override(&"font_outline_color", INK)
	_score.add_theme_constant_override(&"outline_size", 12)
	_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_score)
	_pause = StarButton.make("", "pause-fill", Vector2(PAUSE, PAUSE))
	_pause.pressed.connect(pause_pressed.emit)
	add_child(_pause)
	var x0 := w.stones[w.start_stone].at.x
	var x1 := w.stones[w.gate].at.x
	for a in w.ancestors:
		_chart_ancestors.append(clampf((a.x - x0) / (x1 - x0), 0.0, 1.0))
	w.hurt.connect(_on_light_lost)
	w.lost.connect(_on_light_lost)
	w.hurt.connect(_on_bitten)
	w.lost.connect(_on_fell)
	w.wove.connect(_on_wove)
	w.fuse_out.connect(_on_fuse_out)
	_chip_box.bg_color = Color(INK, 0.9)
	_chip_box.set_corner_radius_all(24)
	_chip_box.border_color = Color("ffb347")
	_chip_box.set_border_width_all(3)
	_chip_box.anti_aliasing = true
	best = Save.best_progress_3
	_coach = string_base < WeaverThreads.at(1)
	_coach_box.bg_color = Color(INK, 0.86)
	_coach_box.set_corner_radius_all(26)
	_coach_box.border_color = Color(0.86, 0.92, 1.0, 0.7)
	_coach_box.set_border_width_all(2)
	_coach_box.anti_aliasing = true
	_lives_box.bg_color = Color(INK, 0.82)
	_lives_box.set_corner_radius_all(26)
	_lives_box.border_color = Color(0.42, 0.36, 0.7, 0.9)
	_lives_box.set_border_width_all(2)
	_lives_box.anti_aliasing = true
	_banner_box.bg_color = Color(INK, 0.92)
	_banner_box.set_corner_radius_all(30)
	_banner_box.border_color = WeaverGoals.MET
	_banner_box.set_border_width_all(3)
	_goals = WeaverGoals.set_for(Save.goals_rank_3)
	goal_mask = Save.goals_mask_3
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	var safe := _safe_rect()
	_pause.position = Vector2(safe.end.x - PAUSE, safe.position.y + TOP - 6.0)
	_score.size = Vector2(150, 64)
	_score.position = Vector2(safe.end.x - PAUSE - 22.0 - 150.0 + 14.0, safe.position.y + TOP + 8.0)


func _safe_rect() -> Rect2:
	var r := get_rect()
	var i := Device.insets()
	return Rect2(r.position.x + i.x + 16.0, r.position.y + i.y, r.size.x - i.x - i.z - 32.0, r.size.y - i.y - i.w)


func pause_hit(pos: Vector2) -> bool:
	return _pause.get_global_rect().has_point(pos)


func _on_light_lost(_lights: int) -> void:
	var k := clampi(world.lights, 0, 2)
	_lost_at[k] = _clock
	_hit_at = _clock


func _on_bitten(lights: int) -> void:
	if lights > 0:
		pop(tr("W3_BITTEN"), DANGER_TEXT, 34)


func _on_fell(lights: int) -> void:
	if lights > 0:
		pop(tr("W3_FELL"), DANGER_TEXT, 34)


func _on_wove(_loop: PackedVector2Array, _n: int, gain: int, woke: Array) -> void:
	_wove_at = _clock
	# one line, the streak's multiplier in it (the same x N as the chip by the score)
	if world.streak >= 2:
		pop("%s!  x%d  +%d" % [tr("WOVEN"), world.streak, gain], GOLD, 52)
	else:
		pop("%s!  +%d" % [tr("WOVEN"), gain], GOLD, 52)
	if not woke.is_empty():
		pop(tr("ANCESTOR_AWAKE"), Color("3fd0c9"), 34)


func _on_fuse_out(was: int) -> void:
	_fuse_out_at = _clock
	_fuse_out_n = was + 1
	Audio.play_sfx(&"toggle_off")


func pop(text: String, colour: Color, size: int) -> void:
	# one moment at a time: a new moment's lines take the place of the ones before at once (a line of the moment before
	# under a new "Woven!" read as a garble; polish round 36: pushed up 50 px while it faded over 0.25 s, the faded
	# "Bitten! A star lost" still lay across the new "Woven! +28": a see-through ghost)
	_pops = _pops.filter(func(p: Array) -> bool: return _clock - float(p[3]) <= 0.01)
	_pops.append([text, colour, size, _clock])


## The run is over: the top plates slide up off the screen (round 50: it all faded over 0.25 s under the opening
## page, see-through plates), the rest (the moments, banners, coach line, edges) gone at once.
func leave() -> void:
	_leaving = true
	var t := create_tween()
	t.tween_property(self, "position:y", -(dial_rect.end.y + 60.0), 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _process(delta: float) -> void:
	_clock += delta
	_shown_score = move_toward(_shown_score, float(world.score), maxf(40.0, absf(world.score - _shown_score) * 6.0) * delta)
	_score.text = str(int(round(_shown_score)))
	# a goal met as it happens: told at once (the ones only a finished run can meet wait for the end)
	_goal_check -= delta
	if _goal_check <= 0.0:
		_goal_check = 0.25
		for k in _goals.size():
			if goal_mask & (1 << k) == 0 and not _goals[k][0] in WeaverGoals.AT_END and WeaverGoals.met(_goals[k], world):
				goal_mask |= 1 << k
				_banners.append([tr("W3_GOAL_DONE").format([WeaverGoals.text(_goals[k])]), -1.0])
		# the long thread long enough for its next pattern: worn at once, and told
		var won := WeaverThreads.count(string_base + world.beads_got)
		if won > _threads:
			_threads = won
			_banners.append([tr("W3_NEW_THREAD").format([WeaverThreads.name(won - 1)]), -1.0])
	# past his best: told once (a run's own little finish line)
	if not _past_best and best > 0.05 and best < 0.999 and world.progress() > best + 0.004:
		_past_best = true
		pop(tr("W3_PAST_BEST"), Color("dffcf8"), 40)
	# out of every stone's pull, falling into the night: the dive, his way back, said beside him. A leap that will land
	# says nothing as it crosses the gap between two pulls (recording review, pass 9: the prompt came and went within a
	# quarter of a second, over his thread, his stone a few steps ahead)
	var lands := world.aim >= 0 and world.stones[world.aim].dark <= 0.0
	var drifting := (world.in_air() and not world.diving and not lands and world.void_time > 0.2
			and world.state == OrbitWorld.State.RUNNING)
	if drifting and not _dive_in and _dive_shown < 0.05:
		_dive_side = _dive_side_free()
		_dive_drop = _dive_drop_for(_dive_side)
	_dive_in = drifting
	if drifting or _dive_shown > 0.0:
		_dive_drop = move_toward(_dive_drop, _dive_drop_for(_dive_side), delta * DIVE_SLIDE)
	_dive_shown = move_toward(_dive_shown, 1.0 if drifting else 0.0, delta * (1.0 / COACH_IN if drifting else 1.0 / COACH_OUT))
	# the streak's fuse: its last three seconds tick
	if world.streak > 0 and world.state == OrbitWorld.State.RUNNING:
		var sec := ceili(world.fuse)
		if sec <= 3 and sec != _fuse_tick:
			_fuse_tick = sec
			Audio.play_sfx(&"tick")
	else:
		_fuse_tick = 0
	# the new weaver's line: what to do next, from where his thread is (gone while a goal is told, or the dive)
	var key := _coach_line()
	if key != "":
		_coach_key = key
	_coach_in = key != ""
	_coach_shown = move_toward(_coach_shown, 1.0 if _coach_in else 0.0, delta * (1.0 / COACH_IN if _coach_in else 1.0 / COACH_OUT))
	var i := 0
	while i < _pops.size():
		if _clock - float(_pops[i][3]) > POP_LIFE:
			_pops.remove_at(i)
		else:
			i += 1
	queue_redraw()


func _draw() -> void:
	var safe := _safe_rect()
	_draw_dial(Vector2(safe.position.x + DIAL + 22.0, safe.position.y + TOP + DIAL + 2.0))
	# the score's disc and the thread's beads (the streak's pill first: the disc over its right end)
	var disc := _score.position + _score.size * 0.5
	# the streak: xN in amber beside the disc, what the next loop pays while loops come in a row; while a loop's
	# popup is up it says what that loop paid (the popup's own xN), then pops up to the next
	var chip := world.streak + 1 if world.streak >= 1 else 0
	if _clock - _wove_at < 1.2:
		chip = world.streak
	if chip != _chip:
		_chip = chip
		_chip_at = _clock
	var f2: Font = Ui.font_slant
	var gone := (_clock - _fuse_out_at) / 0.7
	if _chip < 2 and gone < 1.0:  # the fuse burnt out: the pill drops away, red, its xN crossed out
		var t := "x%d" % _fuse_out_n
		var tw2 := f2.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
		var box := Rect2(disc.x - DISC - tw2 - 30.0, disc.y - 25.0 + 90.0 * gone * gone, tw2 + 44.0, 50.0)
		# (polish round 49: it fell away fading, a see-through red pill: now it falls solid, shrinking as it goes)
		var a := 1.0
		var fall := 1.0 - 0.6 * gone * gone
		draw_set_transform(box.get_center() * (1.0 - fall), 0.0, Vector2(fall, fall))
		_chip_box.border_color = Color(DANGER_TEXT, a)
		_chip_box.bg_color = Color(INK, 0.9 * a)
		draw_style_box(_chip_box, box)
		var at := Vector2(box.position.x + 14.0, box.position.y + 37.0)
		draw_string_outline(f2, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, 8, Color(INK, a))
		draw_string(f2, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(0.6, 0.56, 0.68, a))
		draw_line(Vector2(at.x - 4.0, at.y - 10.0), Vector2(at.x + tw2 + 4.0, at.y - 18.0), Color(DANGER_TEXT, a), 5.0, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _chip >= 2:  # (in its own amber pill, tucked under the disc's left: "the x2 floats loose")
		var t := "x%d" % _chip
		var pop3 := 1.0 + 0.35 * exp(-(_clock - _chip_at) * 7.0)
		var tw2 := f2.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
		var box := Rect2(disc.x - DISC - tw2 - 30.0, disc.y - 25.0, tw2 + 44.0, 50.0)
		var cbox := Rect2(box.get_center() - box.size * 0.5 * pop3, box.size * pop3)
		_chip_box.bg_color = Color(INK, 0.9)
		_chip_box.border_color = _fuse_tone()
		draw_style_box(_chip_box, cbox)
		var fs := int(34.0 * pop3)
		var at := Vector2(cbox.position.x + 14.0 * pop3, disc.y + 12.0 * pop3)
		draw_string_outline(f2, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, INK)
		draw_string(f2, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("ffb347"))
	_draw_disc(disc)
	if _leaving:
		return
	# a star lost: the screen's edges pulse red
	var hit := clampf(1.0 - (_clock - _hit_at) / 0.6, 0.0, 1.0)
	if hit > 0.0:
		_edges(Color(Color("ff2a3a"), 0.62 * hit))
	# a star-eater about to pounce on his stone: the edges throb hot orange, a beat before it strikes
	elif world.state == OrbitWorld.State.RUNNING and not world.in_air():
		for b in world.beasts:
			if b.alive and b.pounce and b.stone == world.stone:
				_edges(Color(OrbitView.HEAT, 0.36 + 0.22 * sin(_clock * 16.0)))
				break
	_draw_beasts_away(safe)
	# a goal met: its own banner at the bottom, one at a time (not a third line of the moments, clear of them).
	# (the polish pass, round 29: it slid up from under the screen's edge and back down, so for half a second at each
	# end it showed cut in two by the edge, its words half gone: now it is stamped in place, a little large and
	# settling, and fades where it rests. Round 51: its fades left a see-through banner over the stars, a frame in five
	# at each end: it pops up and shrinks away whole and solid where it rests, as the coach line, never see-through)
	_banner_rect = Rect2()
	if not _banners.is_empty():
		var B: Array = _banners[0]
		if float(B[1]) < 0.0:
			B[1] = _clock
			Audio.play_tuned(&"star", 2)
		var age := _clock - float(B[1])
		if age > BANNER_TIME:
			_banners.pop_front()
		else:
			var fb: Font = Ui.font_slant
			var text: String = B[0]
			var tw := fb.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
			var box := Rect2(get_rect().size.x * 0.5 - (tw + 100.0) * 0.5, safe.end.y - 96.0, tw + 100.0, 64.0)
			_banner_rect = box
			var u_in := clampf(age / BANNER_IN, 0.0, 1.0)
			var u_out := clampf((BANNER_TIME - age) / BANNER_OUT, 0.0, 1.0)
			var k := 0.5 + 0.5 * (1.0 + 2.2 * pow(u_in - 1.0, 3.0) + 1.2 * pow(u_in - 1.0, 2.0)) if u_out >= 1.0 else 0.3 + 0.7 * u_out * u_out
			draw_set_transform(box.get_center() * (1.0 - k), 0.0, Vector2(k, k))  # (scaled round its middle)
			_banner_box.bg_color = Color(INK, 0.92)
			_banner_box.border_color = WeaverGoals.MET
			draw_style_box(_banner_box, box)
			var pop2 := 1.0 + 0.5 * exp(-age * 6.0)
			var b := box.position + Vector2(38.0, 32.0)
			BeadArt.shiny(self, b, 16.0 * pop2, WeaverGoals.MET)
			draw_polyline(PackedVector2Array([b + Vector2(-7, 0) * pop2, b + Vector2(-1, 6) * pop2, b + Vector2(8, -7) * pop2]),
					INK, 4.5, true)
			var tp := box.position + Vector2(68.0, 44.0)
			draw_string_outline(fb, tp, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, 10, INK)
			draw_string(fb, tp, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color("dffcf8"))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# the new weaver's line (the polish pass, round 45: it faded in and out as it slid 20 px, and it comes and goes
	# often (out of his way, under a goal's banner): a run filmed at every frame caught it see-through in one frame of
	# seven it showed, its words a ghost over the stars. It pops up and shrinks away whole and solid, never see-
	# through: a HUD piece leaves by moving or being replaced, never through a faded stage (rounds 34, 36, 42).)
	if _coach_shown > 0.01 and _coach_key != "":
		var fc: Font = Ui.font_slant
		var text := tr(_coach_key)
		if _coach_key == "W3_COACH_5":
			text = text.format([maxi(world.streak + 1, 2)])
		var tw := fc.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		var box := Rect2(get_rect().size.x * 0.5 - (tw + 84.0) * 0.5, safe.end.y - 74.0, tw + 84.0, 54.0)
		_coach_rect = box  # (where it rests: see _coach_line)
		var u := _coach_shown
		# (whole, scaled round its middle as the goal banners: folded flat, its words squashed or gone, it read as a
		# glitch too) it pops up out of half its size a little past full, and shrinks to a third as it goes
		var k := (0.5 + 0.5 * (1.0 + 2.2 * pow(u - 1.0, 3.0) + 1.2 * pow(u - 1.0, 2.0))) if _coach_in else 0.3 + 0.7 * u * u
		draw_set_transform(box.get_center() * (1.0 - k), 0.0, Vector2(k, k))
		_coach_box.bg_color = Color(INK, 0.86)
		_coach_box.border_color = Color(0.86, 0.92, 1.0, 0.7)
		draw_style_box(_coach_box, box)
		var b := box.position + Vector2(32.0, 27.0)
		for j in 3:  # three beads in a ring: a loop
			BeadArt.bead(self, b + Vector2.from_angle(-PI / 2.0 + TAU * j / 3.0 + _clock * 1.2) * 10.0, 5.5, _bead_tone(j))
		var tp := box.position + Vector2(60.0, 38.0)
		draw_string_outline(fc, tp, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, 8, INK)
		draw_string(fc, tp, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, CREAM)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# the dive's prompt: chevrons sliding down beside him and its words
	if _dive_shown > 0.01:
		# (polish round 49: it faded in and out, see-through words over the night: now it pops up from half its size,
		# a little past full, and shrinks away whole, as the coach line)
		var a := 1.0
		var at := _dive_place()
		var sc := lerpf(0.5, 1.0, _dive_shown) + 0.1 * sin(_dive_shown * PI) if _dive_in else lerpf(0.3, 1.0, _dive_shown)
		var mid := at + Vector2(0.0, 60.0)
		draw_set_transform(mid * (1.0 - sc), 0.0, Vector2(sc, sc))
		for j in 3:
			var slide := fmod(_clock * 2.2 + j / 3.0, 1.0)
			var p := at + Vector2(0.0, -30.0 + slide * 90.0)
			var fade := a * sin(slide * PI)
			var arm := PackedVector2Array([p + Vector2(-30, -18), p, p + Vector2(30, -18)])
			draw_polyline(arm, Color(INK, fade), 20.0, true)
			draw_polyline(arm, Color(Color("ff8a5c"), fade), 11.0, true)
		var t := tr("W3_DIVE_NOW")
		var f3: Font = Ui.font_slant
		# (inside the phone's safe area, as every label: 20 from the screen's edge is under the camera island)
		var tp := Vector2(_dive_words(at).position.x, at.y + 110.0)
		draw_string_outline(f3, tp, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, 14, Color(INK, a))
		draw_string(f3, tp, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(CREAM, a))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# the moments, line under line, each line's step from its own height, one moment at a time (pop())
	if _pops.is_empty():
		_pop_y = 0.7 if hero_y < 0.5 else 0.2
		pop_rect = Rect2()
	var rise := POP_RISE
	var y0 := get_rect().size.y * _pop_y
	var y := y0  # the moment's lines, each under the one before
	var last := 0.0
	# (the polish pass, round 9: "a star-eater bit you" rose onto his lights' tab) a line never crosses the top's
	# clusters it is under (the dial and its lights, the score's disc and pill): the moment's lines stop under them,
	# all together
	var sx := disc.x - DISC - 100.0
	var blocks: Array[Rect2] = [dial_rect.grow(8.0), Rect2(sx, 0.0, get_rect().size.x - sx, disc.y + DISC + 26.0)]
	plates = [_tab_rect, blocks[1]]
	var lines: Array = []  # [text, colour, size, at, w, a]
	var drop := 0.0
	for p: Array in _pops:
		if last > 0.0:
			y += last * POP_FOOT + float(p[2]) * POP_CAP + 6.0
		last = float(p[2])
		var age := _clock - float(p[3])
		var k := clampf(age / 0.18, 0.0, 1.0)
		var out := clampf((age - (POP_LIFE - POP_OUT)) / POP_OUT, 0.0, 1.0)
		var shrink := 1.0 - 0.55 * out * out  # (round its middle: no see-through stage, as the coach line: round 45)
		var a := 1.0
		var size := int(float(p[2]) * (0.6 + 0.4 * k + 0.12 * sin(k * PI)) * shrink)
		var f: Font = Ui.font_slant
		var w := f.get_string_size(str(p[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var at := Vector2(clampf(get_rect().size.x * 0.5 - w * 0.5, 20.0, maxf(20.0, get_rect().size.x - w - 20.0)),
				y - age * rise - float(p[2]) * 0.4 * (1.0 - shrink))
		var top := at.y - float(p[2]) * POP_CAP
		for b in blocks:
			if at.x < b.end.x and at.x + w > b.position.x:
				drop = maxf(drop, b.end.y - top)
		lines.append([str(p[0]), p[1], size, at, w, a])
	# each line on a soft shade of ink, wider than its words and fading to nothing at its rim (polish round 38: the light
	# ring and the rope's lit wedge passing behind a line washed its outline out; on the night sky the shade is unseen)
	if not _halo:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.75), Color(1, 1, 1, 0)])
		_halo = GradientTexture2D.new()
		_halo.gradient = g
		_halo.fill = GradientTexture2D.FILL_RADIAL
		_halo.fill_from = Vector2(0.5, 0.5)
		_halo.fill_to = Vector2(1.0, 0.5)
		_halo.width = 64
		_halo.height = 64
	pop_rect = Rect2()
	for L: Array in lines:
		var at: Vector2 = L[3] + Vector2(0.0, drop)
		var s := float(L[2])
		var r := Rect2(at.x, at.y - s * POP_CAP, float(L[4]), s * (POP_CAP + POP_FOOT))
		pop_rect = r if not pop_rect.has_area() else pop_rect.merge(r)
		var mid := Vector2(at.x + float(L[4]) * 0.5, at.y - s * 0.4)
		var half := Vector2(float(L[4]) * 0.5 + s * 0.9, s * 0.95)
		draw_texture_rect(_halo, Rect2(mid - half, half * 2.0), false, Color(INK, 0.6 * float(L[5])))
	for L: Array in lines:
		var f: Font = Ui.font_slant
		var at: Vector2 = L[3] + Vector2(0.0, drop)
		draw_string_outline(f, at, L[0], HORIZONTAL_ALIGNMENT_LEFT, -1, L[2], 14, Color(INK, L[5]))
		draw_string(f, at, L[0], HORIZONTAL_ALIGNMENT_LEFT, -1, L[2], Color(L[1], L[5]))


## The score's disc: a ring of beads round it, and under it one bead for each stone in the thread he is laying.
## The streak's amber (the xN's pill, the fuse), throbbing red its fuse's last three seconds.
func _fuse_tone() -> Color:
	if world.streak > 0 and world.fuse < 3.0:
		return Color("ffb347").lerp(DANGER_TEXT, 0.5 + 0.5 * sin(_clock * 18.0))
	return Color("ffb347")


func _draw_disc(disc: Vector2) -> void:
	BeadArt.dot(self, disc, DISC, Color(INK, 0.9))
	var f := clampf(world.fuse / OrbitWorld.FUSE, 0.0, 1.0) if world.streak > 0 else 0.0
	if f <= 0.0:
		for k in 28:
			var a := TAU * k / 28.0 + _clock * 0.2
			BeadArt.bead(self, disc + Vector2.from_angle(a) * DISC, 5.2, _bead_tone(k))
	else:
		# the streak's FUSE, lit by each loop: the disc's ring of beads burning down from the top, a cord of amber
		# through the lit ones and a spark where it burns (the next loop before it is out pays the xN beside it)
		var a0 := -PI / 2.0
		var hot := _fuse_tone()
		draw_arc(disc, DISC, a0, a0 + TAU * f, 48, INK, 17.0, true)
		draw_arc(disc, DISC, a0, a0 + TAU * f, 48, hot, 9.0, true)
		for k in 28:
			var u := (k + 0.5) / 28.0
			var p := disc + Vector2.from_angle(a0 + TAU * u) * DISC
			if u < f:
				BeadArt.shiny(self, p, 6.4, hot)
			else:
				BeadArt.bead(self, p, 4.2, Color(0.32, 0.29, 0.44))
		var spark := disc + Vector2.from_angle(a0 + TAU * f) * DISC
		for k in 7:
			var ra := TAU * k / 7.0 + _clock * 6.0
			var l := 13.0 + 8.0 * absf(sin(_clock * 31.0 + k * 1.7))
			draw_line(spark + Vector2.from_angle(ra) * 5.0, spark + Vector2.from_angle(ra) * l, Color("ffd36b"), 3.5, true)
		BeadArt.dot(self, spark, 7.0 + 1.5 * sin(_clock * 40.0), Color("fff6d8"))
	var chain := world.chain.size()
	for k in mini(chain, 8):
		var p := disc + Vector2(-((mini(chain, 8) - 1) * 9.0) + k * 18.0, DISC + 18.0)
		BeadArt.shiny(self, p, 8.0, GOLD if chain >= 3 else CREAM)


## The sky dial round `dc`: his face, the ring of his way to the Sun Gate round it, his lights on a tab out of its right.
func _dial_at(dc: Vector2, t: float) -> Vector2:
	return dc + Vector2.from_angle(ARC0 + ARC * clampf(t, 0.0, 1.0)) * DIAL


func _draw_dial(dc: Vector2) -> void:
	var got := world.progress()
	# his lights' tab out of the dial's right (drawn first: the dial over its left end)
	var tab := Rect2(dc.x + 30.0, dc.y - 28.0, DIAL + 14.0 - 30.0 + 168.0, 56.0)
	dial_rect = Rect2(dc.x - DIAL - 14.0, 0.0, tab.end.x - (dc.x - DIAL - 14.0), dc.y + DIAL + 14.0)
	_tab_rect = tab
	dial_disc = Vector3(dc.x, dc.y, DIAL + 14.0)
	draw_style_box(_lives_box, tab)
	# its face: a see-through ink disc, a fine violet rim
	BeadArt.dot(self, dc, DIAL + 14.0, Color(INK, 0.55))
	BeadArt.dot(self, dc, DIAL - 10.0, Color(INK, 0.3))
	draw_arc(dc, DIAL + 14.0, 0.0, TAU, 64, Color(0.42, 0.36, 0.7, 0.9), 2.0, true)
	# the way: a thick ring, ink, the rest of the way dim violet, gold as far as he has come (round ends)
	draw_arc(dc, DIAL, ARC0, ARC0 + ARC, 48, INK, 20.0, true)
	draw_arc(dc, DIAL, ARC0, ARC0 + ARC, 48, Color(0.3, 0.26, 0.5), 12.0, true)
	if got > 0.0:
		draw_arc(dc, DIAL, ARC0, ARC0 + ARC * got, 40, GOLD, 12.0, true)
		BeadArt.dot(self, _dial_at(dc, 0.0), 6.0, GOLD)
	for k in 9:  # fine ticks across the ring, a dial's marks
		var dir := Vector2.from_angle(ARC0 + ARC * (k + 1) / 10.0)
		draw_line(dc + dir * (DIAL - 5.0), dc + dir * (DIAL + 5.0), Color(INK, 0.55), 2.0, true)
	BeadArt.bead(self, _dial_at(dc, 0.0), 11.0, Color("c8743a"))
	var sun := _dial_at(dc, 1.0)
	BeadArt.shiny(self, sun, 15.0, Color("ffb83a"))
	for k in 8:
		var a := TAU * k / 8.0 + _clock * 0.4
		draw_line(sun + Vector2.from_angle(a) * 14.0, sun + Vector2.from_angle(a) * 22.0, Color("ffb83a"), 3.0, true)
	for k in _chart_ancestors.size():
		var p := _dial_at(dc, _chart_ancestors[k])
		var awake := world.ancestor_awake[k] != 0
		OrbitView._star(self, p, 15.0, 5.5, 8, INK, 4.0)
		OrbitView._star(self, p, 15.0, 5.5, 8, Color("ffc94a") if awake else Color(0.48, 0.42, 0.72), 0.0)
	# his best: a pale tick across the way, BEST beside it, outside the dial (gone once he is past)
	if best > 0.05 and best < 0.999 and not _past_best:
		var dir := Vector2.from_angle(ARC0 + ARC * best)
		draw_line(dc + dir * (DIAL - 15.0), dc + dir * (DIAL + 15.0), Color(INK, 0.9), 9.0, true)
		draw_line(dc + dir * (DIAL - 13.0), dc + dir * (DIAL + 13.0), Color("dffcf8"), 4.0, true)
		var fb0: Font = Ui.font_slant
		var bt := tr("W3_BEST_MARK")
		var bs := fb0.get_string_size(bt, HORIZONTAL_ALIGNMENT_LEFT, -1, 19)
		var bp := dc + dir * (DIAL + 36.0) + Vector2(-bs.x * 0.5, 7.0)
		bp.x = clampf(bp.x, 8.0, get_rect().size.x - bs.x - 8.0)
		bp.y = maxf(bp.y, 22.0)
		draw_string_outline(fb0, bp, bt, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 8, INK)
		draw_string(fb0, bp, bt, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color("dffcf8"))
	BeadArt.shiny(self, _dial_at(dc, got), 12.0, CREAM)
	# in its middle, how far he has come
	var fp: Font = Ui.font_slant
	var pc := "%d%%" % (0 if world.state == OrbitWorld.State.READY else int(floor(got * 100.0)))
	var pw := fp.get_string_size(pc, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x
	draw_string_outline(fp, dc + Vector2(-pw * 0.5, 13.0), pc, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, 12, INK)
	draw_string(fp, dc + Vector2(-pw * 0.5, 13.0), pc, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, CREAM)
	# his lights on the tab: three of his faces (one lost pops, flashes red, goes grey, crossed out in red)
	for k in OrbitWorld.LIGHTS:
		var at := Vector2(dc.x + DIAL + 14.0 + 32.0 + k * 52.0, dc.y)
		var on := k < world.lights
		var since := _clock - float(_lost_at[k])
		var pop := 1.0 + (0.45 * exp(-since * 6.0) if since < 1.0 else 0.0)
		var red := clampf(1.0 - since / 0.6, 0.0, 1.0)
		var size := 44.0 * pop
		var tint := Color.WHITE if on else Color(0.5, 0.48, 0.62, 0.7)
		tint = tint.lerp(Color(1.0, 0.35, 0.35), red * 0.8)
		BeadArt.dot(self, at, size * 0.5 + 3.0, Color(INK, 0.9))
		draw_texture_rect(HEAD, Rect2(at - Vector2(size, size) * 0.5, Vector2(size, size)), false, tint)
		if not on:  # a bold red cross: "make lost lives clearly different"
			var x := size * 0.36
			for d in [Vector2(x, x), Vector2(x, -x)]:
				draw_line(at - d, at + d, INK, 11.0, true)
			for d in [Vector2(x, x), Vector2(x, -x)]:
				draw_line(at - d, at + d, OrbitView.DANGER, 6.0, true)


const DART_CLEAR := 120.0  ## a star-eater's edge dart keeps this far (HUD units) from his body (feet to hair)
const DART_RING := 50.0  ## (round 105) its ringed disc's own radius more: the disc keeps off his raised hand
const DART_STICK := 160.0  ## (round 105) the side a dart last slid to keeps it unless the other is this much nearer
const DART_SLIDE := 1400.0  ## (round 105) HUD units a second a dart slides to its new place (no jump)
var _dart_way := {}  ## (round 105) each star-eater's dart (by its index): the way it last slid off him along its edge
var _dart_at := {}  ## ... and where it was drawn, eased
var _dart_eased := 0.0  ## ... the clock when that last eased
const DART_PAD := 64.0  ## (recording review, pass 7) a dart's middle keeps this far from the top's plates ...
const DART_APART := 140.0  ## ... and two darts' middles this far apart (their ringed discs swell to 59: night between)
const DIVE_REACH := 160.0  ## (recording review, pass 8) the dive's prompt looks this far beyond its box for a dart
const DIVE_PAD := 12.0  ## (pass 9) ... keeps this far under the top's plates ...
const DIVE_SLIDE := 900.0  ## ... and slides there at this many HUD units a second


## Each star-eater near him but out of the frame: a red arrowhead in a hot glow at the frame's edge, pointing at it
## (the judges: "it sits half off-screen ... the threat can't be read at a glance").
## (the polish pass, round 10: one whose body already hung into the frame got an arrow too, over its own body; and a
## head as wide as long pointed nowhere: now a notched dart, longer than wide)
func _draw_beasts_away(safe: Rect2) -> void:
	var inner := safe.grow_individual(-40.0, -120.0, -40.0, -50.0)
	var mid := inner.get_center()
	var frame := get_rect().grow(-30.0)
	var dt := clampf(_clock - _dart_eased, 0.0, 0.1)
	_dart_eased = _clock
	var ways := {}
	var shown := {}
	var goals: Array[Vector2] = []
	for i in world.beasts.size():
		var b := world.beasts[i]
		if not b.alive:
			continue
		var p := world.beast_at(b)
		var far := p.distance_to(world.feet)
		if far > 1300.0:
			continue
		var q := stage_at + p * stage_k
		if frame.has_point(q) or _beast_seen(b):
			continue
		var d := q - mid
		var t := minf(inner.size.x * 0.5 / maxf(absf(d.x), 0.001), inner.size.y * 0.5 / maxf(absf(d.y), 0.001))
		var at := mid + d * minf(t, 1.0)
		if _coach_shown > 0.01 and _coach_key != "" and _coach_rect.grow(40.0).has_point(at):
			continue  # (under the tip's plate: tucked half under its end, or set beside it pointing into it, it misread)
		if _banner_rect.has_area() and _banner_rect.grow(40.0).has_point(at):
			at.y = _banner_rect.position.y - 64.0  # (the polish pass, round 30: over a goal's banner, clear of it)
		# (the polish pass, round 102: a star-eater just over the frame, he high in it: its dart and glow sat on his
		# head. It slides along its edge off him, pointing at the beast from there. Round 105: as he passed under it,
		# it jumped from one side of his head to the other and back from frame to frame, its ringed disc blinking on
		# and off: it keeps the side it slid to, and slides to a new place, never jumps)
		var on_side := absf(d.x) * inner.size.y > absf(d.y) * inner.size.x
		var slid := _off_him(at, inner, on_side, q, _dart_way.get(i, 0.0))
		ways[i] = slid[1]
		# (recording review, pass 7: several star-eaters round him and up to his left, a dart sat on the sky dial,
		# hiding how far he had come, another on the score, two on one another: one red blot. A dart drops under the
		# top's plates and steps along its edge off the darts already placed)
		# (placed where it is drawn, a step in from the edge: see the disc below)
		var box := Rect2(safe.position + Vector2(72.0, 72.0), safe.size - Vector2(144.0, 144.0))
		var goal: Vector2 = (slid[0] as Vector2).clamp(box.position, box.end)
		goal = _under_top(_off_darts(_under_top(goal), goals, on_side, _dart_at.get(i, q), box))
		goals.append(goal)
		at = _dart_at[i].move_toward(goal, DART_SLIDE * dt) if _dart_at.has(i) else goal
		shown[i] = at
		var dir := (q - at).normalized()
		var side := dir.orthogonal()
		var near := 1.0 - clampf((far - 500.0) / 800.0, 0.0, 1.0)
		var pulse := 1.0 + (0.18 if b.pounce else 0.08) * sin(_clock * (14.0 if b.pounce else 6.0))
		# (the polish pass, round 17: on a stone at the frame's edge the red dart was lost in its painted face; slid
		# along the edge off the stone it no longer pointed out of the frame and lost more: it keeps its place, a step
		# in from the edge, on a disc of night sky ringed in its red. Round 113: that disc came in only as it neared a
		# stone, see-through on the way, the dart stepping in with it: a bare dart one frame, a ringed one a step
		# away the next. Now always on its disc, a step in (72: at 62 its swelling ring all but touched the edge), solid)
		at = at.clamp(safe.position + Vector2(72.0, 72.0), safe.end - Vector2(72.0, 72.0))
		BeadArt.glow(self, at, 70.0 * pulse, Color(OrbitView.HEAT, 0.5 + 0.4 * near))
		draw_circle(at + dir * 6.0, 50.0 * pulse, Color(INK, 0.88))
		draw_arc(at + dir * 6.0, 50.0 * pulse, 0.0, TAU, 40, Color(OrbitView.DANGER, 0.85), 4.0, true)
		var tip := at + dir * 34.0 * pulse
		var dart := PackedVector2Array([tip, at - dir * 20.0 * pulse + side * 22.0 * pulse, at - dir * 6.0 * pulse,
				at - dir * 20.0 * pulse - side * 22.0 * pulse])
		draw_colored_polygon(PackedVector2Array([tip + dir * 9.0, at - dir * 27.0 * pulse + side * 30.0 * pulse,
				at - dir * 12.0 * pulse, at - dir * 27.0 * pulse - side * 30.0 * pulse]), Color(INK, 0.9))
		draw_colored_polygon(dart, Color(OrbitView.DANGER, 0.6 + 0.4 * near))
	_dart_way = ways
	_dart_at = shown


## [`at` slid along the frame's edge it sits on (`on_side`: the left or right edge) until it is clear of him
## (_clear_of_him), the way it slides] : the way that moves it least, `keep` (the way it slid last) unless the other
## is DART_STICK nearer, toward `q` (the beast) on a tie; [`at`, `keep`] if he is clear of it already (or no way is).
func _off_him(at: Vector2, inner: Rect2, on_side: bool, q: Vector2, keep: float) -> Array:
	if _clear_of_him(at):
		return [at, keep]
	var along := Vector2.DOWN if on_side else Vector2.RIGHT
	var toward := signf((q - at).dot(along))
	var best := [at, keep]
	var best_cost := INF
	for way in [1.0, -1.0]:
		var p := at
		var clear := false
		for i in 60:
			p += along * way * 8.0
			if not inner.grow(1.0).has_point(p):
				break
			if _clear_of_him(p):
				clear = true
				break
		if not clear:
			continue
		var cost := at.distance_to(p) - (DART_STICK if way == keep else 0.0) - (0.5 if way == toward else 0.0)
		if cost < best_cost:
			best = [p, way]
			best_cost = cost
	return best


## Where the dive's prompt is drawn: the middle of its chevrons, beside him on its side, dropped under the top's plates.
func _dive_place() -> Vector2:
	return hero_at + Vector2(150.0 * _dive_side, -40.0 + _dive_drop)


## What its chevrons cover when their middle is `at` (three, sliding down) ...
func _dive_chevrons(at: Vector2) -> Rect2:
	return Rect2(at.x - 42.0, at.y - 60.0, 84.0, 132.0)


## ... and its words under them, kept inside the safe area.
func _dive_words(at: Vector2) -> Rect2:
	var room := _safe_rect()
	var tw := Ui.font_slant.get_string_size(tr("W3_DIVE_NOW"), HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
	return Rect2(clampf(at.x - tw * 0.5, room.position.x + 4.0, room.end.x - tw - 4.0), at.y + 64.0, tw, 64.0)


## The top's plates the dive's prompt keeps off: the sky dial, his lights' tab, the score's disc with its pill, its
## thread's beads and the pause button.
func _dive_plates() -> Array[Rect2]:
	var disc := _score.position + _score.size * 0.5
	var sx := disc.x - DISC - 100.0
	return [Rect2(dial_disc.x - dial_disc.z, 0.0, dial_disc.z * 2.0, dial_disc.y + dial_disc.z), _tab_rect,
			Rect2(sx, 0.0, get_rect().size.x - sx, disc.y + DISC + 26.0)]


## How far the dive's prompt drops on `side` of him to sit clear of the top's plates, 0 where it is clear beside him
## (recording review, pass 9: he high in the frame, falling into the night, its chevrons came within 5 units of the
## score's pill; nothing kept them off it, and on a tablet the score's plates span the right half of the top).
func _dive_drop_for(side: float) -> float:
	var from := hero_at + Vector2(150.0 * side, -40.0)
	var at := from
	for r in _dive_plates():
		var plate := r.grow(DIVE_PAD)
		if plate.intersects(_dive_chevrons(at)):
			at.y = plate.end.y + 60.0
		if plate.intersects(_dive_words(at)):
			at.y = plate.end.y - 64.0
	return at.y - from.y


## Where the dive's prompt would sit beside him on `side` (1: his right, -1: his left), its words not yet kept in.
func _dive_box(side: float) -> Rect2:
	var tw := Ui.font_slant.get_string_size(tr("W3_DIVE_NOW"), HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
	var at := hero_at + Vector2(150.0 * side, -40.0 + _dive_drop_for(side))
	return Rect2(at.x - tw * 0.5, at.y - 60.0, tw, 190.0)


## The side of him for the dive's prompt: his right, unless it would leave the safe area there or sit on a star-eater's
## dart (recording review, pass 8: on a tablet, he drifting near the right edge, its chevrons slid down a dart's disc
## and its words ran to the screen's edge) and his left would not. Out of the safe area at both sides (a tablet's
## narrow field), the side where it is less far out.
func _dive_side_free() -> float:
	var room := _safe_rect()
	var best := 1.0
	var least := INF
	for side: float in [1.0, -1.0]:
		var box := _dive_box(side)
		var out := box.end.x - room.end.x if side > 0.0 else room.position.x - box.position.x
		var cost := 2.0 + clampf(out / DIVE_REACH, 0.0, 0.9) if out > 0.0 else 0.0
		# (he drifts on across the screen while it shows, toward the darts at that edge: the test reaches further out)
		var reach := box.grow_individual(64.0 + (DIVE_REACH if side < 0.0 else 0.0), 64.0,
				64.0 + (DIVE_REACH if side > 0.0 else 0.0), 64.0)
		for at: Vector2 in _dart_at.values():
			if reach.has_point(at):
				cost += 1.0
				break
		if cost < least - 0.001:
			least = cost
			best = side
	return best


## `at` dropped straight down until a dart's ringed disc there is clear of the top's plates: the sky dial, his lights'
## tab, the score's disc with its pill, its thread's beads and the pause button.
func _under_top(at: Vector2) -> Vector2:
	var dc := Vector2(dial_disc.x, dial_disc.y)
	var reach := dial_disc.z + DART_PAD
	if at.distance_to(dc) < reach:
		at.y = dc.y + sqrt(reach * reach - (at.x - dc.x) * (at.x - dc.x))
	var disc := _score.position + _score.size * 0.5
	var sx := disc.x - DISC - 100.0
	for r: Rect2 in [_tab_rect, Rect2(sx, 0.0, get_rect().size.x - sx, disc.y + DISC + 26.0)]:
		if r.grow(DART_PAD).has_point(at):
			at.y = r.end.y + DART_PAD
	return at


## `at` stepped along its edge (`on_side`: the left or right one) until it is DART_APART from each dart already
## placed (`placed`): to the side of that dart `was` lies on (where this dart was drawn last, so it never hops from
## one side to the other), the other side if that leaves `box` (where a dart may be drawn).
func _off_darts(at: Vector2, placed: Array[Vector2], on_side: bool, was: Vector2, box: Rect2) -> Vector2:
	var along := Vector2.DOWN if on_side else Vector2.RIGHT
	var room := box.grow(1.0)
	for n in 2:
		for p in placed:
			if at.distance_to(p) >= DART_APART:
				continue
			var across := (at - p).dot(along.orthogonal())
			var step := sqrt(maxf(DART_APART * DART_APART - across * across, 0.0))
			var way := signf((was - p).dot(along))
			if way == 0.0:
				way = 1.0
			var base := p + along.orthogonal() * across
			at = base + along * way * step if room.has_point(base + along * way * step) else base - along * way * step
	return at


## Whether a dart at `p` is DART_CLEAR from his body, its ringed disc's DART_RING more.
func _clear_of_him(p: Vector2) -> bool:
	return _gap_to_him(p) >= DART_CLEAR + DART_RING


func _gap_to_him(p: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, hero_feet, hero_hair))


## How much of the screen's foot the goal's banner holds now, his gap over it included (0 with none): the camera
## keeps his feet over it. (the polish pass, round 30: low in the frame he stood on its words, his red X under it)
func banner_room() -> float:
	if _banners.is_empty():
		return 0.0
	return get_rect().size.y - (_safe_rect().end.y - 96.0) + BANNER_GAP


## Whether a good part of a star-eater's body is in the frame (4 of 10 points over its body: a sliver of its flames at
## the edge is not; its head and mane are).
func _beast_seen(b: OrbitWorld.Beast) -> bool:
	var up := Vector2.from_angle(b.ang)
	var along := up.orthogonal() * OrbitView.BEAST_LONG
	var feet := world.beast_at(b)
	var view := get_rect().grow(-12.0)
	var seen := 0
	for h in [0.15, 0.4]:
		for t in [-0.4, -0.2, 0.0, 0.2, 0.4]:
			if view.has_point(stage_at + (feet + up * h * OrbitView.BEAST_LONG + along * t) * stage_k):
				seen += 1
	return seen >= 4


## The new weaver's next step, as a string key ("" for none): leap on, come back onto the thread, close it; once he
## has woven, loop the sleeping stars.
func _coach_line() -> String:
	var w := world
	if not _coach or w.state != OrbitWorld.State.RUNNING or not _banners.is_empty() or _dive_shown > 0.05:
		return ""
	# (the polish pass, round 21: at the first touch it came in as the start card faded, its words under the card's
	# last goal; it waits for the card to be gone, 0.2 s, then comes in quick)
	if w.time < 0.2:
		return ""
	# (the polish pass, round 18: swinging over it he stepped in and out of its margin, and the line, sinking as it
	# faded, stepped out of his way and came back: it hung half drawn for a second, his red X over its words. Now its
	# margin is measured where it rests, and once it has stepped aside it stays away 0.8 s.)
	var under := _coach_rect.grow(70.0)
	var away := _coach_rect.has_area() and (under.has_point(hero_at) or _coach_rect.grow(30.0).has_point(hero_hair))
	# (hung under a stone low in the frame, his hair met its top: he looked cut off)
	for b in w.beasts:
		if b.alive and _coach_rect.has_area() and under.has_point(stage_at + w.beast_at(b) * stage_k):
			away = true
	if away:
		_coach_hold = _clock + 0.8
	if _clock < _coach_hold:
		return ""
	var n := w.chain.size()
	if n >= 3:
		return "W3_COACH_3"
	if n == 2:
		return "W3_COACH_2"
	if w.streak > 0:
		return "W3_COACH_5"
	if w.woven.is_empty():
		return "W3_COACH_1"
	return "W3_COACH_4" if w.stars() < w.ancestors.size() else ""


## The screen's edges glowing in `col`, clear over the play. (The recordings' fourth pass: four bands fading straight
## inward, mitred, read as a ruled frame with a crease at each corner: now Savanna's soft glow of a blow, round the
## picture's corners.)
func _edges(col: Color) -> void:
	draw_texture_rect(Fx.edge_texture(), Rect2(Vector2.ZERO, size), false, col)


static func _bead_tone(k: int) -> Color:
	return OrbitView.BEAD_TONES[k % OrbitView.BEAD_TONES.size()]
