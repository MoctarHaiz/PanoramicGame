class_name FlightWorld
extends RefCounted
## World 4, Sky Pilot: the rules. Panoramic flies his racer from airstrip to airstrip, seen from the side, over the
## savanna and the mountains (assets/level/level4.json, tools/level4.py). One control: HOLD to pull up (the nose
## rises, he climbs and slows), LET GO to ease the nose down (he descends and speeds up).
## - LANDING: over a runway, his wheels touching it: graded by how fast he sinks (BUTTER, SMOOTH, FIRM, HARD: a hard
##   one bounces; faster is a crash). The way in is the glide path (GLIDE: let go and it nearly holds it), the
##   landing's art the FLARE: a touch of hold just before the wheels meet the runway. Smooth landings in a row raise
##   the multiplier (xN); touching down on the marks pays more. On the runway he rolls and refuels; a press takes off
##   (at its end he takes off anyway). Home's runway ends the run.
## - FUEL: it burns (faster climbing, slower descending); empty, the engine stops: a glide.
## - CRASHES: the land off a runway, a radio mast, a jet, a cargo plane, a helicopter, a storm's lightning or a
##   vulture's fire not put out: the racer explodes, he ejects under his parachute and flies again from the last
##   airport he landed at. Three racers.
## - PROBLEMS: vultures (a strike sets the engine on fire: dive to blow it out), military jets head on (the radar's
##   TRAFFIC: CLIMB or DESCEND, a near miss pays), storms (turbulence, lightning: it shows where it will strike),
##   a fuel leak, a stuck gear (tap, tap, tap to shake it down, or land on the belly), an engine failure (glide home).
## - THE VILLAGERS BELOW (Kabylie's: an old man in his white burnous with his moukhala, a young one in a brown burnous
##   with a shotgun, a woman in the Kabyle dress with a rifle, a grandmother with a slingshot) shoot at him when he
##   comes within their reach (SHOT_RANGE, never at his back): each raises its weapon ("!", AIM_TIME), then fires
##   where he will be if he flies straight on (pull up or let go to dodge; a ball whistling past pays); a hit holes
##   the racer (it smokes), the third (HULL) blows it up; a landing mends it.
## - RED BOBS hang in the sky along the way.
## Runs at TICK; the screen steps it and draws it between ticks (prev_* and alpha).

signal took_off
signal gear_moved(down: bool)
signal touched(grade: StringName, points: int, airport: int)
signal bounced
signal crashed(at: Vector2, why: StringName)
signal respawned
signal bob_taken(at: Vector2, chain: int)
signal near_miss(at: Vector2, points: int)
signal low_pass(airport: int, points: int)
signal fire_started(why: StringName)
signal fire_out(points: int)
signal problem(kind: StringName)
signal gear_freed(points: int)
signal fuel_out
signal traffic(jet: Jet, climb: bool)
signal radio(key: String, args: Array)
signal lightning(storm: Storm, at_him: bool)
signal aimed(s: Shooter)  ## a villager below raises its weapon at him
signal shot_fired(s: Shooter)
signal shot_hit(at: Vector2)
signal dodged(at: Vector2, points: int)  ## a villager's ball whistled past him
signal go_around
signal won
signal died

enum State { READY, RUNNING, WON, DEAD }
enum Mode { ROLL, FLY, CHUTE }

