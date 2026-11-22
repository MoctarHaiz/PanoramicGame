extends Screen
## The menu, composed as a title screen: the painted key art (assets/art/ui/menu_keyart.png: Panoramic leaping out
## of a dust cloud, the ring raised, over the level's own painted world) covering the screen, with a soft shade behind
## the title column; embers streaming out of his launch along the leap (_embers); on the right one clean column with
## even gutters, clear of his hand.
## The inked interface (the user, 2026-11-13, of three painted options: "the A, inked gold, but with the RED play in
## the C, bold action"; six blind judges on the kit before it: "a casual puzzle-game kit glued onto an action
## illustration"): the CHAKA ZULU title in angular gold lettering, inked, over a cowhide shield and crossed spears
## (logo.png); its subtitle in cream on a slim dark red band across the shield's foot; PLAY, a flat red plate leaning
## right with a white play mark and heavy slanted white capitals (Ui.cta_button, SlantStyle); the best run on a slim
## dark plate with a gold line (the Red Bob, "BEST" over the count, the three stars); the band, PLAY and the plate
## exactly as wide; the settings on a round button in the top right corner of the screen, in the sky over the title.
## Everything arrives in a short choreography: the logo drops and bounces, the band unrolls, PLAY pops, the rest
## fades in. Then the logo catches the light now and then and PLAY breathes.

const LOGO := "res://assets/art/ui/logo.png"  ## loaded with the menu (a preload held it all run long)
const KEYART := "res://assets/art/ui/menu_keyart.png"  ## the painted title key art (hero + scene in one picture)
## (2026-11-14, a second world) each world's key art: world 2's is its own once painted, else world 1's
const KEYARTS := ["res://assets/art/ui/menu_keyart.png", "res://assets/art/ui/menu_keyart_moon.png",
		"res://assets/art/ui/menu_keyart_stars.png", "res://assets/art/ui/menu_keyart_sky.png"]
## the world picker's cards (_world_picker). (Round 28, the j9_10 judge of the menu, its play 5.0: "two thumbnail
## tiles you can't read at phone size": they were 100 tall; round 39, the j9_12 judge, its play 4.4: "the only gameplay
## hint is a thumbnail about 2cm wide: make the world cards 40% larger": they were 124, the logo takes the height left)
const WORLD_H := 168.0
const WORLD_H_GRID := 92.0  ## (2026-11-15, a fourth world) four cards stand two by two, each this tall
## Each world's card picture: a moment of its play (tools/art/world_cards.py, from the game's captures)
const WORLD_PICS := ["res://assets/art/ui/world_1.png", "res://assets/art/ui/world_2.png", "res://assets/art/ui/world_3.png",
		"res://assets/art/ui/world_4.png"]
const KEYART_FOCUS := 0.8  ## how far the picture falls back away from his chest and the ring (grade.gdshader's focus)
## Where things are in the key art, as shares of its size: the tip of his gauntleted hand (the title
## column keeps clear of it), the left edge of his ring (never pushed off the screen: a tablet shifts the
## picture left), and the dust cloud of his launch (the embers come out of it).
const HAND_U := 0.548
const RING_U := 0.17
const DUST := Rect2(0.0, 0.6, 0.24, 0.38)
const COLUMN_W := 480.0  ## the title column's width (PLAY and the best run)
const LOGO_MIN := 110.0  ## the logo's least height (four worlds: it was 150) ...
const FIT_LEAST := 0.5  ## ... and the least the column is shrunk to keep above a tall banner (_layout)
## (round 33, the j9_11 judge of the menu, its play 4.6: "nothing on screen says what you actually do: the hero lunges
## at empty air; put a readable threat in the right-hand midground") world 1's bandit braced for him in the plain past
## his fist, painted as the key art is (menu_foe.png: kie.ai from the game's bandit and this key art; the game's own
## drawing there lost its check, look 8 to 6: "a small sprite that clashes with the painted hero"): its feet at FOE_FOOT
## of the picture, FOE_H of its height tall, a soft shadow under its boots
const FOE := "res://assets/art/ui/menu_foe.png"
const FOE_FOOT := Vector2(0.532, 0.875)  ## (its check: "a little lower and to the right of the hero's gauntlet, so he stops crowding the fist")
const FOE_H := 0.26
const ART_FADE := 0.28  ## a world chosen: seconds its key art takes to fade in over the last one
## The column's three leaning plates (the subtitle's band, PLAY, the best run) are one width across at any height,
## on one axis: their slanted ends are then parallel strokes of one edge. (Blind round 14: "ragged right edges": the
## three were as wide as one another in their boxes, but a leaning plate loses its lean and its shadow from its box,
## the taller the more, and the best run's own content pushed it wider: 372, 379 and 396 across.)
const PLATE_W := 352.0
## PLAY's box: its plate, its lean (SlantStyle.slant of its height) and its shadow's reach. (Blind round 13: "PLAY is
## bigger than the title, so the brand is the weakest element": it was 440 by 122 under a title 340 wide.)
const PLAY_H := 104.0
const PLAY_W := PLATE_W + 0.3 * (PLAY_H - 9.0) + 0.6 * 9.0
const BEST_DEPTH := 7.0  ## the best run's plate's shadow
const GUTTER := 28.0  ## between his hand and the column, and between the column and the screen's edge
const GEAR_H := 76.0  ## the settings button's height: the best run's plate's face (its row and its margins)
const FOOT_GAP := 14.0  ## between the best run and the settings on the row under PLAY (as between the world cards)
const LETTERS_U := 0.2  ## where the logo's lettering starts under its spears, a share of its height

