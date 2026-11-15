class_name OrbitEnd
extends Control
## World 3's end: the night's STAR CHART, its own (not the other worlds' panel). Over the sky, darkened: the title
## (the Sun Gate reached, or the night took him); the three ancestors as three great stars, each lit in turn when it
## was woken (hollow when not), a burst and a note each; the score counting up in the beadwork disc, under it the
## beads gathered and the star-eaters banished; a NEW BEST bead-stamp; PLAY AGAIN and Home. On the right, the
## WEAVER'S RANK: its three goals, each met this run ticked in turn, and RANK UP when all three are (a narrow screen:
## the rank and its beads in the top corner).

const INK := Color("120a24")
const GOLD := Color("ffd36b")
const CREAM := Color("fff1d6")
const STAR_STEP := 0.35
const GOALS_AT := 0.4 + STAR_STEP * 3.0 + 0.5  ## when the goals met this run start to tick
const GOAL_STEP := 0.4
const WIDE := 1150.0  ## a screen this wide (units) has the goals beside the result

var world: OrbitWorld
var news := {}
var _clock := 0.0
var _won := false
var _shown := 0.0
var _played := 0
var _row: HBoxContainer
var _panel := StyleBoxFlat.new()
var _new_goals: Array[int] = []  ## the goals this run met, in order
var _goal_sounds := 0


static func open(host: Control, w: OrbitWorld, found: Dictionary, home: Callable, again: Callable) -> OrbitEnd:
	var e := OrbitEnd.new()
	e.world = w
	e.news = found
	for k in 3:
		if int(found.get("goals_after", 0)) & (1 << k) and not int(found.get("goals_before", 0)) & (1 << k):
			e._new_goals.append(k)
	e._panel.bg_color = Color(INK, 0.86)
	e._panel.set_corner_radius_all(30)
	e._panel.border_color = Color(0.5, 0.42, 0.85, 0.95)
	e._panel.set_border_width_all(3)
	e._won = w.state == OrbitWorld.State.WON
	e.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	e.mouse_filter = Control.MOUSE_FILTER_STOP
	e.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # (BeadArt's beads)
	host.add_child(e)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 26)
	var home_button := StarButton.make("", "house-fill", Vector2(92, 92))
	home_button.pressed.connect(home)
	row.add_child(home_button)
	var go := StarButton.make(TranslationServer.translate("PLAY_AGAIN"), "arrow-counter-clockwise-bold", Vector2(380, 104), true)
	go.pressed.connect(again)
	go.idle(0.03)
	row.add_child(go)
	e.add_child(row)
	e._row = row
	row.modulate.a = 0.0
	var t := row.create_tween()
	t.tween_interval(0.5)
	t.tween_property(row, "modulate:a", 1.0, 0.3)
	e.modulate.a = 0.0
	e.create_tween().tween_property(e, "modulate:a", 1.0, 0.3)
	Audio.play_sfx(&"panel_open")
	return e


func _process(delta: float) -> void:
	_clock += delta
	_row.size = _row.get_combined_minimum_size()
	_row.position = Vector2((size.x - _row.size.x) * 0.5, size.y - 36.0 - _row.size.y)
	var target := float(world.score)
	if _clock > 0.4 + STAR_STEP * 3.0:
		_shown = move_toward(_shown, target, maxf(target / 0.8, 30.0) * delta)
	for k in 3:
		if _played == k and _clock > 0.4 + STAR_STEP * k:
			_played += 1
			if k < world.stars():
				Audio.play_tuned(&"star", k)
	if _goal_sounds < _new_goals.size() and _clock > GOALS_AT + GOAL_STEP * _goal_sounds:
		Audio.play_tuned(&"star", 2 + _goal_sounds)
		_goal_sounds += 1
	queue_redraw()


