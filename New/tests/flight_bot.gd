class_name FlightBot
extends RefCounted
## Plays world 4 (FlightWorld) for the captures and the tests, as a pilot holding and letting go: it flies to a
## height (above the land and the masts ahead, round the jets as the radar says, over or under a storm's dark body,
## over vultures, through the Red Bobs where it is safe), dodges the villagers' shots (holding or letting go,
## whichever passes them wider), down the glide path to each runway and flares over it
## (holding while it sinks faster than its height allows), dives to blow a fire out, taps a stuck gear down, and on
## the runway rolls till refuelled and presses to take off. `miss`: a share of its flares and Red Bobs it lets go by
## (a novice's FIRM landings), `late`: ticks it reacts late (a player's thumb), from its seed.

const CRUISE_OVER := 380.0  ## its height over the land ahead
const LOOK := 1900.0  ## units ahead it keeps clear of
const AROUND := 340.0  ## room round a jet, a cargo plane, a helicopter

var miss := 0.0
var dodges := true  ## false: it flies on through the villagers' fire (the tests, the captures)
var late := 0
var _rng := RandomNumberGenerator.new()
var _queue: Array[bool] = []
var _no_flare := -1  ## the airport whose flare it misses (a novice)
var _skip_bobs := false
var _slope := 0.0
var target_y := 0.0  ## (what it flies to: the captures and the tests can show it)


func _init(seed_value := 1, miss_share := 0.0, late_ticks := 0) -> void:
	_rng.seed = seed_value
	miss = miss_share
	late = late_ticks


func act(w: FlightWorld, _screen: Object = null) -> void:
	if w.state != FlightWorld.State.RUNNING:
		return
	var want := decide(w)
	if late <= 0:
		w.set_hold(want)
		return
	_queue.append(want)
	if _queue.size() > late:
		w.set_hold(_queue.pop_front())


func decide(w: FlightWorld) -> bool:
	match w.mode:
		FlightWorld.Mode.CHUTE:
			return false
		FlightWorld.Mode.ROLL:
			if w.rolling_on == w.airports.size() - 1 and not w.departing:
				return false
			return w.roll_time > 0.6 and (w.departing or w.fuel >= 97.0)
	var x := w.pos.x
	var ap := w.next_airport()
	var a: FlightWorld.Airport = w.airports[ap] if ap >= 0 else null
	if a and x >= a.x0 - 40.0 and a.grade == &"":  # over the runway: the flare
		if ap == _no_flare:
			return false
		var h := a.y - (w.pos.y + (FlightWorld.WHEELS if w.gear_down else FlightWorld.BELLY))
		if h > 46.0:  # still high: on down (towards the marks)
			return false
		return w.vel.y > clampf(h * 1.5, 26.0, 120.0)  # the flare
	if w.gear_stuck and w.ground_y(x) - w.pos.y > 260.0:  # tap, tap, tap
		return (int(w.time * 60.0) / 4) % 2 == 0
	var tgt := _cruise(w)
	_slope = 0.0
	if not _skip_bobs:
		var b := _next_bob(w)
		if b != Vector2.INF and b.y > tgt - 420.0 and b.y < _floor(w, b.x) - 120.0:
			tgt = b.y
	if a and x > a.x0 - 6500.0:  # down the glide path
		var touch := a.x0 + 200.0
		var gp := a.y - FlightWorld.WHEELS - maxf(0.0, touch - x) * FlightWorld.GLIDE
		if gp > tgt or x > a.x0 - 4500.0:
			tgt = gp
			_slope = FlightWorld.GLIDE if x < touch else 0.0
			if w.engine_out and w.reach(false) < a.x0 + 300.0:
				return true  # (stretching the glide)
	tgt = _round_others(w, tgt)
	tgt = minf(tgt, _floor(w, x) - 150.0)
	if w.fire > 0.0 and w.ground_y(x) - w.pos.y > 300.0:
		return false  # dive: blow the fire out
	target_y = tgt
	var err := w.pos.y - tgt + (w.vel.y - _slope * w.vel.x) * 0.55  # (down the glide path: its own slope)
	return _dodge(w, err > 0.0) if dodges else err > 0.0


## A villager's shot coming at it: as it would, unless the other way passes the shot wider.
func _dodge(w: FlightWorld, want: bool) -> bool:
	if w.shots.is_empty():
		return want
	var mine := _gap(w, want)
	if mine > 50.0:
		return want
	return not want if _gap(w, not want) > mine else want


