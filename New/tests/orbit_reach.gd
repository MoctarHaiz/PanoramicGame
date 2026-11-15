extends SceneTree
## World 3 (OrbitWorld): the leaps each stone of level3.json can make, and how long (seconds of running round it) the
## window for each lasts, either way round. A stone a window under 0.12 s reaches is hard to hit by hand.
##     godot --headless --path . -s tests/orbit_reach.gd


func _init() -> void:
	var w := OrbitWorld.load_level("res://assets/level/level3.json")
	var steps := 720
	for i in w.stones.size():
		var line := "%2d %-6s" % [i, w.stones[i].kind]
		for way in [1, -1]:
			var windows := {}  # stone -> radians
			for k in steps:
				var a := TAU * k / steps - PI
				var p: Dictionary = w.predict(a, i, way)
				if p.end == &"stone":
					windows[p.stone] = windows.get(p.stone, 0.0) + TAU / steps
			var parts: Array[String] = []
			for s: int in windows:
				var secs: float = windows[s] * w.stones[i].r / w.run_speed(i)
				parts.append("%d:%.2fs" % [s, secs])
			line += "  %s[%s]" % ["cw " if way == 1 else "ccw", ", ".join(parts)]
		print(line)
	quit()
