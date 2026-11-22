extends Node
## Frame pacing and picture stability, at the iPhone 16 Pro Max's size (2868 x 1320, its notch and home bar), at
## its 120 Hz with uneven frame times as a phone gives them (a seeded mix: mostly 8.3 ms, some 16.7 ms, a rare 25 or
## 33 ms), and at a steady 60 Hz. It plays real stretches of each world with the bots (the start card's push and
## reveal, the fights' push and the blow's punch, the hit-stops, a fall, the death's push, the arrival home's push;
## worlds 3 and 4 their start, their run and their end) and measures, frame by frame, in phone pixels:
## - the camera: its zoom (as the move of the screen's edge) and its place, the shake and the kick taken out;
## - what is drawn on screen: his anchor and his picture, the bandits, rings, spirits and the ghost (worlds 1, 2),
##   the star-eaters and the chakram (3), the plane, the jets, the shots and the vultures (4), and three points of the
##   ground (moved to new ones as they leave the screen);
## - for each: jitter (a frame's move unlike the frames' round it, then back: a pop, a step, a judder), back-steps
##   (a frame that moves the wrong way), stalls (a frame that doesn't move while it should) and leaps (twice the move);
## - the drawings chosen (a drawing shown for one frame between two of another: A-B-A), the draw order of the actors
##   (an order that flips and flips back), what is shown and hidden (shown, hidden one frame, shown);
## - the pictures themselves in short windows (rendered at the phone's size, compared on the GPU): pixels that change
##   and change back in one frame (flicker), by blocks of 15 x 15 px, with a strip of the worst three frames saved.
## Moments of a blow, a fall, a death, the arrival (hit-stops and the kick are designed) are measured apart.
## Deterministic for a seed: game time comes from the schedule (Engine.time_scale on --fixed-fps 120), the bots and
## the effects' randomness are seeded. Prints a table per world, saves JSON (and a few small PNG strips) in --out,
## exit code 1 if a check fails.
##
## Godot --path . --fixed-fps 120 --resolution 200x200 --always-on-top res://tests/pacing.tscn -- \
##     [--worlds=1,2,3,4] [--paces=mix,60] [--seed=1] [--segments=run,home,lazy] [--run-seconds=40]
##     [--pictures=on] [--trace=0] [--out=build/quality/pacing]
## --trace=1 saves the camera's inner values for every frame (worlds 1 and 2) in the JSON, for a diagnosis.

const Capture := preload("res://tests/capture.gd")
const DEVICE := "iphone17promax_2868x1320"
const BLOCK := 15  ## px a side of the blocks the picture comparison counts in
const FLICK_HI := 24.0 / 255.0  ## a pixel's luma jump that counts (both ways)
const FLICK_LO := 6.0 / 255.0  ## ... and back to within this of where it was
const JIT_MINOR := 1.0  ## px (a 120 Hz frame's move): a jitter worth counting
const JIT_SEEN := 3.0  ## ... and one that shows
const NOMINAL := 1.0 / 120.0
const BLOW_BEFORE := 2  ## frames before a blow and after its hold measured apart
const BLOW_AFTER := 6
const MOVE_AROUND := 2  ## frames round his own moves (jump, landing, hang) measured apart for his anchor
const SNAP_ZOOM := 0.03  ## a frame's zoom step (3%) that the next frame turns back (by 15% of it or more):
const SNAP_POS := 30.0  ## ... or its place's step (px): a snap, checked at every frame, blows and hit-stops included

signal sampled

var _a := {}
var _px := Vector2i(2868, 1320)
var _design := Vector2.ZERO
var _kpx := 1.0  # phone px per canvas unit
var _vp: SubViewport
var _host: Control
var _sched := RandomNumberGenerator.new()
var _pace := "mix"
var _dt_next := NOMINAL
var _out := "build/quality/pacing"
var _pictures := true
var _trace := false
var _all := []  # every segment's summary
var _fails := []

# --- the segment being recorded
var _seg := {}
var _game: Node
var _kind := 1  # 1, 2 (GameScreen), 3 (OrbitScreen), 4 (FlightScreen)
var _frame := -1
var _t := 0.0
var _tracks := {}  # name -> [frames PackedInt32Array, x PackedFloat32Array, y PackedFloat32Array]
var _throws := 0  # world 3: the chakram's throws so far (each its own track)
var _throw_age := 0.0  # ... the last throw's age last frame
var _times := PackedFloat64Array()
var _dts := PackedFloat32Array()
var _blow := PackedByteArray()  # per frame: 1 a blow / state change, 2 a hit-stop frame
var _move := PackedByteArray()  # per frame: his own move (jump, landing ...)
var _kinks := {}  # track name -> {frame: true} (its own leaps and landings)
var _anchors := []  # [name, local point] of the ground points followed
var _anchor_n := 0
var _last := {}  # online A-B-A: key -> [two frames ago, last frame]
var _aba := {"frame": [], "visible": [], "order": []}
var _order_changes := 0
var _stops := []  # hit-stops: [frame, seconds]
var _stop_start := -1
var _trace_rows := []
var _bandit_air := {}

# --- pictures
var _window := ""
var _window_left := 0
var _want_picture := -1
var _cmp_vp: SubViewport
var _cmp_mat: ShaderMaterial
var _ring: Array[ImageTexture] = []
var _ring_img: Array[Image] = []
var _ring_frames: Array[int] = []
var _windows := {}  # name -> {frames, spikes_sum, spikes_max, block_max, changed_sum, worst: [...], heat}


class Idle:  ## a player who never touches the screen
	func act(_w: Object, _s: Object = null) -> void:
		pass


