class_name OrbitEnd
extends Control
## World 3's end: the night's STAR CHART, its own (not the other worlds' panel). Over the sky, darkened: the title
## (the Sun Gate reached, or the night took him); the three ancestors as three great stars, each lit in turn when it
## was woken (hollow when not), a burst and a note each; the score counting up in the beadwork disc, under it the
## beads gathered and the star-eaters banished; a NEW BEST bead-stamp; PLAY AGAIN and Home. On the right, the
## WEAVER'S RANK: its three goals, each met this run ticked in turn, and RANK UP when all three are; under it the
## LONG THREAD: the run's star-beads strung on it, filling, the next pattern to win and how many beads to go, or the
## new pattern won (a narrow screen: the rank and its beads in the top corner, the beads to go under them).
## A wide screen gives him the left: Panoramic himself, big, on a stone of his own: springing into his victory pose on
## the Sun Gate's stone in its rays, or down on one knee on a moonlit stone (the judges: "the hero a sliver behind the
## stars ... make the end card one big focal result"); the world's own figure of him is hidden meanwhile (on a narrow
## screen too, where there is no room for him).

const INK := Color("120a24")
const GOLD := Color("ffd36b")
const CREAM := Color("fff1d6")
const STAR_STEP := 0.35
const GOALS_AT := 0.4 + STAR_STEP * 3.0 + 0.5  ## when the goals met this run start to tick
const GOAL_STEP := 0.4
const RANK_PUNCH := 0.32  ## the rank's line swells this much more as it goes up, settling
const RANK_RIPPLE := 0.06  ## seconds between its three beads' (and ticks') swells
const BURST_TIME := 0.55  ## RANK UP's burst of beads, in seconds
const BURST_BEADS := 16
const BURST_SPREAD := 26.0  ## units its fans open over and under its words' middle
const WIDE := 1150.0  ## a screen this wide (units) has the goals beside the result
const RANK_TAG_GAP := 30.0  ## (narrow) units between the rank chip's beads and RANK UP beside them
const HERO_REACH := 124.0  ## (wide) units his ring reaches right of his feet: the middle column's lines keep off it
const STATS_MIN := 20  ## the run's tally shrinks to this size on one line before it takes two
const FILL := 1.0  ## seconds the run's beads take to be strung on the long thread
const HERO_H := 255.0  ## his height on a wide screen's left
const HERO_FPS := 14.0
const PLINTH := 130.0  ## the radius of the stone he stands on
const HEAD := preload("res://assets/art/ui/head.png")  ## his face where a lost night ended, on the way's line
const WAY_FACE := 28.0  ## its side (in a gold ring, an ink one round it)
const BEST_TONE := Color("dffcf8")  ## his best: the sky dial's pale tick, and "(best N%)" in the same tone
const BEST_REACH := Color(0.5, 0.62, 0.68)  ## the way's beads he came along before but not this night, to his best
const HOME_TONE := Color("c8743a")  ## the way's start: the dial's copper bead, his home stone
const SUN_TONE := Color("ffb83a")  ## its end: the dial's sun, the Sun Gate
## A lost night past his best (round 94): his face sets off from the old best's tick RECORD_AT seconds in, runs to
## tonight's end in RECORD_RUN, the way won strung behind it, then swells (RECORD_PUNCH) and throws out a ring of
## beads, shrinking away solid in RECORD_BURST
const RECORD_AT := 0.4 + STAR_STEP * 3.0 + 0.3
const RECORD_RUN := 0.6
const RECORD_PUNCH := 0.35
const RECORD_BURST := 0.55

var world: OrbitWorld
var news := {}
var _clock := 0.0
const PAGE_RISE := 0.3  ## the page rises from the bottom edge in this long
const ROW_AT := 0.5  ## its buttons pop up then
var _won := false
var _stones := OrbitView.stones_tex()  # (held while the card is up: drawn each frame)
var _shown := 0.0
var _played := 0
var _row: HBoxContainer
var _panel := StyleBoxFlat.new()
var _new_goals: Array[int] = []  ## the goals this run met, in order
var _goal_sounds := 0
var _thread_at := 0.0  ## when the long thread starts to fill
var _thread_sound := false
var _rank_sound := false
var _hero: Sprite2D
var _hero_base := 1.0
var world_hero: CanvasItem  ## the world's figure of him (the screen sets it): hidden while he stands here
var _stone_info := {}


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
	e._thread_at = GOALS_AT + GOAL_STEP * e._new_goals.size() + (0.55 if found.get("rank_up", false) else 0.15)
	e.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	e.mouse_filter = Control.MOUSE_FILTER_STOP
	e.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # (BeadArt's beads)
	host.add_child(e)
	e._stone_info = (load(OrbitView.STONES_JSON) as JSON).data
	e._hero = OrbitHero.figure(&"win" if e._won else &"crouch", 0, HERO_H)
	e._hero_base = e._hero.scale.y
	e._hero.visible = false
	e.add_child(e._hero)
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
	# (round 50: the page and its buttons faded in, see-through over the run's last frame: the page rises solid from
	# the bottom edge, eased out, never past its place; the buttons pop up from 0.6, as world 4's logbook)
	row.visible = false
	Audio.play_sfx(&"panel_open")
	return e


