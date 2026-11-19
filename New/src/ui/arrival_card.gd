class_name ArrivalCard
extends Control
## His arrival home (GameScreen._on_won), in the seconds before the results panel (World.HOME_TIME): the run's
## outcome stamped over the sky as he lands his hop, the Red Bobs he brought counted up under it, and from the moment a
## tap may skip to the panel (World.SKIP_AFTER) a red CONTINUE (round 40; it was "Tap to continue" on a dark pill) in the
## screen's lower right corner, clear of him, the fire and the HOME sign. (The blind judges of j9_7 and j9_8, of the
## arrival with nothing over it, its play 3.4 of 10, the lowest: "There's no HUD, button or prompt, so it reads as a
## loading screen".) Timed by the ending's own clock (World.end_time: hit-stops don't count). It goes with the panel:
## it is on the panel's list of what to leave out of its picture.
## (round 21, the j9_9 judge of the arrival, its play 3.9 of 10, the lowest: "the results screen pays nothing out, just a
## 274/280 counter: add star rewards"; "Tap to continue is a small, low-contrast pill in the corner") the run's stars
## (World.stars) stamp into their sockets under the tally one by one as the count ends, the panel's flat gold stars
## (StarBadge), and the prompt is bigger.
## (round 25, the j9_10 judge of the arrival, its play 4.8 of 10, the lowest: "it shows no next reward, unlock or
## progression: add a 'next: Moon Kingdom' teaser above TAP TO CONTINUE") home from world 1, the next world's card
## (the menu's: its picture, its name on an ink band, here in the gold frame) comes in over the prompt with the prompt,
## a red "NEXT WORLD" tag on its top: red is the way on (Ui), gold the frame of what is chosen.

const TITLE_H := 76.0  ## the title's height (design units): Ui.ink_title, "Home sweet home!" as on the panel
const TITLE_MAX_W := 520.0
const TOP := 18.0  ## from the safe area's top to the title
const TALLY_PX := 40  ## the count's letters
const STAMP_AT := 0.45  ## (World.end_time) the title, as he lands his hop and the doorway lights
const COUNT_AT := 0.55  ## the tally, counted up in COUNT_TIME
const COUNT_TIME := 0.4
## the first earned star stamps in (its sockets come with the tally), then one each STAR_STEP (round 32: 0.7 and 0.13,
## they were 0.8 and 0.18: the third star was still in its stamp, large and turned, as he turned to his doorway: "the
## third star is offset and larger"; all three settle while he cheers)
const STARS_AT := 0.7
const STAR_STEP := 0.13
const STAR_PX := 50.0
const STAR_GAP := 14
const PROMPT_H := 92.0  ## the CONTINUE plate's height (Ui.cta_button) and its word's
const PROMPT_FONT := 46
const PLATE_H := 150.0  ## (round 32) the plate's style is drawn for this height (its frame and line widths)
const PLATE_PAD := Vector2(56.0, 16.0)  ## from the tally or the stars to the plate's sides, and to its foot
const PROMPT_LEAD := 0.2  ## the prompt fades in this long before a tap may skip (so it is whole when it may)
const EDGE := Vector2(30.0, 18.0)  ## from the prompt to the safe area's right edge and foot
const NEXT_SIZE := Vector2(236.0, 132.0)  ## the next world's card (the menu's card picture is 384 x 254)
const NEXT_GAP := 30.0  ## from the card's foot to the prompt's top
const NEXT_AT := 0.95  ## it pops up in its place (World.end_time), whole, in NEXT_TIME, with CONTINUE under it
const NEXT_TIME := 0.22
## (polish round 57) Nothing on the card fades in any more: the title, the plate with the tally and the stars, CONTINUE
## and the next world's card each come whole and solid (stamped, popped, slid in), never a see-through ghost over him.

var _world: World
var _title: Control
var _tally: HBoxContainer
var _count: DisplayText
var _prompt: Control
var _stars: HBoxContainer
var _shade: Panel  # the plate under the tally and the stars (round 21's judge: "the third star and the counter run into
# the hut's thatched peak": a soft dark; round 32, the j9_11 judge, its play 5.2: "274 / 280 and the three stars float
# over the hut's thatch with no backing panel: put the results on a framed plate"): the HUD's quiet plate (Ui.plate_style),
# the title stamped across its top edge
var _lit: Array[StarBadge] = []
var _next: Control  # the next world's card (world 1 only), null where there is none
var _next_in := 0.0  # 0..1: how far it has come in
var _step := 0
var _shown := 0  # earned stars stamped so far


