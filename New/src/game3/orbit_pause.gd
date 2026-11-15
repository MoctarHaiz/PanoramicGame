class_name OrbitPause
extends Control
## World 3's pause, its own (not the other worlds' ink-brush panel): over the frozen sky, darkened, PAUSED in gold
## over a thread of beads; RESUME, the gold-beaded pill; under it three round bead plates: Home, the music, the
## sounds (an off one goes dim); under them the moves, one line.

const INK := Color("120a24")
const GOLD := Color("ffd36b")
const CREAM := Color("fff1d6")
const ROUND := Vector2(88, 88)

var _clock := 0.0
var _resume: StarButton
var _row: HBoxContainer


static func open(host: Control, resume: Callable, home: Callable) -> OrbitPause:
	var p := OrbitPause.new()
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
	p.modulate.a = 0.0
	p.create_tween().tween_property(p, "modulate:a", 1.0, 0.2)
	return p


func _layout() -> void:
	var v := size
	_resume.position = Vector2((v.x - _resume.size.x) * 0.5, v.y * 0.42)
	_row.size = _row.get_combined_minimum_size()
	_row.position = Vector2((v.x - _row.size.x) * 0.5, v.y * 0.42 + 104.0 + 34.0)


func _process(delta: float) -> void:
	_clock += delta
	queue_redraw()


func _draw() -> void:
	var v := size
	draw_rect(Rect2(Vector2.ZERO, v), Color(0.03, 0.02, 0.09, 0.62))
	var f: Font = Ui.font_slant
	var title := TranslationServer.translate("PAUSED")
	var fs := 72
	var w := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at := Vector2((v.x - w) * 0.5, v.y * 0.27)
	draw_string_outline(f, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 16, INK)
	draw_string(f, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, GOLD)
	# the thread of beads under it, a four-point star at each end
	var y := v.y * 0.27 + 30.0
	var half := maxf(w * 0.5 + 40.0, 200.0)
	var n := int(half * 2.0 / 18.0)
	for k in n + 1:
		var p := Vector2(v.x * 0.5 - half + k * 18.0, y + sin(k * 0.7 + _clock * 2.0) * 2.0)
		BeadArt.shiny(self, p, 6.4, OrbitView.BEAD_TONES[k % OrbitView.BEAD_TONES.size()])
	for side: float in [-1.0, 1.0]:
		var s := Vector2(v.x * 0.5 + side * (half + 22.0), y)
		OrbitView._star(self, s, 16.0, 5.0, 4, INK, 4.0)
		OrbitView._star(self, s, 16.0, 5.0, 4, GOLD, 0.0)
	# the moves
	var hint := TranslationServer.translate("W3_CONTROLS")
	var hf: Font = Ui.font_strong
	var hs := 24
	var hw := hf.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, hs).x
	var hy := _row.position.y + _row.size.y + 46.0
	draw_string_outline(hf, Vector2((v.x - hw) * 0.5, hy), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, hs, 8, INK)
	draw_string(hf, Vector2((v.x - hw) * 0.5, hy), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, hs, Color(CREAM, 0.85))
