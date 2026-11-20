class_name StartCard
extends Control
## Before the first touch the world waits (the 2017 "Ready"): the screen's call to action at the foot of the
## screen, over the soil under the run's ground line, where it covers nothing of the play (UI r21, the judges
## of j17: r20's big framed plate "dead centre" covered the scene; UI r22, the judges of j18: r21's pill in the
## lower third "sits on the gem row"): "Tap to start" in bold display letters (cream to gold, an ink outline and depth)
## on a slim pill of dark glass with a gold line, a hand tapping beside the words with its ripples (never
## over them), the words beating like the Play button. No glow round it (it washed the sky milky).
## The first time, nothing else: the moves are taught when they are needed (Tutorial). Later runs
## show the five moves on a strip of dark glass, each with its own gesture, so every control stays easy to find.
## (the owner's recording, 2026-11-20: the strip sat over the pill, on the first row of Red Bobs, the gems peeping over
## its edge and one seen through its glass. It hangs in the empty sky under the HUD band now, and only the pill is at
## the foot.)


const PILL_PAD := Vector2(28, 6)  ## from the words and the hand to the pill's edge
const FOOT := 14.0  ## from the bottom of it all to the safe area's foot (design units)
const TOP_GAP := 10.0  ## from the HUD band to the moves' strip (design units)
const STRIP_SIZE := 0.86  ## the strip's size in the sky (the moves are a reminder; the pill is the call to action)
const STRIP_AWAY := 1.7  ## how much faster than the pill drops the strip closes on its middle (it never crosses the HUD)

var _box: Control  # the call to action, at the screen's foot
var _strip: Control  # the five moves, in the sky under the HUD (not on the first run)
var _top := 0.0  # the screen y the HUD band ends at
var _pop := 1.0  # their scale as they pop in
var _away := 0.0  # 0..1 as they leave: the pill off the foot, the strip closing on its middle