var _backdrop: SunsetBackdrop  # only when the key art is missing
var _art: TextureRect
var _art_size := Vector2(2556, 1179)
var _foe: Control  # (round 33) the bandit braced for him (world 1), null without its picture
var _embers: CPUParticles2D
var _dust: CPUParticles2D
var _logo_box: Control  # sized by _layout; the logo and its ribbon inside
var _logo: TextureRect
var _logo_tex: Texture2D
var _ribbon: Control
var _ribbon_fit: Control  # holds the ribbon, shrunk to the column
var _column: VBoxContainer
var _board_fit: Control  # holds PLAY and the best run, shrunk with the column on a narrow screen
var _board: VBoxContainer  # PLAY and the best run (no frame round them)
var _play_box: Control
var _play_pop: Control  # unmanaged inside _play_box: what the entrance scales
var _play: JuicyButton
var _best: Control  # the best run's strip on the board (a returning player)
var _foot: HBoxContainer  # the row under PLAY: the best run, the settings at its right end
var _world_buttons: Array[JuicyButton] = []  # the world picker over PLAY, one plate a world
var _gear: JuicyButton
var _fit := 1.0  # the column's contents shrunk to a narrow column (a tablet)
var _pop_u := 1.0  # PLAY's entrance (its pop)


func enter(_data: Dictionary) -> void:
	if ResourceLoader.exists(KEYART):
		_art = TextureRect.new()
		_art.texture = load(_keyart())
		_art_size = _art.texture.get_size()
		_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_art.stretch_mode = TextureRect.STRETCH_SCALE
		_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var grade := ShaderMaterial.new()
		grade.shader = preload("res://src/ui/grade.gdshader")
		grade.set_shader_parameter(&"focus", KEYART_FOCUS)
		_art.material = grade
		add_child(_art)
		_foe = _foe_figure()
		if _foe:
			add_child(_foe)
			_foe.modulate.a = 1.0 if Worlds.current == 0 else 0.0
		if Prefs.motion():
			_embers = _ember_stream()
			add_child(_embers)
			_dust = _dust_drift()
			add_child(_dust)
	else:  # (no key art: the sunset alone)
		_backdrop = SunsetBackdrop.new()
		_backdrop.framing_tree = false
		_backdrop.motes = false
		add_child(_backdrop)
	add_child(_vignette())

	_column = VBoxContainer.new()  # placed by hand in _layout
	_column.alignment = BoxContainer.ALIGNMENT_CENTER
	_column.add_theme_constant_override(&"separation", 18)
	_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_column)

	# the logo, its subtitle ribbon over its foot
	_logo_box = Control.new()
	_logo_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_logo_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_column.add_child(_logo_box)
	_logo = TextureRect.new()
	_logo_tex = load(LOGO)
	_logo.texture = _logo_tex
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if Prefs.motion():
		var shine := ShaderMaterial.new()
		shine.shader = preload("res://src/ui/shine.gdshader")
		shine.set_shader_parameter(&"period", 4.5)
		shine.set_shader_parameter(&"offset", 1.2)
		_logo.material = shine
	_logo_box.add_child(_logo)
	_ribbon = ribbon(tr("MENU_SUBTITLE"), 34, PLATE_W)  # (blind round 14: "subtitle text too small": it was 29)
	_ribbon_fit = Control.new()
	_ribbon_fit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ribbon_fit.add_child(_ribbon)
	_logo_box.add_child(_ribbon_fit)

	# PLAY, and the best run under it: one hero button, one frame (no board round them)
	_board_fit = Control.new()
	_board_fit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board_fit.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_column.add_child(_board_fit)
	_board = VBoxContainer.new()
	_board.add_theme_constant_override(&"separation", 20)
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board_fit.add_child(_board)
	_board.add_child(_world_picker())
	_play_box = Control.new()
	_play_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_play_box.custom_minimum_size = Vector2(PLAY_W, PLAY_H)
	_board.add_child(_play_box)
	_play_pop = Control.new()
	_play_pop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_play_box.add_child(_play_pop)
	_play = Ui.cta_button(tr("PLAY"), PLAY_H, 56)
	_play.pressed.connect(func() -> void: Nav.go(Worlds.screen(), {}, _play.get_global_rect().get_center()))
	_play.idle(0.03)  # (it breathed 0.06: at its widest, PLAY's ends stood out of the column's edge)
	_play_pop.add_child(_play)
	# (round 28, the j9_10 judge: "the settings cog floats unaligned": it stood alone in the sky over the title, out of
	# the column) the settings on the column's grid: at the right end of the row under PLAY, the best run beside it
	_foot = HBoxContainer.new()
	_foot.add_theme_constant_override(&"separation", roundi(FOOT_GAP))
	_foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.add_child(_foot)
	var lead := Control.new()  # (a first player has no best run: the settings alone at the row's right end)
	lead.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lead.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_foot.add_child(lead)
	_gear = _gear_button()
	_gear.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_gear.pressed.connect(func() -> void: Nav.go(&"settings", {}, _gear.get_global_rect().get_center()))
	_foot.add_child(_gear)
	if Save.games_played > 0:
		lead.queue_free()
		_best = _best_strip()
		_foot.add_child(_best)
		_foot.move_child(_best, 0)
		_fit_best()

	resized.connect(_layout)
	Device.changed.connect(_layout)
	_layout()
	_arrive()
	Audio.play_music(&"menu")
	Services.ads.show_banner(true)