const TICK := 1.0 / 60.0
const CRUISE := 560.0  ## units/s, level
const GLIDE_SPEED := 470.0  ## ... with the engine out
const PITCH_UP := 0.42  ## the nose's angle held (radians, up)
const PITCH_DOWN := -0.3  ## ... and let go
const PITCH_EASE := 6.0  ## 1/s
const PITCH_RATE := 1.6  ## rad/s at most
const GLIDE := 0.2  ## the glide path's slope to a runway (letting go nearly holds it)
const CEILING := 1300.0  ## above the land under him he climbs no higher
const WHEELS := 62.0  ## his wheels under his middle, gear down ...
const BELLY := 40.0  ## ... and his belly, gear up
const LEN := 260.0  ## the racer, nose to tail
const GRADES := [[&"butter", 50.0, 100], [&"smooth", 100.0, 60], [&"firm", 175.0, 30], [&"hard", 250.0, 10]]
const MARKS := Vector2(100.0, 900.0)  ## past the runway's start: its touchdown marks (+MARKS_PAY)
const MARKS_PAY := 25
const MULT_MAX := 5
const BOB_PAY := 10
const NEAR_MISS := 300.0
## (polish round 60) the radar's traffic line on the radio again only after this long: every jet said it over its own red
## TRAFFIC banner, the same words twice, five lines in fifteen seconds, and the radio's news (the next stop, a leak)
## drowned in it. The banner warns of every jet; the radio says it the first time and after a quiet spell.
## While its line still shows (the HUD keeps a radio line 5.5 s), a jet the other way gets its own line at once: the
## radio never says "Descend!" under a CLIMB banner.
const TRAFFIC_QUIET := 40.0
const TRAFFIC_SHOWN := 6.0
const NEAR_PAY := 40
const LOW_PASS := 180.0
const LOW_PAY := 50
const FIRE_TIME := 8.0  ## a fire not blown out by then: the engine explodes
const DOUSE := 1.3  ## seconds of diving (nose down, let go) that blow it out
const FIRE_PAY := 30
const GEAR_TAPS := 5
const GEAR_PAY := 30
const FUEL_BURN := 2.2  ## per second level (out of 100)
const LEAK := 2.6  ## ... times this with a leak
const REFUEL := 24.0  ## per second rolling on a runway
const STOP_BEFORE := 520.0  ## after a landing he stops this far before the runway's end
const LIFT_OFF := 330.0  ## the take-off run's speed at which he leaves the runway
const TAKEOFF_AFTER := 0.45  ## seconds on the runway before a press takes off
const CLIMB_OUT := 0.9  ## seconds he climbs whatever after taking off
const CHUTE_TIME := 2.8
const AROUND_PAST := 1400.0  ## home missed: this far past its runway he is brought round again
const PLANES := 3
const JET_SPEED := 820.0
const JET_LEAD := 4200.0  ## units ahead of him a jet shows (off the screen's right edge)
const CARGO_SPEED := 240.0
const BIRD_DRIFT := 50.0
const FLEE_SPEED := 460.0  ## a frightened vulture's speed away from him
const CHARGE := 0.9  ## seconds inside a storm's dark body before a bolt finds him
const SHOT_RANGE := 1000.0  ## a villager's reach: from its weapon's tip to him, him above it
const AIM_RANGE := 1400.0  ## he comes this near: it raises its weapon
const AIM_TIME := 0.85  ## it aims this long ("!") before it fires
const RELOAD := 1.8
const SHOT_SPEED := 760.0  ## a ball (slow enough to see coming and dodge); a stone flies slower and falls
const STONE_SPEED := 640.0
const STONE_FALL := 500.0
const SHOT_R := 12.0
const SHOT_LIFE := 2.0
const HULL := 3  ## the villagers' hits the racer takes: the last blows it up
const HIT_SAFE := 0.8  ## seconds after a hit no other one counts (a shotgun's three balls are one hit)
const DODGE_PAY := 20  ## a ball whistling past him (within DODGE units)
const DODGE := 90.0
const FOLK_K := 0.64  ## the villagers' pictures, px to units (about 190 tall)
## Each one's weapon's tip from its feet, aiming up to the left (folk.json's muzzle, by FOLK_K).
const MUZZLE := {&"elder": Vector2(-74, -196), &"hunter": Vector2(-63, -190), &"woman": Vector2(-76, -192), &"granny": Vector2(-60, -183)}

class Airport:
	var x0 := 0.0
	var x1 := 0.0
	var y := 0.0
	var kind := &""
	var name := ""
	var grade := &""  ## its landing's grade this run ("" none yet)
	var points := 0
	var marks := false
	var passed := false
	var low := INF  ## his lowest over it, gear up or not, while not landing

class Jet:
	var kind := &"fighter"  ## fighter, delta, cargo, heli
	var at := Vector2.ZERO
	var meet := Vector2.ZERO  ## where the level put it (it shows when he nears)
	var vel := Vector2.ZERO
	var on := false
	var done := false
	var hit := false
	var near := INF  ## the closest it came to him
	var told := false
	var climb := true  ## the radar's advice
	var phase := 0.0

class Bird:
	var at := Vector2.ZERO
	var home := Vector2.ZERO
	var phase := 0.0
	var alive := true
	var flee := -1.0  ## seconds since it took fright (a strike, a bolt): off, away from him, harmless
	var away := Vector2.ZERO  ## where it flees, as seen from him
	var struck := -10.0  ## when he struck it (its feathers burst)

class Shooter:
	var kind := &"elder"  ## elder (his moukhala), hunter (a shotgun: three balls at once), woman (a rifle), granny (a slingshot: a stone)
	var at := Vector2.ZERO  ## its feet on the land
	var face := -1.0  ## -1 facing left, 1 right (toward him)
	var aim := 0.0  ## counting down while it aims
	var cool := 0.0  ## reloading
	var fired := -10.0  ## when it last fired
	var dir := Vector2(-0.7, -0.7)  ## where its weapon points

	## Its weapon's tip.
	func muzzle() -> Vector2:
		var m: Vector2 = FlightWorld.MUZZLE[kind]
		return at + Vector2(m.x * -face, m.y)

class Shot:
	var at := Vector2.ZERO
	var vel := Vector2.ZERO
	var stone := false
	var age := 0.0
	var near := INF  ## the closest it came to him (beyond touching)
	var pays := false  ## (one of a shotgun's three)

class Storm:
	var at := Vector2.ZERO  ## its dark body's middle
	var w := 1400.0
	var bolt_x := 0.0  ## where the last bolt fell
	var bolt_t := 0.0  ## counting down to its next bolt (somewhere in it: for the look)
	var flash := 0.0  ## the last bolt's age
	var charge := 0.0  ## his time inside its body: at CHARGE a bolt finds him

	## Its dark body (lightning) and the air round and under it (turbulence).
	func body_has(p: Vector2) -> bool:
		return absf(p.x - at.x) < w * 0.42 and absf(p.y - at.y) < 260.0

	func rough_has(p: Vector2) -> bool:
		return absf(p.x - at.x) < w * 0.45 and p.y > at.y - 380.0 and p.y < at.y + 560.0