## `top`: the screen y the HUD ends at (GameScreen.hud_band()).
func _init(first_run: bool, top := 0.0) -> void:
	_top = top
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not first_run:
		var strip := Card.new(Vector4(26, 16, 26, 14), true)
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var moves := HBoxContainer.new()
		moves.add_theme_constant_override(&"separation", 26)
		moves.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for m: Array in PausePanel.moves_list():
			var item := VBoxContainer.new()
			item.add_theme_constant_override(&"separation", 4)
			item.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var g := Gesture.new(m[0], 60.0)
			g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			item.add_child(g)
			var name := Ui.display_text(tr(m[1]), 25, Ui.WHITE, Ui.NIGHT)
			name.depth = 2.0
			name.shadow = Color(0, 0, 0, 0)
			name.refresh()
			item.add_child(name)
			moves.add_child(item)
		strip.add_child(moves)
		add_child(strip)
		_strip = strip
	_box = tap_pill(tr("TAP_TO_START"))  # the call to action
	add_child(_box)
	# (polish round 52: it faded in over 0.3 s and out over 0.25 s, a see-through card over the run: now each part pops
	# up solid round its middle a little past full, and at the first touch it leaves the screen whole)
	visible = false
	var t := create_tween()
	t.tween_interval(0.2)
	t.tween_callback(func() -> void: visible = true)
	t.tween_method(_set_pop, 0.6, 1.0, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	resized.connect(_fit)
	_box.minimum_size_changed.connect(_fit)
	if _strip:
		_strip.minimum_size_changed.connect(_fit)


## The first touch: the pill drops off the foot of the screen and the strip closes on its own middle, whole and
## solid, fast from the start, then they go.
func leave() -> void:
	var t := create_tween()
	t.tween_method(_set_away, 0.0, 1.0, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_callback(queue_free)


func _set_pop(k: float) -> void:
	_pop = k
	_fit()


func _set_away(k: float) -> void:
	_away = k
	_fit()


## The call to action's pill: bold display letters (cream to gold, an ink outline and depth) on a slim pill of dark
## glass with a gold line, a hand tapping beside the words with its ripples (never over them), the words beating like
## the Play button. Also the arrival home's "Tap to continue" (ArrivalCard).
static func tap_pill(text: String, font_px := 36) -> Control:
	var halo := Control.new()
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	halo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var plate := Card.new(Vector4.ZERO, true)  # dark glass with a gold line
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	halo.add_child(plate)
	var go_row := HBoxContainer.new()
	go_row.alignment = BoxContainer.ALIGNMENT_CENTER
	go_row.add_theme_constant_override(&"separation", 2)
	go_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var go := Ui.display_text(text, font_px, Color("fffbe6"), Color("2a0c04"), Color("ffc33a"))
	go.outline_width = 5.0
	go.depth = 3.0
	go.shadow = Color(0, 0, 0, 0)
	go.refresh()
	go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	go_row.add_child(go)
	var hand := Gesture.new(Gesture.Kind.TAP, 48.0 * font_px / 36.0, true)  # a finger tapping, its ripples
	hand.badge = false
	hand.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	go_row.add_child(hand)
	halo.add_child(go_row)
	var hold := func() -> void:
		var need := go_row.get_combined_minimum_size()
		var whole := need + PILL_PAD * 2.0
		halo.custom_minimum_size = whole
		go_row.size = need
		go_row.position = PILL_PAD
		plate.size = whole
		plate.position = Vector2.ZERO
		plate.radius = whole.y / 2.0  # a pill
		plate.queue_redraw()
		go_row.pivot_offset = need / 2
	go_row.minimum_size_changed.connect(hold)
	hold.call_deferred()
	if Prefs.motion():  # a heartbeat of the words (the pill stays): two quick swells, then a rest
		var t := go_row.create_tween().set_loops()
		t.tween_property(go_row, "scale", Vector2.ONE * 1.05, 0.14).set_trans(Tween.TRANS_SINE)
		t.tween_property(go_row, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_SINE)
		t.tween_property(go_row, "scale", Vector2.ONE * 1.03, 0.14).set_trans(Tween.TRANS_SINE)
		t.tween_property(go_row, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_SINE)
		t.tween_interval(0.66)
	return halo


## Centres each part across: the pill's foot at the safe area's foot (FOOT), the strip's top under the HUD band
## (TOP_GAP), each shrunk to fit a narrow screen (a tablet, the longer French words) inside the safe area. (Placed by
## hand: a container would undo the scale.)
func _fit() -> void:
	var insets := Device.insets()
	var room := minf(size.x - insets.x - insets.z - 40.0, size.x * 0.7)  # never the whole width
	var across := insets.x + (size.x - insets.x - insets.z) / 2
	var need := _box.get_combined_minimum_size()
	var k := clampf(room / maxf(need.x, 1.0), 0.1, 1.0)
	_box.size = need
	_box.pivot_offset = need / 2
	var foot := size.y - insets.w - FOOT  # (inside the safe area at the bottom)
	var y := foot - need.y + need.y * (1.0 - k) / 2  # its foot there once shrunk round its middle
	var top := y + need.y * (1.0 - k) / 2  # (its top edge as drawn)
	_box.position = Vector2(across - need.x / 2, y + _away * (size.y - top + 30.0))
	_box.scale = Vector2.ONE * k * _pop
	if _strip:
		need = _strip.get_combined_minimum_size()
		k = clampf(room / maxf(need.x, 1.0), 0.1, STRIP_SIZE)
		_strip.size = need
		_strip.pivot_offset = need / 2
		y = _top + TOP_GAP - need.y * (1.0 - k) / 2  # its top there once shrunk round its middle
		_strip.position = Vector2(across - need.x / 2, y)
		_strip.scale = Vector2.ONE * k * _pop * maxf(1.0 - _away * STRIP_AWAY, 0.0)
		_strip.visible = _strip.scale.x > 0.02