func _ready() -> void:
	_a = _args()
	Save.persist = false
	Save.tutorial_seen = true
	Save.tutorial_learned |= Tutorial.MOON | Tutorial.GHOST_SEEN
	_out = _a.get("out", _out)
	_pictures = _a.get("pictures", "on") != "off"
	_trace = _a.get("trace", "0") != "0"
	_px = Capture.DEVICES[DEVICE].size
	var insets: Vector4 = Capture.DEVICES[DEVICE].insets
	_design = Vector2(640.0 * _px.x / _px.y, 640.0)
	_kpx = _px.y / 640.0
	Device.debug_insets = insets / _kpx
	Device.banner_height = 0.0
	process_priority = 1000000  # last: the frame's state as it will be drawn
	process_mode = Node.PROCESS_MODE_ALWAYS
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	get_tree().process_frame.connect(_on_frame_start)
	_vp = SubViewport.new()
	_vp.size = _px
	_vp.size_2d_override = Vector2i(_design.round())
	_vp.size_2d_override_stretch = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	_host = Control.new()
	_host.size = _design
	_vp.add_child(_host)
	_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _pictures:
		_make_comparator()
	for i in 3:
		await sampled
	Nav.custom_viewport = _vp
	Nav.attach(_host)
	Fx.warm_up(_host)
	var worlds: PackedStringArray = String(_a.get("worlds", "1,2,3,4")).split(",", false)
	var paces: PackedStringArray = String(_a.get("paces", "mix,60")).split(",", false)
	var t0 := Time.get_ticks_msec()
	for wn in worlds:
		await _play_world(int(wn), paces)
	Engine.time_scale = 1.0
	_report()
	print("pacing: %.0f s of wall time" % [(Time.get_ticks_msec() - t0) / 1000.0])
	get_tree().quit(1 if not _fails.is_empty() else 0)


func _process(_delta: float) -> void:
	if not _seg.is_empty() and is_instance_valid(_game):
		_sample()
	# the next frame's length (the engine reads the time scale as the frame starts)
	if _seg.is_empty():
		_dt_next = NOMINAL
	elif _pace == "60":
		_dt_next = 2.0 * NOMINAL
	elif _pace == "120":
		_dt_next = NOMINAL
	else:
		var r := _sched.randf()
		_dt_next = (4.0 * NOMINAL if _sched.randf() < 0.5 else 3.0 * NOMINAL) if r < 0.025 else (2.0 * NOMINAL if r < 0.14 else NOMINAL)
	Engine.time_scale = _dt_next / NOMINAL
	sampled.emit()


# ------------------------------------------------------------------ the worlds

func _play_world(n: int, paces: PackedStringArray) -> void:
	Worlds.current = n - 1
	Save.world = Worlds.current
	GameArt.switch_world()
	while not GameArt._pending.is_empty():
		GameArt.collect_preloaded()
		await sampled
	var replay: BotReplay = BotReplay.recorded(1) if n <= 2 else null
	var segs: PackedStringArray = String(_a.get("segments", "run,home,lazy")).split(",", false)
	var p := 0
	for pace in paces:
		p += 1
		for s in segs:
			if n > 2 and s == "home":
				continue
			_sched.seed = int(_a.get("seed", "1")) * 1000 + n * 100 + p * 10 + segs.find(s)
			seed(int(_a.get("seed", "1")) * 7919 + n * 31 + segs.find(s))  # (the effects' randomness)
			await _segment(n, pace, s, replay)


## Opens the screen on a world, plays the segment, closes it and summarises it.
func _segment(n: int, pace: String, name: String, replay: BotReplay) -> void:
	_kind = n
	var screen := &"game" if n <= 2 else (&"orbit" if n == 3 else &"flight")
	var data := {}
	if n <= 2:
		var w := World.new()
		if name == "home":  # the last seconds of the bot's run, from a copy of its world
			var end_tick := int(replay.result.get("ticks", 4000))
			replay.play(w, func(x: World) -> bool: return x.ticks >= end_tick - 12 * 40)
			w = BotReplay.snapshot(w)
		elif name == "lazy":  # a player who never touches: the falls cost lives, as in the game
			w.falls_cost_life = Config.value("rules", "falls_cost_life", false)
		data = {"world": w}
	Nav.go(screen, data)
	while Nav.is_busy() or Nav.current_name != screen:
		await sampled
	_game = Nav.current
	_begin(n, pace, name)
	var run_s := float(_a.get("run-seconds", "40"))
	if n <= 2:
		await _play_side(name, replay, run_s)
	else:
		await _play_other(name, run_s)
	_finish()
	_game = null


func _begin(n: int, pace: String, name: String) -> void:
	_pace = pace
	_seg = {"world": n, "pace": pace, "segment": name}
	_frame = -1
	_t = 0.0
	_tracks = {}
	_times = PackedFloat64Array()
	_dts = PackedFloat32Array()
	_blow = PackedByteArray()
	_move = PackedByteArray()
	_kinks = {}
	_anchors = []
	_last = {}
	_aba = {"frame": [], "visible": [], "order": []}
	_order_changes = 0
	_stops = []
	_stop_start = -1
	_trace_rows = []
	_windows = {}
	_window = ""
	_window_left = 0
	_bandit_air = {}
	_window_of = {}
	_want_picture = -1
	_shake_k = float(_game.get_script().get_script_constant_map().get("SHAKE", 22.0))
	var w: Object = _game.world
	var blow := func() -> void: _pending_blow = true
	var move := func() -> void: _pending_move = true
	var names_blow: Array = []
	var names_move: Array = []
	if n <= 2:
		names_blow = ["bandit_hit", "stomped", "hurt", "fell", "sprang", "died", "won", "bumped", "stung", "haunted", "ghost_pushed", "camp_lit"]
		names_move = ["jumped", "landed", "hung", "let_go", "stepped", "crouched", "sprung", "plunged", "leapt", "dove", "splashed"]
	elif n == 3:
		names_blow = ["beast_hit", "hurt", "lost", "respawned", "won", "died", "wove", "shrugged"]
		names_move = ["leapt", "landed", "dived", "thrown"]
	else:
		names_blow = ["crashed", "respawned", "won", "died", "touched", "bounced", "go_around", "lightning", "shot_hit"]
		names_move = ["took_off", "gear_moved"]
	var arity := {}
	for sig: Dictionary in w.get_signal_list():
		arity[sig.name] = (sig.args as Array).size()
	for s: String in names_blow:
		if arity.has(s):
			w.connect(s, blow.unbind(arity[s]) if arity[s] > 0 else blow)
	for s: String in names_move:
		if arity.has(s):
			w.connect(s, move.unbind(arity[s]) if arity[s] > 0 else move)


var _shake_k := 22.0  # GameScreen.SHAKE
var _pending_blow := false  # a signal of the world came during the game's frame: marks the frame being sampled
var _pending_move := false