var state := State.READY
var mode := Mode.ROLL
var time := 0.0
var pos := Vector2.ZERO
var prev_pos := Vector2.ZERO
var pitch := 0.0
var prev_pitch := 0.0
var speed := 0.0
var vel := Vector2.ZERO
var hold := false
var _press_at := -10.0
var departing := true  ## rolling to take off (the start, after a respawn) rather than after a landing
var roll_time := 0.0
var launching := false  ## on the take-off run
var climb_out := 0.0
var gust := 0.0
var fuel := 100.0
var engine_out := false
var leak := false
var fire := 0.0
var douse := 0.0
var gear_down := true
var gear_stuck := false
var gear_taps := 0
var planes := PLANES
var score := 0
var mult := 1
var bobs_got := 0
var _chain := 0
var _chain_at := -10.0
var near_misses := 0
var _traffic_said := -1000.0  ## when the radio last said the traffic line
var _traffic_climb := true  ## and which way it said
var crashes := 0
var landed_at := 0  ## the airport he last landed at (where he flies again from)
var rolling_on := 0  ## the airport whose runway he rolls on
var pull_up := false  ## the land ahead, his path into it
var chute := Vector2.ZERO
var prev_chute := Vector2.ZERO
var chute_vel := Vector2.ZERO
var chute_time := 0.0
var wreck := Vector2.ZERO  ## where the racer last came down
var wreck_time := -10.0

var airports: Array[Airport] = []
var ground := PackedFloat32Array()
var ground_x0 := 0.0
var ground_step := 100.0
var masts: Array = []  # [x, height, ground]
var jets: Array[Jet] = []
var birds: Array[Bird] = []
var storms: Array[Storm] = []
var shooters: Array[Shooter] = []
var shots: Array[Shot] = []
var volleys := 0  ## the villagers' shots this run, the ones that hit him, the ones he dodged
var hits := 0
var dodges := 0
var _folk_told := false
var hull := HULL
var _hit_until := -10.0
var bobs := PackedVector2Array()
var bob_taken_at := PackedFloat32Array()  ## when each was taken (-1 not)
var events: Array = []  # [x, kind, done]
var props: Array = []
var wrecks: Array = []
var star_scores := [500, 1100, 1700]
var end_x := 0.0
var _rng := RandomNumberGenerator.new()


static func load_level(path: String) -> FlightWorld:
	var w := FlightWorld.new()
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	w._build(d)
	return w


func _build(d: Dictionary) -> void:
	_rng.seed = 4
	for a: Dictionary in d.airports:
		var ap := Airport.new()
		ap.x0 = a.x0
		ap.x1 = a.x1
		ap.y = a.y
		ap.kind = StringName(a.kind)
		ap.name = a.name
		airports.append(ap)
	ground_step = d.step
	var g: Array = d.ground
	ground_x0 = g[0][0]
	for p: Array in g:
		ground.append(p[1])
	masts = d.masts
	for j: Array in d.jets:
		_jet(StringName(j[2]), Vector2(j[0], j[1]))
		if j[3]:
			_jet(StringName(j[2]), Vector2(j[0] + 420.0, j[1] + 210.0))
	for c: Array in d.cargo:
		_jet(&"cargo", Vector2(c[0], c[1]))
	for h: Array in d.helis:
		var heli := _jet(&"heli", Vector2(h[0], h[1]))
		heli.at = heli.meet
	for f: Array in d.flocks:
		for k in int(f[2]):
			var b := Bird.new()
			b.home = Vector2(f[0] + k * 150.0, f[1] + (k % 2) * 110.0 - 50.0 + _rng.randf_range(-30.0, 30.0))
			b.at = b.home
			b.phase = _rng.randf() * TAU
			birds.append(b)
	for s: Array in d.storms:
		var st := Storm.new()
		st.at = Vector2(s[0], s[1])
		st.w = s[2]
		st.bolt_t = 1.5 + _rng.randf() * 1.5
		storms.append(st)
	for f: Array in d.get("folk", []):
		var sh := Shooter.new()
		sh.kind = StringName(f[1])
		sh.at = Vector2(f[0], ground_y(f[0]))
		shooters.append(sh)
	for b: Array in d.bobs:
		bobs.append(Vector2(b[0], b[1]))
		bob_taken_at.append(-1.0)
	for e: Array in d.events:
		events.append([float(e[0]), StringName(e[1]), false])
	props = d.props
	wrecks = d.wrecks
	star_scores = d.stars
	end_x = d.end
	_place_on(0, true)


func _jet(kind: StringName, meet: Vector2) -> Jet:
	var j := Jet.new()
	j.kind = kind
	j.meet = meet
	j.phase = _rng.randf() * TAU
	jets.append(j)
	return j


