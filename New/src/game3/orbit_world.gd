class_name OrbitWorld
extends RefCounted
## World 3, the Star Weave: the rules. (The owner, 2026-11-15: "add a third level, which is COMPLETELY different in
## terms of everything: gameplay, user interface, assets ... Keep only the hero and how he behaves".)
##
## High over Africa, Panoramic runs round small floating sky-stones, each with its own pull (its halo). He runs on by
## himself; a swipe up LEAPS him off where he stands, straight out of the stone plus his run along it, so WHEN he
## leaps is WHERE he goes: the stones' pulls bend his flight and he lands on whichever catches him. The dotted path
## ahead of him (preview()) shows where a leap now would take him: gold onto another stone, white back onto his own,
## red into the void (a leap into nothing is nudged onto a stone if one is a moment of running away: ASSIST).
## Every leap lays a thread of gold beads behind him from stone to stone. Landing on a stone already in the thread
## closes it into a loop: the loop is WOVEN. All it holds is his (the star-beads inside it, the sleeping ANCESTOR
## stars: the run's three stars), the star-eaters on its stones are banished, its stones are lit for good (no longer
## fading, and the place he comes back to after a fall). The bigger the loop, the more it pays. Each loop lights the
## streak's FUSE: the next loop woven before it burns out pays one x more (x2, x3, ...); burnt out, or a light lost,
## the streak is gone.
## While he stands on a stone it fades (HOLD seconds: a ring of beads round it going out); faded, it shrugs him off.
## Star-eaters crawl round the stones: touching one costs a light (of LIGHTS); a tap throws the chakram, which skims
## round his stone (or flies on ahead of him in the air) and knocks them off; landing on one (STOMP) knocks it off too,
## and a tap throws again at once when the chakram is still skimming a stone he has left. Drifting in the void costs a light too,
## a swipe down in the air DIVES him back to the nearest stone. The run is won on the Sun Gate's stone.
##
## Units as the other worlds' (Panoramic stands 150 tall); y down; an angle 0 is right of a stone's middle and
## grows clockwise on screen. The rules step at TICK; the view draws between the last two steps (prev_feet).

signal leapt
signal landed(stone: int, again: bool)  ## again: back on the stone he left
signal wove(loop: PackedVector2Array, stones: int, gain: int, woke: Array)
signal bead_taken(at: Vector2, chain: int)
signal beast_hit(at: Vector2, by_weave: bool)
signal thrown
signal hurt(lights: int)
signal lost(lights: int)  ## gone into the void
signal respawned
signal shrugged(stone: int)  ## a stone faded under him
signal dived
signal fuse_out(streak: int)  ## the streak's fuse burnt out before the next loop: the streak is gone
signal won
signal died

enum State { READY, RUNNING, WON, DEAD }

