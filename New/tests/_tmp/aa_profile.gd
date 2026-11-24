extends Node

func _ready() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(64, 64)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.size = Vector2(64, 64)
	vp.add_child(bg)
	var lines := []
	for spec in [[1.0, 1.0], [1.0, 4.0], [2.5, 1.0], [2.5, 4.0], [1.5, 4.0]]:
		var n := Node2D.new()
		n.scale = Vector2.ONE * spec[1]
		vp.add_child(n)
		lines.append([spec, n])
	for item in lines:
		for other in lines:
			other[1].visible = other == item
		var spec: Array = item[0]
		var n: Node2D = item[1]
		var ci := n.get_canvas_item()
		RenderingServer.canvas_item_clear(ci)
		var y: float = 32.0 / float(spec[1])
		RenderingServer.canvas_item_add_polyline(ci, PackedVector2Array([Vector2(0, y), Vector2(64.0 / spec[1], y)]), PackedColorArray([Color.WHITE]), spec[0], true)
		for i in 4:
			await get_tree().process_frame
			RenderingServer.force_draw(false)
		var img := vp.get_texture().get_image()
		var prof := []
		for py in range(22, 43):
			prof.append("%d:%.2f" % [py, img.get_pixel(32, py).r])
		print("width %.1f scale %.0f -> %s" % [spec[0], spec[1], " ".join(prof)])
	get_tree().quit()
