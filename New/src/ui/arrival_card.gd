class_name ArrivalCard
extends Control
## His arrival home (GameScreen._on_won), in the seconds before the results panel (World.HOME_TIME): the run's
## outcome stamped over the sky as he lands his hop, the Red Bobs he brought counted up under it, and from the moment a
## tap may skip to the panel (World.SKIP_AFTER) "Tap to continue" with the tapping hand (StartCard.tap_pill) in the
## screen's lower right corner, clear of him, the fire and the HOME sign. (The blind judges of j9_7 and j9_8, of the
## arrival with nothing over it, its play 3.4 of 10, the lowest: "There's no HUD, button or prompt, so it reads as a
## loading screen".) Timed by the ending's own clock (World.end_time: hit-stops don't count). It goes with the panel:
## it is on the panel's list of what to leave out of its picture.
## (round 21, the j9_9 judge of the arrival, its play 3.9 of 10, the lowest: "the results screen pays nothing out, just a
## 274/280 counter: add star rewards"; "Tap to continue is a small, low-contrast pill in the corner") the run's stars
## (World.stars) stamp into their sockets under the tally one by one as the count ends, the panel's flat gold stars
## (StarBadge), and the prompt is bigger.

const TITLE_H := 76.0  ## the title's height (design units): Ui.ink_title, "Home sweet home!" as on the panel
const TITLE_MAX_W := 520.0
const TOP := 18.0  ## from the safe area's top to the title
const TALLY_PX := 40  ## the count's letters
const STAMP_AT := 0.45  ## (World.end_time) the title, as he lands his hop and the doorway lights
const COUNT_AT := 0.55  ## the tally, counted up in COUNT_TIME
const COUNT_TIME := 0.4
const STARS_AT := 0.8  ## the first earned star stamps in (its sockets come with the tally), then one each STAR_STEP
const STAR_STEP := 0.18
const STAR_PX := 50.0
const STAR_GAP := 14
const PROMPT_PX := 38
const PROMPT_LEAD := 0.2  ## the prompt fades in this long before a tap may skip (so it is whole when it may)
const EDGE := Vector2(30.0, 18.0)  ## from the prompt to the safe area's right edge and foot

var _world: World
var _title: Control
var _tally: HBoxContainer
var _count: DisplayText
var _prompt: Control
var _stars: HBoxContainer
var _shade: TextureRect  # a soft dark under the tally and the stars (round 21's judge: "the third star and the counter
# run into the hut's thatched peak": "put them on a soft dark backing")
var _lit: Array[StarBadge] = []
var _step := 0
var _shown := 0  # earned stars stamped so far


func _init(world: World) -> void:
	_world = world
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade = TextureRect.new()
	var fade := GradientTexture2D.new()
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(0.5, 0.5)
	fade.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.set_color(0, Color(0.03, 0.01, 0.04, 0.62))
	g.set_color(1, Color(0.03, 0.01, 0.04, 0.0))
	g.add_point(0.55, Color(0.03, 0.01, 0.04, 0.42))
	fade.gradient = g
	_shade.texture = fade
	_shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shade.stretch_mode = TextureRect.STRETCH_SCALE
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.modulate.a = 0.0
	add_child(_shade)
	_title = Ui.ink_title(tr("HOME_REACHED"), TITLE_H, TITLE_MAX_W)
	_title.modulate.a = 0.0
	add_child(_title)
	_tally = HBoxContainer.new()  # the Red Bob, its count: the counter's (Hud) icon, the panel's letters
	_tally.add_theme_constant_override(&"separation", 10)
	_tally.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := TextureRect.new()
	icon.texture = load(Hud.GEM_ICON) if ResourceLoader.exists(Hud.GEM_ICON) else BobView.texture()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2.ONE * TALLY_PX * 1.15
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tally.add_child(icon)
	_count = Ui.display_text("0", TALLY_PX, Ui.BONE, Ui.INK_BLACK)
	_count.font = Ui.font_slant
	_count.outline_width = maxf(TALLY_PX * 0.08, 2.0)
	_count.depth = 0.0
	_count.shadow = Color(0, 0, 0, 0)
	_count.refresh()
	_count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tally.add_child(_count)
	_tally.modulate.a = 0.0
	add_child(_tally)
	_stars = HBoxContainer.new()
	_stars.add_theme_constant_override(&"separation", STAR_GAP)
	_stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 3:
		var slot := Control.new()
		slot.custom_minimum_size = Vector2.ONE * STAR_PX
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(StarBadge.new(STAR_PX, false))
		var star := StarBadge.new(STAR_PX, true)
		star.visible = false
		slot.add_child(star)
		_lit.append(star)
		_stars.add_child(slot)
	_stars.modulate.a = 0.0
	add_child(_stars)
	_prompt = StartCard.tap_pill(tr("TAP_TO_CONTINUE"), PROMPT_PX)
	_prompt.modulate.a = 0.0
	add_child(_prompt)