# --- the land --------------------------------------------------------------------------------------------------------

## The land's top at x (y down).
func ground_y(x: float) -> float:
	var f := (x - ground_x0) / ground_step
	var i := clampi(int(floor(f)), 0, ground.size() - 2)
	return lerpf(ground[i], ground[i + 1], clampf(f - i, 0.0, 1.0))


## The airport whose runway is under x, or -1.
func airport_at(x: float) -> int:
	for i in airports.size():
		if x >= airports[i].x0 and x <= airports[i].x1:
			return i
	return -1


## The next airport ahead of him (its runway's end not passed), or -1. In the air, never the one he last landed at:
## he lifts off over its runway, its end still ahead (polish round 59: the tower said "Next stop:" the airport he was
## leaving, and the HUD named it till he passed its end).
func next_airport() -> int:
	for i in airports.size():
		if airports[i].x1 > pos.x + 1.0 and i > 0 and not (i == landed_at and in_air()):
			return i
	return -1


func home() -> Airport:
	return airports[airports.size() - 1]


## How far he has come, from the start's strip to home's runway (0..1).
func progress() -> float:
	var a := airports[0].x1
	return clampf((pos.x - a) / (home().x0 - a), 0.0, 1.0)


func stars() -> int:
	if state != State.WON:
		return 0
	var n := 1
	for k in range(1, 3):
		if score >= int(star_scores[k]):
			n += 1
	return n


func landings() -> int:
	var n := 0
	for a in airports:
		if a.grade != &"":
			n += 1
	return n


func in_air() -> bool:
	return mode == Mode.FLY


# --- the controls ----------------------------------------------------------------------------------------------------

func press() -> void:
	if state != State.RUNNING:
		return
	hold = true
	_press_at = time


func release() -> void:
	if not hold:
		return
	hold = false
	if time - _press_at < 0.3 and gear_stuck:  # a tap: it shakes the stuck gear
		gear_taps += 1
		if gear_taps >= GEAR_TAPS:
			gear_stuck = false
			gear_taps = 0
			score += GEAR_PAY
			gear_freed.emit(GEAR_PAY)


func set_hold(on: bool) -> void:
	if on and not hold:
		press()
	elif not on and hold:
		release()


func start() -> void:
	if state != State.READY:
		return
	state = State.RUNNING
	radio.emit("W4_RADIO_START", [])


# --- the clock -------------------------------------------------------------------------------------------------------

func step() -> void:
	if state != State.RUNNING:
		return
	time += TICK
	prev_pos = pos
	prev_pitch = pitch
	prev_chute = chute
	match mode:
		Mode.FLY:
			_fly()
		Mode.ROLL:
			_roll()
		Mode.CHUTE:
			_chute()
	_others()


func _fly() -> void:
	var g := ground_y(pos.x)
	var alt := g - pos.y
	var want := PITCH_UP if hold else PITCH_DOWN
	if engine_out:
		want = 0.06 if hold else -0.2
	if climb_out > 0.0:
		climb_out -= TICK
		want = PITCH_UP
	if alt > CEILING:
		want = minf(want, -0.04)
	pitch += clampf((want - pitch) * PITCH_EASE * TICK, -PITCH_RATE * TICK, PITCH_RATE * TICK)
	var cruise := GLIDE_SPEED if engine_out else CRUISE
	speed = move_toward(speed, cruise * (1.0 - 0.3 * sin(pitch)), 280.0 * TICK)
	# a storm's turbulence: gusts up and down
	var shake := 0.0
	for s in storms:
		if s.rough_has(pos):
			shake = 1.0
	var want_gust := shake * (sin(time * 2.3) * 150.0 + sin(time * 5.7 + 1.0) * 90.0)
	gust = lerpf(gust, want_gust, 1.0 - exp(-TICK * 4.0))
	vel = Vector2(cos(pitch), -sin(pitch)) * speed + Vector2(0.0, gust + (62.0 if engine_out else 0.0))
	pos += vel * TICK
	_burn()
	_fire()
	if mode != Mode.FLY:
		return
	_gear()
	_bobs()
	_passes()
	# the land ahead: his path into it
	pull_up = false
	if airport_at(pos.x + vel.x * 1.2) < 0 and airport_at(pos.x) < 0:
		for k in range(1, 7):
			var t := k * 0.2
			var p := pos + vel * t
			if p.y + BELLY > ground_y(p.x) - 30.0:
				pull_up = true
				break
	# touching down, or the land
	var bottom := pos.y + (WHEELS if gear_down else BELLY)
	var ap := airport_at(pos.x)
	if bottom >= g:
		if ap >= 0:
			_touch(ap)
		else:
			_crash(&"ground")
		return
	for p: Vector2 in [_point(Vector2(118.0, 14.0)), _point(Vector2(-118.0, 4.0))]:  # nose and tail
		if p.y >= ground_y(p.x) and airport_at(p.x) < 0:
			_crash(&"ground")
			return
	for m: Array in masts:
		if absf(pos.x - float(m[0])) < 140.0:
			var top := float(m[2]) - float(m[1])
			for p in hit_points():
				if absf(p.x - float(m[0])) < 34.0 + 12.0 and p.y > top - 30.0:
					_crash(&"mast")
					return


