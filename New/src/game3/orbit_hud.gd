class_name OrbitHud
extends Control
## World 3's HUD, its own (the owner: "COMPLETELY different ... user interface"): a star chart, not a bar.
## - top left: his three LIGHTS, three gold four-point stars in an ink line (a lost one goes out to a dark outline,
##   bursting);
## - top middle: the STAR CHART: the way from the home stone to the Sun Gate, a thread of beads; the three ancestors
##   on it (hollow until woken, then gold); his bead moving along as he goes;
## - top right: the score in a beadwork disc (an astrolabe's ring of beads round it), and the thread under it: one
##   bead for each stone in the thread he is laying (a loop needs three); the pause button;
## - in the middle, the moments: WOVEN! with what the loop paid; an ancestor woken.

signal pause_pressed

const INK := Color("120a24")
const GOLD := Color("ffd36b")
const CREAM := Color("fff1d6")
const TOP := 18.0

var world: OrbitWorld
var _score: Label
var _pause: JuicyButton
var _shown_score := 0.0
var _lost_at := [-10.0, -10.0, -10.0]
var _clock := 0.0
var _pops: Array = []  # [text, colour, size, born]
var _chart_ancestors: PackedFloat32Array = []


func setup(w: OrbitWorld) -> void:
	world = w
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # (BeadArt's beads)
	_score = Ui.label("0", 40, CREAM, Ui.font_slant)
	_score.add_theme_color_override(&"font_outline_color", INK)
	_score.add_theme_constant_override(&"outline_size", 12)
	_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_score)
	_pause = Ui.plate_button("", Vector2(76, 64))
	var sign := Ui.bold_icon("pause-fill", 38, CREAM, INK)
	sign.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause.add_child(sign)
	_pause.pressed.connect(pause_pressed.emit)
	add_child(_pause)
	var x0 := w.stones[w.start_stone].at.x
	var x1 := w.stones[w.gate].at.x
	for a in w.ancestors:
		_chart_ancestors.append(clampf((a.x - x0) / (x1 - x0), 0.0, 1.0))
	w.hurt.connect(_on_light_lost)
	w.lost.connect(_on_light_lost)
	w.wove.connect(_on_wove)
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	var safe := _safe_rect()
	_pause.position = Vector2(safe.end.x - 76.0, safe.position.y + TOP)
	_score.size = Vector2(150, 60)
	_score.position = Vector2(safe.end.x - 76.0 - 18.0 - 150.0 + 6.0, safe.position.y + TOP + 2.0)


func _safe_rect() -> Rect2:
	var r := get_rect()
	var safe := DisplayServer.get_display_safe_area()
	var win := DisplayServer.window_get_size()
	if win.x > 0 and safe.size.x > 0:
		var k := r.size.x / float(win.x)
		var left := float(safe.position.x) * k
		var right := float(win.x - safe.end.x) * k
		return Rect2(r.position.x + left + 16.0, r.position.y, r.size.x - left - right - 32.0, r.size.y)
	return r.grow_individual(-16.0, 0.0, -16.0, 0.0)


func pause_hit(pos: Vector2) -> bool:
	return _pause.get_global_rect().has_point(pos)


func _on_light_lost(_lights: int) -> void:
	var k := clampi(world.lights, 0, 2)
	_lost_at[k] = _clock


func _on_wove(_loop: PackedVector2Array, n: int, gain: int, woke: Array) -> void:
	pop(tr("WOVEN") + "!", GOLD, 64)
	pop("×%d   +%d" % [n, gain], CREAM, 40)
	if not woke.is_empty():
		pop(tr("ANCESTOR_AWAKE"), Color("3fd0c9"), 44)


func pop(text: String, colour: Color, size: int) -> void:
	_pops.append([text, colour, size, _clock])


func leave() -> void:
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.25)


func _process(delta: float) -> void:
	_clock += delta
	_shown_score = move_toward(_shown_score, float(world.score), maxf(40.0, absf(world.score - _shown_score) * 6.0) * delta)
	_score.text = str(int(round(_shown_score)))
	var i := 0
	while i < _pops.size():
		if _clock - float(_pops[i][3]) > 1.6:
			_pops.remove_at(i)
		else:
			i += 1
	queue_redraw()