const TICK := 1.0 / 60.0
const RUN := 215.0  ## units a second along a stone, at his feet
const LEAP := 1250.0  ## units a second straight out of the stone
const G := 2000.0  ## a stone's pull inside its halo (units/s²)
const HALO := 330.0  ## units over a stone's surface its pull reaches (the fade's band included)
const HALO_FADE := 70.0  ## ... its last units, the pull fading out
const VOID_TIME := 1.25  ## seconds outside every halo before he is lost
const AIR_MAX := 4.5  ## seconds in the air at most (circling)
const DIVE_G := 5200.0  ## the dive's pull to the nearest stone
const DIVE_REACH := 900.0  ## units from a stone's surface the dive reaches
const ASSIST := 7  ## steps either way the leap may be nudged
const ASSIST_STEP := 0.035  ## seconds of running a step
const HOLD := 6.5  ## seconds a stone holds him before it has faded
const DARK_TIME := 5.0  ## seconds a faded stone stays dark
const LIGHTS := 3
const MOON_RUN := 1.45  ## he runs this much faster on a moonstone
const DRUM_LEAP := 1.2  ## a drum stone throws his leap this much harder
const DYING_HOLD := 0.5  ## a dying stone fades in this share of HOLD
const MERCY := 1.6  ## seconds he can't be hurt after a blow or coming back
const HEAD := 70.0  ## units from his feet to his middle (what touches beads and beasts)
const BEAD_REACH := 52.0
const START_ANG := -PI / 2.0 + 0.62  ## where he stands at first: on the grass right of the hut (not on its roof)
const BEAST_REACH := 46.0  ## units along the stone between his feet and a star-eater's
const BEAST_W := 0.62  ## radians a second a star-eater crawls
## units along the stone: his landing knocks off a star-eater this near his feet. (The polish pass, round 80: landing
## beside one cost a light on that very tick, before any thumb could throw: 11 of a novice's 17 lights lost in 24 runs.)
const STOMP := 80.0
const POUNCE := 2.3  ## ... this much faster when he is ahead of it, near
const POUNCE_NEAR := 230.0  ## units along the stone
const BOUNCE := 650.0  ## a blow throws him up off his stone (back onto it)
const CHAKRAM := 760.0  ## units a second, round the stone at CHAKRAM_UP over it
const CHAKRAM_UP := 52.0
const CHAKRAM_AIR := 1050.0  ## ... or straight on in the air
const CHAKRAM_AIR_TIME := 0.55
const CHAKRAM_REACH := 48.0
const THREAD_EVERY := 3  ## ticks between two points of a thread
const PREVIEW_EVERY := 2  ## ticks between two points of the preview's path
const GRID := 400.0  ## units a side of the cells the stones' halos are listed in (_cells)
## the score: a bead touched, each bead a loop holds, each stone of a loop, a star-eater knocked off or banished, an
## ancestor woken
const PAY_BEAD := 1
const PAY_HELD := 2
const PAY_STONE := 5
const PAY_BEAST := 3
const PAY_BANISH := 5
const PAY_ANCESTOR := 25
const FUSE := 12.0  ## seconds the streak's fuse burns after a loop: the next loop woven before it is out pays one x more

class Stone:
	var at: Vector2
	var r: float
	var kind: StringName
	var light := 1.0  ## 1 lit .. 0 faded
	var dark := 0.0  ## seconds left dark
	var woven := false

	func halo() -> float:
		return r + HALO


class Beast:
	var stone: int
	var ang: float
	var w: float  ## radians a second (its sign: its way round)
	var alive := true
	var pounce := false
	var t := 0.0  ## seconds alive (its steps)


var state := State.READY
var stones: Array[Stone] = []
var beasts: Array[Beast] = []
var beads: PackedVector2Array = []
var bead_taken_mask: PackedByteArray = []
var ancestors: PackedVector2Array = []
var ancestor_awake: PackedByteArray = []
var start_stone := 0
var gate := 0

## Panoramic
var feet := Vector2.ZERO
var prev_feet := Vector2.ZERO
var up := Vector2.UP  ## away from his stone (in the air: from the nearest)
var prev_up := Vector2.UP
var vel := Vector2.ZERO
var stone := 0  ## the stone he stands on, -1 in the air
var ang := -PI / 2.0
var dir := 1  ## +1 clockwise
var air_time := 0.0
var void_time := 0.0
var diving := false
var left_stone := 0  ## the stone he leapt from
## in the air: the stone his leap lands on (predict's), -1 into the void or once he dives; his feet turn to it (the
## polish pass, round 101: turned to the nearest stone, he fell head down away from the stone he had just left)
var aim := -1
var lights := LIGHTS
var mercy := 0.0
var time := 0.0
var score := 0
var streak := 0  ## loops woven in a row, each before the last one's fuse burnt out and no star lost: a loop's pay x it
var fuse := 0.0  ## seconds left on the streak's fuse (lit by each loop)
var best_streak := 0
var beads_got := 0
var knocked := 0
var max_x := 0.0
var checkpoint := 0

