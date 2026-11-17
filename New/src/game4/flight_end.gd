class_name FlightEnd
extends Control
## World 4's end: the pilot's logbook. A cream page with the racer's red and blue zigzag along its head, LANDED HOME!
## (or GROUNDED) stamped on it, a row for each airport on the way (its name, its landing's grade in a rubber stamp,
## its points, or a dash where he never got), the run's Red Bobs, near misses and crashes, the score big with BEST
## beside it when it is one, its three stars filling in turn; under it HOME and FLY AGAIN.

const PAPER := Color("f4ead2")
const PAPER_EDGE := Color("d9c7a0")
const INK := Color("241812")
const RED := Color("d9341f")
const BLUE := Color("2a5fae")
const GOLD := Color("ffc93a")
const STAMP_AT := 0.5  ## seconds before LANDED HOME! is stamped
const ROW_AT := 0.8  ## ... the first row, and each next
const ROW_STEP := 0.22
const PAGE_RISE := 0.3  ## seconds the logbook takes to rise into place (round 46)
const STARS_AT := 2.2

var world: FlightWorld
var view: FlightView
var news := {}
var _clock := 0.0
var _won := false
var _row: HBoxContainer
var _page := StyleBoxFlat.new()
var _stars_played := 0


static func open(host: Control, w: FlightWorld, v: FlightView, found: Dictionary, home: Callable, again: Callable) -> FlightEnd:
	var e := FlightEnd.new()
	e.world = w
	e.view = v
	e.news = found
	e._won = w.state == FlightWorld.State.WON
	e._page.bg_color = PAPER
	e._page.set_corner_radius_all(22)
	e._page.border_color = INK
	e._page.set_border_width_all(4)
	e._page.shadow_color = Color(0, 0, 0, 0.35)
	e._page.shadow_size = 18
	e._page.shadow_offset = Vector2(0, 10)
	e._page.anti_aliasing = true
	e.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	e.mouse_filter = Control.MOUSE_FILTER_STOP
	e.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	host.add_child(e)
	e._row = HBoxContainer.new()
	e._row.add_theme_constant_override(&"separation", 28)
	e._row.alignment = BoxContainer.ALIGNMENT_CENTER
	var home_button := Ui.round_button("house-fill", 92)
	home_button.pressed.connect(home)
	e._row.add_child(home_button)
	var go := Ui.cta_button(TranslationServer.translate("W4_AGAIN"), 96.0, 44, "arrow-counter-clockwise-bold")
	go.custom_minimum_size.x = 340.0
	go.pressed.connect(again)
	e._row.add_child(go)
	e.add_child(e._row)
	e._row.visible = false
	e.resized.connect(e._layout)
	e._layout.call_deferred()
	# (the polish pass, round 46: the whole logbook faded in over 0.25 s, a see-through page over the airfield: the
	# shade behind it still darkens in, the page rises into place solid, see _draw; its buttons pop up solid)
	Audio.play_sfx(&"panel_open")
	Audio.stinger(&"win" if e._won else &"game_over")
	return e


func _page_rect() -> Rect2:
	var v := size
	var ins := Device.insets()
	var w := minf(980.0, v.x - ins.x - ins.z - 60.0)
	var h := minf(470.0, v.y - 150.0)
	return Rect2((v.x - w) * 0.5, maxf(24.0, (v.y - h) * 0.5 - 40.0), w, h)


func _layout() -> void:
	var r := _page_rect()
	_row.size = _row.get_combined_minimum_size()
	_row.position = Vector2(r.get_center().x - _row.size.x * 0.5, r.end.y - _row.size.y * 0.5 + 16.0)


func _process(delta: float) -> void:
	_clock += delta
	if _clock > STARS_AT + 0.6 and not _row.visible:
		_row.visible = true
		_row.pivot_offset = _row.size * 0.5
		_row.scale = Vector2.ONE * 0.6
		_row.create_tween().tween_property(_row, "scale", Vector2.ONE, PAGE_RISE).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var due := clampi(int((_clock - STARS_AT) / 0.3) + 1, 0, world.stars()) if _clock >= STARS_AT else 0
	while _stars_played < due:
		Audio.play_tuned(&"star", _stars_played)
		_stars_played += 1
	queue_redraw()