func _process(delta: float) -> void:
	_clock += delta
	_row.size = _row.get_combined_minimum_size()
	_row.pivot_offset = _row.size * 0.5
	if not _row.visible and _clock > ROW_AT:
		_row.visible = true
		_row.scale = Vector2(0.6, 0.6)
		_row.create_tween().tween_property(_row, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var wide := size.x >= WIDE
	var mid := size.x * 0.41 if wide else size.x * 0.5  # (under the result: the left is his, the right the goals')
	_hero.visible = wide
	if world_hero:  # (a narrow screen has no room for him: the world's figure of him stood half hidden behind the
		world_hero.visible = false  # ancestors and the score's disc, "tucked behind the ring": the card is the result's alone)
	if wide:
		_place_hero()
	_row.position = Vector2(mid - _row.size.x * 0.5, size.y - 36.0 - _row.size.y)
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
	if not _rank_sound and _rank_up_since() >= 0.0:
		_rank_sound = true
		Audio.play_sfx(&"new_best")
	if not _thread_sound and news.has("string_after") \
			and WeaverThreads.count(_strung()) > WeaverThreads.count(int(news.string_before)):
		_thread_sound = true
		Audio.play_tuned(&"star", 6)
	queue_redraw()


func _draw() -> void:
	var v := size
	draw_rect(Rect2(Vector2.ZERO, v), Color(0.03, 0.02, 0.09, 0.72 * clampf(_clock / PAGE_RISE, 0.0, 1.0)))
	draw_set_transform(Vector2(0.0, _rise()))
	# a beadwork band across the top and the bottom
	for row: float in [12.0, v.y - 12.0]:
		var n := int(v.x / 22.0)
		for k in n + 1:
			var p := Vector2(k * 22.0 + 11.0, row)
			BeadArt.bead(self, p, 8.0, OrbitView.BEAD_TONES[(k / 2) % OrbitView.BEAD_TONES.size()])
	var f: Font = Ui.font_slant
	var wide := v.x >= WIDE
	var cx := v.x * (0.41 if wide else 0.5)
	if wide:
		_draw_plinth()
	var title := TranslationServer.translate("W3_GATE_REACHED" if _won else "W3_NIGHT_TOOK")
	# a narrow screen (an iPad, a 16:9 phone): the rank and the thread on a line of their own under the title,
	# the ancestors a little smaller and lower (beside the title they ran into its words)
	var ranked := news.has("goals") and not wide
	var title_y := v.y * (0.122 if ranked else 0.13)
	var stars_y := v.y * (0.31 if ranked else 0.28)
	var star_k := 0.85 if ranked else 1.0
	var ts := 64
	while ts > 40 and f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, ts).x > v.x - 60.0:
		ts -= 2
	_text(f, title, ts, Vector2(cx, title_y), GOLD if _won else CREAM)
	if news.has("goals"):
		if wide:
			var w := minf(520.0, v.x * 0.36)
			var bottom := _draw_goals(Vector2(v.x * 0.775, v.y * 0.2), w)
			if news.has("string_after"):
				_draw_thread(Vector2(v.x * 0.775, bottom + 14.0), w)
		else:
			_draw_rank_row(Vector2(cx, title_y + 38.0), v.x - 60.0)
	# the three ancestors
	for k in 3:
		var at := Vector2(cx + (k - 1) * 150.0, stars_y)
		var lit := k < world.stars()
		var since := _clock - (0.4 + STAR_STEP * k)
		var pop := 1.0
		if lit and since > 0.0:
			pop = 1.0 + 0.5 * exp(-since * 7.0)
		elif lit:
			lit = false
		pop *= star_k
		if lit:
			for r in 12:
				var a := TAU * r / 12.0 + _clock * 0.3
				draw_line(at + Vector2.from_angle(a) * 52.0 * star_k, at + Vector2.from_angle(a) * 84.0 * star_k, Color(1.0, 0.85, 0.45, 0.45), 5.0, true)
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
	# the run's tally under it, kept in the middle column (the polish pass, round 75: on a wide phone "best streak x2"
	# ran under the goals' panel, and in French the whole line from his ring to past the panel's middle): a size
	# smaller first, then on two lines, the rest under it a line lower
	var gap := "    " if wide else "     "
	var stats: Array[String] = ["%d / %d %s" % [world.beads_got, world.beads.size(), TranslationServer.translate("W3_BEADS")],
			"%d %s" % [world.knocked, TranslationServer.translate("W3_BANISHED_1" if world.knocked == 1 else "W3_BANISHED")]]
	if world.best_streak >= 2:
		stats.append(TranslationServer.translate("W3_BEST_STREAK").format([world.best_streak]))
	var room := _room(cx, wide)
	# (the recordings' review, 2026-11-20, third pass: on a lost night a tally of two lines pushed the way's line of
	# beads down behind the buttons, his face on it and his best's tick hidden. A lost night keeps its tally to one
	# line, the way's line under it: the streak gives way first, then the banished)
	var least := STATS_MIN
	if not _won:
		least = STATS_MIN - 2
		while stats.size() > 1 and _fit(Ui.font_strong, gap.join(stats), 24, least, room) < 0:
			stats.pop_back()
		if stats.size() == 1:
			least = 12
	var fs := _fit(Ui.font_strong, gap.join(stats), 24, least, room)
	var foot := disc  # (where the lines under it hang from: a line lower when the tally takes two)
	if fs > 0:
		_text(Ui.font_strong, gap.join(stats), fs, disc + Vector2(0, 98), Color(CREAM, 0.85))
	else:
		var cut := stats.size() - 1  # (the streak alone below, or the banished under the beads)
		var top := gap.join(stats.slice(0, cut))
		var under := gap.join(stats.slice(cut))
		fs = mini(_fit(Ui.font_strong, top, 24, 16, room, 16), _fit(Ui.font_strong, under, 24, 16, room, 16))
		_text(Ui.font_strong, top, fs, disc + Vector2(0, 92), Color(CREAM, 0.85))
		_text(Ui.font_strong, under, fs, disc + Vector2(0, 92 + fs + 10), Color(CREAM, 0.85))
		foot.y += fs + 4.0
	# how near he came: the way to the Sun Gate (a lost night), or the ancestors left asleep
	if _clock > 0.4 + STAR_STEP * 3.0:
		var k := _pop_in(_clock - (0.4 + STAR_STEP * 3.0))  # (round 86: popped solid, no fade)
		if not _won:
			var got := world.progress()
			var was := float(news.get("was_progress", 0.0))
			# (the polish pass, round 92: a blind judge of round 90, "the marker doesn't obviously match either number": a
			# line of beads gold to his end, then dim, and a cream star at his best. Now it reads as the sky dial he
			# played with: the copper home bead at its start, the sun at its end, his best the dial's pale tick with
			# "(best N%)" in its pale tone, and his face where this night ended)
			var words: String = TranslationServer.translate("W3_WAY").format([int(got * 100.0)])
			var best_words := ""
			# (round 93, the judge of round 92: "no celebration, such as a New best! flag, for what is a new best") past
			# his old best (the HUD's "Past your best!" rule): "(new best!)" in the pale tone, the old best's tick left
			# behind his face, the way won tonight past it in fresh cream beads, a size up
			var beat := was > 0.05 and got > was + 0.004
			if was > got:
				best_words = TranslationServer.translate("W3_WAY_BEST").format([int(was * 100.0)])
			elif beat:
				best_words = TranslationServer.translate("W3_WAY_NEW_BEST").format([int(got * 100.0) - int(was * 100.0)])
			var both := words if best_words == "" else words + "  " + best_words  # (round 94: two spaces, "Soleil(record" nearly touched)
			var wfs := int(_fit(Ui.font_strong, both, 26, 18, room, 18) * k)
			var fw: Font = Ui.font_strong
			var left := cx - fw.get_string_size(both, HORIZONTAL_ALIGNMENT_LEFT, -1, wfs).x * 0.5
			var base := foot.y + 130.0
			var best_x := left + fw.get_string_size(both, HORIZONTAL_ALIGNMENT_LEFT, -1, wfs).x \
					- fw.get_string_size(best_words, HORIZONTAL_ALIGNMENT_LEFT, -1, wfs).x
			draw_string_outline(fw, Vector2(left, base), both, HORIZONTAL_ALIGNMENT_LEFT, -1, wfs, 14, INK)
			draw_string(fw, Vector2(left, base), words, HORIZONTAL_ALIGNMENT_LEFT, -1, wfs, GOLD)
			if best_words != "":
				draw_string(fw, Vector2(best_x, base), best_words, HORIZONTAL_ALIGNMENT_LEFT, -1, wfs, BEST_TONE)
			var long := 460.0 if wide else 600.0
			var x0 := cx - long * 0.5
			var y := foot.y + 155.0
			var n := 32 if wide else 40
			# (round 94, the judge of round 93: "no burst, glow or reward on the score or progress line") past his best
			# his face runs on from the old best's tick, stringing the way won tonight, and bursts at its end
			var reach := got
			if beat:
				var run := clampf((_clock - RECORD_AT) / RECORD_RUN, 0.0, 1.0)
				reach = lerpf(was, got, 1.0 - (1.0 - run) * (1.0 - run))
			for j in range(1, n):
				var t := float(j) / n
				var tone := Color(GOLD) if t <= reach else (BEST_REACH if t <= was else Color(0.3, 0.26, 0.48))
				var fresh := beat and t > was and t <= reach
				BeadArt.bead(self, Vector2(x0 + t * long, y), (7.5 if fresh else 6.0) * k, CREAM if fresh else tone)
			BeadArt.bead(self, Vector2(x0, y), 9.0 * k, HOME_TONE)
			var sun := Vector2(x0 + long, y)
			for j in 8:
				var a := TAU * j / 8.0 + _clock * 0.4
				draw_line(sun + Vector2.from_angle(a) * 9.0 * k, sun + Vector2.from_angle(a) * 16.0 * k, SUN_TONE, 3.0 * k, true)
			BeadArt.shiny(self, sun, 10.0 * k, SUN_TONE)
			if was > got or beat:
				var b := Vector2(x0 + was * long, y)
				draw_line(b - Vector2(0, 16) * k, b + Vector2(0, 16) * k, INK, 11.0 * k, true)
				draw_line(b - Vector2(0, 14) * k, b + Vector2(0, 14) * k, BEST_TONE, 5.0 * k, true)
			var me := Vector2(x0 + reach * long, y)
			var face := k
			if beat:
				var since := _clock - (RECORD_AT + RECORD_RUN)
				if since >= 0.0:
					face *= 1.0 + RECORD_PUNCH * exp(-since * 7.0)
					_record_burst(me, since)
			BeadArt.dot(self, me, (WAY_FACE * 0.5 + 4.0) * face, INK)
			BeadArt.dot(self, me, (WAY_FACE * 0.5 + 2.0) * face, GOLD)
			draw_texture_rect(HEAD, Rect2(me - Vector2(WAY_FACE, WAY_FACE) * 0.5 * face, Vector2(WAY_FACE, WAY_FACE) * face), false)
		elif world.stars() < 3:
			var left := 3 - world.stars()
			var words: String = TranslationServer.translate("W3_ASLEEP_1") if left == 1 \
					else TranslationServer.translate("W3_ASLEEP_N").format([left])
			_text(Ui.font_strong, words, int(_fit(Ui.font_strong, words, 26, 18, room, 18) * k), foot + Vector2(0, 130),
					Color("3fd0c9"))
	if news.get("best", false) and _clock > 0.4 + STAR_STEP * 3.0 + 0.8:
		# a gold-beaded seal stamped down beside it (the polish pass, round 86: it came down from twice its size, fading in,
		# a see-through ring over the score; now solid from its first frame, popping up from half its size)
		var at := disc + Vector2(180, -6)
		var k := _pop_in(_clock - (0.4 + STAR_STEP * 3.0 + 0.8))
		var r := 54.0 * k
		BeadArt.dot(self, at, r, INK)
		for j in 22:
			BeadArt.shiny(self, at + Vector2.from_angle(TAU * j / 22.0 - _clock * 0.4) * r, 5.4 * k, GOLD, 0.6)
		# (the polish pass, 2026-11-16: "Nouveau record !" ran out past its ring of beads) on two lines when too wide
		var words: String = TranslationServer.translate("NEW_BEST")
		var cut := -1
		if f.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x > 54.0 * 1.7:
			for i in words.length():
				if words[i] == " " and (cut < 0 or absi(i - words.length() / 2) < absi(cut - words.length() / 2)):
					cut = i
		var seal_fs := int(22.0 * k)
		if cut < 0:
			_text(f, words, seal_fs, at + Vector2(0, 8) * k, GOLD)
		else:
			_text(f, words.substr(0, cut), seal_fs, at + Vector2(0, -4) * k, GOLD)
			_text(f, words.substr(cut + 1), seal_fs, at + Vector2(0, 20) * k, GOLD)
	draw_set_transform(Vector2.ZERO)