## the thread: the stones it runs through since the last loop, and the path into each
var chain: Array[Dictionary] = []  # {stone: int, path: PackedVector2Array}
var flight: PackedVector2Array = []
var woven: Array[PackedVector2Array] = []
var netted: PackedVector2Array = []  ## the star-beads the last loop closed round (gathered with it: the view shows them drawn in)

## the chakram
var chakram_on := false
var chakram_stone := -1
var chakram_ang := 0.0
var chakram_dir := 1
var chakram_turned := 0.0  # radians round so far
var chakram_at := Vector2.ZERO
var chakram_vel := Vector2.ZERO
var chakram_time := 0.0

var _tick := 0
var _cells := {}  # Vector2i -> PackedInt32Array: the stones whose halo reaches into that GRID cell


static func load_level(path: String) -> OrbitWorld:
	var w := OrbitWorld.new()
	var d: Dictionary = (load(path) as JSON).data
	for s: Dictionary in d.stones:
		var st := Stone.new()
		st.at = Vector2(s.x, s.y)
		st.r = s.r
		st.kind = StringName(s.kind)
		w.stones.append(st)
	for b: Array in d.beads:
		w.beads.append(Vector2(b[0], b[1]))
	w.bead_taken_mask.resize(w.beads.size())
	for a: Array in d.ancestors:
		w.ancestors.append(Vector2(a[0], a[1]))
	w.ancestor_awake.resize(w.ancestors.size())
	for b: Dictionary in d.beasts:
		var be := Beast.new()
		be.stone = int(b.stone)
		be.ang = float(b.a)
		be.w = float(b.w) * BEAST_W
		w.beasts.append(be)
	w.start_stone = int(d.start)
	w.gate = int(d.gate)
	w._list_cells()
	w.reset()
	return w


## Each GRID cell lists the stones whose halo reaches into it: a pull, a touch or a halo test looks at those (one to
## four) and not at every stone. (The preview runs his whole flight, up to AIR_MAX, every frame.)
func _list_cells() -> void:
	_cells.clear()
	for i in stones.size():
		var s := stones[i]
		var reach := s.r + HALO
		var lo := Vector2i(floori((s.at.x - reach) / GRID), floori((s.at.y - reach) / GRID))
		var hi := Vector2i(floori((s.at.x + reach) / GRID), floori((s.at.y + reach) / GRID))
		for cx in range(lo.x, hi.x + 1):
			for cy in range(lo.y, hi.y + 1):
				var key := Vector2i(cx, cy)
				var list: PackedInt32Array = _cells.get(key, PackedInt32Array())
				list.append(i)
				_cells[key] = list


func _near(p: Vector2) -> PackedInt32Array:
	return _cells.get(Vector2i(floori(p.x / GRID), floori(p.y / GRID)), PackedInt32Array())


func reset() -> void:
	stones[start_stone].woven = true
	stones[gate].woven = true
	checkpoint = start_stone
	_place_on(start_stone, START_ANG)
	prev_feet = feet
	prev_up = up
	chain = [{stone = start_stone, path = PackedVector2Array()}]
	max_x = feet.x


func start() -> void:
	if state == State.READY:
		state = State.RUNNING


# --- the moves -------------------------------------------------------------------------------------------------------

func leap() -> bool:
	if state != State.RUNNING or stone < 0:
		return false
	vel = _leap_vel(_assisted(ang))
	aim = _fly(feet, vel, stone).stone
	left_stone = stone
	stone = -1
	air_time = 0.0
	void_time = 0.0
	diving = false
	flight = PackedVector2Array([feet])
	leapt.emit()
	return true


## A swipe down: in the air, a dive back to the nearest stone.
func dive() -> bool:
	if state != State.RUNNING or stone >= 0 or diving:
		return false
	diving = true
	aim = -1
	dived.emit()
	return true