func _draw() -> void:
	var v := size
	var up := clampf(_clock / PAGE_RISE, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, v), Color(0.02, 0.03, 0.06, 0.5 * up))
	var r := _page_rect()
	# (it rises from below and slows into place, solid, never past it: an overshoot put its head off the screen's top)
	var rise := pow(1.0 - up, 3.0) * (v.y - r.position.y)
	draw_set_transform(Vector2(0.0, rise), 0.0, Vector2.ONE)
	draw_style_box(_page, r)
	# the racer's zigzag along the page's head
	var head := Rect2(r.position + Vector2(4, 4), Vector2(r.size.x - 8.0, 44.0))
	draw_rect(head, Color("f6f2ea"))
	var n := int(head.size.x / 34.0)
	var step := head.size.x / n
	for k in n:
		var x := head.position.x + k * step
		draw_colored_polygon(PackedVector2Array([Vector2(x, head.position.y + 10.0), Vector2(x + step * 0.5, head.position.y + 32.0),
				Vector2(x + step, head.position.y + 10.0)]), RED if k % 2 == 0 else BLUE)
	draw_rect(Rect2(head.position.x, head.end.y - 5.0, head.size.x, 5.0), RED)
	var f: Font = Ui.font_slant
	var body: Font = Ui.font_strong
	# left: the legs, one row each
	var x0 := r.position.x + 36.0
	var xm := r.position.x + r.size.x * 0.56
	var y := head.end.y + 46.0
	draw_string(f, Vector2(x0, y), tr("W4_LOGBOOK").to_upper(), HORIZONTAL_ALIGNMENT_LEFT, xm - x0, 34, INK)
	y += 16.0
	draw_line(Vector2(x0, y), Vector2(xm, y), Color(INK, 0.5), 2.0)
	var rows := world.airports.size() - 1
	var row_h := minf(56.0, (r.end.y - 64.0 - y) / rows)
	for i in range(1, world.airports.size()):
		var t := _clock - ROW_AT - (i - 1) * ROW_STEP
		if t < 0.0:
			break
		var a := world.airports[i]
		var ry := y + row_h * (i - 1) + row_h * 0.64
		var leg := "%d.  %s" % [i, tr(a.name)]
		var ns := 22  # (a narrow page, an iPad: the name smaller, never cut)
		while ns > 14 and body.get_string_size(leg, HORIZONTAL_ALIGNMENT_LEFT, -1, ns).x > xm - x0 - 206.0:
			ns -= 1
		draw_string(body, Vector2(x0, ry), leg, HORIZONTAL_ALIGNMENT_LEFT, -1, ns, INK)
		if a.grade == &"":
			draw_string(body, Vector2(xm - 150.0, ry), "—", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(INK, 0.4))
		else:
			var tone: Color = FlightView.GRADE_TONES.get(a.grade, INK).darkened(0.3)
			var word := tr("W4_" + String(a.grade).to_upper()).replace("!", "").replace("\u00a0", "").strip_edges()
			var sw := body.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			var sc := Vector2(xm - 130.0, ry - 8.0)
			var kk := 1.0 + 0.5 * maxf(0.0, 1.0 - t / 0.12)
			draw_set_transform(sc, -0.08, Vector2(kk, kk))
			var sb := Rect2(-sw * 0.5 - 10.0, -17.0, sw + 20.0, 32.0)
			draw_rect(sb, Color(tone, 0.15))
			draw_rect(sb, tone, false, 3.0)
			draw_string(body, Vector2(-sw * 0.5, 7.0), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, tone)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var pts := "+%d" % a.points
			var pw := body.get_string_size(pts, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
			draw_string(body, Vector2(xm - pw, ry), pts, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, INK)
		draw_line(Vector2(x0, ry + row_h * 0.36), Vector2(xm, ry + row_h * 0.36), Color(INK, 0.15), 2.0)
	# the fold between the columns
	var fx := xm + 30.0
	var dy := head.end.y + 22.0
	while dy < r.end.y - 60.0:
		draw_line(Vector2(fx, dy), Vector2(fx, dy + 10.0), Color(INK, 0.25), 2.0)
		dy += 18.0
	# right: the stamp, the score, the stars, the tally
	var xc := (fx + r.end.x) * 0.5
	if _clock > STAMP_AT:
		var k := 1.0 + 0.8 * maxf(0.0, 1.0 - (_clock - STAMP_AT) / 0.14)
		var word := tr("W4_LANDED_HOME") if _won else tr("W4_GROUNDED")
		var tone := Color("2f8a34") if _won else RED
		var fs := 34
		while fs > 22 and f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > r.end.x - fx - 90.0:
			fs -= 2
		var ww := f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_set_transform(Vector2(xc, head.end.y + 52.0), -0.1, Vector2(k, k))
		var sb := Rect2(-ww * 0.5 - 18.0, -fs * 0.95, ww + 36.0, fs * 1.35)
		draw_rect(sb, Color(tone, 0.12))
		draw_rect(sb, tone, false, 4.0)
		draw_string(f, Vector2(-ww * 0.5, fs * 0.2), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tone)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _clock > ROW_AT + rows * ROW_STEP:
		var score := str(world.score)
		var sw := f.get_string_size(score, HORIZONTAL_ALIGNMENT_LEFT, -1, 76).x
		var sy := head.end.y + 168.0
		draw_string(f, Vector2(xc - sw * 0.5, sy), score, HORIZONTAL_ALIGNMENT_LEFT, -1, 76, INK)
		if news.get("best", false):
			var best := tr("NEW_BEST")
			var bw := body.get_string_size(best, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
			var bb := Rect2(xc - bw * 0.5 - 12.0, sy + 12.0, bw + 24.0, 32.0)
			draw_rect(bb, RED)
			draw_string(body, bb.position + Vector2(12.0, 23.0), best, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
		for k in 3:
			var c := Vector2(xc + (k - 1) * 74.0, sy + 90.0)
			var lit := _clock >= STARS_AT + k * 0.3 and k < world.stars()
			var grow := 1.0
			if lit:
				grow = 1.0 + 0.5 * maxf(0.0, 1.0 - (_clock - STARS_AT - k * 0.3) / 0.15)
			_star(c, 31.0 * grow, INK)
			_star(c, 24.0 * grow, GOLD if lit else PAPER_EDGE)
		var line := tr("W4_STATS").format([world.bobs_got, world.near_misses, world.crashes])
		var ls := 20
		while ls > 14 and body.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, ls).x > r.end.x - fx - 30.0:
			ls -= 1
		var lw := body.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, ls).x
		draw_string(body, Vector2(xc - lw * 0.5, sy + 160.0), line, HORIZONTAL_ALIGNMENT_LEFT, -1, ls, Color(INK, 0.75))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _star(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 10:
		var a := -PI * 0.5 + k * PI / 5.0
		pts.append(c + Vector2.from_angle(a) * (r if k % 2 == 0 else r * 0.45))
	draw_colored_polygon(pts, col)