## Worlds 1 and 2: the start card (its push held, then its reveal), the bot's run or its end, or a player who never
## touches (the fights' push, the blows, a fall, the death's push).
func _play_side(name: String, replay: BotReplay, run_s: float) -> void:
	var g: Node = _game
	if name == "home":
		g.autopilot = replay
		await _until(func() -> bool: return g.world.state == World.State.WON, 30.0)
		_open("home_push", 150)
		await _until(func() -> bool: return g.world.end_time > 3.2, 8.0)
		_open("home_settled", 90)
		await _until(func() -> bool: return g._results_shown or g.world.end_time > 5.5, 6.0)
		return
	# the start card: pushed in on him (START_HOLD), then drawn back (START_REVEAL); the first touch then (the still
	# window opens once the card has slid in)
	await _frames(72)
	_open("ready_still", 90)
	await _until(func() -> bool: return g._start_push <= 1.0, 6.0)
	await _frames(30)
	_open("start_leave", 60)
	g.autopilot = replay if name == "run" else Idle.new()
	if name == "run":
		var fought := false
		var mid := false
		while _t < run_s + 4.0 and g.world.state == World.State.RUNNING:
			await sampled
			if not fought and g._fight > 0.6 and _window.is_empty():
				fought = true
				_open("fight", 150)
			if not mid and _t > 21.0 and _window.is_empty():
				mid = true
				_open("run", 90)
		return
	# lazy: until the run is over, then its end (the death's push), until the panel
	await _until(func() -> bool: return g.world.state != World.State.RUNNING, 90.0)
	await _until(func() -> bool: return g.world.end_time > 0.6, 3.0)
	_open("death_push", 90)
	await _until(func() -> bool: return g.world.end_time > 1.6, 3.0)
	_open("death_settled", 40)
	await _until(func() -> bool: return g._results_shown or g.world.end_time > 2.4, 4.0)


## Worlds 3 and 4: the start card, then the bot's run (or nobody's), to its end.
func _play_other(name: String, run_s: float) -> void:
	var g: Node = _game
	await _frames(72)
	_open("ready_still", 90)
	await _frames(100)
	if name == "run":
		g.autopilot = OrbitBot.new(1) if _kind == 3 else FlightBot.new(1)
	else:
		g.autopilot = Idle.new()
		if _kind == 3:
			g._start()
		else:
			g._start()
	await _until(func() -> bool: return g.phase == &"play", 2.0)  # (the screen starts the bot's run in its next frame)
	var mid := false
	while _t < run_s + 2.0 and g.phase == &"play":
		await sampled
		if not mid and _t > 14.0 and _window.is_empty():
			mid = true
			_open("run", 90)
	if g.phase != &"play":
		await _frames(20)
		_open("end_settled", 60)
		await _frames(80)


func _until(done: Callable, seconds: float) -> void:
	var limit := _t + seconds
	while not done.call() and _t < limit:
		await sampled


func _frames(n: int) -> void:
	for i in n:
		await sampled


## A window of pictures: `frames` frames rendered at the phone's size and compared.
func _open(name: String, frames: int) -> void:
	if not _pictures:
		return
	_window = name
	_window_left = frames
	_ring_frames.clear()
	_ring_img.clear()


# ------------------------------------------------------------------ one frame

func _sample() -> void:
	_frame += 1
	var dt := get_process_delta_time()
	_t += dt
	_times.append(_t)
	_dts.append(dt)
	_blow.append(0)
	_move.append(0)
	if _pending_blow:
		_blow[_frame] = 1
		_pending_blow = false
	if _pending_move:
		_move[_frame] = 1
		_pending_move = false
	var g: Node = _game
	var stage: Node2D = g._stage
	# the camera without its shake and kick (designed: measured apart), as a correction of canvas points
	var pos := stage.position
	var s := stage.scale.x
	var held := false
	var c := g._clock as float
	if _kind <= 2:
		var shake: float = g._trauma * g._trauma * _shake_k * Prefs.shake()
		var z: float = 1.0 + 2.0 * shake / (World.VIEW_H * g._k)
		var at_final: Vector2 = pos - Vector2(sin(c * 53.0), cos(c * 47.0)) * shake - g._kick * g._k
		s = s / z
		pos = (at_final - g._clip.size / 2.0 * (1.0 - z)) / z
		held = g._freeze > 0.0
	else:
		pos -= Vector2(sin(c * 53.0), cos(c * 47.0)) * 18.0 * g._shake * g._shake * Prefs.shake()
	if held:
		_blow[_frame] = maxi(_blow[_frame], 2)
		if _stop_start < 0:
			_stop_start = _frame
	elif _stop_start >= 0:
		_stops.append([_stop_start, snappedf(_times[_frame - 1] - (_times[_stop_start - 1] if _stop_start > 0 else 0.0), 0.001)])
		_stop_start = -1
	var base: Transform2D = (stage.get_parent() as CanvasItem).get_global_transform_with_canvas()
	var t_final := Transform2D(0.0, stage.scale, 0.0, stage.position)
	var t_pre := Transform2D(0.0, Vector2(s, s), 0.0, pos)
	var fix := base * t_pre * t_final.affine_inverse() * base.affine_inverse()
	_add("cam_zoom", Vector2(log(s) * _px.x * 0.5, 0.0))
	_add("cam_pos", pos * _kpx)
	if _kind <= 2:
		_sample_side(g, fix)
	elif _kind == 3:
		_sample_orbit(g, fix)
	else:
		_sample_flight(g, fix)
	if _trace and _kind == 3:
		var pv: Dictionary = g.view._preview
		_trace_rows.append([snappedf(_t, 0.0001), snappedf(dt * 1000.0, 0.01), String(pv.get("end", "")), int(pv.get("stone", -1)),
				g.world.stone, int(g.world.in_air()), snappedf(g._zoom, 0.0001), snappedf(g._cam.x, 0.1), snappedf(g._cam.y, 0.1),
				snappedf(g.world.ang, 0.0001), snappedf(g.view.alpha, 0.001), snappedf(g.world.up.x, 0.0001), snappedf(g.world.up.y, 0.0001),
				snappedf(g.view.hero.rotation, 0.0001), snappedf(g.view.hero.position.x, 0.1), snappedf(g.view.hero.position.y, 0.1),
				snappedf(g._aim.x, 0.1), snappedf(g._aim.y, 0.1)])
	if _trace and _kind <= 2:
		_trace_rows.append([snappedf(_t, 0.0001), snappedf(dt * 1000.0, 0.01), snappedf(g._zoom, 0.00001), snappedf(g._push, 0.00001),
				snappedf(g._start_push, 0.00001), snappedf(g._fight, 0.00001), snappedf(g._fight_room, 0.00001), snappedf(g._fight_cap, 0.00001),
				snappedf(g._punch_time, 0.0001), snappedf(g._support, 0.01), snappedf(g.view.hero_back_edge(), 0.01), snappedf(g._fight_x, 0.01),
				snappedf(g._fight_far, 0.01), snappedf(g._need.position.y, 0.01), snappedf(g._need.end.y, 0.01), snappedf(g._high, 0.0001),
				snappedf(s, 0.00001), snappedf(pos.x, 0.01), snappedf(pos.y, 0.01), snappedf(g.world.alpha, 0.001), g.world.ticks, _blow[_frame],
				snappedf(g.world.camera_must_see().position.y, 0.01), snappedf(g.world.camera_must_see().end.y, 0.01),
				snappedf(g.world.y, 0.01), snappedf(g.world.vy, 0.01), int(g.world.jumping), int(g.world.on_ground),
				int(g.world.vine_catchable()), _move[_frame], snappedf(g.get("_fight_feet") if g.get("_fight_feet") != null else 0.0, 0.01),
				snappedf(g.get("_punch_room") if g.get("_punch_room") != null else 0.0, 0.0001)])
	# a picture of this frame, compared at the start of the next (when it has been drawn)
	if not _window.is_empty() and _window_left > 0:
		_window_left -= 1
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		_want_picture = _frame
		_window_of[_frame] = _window
		if _window_left == 0:
			_window = ""
	else:
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _add(name: String, p: Vector2) -> void:
	var tr: Array = _tracks.get(name, [])
	if tr.is_empty():
		tr = [[], [], []]  # (plain arrays: a packed array held in an array is a copy, appending to it is lost)
		_tracks[name] = tr
	(tr[0] as Array).append(_frame)
	(tr[1] as Array).append(p.x)
	(tr[2] as Array).append(p.y)


