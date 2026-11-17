class_name FlightPause
extends Control
## World 4's pause: over the frozen sky, darkened, a cockpit plate: PAUSED, RESUME, under it Home, the music, the
## sounds (an off one dim); under them the one control, one line.

var _resume: JuicyButton
var _row: HBoxContainer
var _plate := StyleBoxFlat.new()
var _shade := 0.0  ## the dark over the sky, darkening in


static func open(host: Control, resume: Callable, home: Callable) -> FlightPause:
	var p := FlightPause.new()
	p._plate.bg_color = Color(FlightHud.PLATE, 0.92)
	p._plate.set_corner_radius_all(28)
	p._plate.border_color = Color(FlightHud.BEZEL, 0.95)
	p._plate.set_border_width_all(4)
	p._plate.anti_aliasing = true
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	host.add_child(p)
	p._resume = Ui.cta_button(TranslationServer.translate("RESUME"), 96.0, 46)
	p._resume.custom_minimum_size.x = 360.0
	p._resume.pressed.connect(resume)
	p.add_child(p._resume)
	p._row = HBoxContainer.new()
	p._row.add_theme_constant_override(&"separation", 26)
	var go_home := Ui.round_button("house-fill", 84)
	go_home.pressed.connect(home)
	p._row.add_child(go_home)
	for opt: Array in [[&"music_on", "music-notes-fill"], [&"sounds_on", "speaker-high-fill"]]:
		var b := Ui.round_button(opt[1], 84)
		var option: StringName = opt[0]
		b.modulate.a = 1.0 if bool(Save.get(option)) else 0.45
		b.pressed.connect(func() -> void:
			Save.set_option(option, not bool(Save.get(option)))
			Audio.apply_settings()
			b.modulate.a = 1.0 if bool(Save.get(option)) else 0.45)
		p._row.add_child(b)
	p.add_child(p._row)
	p.resized.connect(p._layout)
	p._layout.call_deferred()
	# (the polish pass, round 47: it faded in over 0.2 s, see-through over the sky: now the shade darkens in and the
	# plate pops up solid round its middle)
	p.scale = Vector2.ONE * 0.7
	var t := p.create_tween().set_parallel()
	t.tween_property(p, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_method(func(x: float) -> void:
		p._shade = x
		p.queue_redraw(), 0.0, 0.6, 0.2)
	return p


func _layout() -> void:
	var v := size
	pivot_offset = _box().get_center()
	_resume.size = _resume.get_combined_minimum_size()
	var box := _box()
	_resume.position = Vector2(v.x * 0.5 - _resume.size.x * 0.5, box.position.y + 128.0)
	_row.size = _row.get_combined_minimum_size()
	_row.position = Vector2(v.x * 0.5 - _row.size.x * 0.5, _resume.position.y + _resume.size.y + 26.0)


func _box() -> Rect2:
	var v := size
	return Rect2(v.x * 0.5 - 320.0, v.y * 0.5 - 215.0, 640.0, 430.0)


func _draw() -> void:
	var v := size
	draw_rect(Rect2(-v, v * 3.0), Color(0.02, 0.03, 0.06, _shade))  # (wide: whole on the screen while it pops)
	var box := _box()
	draw_style_box(_plate, box)
	var f: Font = Ui.font_slant
	var title := TranslationServer.translate("PAUSED").to_upper()
	var tw := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x
	draw_string_outline(f, Vector2(v.x * 0.5 - tw * 0.5, box.position.y + 96.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 64, 14, FlightHud.INK)
	draw_string(f, Vector2(v.x * 0.5 - tw * 0.5, box.position.y + 96.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 64, FlightHud.AMBER)
	var hint := TranslationServer.translate("W4_CONTROLS")
	var hf: Font = Ui.font_strong
	var hs := 22
	while hs > 16 and hf.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, hs).x > box.size.x - 60.0:
		hs -= 1
	var hw := hf.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, hs).x
	draw_string(hf, Vector2(v.x * 0.5 - hw * 0.5, box.end.y - 30.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, hs, Color(FlightHud.CREAM, 0.85))