## A swipe left or right (`way`: its direction on screen): he runs that way round his stone; a swipe across his way
## (up or down the side of the stone) turns him round.
func turn(way: Vector2) -> void:
	if state != State.RUNNING or stone < 0:
		return
	var k := way.dot(_tangent(ang))
	if absf(k) < 0.3:
		dir = -dir
	else:
		dir = 1 if k > 0.0 else -1


## A tap throws: no chakram out, or the one out skims a stone he has left. (The polish pass, round 80: a chakram still
## skimming the stone he leapt from, its lap 1-2 s, left the tap dead on the next stone while a star-eater came at
## him: a new throw now takes its place.)
func can_throw() -> bool:
	return state == State.RUNNING and (not chakram_on or chakram_stone != stone)


func throw() -> bool:
	if not can_throw():
		return false
	chakram_on = true
	chakram_time = 0.0
	if stone >= 0:
		chakram_stone = stone
		chakram_ang = ang
		chakram_dir = dir
		chakram_turned = 0.0
		chakram_at = _on_stone(stone, ang, CHAKRAM_UP)
	else:
		chakram_stone = -1
		chakram_at = feet + up * HEAD
		var way := vel.normalized() if vel.length() > 1.0 else Vector2.RIGHT
		chakram_vel = way * CHAKRAM_AIR
	thrown.emit()
	return true


# --- a step ----------------------------------------------------------------------------------------------------------

func step() -> void:
	prev_feet = feet
	prev_up = up
	if state != State.RUNNING:
		return
	_tick += 1
	time += TICK
	mercy = maxf(mercy - TICK, 0.0)
	if streak > 0:
		fuse -= TICK
		if fuse <= 0.0:
			var was := streak
			streak = 0
			fuse = 0.0
			fuse_out.emit(was)
	for s in stones:
		if s.dark > 0.0:
			s.dark -= TICK
			if s.dark <= 0.0:
				s.light = 1.0
	if stone >= 0:
		_step_stand()
	else:
		_step_air()
	_step_beasts()
	_step_chakram()
	_take_beads()
	max_x = maxf(max_x, feet.x)


func _step_stand() -> void:
	var s := stones[stone]
	ang = wrapf(ang + dir * run_speed(stone) / s.r * TICK, -PI, PI)
	_place_on(stone, ang)
	if not s.woven:
		s.light -= TICK / (HOLD * (DYING_HOLD if s.kind == &"dying" else 1.0))
		if s.light <= 0.0:
			s.light = 0.0
			s.dark = DARK_TIME
			var from := stone
			leap()
			shrugged.emit(from)


func _step_air() -> void:
	air_time += TICK
	vel += _pull(feet, diving) * TICK
	if diving:
		vel = vel.move_toward(Vector2.ZERO, vel.length() * 1.2 * TICK)
	feet += vel * TICK
	var hit := _touching(feet)
	if hit >= 0:
		_land(hit)
		return
	var near := _nearest(feet)
	if near >= 0:
		up = (feet - stones[near].at).normalized()
	if _tick % THREAD_EVERY == 0:
		flight.append(feet)
	void_time = 0.0 if _in_halo(feet) or diving else void_time + TICK
	if void_time > VOID_TIME or air_time > AIR_MAX:
		_lose()


func _land(i: int) -> void:
	var s := stones[i]
	var a := (feet - s.at).angle()
	var k := vel.dot(_tangent(a))
	if absf(k) > 30.0:
		dir = 1 if k > 0.0 else -1
	_place_on(i, a)
	flight.append(feet)
	var again := i == left_stone
	if s.woven and s.kind != &"gate":
		checkpoint = i
	if i == gate:
		state = State.WON
		landed.emit(i, again)
		won.emit()
		return
	_thread(i)
	landed.emit(i, again)
	# landing on a star-eater, or a step from it: knocked off
	for b in beasts:
		if b.alive and b.stone == i and absf(wrapf(ang - b.ang, -PI, PI)) * s.r < STOMP:
			_knock(b)
	_touch_beasts()