## How wide it passes the shots flying on 1.6 s holding or letting go (beyond touching; -INF into the land).
func _gap(w: FlightWorld, holding: bool) -> float:
	var dt := 0.05
	var p := w.pos
	var th := w.pitch
	var sp := w.speed
	var shots: Array = []
	for sh in w.shots:
		shots.append([sh.at, sh.vel, sh.stone])
	var gap := INF
	for k in 32:
		var want := (0.06 if holding else -0.2) if w.engine_out else (FlightWorld.PITCH_UP if holding else FlightWorld.PITCH_DOWN)
		th += clampf((want - th) * FlightWorld.PITCH_EASE * dt, -FlightWorld.PITCH_RATE * dt, FlightWorld.PITCH_RATE * dt)
		sp = move_toward(sp, FlightWorld.CRUISE * (1.0 - 0.3 * sin(th)), 280.0 * dt)
		p += Vector2(cos(th), -sin(th)) * sp * dt
		if p.y + FlightWorld.BELLY + 40.0 > w.ground_y(p.x):
			return -INF
		for s: Array in shots:
			if s[2]:
				s[1] += Vector2(0.0, FlightWorld.STONE_FALL * dt)
			s[0] += s[1] * dt
			for c: Vector2 in [Vector2(96.0, 8.0), Vector2(0.0, 6.0), Vector2(-100.0, -4.0)]:
				gap = minf(gap, (p + c.rotated(-th)).distance_to(s[0]) - FlightWorld.HIT_R - FlightWorld.SHOT_R)
	return gap


## Its height over the land and the masts ahead.
func _cruise(w: FlightWorld) -> float:
	return _floor(w, w.pos.x) - CRUISE_OVER


## The highest of the land and the mast tops from x to LOOK ahead (y).
func _floor(w: FlightWorld, x: float) -> float:
	var top := INF
	var k := 0.0
	while k <= LOOK:
		top = minf(top, w.ground_y(x + k))
		k += 100.0
	for m: Array in w.masts:
		if float(m[0]) > x - 200.0 and float(m[0]) < x + LOOK:
			top = minf(top, float(m[2]) - float(m[1]) + 120.0)
	return top


func _next_bob(w: FlightWorld) -> Vector2:
	for k in w.bobs.size():
		if w.bob_taken_at[k] >= 0.0:
			continue
		var b := w.bobs[k]
		if b.x > w.pos.x + 60.0 and b.x < w.pos.x + 1100.0:
			return b
	return Vector2.INF


## Round the jets (as the radar told), the cargo planes, the helicopters, the vultures and the storms' dark bodies.
func _round_others(w: FlightWorld, tgt: float) -> float:
	var x := w.pos.x
	for j in w.jets:
		if not j.on or j.done or j.at.x < x - 200.0 or j.at.x > x + 4400.0:
			continue
		var r := FlightWorld.jet_radius(j.kind) + AROUND
		var meet_in := (j.at.x - x) / maxf(w.vel.x - j.vel.x, 1.0)
		if meet_in > 3.4:
			continue
		var y := j.at.y
		if absf(tgt - y) < r:
			var up := j.climb if j.kind in [&"fighter", &"delta"] else w.pos.y <= y
			tgt = y - r if up else y + r
	for b in w.birds:  # (over them, or under them when the way is down and there is room)
		if b.alive and b.flee < 0.0 and b.at.x > x - 100.0 and b.at.x < x + 1500.0 and absf(tgt - b.at.y) < 220.0:
			tgt = b.at.y + 230.0 if tgt > b.at.y and w.ground_y(b.at.x) - b.at.y > 420.0 else b.at.y - 230.0
	for s in w.storms:
		if s.at.x + s.w * 0.5 > x and s.at.x - s.w * 0.5 < x + 1800.0 and absf(tgt - s.at.y) < 330.0:
			var under := s.at.y + 330.0
			tgt = under if under < w.ground_y(s.at.x) - 200.0 and _floor(w, s.at.x - s.w * 0.5) > under + 150.0 \
					else s.at.y - 340.0
	return tgt


## A novice: it misses some flares and lets some Red Bobs go (called once per airport by the sim).
func roll_dice(ap: int) -> void:
	_no_flare = ap if _rng.randf() < miss else -1
	_skip_bobs = _rng.randf() < miss