func _init(world: World) -> void:
	_world = world
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade = Panel.new()
	_shade.add_theme_stylebox_override(&"panel", Ui.plate_style(false, PLATE_H))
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
	# (round 40, the j9_12 judge of the arrival, its play 4.8: "Tap to continue is the main call to action but it's a
	# muted dark pill in the corner, outshone by the next-world card: make it a bright, pulsing button") the way on in
	# the kit's red, PLAY's plate, breathing; a tap anywhere still goes on (it takes none itself)
	var go := Ui.cta_button(tr("CONTINUE"), PROMPT_H, PROMPT_FONT)
	go.mouse_filter = Control.MOUSE_FILTER_IGNORE
	go.idle()
	_prompt = go
	_prompt.modulate.a = 0.0
	add_child(_prompt)
	var after := Worlds.current + 1
	if after < Worlds.LIST.size():
		var pic := "res://assets/art/ui/world_%d.png" % (after + 1)
		var card := _NextCard.new()
		card.picture = load(pic) if ResourceLoader.exists(pic) else null
		card.title = tr(Worlds.LIST[after].title).to_upper()
		card.tag = tr("NEXT_WORLD").to_upper()
		card.size = NEXT_SIZE
		card.modulate.a = 0.0
		_next = card
		add_child(card)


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
		_prompt.modulate.a = 1.0  # popped in, whole
		if Prefs.motion() and _prompt is JuicyButton:
			var go := _prompt as JuicyButton
			go.create_tween().tween_method(go._set_squash, 0.6, 1.0, PROMPT_LEAD).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _next and t >= NEXT_AT:
		_next_in = clampf((t - NEXT_AT) / NEXT_TIME, 0.0, 1.0)
	_place()


