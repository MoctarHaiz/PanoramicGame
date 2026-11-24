extends Node
## Old SlantStyle vs the batched one, pixel by pixel, at phone scales.

const Old := preload("res://tests/_tmp/slant_old.gd")
const W := 420
const H := 140

func _make(style: StyleBox, k: float) -> Array:
	var vp := SubViewport.new()
	vp.size = Vector2i(W, H)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color("6a8a4a")
	bg.size = Vector2(W, H)
	vp.add_child(bg)
	var n := Node2D.new()
	n.scale = Vector2.ONE * k
	n.position = Vector2(8, 8)
	vp.add_child(n)
	n.draw.connect(func() -> void: n.draw_style_box(style, Rect2(Vector2.ZERO, Vector2(180, 60))))
	return [vp, n]

func _copy(src: SlantStyle, dst: StyleBox) -> void:
	for p in ["face", "shade", "ink", "line", "slant", "ink_width", "line_inset", "line_width", "shade_from", "depth", "drop", "frame", "frame_deep", "pressed"]:
		dst.set(p, src.get(p))

func _ready() -> void:
	var hud := Ui.plate_style(false, 60.0)
	hud.drop = Vector2(1.5, 3.0)
	var red := SlantStyle.new()  # the PLAY plate's defaults: a shadow, the pale line
	var pressed := SlantStyle.new()
	pressed.pressed = true
	var on := Ui.on_style(60.0)
	await _run(hud, red, pressed, on)
	get_tree().quit()

func _run(hud, red, pressed, on) -> void:
	var cases := {"hud plate": hud, "red with shadow": red, "pressed": pressed, "on": on}
	for name: String in cases:
		for k in [1.84, 2.06]:
			var new_style: SlantStyle = cases[name]
			var old_style: StyleBox = Old.new()
			_copy(new_style, old_style)
			var a := _make(old_style, k)
			var b := _make(new_style, k)
			for i in 4:
				await get_tree().process_frame
				RenderingServer.force_draw(false)
			var ia: Image = a[0].get_texture().get_image()
			var ib: Image = b[0].get_texture().get_image()
			var worst := 0.0
			var sum := 0.0
			var over := 0
			for y in H:
				for x in W:
					var ca := ia.get_pixel(x, y)
					var cb := ib.get_pixel(x, y)
					var d := maxf(maxf(absf(ca.r - cb.r), absf(ca.g - cb.g)), absf(ca.b - cb.b))
					worst = maxf(worst, d)
					sum += d
					if d > 0.06:
						over += 1
			print("%-16s x%.2f  worst %.3f  mean %.5f  pixels over 0.06: %d of %d" % [name, k, worst, sum / (W * H), over, W * H])
			if name == "hud plate" and k == 2.06:
				ia.save_png("res://tests/_tmp/plate_old.png")
				ib.save_png("res://tests/_tmp/plate_new.png")
			a[0].queue_free()
			b[0].queue_free()