## (the polish pass, round 86) A stamp's scale `since` seconds after it comes: solid from its first frame, half its size,
## a little past it, then its size (a back ease over 0.22 s; no fade on this page).
static func _pop_in(since: float) -> float:
	var u := clampf(since / 0.22, 0.0, 1.0) - 1.0
	return 0.5 + 0.5 * (1.0 + 2.70158 * u * u * u + 1.70158 * u * u)


## How far under its place the page still is (it rises in PAGE_RISE, eased out).
func _rise() -> float:
	return pow(1.0 - clampf(_clock / PAGE_RISE, 0.0, 1.0), 3.0) * size.y


## His feet on a wide screen: the left's middle, a stone's top under them.
func _feet() -> Vector2:
	return Vector2(size.x * 0.115, size.y - 36.0 - PLINTH * 0.42)


## Him on the left: the win's drawings played once into his victory pose and held, breathing; or down on one knee.
func _place_hero() -> void:
	var anim := &"win" if _won else &"crouch"
	var frames := HeroView.frames(anim)
	var k := mini(int(_clock * HERO_FPS), frames.size() - 1) if _won else frames.size() - 1
	OrbitHero._fit(_hero, frames[k])
	var breath := 1.0 + 0.012 * sin(_clock * 2.4)
	_hero.position = _feet() + Vector2(0.0, _rise())
	_hero.scale = Vector2(_hero_base, _hero_base * breath)
	_hero.modulate = Color(1, 1, 1) if _won else Color(0.86, 0.86, 0.95)