func _kink(name: String) -> void:
	var k: Dictionary = _kinks.get_or_add(name, {})
	k[_frame] = true


## A point of `node`'s space on the phone's screen (px), the camera's shake and kick taken out.
func _screen(fix: Transform2D, node: CanvasItem, local := Vector2.ZERO) -> Vector2:
	return (fix * (node.get_global_transform_with_canvas() * local)) * _kpx


## Three points fixed in `space` (the level's, or the world's) at a quarter, half and three quarters of the screen's
## width, each followed until it leaves the screen's middle 94%, then a new one.
func _ground(fix: Transform2D, space: CanvasItem, y_screen: float) -> void:
	var xf := space.get_global_transform_with_canvas()
	if _anchors.is_empty():
		for f: float in [0.25, 0.5, 0.75]:
			_anchors.append(_new_anchor(xf, f, y_screen))
	for i in _anchors.size():
		var a: Array = _anchors[i]
		var p := (fix * (xf * (a[1] as Vector2))) * _kpx
		if p.x < _px.x * 0.03 or p.x > _px.x * 0.97 or p.y < 0.0 or p.y > _px.y:
			a = _new_anchor(xf, [0.25, 0.5, 0.75][i], y_screen)
			_anchors[i] = a
			p = (fix * (xf * (a[1] as Vector2))) * _kpx
		_add(a[0], p)


func _new_anchor(xf: Transform2D, f: float, y_screen: float) -> Array:
	_anchor_n += 1
	return ["ground#%d" % _anchor_n, xf.affine_inverse() * Vector2(_design.x * f, y_screen)]


func _sample_side(g: Node, fix: Transform2D) -> void:
	var w: World = g.world
	var v: WorldView = g.view
	var actors: Node2D = v._actors
	_add("hero", _screen(fix, actors, w.draw_hero()))
	var hero: HeroView = v._hero
	_add("hero_pic", _screen(fix, hero))
	if _move[_frame] > 0:
		_kink("hero")
		_kink("hero_pic")
	_ground(fix, v._level_root, 560.0)
	# the bandits (their own leaps and landings are kinks of their path, not jitter)
	for b in w.bandits:
		var bv: BanditView = v._bandits.get(b.id)
		if bv == null or not is_instance_valid(bv) or not bv.is_inside_tree() or not bv.visible or bv.modulate.a < 0.5:
			continue
		var key := "bandit#%d" % b.id
		_add(key, _screen(fix, bv))
		var air := b.arc > 0 or b.leaping
		if air != _bandit_air.get(b.id, false) or b.landed_tick == w.ticks or b.stagger > 0 or not b.active or b.health <= 0:
			_kink(key)
		_bandit_air[b.id] = air
		_frame_choice(key, bv._frame)
	for id: int in v._rings:
		var rv: Node2D = v._rings[id]
		if is_instance_valid(rv) and rv.is_inside_tree() and rv.visible:
			_add("ring#%d" % id, _screen(fix, rv))
	if v._spirits:
		for id: int in v._spirits._nodes:
			var sn: Node2D = v._spirits._nodes[id]
			if is_instance_valid(sn) and sn.is_inside_tree() and sn.visible:
				_add("spirit#%d" % id, _screen(fix, sn))
	if v._ghost and v._ghost.visible and v._ghost._shown > 0.5:
		_add("ghost", _screen(fix, v._ghost._body))
	_frame_choice("hero", hash([hero._anim, hero._index]))
	if hero._anim == &"run":
		var last: Array = _last.get("hero_run", [-1, -1])
		var now := hero._index
		if last[1] >= 0 and posmod(last[1] - now, HeroView.RUN_FRAMES) in range(1, HeroView.RUN_FRAMES / 2):
			_aba["frame"].append(["hero run back-step %d->%d" % [last[1], now], _frame, snappedf(_t, 0.001)])
		_last["hero_run"] = [last[1], now]
	else:
		_last.erase("hero_run")
	_visibility(actors)
	_order(actors)


