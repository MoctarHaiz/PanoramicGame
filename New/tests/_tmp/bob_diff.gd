extends Node
## Old Red Bobs (each its own glow, rim, ball, spark) vs the new (their parts in the level's Bob layers), pixel by pixel.

const W := 420
const H := 220

func _make(script: GDScript, layered: bool, t: float) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(W, H)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color("c98a5a")
	bg.size = Vector2(W, H)
	vp.add_child(bg)
	var level := Node2D.new()
	level.scale = Vector2.ONE * 2.06
	vp.add_child(level)
	if layered:
		BobView.layers_in(level)
	for cell: Vector2i in [Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1), Vector2i(2, 2), Vector2i(3, 2), Vector2i(5, 2)]:
		var bob: Node2D = script.new(cell.x, cell.y)
		bob.position = Vector2(cell.x + 0.5, cell.y + 0.5) * 32.0 - Vector2(16, 16)
		bob.process_mode = Node.PROCESS_MODE_DISABLED
		level.add_child(bob)
		bob.call(&"_process", t)
	return vp

func _ready() -> void:
	await get_tree().process_frame
	var old: GDScript = load("res://tests/_tmp/bob_old.gd")
	for t in [0.4, 1.3, 2.2]:
		var a := _make(old, false, t)
		var b := _make(BobView, true, t)
		for i in 4:
			await get_tree().process_frame
			RenderingServer.force_draw(false)
		var ia := a.get_texture().get_image()
		var ib := b.get_texture().get_image()
		var worst := 0.0
		var over := 0
		for y in H:
			for x in W:
				var ca := ia.get_pixel(x, y)
				var cb := ib.get_pixel(x, y)
				var d := maxf(maxf(absf(ca.r - cb.r), absf(ca.g - cb.g)), absf(ca.b - cb.b))
				worst = maxf(worst, d)
				if d > 0.06:
					over += 1
		print("bobs t=%.1f  worst %.3f  pixels over 0.06: %d of %d" % [t, worst, over, W * H])
		ia.save_png("res://tests/_tmp/bobs_old_%d.png" % int(t * 10))
		ib.save_png("res://tests/_tmp/bobs_new_%d.png" % int(t * 10))
		a.queue_free()
		b.queue_free()
	get_tree().quit()