## The stone he stands on: the Sun Gate's in its turning rays, or a moonlit one in the night.
func _draw_plinth() -> void:
	var feet := _feet()
	var at := feet + Vector2(0, PLINTH * 0.97)
	if _won:
		for k in 16:
			var a := TAU * k / 16.0 + _clock * 0.15
			var r1 := PLINTH + 150.0 + 30.0 * sin(_clock * 2.0 + k)
			draw_line(at + Vector2.from_angle(a) * (PLINTH + 20.0), at + Vector2.from_angle(a) * r1,
					Color(1.0, 0.8, 0.35, 0.45), 9.0, true)
	else:
		BeadArt.glow(self, at, PLINTH * 2.2, Color(0.55, 0.62, 1.0, 0.22))
	var info: Dictionary = _stone_info["beads" if _won else "moon"]
	var reg: Array = info.region
	var k := PLINTH / float(info.r)
	var corner := at - Vector2(float(info.ball[0]), float(info.ball[1])) * k
	draw_texture_rect_region(_stones, Rect2(corner, Vector2(float(reg[2]), float(reg[3])) * k),
			Rect2(float(reg[0]), float(reg[1]), float(reg[2]), float(reg[3])), Color(1, 1, 1) if _won else Color(0.8, 0.8, 0.92))


