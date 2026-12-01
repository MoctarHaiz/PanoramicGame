class_name Hud
extends Control
## The game's heads-up display, inside the safe area, over a soft shade along the top that sets it apart from the
## vine. Inked, as the menu and the panels (the user, 2026-11-13: "the A, inked gold, but with the RED play in the C,
## bold action", then for the panels "C", no box, ink brush; and: "from now, choose the best option"): flat shapes in a
## thick ink line with a hard ink drop under them, nothing glossy (it was navy glass pills in a gold rim with glossy
## hearts: the last of the older kit, beside a flat red PLAY). One family, each piece on the same dark leaning base in
## a thin line (the lives and the counter on the pause button's quiet plate: _plate_under):
## - lives on the left: three flat red hearts, a darker band across their foot (a cel shade), a white tick of light;
##   a lost one flashes, cracks in two and its halves fall, leaving its place a dark heart in a thin gold line; the
##   last one beats when it is all that is left;
## - the way home in the middle: a leaning bar (the red plates' lean), dark in an ink line and a thin gold one,
##   filling with flat gold as the level scrolls (a lit gold start ahead of his face from the first step: UI r23,
##   near 0 % an empty bar "read as broken"), Panoramic's face in a flat gold ring riding its tip, a cream house past
##   its end;
## - the Red Bobs on the right (counted the moment one is taken, the counter punching and flashing): the Red Bob and
##   the count in leaning cream numbers, inked; and the pause button, a dark leaning plate in a thin gold line (the
##   panels' quiet plate).
## Every piece stays solid (a HUD held half see-through, or gone for seconds, reads as broken).

signal pause_pressed

const ROW_HEIGHT := 60.0
const BOB_ICON := 46.0  ## size of the Red Bob on the counter
const GEM_ICON := "res://assets/art/bob/icon.png"  ## art's ruby icon for the counter, when it is there
const TRACK_W := 300.0
const HEART := 40.0
const INK := Color("140607")  ## the kit's ink: every outline (SlantStyle.ink)
const DARK := Color("1c1310")  ## an empty place: the bar not yet run, a lost heart (the quiet plate's face)
const DROP := Vector2(1.5, 3.0)  ## the hard ink drop under every piece
const PLATE_PAD := 9.0  ## the plate under the lives and the counter reaches this far past them, left and right

var world: World
var _hearts: Array[Control] = []
var _count_box: Control
var _number: DisplayText
var _bob_icon: TextureRect
var _track: _Track
var _pause: JuicyButton
var _shown_bobs := -1
var _shown_lives := -1
var _in_flight := 0  # Red Bobs on their way to the counter (counted when they land)
## (polish round 98, the round 97 judge: "the counter and ×N badge barely react") a knock-out's or a spirit's Red Bobs
## are counted by the world at the blow, but the counter shows each as it lands: it ticks up with every one, a bump and
## a light at each, where it jumped at the blow, before they flew (a single Red Bob taken still counts at once)
var _owed := 0  # burst Red Bobs the world counted, still flying to the counter
var _owed_until := 0.0
const OWED_LAST := 2.5  # (one that never lands, the screen left with it in the air, is shown after this)
## The counter lights up at most once in LIGHT_GAP seconds, taking or landing (polish round 33: a string of Red Bobs
## lit it once each and the added lights stacked: a white disc over the gem, a halo over the sky)
const LIGHT_GAP := 0.14
var _taken_lit := -1.0
var _landed_lit := -1.0
var _fx: Node2D  # effects (the Fx kit is sized for a 1280-tall design: drawn at half size)
var _clock := 0.0
var _lives_box: Control
var _hero_rect := Rect2()  # where Panoramic is on screen (game_screen sets it every frame)


func setup(w: World) -> void:
	world = w
	name = "Hud"  # (perf.tscn --hide=Hud measures what it costs)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shelf := TextureRect.new()  # a soft shade along the top: the HUD's band reads apart from the vine
	var g := GradientTexture2D.new()
	g.fill_from = Vector2(0.5, 0.0)
	g.fill_to = Vector2(0.5, 1.0)
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color(0.05, 0.0, 0.03, 0.3))
	g.gradient.set_color(1, Color(0.05, 0.0, 0.03, 0.0))
	shelf.texture = g
	shelf.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shelf.stretch_mode = TextureRect.STRETCH_SCALE
	shelf.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	shelf.custom_minimum_size.y = ROW_HEIGHT + 34.0
	shelf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shelf.name = "HudShelf"
	add_child(shelf)
	var area := SafeArea.new(false, 12.0)
	add_child(area)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_theme_constant_override(&"separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.add_child(row)

	# lives
	var hearts := HBoxContainer.new()
	hearts.add_theme_constant_override(&"separation", 0)
	hearts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hearts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for i in World.LIVES:
		var slot := Control.new()  # its empty place under each heart
		slot.custom_minimum_size = _Heart.room(HEART)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(_Heart.new(HEART, false))
		var h := _Heart.new(HEART, true)
		h.pivot_offset = h.size / 2
		slot.add_child(h)
		hearts.add_child(slot)
		_hearts.append(h)
	_lives_box = hearts
	_lives_box.name = "HudLives"
	_plate_under(_lives_box)
	var lead := Control.new()  # the lives' plate reaches past them: its end stays inside the row's margin (the row's separation is the rest)
	lead.custom_minimum_size = Vector2(maxf(_plate_reach() - 12.0, 0.0), 0)
	lead.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lead)
	row.add_child(_lives_box)

	var middle := CenterContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(middle)
	_track = _Track.new()
	_track.name = "HudTrack"
	middle.add_child(_track)
	# (2026-11-15, the camp fires, and blind round j9_2: "CAMP FIRE! sits mid-screen beside the hero's head: move it
	# under the top HUD at half the size") each camp fire is a flame on the way home, where his face reaches it as he
	# lights it; the notice shows under the bar
	for c: int in w.camps():
		_track.camps.append(clampf(((c + 0.5) * Level.TILE - World.MAX_X) / World.SCROLL_END, 0.0, 1.0))
	_track.lit = w.camp
	if w.level.moon:
		_track.ghost_tex = load(GhostView.BODY_PATH)
	_track._lit_clock = 9.0  # (a run gone on from a camp: its flame burns, it doesn't flare)
	w.camp_lit.connect(_camp_lit)

	_count_box = _counter()
	_count_box.name = "HudCount"
	_count_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_plate_under(_count_box)
	row.add_child(_count_box)
	var gap := Control.new()  # the counter never crowds the pause button
	gap.custom_minimum_size = Vector2(14, 0)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(gap)
	_pause = _pause_button(ROW_HEIGHT)
	_pause.name = "HudPause"
	_pause.pressed.connect(pause_pressed.emit)
	row.add_child(_pause)
	_fx = Node2D.new()
	_fx.scale = Vector2.ONE * 0.5
	add_child(_fx)
	refresh()