func _point(local: Vector2) -> Vector2:
	return pos + local.rotated(-pitch)


## His body's three circles (nose, middle, tail), radius HIT_R.
const HIT_R := 34.0
func hit_points() -> Array[Vector2]:
	return [_point(Vector2(96.0, 8.0)), _point(Vector2(0.0, 6.0)), _point(Vector2(-100.0, -4.0))]


func _burn() -> void:
	if engine_out:
		return
	var rate := FUEL_BURN * (1.45 if hold else 0.7)
	if leak:
		rate *= LEAK
	fuel -= rate * TICK
	if fuel <= 0.0:
		fuel = 0.0
		engine_out = true
		fuel_out.emit()
		radio.emit("W4_RADIO_NOFUEL", [])


func _fire() -> void:
	if fire <= 0.0:
		return
	fire -= TICK
	if pitch < -0.12 and not hold:
		douse += TICK
		if douse >= DOUSE:
			fire = 0.0
			douse = 0.0
			score += FIRE_PAY
			fire_out.emit(FIRE_PAY)
			return
	if fire <= 0.0:
		_crash(&"fire")


func _gear() -> void:
	var i := next_airport()
	var near := i >= 0 and airports[i].x0 - pos.x < 2600.0 and pos.x < airports[i].x1
	if near and not gear_down and not gear_stuck:
		gear_down = true
		gear_moved.emit(true)
	elif not near and gear_down and ground_y(pos.x) - pos.y > 160.0 and climb_out <= 0.0:
		gear_down = false
		gear_moved.emit(false)


func _bobs() -> void:
	for k in bobs.size():
		if bob_taken_at[k] >= 0.0:
			continue
		var b := bobs[k]
		if absf(b.x - pos.x) > 160.0:
			continue
		var hit := false
		for p in hit_points():
			if p.distance_to(b) < 82.0:
				hit = true
		if hit:
			bob_taken_at[k] = time
			_chain = _chain + 1 if time - _chain_at < 0.9 else 1
			_chain_at = time
			bobs_got += 1
			score += BOB_PAY
			bob_taken.emit(b, _chain)


## Runways flown past: a low pass pays (not on the way to landing there).
func _passes() -> void:
	var ap := airport_at(pos.x)
	if ap > 0:
		var a := airports[ap]
		a.low = minf(a.low, a.y - pos.y)
	for i in range(1, airports.size()):
		var a := airports[i]
		if a.passed or pos.x <= a.x1:
			continue
		a.passed = true
		if a.grade == &"" and a.low < LOW_PASS:
			score += LOW_PAY
			low_pass.emit(i, LOW_PAY)


func _touch(i: int) -> void:
	var a := airports[i]
	var sink := vel.y
	if sink >= float(GRADES[3][1]):
		_crash(&"hard")
		return
	pos.y = a.y - (WHEELS if gear_down else BELLY)
	var grade := &"hard"
	if not gear_down:
		grade = &"belly"
	else:
		for g: Array in GRADES:
			if sink < float(g[1]):
				grade = g[0]
				break
	if a.grade == &"":
		var points := 0
		if grade != &"belly":
			for g: Array in GRADES:
				if g[0] == grade:
					points = int(g[2])
			a.marks = pos.x - a.x0 >= MARKS.x and pos.x - a.x0 <= MARKS.y
			if a.marks:
				points += MARKS_PAY
		points *= mult
		if grade in [&"butter", &"smooth"]:
			mult = mini(mult + 1, MULT_MAX)
		elif grade in [&"hard", &"belly"]:
			mult = 1
		a.grade = grade
		a.points = points
		score += points
		touched.emit(grade, points, i)
	if grade == &"hard":
		vel.y = -sink * 0.45
		pos.y -= 4.0
		pitch = 0.08
		bounced.emit()
		return
	mode = Mode.ROLL
	departing = false
	launching = false
	rolling_on = i
	landed_at = i
	roll_time = 0.0
	climb_out = 0.0
	fire = 0.0
	hull = HULL
	leak = false
	engine_out = false
	gust = 0.0
	vel.y = 0.0
	if i == airports.size() - 1:
		radio.emit("W4_RADIO_HOME", [])
	else:
		radio.emit("W4_RADIO_LANDED", [a.name])