func _sample_orbit(g: Node, fix: Transform2D) -> void:
	var w: OrbitWorld = g.world
	var v: OrbitView = g.view
	_add("hero", _screen(fix, v.hero))
	if _move[_frame] > 0:
		_kink("hero")
	_ground(fix, v, 320.0)
	for i in v._beast_sprites.size():
		var sp: Sprite2D = v._beast_sprites[i]
		if sp.visible:
			_add("beast#%d" % i, _screen(fix, sp))
			_frame_choice("beast#%d" % i, int(sp.region_rect.position.x) * 4096 + int(sp.region_rect.position.y))
			if w.beasts[i].pounce:
				_kink("beast#%d" % i)
	if w.chakram_on and w.chakram_time < _throw_age:
		_throws += 1  # (thrown again while it skimmed the stone he left: a new one in his hand, not a jump)
	_throw_age = w.chakram_time
	if v._chakram.visible:
		_add("chakram#%d" % _throws, _screen(fix, v._chakram))
	_visibility(v)
	_order(v)


func _sample_flight(g: Node, fix: Transform2D) -> void:
	var w: FlightWorld = g.world
	var v: FlightView = g.view
	var air: Node2D = v._layers[&"air"][0]
	_add("plane", _screen(fix, air, v.plane_at()))
	if _move[_frame] > 0:
		_kink("plane")
	_ground(fix, air, 500.0)
	for i in w.jets.size():
		var j: FlightWorld.Jet = w.jets[i]
		if j.on and not j.done:
			_add("jet#%d" % i, _screen(fix, air, v.call(&"jet_at", j) if v.has_method(&"jet_at") else j.at))
	for sh in w.shots:
		_add("shot#%d" % sh.get_instance_id(), _screen(fix, air, v.call(&"shot_at", sh) if v.has_method(&"shot_at") else sh.at))
	for i in w.birds.size():
		var b: FlightWorld.Bird = w.birds[i]
		if b.alive:
			_add("bird#%d" % i, _screen(fix, air, v.call(&"bird_at", b) if v.has_method(&"bird_at") else b.at))
			if b.flee >= 0.0 and b.flee < 0.1:
				_kink("bird#%d" % i)


## A drawing shown one frame between two of another (A-B-A).
func _frame_choice(key: String, id: int) -> void:
	var last: Array = _last.get(key, [null, null])
	if last[0] != null and last[0] == id and last[1] != id:
		_aba["frame"].append([key, _frame - 1, snappedf(_times[_frame - 1], 0.001)])
	_last[key] = [last[1], id]


## Shown, hidden one frame, shown again (or the other way) under `root`.
func _visibility(root: Node) -> void:
	var seen := {}
	for n: Node in root.find_children("*", "CanvasItem", true, false):
		var ci := n as CanvasItem
		var on := ci.is_visible_in_tree() and ci.modulate.a > 0.1  # (fainter: not seen either way)
		var key := ci.get_instance_id()
		seen[key] = true
		var last: Array = _last.get(key, [null, null])
		if last[0] != null and last[0] == on and last[1] != on:
			_aba["visible"].append([str(root.get_path_to(ci)), ci.get_class(), _frame - 1, snappedf(_times[_frame - 1], 0.001),
					snappedf(ci.modulate.a, 0.001)])
		_last[key] = [last[1], on]


## The actors' draw order (children and z): an order that changes, and one that flips back the next frame.
func _order(root: Node) -> void:
	var ids := PackedInt64Array()
	for n: Node in root.get_children():
		var ci := n as CanvasItem
		if ci and ci.is_visible_in_tree():
			ids.append(ci.get_instance_id() * 64 + clampi(ci.z_index + 32, 0, 63))
	var sig := hash(ids)
	var last: Array = _last.get("order", [null, null, PackedInt64Array()])
	if last[1] != null and last[1] != sig:
		# a change: of the order of two that were there before (not an arrival or a departure)?
		var before: PackedInt64Array = last[2]
		var at := {}
		for i in before.size():
			at[before[i]] = i
		var prev := -1
		for id in ids:
			if at.has(id):
				if at[id] < prev:
					_order_changes += 1
					break
				prev = at[id]
		if last[0] != null and last[0] == sig:
			_aba["order"].append(["order flipped back", _frame - 1, snappedf(_times[_frame - 1], 0.001)])
	_last["order"] = [last[1], sig, ids]


# ------------------------------------------------------------------ pictures