## The world picker (the owner, 2026-11-14: "let me choose if I want to play the first world I already have now or the
## second from the start of the game"): one card a world over PLAY, as wide as it between them. (Blind rounds j9_1 to
## j9_5, every one: "the world tabs are plain text plates with no preview of each world's hazards, so nothing hooks a
## tap: turn them into thumbnail cards showing the crocodile or reaper moments ... it is unclear which tab is
## selected") each card is a moment of its world's play in the kit's leaning plate, its name on an ink band along its
## foot; the chosen one framed in gold (the kit's rule: gold is what is on) with a check, the other a little dimmer in a
## dark quiet frame. A tap chooses it: its key art, its best run.
func _world_picker() -> Container:
	var n := Worlds.LIST.size()
	var row: Container
	var each := Vector2((PLATE_W - 14.0) / n, WORLD_H)
	if n <= 3:  # (one row)
		var line := HBoxContainer.new()
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_theme_constant_override(&"separation", 14)
		row = line
	else:  # (two by two)
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override(&"h_separation", 14)
		grid.add_theme_constant_override(&"v_separation", 18)  # (each row's star pill stands over its top edge)
		grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		row = grid
		each = Vector2((PLATE_W - 14.0) / 2.0, WORLD_H_GRID)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in Worlds.LIST.size():
		var b := JuicyButton.new()
		b.custom_minimum_size = each
		var card := _WorldCard.new()
		card.picture = load(WORLD_PICS[i]) if i < WORLD_PICS.size() and ResourceLoader.exists(WORLD_PICS[i]) else null
		card.title = tr(Worlds.LIST[i].title).to_upper()
		card.stars = int(Save.get([&"best_stars", &"best_stars_2", &"best_stars_3", &"best_stars_4"][i]))
		card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(card)
		b.content = card
		b.pressed.connect(_pick_world.bind(i))
		row.add_child(b)
		_world_buttons.append(b)
	_show_world()
	return row


func _show_world() -> void:
	var h := WORLD_H if Worlds.LIST.size() <= 3 else WORLD_H_GRID
	for i in _world_buttons.size():
		var b := _world_buttons[i]
		var on := i == Worlds.current
		for state in [&"normal", &"hover", &"pressed"]:
			b.add_theme_stylebox_override(state, Ui.on_style(h) if on else Ui.plate_style(state == &"pressed", h))
		(b.content as _WorldCard).on = on
		# (round 29, the A/B judge of round 28: "make the selected level obvious (glow the selected card and dim the
		# other) so players know which level PLAY will start; a small checkmark is the only sign") the other one waits
		# in its dark frame, its picture a step down in value; its name stays white (its A/B judge: dimmed whole, "it
		# looks locked even though it already has a star")


