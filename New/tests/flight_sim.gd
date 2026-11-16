extends SceneTree
## World 4: FlightBot plays runs headless and says how each went (won, racers left, time, landings, crashes).
##     godot --headless --path . -s tests/flight_sim.gd -- [--runs=N] [--miss=0.3] [--late=8] [--log] [--no-dodge]

func _init() -> void:
	var runs := 3
	var miss := 0.0
	var late := 0
	var verbose := false
	var dodge := true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--runs="): runs = int(a.split("=")[1])
		elif a.begins_with("--miss="): miss = float(a.split("=")[1])
		elif a.begins_with("--late="): late = int(a.split("=")[1])
		elif a == "--log": verbose = true
		elif a == "--no-dodge": dodge = false
	var wins := 0
	for r in runs:
		var w := FlightWorld.load_level("res://assets/level/level4.json")
		var bot := FlightBot.new(r + 1, miss, late)
		bot.dodges = dodge
		var events: Array[String] = []
		w.touched.connect(func(g: StringName, p: int, i: int) -> void: events.append("AP%d:%s+%d@%.1f dx%d" % [i, g, p, w.time, w.pos.x - w.airports[i].x0]))
		w.crashed.connect(func(at: Vector2, why: StringName) -> void: events.append("CRASH(%s)x%d,alt%d" % [why, at.x, w.ground_y(at.x) - at.y]))
		w.near_miss.connect(func(_at: Vector2, _p: int) -> void: events.append("NEAR"))
		w.low_pass.connect(func(i: int, _p: int) -> void: events.append("LOWPASS%d" % i))
		w.fire_started.connect(func(why: StringName) -> void: events.append("FIRE(%s)x%d" % [why, w.pos.x]))
		w.fire_out.connect(func(_p: int) -> void: events.append("FIREOUT"))
		w.problem.connect(func(k: StringName) -> void: events.append("!" + k))
		w.gear_freed.connect(func(_p: int) -> void: events.append("GEARFREE"))
		w.shot_hit.connect(func(_at: Vector2) -> void: events.append("HIT%dx%d" % [w.hull, w.pos.x]))
		w.fuel_out.connect(func() -> void: events.append("NOFUEL x%d" % w.pos.x))
		w.go_around.connect(func() -> void: events.append("AROUND"))
		w.took_off.connect(func() -> void:
			bot.roll_dice(w.next_airport())
			events.append("TO(f%d)" % w.fuel))
		w.start()
		bot.roll_dice(1)
		var ticks := 0
		while w.state == FlightWorld.State.RUNNING and ticks < 60 * 600:
			bot.act(w)
			w.step()
			ticks += 1
		var won := w.state == FlightWorld.State.WON
		if won: wins += 1
		print("run %d: %s t=%.1f planes=%d score=%d bobs=%d/%d landings=%d near=%d stars=%d x=%d shots=%d hit=%d dodged=%d" % [r + 1,
				"WON " if won else ("DEAD" if w.state == FlightWorld.State.DEAD else "TIME"), w.time, w.planes, w.score,
				w.bobs_got, w.bobs.size(), w.landings(), w.near_misses, w.stars(), w.pos.x, w.volleys, w.hits, w.dodges])
		if verbose or not won:
			print("   ", " ".join(events))
	print("won %d of %d" % [wins, runs])
	quit()
