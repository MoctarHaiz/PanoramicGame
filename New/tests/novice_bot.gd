extends Bot
## tests/novice.gd's player: the bot's planner with a person's limits (see there).

var look := 60  ## ticks it looks ahead
var jitter := 4.0  ## ticks: the spread of its timing
var lag := 4  ## ticks late, on average
var miss := 0.03  ## a planned swipe not made
var throw_every := 8
var _queue: Array = []  # [tick, action] of swipes on their way
var trace := Vector2i(-1, -1)  ## columns between which its swipes are printed (--trace=570-600)


func act(w: World) -> void:
	var at := int((w.scroll + w.x) / Level.TILE)
	if at >= trace.x and at <= trace.y and w.ticks % 4 == 0:
		print("    t%d col %d y %.0f vy %.0f hang %s rise %s ground %s climb %s" % [w.ticks, at, w.y, w.vy, w.hanging,
				w.rising_to_vine(), w.on_ground, w.climbing])
	if w.at_end and w.on_ground and not w.hanging:
		if w.ticks % throw_every == 0 and _bandit_ahead(w):
			w.throw()
		return
	if _plan_tick % REPLAN == 0 or _plan.is_empty():
		_plan = _best_plan(w)
		_plan_tick = 0
		for step: Array in _plan:
			if step[0] < REPLAN and rng.randf() >= miss:
				_queue.append([w.ticks + maxi(0, step[0] + lag + roundi(rng.randfn(0.0, jitter))), step[1]])
	for q: Array in _queue.duplicate():
		if q[0] <= w.ticks:
			if at >= trace.x and at <= trace.y:
				print("  t%d col %d y %.0f hang %s: %s" % [w.ticks, at, w.y, w.hanging, q[1]])
			_apply(w, q[1])
			_queue.erase(q)
	if w.ticks % throw_every == 0 and (_bandit_ahead(w) or _rune_ahead(w) or _spirit_ahead(w)):
		w.throw()
	_plan_tick += 1


func _score(w: World, plan: Array) -> float:
	var sim := w.clone()
	var start := sim.ticks
	for t in look:
		for step: Array in plan:
			if step[0] == t:
				_apply(sim, step[1])
		if sim.ticks % throw_every == 0 and (_bandit_ahead(sim) or _rune_ahead(sim) or _spirit_ahead(sim)):
			sim.throw()
		sim.tick()
		if sim.state != World.State.RUNNING:
			break
	var lived := sim.ticks - start
	var s := sim.scroll + sim.x + sim.lives * 3000.0 + sim.bobs * 60.0
	if sim.state == World.State.DEAD:
		s += -1.0e6 + lived * 100.0
	elif sim.state == World.State.WON:
		s += 1.0e6 - lived * 10.0
	if sim.hanging:
		s -= 150.0
	return s