## A world's card over its plate (the button's style: the frame): its picture in the plate's leaning face, inside the
## frame, an ink band along its foot with its name, and when chosen a gold check on its top right corner.
class _WorldCard extends Control:
	const INSET := 10.0  ## the picture this far inside the plate's edge (the ink and the frame round it)
	const BAND := 26.0  ## the name's band
	const STAR := 11.0  ## its best run's stars' radius, on a pill across the middle of its top edge
	var picture: Texture2D
	var title := ""
	var stars := 0  ## (round 28) the stars of this world's best run: its rating, as a level card shows it
	var on := false:
		set(value):
			on = value
			queue_redraw()

	func _draw() -> void:
		var st := Ui.plate_style(false, size.y)
		var s := size.y * st.slant
		var outer := PackedVector2Array([Vector2(s, 0.0), Vector2(size.x, 0.0), Vector2(size.x - s, size.y), Vector2(0.0, size.y)])
		var parts := Geometry2D.offset_polygon(outer, -INSET, Geometry2D.JOIN_MITER)
		if parts.is_empty():
			return
		var face: PackedVector2Array = parts[0]
		if on:  # a soft gold glow round the chosen one's frame, outside it
			for k in 7:  # (rings stacked: denser near the frame)
				var grown := Geometry2D.offset_polygon(outer, 3.0 + k * 3.0, Geometry2D.JOIN_ROUND)
				if grown.is_empty():
					continue
				for ring: PackedVector2Array in Geometry2D.clip_polygons(grown[0], outer):
					if not Geometry2D.triangulate_polygon(ring).is_empty():
						draw_colored_polygon(ring, Color(Ui.ON_GOLD, 0.075))
		if picture:
			var uvs := PackedVector2Array()
			for p in face:
				uvs.append(Vector2(p.x / size.x, p.y / size.y))
			# (the blind check of the cards: "so dark they read as locked or disabled": the gold frame and its check say
			# which is chosen)
			var tone := Color.WHITE if on else Color(0.72, 0.72, 0.78)
			draw_polygon(face, PackedColorArray([tone, tone, tone, tone]), uvs, picture)
		var band := PackedVector2Array([Vector2(-10.0, size.y - INSET - BAND), Vector2(size.x + 10.0, size.y - INSET - BAND),
				Vector2(size.x + 10.0, size.y + 10.0), Vector2(-10.0, size.y + 10.0)])
		for part: PackedVector2Array in Geometry2D.intersect_polygons(face, band):
			draw_colored_polygon(part, Color(0.06, 0.03, 0.03, 0.8))
		var edge := face.duplicate()
		edge.append(face[0])
		draw_polyline(edge, Color("140607"), 2.0, true)
		_draw_stars(Vector2(size.x * 0.5 - 4.0, INSET * 0.4))  # (clear of the check on its top right corner)
		var font := Ui.font_slant
		var fs := 21
		var room := size.x - s - INSET * 2.0 - 6.0
		while fs > 14 and font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
			fs -= 1
		var y := size.y - INSET - BAND * 0.5 + fs * 0.36
		var colour := Ui.BONE
		draw_string_outline(font, Vector2(0.0, y), title, HORIZONTAL_ALIGNMENT_CENTER, size.x - s * 0.5, fs, 6, Color("140607"))
		draw_string(font, Vector2(0.0, y), title, HORIZONTAL_ALIGNMENT_CENTER, size.x - s * 0.5, fs, colour)
		if on:  # the gold check: what is on
			var c := Vector2(size.x - 16.0, 12.0)
			draw_circle(c + Vector2(1.5, 3.0), 17.0, Color("140607"))
			draw_circle(c, 17.0, Color("140607"))
			draw_circle(c, 14.0, Ui.ON_GOLD)
			draw_texture_rect(Ui.icon_texture("check-bold"), Rect2(c - Vector2(9, 9), Vector2(18, 18)), false, Ui.ON_INK)

	## The stars of its best run on an ink pill centred on `c`, across the frame's top edge, off its picture (the A/B
	## judge of round 28: "the star strip covers the hero in the Savanna preview"): won ones flat gold in ink, the
	## others plainly empty, a pale grey outline on the ink ("unearned stars are hard to tell from earned ones").
	func _draw_stars(c: Vector2) -> void:
		var step := STAR * 2.25
		var pill := StyleBoxFlat.new()
		pill.bg_color = Color("140607")
		pill.border_color = Color(Ui.INK_GOLD, 0.9)
		pill.set_border_width_all(2)
		pill.set_corner_radius_all(roundi(STAR + 5.0))
		var half := Vector2(step * 1.5 + 7.0, STAR + 5.0)
		draw_style_box(pill, Rect2(c - half, half * 2.0))
		for i in 3:
			var at := c + Vector2((i - 1) * step, 1.0)
			var r := STAR * (1.12 if i == 1 else 1.0)
			if i < stars:
				draw_colored_polygon(StarBadge.points(at, r + 1.5, 0.53), Color("140607"))
				draw_colored_polygon(StarBadge.points(at, r - 0.5, 0.5), StarBadge.GOLD)
			else:
				var line := StarBadge.points(at, r - 1.0, 0.5)
				line.append(line[0])
				draw_polyline(line, Color(0.78, 0.76, 0.72, 0.9), 2.0, true)


func _pick_world(i: int) -> void:
	if i == Worlds.current:
		return
	Save.set_option(&"world", i)
	Worlds.current = i
	GameArt.switch_world()
	_show_world()
	if _art:
		_cross_fade()
		_art.texture = load(_keyart())
		_art_size = _art.texture.get_size()
	_tint_motes(_embers, _dust)
	if _best:  # the best run of the world chosen
		_foot.remove_child(_best)
		_best.queue_free()
		_best = _best_strip()
		_foot.add_child(_best)
		_foot.move_child(_best, 0)
		_fit_best()
	_layout()