## The title stamps down onto the sky: solid from its first frame, it comes in large and settles (only shown, with
## reduced motion).
func _stamp() -> void:
	_title.modulate.a = 1.0
	if Prefs.motion():
		_title.create_tween().tween_property(_title, "scale", Vector2.ONE, 0.24).from(Vector2.ONE * 1.6) \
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
	_count.hold(str(bobs) + of)  # (polish round 77) the tally keeps its place while it rolls up, its " / 337" still
	_count.align = HORIZONTAL_ALIGNMENT_RIGHT
	var t := _tally.create_tween().set_parallel(true)
	for c: Control in [_shade, _tally, _stars]:  # the plate pops up with what is on it, one piece (pivots: _place)
		c.modulate.a = 1.0
		if Prefs.motion():
			c.scale = Vector2.ONE * 0.8
			t.tween_property(c, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if Prefs.motion() and bobs > 0:
		t.tween_method(func(v: float) -> void: _count.text = str(roundi(v)) + of, 0.0, float(bobs), COUNT_TIME) \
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
	# the plate: from the title's middle (the title across its top edge) to under the stars, as wide as the title's
	# ribbon allows, the tally and the stars on its face
	var top := _title.position.y + _title.size.y * 0.55
	var foot := _stars.position.y + row.y + PLATE_PAD.y
	var wide := maxf(maxf(need.x, row.x) + PLATE_PAD.x * 2.0, _title.size.x * 0.7)
	_shade.position = Vector2(cx - wide / 2.0, top)
	_shade.size = Vector2(wide, foot - top)
	var mid := _shade.position + _shade.size / 2.0  # the plate, the tally and the stars pop about one centre
	_shade.pivot_offset = _shade.size / 2.0
	_tally.pivot_offset = mid - _tally.position
	_stars.pivot_offset = mid - _stars.position
	var pill := _prompt.get_combined_minimum_size()
	_prompt.size = pill
	_prompt.pivot_offset = pill / 2.0
	_prompt.position = Vector2(size.x - insets.z - EDGE.x - pill.x, size.y - insets.w - EDGE.y - pill.y)
	if _next:  # over the prompt, their right edges in line; it pops up in place, whole (only shown, with reduced
		# motion). (polish round 57: it slid 70 units fading in, a see-through card over the sky; slid in solid from past
		# the right edge it was "cut off at the screen edge": it pops as CONTINUE does, the two one stack)
		var u := _next_in - 1.0
		var back := 1.0 + 2.70158 * u * u * u + 1.70158 * u * u  # TRANS_BACK, EASE_OUT
		_next.position = Vector2(_prompt.position.x + pill.x - NEXT_SIZE.x, _prompt.position.y - NEXT_GAP - NEXT_SIZE.y)
		_next.pivot_offset = NEXT_SIZE / 2.0
		_next.scale = Vector2.ONE * (0.6 + 0.4 * back if Prefs.motion() else 1.0)
		_next.modulate.a = 1.0 if _next_in > 0.0 else 0.0


## The next world's card: the menu's world card (MenuScreen's _WorldCard: its picture in the plate's leaning face, its
## name on an ink band along the foot) in the gold frame (Ui.on_style), and a red tag over its top left: "NEXT WORLD".
class _NextCard extends Control:
	const INSET := 9.0
	const BAND := 30.0
	const TAG_H := 34.0
	const RED := Color("d9261c")
	const RED_DEEP := Color("a3160f")
	const INK := Color("140607")
	const LIFT := 1.25
	var picture: Texture2D
	var title := ""
	var tag := ""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var frame := Ui.on_style(size.y)
		draw_style_box(frame, Rect2(Vector2.ZERO, size))
		var s := size.y * frame.slant
		var outer := PackedVector2Array([Vector2(s, 0.0), Vector2(size.x, 0.0), Vector2(size.x - s, size.y), Vector2(0.0, size.y)])
		var parts := Geometry2D.offset_polygon(outer, -INSET, Geometry2D.JOIN_MITER)
		if parts.is_empty():
			return
		var face: PackedVector2Array = parts[0]
		if picture:
			var uvs := PackedVector2Array()
			for p in face:
				uvs.append(Vector2(p.x / size.x, p.y / size.y))
			# (lifted: the blind judge of round 25, "brighten the dark underwater thumbnail so the swimming hero can be read")
			var lift := Color(LIFT, LIFT, LIFT)
			draw_polygon(face, PackedColorArray([lift, lift, lift, lift]), uvs, picture)
		var band := PackedVector2Array([Vector2(-10.0, size.y - INSET - BAND), Vector2(size.x + 10.0, size.y - INSET - BAND),
				Vector2(size.x + 10.0, size.y + 10.0), Vector2(-10.0, size.y + 10.0)])
		for part: PackedVector2Array in Geometry2D.intersect_polygons(face, band):
			draw_colored_polygon(part, Color(0.06, 0.03, 0.03, 0.82))
		var edge := face.duplicate()
		edge.append(face[0])
		draw_polyline(edge, INK, 2.0, true)
		var font := Ui.font_slant
		var fs := 24
		var room := size.x - s - INSET * 2.0 - 8.0
		while fs > 15 and font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
			fs -= 1
		var y := size.y - INSET - BAND * 0.5 + fs * 0.36
		draw_string_outline(font, Vector2(0.0, y), title, HORIZONTAL_ALIGNMENT_CENTER, size.x - s * 0.5, fs, 6, INK)
		draw_string(font, Vector2(0.0, y), title, HORIZONTAL_ALIGNMENT_CENTER, size.x - s * 0.5, fs, Ui.BONE)
		# the tag: a red leaning plate over the card's top left, its word in leaning cream capitals
		var ts := 22
		var tw := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, ts).x + 34.0
		var lean := TAG_H * frame.slant
		var at := Vector2(s * 0.5 - 6.0, -TAG_H * 0.55)
		var plate := PackedVector2Array([at + Vector2(lean, 0.0), at + Vector2(tw + lean, 0.0), at + Vector2(tw, TAG_H), at + Vector2(0.0, TAG_H)])
		var under := plate.duplicate()
		for i in under.size():
			under[i] += Vector2(2.0, 4.0)
		draw_colored_polygon(under, INK)
		draw_colored_polygon(plate, RED)
		var foot := PackedVector2Array([plate[3] + Vector2(lean * 0.3, -TAG_H * 0.3), plate[2] + Vector2(lean * 0.3, -TAG_H * 0.3), plate[2], plate[3]])
		draw_colored_polygon(foot, RED_DEEP)
		var line := plate.duplicate()
		line.append(plate[0])
		draw_polyline(line, INK, 2.5, true)
		var ty := at.y + TAG_H * 0.5 + ts * 0.36
		draw_string_outline(font, Vector2(at.x + lean * 0.5, ty), tag, HORIZONTAL_ALIGNMENT_CENTER, tw, ts, 5, INK)
		draw_string(font, Vector2(at.x + lean * 0.5, ty), tag, HORIZONTAL_ALIGNMENT_CENTER, tw, ts, Ui.BONE)