## The weaver's rank: a panel `w` wide, its top middle at `top`: the rank and its three beads, the three goals (each
## met this run ticked in turn, popping), then RANK UP when all three are. Returns the panel's bottom.
func _draw_goals(top: Vector2, w: float) -> float:
	var goals: Array = news.goals
	var before := int(news.goals_before)
	var rank := int(news.rank)
	var h := 280.0 if news.get("rank_up", false) else 222.0
	draw_style_box(_panel, Rect2(top.x - w * 0.5, top.y, w, h))
	var f: Font = Ui.font_slant
	# (the polish pass, round 89: "Rank up! lacks punch ... the three ticks and the three rank dots do not light up in
	# step with it ... plain text rather than a reward") as it comes, the rank's number turns to the next one with a
	# punch, lit, the three beads by it and the three ticks swell together, left to right, and beads burst round it
	var up := _rank_up_since()
	var head := TranslationServer.translate("W3_RANK").format([rank + (2 if up >= 0.0 else 1)]).to_upper()
	var hw := f.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
	var hx := top.x - (hw + 90.0) * 0.5
	var lit := exp(-up * 4.0) if up >= 0.0 else 0.0
	var punch := 1.0 + RANK_PUNCH * exp(-up * 7.0) if up >= 0.0 else 1.0
	var hmid := Vector2(hx + hw * 0.5, top.y + 45.0)
	draw_set_transform(Vector2(0.0, _rise()) + hmid * (1.0 - punch), 0.0, Vector2(punch, punch))
	draw_string_outline(f, Vector2(hx, top.y + 56.0), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, 12, INK)
	draw_string(f, Vector2(hx, top.y + 56.0), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, GOLD.lerp(CREAM, 0.75 * lit))
	draw_set_transform(Vector2(0.0, _rise()))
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
		# (riding out with its line's punch, clear of its last word)
		var bead := Vector2(hmid.x + hw * 0.5 * punch + 26.0 + k * 28.0 + (punch - 1.0) * 40.0, top.y + 45.0)
		var swell := _swell(up, k)  # (the rank up: all three together, left to right)
		pop = maxf(pop, swell)
		if shown & (1 << k):
			BeadArt.shiny(self, bead, 11.0 * pop, WeaverGoals.MET)
		else:
			BeadArt.bead(self, bead, 11.0, Color(0.32, 0.28, 0.5))
		var at := Vector2(top.x - w * 0.5 + 34.0, top.y + 104.0 + k * 44.0)
		if (order >= 0 or swell > 1.0) and shown & (1 << k):
			# met this run: a bright band behind its line as it ticks (and all three as the rank goes up)
			var glow := clampf(pop - 1.0, 0.0, 0.8) / 0.8
			BeadArt.glow(self, at + Vector2(w * 0.4, -9.0), w * 0.45, Color(WeaverGoals.MET, 0.18 + 0.3 * glow))
		WeaverGoals.draw_row(self, at, WeaverGoals.text(goals[k]), shown & (1 << k) != 0, size, pop)
	if up >= 0.0:
		# (the polish pass, round 86) it pops up solid from half its size about its middle: it came in at 1.6 times its
		# size, fading in, its first frames a see-through brown smear over the last goal's line
		var k := _pop_in(up)
		var s := int(44.0 * k)
		var words := TranslationServer.translate("W3_RANK_UP")
		_burst(Vector2(top.x, top.y + h - 45.0), f.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x * 0.5,
				minf(w * 0.5 - 14.0, 250.0), up)
		_text(f, words, s, Vector2(top.x, top.y + h - 30.0 - 15.0 * (1.0 - k)), Color("ffb347").lerp(CREAM, 0.5 * lit))
	return top.y + h


## Seconds since RANK UP came (-1: not yet, or none this run).
func _rank_up_since() -> float:
	if not news.get("rank_up", false):
		return -1.0
	var since := _clock - (GOALS_AT + GOAL_STEP * _new_goals.size() + 0.2)
	return since if since >= 0.0 else -1.0