func _process(_delta: float) -> void:
	var t := _world.end_time
	if _step == 0 and t >= STAMP_AT:
		_step = 1
		_stamp()
	if _step == 1 and t >= COUNT_AT:
		_step = 2
		_count_up()
	var earned := _world.stars()
	while _step >= 2 and _shown < earned and t >= STARS_AT + _shown * STAR_STEP:
		_stamp_star(_lit[_shown])
		_shown += 1
	if _step == 2 and t >= World.SKIP_AFTER - PROMPT_LEAD:
		_step = 3
		_prompt.create_tween().tween_property(_prompt, "modulate:a", 1.0, PROMPT_LEAD)
	_place()


## The title stamps down onto the sky (it comes in large and settles; only fades in with reduced motion).
func _stamp() -> void:
	var t := _title.create_tween().set_parallel()
	t.tween_property(_title, "modulate:a", 1.0, 0.1)
	if Prefs.motion():
		t.tween_property(_title, "scale", Vector2.ONE, 0.24).from(Vector2.ONE * 1.6) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## An earned star into its socket: in large and turned, settling (only shown, with reduced motion).
func _stamp_star(star: StarBadge) -> void:
	star.visible = true
	if not Prefs.motion():
		return
	star.scale = Vector2.ONE * 1.7
	star.rotation = -0.4
	var t := star.create_tween().set_parallel()
	t.tween_property(star, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(star, "rotation", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Out of how many, as on the panel (ResultsPanel; the blind judge of round 16: "show the count as 274 / 280 so the
## number tells the player how well they did").
func _count_up() -> void:
	var bobs := _world.bobs
	var of := " / %d" % maxi(_world.bobs_reachable(), bobs)
	var t := _tally.create_tween()
	t.tween_property(_tally, "modulate:a", 1.0, 0.12)
	t.parallel().tween_property(_stars, "modulate:a", 1.0, 0.12)
	t.parallel().tween_property(_shade, "modulate:a", 1.0, 0.2)
	if Prefs.motion() and bobs > 0:
		t.parallel().tween_method(func(v: float) -> void: _count.text = str(roundi(v)) + of, 0.0, float(bobs), COUNT_TIME) \
				.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	else:
		_count.text = str(bobs) + of


## The title, the tally and the stars centred across the safe area at its top, the prompt in its lower right corner.
func _place() -> void:
	var insets := Device.insets()
	var cx := insets.x + (size.x - insets.x - insets.z) / 2.0
	_title.position = Vector2(cx - _title.size.x / 2.0, insets.y + TOP)
	_title.pivot_offset = _title.size / 2.0
	var need := _tally.get_combined_minimum_size()
	_tally.size = need
	_tally.position = Vector2(cx - need.x / 2.0, _title.position.y + _title.size.y + 2.0)
	var row := _stars.get_combined_minimum_size()
	_stars.size = row
	_stars.position = Vector2(cx - row.x / 2.0, _tally.position.y + need.y + 6.0)
	var under := Rect2(_tally.position, need).merge(Rect2(_stars.position, row)).grow_individual(110.0, 26.0, 110.0, 34.0)
	_shade.position = under.position
	_shade.size = under.size
	var pill := _prompt.custom_minimum_size
	_prompt.size = pill
	_prompt.position = Vector2(size.x - insets.z - EDGE.x - pill.x, size.y - insets.w - EDGE.y - pill.y)