## The thread on to stone i: a loop closed, or one more stone in it.
func _thread(i: int) -> void:
	if i == chain.back().stone:
		return
	var at := -1
	for k in chain.size():
		if chain[k].stone == i:
			at = k
			break
	if at >= 0 and chain.size() - at >= 3:
		var loop := PackedVector2Array()
		for k in range(at + 1, chain.size()):
			loop.append_array(chain[k].path)
		loop.append_array(flight)
		var ids: Array[int] = []
		for k in range(at, chain.size()):
			ids.append(chain[k].stone)
		_weave(loop, ids)
		chain = [{stone = i, path = PackedVector2Array()}]
		return
	if at >= 0:  # a loop of two stones: the thread starts again from here
		chain = chain.slice(0, at + 1)
		return
	chain.append({stone = i, path = flight})


## Where in his thread stone i is, when landing on it now would close a loop (two stones or more back), else -1.
func loop_from(i: int) -> int:
	for k in chain.size():
		if chain[k].stone == i:
			return k if chain.size() - k >= 3 else -1
	return -1


## The loop a leap along `pts` onto stone i would weave (empty when it would not close one): what _thread would.
func loop_onto(i: int, pts: PackedVector2Array) -> PackedVector2Array:
	var at := loop_from(i)
	var loop := PackedVector2Array()
	if at < 0:
		return loop
	for k in range(at + 1, chain.size()):
		loop.append_array(chain[k].path)
	loop.append_array(pts)
	return loop


func _weave(loop: PackedVector2Array, ids: Array[int]) -> void:
	var gain := PAY_STONE * ids.size()
	netted = PackedVector2Array()
	for k in beads.size():
		if bead_taken_mask[k] == 0 and Geometry2D.is_point_in_polygon(beads[k], loop):
			bead_taken_mask[k] = 1
			beads_got += 1
			gain += PAY_HELD
			netted.append(beads[k])
	var woke := []
	for k in ancestors.size():
		if ancestor_awake[k] == 0 and Geometry2D.is_point_in_polygon(ancestors[k], loop):
			ancestor_awake[k] = 1
			gain += PAY_ANCESTOR
			woke.append(k)
	for b in beasts:
		if b.alive and (b.stone in ids or Geometry2D.is_point_in_polygon(_beast_at(b), loop)):
			b.alive = false
			gain += PAY_BANISH
			beast_hit.emit(_beast_at(b), true)
	for i in ids:
		stones[i].woven = true
		stones[i].light = 1.0
		stones[i].dark = 0.0
	checkpoint = ids.back() if stone < 0 else stone
	streak += 1
	fuse = FUSE
	best_streak = maxi(best_streak, streak)
	gain *= streak
	score += gain
	woven.append(loop)
	wove.emit(loop, ids.size(), gain, woke)


func _lose() -> void:
	lights -= 1
	streak = 0
	fuse = 0.0
	lost.emit(lights)
	if lights <= 0:
		state = State.DEAD
		died.emit()
		return
	respawn()


func respawn() -> void:
	var s := stones[checkpoint]
	s.light = 1.0
	s.dark = 0.0
	_place_on(checkpoint, -PI / 2.0)
	prev_feet = feet
	prev_up = up
	vel = Vector2.ZERO
	diving = false
	mercy = MERCY
	chain = [{stone = checkpoint, path = PackedVector2Array()}]
	flight = PackedVector2Array()
	respawned.emit()


func _step_beasts() -> void:
	for b in beasts:
		if not b.alive:
			continue
		b.t += TICK
		var s := stones[b.stone]
		var speed := b.w
		b.pounce = false
		if stone == b.stone and state == State.RUNNING:
			var ahead := wrapf(ang - b.ang, -PI, PI) * signf(b.w)
			if ahead > 0.0 and ahead * s.r < POUNCE_NEAR:
				speed *= POUNCE
				b.pounce = true
		b.ang = wrapf(b.ang + speed * TICK, -PI, PI)
	_touch_beasts()