## The rank up's swell of its `k`th bead and tick (`up` seconds after it came): together, a beat apart left to right.
func _swell(up: float, k: int) -> float:
	var t := up - RANK_RIPPLE * k
	return 1.0 + 0.5 * exp(-t * 8.0) if up >= 0.0 and t >= 0.0 else 1.0


## RANK UP's burst, `t` seconds in, round `at` (its words' middle, `half` their half width): beads in the threads'
## tones thrown out of its two ends in flat fans to `reach` either side, slowing, shrinking away solid (no fade on this
## page), and short gold rays out round its words drawn in and gone; all of it between the last goal's line over it
## and the panel's foot under it (the polish pass, round 89: a round burst threw beads over that line).
func _burst(at: Vector2, half: float, reach: float, t: float) -> void:
	if t >= BURST_TIME:
		return
	var u := t / BURST_TIME
	var out := 1.0 - pow(1.0 - u, 3.0)
	var per := BURST_BEADS / 2
	for j in BURST_BEADS:
		var side := 1.0 if j < per else -1.0
		var f := ((j % per) + 0.5) / per * 2.0 - 1.0  # its place in the fan, -1 (up) to 1 (down)
		var x := lerpf(half * 0.85, reach, out * (0.55 + 0.45 * (1.0 - absf(f))))
		var d := Vector2(side * x, f * BURST_SPREAD * out + 8.0 * u * u)
		var r := 9.0 * (1.0 - u * u * u) * (1.0 if j % 2 == 0 else 0.75)
		if r > 1.0:
			BeadArt.shiny(self, at + d, r, OrbitView.BEAD_TONES[j % OrbitView.BEAD_TONES.size()])
	if u < 0.55:
		var v := u / 0.55
		for j in 12:
			var a := TAU * (j + 0.5) / 12.0
			var dir := Vector2(cos(a), sin(a) * 0.4).normalized()
			var near := at + Vector2(cos(a) * (half + 6.0 + 26.0 * v), sin(a) * (20.0 + 6.0 * v))
			draw_line(near, near + dir * 30.0 * (1.0 - v), GOLD, 5.0 * (1.0 - v) + 1.0, true)


## (round 94) A new best's burst round his face on the way's line, `t` seconds after his face got there: a flat ring
## of cream and pale beads thrown out (the line's room is wide, not tall: words over it, the buttons under it),
## shrinking away solid, and short pale rays drawn in and gone.
func _record_burst(at: Vector2, t: float) -> void:
	if t >= RECORD_BURST:
		return
	var u := t / RECORD_BURST
	var out := 1.0 - pow(1.0 - u, 3.0)
	for j in 14:
		var a := TAU * (j + 0.25) / 14.0
		var d := Vector2(cos(a) * (18.0 + 46.0 * out), sin(a) * (10.0 + 8.0 * out))
		var r := 6.5 * (1.0 - u * u * u) * (1.0 if j % 2 == 0 else 0.7)
		if r > 1.0:
			BeadArt.shiny(self, at + d, r, CREAM if j % 2 == 0 else BEST_TONE)
	if u < 0.5:
		var v := u / 0.5
		for j in 10:
			var a := TAU * (j + 0.5) / 10.0
			var dir := Vector2(cos(a), sin(a) * 0.45).normalized()
			var near := at + Vector2(cos(a) * (WAY_FACE * 0.5 + 6.0 + 14.0 * v), sin(a) * (WAY_FACE * 0.5 + 2.0 + 4.0 * v))
			draw_line(near, near + dir * 16.0 * (1.0 - v), BEST_TONE, 4.0 * (1.0 - v) + 1.0, true)


## The beads on the long thread as shown now: this run's strung on, one by one, from `_thread_at`.
func _strung() -> int:
	var before := int(news.string_before)
	var after := int(news.string_after)
	var k := clampf((_clock - _thread_at) / FILL, 0.0, 1.0)
	return before + int(round((after - before) * (1.0 - pow(1.0 - k, 2.0))))


