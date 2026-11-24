extends Node
## Environment-art review: the level's world drawn as the level editor's preview draws it (the game's
## own views, no actors, no light grade), saved in overlapping windows along the whole level, to find
## seams, cut sprites and pieces drawn in another language than their neighbours.
##
## Godot --path . res://tests/flaw_shots.tscn -- --out=build/flaws/before [--x0=-200] [--x1=25800]
##     [--step=800] [--w=960] [--scale=2] [--y0=0] [--cells=on]
## Each window is --w units wide and the level's 640 tall, at --scale pixels a unit, saved as
## <out>/x<left>.png. --y0 is the window's top in level units (-180: the vine and the canopy over it).
## --cells=on: the cells the rules test drawn over the pictures (Cells), to check each picture against
## what it stands for: where he lands, what stops him, where the water is.
## --editor=on: the level editor's own scene in the window (level_editor.tscn: its preview, its guides, its
## tiles), as the 2D editor shows it at a zoom of --scale: what the person painting the level sees.


func _ready() -> void:
	var a := {"out": "build/flaws/shots", "x0": "-200", "x1": "25800", "step": "800", "w": "960", "scale": "2", "y0": "0",
			"cells": "off", "editor": "off"}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--") and "=" in arg:
			var kv := arg.substr(2).split("=", true, 1)
			a[kv[0]] = kv[1]
	var k := float(a.scale)
	var w := float(a.w)
	var vp := SubViewport.new()
	vp.size = Vector2i(roundi(w * k), roundi(Level.HEIGHT * k))
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.transparent_bg = false
	add_child(vp)
	var level := Level.load_default()
	if a.editor == "on":
		var editor: Node2D = load("res://level_editor/level_editor.tscn").instantiate()
		vp.add_child(editor)
		editor.remove_child(editor._camera)  # (run as a scene, it has a camera: the window is placed here)
		editor._camera.free()
		for i in 40:  # (its preview is built a moment after the layer is filled)
			await get_tree().process_frame
		await _shoot(vp, a, k)
		return
	var view := WorldView.new()  # (assembled as the level editor's preview: level_editor.gd _rebuild())
	view.world = World.new(level, false)
	view.view_width = Level.WIDTH
	view._background = SavannaView.new()
	view._background.view_width = Level.WIDTH
	view.add_child(view._background)
	view._canopy = CanopyView.new()  # (as WorldView.setup(): the boughs the vine hangs from, behind the ground)
	view._canopy.view_width = Level.WIDTH + 1000.0
	view.add_child(view._canopy)
	view._level_root = Node2D.new()
	view.add_child(view._level_root)
	view._add_home()
	view._add_water()
	view._add_props()
	view._add_ground()
	view._add_water_front()
	view._level_root.add_child(view._home.yard)
	BobView.layers_in(view._level_root)
	for c in Level.COLS:
		for r in Level.ROWS:
			if level.kind_at(c, r) == Level.Kind.BOB:
				var bob := BobView.new(c, r)
				bob.position = Vector2(c + 0.5, r + 0.5) * Level.TILE
				view._level_root.add_child(bob)
	view._vine = VineView.new()
	view._vine.view_width = Level.WIDTH
	view.add_child(view._vine)
	view._home.front.visible = false
	view.add_child(view._home.front)
	var span := Vector2(-12.0, Level.COLS + WorldView.EXTRA_COLUMNS) * Level.TILE
	view._ground.ensure(span.x, span.y)
	view._props.ensure(span.x, span.y)
	vp.add_child(view)
	view._background.front.visible = false
	view.add_child(view._background.front)
	view._background._process(0.0)
	view._background.set_process(false)
	view._vine.set_process(false)
	if a.cells == "on":
		var cells := Cells.new()
		cells.level = level
		view.add_child(cells)
	await _shoot(vp, a, k)


func _shoot(vp: SubViewport, a: Dictionary, k: float) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + a.out))
	var x := float(a.x0)
	while x < float(a.x1):
		vp.canvas_transform = Transform2D(0.0, Vector2(k, k), 0.0, Vector2(-x * k, -float(a.y0) * k))
		for i in 3:
			await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.save_png("res://%s/x%05d.png" % [a.out, int(x)])
		x += float(a.step)
	print("flaw_shots: done")
	get_tree().quit()


## The level's cells as the rules meet them, over the pictures: green a grass top (its top edge is where
## he and the bandits stand), brown a wall (SIDE_SHRINK smaller on its right and bottom, as they are
## tested), light blue a pool's surface (World.SURFACE_Y), gold a Red Bob; every tenth column numbered.
class Cells extends Node2D:
	var level: Level

	func _draw() -> void:
		var t := Level.TILE
		var font := ThemeDB.fallback_font
		for c in Level.COLS:
			if c % 10 == 0:
				draw_string(font, Vector2(c * t + 2.0, 12.0), str(c), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.9))
			for r in Level.ROWS:
				match level.kind_at(c, r):
					Level.Kind.TOP:
						draw_rect(Rect2(c * t, r * t, t, t), Color(0.3, 1.0, 0.3, 0.8), false, 1.5)
						draw_line(Vector2(c * t, r * t), Vector2((c + 1) * t, r * t), Color(0.1, 1.0, 0.1), 2.5)
					Level.Kind.SIDE:
						draw_rect(Rect2(c * t, r * t, t - World.SIDE_SHRINK, t - World.SIDE_SHRINK), Color(0.85, 0.45, 0.2, 0.8), false, 1.5)
					Level.Kind.WATER:
						draw_line(Vector2(c * t, World.SURFACE_Y), Vector2((c + 1) * t, World.SURFACE_Y), Color(0.5, 0.9, 1.0), 2.5)
					Level.Kind.BOB:
						draw_rect(Rect2(c * t, r * t, t, t), Color(1.0, 0.8, 0.1, 0.9), false, 1.5)