## On a runway: after a landing he brakes to a stop STOP_BEFORE its end, refuelling all along (the fuel truck comes
## to him); a fresh press (not one held from before the wheels touched) sends him down it to take off (one tap is
## enough: the take-off run goes on). On home's runway he stops: the run is won.
func _roll() -> void:
	var a := airports[rolling_on]
	roll_time += TICK
	pitch = move_toward(pitch, 0.0, 1.5 * TICK)
	var is_home := rolling_on == airports.size() - 1 and not departing
	var fresh := _press_at >= time - roll_time - TICK * 0.5
	if not launching and not is_home and hold and fresh and (departing or roll_time > TAKEOFF_AFTER):
		launching = true
	if launching:
		speed = move_toward(speed, 470.0, 420.0 * TICK)
	else:
		var room := maxf(a.x1 - STOP_BEFORE - pos.x, 1.0)
		speed = move_toward(speed, 0.0, maxf(300.0, speed * speed / (2.0 * room)) * TICK)
	vel = Vector2(speed, 0.0)
	pos.x += speed * TICK
	pos.y = a.y - (WHEELS if gear_down else BELLY)
	if is_home:
		if speed <= 1.0:
			_win()
		return
	fuel = minf(100.0, fuel + REFUEL * TICK)
	if launching and (speed >= LIFT_OFF or pos.x > a.x1 - 80.0):
		mode = Mode.FLY
		launching = false
		climb_out = CLIMB_OUT
		pos.y -= 2.0
		took_off.emit()
		var n := next_airport()
		if n >= 0:
			radio.emit("W4_RADIO_TAKEOFF", [airports[n].name])


func _chute() -> void:
	chute_time += TICK
	if chute_time < 0.4:
		chute_vel.y += 900.0 * TICK
	else:
		chute_vel.y = move_toward(chute_vel.y, 95.0, 700.0 * TICK)
		chute_vel.x = move_toward(chute_vel.x, 70.0, 300.0 * TICK)
	chute += chute_vel * TICK
	chute.y = minf(chute.y, ground_y(chute.x) - 40.0)
	pos = chute
	if chute_time >= CHUTE_TIME:
		if planes <= 0:
			state = State.DEAD
			died.emit()
		else:
			_place_on(landed_at, false)
			respawned.emit()
			radio.emit("W4_RADIO_AGAIN", [airports[landed_at].name])


func _crash(why: StringName) -> void:
	if mode == Mode.CHUTE:
		return
	crashes += 1
	planes -= 1
	mult = 1
	wreck = Vector2(pos.x, ground_y(pos.x))
	wreck_time = time
	mode = Mode.CHUTE
	chute = pos
	prev_chute = pos
	chute_vel = Vector2(160.0, -560.0)
	chute_time = 0.0
	fire = 0.0
	crashed.emit(pos, why)
	radio.emit("W4_RADIO_MAYDAY", [])


func _win() -> void:
	state = State.WON
	speed = 0.0
	won.emit()


## On airport i's runway at its start, ready to roll and take off.
func _place_on(i: int, first: bool) -> void:
	var a := airports[i]
	mode = Mode.ROLL
	departing = true
	launching = false
	rolling_on = i
	roll_time = 0.0
	speed = 0.0
	pitch = 0.0
	gear_down = true
	gear_stuck = false
	gear_taps = 0
	fuel = 100.0
	fire = 0.0
	douse = 0.0
	hull = HULL
	leak = false
	engine_out = false
	gust = 0.0
	climb_out = 0.0
	hold = false
	pos = Vector2(a.x0 + (420.0 if first else 300.0), a.y - WHEELS)
	prev_pos = pos
	prev_pitch = pitch
	vel = Vector2.ZERO
	for e: Array in events:  # what lies ahead happens again
		if float(e[0]) > pos.x:
			e[2] = false
	for j in jets:
		if j.meet.x > pos.x + 600.0 and j.kind != &"heli":
			j.on = false
			j.done = false
			j.hit = false
			j.told = false
			j.near = INF
	for k in range(i + 1, airports.size()):
		airports[k].passed = false
		airports[k].low = INF
	shots.clear()
	for s in shooters:
		s.aim = 0.0
		s.cool = 0.0


# --- the others: jets, birds, storms, events -------------------------------------------------------------------------

## A strike or a bolt: the vultures round him take fright and scatter away from him, rising if they can, harmless (the
## polish pass, round 39: a strike's fire sent him diving into the rest of its flock, a second strike every run).
func _scatter() -> void:
	for b in birds:
		if b.alive and b.flee < 0.0 and b.at.x > pos.x - 400.0 and b.at.x < pos.x + 2000.0:
			var rel := b.at - pos
			b.flee = 0.0
			b.away = rel.normalized() if rel.length() > 1.0 else Vector2.UP
			var up := (b.away + Vector2(0.25, -0.9)).normalized()
			if up.dot(rel) > 0.0:
				b.away = up