## The long thread: a panel `w` wide, its top middle at `top`: the next pattern to win (or the one just won, popping),
## a strand of it, the string filling towards it with this run's beads, and the beads to go.
func _draw_thread(top: Vector2, w: float) -> void:
	var h := 172.0
	var x0 := top.x - w * 0.5
	draw_style_box(_panel, Rect2(x0, top.y, w, h))
	var f: Font = Ui.font_slant
	var now := _strung()
	var won := WeaverThreads.count(now)
	var fresh := won > WeaverThreads.count(int(news.string_before))  # a pattern won this run
	var since := _clock - _thread_at - FILL * 0.5
	var head := ""
	var shown := won  # the pattern in the strand
	if fresh:
		shown = won - 1
		head = TranslationServer.translate("W3_NEW_THREAD").format([WeaverThreads.name(shown)])
	elif won < WeaverThreads.TONES.size():
		head = TranslationServer.translate("W3_NEXT_THREAD").format([WeaverThreads.name(won)])
	else:
		shown = won - 1
		head = TranslationServer.translate("W3_ALL_THREADS")
	var hs := 26
	while hs > 18 and f.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, hs).x > w - 50.0:
		hs -= 1
	var pop := 1.0 + (0.5 * exp(-maxf(since, 0.0) * 7.0) if fresh else 0.0)
	_text(f, head, int(hs * pop), Vector2(top.x, top.y + 44.0), Color("ffb347") if fresh else GOLD)
	# a strand of it: bright when won (a glow behind it as it is), dim while still to win
	if fresh:
		var glow := 0.22 + 0.35 * exp(-maxf(since, 0.0) * 3.0)
		BeadArt.glow(self, Vector2(top.x, top.y + 80.0), w * 0.42, Color(WeaverThreads.tones(shown)[1], glow))
	WeaverThreads.draw_strand(self, Vector2(x0 + 44.0, top.y + 80.0), Vector2(x0 + w - 44.0, top.y + 80.0), shown, 15,
			9.0 * (1.0 + 0.3 * (pop - 1.0)), 7.0, 1.0 if fresh or won >= WeaverThreads.TONES.size() else 0.55)
	# the string filling towards the next: beads strung so far in his pattern, the rest dim
	if won < WeaverThreads.TONES.size():
		var lo := WeaverThreads.at(won - 1)
		var hi := WeaverThreads.at(won)
		var part := clampf(float(now - lo) / float(hi - lo), 0.0, 1.0)
		var n := 24
		var tones := WeaverThreads.tones(won - 1)
		for j in n:
			var p := Vector2(x0 + 44.0 + (w - 88.0) * j / float(n - 1), top.y + 120.0)
			if (j + 0.5) / n <= part:
				BeadArt.shiny(self, p, 7.0, tones[j % 3], 0.7)
			else:
				BeadArt.bead(self, p, 6.5, Color(0.3, 0.26, 0.48))
		var words := _to_go(hi - now)
		_text(Ui.font_strong, words, 22, Vector2(top.x, top.y + 156.0), Color(CREAM, 0.9))


## "n star-beads to go" (the polish pass, round 90: a judge read "1 star-beads to go" under a won rank).
static func _to_go(n: int) -> String:
	return TranslationServer.translate("W3_TO_GO_1") if n == 1 else TranslationServer.translate("W3_TO_GO").format([n])


## On a narrow screen: the beads still to go to the next pattern, right-aligned at `at` (its baseline's right end).
func _draw_thread_line(at: Vector2) -> void:
	var now := _strung()
	var won := WeaverThreads.count(now)
	var words := TranslationServer.translate("W3_ALL_THREADS")
	if won < WeaverThreads.TONES.size():
		words = _to_go(WeaverThreads.at(won) - now)
	var f: Font = Ui.font_strong
	var tw := f.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	draw_string_outline(f, Vector2(at.x - tw, at.y), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 10, INK)
	draw_string(f, Vector2(at.x - tw, at.y), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(CREAM, 0.9))
	WeaverThreads.draw_strand(self, Vector2(at.x - tw - 150.0, at.y - 8.0), Vector2(at.x - tw - 18.0, at.y - 8.0),
			mini(won, WeaverThreads.TONES.size() - 1), 7, 6.0, 4.0, 0.8)


## On a narrow screen: the rank chip, then the thread's line, centred on `centre` (their baseline), shrunk to `room`.
## (the recordings' review, 2026-11-20, third pass: on an iPad a rank won played its sound and showed nothing, the row
## still read the old rank. Now the rank's number turns to the next one with the panel's punch, its three beads swell,
## and RANK UP pops between the chip and the thread, its room kept from the start so nothing shifts as it comes.)
func _draw_rank_row(centre: Vector2, room: float) -> void:
	var f: Font = Ui.font_slant
	var ranked_up: bool = news.get("rank_up", false)
	var head := TranslationServer.translate("W3_RANK").format([int(news.rank) + (2 if ranked_up else 1)])
	var chip := f.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x + 82.0
	var total := chip
	var tag := ""
	var tag_w := 0.0
	if ranked_up:
		tag = TranslationServer.translate("W3_RANK_UP")
		tag_w = f.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
		total += RANK_TAG_GAP + tag_w
	if news.has("string_after"):
		var now := _strung()
		var won := WeaverThreads.count(now)
		var words := TranslationServer.translate("W3_ALL_THREADS")
		if won < WeaverThreads.TONES.size():
			words = _to_go(WeaverThreads.at(won) - now)
		total += 40.0 + Ui.font_strong.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 157.0
	var k := minf(1.0, room / total)
	var off := centre * (1.0 - k) + Vector2(0.0, _rise())  # (rising with the page)
	draw_set_transform(off, 0.0, Vector2(k, k))
	var x0 := centre.x - total * 0.5
	_draw_rank_chip(Vector2(x0 + chip + 8.0, centre.y), off, k)
	var up := _rank_up_since()
	if up >= 0.0:
		var mid := Vector2(x0 + chip + RANK_TAG_GAP + tag_w * 0.5, centre.y)
		var pk := _pop_in(up)
		_tag_burst(mid + Vector2(0.0, -9.0), tag_w * 0.5, up)
		_text(f, tag, int(26.0 * pk), mid + Vector2(0.0, -4.0 * (1.0 - pk)), Color("ffb347").lerp(CREAM, 0.5 * exp(-up * 4.0)))
	if news.has("string_after"):
		_draw_thread_line(Vector2(x0 + total, centre.y))
	draw_set_transform(Vector2(0.0, _rise()))


