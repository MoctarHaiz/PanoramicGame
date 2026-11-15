class_name OrbitBot
extends RefCounted
## Plays world 3 (OrbitWorld) for the captures and the tests: it follows ROUTE, stone after stone, leaping when the
## path a leap would take ends on the next stone of it (as a player watching the gold path), and throws the chakram
## when a star-eater is on its stone (turning to face one coming up behind it). Its route weaves all four constellations. `miss`: a share of the good windows
## it lets go by (0: none), `late`: ticks it reacts late (a player's thumb), from its seed.

## home -> 1 -> 2 -> home (the first loop), 3 4 5 6 -> 3 (the second), on to 7, 8 9 10 -> 8 (the third), 10 11,
## 11 12 13 14 15 -> 11 (the fourth), 12 13, the Sun Gate
const ROUTE: Array[int] = [1, 2, 0, 3, 4, 5, 6, 3, 4, 5, 7, 8, 9, 10, 8, 10, 11, 12, 13, 14, 15, 11, 12, 13, 16]

var next := 0
var miss := 0.0
var late := 0
var _rng := RandomNumberGenerator.new()
var _wait := -1  # ticks left before it acts on a window it saw


func _init(seed_value := 1, miss_share := 0.0, late_ticks := 0) -> void:
	_rng.seed = seed_value
	miss = miss_share
	late = late_ticks


func target() -> int:
	return ROUTE[mini(next, ROUTE.size() - 1)]


func act(w: OrbitWorld, _screen: Object = null) -> void:
	if w.state != OrbitWorld.State.RUNNING:
		return
	if w.in_air():
		_wait = -1
		# a leap going nowhere: dive
		if w.void_time > 0.5:
			w.dive()
		return
	while next < ROUTE.size() and w.stone == ROUTE[next]:
		next += 1
	for b in w.beasts:
		if b.alive and b.stone == w.stone and not w.chakram_on:
			var ahead := wrapf(b.ang - w.ang, -PI, PI) * w.dir
			if ahead < 0.0 and -ahead * w.stones[w.stone].r < 300.0:
				w.turn(Vector2.ZERO)  # one coming up behind him: turn to face it (a swipe its way)
				ahead = -ahead
			if ahead > 0.0 and ahead * w.stones[w.stone].r < 380.0:
				w.throw()
	if _wait > 0:
		_wait -= 1
		if _wait == 0:
			w.leap()
			_wait = -1
		return
	var p := w.predict(w.ang)
	if p.end == &"stone" and int(p.stone) == target():
		if _rng.randf() < miss:
			_wait = -1
			return
		if late > 0:
			_wait = _rng.randi_range(0, late)
			if _wait == 0:
				w.leap()
				_wait = -1
			return
		w.leap()