func _others() -> void:
	var flying := mode == Mode.FLY
	for e: Array in events:
		if not e[2] and pos.x >= float(e[0]) and flying:
			e[2] = true
			match e[1]:
				&"leak":
					leak = true
				&"gear":
					gear_stuck = true
					gear_taps = 0
					if gear_down:
						gear_down = false
						gear_moved.emit(false)
				&"engine":
					engine_out = true
			problem.emit(e[1])
			radio.emit("W4_RADIO_" + String(e[1]).to_upper(), [airports[maxi(next_airport(), 0)].name])
	for j in jets:
		_jet_step(j, flying)
	for b in birds:
		if not b.alive:
			continue
		if b.flee >= 0.0:  # took fright: away from him (as seen from him, so never across him), harmless
			b.flee += TICK
			b.phase += TICK * 2.0
			b.at += (vel + b.away * FLEE_SPEED * (0.7 + b.flee * 0.9)) * TICK  # (quicker and quicker: out of the frame)
			b.at.y = minf(b.at.y, ground_y(b.at.x) - 70.0)  # (skimming the land, never into it)
			if b.flee > 4.0:
				b.alive = false
			continue
		b.phase += TICK
		if b.home.x - pos.x < 3200.0:
			b.home.x -= BIRD_DRIFT * TICK
		b.at = b.home + Vector2(cos(b.phase * 0.9) * 40.0, sin(b.phase * 1.3) * 28.0)
		if flying and absf(b.at.x - pos.x) < 160.0:
			for p in hit_points():
				if p.distance_to(b.at) < HIT_R + 30.0:
					b.alive = false
					b.struck = time
					_scatter()
					if fire > 0.0:  # burning already: it burns faster
						fire = minf(fire, 2.5)
						fire_started.emit(&"bird")
					else:
						fire = FIRE_TIME
						douse = 0.0
						fire_started.emit(&"bird")
						radio.emit("W4_RADIO_FIRE", [])
					break
	_folk(flying)
	for s in storms:
		s.flash += TICK
		if absf(s.at.x - pos.x) > 3000.0:
			continue
		s.bolt_t -= TICK
		if s.bolt_t <= 0.0:  # a bolt somewhere under it (the look)
			s.bolt_t = 1.4 + _rng.randf() * 1.6
			s.flash = 0.0
			s.bolt_x = s.at.x + _rng.randf_range(-0.36, 0.36) * s.w
			lightning.emit(s, false)
		if flying and s.body_has(pos):
			s.charge += TICK
			if s.charge >= CHARGE:  # inside its dark body too long: a bolt finds him
				s.charge = 0.0
				s.flash = 0.0
				s.bolt_x = pos.x
				lightning.emit(s, true)
				_scatter()
				if fire > 0.0:
					fire = minf(fire, 2.5)
					fire_started.emit(&"lightning")
				else:
					fire = FIRE_TIME
					douse = 0.0
					fire_started.emit(&"lightning")
					radio.emit("W4_RADIO_FIRE", [])
		else:
			s.charge = maxf(0.0, s.charge - TICK)
	# home missed: round again
	var h := home()
	if flying and h.grade == &"" and pos.x > h.x1 + AROUND_PAST:
		pos = Vector2(h.x0 - 5600.0, h.y - 950.0)
		prev_pos = pos
		pitch = 0.0
		prev_pitch = 0.0
		h.passed = false
		h.low = INF
		go_around.emit()
		radio.emit("W4_RADIO_AROUND", [])


## The villagers below: each one he flies within reach of aims ("!"), then fires where he will be; their shots fly.
func _folk(flying: bool) -> void:
	for s in shooters:
		s.cool = maxf(0.0, s.cool - TICK)
		if absf(s.at.x - pos.x) > 3000.0:
			s.aim = 0.0
			continue
		s.face = -1.0 if pos.x < s.at.x else 1.0
		var to := pos - s.muzzle()
		var ahead := pos.x < s.at.x + 200.0  # (never at his back: a shot from behind him can't be seen coming)
		var reach := flying and ahead and to.y < -60.0 and to.length() < SHOT_RANGE
		if s.aim > 0.0:
			s.dir = to.normalized()
			s.aim -= TICK
			if s.aim <= 0.0:
				s.aim = 0.0
				s.cool = RELOAD
				if reach:
					_shoot(s)
		elif flying and ahead and to.y < -60.0 and to.length() < AIM_RANGE and s.cool <= 0.0:
			s.aim = AIM_TIME
			s.dir = to.normalized()
			aimed.emit(s)
			if not _folk_told:
				_folk_told = true
				radio.emit("W4_RADIO_FOLK", [])
	for k in range(shots.size() - 1, -1, -1):
		var sh := shots[k]
		sh.age += TICK
		if sh.stone:
			sh.vel.y += STONE_FALL * TICK
		sh.at += sh.vel * TICK
		var d := INF
		for p in hit_points():
			d = minf(d, p.distance_to(sh.at) - HIT_R - SHOT_R)
		if flying and d < 0.0:
			shots.remove_at(k)
			_hit_by(sh)
			continue
		sh.near = minf(sh.near, d)
		if sh.pays and flying and sh.near < DODGE and d > sh.near + 80.0:  # it whistled past him
			sh.pays = false
			dodges += 1
			score += DODGE_PAY
			dodged.emit(sh.at, DODGE_PAY)
		if sh.age > SHOT_LIFE or sh.at.y > ground_y(sh.at.x):
			shots.remove_at(k)