func _make_comparator() -> void:
	var cells := Vector2i(ceili(_px.x / float(BLOCK)), ceili(_px.y / float(BLOCK)))
	_cmp_vp = SubViewport.new()
	_cmp_vp.size = cells
	_cmp_vp.transparent_bg = false
	_cmp_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_cmp_vp)
	var rect := ColorRect.new()
	rect.size = Vector2(cells)
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D pa : filter_nearest;
uniform sampler2D pb : filter_nearest;
uniform sampler2D pc : filter_nearest;
uniform ivec2 size;
uniform ivec2 cells;
uniform int block;
uniform float hi;
uniform float lo;
float luma(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
void fragment() {
	ivec2 cell = ivec2(floor(UV * vec2(cells)));
	int spikes = 0;
	int changed = 0;
	float worst = 0.0;
	for (int j = 0; j < block; j++) {
		for (int i = 0; i < block; i++) {
			ivec2 q = cell * block + ivec2(i, j);
			if (q.x >= size.x || q.y >= size.y) { continue; }
			float a = luma(texelFetch(pa, q, 0).rgb);
			float b = luma(texelFetch(pb, q, 0).rgb);
			float c = luma(texelFetch(pc, q, 0).rgb);
			float ab = b - a;
			float cb = b - c;
			if (abs(ab) > hi) { changed++; }
			if (abs(ab) > hi && abs(cb) > hi && ab * cb > 0.0 && abs(c - a) < lo) {
				spikes++;
				worst = max(worst, min(abs(ab), abs(cb)));
			}
		}
	}
	COLOR = vec4(float(spikes) / 255.0, float(changed) / 255.0, worst, 1.0);
}
"""
	_cmp_mat = ShaderMaterial.new()
	_cmp_mat.shader = sh
	_cmp_mat.set_shader_parameter(&"size", _px)
	_cmp_mat.set_shader_parameter(&"cells", cells)
	_cmp_mat.set_shader_parameter(&"block", BLOCK)
	_cmp_mat.set_shader_parameter(&"hi", FLICK_HI)
	_cmp_mat.set_shader_parameter(&"lo", FLICK_LO)
	rect.material = _cmp_mat
	_cmp_vp.add_child(rect)


## The start of a frame: the last one's picture is drawn (all of its tweens too): read it and compare the last three.
func _on_frame_start() -> void:
	if _want_picture < 0 or not _pictures:
		return
	var f := _want_picture
	_want_picture = -1
	if not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false)
	var img := _vp.get_texture().get_image()
	while _ring.size() < 3:
		_ring.append(ImageTexture.create_from_image(img))
	if not _ring_frames.is_empty() and _ring_frames[-1] != f - 1:
		_ring_frames.clear()
		_ring_img.clear()
	_ring_frames.append(f)
	_ring_img.append(img)
	if _ring_img.size() > 3:
		_ring_img.pop_front()
		_ring_frames.pop_front()
	_ring[f % 3].update(img)
	if _ring_img.size() < 3 or _seg.is_empty():
		return
	_cmp_mat.set_shader_parameter(&"pa", _ring[(f - 2) % 3])
	_cmp_mat.set_shader_parameter(&"pb", _ring[(f - 1) % 3])
	_cmp_mat.set_shader_parameter(&"pc", _ring[f % 3])
	_cmp_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	RenderingServer.force_draw(false)
	var small := _cmp_vp.get_texture().get_image()
	var data := small.get_data()
	var bpp := 4 if small.get_format() == Image.FORMAT_RGBA8 else 3
	var spikes := 0
	var changed := 0
	var block_max := 0
	var block_at := 0
	var flash := 0  # the worst block that changed and came back whole (most of what changed in it came back: a flash;
	var flash_at := 0  # a moving edge leaves most of its changes, a thin line A-B-A only along it)
	for i in range(0, data.size(), bpp):
		var sp := data[i]
		spikes += sp
		changed += data[i + 1]
		if sp > block_max:
			block_max = sp
			block_at = i / bpp
		if sp > flash and sp * 10 >= data[i + 1] * 6:
			flash = sp
			flash_at = i / bpp
	var name: String = _seg_window_name(f)
	var wd: Dictionary = _windows.get_or_add(name, {"frames": 0, "spikes_sum": 0, "spikes_max": 0, "block_max": 0, "changed_sum": 0,
			"frames_with_spikes": 0, "worst": [], "flash_max": 0, "flash_worst": []})
	wd.frames += 1
	wd.spikes_sum += spikes
	wd.changed_sum += changed
	if spikes > 0:
		wd.frames_with_spikes += 1
	wd.spikes_max = maxi(wd.spikes_max, spikes)
	if block_max > wd.block_max:
		wd.block_max = block_max
		var cells_x := small.get_width()
		var cell := Vector2i(block_at % cells_x, block_at / cells_x)
		wd.worst = [f - 1, snappedf(_times[f - 1], 0.001), cell * BLOCK, block_max, spikes]
	if flash > wd.flash_max:
		wd.flash_max = flash
		var cells_x := small.get_width()
		var cell := Vector2i(flash_at % cells_x, flash_at / cells_x)
		wd.flash_worst = [f - 1, snappedf(_times[f - 1], 0.001), cell * BLOCK, flash, spikes]
		if flash >= 12:
			_save_strip(name, cell * BLOCK, f - 1)


var _window_of := {}  # frame -> window name (pictures)


func _seg_window_name(f: int) -> String:
	return _window_of.get(f, "?")


## The worst three frames of a window round its worst block, side by side, and the B-A difference x4.
func _save_strip(window: String, at: Vector2i, f: int) -> void:
	var size := Vector2i(360, 240)
	var r := Rect2i((at - size / 2 + Vector2i(BLOCK, BLOCK) / 2).clamp(Vector2i.ZERO, _px - size), size)
	var sheet := Image.create_empty(size.x * 4 + 12, size.y, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.1, 0.1, 0.1))
	for k in 3:
		var part := _ring_img[k].get_region(r)
		part.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(part, Rect2i(Vector2i.ZERO, size), Vector2i(k * (size.x + 4), 0))
	var a := _ring_img[0].get_region(r)
	var b := _ring_img[1].get_region(r)
	var diff := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			var d := (b.get_pixel(x, y) - a.get_pixel(x, y))
			var m := clampf((absf(d.r) + absf(d.g) + absf(d.b)) * 4.0 / 3.0, 0.0, 1.0)
			diff.set_pixel(x, y, Color(m, m, m))
	sheet.blit_rect(diff, Rect2i(Vector2i.ZERO, size), Vector2i(3 * (size.x + 4), 0))
	var path := ProjectSettings.globalize_path("%s/w%d_%s_%s_%s.png" % [_out, _seg.world, _seg.pace, _seg.segment, window])
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	sheet.save_png(path)
	_seg["strip_" + window] = [path.get_file(), f, r.position]


# ------------------------------------------------------------------ the summary

func _finish() -> void:
	_want_picture = -1
	if _stop_start >= 0:
		_stops.append([_stop_start, snappedf(_t - _times[maxi(_stop_start - 1, 0)], 0.001)])
	# frames measured apart: round each blow and its hold; round his own moves (for his anchor and picture)
	var apart := PackedByteArray()
	apart.resize(_frame + 1)
	for i in _frame + 1:
		if _blow[i] > 0:
			for k in range(maxi(i - BLOW_BEFORE, 0), mini(i + BLOW_AFTER, _frame) + 1):
				apart[k] = 1
	var moving := PackedByteArray()
	moving.resize(_frame + 1)
	for i in _frame + 1:
		if _move[i] > 0:
			for k in range(maxi(i - MOVE_AROUND, 0), mini(i + MOVE_AROUND + 1, _frame) + 1):
				moving[k] = 1
	var groups := {}
	var worst := []
	for name: String in _tracks:
		var tr: Array = _tracks[name]
		var group := name.get_slice("#", 0)
		var g: Dictionary = groups.get_or_add(group, {"samples": 0, "moving": 0, "jitter": 0, "jitter_seen": 0, "jitter_max": 0.0,
				"back": 0, "back_max": 0.0, "stall": 0, "leap": 0, "kink_max": 0.0, "kinks": 0, "apart_jitter_seen": 0, "apart_jitter_max": 0.0,
				"snaps": 0, "snap_max": 0.0})
		var kinks: Dictionary = _kinks.get(name, {})
		for axis in 2:
			if group == "cam_zoom" and axis == 1:
				continue
			_motion(name, tr[0], tr[1 + axis], apart, moving if group in ["hero", "hero_pic", "plane"] else PackedByteArray(), kinks, g, worst, axis)
			if group in ["cam_zoom", "cam_pos"]:
				_snaps(name, tr[0], tr[1 + axis], g, worst, axis)
		g.samples += (tr[0] as Array).size()
	worst.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	var worst_of := {}  # group -> its worst five
	for w: Array in worst:
		var list: Array = worst_of.get_or_add(String(w[1]).get_slice("#", 0), [])
		if list.size() < 5:
			list.append(w)
	var dts := {}
	for d in _dts:
		var key := "%.1f" % [d * 1000.0]
		dts[key] = dts.get(key, 0) + 1
	var stop_total := 0.0
	var stop_max := 0.0
	for s: Array in _stops:
		stop_total += s[1]
		stop_max = maxf(stop_max, s[1])
	var sum := _seg.duplicate()
	for k: String in sum.keys():
		if k.begins_with("pending_"):
			sum.erase(k)
	sum.merge({"frames": _frame + 1, "seconds": snappedf(_t, 0.01), "frame_ms": dts, "groups": groups, "worst": worst.slice(0, 12), "worst_of": worst_of,
			"aba": {"frame": _aba.frame.slice(0, 20), "visible": _aba.visible.slice(0, 20), "order": _aba.order.slice(0, 20)},
			"aba_counts": {"frame": _aba.frame.size(), "visible": _aba.visible.size(), "order": _aba.order.size()},
			"order_changes": _order_changes, "stops": {"count": _stops.size(), "seconds": snappedf(stop_total, 0.001), "longest": stop_max},
			"pictures": _windows})
	if _trace:
		sum["trace_columns"] = ["t", "dt_ms", "zoom", "push", "start_push", "fight", "fight_room", "fight_cap", "punch_time", "support",
				"back_edge", "fight_x", "fight_far", "need_top", "need_bottom", "high", "scale", "at_x", "at_y", "alpha", "ticks", "blow",
				"raw_top", "raw_bottom", "y", "vy", "jumping", "on_ground", "vine", "move", "fight_feet", "punch_room"] if _kind <= 2 else \
				["t", "dt_ms", "preview_end", "preview_stone", "stone", "in_air", "zoom", "cam_x", "cam_y", "ang", "alpha", "up_x", "up_y",
				"hero_rot", "hero_x", "hero_y", "aim_x", "aim_y"]
		sum["trace"] = _trace_rows
	_all.append(sum)
	for item: String in String(_a.get("dump", "")).split(",", false):  # --dump=hero_pic:0-120: a track's values per frame
		var parts := item.split(":")
		var span := parts[1].split("-") if parts.size() > 1 else PackedStringArray(["0", "999999"])
		for name: String in _tracks:
			if name == parts[0] or name.begins_with(parts[0] + "#"):
				var tr: Array = _tracks[name]
				for i in (tr[0] as Array).size():
					var fr: int = tr[0][i]
					if fr >= int(span[0]) and fr <= int(span[1]):
						print("  %s f%d t%.4f dt%.1f  %.2f %.2f  blow%d move%d" % [name, fr, _times[fr], _dts[fr] * 1000.0, tr[1][i], tr[2][i], _blow[fr], _move[fr]])
	var path := ProjectSettings.globalize_path("%s/w%d_%s_%s.json" % [_out, _seg.world, _seg.pace, _seg.segment])
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(sum, " "))
	_print_segment(sum)
	_seg = {}
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED


## One axis of a track: per frame, its move against the moves round it (in px of a 120 Hz frame).
## jitter: two frames in a row whose moves change the opposite ways (a pop, a step, a judder: not a mere change of
## speed); back: a frame that moves the wrong way; stall: no move while the frames round it move; leap: twice it.
func _motion(name: String, frames: Array, v: Array, apart: PackedByteArray, moving: PackedByteArray,
		kinks: Dictionary, g: Dictionary, worst: Array, axis: int) -> void:
	var n := frames.size()
	var i0 := 0
	while i0 < n:
		var i1 := i0
		while i1 + 1 < n and frames[i1 + 1] == frames[i1] + 1:
			i1 += 1
		var m := i1 - i0 + 1
		if m >= 9:
			var vel := PackedFloat32Array()  # px/s of each frame's move (index: the frame it arrives on)
			vel.resize(m)
			for k in range(1, m):
				var fr: int = frames[i0 + k]
				vel[k] = (v[i0 + k] - v[i0 + k - 1]) / maxf(_dts[fr], 0.0001)
			for k in range(4, m - 4):
				var fr: int = frames[i0 + k]
				var skip := apart[fr] > 0 or (not moving.is_empty() and moving[fr] > 0)
				var kinked := kinks.has(fr) or kinks.has(fr - 1) or kinks.has(fr + 1)
				var around := PackedFloat32Array([vel[k - 3], vel[k - 2], vel[k - 1], vel[k + 1], vel[k + 2], vel[k + 3]])
				around.sort()
				var smooth := (around[2] + around[3]) * 0.5
				var d: float = v[i0 + k] - v[i0 + k - 1]
				var j1 := (vel[k] - vel[k - 1]) * NOMINAL
				var j2 := (vel[k + 1] - vel[k]) * NOMINAL
				# a glitch: its pace jumps for one frame and comes back (an ease that starts or ends is a kink, not one)
				var returns := absf(vel[k + 1] - vel[k - 1]) * NOMINAL
				var jit := minf(absf(j1), absf(j2)) if j1 * j2 < 0.0 and returns < 0.5 * minf(absf(j1), absf(j2)) else 0.0
				if absf(smooth) > 60.0:
					g.moving += 1
				if skip or kinked:
					if jit >= JIT_SEEN and skip:
						g.apart_jitter_seen += 1
						g.apart_jitter_max = maxf(g.apart_jitter_max, jit)
					continue
				var kink := maxf(absf(j1), absf(j2)) if jit == 0.0 else 0.0
				g.kink_max = maxf(g.kink_max, kink)
				if kink >= JIT_SEEN:
					g.kinks += 1
				if jit >= JIT_MINOR:
					g.jitter += 1
					g.jitter_max = maxf(g.jitter_max, jit)
					if jit >= JIT_SEEN:
						g.jitter_seen += 1
						worst.append([snappedf(jit, 0.01), name, "xy"[axis], fr, snappedf(_times[fr], 0.001), "jitter"])
				if absf(smooth) > 30.0 and d * smooth < 0.0 and absf(d) > 0.5:
					g.back += 1
					g.back_max = maxf(g.back_max, absf(d))
					worst.append([snappedf(absf(d), 0.01), name, "xy"[axis], fr, snappedf(_times[fr], 0.001), "back"])
				var expect := smooth * _dts[fr]
				var steady := absf(vel[k + 1] - vel[k - 1]) < 0.25 * absf(smooth)  # its pace the same either side
				if absf(smooth) > 60.0 and steady and absf(d) < 0.2 * absf(expect):
					g.stall += 1
				elif absf(smooth) > 60.0 and steady and absf(d) > 1.8 * absf(expect) and absf(d - expect) > 1.0:
					g.leap += 1
		i0 = i1 + 1


## (the director's evidence, 2026-11-22: in a hit-stop the zoom stepped -12.6% in one frame and went on closing in)
## A camera step that the next frame turns back: a snap (a punch-in restarted, a cap that flips).
func _snaps(name: String, frames: Array, v: Array, g: Dictionary, worst: Array, axis: int) -> void:
	var zoom := name == "cam_zoom"
	var unit := _px.x * 0.5 if zoom else 1.0  # (the zoom's track is the move of the screen's edge: log(scale) * half its width)
	var limit := SNAP_ZOOM if zoom else SNAP_POS
	for i in range(1, frames.size()):
		if frames[i] != frames[i - 1] + 1:
			continue
		var d: float = (v[i] - v[i - 1]) / unit
		if absf(d) < limit:
			continue
		# (turned back by the next frame: a glitch; a turn from the frames before that goes on is an ease's start, a kink)
		var e: float = (v[i + 1] - v[i]) / unit if i + 1 < frames.size() and frames[i + 1] == frames[i] + 1 else 0.0
		if e * d < 0.0 and absf(e) >= 0.15 * absf(d):
			var size := absf(d) * (100.0 if zoom else 1.0)
			g.snaps += 1
			g.snap_max = maxf(g.snap_max, size)
			worst.append([snappedf(size, 0.01), name, "xy"[axis], frames[i], snappedf(_times[frames[i]], 0.001), "snap %" if zoom else "snap"])


func _print_segment(s: Dictionary) -> void:
	var line := "w%d %-4s %-5s %5d fr %5.1f s" % [s.world, s.pace, s.segment, s.frames, s.seconds]
	print(line)
	for group: String in ["cam_zoom", "cam_pos", "hero", "hero_pic", "ground", "bandit", "ring", "spirit", "ghost", "beast", "chakram", "plane", "jet", "shot", "bird"]:
		if not s.groups.has(group):
			continue
		var g: Dictionary = s.groups[group]
		print("    %-9s moving %5d  jitter %4d (>=3px %3d, max %5.1f)  back %3d (max %4.1f)  stall %4d  leap %4d  kinks %3d (max %5.1f)  | at blows: >=3px %3d max %5.1f%s" % [
				group, g.moving, g.jitter, g.jitter_seen, g.jitter_max, g.back, g.back_max, g.stall, g.leap, g.kinks, g.kink_max, g.apart_jitter_seen, g.apart_jitter_max,
				("  | snaps %d (max %.1f%s)" % [g.get("snaps", 0), g.get("snap_max", 0.0), "%" if group == "cam_zoom" else " px"]) if group.begins_with("cam_") else ""])
	print("    A-B-A drawings %d, shown/hidden %d, order %d (order changes %d); hit-stops %d (%.2f s, longest %.3f s)" % [
			s.aba_counts.frame, s.aba_counts.visible, s.aba_counts.order, s.order_changes, s.stops.count, s.stops.seconds, s.stops.longest])
	for name: String in s.pictures:
		var p: Dictionary = s.pictures[name]
		print("    pictures %-13s %3d compared: flicker px/frame mean %.1f max %d, worst block %d/225 (%d frames with any), changed px mean %.0f, flash block %d/225" % [
				name, p.frames, p.spikes_sum / maxf(p.frames, 1), p.spikes_max, p.block_max, p.frames_with_spikes, p.changed_sum / maxf(p.frames, 1), p.flash_max])
	for w: Array in s.worst.slice(0, 5):
		print("      worst: ", w)


func _report() -> void:
	print("\n=== pacing: the checks")
	for s: Dictionary in _all:
		var tag := "w%d %s %s" % [s.world, s.pace, s.segment]
		for group: String in ["hero", "ground", "bandit", "beast", "chakram", "plane", "jet", "shot", "bird", "spirit", "ghost", "cam_zoom", "cam_pos"]:
			if not s.groups.has(group):
				continue
			var g: Dictionary = s.groups[group]
			if g.jitter_seen > 0:
				_fails.append("%s: %s jitters %d times by 3 px or more (max %.1f px)" % [tag, group, g.jitter_seen, g.jitter_max])
			if g.back > 0 and g.back_max > 1.0:
				_fails.append("%s: %s steps back %d times (max %.1f px)" % [tag, group, g.back, g.back_max])
			if g.moving > 60 and (g.stall + g.leap) > 0.01 * g.moving:
				_fails.append("%s: %s stalls %d and leaps %d times in %d moving frames" % [tag, group, g.stall, g.leap, g.moving])
		for k: String in ["frame", "visible", "order"]:
			if s.aba_counts[k] > 0:
				_fails.append("%s: %d A-B-A (%s), first %s" % [tag, s.aba_counts[k], k, str(s.aba[k].slice(0, 2))])
		for name: String in s.pictures:
			var p: Dictionary = s.pictures[name]
			if (name.ends_with("still") or name.ends_with("settled")) and p.flash_max >= 12:
				_fails.append("%s: pictures %s flicker: a block of %d/225 px changed and back in one frame (%s)" % [tag, name, p.flash_max, str(p.flash_worst)])
	for f: String in _fails:
		print("FAIL  ", f)
	if _fails.is_empty():
		print("PASS  no jitter, back-step, stall, A-B-A or flicker found")
	var path := ProjectSettings.globalize_path("%s/pacing.json" % _out)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		var lite := []
		for s: Dictionary in _all:
			var c := s.duplicate()
			c.erase("trace")
			lite.append(c)
		f.store_string(JSON.stringify({"device": DEVICE, "fails": _fails, "segments": lite}, " "))
		print("saved ", path)


func _args() -> Dictionary:
	var out := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			out[a.substr(2, a.find("=") - 2)] = a.substr(a.find("=") + 1)
	return out
