extends Node

func _ready() -> void:
	for w in [0, 1]:
		Worlds.current = w
		Save.world = w
		var world := World.new()
		world.stand_at_start()
		var lvl: Level = world.level
		var a := -12
		var b := Level.COLS + 70
		var best := {}
		for rep in 3:
			var tv := TerrainView.new()
			var t0 := Time.get_ticks_usec()
			tv.prepare(lvl, a, b)
			var t1 := Time.get_ticks_usec()
			tv.call(&"_find_feet")
			var t2 := Time.get_ticks_usec()
			tv.call(&"_depth_bytes", a, b)
			var t3 := Time.get_ticks_usec()
			for c in range(a - 1, b + 1):
				tv.call(&"_pole_column", c)
			var t4 := Time.get_ticks_usec()
			print("world %d: prepare %.1f ms | find_feet %.1f | depth_bytes %.1f | pole_column x%d %.1f | cols %d rows %d" % [w + 1, (t1 - t0) / 1000.0, (t2 - t1) / 1000.0, (t3 - t2) / 1000.0, b - a + 2, (t4 - t3) / 1000.0, Level.COLS, Level.ROWS])
			tv.free()
		world = null
	get_tree().quit()