func _touch_beasts() -> void:
	if stone < 0 or mercy > 0.0 or state != State.RUNNING:
		return
	for b in beasts:
		if b.alive and b.stone == stone and absf(wrapf(ang - b.ang, -PI, PI)) * stones[stone].r < BEAST_REACH:
			_hurt()
			return


func _hurt() -> void:
	lights -= 1
	streak = 0
	fuse = 0.0
	mercy = MERCY
	hurt.emit(lights)
	if lights <= 0:
		state = State.DEAD
		died.emit()
		return
	# thrown up off the stone, back onto it
	vel = up * BOUNCE - _tangent(ang) * dir * RUN * 0.5
	aim = stone
	left_stone = stone
	stone = -1
	air_time = 0.0
	flight = PackedVector2Array([feet])


func _step_chakram() -> void:
	if not chakram_on:
		return
	chakram_time += TICK
	if chakram_stone >= 0:
		var s := stones[chakram_stone]
		var da := CHAKRAM / (s.r + CHAKRAM_UP) * TICK
		chakram_ang = wrapf(chakram_ang + chakram_dir * da, -PI, PI)
		chakram_turned += da
		chakram_at = _on_stone(chakram_stone, chakram_ang, CHAKRAM_UP)
		for b in beasts:
			if b.alive and b.stone == chakram_stone \
					and absf(wrapf(chakram_ang - b.ang, -PI, PI)) * s.r < CHAKRAM_REACH:
				_knock(b)
		if chakram_turned >= TAU:
			chakram_on = false
	else:
		chakram_at += chakram_vel * TICK
		for b in beasts:
			if b.alive and chakram_at.distance_to(_beast_at(b) + _up_of(b) * 30.0) < CHAKRAM_REACH + 20.0:
				_knock(b)
		if chakram_time > CHAKRAM_AIR_TIME:
			chakram_on = false


func _knock(b: Beast) -> void:
	b.alive = false
	knocked += 1
	score += PAY_BEAST
	beast_hit.emit(_beast_at(b), false)


func _take_beads() -> void:
	var mid := feet + up * HEAD
	for k in beads.size():
		if bead_taken_mask[k] == 0 and beads[k].distance_squared_to(mid) < BEAD_REACH * BEAD_REACH:
			bead_taken_mask[k] = 1
			beads_got += 1
			score += PAY_BEAD
			bead_taken.emit(beads[k], chain.size())


# --- the pulls -------------------------------------------------------------------------------------------------------

func _pull(p: Vector2, dive_on: bool) -> Vector2:
	var a := Vector2.ZERO
	for i in _near(p):
		var s := stones[i]
		if s.dark > 0.0:
			continue
		var d := p - s.at
		var dist := d.length()
		var over := dist - s.r
		if over < HALO:
			var k := clampf((HALO - over) / HALO_FADE, 0.0, 1.0)
			a -= d / maxf(dist, 1.0) * G * k
	if dive_on:
		var n := _nearest(p)
		if n >= 0 and p.distance_to(stones[n].at) - stones[n].r < DIVE_REACH:
			a += (stones[n].at - p).normalized() * DIVE_G
	return a


func _in_halo(p: Vector2) -> bool:
	for i in _near(p):
		var s := stones[i]
		if s.dark <= 0.0 and p.distance_to(s.at) - s.r < HALO:
			return true
	return false


func _touching(p: Vector2) -> int:
	for i in _near(p):
		var s := stones[i]
		if s.dark <= 0.0 and p.distance_squared_to(s.at) <= s.r * s.r:
			return i
	return -1


func _nearest(p: Vector2) -> int:
	var best := -1
	var near := INF
	for i in stones.size():
		var s := stones[i]
		if s.dark > 0.0:
			continue
		var d := p.distance_to(s.at) - s.r
		if d < near:
			near = d
			best = i
	return best