func _draw() -> void:
	var v := size
	draw_rect(Rect2(Vector2.ZERO, v), Color(0.03, 0.02, 0.09, 0.72))
	# a beadwork band across the top and the bottom
	for row: float in [12.0, v.y - 12.0]:
		var n := int(v.x / 22.0)
		for k in n + 1:
			var p := Vector2(k * 22.0 + 11.0, row)
			BeadArt.bead(self, p, 8.0, OrbitView.BEAD_TONES[(k / 2) % OrbitView.BEAD_TONES.size()])
	var f: Font = Ui.font_slant
	var wide := v.x >= WIDE
	var cx := v.x * (0.33 if wide else 0.5)
	var title := TranslationServer.translate("W3_GATE_REACHED" if _won else "W3_NIGHT_TOOK")
	_text(f, title, 64, Vector2(cx, v.y * 0.13), GOLD if _won else CREAM)
	if news.has("goals"):
		if wide:
			_draw_goals(Vector2(v.x * 0.775, v.y * 0.24), minf(520.0, v.x * 0.36))
		else:
			_draw_rank_chip(Vector2(v.x - 40.0, 58.0))
	# the three ancestors
	for k in 3:
		var at := Vector2(cx + (k - 1) * 150.0, v.y * 0.28)
		var lit := k < world.stars()
		var since := _clock - (0.4 + STAR_STEP * k)
		var pop := 1.0
		if lit and since > 0.0:
			pop = 1.0 + 0.5 * exp(-since * 7.0)
		elif lit:
			lit = false
		if lit:
			for r in 12:
				var a := TAU * r / 12.0 + _clock * 0.3
				draw_line(at + Vector2.from_angle(a) * 52.0, at + Vector2.from_angle(a) * 84.0, Color(1.0, 0.85, 0.45, 0.45), 5.0, true)
		OrbitView._star(self, at, 56.0 * pop, 20.0 * pop, 8, INK, 7.0)
		OrbitView._star(self, at, 56.0 * pop, 20.0 * pop, 8, Color("ffc94a") if lit else Color(0.24, 0.2, 0.42), 0.0)
		if lit:
			OrbitView._star(self, at, 26.0 * pop, 9.0 * pop, 8, Color("fff6d8"), 0.0)
	# the score in its disc
	var disc := Vector2(cx, v.y * 0.5)
	BeadArt.dot(self, disc, 64.0, INK)
	for k in 36:
		var a := TAU * k / 36.0 + _clock * 0.25
		BeadArt.shiny(self, disc + Vector2.from_angle(a) * 64.0, 6.0, OrbitView.BEAD_TONES[k % OrbitView.BEAD_TONES.size()])
	_text(f, str(int(round(_shown))), 50, disc + Vector2(0, 18), CREAM)
	var line := "%d / %d %s     %d %s" % [world.beads_got, world.beads.size(), TranslationServer.translate("W3_BEADS"),
			world.knocked, TranslationServer.translate("W3_BANISHED")]
	if world.best_streak >= 2:
		line += "     " + TranslationServer.translate("W3_BEST_STREAK").format([world.best_streak])
	_text(Ui.font_strong, line, 24, disc + Vector2(0, 98), Color(CREAM, 0.85))
	# how near he came: the way to the Sun Gate (a lost night), or the ancestors left asleep
	if _clock > 0.4 + STAR_STEP * 3.0:
		var k := clampf((_clock - (0.4 + STAR_STEP * 3.0)) / 0.3, 0.0, 1.0)
		if not _won:
			var got := world.progress()
			var was := float(news.get("was_progress", 0.0))
			var words: String = TranslationServer.translate("W3_WAY").format([int(got * 100.0)])
			if was > got:
				words = TranslationServer.translate("W3_WAY_BEST").format([int(got * 100.0), int(was * 100.0)])
			_text(Ui.font_strong, words, 26, disc + Vector2(0, 130), Color(GOLD, k))
			var x0 := cx - 300.0
			var n := 40
			for j in n + 1:
				var t := float(j) / n
				var at := Vector2(x0 + t * 600.0, disc.y + 152.0)
				BeadArt.bead(self, at, 6.0, Color(Color(GOLD) if t <= got else Color(0.3, 0.26, 0.48), k))
			if was > got:
				var b := Vector2(x0 + was * 600.0, disc.y + 152.0)
				OrbitView._star(self, b, 15.0, 5.5, 4, Color(INK, k), 4.0)
				OrbitView._star(self, b, 15.0, 5.5, 4, Color(CREAM, k), 0.0)
		elif world.stars() < 3:
			var left := 3 - world.stars()
			var words: String = TranslationServer.translate("W3_ASLEEP_1") if left == 1 \
					else TranslationServer.translate("W3_ASLEEP_N").format([left])
			_text(Ui.font_strong, words, 26, disc + Vector2(0, 130), Color(Color("3fd0c9"), k))
	if news.get("best", false) and _clock > 0.4 + STAR_STEP * 3.0 + 0.8:
		# a gold-beaded seal stamped down beside it
		var at := disc + Vector2(180, -6)
		var k := clampf((_clock - (0.4 + STAR_STEP * 3.0 + 0.8)) / 0.15, 0.0, 1.0)
		var r := 54.0 * (2.0 - k)
		BeadArt.dot(self, at, r, Color(INK, k))
		for j in 22:
			BeadArt.shiny(self, at + Vector2.from_angle(TAU * j / 22.0 - _clock * 0.4) * r, 5.4 * (2.0 - k), Color(GOLD, k), 0.6 * k)
		_text(f, TranslationServer.translate("NEW_BEST"), 22, at + Vector2(0, 8), Color(GOLD, k))