func _draw() -> void:
	var safe := _safe_rect()
	var y := safe.position.y + TOP + 32.0
	# the lights
	for k in OrbitWorld.LIGHTS:
		var at := Vector2(safe.position.x + 34.0 + k * 62.0, y)
		var on := k < world.lights
		var since := _clock - float(_lost_at[k])
		var pop := 1.0 + (0.5 * exp(-since * 6.0) if since < 1.0 else 0.0)
		var breath := 1.0 + 0.05 * sin(_clock * 3.0 + k)
		OrbitView._star(self, at, 27.0 * pop * breath, 10.0 * pop, 4, INK, 5.0)
		if on:
			OrbitView._star(self, at, 27.0 * breath, 10.0, 4, GOLD, 0.0)
			OrbitView._star(self, at + Vector2(-2, -3), 12.0, 4.5, 4, Color(1, 1, 0.9), 0.0)
		else:
			OrbitView._star(self, at, 22.0, 7.5, 4, Color(0.25, 0.2, 0.4), 0.0)
	# the star chart
	var x0 := safe.position.x + 230.0
	var x1 := safe.end.x - 290.0
	if x1 - x0 > 160.0:
		var cy := y
		draw_line(Vector2(x0, cy), Vector2(x1, cy), INK, 11.0, true)
		var dots := int((x1 - x0) / 18.0)
		var got := world.progress()
		for k in dots + 1:
			var t := float(k) / dots
			var p := Vector2(lerpf(x0, x1, t), cy)
			BeadArt.dot(self, p, 4.2, GOLD if t <= got else Color(0.42, 0.38, 0.62))
		# home and the Sun Gate
		BeadArt.bead(self, Vector2(x0, cy), 13.0, Color("c8743a"))
		BeadArt.shiny(self, Vector2(x1, cy), 17.0, Color("ffb83a"))
		for k in 8:
			var a := TAU * k / 8.0 + _clock * 0.4
			draw_line(Vector2(x1, cy) + Vector2.from_angle(a) * 15.0, Vector2(x1, cy) + Vector2.from_angle(a) * 23.0, Color("ffb83a"), 3.0, true)
		for k in _chart_ancestors.size():
			var p := Vector2(lerpf(x0, x1, _chart_ancestors[k]), cy)
			var awake := world.ancestor_awake[k] != 0
			OrbitView._star(self, p, 17.0, 6.5, 8, INK, 4.0)
			OrbitView._star(self, p, 17.0, 6.5, 8, Color("ffc94a") if awake else Color(0.36, 0.3, 0.58), 0.0)
		var me := Vector2(lerpf(x0, x1, got), cy)
		BeadArt.shiny(self, me, 12.0, CREAM)
	# the score's disc and the thread's beads
	var disc := _score.position + _score.size * 0.5
	BeadArt.dot(self, disc, 40.0, Color(INK, 0.85))
	for k in 24:
		var a := TAU * k / 24.0 + _clock * 0.2
		BeadArt.bead(self, disc + Vector2.from_angle(a) * 40.0, 4.8, _bead_tone(k))
	var chain := world.chain.size()
	for k in mini(chain, 8):
		var p := disc + Vector2(-((mini(chain, 8) - 1) * 9.0) + k * 18.0, 56.0)
		BeadArt.shiny(self, p, 8.0, GOLD if chain >= 3 else CREAM)
	# the moments
	var mid := Vector2(get_rect().size.x * 0.5, get_rect().size.y * 0.3)
	var row := 0.0
	for p: Array in _pops:
		var age := _clock - float(p[3])
		var k := clampf(age / 0.18, 0.0, 1.0)
		var a := clampf((1.6 - age) / 0.4, 0.0, 1.0)
		var size := int(float(p[2]) * (0.6 + 0.4 * k + 0.12 * sin(k * PI)))
		var f: Font = Ui.font_slant
		var w := f.get_string_size(str(p[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var at := mid + Vector2(-w * 0.5, row - age * 30.0)
		draw_string_outline(f, at, str(p[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, size, 14, Color(INK, a))
		draw_string(f, at, str(p[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(p[1], a))
		row += float(p[2]) * 1.1


static func _bead_tone(k: int) -> Color:
	return OrbitView.BEAD_TONES[k % OrbitView.BEAD_TONES.size()]
