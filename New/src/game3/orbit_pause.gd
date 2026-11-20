class_name OrbitPause
extends Control
## World 3's pause, its own (not the other worlds' ink-brush panel): over the frozen sky, darkened, PAUSED in gold
## over a thread of beads; RESUME, the gold-beaded pill; under it three round bead plates: Home, the music, the
## sounds (an off one goes dim); under them the moves, one line. On a wide screen, the weaver's rank and its three
## goals on the right (those met so far this run ticked).

const INK := Color("120a24")
const GOLD := Color("ffd36b")
const CREAM := Color("fff1d6")
const ROUND := Vector2(88, 88)
## (the recordings' review, 2026-11-20: at 0.62 his body showed through the thread of beads under PAUSED, a stone
## behind RESUME, a star-eater under the moves' line) The frozen sky is darker, a backdrop only.
const SHADE := 0.82

var _clock := 0.0
var _shade := 0.0  ## the shade under it, darkening as it pops up
var _resume: StarButton
var _row: HBoxContainer
var _goal_mask := 0
var _panel := StyleBoxFlat.new()


static func open(host: Control, resume: Callable, home: Callable, goal_mask := 0) -> OrbitPause:
	var p := OrbitPause.new()
	p._goal_mask = goal_mask
	p._panel.bg_color = Color(INK, 0.86)
	p._panel.set_corner_radius_all(30)
	p._panel.border_color = Color(0.5, 0.42, 0.85, 0.95)
	p._panel.set_border_width_all(3)
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # (BeadArt's beads)
	host.add_child(p)
	p._resume = StarButton.make(TranslationServer.translate("RESUME"), "play-fill", Vector2(340, 104), true)
	p._resume.pressed.connect(resume)
	p._resume.idle(0.03)
	p.add_child(p._resume)
	p._row = HBoxContainer.new()
	p._row.add_theme_constant_override(&"separation", 26)
	var go_home := StarButton.make("", "house-fill", ROUND)
	go_home.pressed.connect(home)
	p._row.add_child(go_home)
	for opt: Array in [[&"music_on", "music-notes-fill"], [&"sounds_on", "speaker-high-fill"]]:
		var b := StarButton.make("", opt[1], ROUND)
		var option: StringName = opt[0]
		b.set_dim(not bool(Save.get(option)))
		b.pressed.connect(func() -> void:
			Save.set_option(option, not bool(Save.get(option)))
			Audio.apply_settings()
			b.set_dim(not bool(Save.get(option))))
		p._row.add_child(b)
	p.add_child(p._row)
	p.resized.connect(p._layout)
	p._layout.call_deferred()
	# (round 50: it faded in over 0.2 s, see-through words and buttons over the frozen run: it pops up from 0.7
	# whole and solid round the screen's middle, as world 4's, the shade darkening under it)
	p.scale = Vector2(0.7, 0.7)
	var t := p.create_tween().set_parallel()
	t.tween_property(p, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_method(func(a: float) -> void:
		p._shade = a
		p.queue_redraw(), 0.0, SHADE, 0.2)
	return p


func _layout() -> void:
	var v := size
	pivot_offset = v * 0.5
	var cx := _middle()
	_resume.position = Vector2(cx - _resume.size.x * 0.5, v.y * 0.42)
	_row.size = _row.get_combined_minimum_size()
	_row.position = Vector2(cx - _row.size.x * 0.5, v.y * 0.42 + 104.0 + 34.0)


## The middle of PAUSED and its buttons: left of the goals on a wide screen.
func _middle() -> float:
	return size.x * (0.36 if size.x >= OrbitEnd.WIDE else 0.5)


func _process(delta: float) -> void:
	_clock += delta
	queue_redraw()


func _draw() -> void:
	var v := size
	draw_rect(Rect2(-v, v * 3.0), Color(0.03, 0.02, 0.09, _shade))  # (wide: still the whole screen while it is scaled)
	var f: Font = Ui.font_slant
	var title := TranslationServer.translate("PAUSED")
	var fs := 72
	var w := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var cx := _middle()
	var at := Vector2(cx - w * 0.5, v.y * 0.27)
	draw_string_outline(f, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 16, INK)
	draw_string(f, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, GOLD)
	# the thread of beads under it, a four-point star at each end
	var y := v.y * 0.27 + 30.0
	var half := maxf(w * 0.5 + 40.0, 200.0)
	var n := int(half * 2.0 / 18.0)
	for k in n + 1:
		var p := Vector2(cx - half + k * 18.0, y + sin(k * 0.7 + _clock * 2.0) * 2.0)
		BeadArt.shiny(self, p, 6.4, OrbitView.BEAD_TONES[k % OrbitView.BEAD_TONES.size()])
	for side: float in [-1.0, 1.0]:
		var s := Vector2(cx + side * (half + 22.0), y)
		OrbitView._star(self, s, 16.0, 5.0, 4, INK, 4.0)
		OrbitView._star(self, s, 16.0, 5.0, 4, GOLD, 0.0)
	# the moves
	var hint := TranslationServer.translate("W3_CONTROLS")
	var hf: Font = Ui.font_strong
	var hs := 24
	var lines := PackedStringArray([hint])
	if hf.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, hs).x > v.x - 48.0:
		# (too long for the screen, French on an iPad: two moves a line, never cut at the edges)
		var parts := hint.split("    ", false)
		var mid := (parts.size() + 1) / 2
		lines = PackedStringArray(["    ".join(parts.slice(0, mid)), "    ".join(parts.slice(mid))])
	for line in lines:
		while hs > 14 and hf.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, hs).x > v.x - 48.0:
			hs -= 1
	var hy := _row.position.y + _row.size.y + 46.0
	for line in lines:
		var hw := hf.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, hs).x
		draw_string_outline(hf, Vector2((v.x - hw) * 0.5, hy), line, HORIZONTAL_ALIGNMENT_LEFT, -1, hs, 8, INK)
		draw_string(hf, Vector2((v.x - hw) * 0.5, hy), line, HORIZONTAL_ALIGNMENT_LEFT, -1, hs, Color(CREAM, 0.85))
		hy += hs + 10.0
	# the weaver's rank and its goals
	if v.x >= OrbitEnd.WIDE:
		var pw := minf(500.0, v.x * 0.35)
		var top := Vector2(v.x * 0.765, v.y * 0.2)
		draw_style_box(_panel, Rect2(top.x - pw * 0.5, top.y, pw, 270.0))
		var goals := WeaverGoals.set_for(Save.goals_rank_3)
		var head := TranslationServer.translate("W3_RANK").format([Save.goals_rank_3 + 1]).to_upper()
		var hw2 := f.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
		var hx := top.x - (hw2 + 90.0) * 0.5
		draw_string_outline(f, Vector2(hx, top.y + 56.0), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, 12, INK)
		draw_string(f, Vector2(hx, top.y + 56.0), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, GOLD)
		var size2 := 26
		for g: Array in goals:
			while size2 > 16 and hf.get_string_size(WeaverGoals.text(g), HORIZONTAL_ALIGNMENT_LEFT, -1, size2).x > pw - 90.0:
				size2 -= 1
		for k in 3:
			var met := _goal_mask & (1 << k) != 0
			var bead := Vector2(hx + hw2 + 26.0 + k * 28.0, top.y + 45.0)
			if met:
				BeadArt.shiny(self, bead, 11.0, WeaverGoals.MET)
			else:
				BeadArt.bead(self, bead, 11.0, Color(0.32, 0.28, 0.5))
			WeaverGoals.draw_row(self, Vector2(top.x - pw * 0.5 + 34.0, top.y + 112.0 + k * 50.0), WeaverGoals.text(goals[k]), met, size2)