## (the recordings' review, 2026-11-20: a world's card tapped, the whole key art changed in one frame, a hard cut
## behind the cards) The picture shown stays over the next one and fades away in ART_FADE; world 1's bandit fades
## with its picture.
func _cross_fade() -> void:
	var old := TextureRect.new()
	old.texture = _art.texture
	old.expand_mode = _art.expand_mode
	old.stretch_mode = _art.stretch_mode
	old.mouse_filter = Control.MOUSE_FILTER_IGNORE
	old.material = _art.material
	old.position = _art.position
	old.size = _art.size
	add_child(old)
	move_child(old, _art.get_index() + 1)
	var t := old.create_tween()
	t.tween_property(old, "modulate:a", 0.0, ART_FADE).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_callback(old.queue_free)
	if _foe:
		_foe.visible = true
		var f := _foe.create_tween()
		f.tween_property(_foe, "modulate:a", 1.0 if Worlds.current == 0 else 0.0, ART_FADE)
		f.tween_callback(func() -> void: _foe.visible = Worlds.current == 0)


## The bandit in the plain (FOE), or null where its picture is missing: a soft shadow on the ground under its boots
## (drawn first, under it), then the picture.
static func _foe_figure() -> Control:
	if not ResourceLoader.exists(FOE):
		return null
	var foe := TextureRect.new()
	foe.texture = load(FOE)
	foe.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	foe.stretch_mode = TextureRect.STRETCH_SCALE
	foe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foe.draw.connect(func() -> void:
		var r := Vector2(foe.size.x * 0.5, foe.size.y * 0.035)
		var feet := Vector2(foe.size.x * 0.5, foe.size.y - r.y * 0.6)
		var pts := PackedVector2Array()
		for i in 24:
			var a := TAU * i / 24.0
			pts.append(feet + Vector2(cos(a) * r.x, sin(a) * r.y))
		foe.draw_colored_polygon(pts, Color(0.12, 0.06, 0.04, 0.45)))
	return foe


static func _keyart() -> String:
	var own: String = KEYARTS[Worlds.current]
	return own if ResourceLoader.exists(own) else KEYART


func _exit_tree() -> void:
	if Device.changed.is_connected(_layout):
		Device.changed.disconnect(_layout)


## The settings: the HUD's pause plate's twin (a dark leaning plate in a thin gold line, a flat cream gear), anchored
## in a corner of the screen. (Blind round 11: "round gold-bezel gear" beside the flat red PLAY: "mixed kits"; it was
## a round button of carved wood in a gold ring.)
func _gear_button() -> JuicyButton:
	return Ui.plate_button("gear-chunky", Vector2(roundf(GEAR_H * 1.22), GEAR_H))


## The best run on PLAY's dark twin, exactly as wide: a flat plate of dark ink leaning as PLAY does, an ink line, a
## thin gold one inside it, a small hard shadow; on it the Red Bob, "BEST" in gold and the count in cream in the
## kit's leaning capitals, and at its right end the three stars, flat gold in ink (the ones still to win a thin gold
## outline). (Blind round 11: "glossy BEST pill with a gold bezel, puffy stars" beside the flat PLAY: "mixed kits";
## it was a rounded plate of dark glass.)
func _best_strip() -> Control:
	var strip := PanelContainer.new()
	var st := SlantStyle.new()
	st.face = Color("1c1310")
	st.shade = st.face
	st.ink_width = 5.0
	st.line = Color(Ui.INK_GOLD, 0.9)
	st.line_inset = 5.0
	st.line_width = 2.0
	st.depth = BEST_DEPTH
	st.content_margin_left = 34.0
	st.content_margin_right = 32.0
	st.content_margin_top = 7.0
	st.content_margin_bottom = 7.0 + st.depth
	strip.add_theme_stylebox_override(&"panel", st)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(_best_row(1.0))
	return strip


## The best run's plate as wide across as PLAY's less the settings' and the gap (round 28: the row under PLAY): its box
## is its plate, its lean and its shadow's reach, and its row as big as fits it (French's "RECORD" is longer than
## "BEST": at full size its plate stood out of the column's edge). Measured once it is in the tree: a label outside it
## has no measure yet.
func _fit_best() -> void:
	var st := _best.get_theme_stylebox(&"panel") as SlantStyle
	var row := _best.get_child(0) as Control
	var box := _best_box(row, st) - _gear.custom_minimum_size.x - FOOT_GAP
	var room := box - st.content_margin_left - st.content_margin_right
	var need := row.get_combined_minimum_size().x
	if need > room:
		_best.remove_child(row)
		row.free()
		row = _best_row(room / need * 0.98)
		_best.add_child(row)
		box = _best_box(row, st) - _gear.custom_minimum_size.x - FOOT_GAP
	_best.custom_minimum_size.x = box