## The weaver's rank: a panel `w` wide, its top middle at `top`: the rank and its three beads, the three goals (each
## met this run ticked in turn, popping), then RANK UP when all three are.
func _draw_goals(top: Vector2, w: float) -> void:
	var goals: Array = news.goals
	var before := int(news.goals_before)
	var rank := int(news.rank)
	var h := 330.0 if news.get("rank_up", false) else 270.0
	draw_style_box(_panel, Rect2(top.x - w * 0.5, top.y, w, h))
	var f: Font = Ui.font_slant
	var head := TranslationServer.translate("W3_RANK").format([rank + 1]).to_upper()
	var hw := f.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
	var hx := top.x - (hw + 90.0) * 0.5
	draw_string_outline(f, Vector2(hx, top.y + 56.0), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, 12, INK)
	draw_string(f, Vector2(hx, top.y + 56.0), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, GOLD)
	var size := 26
	for g: Array in goals:
		while size > 16 and Ui.font_strong.get_string_size(WeaverGoals.text(g), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > w - 90.0:
			size -= 1
	var shown := before
	for k in 3:
		var order := _new_goals.find(k)
		var pop := 1.0
		if order >= 0:
			var since := _clock - (GOALS_AT + GOAL_STEP * order)
			if since >= 0.0:
				shown |= 1 << k
				pop = 1.0 + 0.8 * exp(-since * 8.0)
		var bead := Vector2(hx + hw + 26.0 + k * 28.0, top.y + 45.0)
		if shown & (1 << k):
			BeadArt.shiny(self, bead, 11.0 * pop, WeaverGoals.MET)
		else:
			BeadArt.bead(self, bead, 11.0, Color(0.32, 0.28, 0.5))
		var at := Vector2(top.x - w * 0.5 + 34.0, top.y + 112.0 + k * 50.0)
		if order >= 0 and shown & (1 << k):
			# met this run: a bright band behind its line as it ticks
			var glow := clampf(pop - 1.0, 0.0, 0.8) / 0.8
			BeadArt.glow(self, at + Vector2(w * 0.4, -9.0), w * 0.45, Color(WeaverGoals.MET, 0.18 + 0.3 * glow))
		WeaverGoals.draw_row(self, at, WeaverGoals.text(goals[k]), shown & (1 << k) != 0, size, pop)
	if news.get("rank_up", false):
		var since := _clock - (GOALS_AT + GOAL_STEP * _new_goals.size() + 0.2)
		if since > 0.0:
			var k := clampf(since / 0.2, 0.0, 1.0)
			var s := int(44.0 * (1.0 + 0.6 * exp(-since * 7.0)))
			_text(f, TranslationServer.translate("W3_RANK_UP"), s, Vector2(top.x, top.y + h - 30.0), Color(Color("ffb347"), k))


## On a narrow screen: the rank and its three beads, right-aligned at `at` (its baseline's right end).
func _draw_rank_chip(at: Vector2) -> void:
	var f: Font = Ui.font_slant
	var mask := int(news.goals_after) if not news.get("rank_up", false) else 7
	var head := TranslationServer.translate("W3_RANK").format([int(news.rank) + 1])
	var hw := f.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	var x := at.x - hw - 90.0
	draw_string_outline(f, Vector2(x, at.y), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 10, INK)
	draw_string(f, Vector2(x, at.y), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, GOLD)
	for k in 3:
		var b := Vector2(at.x - 70.0 + k * 26.0, at.y - 9.0)
		if mask & (1 << k):
			BeadArt.shiny(self, b, 10.0, WeaverGoals.MET)
		else:
			BeadArt.bead(self, b, 10.0, Color(0.32, 0.28, 0.5))


func _text(f: Font, text: String, size: int, at: Vector2, colour: Color) -> void:
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := at - Vector2(w * 0.5, 0)
	draw_string_outline(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 14, INK)
	draw_string(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, colour)