## Where a leap from his stone at angle `a` would take him: {points, end (&"stone", &"same", &"void"), stone}. It runs
## the flight as _step_air() will, tick for tick, to where it lands or he is lost (AIR_MAX at most): the gold path
## never says a stone the leap then misses.
func predict(a: float, from := -1, way := 0) -> Dictionary:
	var at_stone := stone if from < 0 else from
	var d := dir if way == 0 else way
	var s := stones[at_stone]
	var u := Vector2.from_angle(a)
	return _fly(s.at + u * s.r, u * leap_speed(at_stone) + _tangent(a) * d * run_speed(at_stone), at_stone)


## His speed as he leaves his stone along angle a: the leap outward, his run carried along.
func _leap_vel(a: float) -> Vector2:
	return Vector2.from_angle(a) * leap_speed(stone) + _tangent(a) * dir * run_speed(stone)


func _fly(p: Vector2, v: Vector2, at_stone: int) -> Dictionary:
	var pts := PackedVector2Array([p])
	var out := 0.0
	var air := 0.0
	var n := int(AIR_MAX / TICK)
	for i in n:
		air += TICK
		v += _pull(p, false) * TICK
		p += v * TICK
		var hit := _touching(p)
		if hit >= 0:
			pts.append(p)
			return {points = pts, end = &"same" if hit == at_stone else &"stone", stone = hit}
		if i % PREVIEW_EVERY == PREVIEW_EVERY - 1:
			pts.append(p)
		out = 0.0 if _in_halo(p) else out + TICK
		if out > VOID_TIME:
			break
	return {points = pts, end = &"void", stone = -1}


## The angle a leap from his feet is flown along: his own (a), or, when that lands nowhere, the nearest within ASSIST
## steps either way that lands on a stone. Each is flown from his feet, as the leap will be. (The recordings' fifth
## pass: the nudged angle was tried from its own point of the rim, up to 50 units from his feet: one nudged leap in
## six then fell into the night all the same, its promised stone missed.)
func _assisted(a: float) -> float:
	if _fly(feet, _leap_vel(a), stone).end != &"void":
		return a
	var step_a := run_speed(stone) * ASSIST_STEP / stones[stone].r
	for k in range(1, ASSIST + 1):
		for sgn in [1, -1]:
			var b: float = a + sgn * k * step_a
			if _fly(feet, _leap_vel(b), stone).end != &"void":
				return b
	return a


func run_speed(i: int) -> float:
	return RUN * (MOON_RUN if stones[i].kind == &"moon" else 1.0)


func leap_speed(i: int) -> float:
	return LEAP * (DRUM_LEAP if stones[i].kind == &"drum" else 1.0)


# --- where things are ------------------------------------------------------------------------------------------------

func _place_on(i: int, a: float) -> void:
	stone = i
	ang = a
	up = Vector2.from_angle(a)
	feet = stones[i].at + up * stones[i].r
	vel = Vector2.ZERO


func _on_stone(i: int, a: float, over: float) -> Vector2:
	return stones[i].at + Vector2.from_angle(a) * (stones[i].r + over)


static func _tangent(a: float) -> Vector2:
	return Vector2(-sin(a), cos(a))


func _beast_at(b: Beast) -> Vector2:
	return _on_stone(b.stone, b.ang, 0.0)


func _up_of(b: Beast) -> Vector2:
	return Vector2.from_angle(b.ang)


func beast_at(b: Beast) -> Vector2:
	return _beast_at(b)


## 0..1: how far along the way to the Sun Gate he has come.
## (The recordings' fourth pass: flying past the gate without landing on it, the dial read "100%" for the rest of
## the night, and a night lost there said "100% of the way to the Sun Gate": the whole way only once he stands on it.)
func progress() -> float:
	if state == State.WON:
		return 1.0
	var x0 := stones[start_stone].at.x
	var x1 := stones[gate].at.x
	return clampf((max_x - x0) / maxf(x1 - x0, 1.0), 0.0, 0.99)


func stars() -> int:
	var n := 0
	for k in ancestor_awake:
		n += k
	return n


func in_air() -> bool:
	return stone < 0
