extends Node
## Old HUD bar (rail, fill, camp fires, ghost) vs the batched one, pixel by pixel, at phone scales.

const W := 1100
const H := 160

func _make(script: GDScript, k: float, ghost: bool, lit: int) -> Array:
	var vp := SubViewport.new()
	vp.size = Vector2i(W, H)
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
	var t: Control = script._Track.new()
	t.process_mode = Node.PROCESS_MODE_DISABLED
	t.progress = 0.55
	t.camps.assign([0.2, 0.5, 0.8])
	t.lit = lit
	t._lit_clock = 9.0
	if ghost:
		t.ghost_tex = load(GhostView.BODY_PATH)
		t.ghost = 0.3
		t._ghost_drawn = 0.3
		t._ghost_shown = 1.0
	n.add_child(t)
	t.size = t.custom_minimum_size
	return [vp, t]

func _ready() -> void:
	var old: GDScript = load("res://tests/_tmp/hud_old.gd")
	var new: GDScript = load("res://src/game/hud.gd")
	for ghost in [false, true]:
		for lit in [-1, 1]:
			for k in [1.84, 2.06]:
				var a := _make(old, k, ghost, lit)
				var b := _make(new, k, ghost, lit)
				for i in 4:
					await get_tree().process_frame
					RenderingServer.force_draw(false)
				var ia: Image = a[0].get_texture().get_image()
				var ib: Image = b[0].get_texture().get_image()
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
				print("ghost %-5s lit %2d x%.2f  worst %.3f  pixels over 0.06: %d of %d" % [ghost, lit, k, worst, over, W * H])
				if k == 2.06 and lit == 1:
					ia.save_png("res://tests/_tmp/track_old_%s.png" % ghost)
					ib.save_png("res://tests/_tmp/track_new_%s.png" % ghost)
				a[0].queue_free()
				b[0].queue_free()
	get_tree().quit()