## The quiet plate under `box` (Ui.plate_style: the pause button's, as tall), drawn by the box itself under what it
## holds: dark, leaning, in a gold frame, on a hard ink drop (the painting is under it: the pieces of the HUD each
## stand off it by the same drop). Blind round 24, of the HUD: "five unrelated pieces ... with no common
## base", in the fight "printed straight onto busy pale pink rock": the lives and the counter stand on the plate the
## pause button is, beside the bar's dark rail: four leaning dark pieces in a thin line. (A stroke of the panels'
## brushed ink under them, tried first, won the check of the HUD alone, 6.3 to 7.6 in the fight, but lost the whole
## frame under the vine: "murky smudges on a dark canopy that add visual noise", "The ragged plates on the left and
## right are not echoed by the way-home bar".)
func _plate_under(box: Control) -> void:
	var plate := Ui.plate_style(false, ROW_HEIGHT)
	plate.drop = DROP
	var reach := _plate_reach()
	box.draw.connect(func() -> void:
		box.draw_style_box(plate, Rect2(-reach, (box.size.y - ROW_HEIGHT) * 0.5, box.size.x + reach * 2.0, ROW_HEIGHT)))


## How far a plate reaches past what it holds, left and right (units): its pad, and half its lean (what it holds in
## the middle of its leaning face).
func _plate_reach() -> float:
	return PLATE_PAD + ROW_HEIGHT * Ui.plate_style(false, ROW_HEIGHT).slant * 0.5