func _shoot(s: Shooter) -> void:
	s.fired = time
	volleys += 1
	var m := s.muzzle()
	var stone := s.kind == &"granny"
	var spd := STONE_SPEED if stone else SHOT_SPEED
	var t := m.distance_to(pos) / spd  # where he will be when it gets there, flying straight on
	for k in 3:
		t = m.distance_to(pos + vel * t) / spd
	var aim_at := pos + vel * t
	if stone:  # (a stone, aimed over him for its fall)
		aim_at.y -= 0.5 * STONE_FALL * t * t
	var dir := (aim_at - m).normalized().rotated(_rng.randf_range(-0.035, 0.035))
	s.dir = dir
	for a: float in ([-0.07, 0.0, 0.07] if s.kind == &"hunter" else [0.0]):
		var sh := Shot.new()
		sh.at = m
		sh.vel = dir.rotated(a) * spd
		sh.stone = stone
		sh.pays = a == 0.0
		shots.append(sh)
	shot_fired.emit(s)


## A shot in him: the racer holed (it smokes); the last one blows it up.
func _hit_by(sh: Shot) -> void:
	if time < _hit_until:
		return
	_hit_until = time + HIT_SAFE
	hits += 1
	hull -= 1
	shot_hit.emit(sh.at)
	if hull <= 0:
		_crash(&"shot")
	else:
		radio.emit("W4_RADIO_HIT" if hull == HULL - 1 else "W4_RADIO_HULL", [])


func _jet_step(j: Jet, flying: bool) -> void:
	if j.done:
		return
	j.phase += TICK
	match j.kind:
		&"heli":
			j.at = j.meet + Vector2(sin(j.phase * 0.7) * 60.0, sin(j.phase * 1.6) * 34.0)
			if pos.x > j.meet.x + 1800.0:
				j.on = false
			else:
				j.on = j.meet.x - pos.x < 3600.0
		&"cargo":
			if not j.on and pos.x >= j.meet.x - 2600.0 and flying:
				j.on = true
				j.at = Vector2(pos.x + 3800.0, j.meet.y)
				j.vel = Vector2(-CARGO_SPEED, 0.0)
				_tell(j)
		_:
			if not j.on and pos.x >= j.meet.x - JET_LEAD * CRUISE / (CRUISE + JET_SPEED) and flying:
				j.on = true
				j.at = Vector2(pos.x + JET_LEAD, j.meet.y)
				j.vel = Vector2(-JET_SPEED, 0.0)
				_tell(j)
	if not j.on:
		return
	if j.kind != &"heli":
		j.at += j.vel * TICK
		j.at.y = j.meet.y + sin(j.phase * 1.1) * 24.0
		if j.at.x < pos.x - 2600.0:
			j.on = false
			j.done = true
			return
	var d := INF
	var r := jet_radius(j.kind)
	for c in jet_circles(j):
		for p in hit_points():
			d = minf(d, p.distance_to(c) - r - HIT_R)
	j.near = minf(j.near, d)
	if flying and d < 0.0 and not j.hit:
		j.hit = true
		_crash(&"jet")
		return
	if j.kind in [&"fighter", &"delta"] and not j.hit and j.at.x < pos.x - 200.0 and not j.done and flying:
		if j.near < NEAR_MISS and j.told:
			j.told = false  # (paid once)
			near_misses += 1
			score += NEAR_PAY
			near_miss.emit(j.at, NEAR_PAY)


## The radar's warning: climb if he is above it (or the land is close under him), else descend.
func _tell(j: Jet) -> void:
	j.told = true
	var room := ground_y(pos.x) - pos.y
	j.climb = pos.y < j.meet.y - 10.0 or room < 420.0
	traffic.emit(j, j.climb)
	var since := time - _traffic_said
	if since >= TRAFFIC_QUIET or (since < TRAFFIC_SHOWN and j.climb != _traffic_climb):
		_traffic_said = time
		_traffic_climb = j.climb
		radio.emit("W4_RADIO_TRAFFIC_UP" if j.climb else "W4_RADIO_TRAFFIC_DOWN", [])


static func jet_radius(kind: StringName) -> float:
	match kind:
		&"cargo":
			return 62.0
		&"heli":
			return 48.0
	return 36.0


func jet_circles(j: Jet) -> Array[Vector2]:
	match j.kind:
		&"cargo":
			return [j.at + Vector2(-220.0, 0.0), j.at, j.at + Vector2(220.0, 0.0)]
		&"heli":
			return [j.at + Vector2(-80.0, 10.0), j.at + Vector2(80.0, 10.0)]
	return [j.at + Vector2(-120.0, 0.0), j.at, j.at + Vector2(120.0, 0.0)]


## Where he would meet the land letting go from here, or holding (the engine out: the glide's reach), x.
func reach(holding: bool) -> float:
	var p := pos
	var th := pitch
	var sp := speed
	for k in 600:
		var want := (0.06 if holding else -0.2) if engine_out else (PITCH_UP if holding else PITCH_DOWN)
		th += clampf((want - th) * PITCH_EASE * TICK * 4.0, -PITCH_RATE * TICK * 4.0, PITCH_RATE * TICK * 4.0)
		var v := Vector2(cos(th), -sin(th)) * sp + Vector2(0.0, 62.0 if engine_out else 0.0)
		p += v * TICK * 4.0
		if p.y + WHEELS >= ground_y(p.x):
			return p.x
	return p.x
