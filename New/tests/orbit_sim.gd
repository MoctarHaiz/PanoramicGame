extends SceneTree
## World 3: OrbitBot plays runs headless and says how each went (won, lights, time, where it was lost).
##     godot --headless --path . -s tests/orbit_sim.gd -- [--runs=N] [--miss=0.3] [--late=8] [--log]

func _init() -> void:
	var runs := 6
	var miss := 0.0
	var late := 0
	var verbose := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--runs="): runs = int(a.split("=")[1])
		elif a.begins_with("--miss="): miss = float(a.split("=")[1])
		elif a.begins_with("--late="): late = int(a.split("=")[1])
		elif a == "--log": verbose = true
	var wins := 0
	for r in runs:
		var w := OrbitWorld.load_level("res://assets/level/level3.json")
		var bot := OrbitBot.new(r + 1, miss, late)
		var events: Array[String] = []
		w.landed.connect(func(s: int, again: bool) -> void: events.append("L%d%s@%.1f" % [s, "*" if again else "", w.time]))
		w.wove.connect(func(_l: PackedVector2Array, n: int, gain: int, _woke: Array) -> void: events.append("WOVE%d+%d" % [n, gain]))
		w.hurt.connect(func(l: int) -> void: events.append("HURT(%d)st%d" % [l, w.stone]))
		w.lost.connect(func(l: int) -> void: events.append("LOST(%d)from%d" % [l, w.left_stone]))
		w.shrugged.connect(func(s: int) -> void: events.append("SHRUG%d" % s))
		w.start()
		var ticks := 0
		while w.state == OrbitWorld.State.RUNNING and ticks < 60 * 400:
			bot.act(w)
			w.step()
			ticks += 1
		var won := w.state == OrbitWorld.State.WON
		if won: wins += 1
		print("run %d: %s t=%.1f lights=%d score=%d beads=%d/%d woven=%d stars=%d route=%d/%d" % [r + 1,
				"WON " if won else ("DEAD" if w.state == OrbitWorld.State.DEAD else "TIME"), w.time, w.lights, w.score,
				w.beads_got, w.beads.size(), w.woven.size(), w.stars(), bot.next, OrbitBot.ROUTE.size()])
		if verbose or not won:
			print("   ", " ".join(events))
	print("won %d of %d" % [wins, runs])
	quit()