## The best run's row, `k` of its full size: the Red Bob, the count and "BEST". (Round 28, the j9_10 judge: "the BEST
## stars have no meaning shown": the three stars of a world's best run are on its card now, as a level's rating.)
func _best_row(k: float) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", roundi(10 * k))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bob := TextureRect.new()
	bob.texture = BobView.texture()
	bob.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bob.custom_minimum_size = Vector2(46, 46) * k
	bob.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(bob)
	row.add_child(Ui.label(str(Save.best(&"bobs")), roundi(46 * k), Ui.BONE))
	var best := Ui.label(tr("BEST"), roundi(30 * k), Ui.INK_GOLD)
	best.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(best)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	return row


## The width of the best run's box round `row`: PLATE_W across its plate at any height.
func _best_box(row: Control, st: SlantStyle) -> float:
	var h := row.get_combined_minimum_size().y + st.content_margin_top + st.content_margin_bottom
	return PLATE_W + st.slant * (h - st.depth) + 0.6 * st.depth


## The subtitle on the beadwork ribbon (its folded ends stay their size: 9-sliced; trimmed a little:
## round 11's tails were oversized). `width` (UI r23, the judges of j19: "the subtitle ribbon, Play and the
## BEST panel are three different widths"): the band exactly that wide, its words as big as fit between its
## leaning ends (`font_size` at most).
static func ribbon(text: String, font_size: int, width := 0.0) -> Control:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# (2026-11-13, the inked interface: cream on a slim dark red band, flat, an ink line and a thin gold one; it was a
	# notched satin ribbon with white rounded letters)
	var label := Ui.display_text(text, font_size, Color("f7e9cc"), Color("2a0705"))
	label.outline_width = maxf(roundf(font_size * 0.07), 2.0)
	label.depth = 0.0
	label.highlight = 0.0
	label.shadow = Color(0, 0, 0, 0)
	label.refresh()
	# its words as big as fit between its leaning ends. (Blind round 14: "subtitle text too small": this loop read
	# the label's combined minimum size, which a control outside the tree never measures again, so it always ran
	# down to its floor, 18; and it gave the label the size asked, not the display face's share of it.)
	while width > 0.0 and label.custom_minimum_size.x + font_size > width and font_size > 18:
		font_size -= 1
		label.tracking = roundf(font_size * 0.03)
		label.font_size = roundi(font_size * Ui.DISPLAY_SCALE)
	var h := roundf(font_size * 1.9)
	var w := width if width > 0.0 else label.custom_minimum_size.x + h * 1.6
	var band := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("7c1410")
	style.border_color = Color("160506")
	style.set_border_width_all(maxi(roundi(h * 0.07), 2))
	style.set_corner_radius_all(3)
	style.skew = Vector2(0.3, 0.0)  # (blind round 12: "four unrelated shapes stacked": it leans as PLAY and the plate under it do)
	style.shadow_color = Color(0.05, 0.02, 0.03, 0.5)
	style.shadow_size = 0
	style.shadow_offset = Vector2(3, 5)
	band.add_theme_stylebox_override(&"panel", style)
	band.size = Vector2(w, h)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(band)
	var gold := ColorRect.new()  # the thin gold line along its foot, inside the ink
	gold.color = Color("e9b23a")
	gold.size = Vector2(w - h * 0.5, maxf(roundf(h * 0.045), 1.0))
	gold.position = Vector2(h * 0.25, h - style.border_width_bottom - gold.size.y - roundf(h * 0.1))
	gold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(gold)
	label.size = Vector2(w, h * 0.9)
	holder.add_child(label)
	holder.custom_minimum_size = Vector2(w, h)
	holder.size = holder.custom_minimum_size
	holder.pivot_offset = holder.size / 2
	return holder


