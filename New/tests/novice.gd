extends SceneTree
## How hard a level is for a player, not for the look-ahead bot (the owner, 2026-11-15: "allow a way to let users be
## able to win. it is too hard"): the bot's planner with a person's limits. It sees LOOK ticks ahead (not 3 s), weighs
## fewer plans, and its swipes come late (LAG ticks) and off by a normal spread (JITTER ticks), some not at all (MISS);
## it taps a ring every THROW ticks while something is ahead. Played on many seeds, it gives a win rate and what ends
## the runs.
##   Godot --headless --path . -s tests/novice.gd -- [--world=2] [--seeds=1-12] [--jitter=4] [--lag=4] [--miss=0.03]
##       [--look=60] [--plans=8] [--level=FILE] [--falls=on|off: a fall costs a heart; the config's rule by default]
##       [--continues=5: a run that ends past a camp fire goes on from it, up to so many times]

const Novice := preload("res://tests/novice_bot.gd")
const LevelPack := preload("res://tests/level_pack.gd")


func _initialize() -> void:
	var a := {}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--") and "=" in arg:
			a[arg.substr(2, arg.find("=") - 2)] = arg.substr(arg.find("=") + 1)
	if a.has("world"):
		Worlds.current = int(a.world) - 1
	if a.has("level"):
		LevelPack.use(a.level)
	var seeds: Array[int] = []
	for part in String(a.get("seeds", "1-12")).split(","):
		if "-" in part:
			for s in range(int(part.get_slice("-", 0)), int(part.get_slice("-", 1)) + 1):
				seeds.append(s)
		else:
			seeds.append(int(part))
	var won := 0
	var first := 0
	var tries := 0
	var progress := 0.0
	var causes := {}
	var t0 := Time.get_ticks_msec()
	var max_continues := int(a.get("continues", "5"))
	var cfg := ConfigFile.new()
	cfg.load("res://config/game_config.cfg")
	var rule: bool = cfg.get_value("rules", "falls_cost_life", false)
	for s in seeds:
		var w := World.new()
		w.falls_cost_life = a.get("falls", "on" if rule else "off") == "on"
		var bot = Novice.new(s)
		bot.jitter = float(a.get("jitter", "4"))
		bot.lag = int(a.get("lag", "4"))
		bot.miss = float(a.get("miss", "0.03"))
		bot.look = int(a.get("look", "60"))
		bot.plans = int(a.get("plans", "8"))
		bot.steps = false
		if a.has("trace"):
			bot.trace = Vector2i(int(a.trace.get_slice("-", 0)), int(a.trace.get_slice("-", 1)))
		var losses: Array[String] = []
		var ends: Array[String] = []
		while true:
			_watch(w, losses)
			while w.state == World.State.RUNNING and w.ticks < 9000:
				bot.act(w)
				w.tick()
			if w.state == World.State.WON or w.continues >= max_continues or w.resumed() == null:
				break
			causes[w.death_reason] = causes.get(w.death_reason, 0) + 1
			ends.append("%s@%d" % [w.death_reason, int((w.scroll + w.x) / 32)])
			w = w.resumed()
		var p := w.progress()
		progress += p
		tries += w.continues + 1
		if w.state == World.State.WON:
			won += 1
			if w.continues == 0:
				first += 1
		else:
			causes[w.death_reason] = causes.get(w.death_reason, 0) + 1
		print("seed %d: %s (%s) at col %d, %.0f %%, continues %d (%s), lives %d, bobs %d, stars %d; lost: %s" % [s,
				World.State.keys()[w.state], w.death_reason, int((w.scroll + w.x) / 32), p * 100, w.continues,
				", ".join(ends), w.lives, w.bobs, w.stars(), ", ".join(losses)])
	print("NOVICE world %d: won %d of %d (%.0f %%; first try %d), %.1f tries a win, mean progress %.0f %%, ends: %s (%.0f s)" % [
			Worlds.current + 1, won, seeds.size(), 100.0 * won / seeds.size(), first, float(tries) / maxi(won, 1),
			100.0 * progress / seeds.size(), causes, (Time.get_ticks_msec() - t0) / 1000.0])
	quit()


func _watch(w: World, losses: Array[String]) -> void:
	var kinds := {Level.WISP: "wisp", Level.FISH: "fish", Level.PIKE: "pike"}
	w.hurt.connect(func(b: World.Bandit, _l: int) -> void:
		if b != null:
			losses.append("bandit@%d" % int((w.scroll + w.x) / 32)))
	w.stung.connect(func(sp: World.Spirit, _l: int) -> void:
		losses.append("%s@%d" % [kinds.get(sp.kind, "spirit"), int((w.scroll + w.x) / 32)]))
	w.haunted.connect(func(_l: int) -> void: losses.append("ghost@%d" % int((w.scroll + w.x) / 32)))
	w.fell.connect(func(_l: int) -> void: losses.append("fall@%d" % int((w.scroll + w.x) / 32)))
