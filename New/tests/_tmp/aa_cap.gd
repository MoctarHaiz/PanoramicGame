extends Node

func _ready() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(256, 64)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.size = Vector2(256, 64)
	vp.add_child(bg)
	for spec in [[1.0, 4.0], [2.0, 4.0], [2.0, 2.0], [3.0, 4.0], [0.9, 4.0]]:
		var n := Node2D.new()
		n.scale = Vector2.ONE * spec[1]
		vp.add_child(n)
		var ci := n.get_canvas_item()
		var y: float = 32.0 / float(spec[1])
		var x1: float = 120.0 / float(spec[1])
		RenderingServer.canvas_item_add_polyline(ci, PackedVector2Array([Vector2(8.0 / spec[1], y), Vector2(x1, y)]), PackedColorArray([Color.WHITE]), spec[0], true)
		for i in 4:
			await get_tree().process_frame
			RenderingServer.force_draw(false)
		var img := vp.get_texture().get_image()
		var prof := []
		for px in range(112, 130):
			prof.append("%d:%.2f" % [px, img.get_pixel(px, 32).r])
		print("width %.1f scale %.0f end at 120 -> %s" % [spec[0], spec[1], " ".join(prof)])
		var side := []
		for py in range(22, 43):
			side.append("%d:%.2f" % [py, img.get_pixel(60, py).r])
		print("    side -> %s" % " ".join(side))
		n.queue_free()
	get_tree().quit()