func _vignette() -> TextureRect:
	var v := TextureRect.new()
	v.texture = Fx.vignette_texture()
	v.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	v.stretch_mode = TextureRect.STRETCH_SCALE
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.modulate = Color(0.2, 0.05, 0.04, 0.4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v


## Embers streaming out of the dust cloud of his launch along his leap (up and to the right), fast,
## then slowing and rising as they cool: hot white-gold streaks turning orange, stretched along their
## way (j15: "dust and embers uniform and directionless").
func _ember_stream() -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.material = Fx.additive()
	p.texture = _streak_texture()
	p.amount = 44
	p.lifetime = 2.2
	p.preprocess = 2.2  # already flowing on the first frame
	p.randomness = 0.5
	p.lifetime_randomness = 0.4
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.direction = Vector2(0.78, -0.62)
	p.spread = 16.0
	p.initial_velocity_min = 150.0
	p.initial_velocity_max = 380.0
	p.damping_min = 55.0
	p.damping_max = 110.0
	p.gravity = Vector2(10, -24)  # the heat lifts them as they slow
	p.particle_flag_align_y = true
	p.scale_amount_min = 0.35
	p.scale_amount_max = 1.0
	var curve := Curve.new()  # they shrink as they cool
	curve.add_point(Vector2(0, 1.0))
	curve.add_point(Vector2(1, 0.35))
	p.scale_amount_curve = curve
	_tint_motes(p, null)
	return p


## A little of his dust still drifting back off the cloud, slow and soft, against the leap.
func _dust_drift() -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = Fx.puff_texture()
	p.amount = 10
	p.lifetime = 3.5
	p.preprocess = 3.5
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.direction = Vector2(-0.8, -0.5)
	p.spread = 25.0
	p.initial_velocity_min = 14.0
	p.initial_velocity_max = 40.0
	p.gravity = Vector2(0, -6)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.1
	_tint_motes(null, p)
	return p


## The embers' and the dust's colours, the chosen world's: world 1's hot white-gold embers turning orange and its warm
## dust; the Moon Kingdom's (its key art lit by the moon) cold silver sparks turning a spirit turquoise, and silver dust.
static func _tint_motes(embers: CPUParticles2D, dust: CPUParticles2D) -> void:
	var moon := Worlds.is_moon()
	if embers:
		var fade := Gradient.new()
		fade.offsets = PackedFloat32Array([0.0, 0.08, 0.45, 1.0])
		fade.colors = PackedColorArray([Color(0.86, 0.94, 1, 0.0), Color(0.84, 0.93, 1, 0.9), Color(0.42, 0.9, 0.88, 0.7),
				Color(0.2, 0.55, 0.7, 0.0)]) if moon else PackedColorArray([Color(1, 0.86, 0.52, 0.0), Color(1, 0.8, 0.42, 1.0),
				Color(1, 0.5, 0.14, 0.8), Color(0.9, 0.24, 0.05, 0.0)])
		embers.color_ramp = fade
	if dust:
		var c := Color(0.7, 0.76, 0.86) if moon else Color(0.92, 0.8, 0.62)
		var fade := Gradient.new()
		fade.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
		fade.colors = PackedColorArray([Color(c, 0.0), Color(c, 0.22), Color(c.darkened(0.02), 0.0)])
		dust.color_ramp = fade


static var _streak: GradientTexture2D


## A soft spark stretched along its way: an elongated radial glow (6 x 30), its long side its Y axis.
static func _streak_texture() -> GradientTexture2D:
	if not _streak:
		_streak = GradientTexture2D.new()
		_streak.width = 12
		_streak.height = 56
		_streak.fill = GradientTexture2D.FILL_RADIAL
		_streak.fill_from = Vector2(0.5, 0.5)
		_streak.fill_to = Vector2(1.0, 0.5)
		_streak.gradient = Gradient.new()
		_streak.gradient.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		_streak.gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	return _streak


## The key art covers the screen, shifted left where the screen is narrower than it (a tablet) so his
## hand stays clear of the title column (never so far that his ring leaves the screen); the column on
## the right, GUTTER from his hand and from the safe area; the logo sized to the height left.
func _layout() -> void:
	var v := size
	if v.x <= 0.0 or v.y <= 0.0:
		return
	var insets := Device.insets()
	var right := v.x - insets.z - GUTTER
	var col_left := right - COLUMN_W
	var hand := 0.0
	if _art:
		var s := maxf(v.x / _art_size.x, v.y / _art_size.y)
		var art := _art_size * s
		var x0 := (v.x - art.x) / 2.0
		if x0 + HAND_U * art.x > col_left - GUTTER:  # shift it left, as far as it covers and the ring stays on
			x0 = maxf(col_left - GUTTER - HAND_U * art.x, maxf(v.x - art.x, -RING_U * art.x))
		_art.position = Vector2(x0, (v.y - art.y) / 2.0)
		_art.size = art
		hand = x0 + HAND_U * art.x
		if _foe:  # in the picture: its feet (its picture's foot, in the middle) at FOE_FOOT, FOE_H of it tall
			var pic := (_foe as TextureRect).texture.get_size()
			_foe.size = pic * (FOE_H * art.y / pic.y)
			_foe.position = _art.position + art * FOE_FOOT - Vector2(_foe.size.x * 0.5, _foe.size.y)
			_foe.visible = Worlds.current == 0 or _foe.modulate.a > 0.0  # (it fades with its picture: _cross_fade)
		var m := _art.material as ShaderMaterial  # the shade behind the column, in the picture's own UV
		m.set_shader_parameter(&"shade_at", (Vector2(right - COLUMN_W * 0.5, v.y * 0.5) - _art.position) / art)
		m.set_shader_parameter(&"shade_size", Vector2(COLUMN_W * 1.05, v.y * 0.72) / art)
		for p: CPUParticles2D in [_embers, _dust]:
			if p:
				p.position = _art.position + art * DUST.get_center()
				p.emission_rect_extents = art * DUST.size * 0.5
		if _embers:
			_embers.scale_amount_min = 0.3 * s / 0.54
			_embers.scale_amount_max = 0.8 * s / 0.54
	col_left = maxf(col_left, hand + GUTTER)
	var col_w := right - col_left
	_fit = clampf(col_w / COLUMN_W, 0.6, 1.0)
	var w := COLUMN_W * _fit
	# PLAY and the best run, shrunk as one to a narrow column
	_play_pop.size = Vector2(PLAY_W, PLAY_H)
	_play_pop.pivot_offset = _play_pop.size / 2
	_play_pop.scale = Vector2.ONE * _pop_u
	_play.size = _play_pop.size
	_board.size = Vector2.ZERO
	_board.size = Vector2(PLAY_W, _board.get_combined_minimum_size().y)
	# PLAY and the best run on one axis: each plate's middle is its box's less its lean's and its shadow's reach
	_play_pop.position.x = (_board.size.x - PLAY_W) / 2.0
	# the logo takes the height left (round 28: the settings on the row under PLAY, nothing over the title to keep
	# clear of)
	var top := insets.y + 18.0
	var bottom := v.y - Device.bottom_with_banner() - Device.ad_gap() - 18.0
	var rest := 0.0
	var ribbon_size := Vector2.ZERO
	# (2026-11-22: the iPhone 16 Pro Max's banner is 96 units, not the 78 these layouts were checked at; the column ran
	# past the room above it and the settings' gear lay under the ad, against AdMob's rule) where even the smallest
	# logo leaves too little room, the column is shrunk as one until it fits
	for i in 3:
		_board.scale = Vector2(_fit, _fit)
		_board_fit.custom_minimum_size = _board.size * _fit
		rest = _board.size.y * _fit + 18.0
		var rk := minf(1.0, PLATE_W * _fit / _ribbon.size.x)  # the band exactly as wide across as PLAY's plate
		_ribbon_fit.scale = Vector2(rk, rk)
		ribbon_size = _ribbon.size * rk
		var short := LOGO_MIN + ribbon_size.y * 0.55 + rest - (bottom - top)
		if short <= 0.5 or _fit <= FIT_LEAST:
			break
		_fit = maxf(_fit * (1.0 - short / (rest - 18.0 + ribbon_size.y * 0.55)), FIT_LEAST)
	w = COLUMN_W * _fit
	var centre_x := col_left + col_w / 2.0
	var logo_h := clampf(bottom - top - rest - ribbon_size.y * 0.55, LOGO_MIN, 330.0)  # (four worlds: it was 150 at least)
	var logo_w := logo_h * _logo_tex.get_width() / _logo_tex.get_height()
	if logo_w > w * 1.02:
		logo_w = w * 1.02
		logo_h = logo_w * _logo_tex.get_height() / _logo_tex.get_width()
	var y := top + (bottom - top - (logo_h + ribbon_size.y * 0.45 + rest)) / 2.0
	var box_w := maxf(logo_w, ribbon_size.x)
	_logo_box.custom_minimum_size = Vector2(box_w, logo_h + ribbon_size.y * 0.45)
	_logo.size = Vector2(logo_w, logo_h)
	_logo.position = Vector2((box_w - logo_w) / 2, 0)
	_logo.pivot_offset = _logo.size / 2
	# across the shield's foot, on the plates' axis (a leaning plate's middle is left of its box's by 0.3 of its shadow)
	_ribbon_fit.position = Vector2((box_w - ribbon_size.x) / 2 - 2.6 * _fit, logo_h - ribbon_size.y * 0.55)
	_column.size = Vector2(box_w, 0)
	_column.reset_size()
	var col_h := _column.get_combined_minimum_size().y
	_column.size = Vector2(maxf(box_w, w), col_h)
	_column.position = Vector2(centre_x - _column.size.x / 2, y)


## The entrance, played as the transition opens.
func _arrive() -> void:
	var t := create_tween().set_parallel(true)
	_logo.position.y -= 420.0
	t.tween_property(_logo, "position:y", _logo.position.y + 420.0, 0.75).set_delay(0.15) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_ribbon.scale = Vector2(0.0, 1.0)
	t.tween_property(_ribbon, "scale", Vector2.ONE, 0.45).set_delay(0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pop_play(0.0)
	t.tween_method(_pop_play, 0.0, 1.0, 0.5).set_delay(0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_board_fit.modulate.a = 0.0
	t.tween_property(_board_fit, "modulate:a", 1.0, 0.3).set_delay(0.55)
	for c: Control in [_best, _gear]:
		if c:
			c.modulate.a = 0.0
			t.tween_property(c, "modulate:a", 1.0, 0.4).set_delay(0.9)


func _pop_play(u: float) -> void:
	_pop_u = u
	_play_pop.scale = Vector2.ONE * u


func _process(_delta: float) -> void:
	GameArt.collect_preloaded()


func back() -> void:
	get_tree().quit()