## The Red Bob counter: the Red Bob, then the count in leaning cream numbers, inked, with a hard ink drop (no plate).
func _counter() -> Control:
	_bob_icon = TextureRect.new()
	# art's ruby icon when there is one, else the Red Bob's own picture
	_bob_icon.texture = load(GEM_ICON) if ResourceLoader.exists(GEM_ICON) else BobView.texture()
	_bob_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bob_icon.custom_minimum_size = Vector2(BOB_ICON, BOB_ICON) * 1.2
	_bob_icon.size = _bob_icon.custom_minimum_size
	_bob_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bob_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_number = Ui.display_text("000", 42, Ui.BONE, INK)
	_number.font = Ui.font_slant
	_number.outline_width = 4.0
	_number.depth = DROP.y
	_number.depth_colour = INK
	_number.shadow = Color(0, 0, 0, 0)
	_number.align = HORIZONTAL_ALIGNMENT_LEFT
	_number.refresh()
	var holder := Control.new()  # as wide as three digits (the pause button never moves), the count against the Bob
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var need := _number.get_combined_minimum_size()
	holder.custom_minimum_size = Vector2(need.x + 4.0, ROW_HEIGHT - 8.0)
	_number.position = Vector2(0.0, (holder.custom_minimum_size.y - need.y) / 2.0)
	_number.size = need
	holder.add_child(_number)
	var box := HBoxContainer.new()
	box.add_theme_constant_override(&"separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_bob_icon)
	box.add_child(holder)
	return box


## The pause button: the panels' quiet plate (dark, leaning, in a gold frame) on the HUD's hard drop, a cream pause
## sign inked and dropped as the bar's house is (by the check of the framed plates: "The pause bars are flat cream with
## no bevel or outline, so they look lighter than the heavy frame around them").
func _pause_button(side: float) -> JuicyButton:
	var b := Ui.plate_button("", Vector2(side * 1.22, side))
	for state in [&"normal", &"hover"]:
		(b.get_theme_stylebox(state) as SlantStyle).drop = DROP
	var sign := Ui.bold_icon("pause-fill", side * 0.62, Ui.BONE, INK)
	sign.outline_width = 3.0
	sign.depth = DROP.y
	b.content.add_child(sign)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


func _process(delta: float) -> void:
	_clock += delta
	# the last heart beats
	if world and world.lives == 1 and _hearts.size() > 0:
		var t := fposmod(_clock, 0.9)
		var beat := maxf(sin(t / 0.16 * PI), 0.0) if t < 0.16 else (maxf(sin((t - 0.2) / 0.14 * PI), 0.0) * 0.6 if t < 0.34 else 0.0)
		_hearts[0].scale = Vector2.ONE * (1.0 + 0.16 * beat)


## The run is over: the HUD leaves in a blink, sliding up out of the screen whole and solid, never held half
## see-through. (polish round 52: it faded as it slid 110 px, so its plates showed as ghosts over the results; now it
## goes as far as its row reaches, the safe area's top included, and needs no fade)
func leave() -> void:
	set_process(false)
	var away := Device.insets().y + 12.0 + ROW_HEIGHT + 60.0
	var t := create_tween()
	t.tween_property(self, "position:y", -away, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.tween_callback(hide)  # gone, not waiting above the screen (nor catching a tap)


## Where Panoramic is on screen (game_screen sets it every frame).
func hero_at(r: Rect2) -> void:
	_hero_rect = r


func refresh() -> void:
	if _owed > 0 and _clock > _owed_until:
		_owed = 0
		_gain_fold()
	if _streak_waits and _owed == 0:
		_streak_fold(GAIN_HOLD)  # (the last of a blow's Red Bobs has landed: with its "+N")
	var bobs := world.bobs - _owed  # New: counted the moment it is taken (the flier is decoration), a burst's as it lands
	if bobs != _shown_bobs:
		var bumped := _shown_bobs >= 0 and bobs > _shown_bobs
		_shown_bobs = bobs
		_number.text = str(bobs)
		if bumped:
			# (the owner's recording, 2026-11-20: at 1.4 and 1.3 the gem swelled over the first digit and past its plate's
			# frame, the digits into the gem) a beat inside the plate
			_bump(_bob_icon, 1.2)
			_bump(_number, 1.14)
			if _clock - _taken_lit >= LIGHT_GAP:
				_taken_lit = _clock
				_glow_at(_count_box.get_global_rect(), Color(1, 0.85, 0.45, 0.6), 1.3, true)  # behind: the gem stays crisp
	if world.lives != _shown_lives:
		if _shown_lives > world.lives:
			for i in range(maxi(world.lives, 0), mini(_shown_lives, _hearts.size())):
				_lose_heart(_hearts[i])
		elif _shown_lives < 0:
			for i in _hearts.size():
				_hearts[i].visible = i < world.lives
		_shown_lives = world.lives
	_track.progress = world.progress()
	if _track.ghost_tex:
		_track.ghost = world.ghost_gap / World.GHOST_MAX if world.ghost_awake and world.state != World.State.WON else -1.0


const HALF_FALL := 0.42  ## seconds a lost heart's halves fall, spinning
const HALF_SHRINK := 0.16  ## the end of that fall: they shrink away whole (no fade)

## A heart lost: it swells in a flash of white light, cracks in two, and the halves fall away
## spinning while a red light flashes over the lives; its place stays, a dark heart in a gold line.
func _lose_heart(h: Control) -> void:
	var slot := h.get_parent() as Control
	_glow_at(h.get_global_rect(), Color(1, 0.95, 0.85, 0.95), 1.6)
	_glow_at(_lives_box.get_global_rect(), Color(1, 0.15, 0.1, 0.7), 1.0)
	var t := h.create_tween()
	t.tween_property(h, "scale", Vector2.ONE * 1.4, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_callback(func() -> void:
		h.visible = false
		h.scale = Vector2.ONE
		for side: float in [-1.0, 1.0]:  # the two halves
			var half := Control.new()
			half.clip_contents = true
			half.mouse_filter = Control.MOUSE_FILTER_IGNORE
			half.size = Vector2(h.size.x / 2, h.size.y)
			half.position = h.position + Vector2(0.0 if side < 0 else h.size.x / 2, 0)
			half.pivot_offset = Vector2(h.size.x / 2 if side < 0 else 0.0, h.size.y)
			var copy := _Heart.new(HEART, true)
			copy.position = Vector2(0.0 if side < 0 else -h.size.x / 2, 0)
			half.add_child(copy)
			slot.add_child(half)
			# (the polish pass, round 83) the halves stay solid and red as they fall, then shrink away whole: they darkened
			# and faded out together, two see-through maroon smudges hanging under the plate over the sky for half a second
			var f := half.create_tween().set_parallel(true)
			f.tween_property(half, "rotation", side * 1.1, HALF_FALL).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			f.tween_property(half, "position", half.position + Vector2(side * 18.0, 70.0), HALF_FALL).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			f.tween_property(half, "scale", Vector2.ZERO, HALF_SHRINK).set_delay(HALF_FALL - HALF_SHRINK).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
			f.chain().tween_callback(half.queue_free))


const CAMP_HOLD := 0.8  ## seconds the camp fire's notice stays, once in

## He lit camp fire `i`: its flame on the bar flares, and "Camp fire!" shows under the bar on a small quiet plate (a
## checkpoint in the HUD's band, not a callout in the fight), then soon goes (round 37, j9_12: "the CAMP FIRE! banner
## pops up top-centre while the hero is mid-jump"; "make it smaller and have it fade out within about a second": it was
## at 56 and 34 for 1.5 s; under the hearts it lost, "clutter by the hearts").
func _camp_lit(i: int) -> void:
	_track.lit = i
	var origin := get_global_rect().position
	var at := _track.get_global_rect().position + _track.camp_point(i)
	_glow_at(Rect2(at - Vector2(26, 30), Vector2(52, 52)), Color(1.0, 0.55, 0.15, 0.9), 2.4)
	var pill := PanelContainer.new()
	var plate := Ui.plate_style(false, 46.0)
	plate.drop = DROP
	plate.content_margin_left = 22.0
	plate.content_margin_right = 24.0
	plate.content_margin_top = 5.0
	plate.content_margin_bottom = 8.0
	pill.add_theme_stylebox_override(&"panel", plate)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var word := Ui.label(tr("CAMP"), 28, Ui.BONE, Ui.font_strong)
	word.add_theme_color_override(&"font_outline_color", INK)
	word.add_theme_constant_override(&"outline_size", 8)
	pill.add_child(word)
	add_child(pill)
	pill.reset_size()
	var bar := _track.get_global_rect()
	var top := bar.end.y + 14.0 - origin.y  # (j9_9: "keep the CAMP FIRE! banner from touching the progress bar": it was 4)
	pill.position = Vector2(bar.get_center().x - origin.x - pill.size.x / 2.0, top)
	_notice_show(pill, CAMP_HOLD)


const NOTICE_Z := 1  ## the notices under the bar: over the HUD's own plates (the HUD itself is over the Red Bobs in flight)
const NOTICE_IN := 0.18
const NOTICE_OUT := 0.14

## A notice under the bar (the camp fire's, the Great Ghost's), placed: it unfolds down out of the bar, holds `hold`
## seconds and folds back up into it, solid all the while, over the Red Bobs flying past it to the counter (polish
## round 42: a Red Bob and its streak crossed "CAMP FIRE!" on their way up; it faded in and out, a see-through plate in
## a quarter of its frames, the faded ghost the judges mark down, as the xN badge's in round 34).
func _notice_show(pill: Control, hold: float) -> void:
	pill.z_index = NOTICE_Z
	var fit := pill.scale.x
	pill.pivot_offset = Vector2(pill.size.x / 2.0, 0.0)
	pill.scale = Vector2(fit, 0.0)
	var t := pill.create_tween()
	t.tween_property(pill, "scale:y", fit, NOTICE_IN).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(hold)
	t.tween_property(pill, "scale:y", 0.0, NOTICE_OUT).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void:
		_notices.erase(pill)
		pill.queue_free())
	pill.set_meta(&"tween", t)
	_notices.append(pill)
	if _notices_held:
		pill.visible = false
		t.pause()


var _notices: Array[Control] = []  # the notices up
var _notices_held := false
var _hold_id := 0

## (the recordings' review, 2026-11-20: in world 2 the dive's lesson came while the Great Ghost's notice was up: the
## lesson's card stands where the notices do, under the bar, and lay over it, two plates one on the other, the
## notice's words cut) While a lesson holds the world, a notice waits out of sight, its time stopped; it comes back,
## with what was left of its time, when the lesson is over.
func hold_notices(on: bool, after := 0.0) -> void:
	_hold_id += 1
	if not on and after > 0.0:
		# a lesson's card shrinks away over a tenth of a second, and the next lesson may follow at once: the notices
		# come back once the card is gone, and only if no lesson took its place
		var id := _hold_id
		get_tree().create_timer(after).timeout.connect(func() -> void:
			if id == _hold_id:
				hold_notices(false))
		return
	_notices_held = on
	for pill in _notices:
		if not is_instance_valid(pill):
			continue
		pill.visible = not on
		var t: Tween = pill.get_meta(&"tween")
		if t and t.is_valid():
			if on:
				t.pause()
			else:
				t.play()


const GHOST_HOLD := 1.2  ## seconds the Great Ghost's notice stays, once in (GHOST_HINT_HOLD the first time, with its hint)
const GHOST_HINT_HOLD := 2.6

## (world 2) The Great Ghost rose: its name under the bar on a plate in its own teal, and the first time what keeps it
## back (the polish pass, round 3: a callout across the middle of the screen hid a bandit coming at him and the Red
## Bobs he was reaching for; in the HUD's band, like the camp fire's notice, nothing of the play is covered).
func ghost_woke(hint: bool) -> void:
	var pill := PanelContainer.new()
	var plate := Ui.plate_style(false, 46.0)
	plate.drop = DROP
	plate.content_margin_left = 24.0
	plate.content_margin_right = 26.0
	plate.content_margin_top = 4.0
	plate.content_margin_bottom = 9.0
	pill.add_theme_stylebox_override(&"panel", plate)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lines := VBoxContainer.new()
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_theme_constant_override(&"separation", 0)
	var word := Ui.label(tr("GHOST_WAKES"), 32, Color("e6fffa"), Ui.font_strong)
	word.add_theme_color_override(&"font_outline_color", INK)
	word.add_theme_constant_override(&"outline_size", 8)
	lines.add_child(word)
	if hint:
		var why := Ui.label(tr("GHOST_HINT"), 21, Color("9ff0dd"), Ui.font_body_bold)
		why.add_theme_color_override(&"font_outline_color", INK)
		why.add_theme_constant_override(&"outline_size", 6)
		lines.add_child(why)
	pill.add_child(lines)
	add_child(pill)
	pill.reset_size()
	var origin := get_global_rect().position
	var bar := _track.get_global_rect()
	var room := get_viewport_rect().size.x - 32.0
	var fit := minf(1.0, room / pill.size.x)
	var top := bar.end.y + 14.0 - origin.y
	pill.pivot_offset = Vector2(pill.size.x / 2.0, 0.0)
	pill.scale = Vector2.ONE * fit
	var cx := clampf(bar.get_center().x - origin.x, 16.0 + pill.size.x * fit / 2.0, room + 16.0 - pill.size.x * fit / 2.0)
	pill.position = Vector2(cx - pill.size.x / 2.0, top)
	_notice_show(pill, GHOST_HINT_HOLD if hint else GHOST_HOLD)


const STREAK_GAP := 10.0  ## units between the streak's plate and the counter's
const STREAK_OUT := 0.14  ## seconds the streak's plate takes to fold away into the counter's side

## A streak of `n` Red Bobs in a row: "×N" beside the counter on a small quiet plate, swelling as it grows (the tier's
## colour on its rim), gone once the streak rests. Fx.STREAK_TIERS.
var _streak_plate: PanelContainer
var _streak_word: Label
var _streak_tween: Tween


func streak(n: int) -> void:
	var colour: Color = Fx.STREAK_TIERS[clampi((n - 2) / 2, 0, Fx.STREAK_TIERS.size() - 1)]
	if not is_instance_valid(_streak_plate):
		_streak_plate = PanelContainer.new()
		var plate := Ui.plate_style(false, 50.0)
		plate.drop = DROP
		plate.content_margin_left = 14.0
		plate.content_margin_right = 16.0
		plate.content_margin_top = 0.0
		plate.content_margin_bottom = 2.0
		_streak_plate.add_theme_stylebox_override(&"panel", plate)
		_streak_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_streak_word = Ui.label("x2", 38, Ui.BONE, Ui.font_slant)  # (round 35, j9_11: "the ×4 badge is tiny": was 26)
		_streak_word.add_theme_color_override(&"font_outline_color", INK)
		_streak_word.add_theme_constant_override(&"outline_size", 9)
		_streak_plate.add_child(_streak_word)
		add_child(_streak_plate)
	_streak_word.text = "x%d" % n
	_streak_word.add_theme_color_override(&"font_color", Ui.BONE if n < 4 else colour)
	_streak_plate.reset_size()
	var box := _count_box.get_global_rect()
	var origin := get_global_rect().position
	# (round 36, j9_12: "the ×4 tile overlaps the gems: dock the multiplier next to the counter": it was under it, in
	# the play) in the HUD's row, just left of the counter, swelling from its right edge
	# (between the way home's house and the counter: where that is narrower than the plate, as on a tablet, smaller)
	var room := box.position.x - _track.get_global_rect().end.x - STREAK_GAP * 2.0
	var fit := clampf(room / _streak_plate.size.x, 0.6, 1.0)
	_streak_plate.position = Vector2(box.position.x - _streak_plate.size.x - STREAK_GAP,
			box.get_center().y - _streak_plate.size.y / 2.0) - origin
	_streak_plate.pivot_offset = Vector2(_streak_plate.size.x, _streak_plate.size.y / 2.0)
	_streak_plate.modulate.a = 1.0
	_streak_waits = false
	_streak_fit = fit
	if _streak_tween:
		_streak_tween.kill()
	_streak_tween = _streak_plate.create_tween()
	_streak_tween.tween_property(_streak_plate, "scale", Vector2.ONE * 1.22 * fit, 0.06).from(Vector2.ONE * 0.8 * fit)
	_streak_tween.tween_property(_streak_plate, "scale", Vector2.ONE * fit, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_streak_tween.tween_interval(0.7)
	_streak_tween.tween_callback(_streak_rest)


## (the polish pass, round 106, the round 99 judge: "The streak badge "X6" goes dim and then vanishes while the orbs are
## still arriving, which looks like the streak dropped") a run's xN rests on while a blow's Red Bobs are still flying to
## the counter (it folded as the count went 9 of 14) and folds with the blow's "+N", once the last has landed.
var _streak_waits := false
var _streak_fit := 1.0


func _streak_rest() -> void:
	if _owed > 0:
		_streak_waits = true
	else:
		_streak_fold(0.0)


func _streak_fold(after: float) -> void:
	_streak_waits = false
	if _streak_tween:
		_streak_tween.kill()
	_streak_tween = _streak_plate.create_tween()
	if after > 0.0:
		_streak_tween.tween_interval(after)
	# it leaves solid, folding into the counter's side, never see-through (polish round 34: it faded out over 0.25 s, a
	# fifth of its time on screen a see-through ghost of a plate, "a rendering ghost" to the round 33 judge; folding
	# while it faded, the last see-through sliver still read as one)
	_streak_tween.tween_property(_streak_plate, "scale", Vector2(0.0, 0.8) * _streak_fit, STREAK_OUT).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_streak_tween.tween_callback(func() -> void: _streak_plate.modulate.a = 0.0)


## (the polish pass, round 85) A blow broke the run: the xN folds away into the counter's side now, solid.
func end_streak() -> void:
	if not is_instance_valid(_streak_plate) or _streak_plate.modulate.a <= 0.0:
		return
	_streak_waits = false
	if _streak_tween:
		_streak_tween.kill()
	_streak_tween = _streak_plate.create_tween()
	# shrunk away whole into the counter's side (folded flat, a judge read its half-folded frame as "the x3 cut off")
	_streak_tween.tween_property(_streak_plate, "scale", Vector2.ZERO, STREAK_OUT).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_streak_tween.tween_callback(func() -> void: _streak_plate.modulate.a = 0.0)


## A burst of added light over `r` (screen units): a flash on the counter, a lost heart; `behind`: under
## the plates.
func _glow_at(r: Rect2, colour: Color, grow: float, behind := false) -> void:
	var g := TextureRect.new()
	g.texture = Fx.glow_texture()
	g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g.material = Fx.additive()
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var side := maxf(r.size.x, r.size.y) * grow
	g.size = Vector2(side, side * minf(r.size.y / maxf(r.size.x, 1.0) * 2.0, 1.0))
	g.position = r.get_center() - g.size / 2 - get_global_rect().position
	g.pivot_offset = g.size / 2
	g.modulate = colour
	add_child(g)
	if behind:  # under the plates (over them it washed the gem to a pink blob)
		move_child(g, 1)
	var t := g.create_tween().set_parallel(true)
	t.tween_property(g, "scale", Vector2.ONE * 1.25, 0.3).from(Vector2.ONE * 0.6)
	t.tween_property(g, "modulate:a", 0.0, 0.3).set_delay(0.06)
	t.chain().tween_callback(g.queue_free)


func _bump(c: Control, amount: float) -> void:
	c.pivot_offset = c.size / 2
	var last: Tween = c.get_meta(&"bump") if c.has_meta(&"bump") else null
	if last and last.is_valid():  # (polish round 98: a burst's Red Bobs land a tenth of a second apart) one bump at a time
		last.kill()
	var t := c.create_tween()
	c.set_meta(&"bump", t)
	t.tween_property(c, "scale", Vector2.ONE * amount, 0.06)
	t.tween_property(c, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A Red Bob is flying to the counter: it counts when it lands.
func bob_launched() -> void:
	_in_flight += 1


func bob_arrived() -> void:
	_in_flight = maxi(_in_flight - 1, 0)
	if _clock - _landed_lit >= LIGHT_GAP:
		_landed_lit = _clock
		Fx.counter_land(_fx, bob_target() * 2.0, _bob_icon.size.x)  # its radius at Fx's half size


## (polish round 98) `n` Red Bobs burst from a blow, already counted by the world: shown as they land (owed_arrived).
func bobs_owed(n: int) -> void:
	_owed += n
	_owed_until = _clock + OWED_LAST
	_gain_show(n)


func owed_arrived() -> void:
	_owed = maxi(_owed - 1, 0)
	_owed_until = _clock + OWED_LAST
	bob_arrived()
	if _owed == 0:
		_gain_fold()


## (polish round 99, the round 98 judge: "the payoff comes late ... the counter lags the kill by about 0.5–1 s") the
## blow's gain, "+N" in gold under the counter, pops at the blow, before its Red Bobs have flown; a second blow's adds to
## it; once the last has landed it folds up into the counter, solid (no fade), and the counter punches.
const GAIN_SIZE := 46
const GAIN_GAP := 2.0  ## units between the counter's plate and the "+N"
const GAIN_HOLD := 0.18  ## seconds it stays after the last Red Bob lands
const GAIN_OUT := 0.12
var _gain_word: Label
var _gain := 0
var _gain_tween: Tween


func _gain_show(n: int) -> void:
	if not is_instance_valid(_gain_word):
		_gain_word = Ui.label("+0", GAIN_SIZE, Ui.PLUS_ONE, Ui.font_slant)
		_gain_word.add_theme_color_override(&"font_outline_color", INK)
		_gain_word.add_theme_constant_override(&"outline_size", 11)
		_gain_word.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_gain_word)
	var fresh := _gain <= 0 or not _gain_word.visible
	_gain = (0 if fresh else _gain) + n
	_gain_word.text = "+%d" % _gain
	_gain_word.reset_size()
	# right under the counter's number, its right edge on the plate's: clear of the icon, where the Red Bobs fly in from
	# below
	var box := _count_box.get_global_rect()
	_gain_word.position = Vector2(box.end.x - _gain_word.size.x - 6.0, box.end.y + GAIN_GAP) - get_global_rect().position
	_gain_word.pivot_offset = Vector2(_gain_word.size.x / 2.0, 0.0)
	_gain_word.visible = true
	if _gain_tween:
		_gain_tween.kill()
	_gain_tween = _gain_word.create_tween()
	_gain_tween.tween_property(_gain_word, "scale", Vector2.ONE * 1.25, 0.06).from(Vector2.ONE * (0.5 if fresh else 1.0))
	_gain_tween.tween_property(_gain_word, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _gain_fold() -> void:
	if not is_instance_valid(_gain_word) or not _gain_word.visible:
		return
	if _gain_tween:
		_gain_tween.kill()
	_gain_tween = _gain_word.create_tween()
	_gain_tween.tween_interval(GAIN_HOLD)
	# up into the counter, flattening: gone solid
	_gain_tween.tween_property(_gain_word, "scale", Vector2(1.1, 0.0), GAIN_OUT).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_gain_tween.tween_callback(func() -> void:
		_gain_word.visible = false
		_gain = 0
		_bump(_count_box, 1.18)
		_glow_at(_count_box.get_global_rect(), Color(1, 0.85, 0.45, 0.7), 1.6, true))


## The Red Bob counter's rect on screen (the combo badge pins itself to its corner).
func counter_rect() -> Rect2:
	return _count_box.get_global_rect()


## Where the Red Bob counter's icon is, in screen units (for pickups that fly to it).
func bob_target() -> Vector2:
	return _bob_icon.get_global_rect().get_center()


## True when a touch at `pos` belongs to a HUD button, not to the game.
func blocks(pos: Vector2) -> bool:
	return _pause.global_hit_rect().has_point(pos)


## The way home: a leaning bar (the red plates' lean), dark in an ink line and a thin gold one on a hard ink drop
## (_Rail, drawn once), a flat gold fill with one cel step along its foot, Panoramic's face in a flat gold ring
## riding just behind its tip, and a cream house past its end. The fill always leads his face by a lit stretch (UI
## r23, the judges of j19: near 0 % "an empty dark groove with the portrait at its start reads as broken"): the run
## has started from the first step.
class _Track extends Control:
	const HEAD := preload("res://assets/art/ui/head.png")
	const BAR := 24.0  ## the bar's height
	const SLANT := 0.3  ## its ends lean this far right, a share of its height (SlantStyle.slant)
	const X0 := 34.0  ## where the bar starts (room for his face at the start)
	const FACE := 60.0  ## his portrait's side (taller than the bar: over its edges)
	const LEAD := 62.0  ## how far the gold's tip runs ahead of his face's middle (past his ring: the lit start)
	const GOLD := Color("ffc928")
	const GOLD_SHADE := Color("f0940e")
	var progress := 0.0:
		set(value):
			if not is_equal_approx(value, progress):
				progress = value
				queue_redraw()
	## The camp fires' flames along the bar: each one's share of the way (World.camps(), where his face is as he lights it).
	const FLAME := [Vector2(0.05, -1.0), Vector2(0.2, -0.72), Vector2(0.33, -0.46), Vector2(0.36, -0.24),
			Vector2(0.3, -0.08), Vector2(0.16, 0.0), Vector2(-0.16, 0.0), Vector2(-0.3, -0.08), Vector2(-0.36, -0.24),
			Vector2(-0.3, -0.46), Vector2(-0.16, -0.62), Vector2(-0.12, -0.42), Vector2(-0.02, -0.56)]
	const FLAME_H := 30.0
	const FLAME_HOT := Color("ff7a1a")
	const FLAME_CORE := Color("ffd84a")
	var camps: Array[float] = []
	var lit := -1:  ## the last camp fire he lit
		set(value):
			if value != lit:
				lit = value
				_lit_clock = 0.0
	var _lit_clock := 9.0
	var _clock := 0.0
	## (world 2) The Great Ghost on his heels (World.ghost_gap as a share of GHOST_MAX: 1 at its farthest, 0 upon him; -1
	## asleep or gone): its own masked face in a ring of its magenta behind his, nearer as it gains, and its dark over the
	## way he has run, up to it. The blind judges of j9_8, of every world 2 frame: the spectre "is cropped and static at the
	## far left edge, so it reads as decoration, not a chaser. Add a visible distance meter".
	var ghost := -1.0
	var ghost_tex: Texture2D  ## GhostView's picture (loaded for it: no more memory)
	const GHOST_FACE := Rect2(641.0, 36.0, 180.0, 180.0)  ## its mask in ghost_body.png
	const GHOST_R := 21.0  ## its ring's radius (his is FACE / 2 + 4)
	const CHASE := 66.0  ## how much farther behind his ring it is at its farthest
	var _ghost_drawn := 1.0  # eased: it closes fast, falls back slower (as GhostView draws it)
	var _ghost_shown := 0.0
	var _house: BoldIcon
	var _face: TextureRect  # his portrait, lifted (lift.gdshader): bright in its ring

	func _init() -> void:
		custom_minimum_size = Vector2(Hud.TRACK_W + 50, Hud.ROW_HEIGHT - 8.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_house = Ui.bold_icon("house-fill", 32, Ui.BONE, Hud.INK)
		_house.outline_width = 3.5
		_house.depth = Hud.DROP.y
		add_child(_house)
		_face = TextureRect.new()
		_face.texture = HEAD
		_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_face.size = Vector2(FACE, FACE)
		_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lift := ShaderMaterial.new()
		lift.shader = preload("res://src/ui/lift.gdshader")
		_face.material = lift
		add_child(_face)
		var rail := Hud._Rail.new()  # still: drawn once, behind the fill (not every frame)
		rail.show_behind_parent = true
		rail.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(rail)

	## The bar's face in a control `height` tall.
	static func bar(height: float) -> Rect2:
		return Rect2(X0, height / 2 - BAR / 2, Hud.TRACK_W - 34.0, BAR)

	## The leaning piece of `r` from `x0` to `x1` along its foot, grown by `g` all round.
	static func piece(r: Rect2, x0: float, x1: float, g := 0.0) -> PackedVector2Array:
		var lean := (r.size.y + g * 2.0) * SLANT
		var foot := x0 - g - g * SLANT  # (grown along its lean: its ends stay parallel)
		var end := x1 + g - g * SLANT
		return PackedVector2Array([Vector2(foot + lean, r.position.y - g), Vector2(end + lean, r.position.y - g),
				Vector2(end, r.end.y + g), Vector2(foot, r.end.y + g)])

	func _process(delta: float) -> void:
		_clock += delta
		_lit_clock += delta
		if ghost >= 0.0:
			_ghost_drawn = lerpf(_ghost_drawn, ghost, 1.0 - exp(-delta * (9.0 if ghost < _ghost_drawn else 2.4)))
		_ghost_shown = move_toward(_ghost_shown, 1.0 if ghost >= 0.0 else 0.0, delta / 0.6)
		queue_redraw()

	## The Great Ghost behind his ring `ring` round `c` (see `ghost`), on the bar `r`: its dark, then its face, over his
	## ring's rim at the nearest (round 17's judge: "half-hidden behind the portrait"), its ring a throbbing red as it nears.
	func _draw_ghost(ci: RID, r: Rect2, c: Vector2, ring: float) -> void:
		var a := _ghost_shown
		var near := 1.0 - clampf(_ghost_drawn, 0.0, 1.0)
		# (left of the bar early in the run: held on it, a far ghost sat on his face and read as upon him)
		var gx := c.x - ring - 3.0 - GHOST_R + 8.0 - clampf(_ghost_drawn, 0.0, 1.0) * CHASE
		var dark := Color(0.17, 0.04, 0.26, 0.82 * a)
		var tris := Tris.new()
		if gx > r.position.x + 2.0:  # its dark over the way he has run
			tris.poly(piece(r, r.position.x, gx), dark)
		elif gx < r.position.x - 2.0:  # behind the bar's start: its own dark way into it, in the bar's ink line
			var way := piece(r, gx, r.position.x + 2.0)
			tris.poly(piece(r, gx, r.position.x + 2.0, 2.0), Color(Hud.INK, a))
			tris.poly(way, Color(dark, a))
		tris.flush(ci)
		var hot := smoothstep(0.5, 0.85, near) * (0.75 + 0.25 * sin(_clock * 10.0))
		var gr := GHOST_R * (1.0 + 0.1 * hot)  # it throbs as it nears
		var gc := Vector2(gx, c.y + 3.0)
		GlossStyle.begin_batch()  # its three discs: one draw call
		GlossStyle.fill_disc(ci, gc + Hud.DROP, gr + 3.0, Color(Hud.INK, a))
		GlossStyle.fill_disc(ci, gc, gr + 3.0, Color(Hud.INK, a))
		var tone := Color("5a1670").lerp(GhostView.GLOW, smoothstep(0.0, 0.5, near)).lerp(Color("ff2448"), hot)
		GlossStyle.fill_disc(ci, gc, gr, Color(tone, a))
		GlossStyle.end_batch(ci)
		var pts := PackedVector2Array()
		var uvs := PackedVector2Array()
		var size_px := ghost_tex.get_size()
		for i in 28:
			var u := Vector2.from_angle(i * TAU / 28.0)
			pts.append(gc + u * (gr - 2.5))
			uvs.append((GHOST_FACE.position + (u * 0.5 + Vector2(0.5, 0.5)) * GHOST_FACE.size) / size_px)
		draw_polygon(pts, PackedColorArray([Color(1, 1, 1, a)]), uvs, ghost_tex)

	## Where the foot of camp fire `i`'s flame is (local units).
	func camp_point(i: int) -> Vector2:
		var r := bar(size.y)
		return Vector2(r.position.x + 2.0 + camps[i] * (r.size.x - BAR * SLANT - LEAD), size.y / 2 + BAR / 2 + 3.0)

	## A flame (FLAME) standing on `foot`, `h` tall, grown by `g` about its middle.
	static func flame(foot: Vector2, h: float, g := 0.0) -> PackedVector2Array:
		var mid := foot + Vector2(0.0, -0.45 * h)
		var k := (h + g * 2.0) / h
		var pts := PackedVector2Array()
		for p: Vector2 in FLAME:
			pts.append(mid + (foot + p * h - mid) * k)
		return pts

	## Camp fire `i`'s flame: out, a dark flame in a thin gold line (as a lost heart); lit, hot orange round a gold core,
	## swelling as he lights it; both in an ink line on the HUD's hard ink drop.
	func _draw_camp(tris: Tris, i: int) -> void:
		var foot := camp_point(i)
		var on := i <= lit
		var h := FLAME_H
		if on and i == lit:
			h *= 1.0 + 0.55 * (1.0 - smoothstep(0.0, 0.45, _lit_clock))
		if on:
			h *= 1.0 + 0.04 * sin(_clock * 14.0 + i)  # a lit flame flickers
		_stamp_flame(tris, foot + Hud.DROP, h, 2.5, Hud.INK)
		_stamp_flame(tris, foot, h, 2.5, Hud.INK)
		if on:
			_stamp_flame(tris, foot, h, 0.0, FLAME_HOT)
			_stamp_flame(tris, foot + Vector2(0.0, -1.0), h * 0.56, 0.0, FLAME_CORE)
		else:
			_stamp_flame(tris, foot, h, 0.0, GOLD_SHADE.darkened(0.15))
			_stamp_flame(tris, foot, h, -2.0, Hud.DARK)

	## flame(foot, h, g) into `tris`, from the flame's triangles made once (drawn again every frame, a lit one flickers:
	## flame() and a polygon cut into triangles each time were half of this bar's cost).
	static var _flame_tris: PackedVector2Array
	static func _stamp_flame(tris: Tris, foot: Vector2, h: float, g: float, colour: Color) -> void:
		if _flame_tris.is_empty():
			_flame_tris = Tris.triangles(PackedVector2Array(FLAME))
		# (flame()'s points are foot + (0, 0.9 g) + p (h + 2 g), p each of FLAME's)
		tris.stamp(_flame_tris, Transform2D(0.0, Vector2(h + g * 2.0, h + g * 2.0), 0.0, foot + Vector2(0.0, 0.9 * g)), colour)

	func _draw() -> void:  # the fill, its tip and the camp fires in one triangle array, his ring in another: two draw calls
		var ci := get_canvas_item()
		var y := size.y / 2
		var r := bar(size.y)
		var run := r.size.x - BAR * SLANT  # along its foot
		var tip := r.position.x + LEAD + clampf(progress, 0.0, 1.0) * (run - LEAD)  # the gold's tip, never at the start
		var tris := Tris.new()
		var done := piece(r, r.position.x, tip)
		tris.poly(done, GOLD)
		var step := r.position.y + BAR * 0.6  # one cel step along its foot
		var k := (r.end.y - step) / BAR
		tris.poly(PackedVector2Array([Vector2(r.position.x + BAR * SLANT * k, step), Vector2(tip + BAR * SLANT * k, step),
				Vector2(tip, r.end.y), Vector2(r.position.x, r.end.y)]), GOLD_SHADE)
		tris.line(PackedVector2Array([done[1], done[2]]), Hud.INK, 2.0)  # the tip's edge, inked
		for i in camps.size():  # over the fill, under his ring
			_draw_camp(tris, i)
		tris.flush(ci)
		# his face in a flat gold ring just behind the tip, bobbing a little as it runs
		var bob := absf(sin(_clock * 8.0)) * 2.0
		var c := Vector2(tip - LEAD + 2.0, y - bob)
		var ring := FACE / 2 + 4.0
		GlossStyle.begin_batch()
		GlossStyle.fill_disc(ci, c + Hud.DROP, ring + 3.0, Hud.INK)
		GlossStyle.fill_disc(ci, c, ring + 3.0, Hud.INK)
		GlossStyle.fill_disc(ci, c, ring, GOLD)
		GlossStyle.end_batch(ci)
		if ghost_tex and _ghost_shown > 0.0:
			_draw_ghost(ci, r, Vector2(c.x, y), ring)
		_face.position = c - _face.size / 2
		_house.position = Vector2(r.end.x + 6.0, y - _house.size.y / 2 + 1.0)



## The way home's bar, still (the _Track's, behind its fill): a hard ink drop, an ink line, the plates' gold frame, as
## wide and in its two tones (it was cream: by the check of the plates, "a thick white outline, so it does not match the
## thin gold-framed plates"), the dark not yet run: one flat step darker along its top, as a groove is, with a short
## deep gold notch at each quarter of the way (by the check of the framed plates: "The empty part of the bar is a flat
## black slab with no inner shadow or texture, so it feels unfinished next to the bevelled frame"). Drawn once.
class _Rail extends Control:
	const GROOVE := 0.36  ## the share of its height in the groove's shade
	const NOTCH := 0.4  ## a quarter's notch stands this high on its foot, a share of its height

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:  # all of it in one triangle array: one draw call (it was 20)
		var r := _Track.bar(size.y)
		var end := r.end.x - _Track.BAR * _Track.SLANT
		var plate := Ui.plate_style(false, Hud.ROW_HEIGHT)
		var tris := Tris.new()
		for layer: Array in [[plate.frame + 2.0, Hud.INK, Hud.DROP], [plate.frame + 2.0, Hud.INK, Vector2.ZERO],
				[plate.frame, plate.line, Vector2.ZERO], [0.0, Hud.DARK, Vector2.ZERO]]:
			var pts := _Track.piece(r, r.position.x, end, layer[0])
			for i in pts.size():
				pts[i] += layer[2] as Vector2
			tris.smooth_poly(pts, layer[1])  # (polygons are not antialiased)
			if layer[1] == plate.line:  # the plates' frame: its foot and its right end a deeper gold
				var o := _Track.piece(r, r.position.x, end, plate.frame)
				var i := _Track.piece(r, r.position.x, end, 0.0)
				tris.poly(PackedVector2Array([o[1], o[2], i[2], i[1]]), plate.frame_deep)
				tris.poly(PackedVector2Array([o[2], o[3], i[3], i[2]]), plate.frame_deep)
		var groove := r.position.y + r.size.y * GROOVE
		var k := (r.end.y - groove) / r.size.y
		tris.poly(PackedVector2Array([Vector2(r.position.x + r.size.y * _Track.SLANT, r.position.y),
				Vector2(end + r.size.y * _Track.SLANT, r.position.y), Vector2(end + r.size.y * _Track.SLANT * k, groove),
				Vector2(r.position.x + r.size.y * _Track.SLANT * k, groove)]), Hud.INK)
		for quarter: float in [0.25, 0.5, 0.75]:
			var x := r.position.x + _Track.LEAD + quarter * (end - r.position.x - _Track.LEAD)
			tris.line(PackedVector2Array([Vector2(x, r.end.y), Vector2(x + r.size.y * _Track.SLANT * NOTCH, r.end.y - r.size.y * NOTCH)]),
					plate.frame_deep, 2.0)
		tris.flush(get_canvas_item())


## A heart: full, flat red with a darker band across its foot (a cel shade) and a white tick of light, in a thick ink
## line on a hard ink drop; lost, its place: a dark heart in a thin gold line (as an empty star: the two read apart
## without colour).
class _Heart extends Control:
	const TEX := preload("res://assets/icons/heart-fill.svg")
	const LINE := 3.5  ## the ink line's width
	const SHADE_FROM := 0.6  ## the darker band starts this far down the heart
	var full := true

	## The room a heart `side` wide takes with its line and its drop.
	static func room(side: float) -> Vector2:
		return Vector2(side, side) + Vector2(LINE * 2.0 + Hud.DROP.x, LINE * 2.0 + Hud.DROP.y) - Vector2(8.0, 6.0)

	func _init(side: float, is_full: bool) -> void:
		full = is_full
		custom_minimum_size = room(side)
		size = custom_minimum_size
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var side := size.x - LINE * 2.0 - Hud.DROP.x + 8.0
		# (the glyph leaves a margin in its square: drawn a little larger than its room, centred)
		var r := Rect2(Vector2((size.x - Hud.DROP.x - side) / 2.0, (size.y - Hud.DROP.y - side) / 2.0), Vector2(side, side))
		for drop: Vector2 in [Hud.DROP, Vector2.ZERO]:  # the hard drop, then the ink line
			for i in 16:
				draw_texture_rect(TEX, Rect2(r.position + drop + Vector2.from_angle(TAU * i / 16) * LINE, r.size), false, Hud.INK)
		if not full:
			for i in 12:  # a thin gold line inside the ink
				draw_texture_rect(TEX, Rect2(r.position + Vector2.from_angle(TAU * i / 12) * 1.2, r.size), false, Color(Ui.INK_GOLD, 0.9))
			draw_texture_rect(TEX, r.grow(-0.8), false, Hud.DARK)
			return
		draw_texture_rect(TEX, r, false, Color("b0180f"))
		var tex := TEX.get_size()
		draw_texture_rect_region(TEX, Rect2(r.position, Vector2(r.size.x, r.size.y * SHADE_FROM)),
				Rect2(Vector2.ZERO, Vector2(tex.x, tex.y * SHADE_FROM)), Ui.SCARF_RED)
		# the tick of light on its left lobe, leaning as everything here does
		var at := r.position + r.size * Vector2(0.27, 0.3)
		var w := side * 0.15
		var h := side * 0.075
		draw_colored_polygon(PackedVector2Array([at + Vector2(h * 0.6, 0.0), at + Vector2(w + h * 0.6, 0.0), at + Vector2(w, h),
				at + Vector2(0.0, h)]), Color(1, 1, 1, 0.92))
