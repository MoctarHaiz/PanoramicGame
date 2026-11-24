extends Node
## Old effects (a draw call a shape) vs the batched ones, pixel by pixel, at the same moment of each.

const W := 600
const H := 420

func _vp() -> Array:
	var vp := SubViewport.new()
	vp.size = Vector2i(W, H)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color("2c3d5a")
	bg.size = Vector2(W, H)
	vp.add_child(bg)
	var host := Node2D.new()
	vp.add_child(host)
	return [vp, host]

func _ready() -> void:
	await get_tree().process_frame
	var old: GDScript = load("res://tests/_tmp/fx_old.gd")
	var cases := {
		"crown": func(fx: Variant, host: Node2D) -> void: fx.call(&"_crown", host, Vector2(300, 330), 1.6),
		"spirit_pop": func(fx: Variant, host: Node2D) -> void: fx.spirit_pop(host, Vector2(300, 220), Vector2.RIGHT, 76.0),
		"rays": func(fx: Variant, host: Node2D) -> void: fx.rays(host, Vector2(300, 210), Color(1.0, 0.85, 0.45, 0.9), 14, 200.0, 1.1),
		"lines": func(fx: Variant, host: Node2D) -> void: fx.lines(host, Vector2(300, 210), Color(1.0, 0.82, 1.0, 0.95), 8, 30.0, 160.0, 0.5),
		"glint": func(fx: Variant, host: Node2D) -> void: fx.glint(host, Vector2(300, 210), 60.0, 0.6),
	}
	for name: String in cases:
		var a := _vp()
		var b := _vp()
		seed(11)
		cases[name].call(old, a[1])
		seed(11)
		cases[name].call(Fx, b[1])
		for i in 5:
			await get_tree().process_frame
		RenderingServer.force_draw(false)
		var ia: Image = a[0].get_texture().get_image()
		var ib: Image = b[0].get_texture().get_image()
		var worst := 0.0
		var over := 0
		var drawn := 0
		for y in range(0, H, 1):
			for x in range(0, W, 1):
				var ca := ia.get_pixel(x, y)
				var cb := ib.get_pixel(x, y)
				var d := maxf(maxf(absf(ca.r - cb.r), absf(ca.g - cb.g)), absf(ca.b - cb.b))
				worst = maxf(worst, d)
				if d > 0.06:
					over += 1
				if not ca.is_equal_approx(Color("2c3d5a")):
					drawn += 1
		print("%-11s worst %.3f  pixels over 0.06: %d (of %d drawn)" % [name, worst, over, drawn])
		ia.save_png("res://tests/_tmp/fx_old_%s.png" % name)
		ib.save_png("res://tests/_tmp/fx_new_%s.png" % name)
		a[0].queue_free()
		b[0].queue_free()
	get_tree().quit()