## The rank and its three beads, right-aligned at `at` (its baseline's right end), in a row moved by `off` and scaled
## by `k`: each goal met this run lights its bead in turn, popping; as the rank goes up its number turns, punched and
## lit, and the three beads swell left to right.
func _draw_rank_chip(at: Vector2, off: Vector2, k: float) -> void:
	var f: Font = Ui.font_slant
	var up := _rank_up_since()
	var head := TranslationServer.translate("W3_RANK").format([int(news.rank) + (2 if up >= 0.0 else 1)])
	var hw := f.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	var x := at.x - hw - 90.0
	var lit := exp(-up * 4.0) if up >= 0.0 else 0.0
	var punch := 1.0 + RANK_PUNCH * exp(-up * 7.0) if up >= 0.0 else 1.0
	var hmid := Vector2(x + hw * 0.5, at.y - 9.0)
	var shown := int(news.goals_before)
	for j in 3:
		var pop := _swell(up, j)
		var order := _new_goals.find(j)
		if order >= 0:
			var since := _clock - (GOALS_AT + GOAL_STEP * order)
			if since >= 0.0:
				shown |= 1 << j
				pop = maxf(pop, 1.0 + 0.6 * exp(-since * 8.0))
		var b := Vector2(at.x - 70.0 + j * 26.0, at.y - 9.0)
		if shown & (1 << j):
			BeadArt.shiny(self, b, 10.0 * pop, WeaverGoals.MET)
		else:
			BeadArt.bead(self, b, 10.0, Color(0.32, 0.28, 0.5))
	# (the completeness pass of 2026-12-01: its words are drawn after its beads. In French, "Rang de tisserand 2" is
	# long enough for its punch to swell it over the first bead, and the bead hid the very number that had just turned)
	draw_set_transform(off + hmid * k * (1.0 - punch), 0.0, Vector2(k * punch, k * punch))
	draw_string_outline(f, Vector2(x, at.y), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 10, INK)
	draw_string(f, Vector2(x, at.y), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, GOLD.lerp(CREAM, 0.75 * lit))
	draw_set_transform(off, 0.0, Vector2(k, k))


## RANK UP's burst on a narrow screen's row, `t` seconds in, round `at` (its words' middle, `half` their half width):
## a few beads thrown flat out of its two ends, shrinking away solid, and three short gold rays at each end drawn in
## and gone. It keeps to the row's own height: the title sits close over it, the ancestors' rays close under it.
func _tag_burst(at: Vector2, half: float, t: float) -> void:
	if t >= BURST_TIME:
		return
	var u := t / BURST_TIME
	var out := 1.0 - pow(1.0 - u, 3.0)
	for j in 6:
		var side := 1.0 if j < 3 else -1.0
		var fan := float(j % 3) - 1.0  # -1 (up), 0, 1 (down)
		var d := Vector2(side * (half + 4.0 + (22.0 - 6.0 * absf(fan)) * out), fan * 11.0 * out)
		var r := 6.0 * (1.0 - u * u * u)
		if r > 1.0:
			BeadArt.shiny(self, at + d, r, OrbitView.BEAD_TONES[j % OrbitView.BEAD_TONES.size()])
	if u < 0.55:
		var v := u / 0.55
		for j in 6:
			var side := 1.0 if j < 3 else -1.0
			var dir := Vector2(side, (float(j % 3) - 1.0) * 0.45).normalized()
			var near := at + Vector2(side * (half + 8.0), 0.0) + dir * (4.0 + 12.0 * v)
			draw_line(near, near + dir * 14.0 * (1.0 - v), GOLD, 3.0 * (1.0 - v) + 1.0, true)


## How wide a line centred at `cx` may be: on a wide screen between his ring on the left and the goals' panel on the
## right (or the edge when there is none), with a gap to each.
func _room(cx: float, wide: bool) -> float:
	if not wide:
		return size.x - 60.0
	var lo := _feet().x + HERO_REACH
	var hi := size.x - 30.0
	if news.has("goals"):
		hi = size.x * 0.775 - minf(520.0, size.x * 0.36) * 0.5 - 24.0
	return 2.0 * minf(cx - lo, hi - cx)


## The largest size from `most` down to `least` that `text` fits `room` at; `none` when even `least` is too wide.
func _fit(f: Font, text: String, most: int, least: int, room: float, none := -1) -> int:
	for s in range(most, least - 1, -1):
		if f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x <= room:
			return s
	return none


func _text(f: Font, text: String, size: int, at: Vector2, colour: Color) -> void:
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := at - Vector2(w * 0.5, 0)
	draw_string_outline(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 14, INK)
	draw_string(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, colour)
