extends Node
## Session recorder (2026-11-20, the owner: "record the video and go frame by frame in order to spot all the flaws"):
## plays the game as a player meets it, in real time, and saves the frames with their clock, to look a whole session
## over: the screens' changes as much as the play. Run it WITHOUT --fixed-fps (a fixed step hides the long first frames
## of a screen, where a transition's tweens are lost):
##
## Godot --path . --resolution 200x200 --always-on-top res://tests/record.tscn -- --out=DIR [--world=1..4]
##     [--take=play|win|first|lose] [--device=iphone15_2556x1179] [--scale=0.5] [--fps=30] [--play=30] [--seed=7]
##
## play   boot, the menu, the settings and back, the world's card, PLAY, the start card, the first touch, the bot's run
##        with a pause and a resume in it, then nobody playing until the run is lost, its panel, the run after it, the
##        pause's way home. (Worlds 3 and 4: a first launch, their coach lines and radio as a new player meets them.)
## win    the run's last stretch (the bot gets there four times as fast, not filmed), his arrival, the panel, home.
## first  (worlds 1 and 2) a first launch: nothing learned, no best run; the first run's card and its lessons, each
##        answered with its gesture after a beat.
## Frames: DIR/NNNNN_MMMMMM.jpg (number, milliseconds since the start); DIR/events.txt: what happened when.

const DEVICES: Dictionary = preload("res://tests/capture.gd").DEVICES

var _vp: SubViewport
var _design := Vector2.ZERO
var _out := ""
var _t0 := 0
var _n := 0
var _last := -1000
var _gap := 33
var _on := false
var _events: PackedStringArray = []
var _tasks: Array[int] = []
var _a := {}
var _seed := 7
var _frames := 0
var _sec := 0
var _rates: PackedInt32Array = []


func _ready() -> void:
	Save.persist = false
	_a = _args()
	_out = _a.get("out", "user://record")
	DirAccess.make_dir_recursive_absolute(_out)
	_gap = int(1000.0 / float(_a.get("fps", "30"))) - 3
	_seed = int(_a.get("seed", "7"))
	process_priority = 1000
	var take: String = _a.get("take", "play")
	var world := int(_a.get("world", "1")) - 1
	var fresh := take == "first" or (take == "play" and world >= 2)
	_returning(not fresh)
	# (the menu opens on another world: choosing this one's card is part of the film)
	Worlds.current = (world + 1) % Worlds.LIST.size() if take != "win" and take != "lose" else world
	Save.world = Worlds.current
	GameArt.switch_world()

	var d: Dictionary = DEVICES[_a.get("device", "iphone15_2556x1179")]
	var px: Vector2i = d.size
	_design = Vector2(640.0 * px.x / px.y, 640.0)
	Device.debug_insets = d.insets * (_design.y / px.y)
	Device.banner_height = 0.0
	_vp = SubViewport.new()
	_vp.size = Vector2i((Vector2(px) * float(_a.get("scale", "0.5"))).round())
	_vp.size_2d_override = Vector2i(_design.round())
	_vp.size_2d_override_stretch = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	var host := Control.new()
	host.size = _design
	_vp.add_child(host)
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Nav.custom_viewport = _vp
	Nav.attach(host)
	# (the wipe's colour fills the window in the game; drawn in this viewport its rectangle is still the window's)
	Nav._wipe.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	Nav._wipe.position = Vector2.ZERO
	Nav._wipe.size = _design
	RenderingServer.frame_post_draw.connect(_grab)
	_t0 = Time.get_ticks_msec()
	_on = true
	match take:
		"win":
			await _take_win(world)
		"first":
			await _take_first(world)
		"lose":
			await _take_lose(world)
		_:
			await _take_play(world)
	_on = false
	for id in _tasks:
		WorkerThreadPool.wait_for_task_completion(id)
	var f := FileAccess.open(_out.path_join("events.txt"), FileAccess.WRITE)
	f.store_string("\n".join(_events) + "\nframes each second: " + str(_rates) + "\n")
	f.close()
	print("recorded ", _n, " frames to ", _out)
	get_tree().quit()


## A player who has played before (a best run, everything learned), or a first launch.
func _returning(yes: bool) -> void:
	Save.tutorial_seen = yes
	Save.tutorial_learned = (Tutorial.ALL | Tutorial.MOON | Tutorial.GHOST_SEEN) if yes else 0
	Save.games_played = 12 if yes else 0
	Save.game_overs_since_ad = 0
	Save.best_bobs = 148 if yes else 0
	Save.best_stars = 2 if yes else 0
	Save.best_progress = 0.62 if yes else 0.0
	Save.best_bobs_2 = 96 if yes else 0
	Save.best_stars_2 = 1 if yes else 0
	Save.best_progress_2 = 0.41 if yes else 0.0
	Save.best_score_3 = 0
	Save.best_stars_3 = 0
	Save.best_progress_3 = 0.0
	Save.goals_rank_3 = 0
	Save.goals_mask_3 = 0
	Save.string_3 = 0
	Save.best_score_4 = 0
	Save.best_stars_4 = 0
	Save.best_progress_4 = 0.0
	Save.language = "en"
	Save.apply_language()


# ---------------------------------------------------------------------------------------------------------- the takes

func _take_play(world: int) -> void:
	await _to_menu()
	if world == 0:  # (once: the settings and back)
		await _tap(Nav.current._gear, "settings")
		await _settled(&"settings")
		await _wait(1.4)
		_note("settings back")
		Nav.current.back()
		await _settled(&"menu")
		await _wait(1.0)
	await _pick(world)
	await _tap(Nav.current._play, "PLAY")
	await _settled(Worlds.screen())
	var g: Node = Nav.current
	_listen(g)
	await _wait(1.8)
	await _first_touch(g)
	g.autopilot = _bot(world)
	await _wait(8.0)
	await _pause_and_resume(g)
	await _wait(float(_a.get("play", "30")))
	await _lose(g, world)
	await _results(g, 6.5)
	var over: Control = g._overlay
	_note("panel buttons: " + _names(over))
	await _tap(_main_button(over), "panel main button")
	await _settled(Worlds.screen())
	g = Nav.current
	_listen(g)
	await _wait(1.5)
	await _first_touch(g)
	if world >= 2 or g.world.ticks < 5:  # (worlds 1 and 2: on from a camp fire nobody plays, the recorded run is from the start)
		g.autopilot = _bot(world)
	await _wait(7.0)
	_note("pause")
	g.pause_game()
	await _wait(1.3)
	await _home(g)
	await _settled(&"menu")
	await _wait(1.6)


func _take_win(world: int) -> void:
	Nav.go(Worlds.screen(), {})
	await _settled(Worlds.screen())
	var g: Node = Nav.current
	_listen(g)
	_on = false
	g.autopilot = _bot(world)
	Engine.time_scale = 4.0
	var near := float(_a.get("near", "0.93"))
	await _wait_for(func() -> bool: return _progress(g, world) >= near or _over(g, world), 900.0)
	Engine.time_scale = 1.0
	_on = true
	_note("filming from %.2f of the way" % _progress(g, world))
	await _wait_for(func() -> bool: return _over(g, world), 120.0)
	_note("run over, won: %s" % str(_won(g, world)))
	await _results(g, 9.0)
	_note("panel buttons: " + _names(g._overlay))
	if _a.get("then", "") == "next":  # (the panel's main button after a win: on into the next world's start)
		await _tap(_main_button(g._overlay), "panel main button")
		await _wait_for(func() -> bool: return Nav.current != g and not Nav.is_busy(), 30.0)
		_note("screen %s, world %d" % [Nav.current_name, Worlds.current + 1])
		await _wait(3.5)
		return
	await _home(g)
	await _settled(&"menu")
	await _wait(1.6)


## A short run that is lost: the last blow, the game-over panel held, its main button, the next run's start.
func _take_lose(world: int) -> void:
	await _to_menu()
	await _tap(Nav.current._play, "PLAY")
	await _settled(Worlds.screen())
	var g: Node = Nav.current
	_listen(g)
	await _wait(1.2)
	await _first_touch(g)
	g.autopilot = _bot(world)
	await _wait(float(_a.get("play", "6")))
	await _lose(g, world)
	await _results(g, 7.0)
	var over: Control = g._overlay
	_note("panel buttons: " + _names(over))
	await _tap(_main_button(over), "panel main button")
	await _settled(Worlds.screen())
	await _wait(2.5)


func _take_first(world: int) -> void:
	await _to_menu()
	await _pick(world)
	await _tap(Nav.current._play, "PLAY")
	await _settled(&"game")
	var g: Node = Nav.current
	_listen(g)
	await _wait(2.2)
	await _first_touch(g)
	var bot := Bot.new(_seed)
	var until := Time.get_ticks_msec() + int(float(_a.get("play", "45")) * 1000.0)
	var held := 0.0
	var told := 0
	var walled := 0.0
	while Time.get_ticks_msec() < until and g.world.state == World.State.RUNNING:
		await get_tree().process_frame
		var tut: Tutorial = g._tutorial if is_instance_valid(g._tutorial) else null
		if tut and tut.holding:
			if told != tut.lesson:
				told = tut.lesson
				held = 0.0
				_note("lesson %d" % tut.lesson)
			held += get_process_delta_time()
			if held > 1.7:  # (a new player reads the hint, watches the hand once, then makes the move)
				held = -9.0
				await _gesture(Tutorial.ACTIONS[tut.lesson])
		else:
			told = 0
			if not Tutorial.pending():  # (everything learned: the bot plays on)
				g.autopilot = bot
			else:
				# (between two lessons nobody played, and the first block held him for the rest of the film: a new
				# player held by a block makes the move just learned, after a moment)
				walled = walled + get_process_delta_time() if g.world.blocked and g.world.on_ground else 0.0
				if walled > 2.0:
					walled = 0.0
					_note("gesture jump (held by a wall)")
					await _gesture(&"jump")
	await _wait(2.0)


# ------------------------------------------------------------------------------------------------------------ steps

func _to_menu() -> void:
	_note("boot")
	Nav.go(&"boot")
	await _settled(&"menu")
	await _wait(1.6)


func _pick(world: int) -> void:
	if Worlds.current == world:
		return
	await _tap(Nav.current._world_buttons[world], "world card %d" % (world + 1))
	await _wait(1.2)


func _bot(world: int) -> Object:
	match world:
		2:
			return OrbitBot.new(_seed)
		3:
			return FlightBot.new(_seed)
	# (worlds 1 and 2: the bot's recorded run; its look-ahead costs 70 ms a tick, a film of hitches that are not the game's)
	return BotReplay.recorded(1)


func _first_touch(g: Node) -> void:
	_note("first touch")
	var at := _design * Vector2(0.72, 0.6)
	_touch(at, true)
	await _wait(0.09)
	_touch(at, false)
	await get_tree().process_frame
	if g.has_method(&"_start"):  # (should the touch not have reached it)
		g._start()


func _pause_and_resume(g: Node) -> void:
	var hud: Node = g.hud
	var b: Control = hud.get("_pause")
	if b:
		await _tap(b, "pause button")
		if not g._paused:  # (worlds 3 and 4 read the touch themselves)
			var at := b.get_global_rect().get_center()
			_touch(at, true)
			await _wait(0.08)
			_touch(at, false)
	if not g._paused:
		_note("pause (called)")
		g.pause_game()
	await _wait(1.6)
	_note("pause buttons: " + _names(g._overlay))
	var resume := _main_button(g._overlay)
	if resume:
		await _tap(resume, "resume")
	await _wait(0.3)
	if g._paused:
		_note("resume (called)")
		g.resume_game()
	await _wait(2.2)


## Nobody plays from here on: the run is lost as a new player's is.
func _lose(g: Node, world: int) -> void:
	_note("nobody plays")
	match world:
		2:
			g.autopilot = OrbitBot.new(_seed, 0.75)
		3:
			g.autopilot = Crasher.new()
		_:
			g.autopilot = null
	await _wait_for(func() -> bool: return _over(g, world), 60.0)
	if not _over(g, world):
		_note("ended by hand")
		match world:
			2:
				g.world.lights = 1
				g.autopilot = null
				g.world.leap()
			3:
				g.world.planes = 1
			_:
				g.world._die(&"bandit")
		await _wait_for(func() -> bool: return _over(g, world), 30.0)
	_note("run over")


## (world 4) A pilot who takes off and lets go: each plane goes into the ground, the run ends on its game-over panel.
class Crasher:
	var _up := 0.0

	func act(w: FlightWorld, _screen: Node) -> void:
		if not w.in_air():
			_up = w.time
		w.set_hold(w.time - _up < 1.4)


func _over(g: Node, world: int) -> bool:
	if not is_instance_valid(g):
		return true
	if world < 2:
		return g.world.state != World.State.RUNNING
	return g.phase == &"won" or g.phase == &"dead"


func _won(g: Node, world: int) -> bool:
	if world < 2:
		return g.world.state == World.State.WON
	return g.phase == &"won"


func _progress(g: Node, world: int) -> float:
	return float(g.world.progress())


func _results(g: Node, hold: float) -> void:
	await _wait_for(func() -> bool: return g.get("_results_shown") == true or g.get("_results") == true, 30.0)
	_note("results panel")
	await _wait(hold)


func _listen(g: Node) -> void:
	var w: Object = g.world
	for s: Dictionary in w.get_signal_list():
		if s.name in [&"bob_collected", &"stepped", &"landed", &"jumped", &"bridge_built", &"bead_taken", &"bob_taken",
				&"leapt", &"thrown", &"radio", &"splashed", &"crouched"]:
			continue
		var name: StringName = s.name
		var n: int = s.args.size()
		var say := func(_p1: Variant = null, _p2: Variant = null, _p3: Variant = null, _p4: Variant = null) -> void: _note(". " + name)
		if n <= 4:
			w.connect(name, say)


# ------------------------------------------------------------------------------------------------------------ input

func _tap(c: Control, what: String) -> void:
	if not is_instance_valid(c):
		_note("no button for: " + what)
		return
	var at := c.get_global_rect().get_center()
	_note("tap %s at %d,%d" % [what, at.x, at.y])
	_mouse(at, true)
	var under := _vp.gui_get_hovered_control()
	if under != c:  # (a tap that lands on something else is a flaw to read in the events)
		_note("  the tap lands on: %s" % (str(under.get_path()) if under else "nothing"))
	await _wait(0.1)
	if _vp.gui_get_hovered_control() != under:  # (the Mac's own pointer crossed the window: the release would miss)
		_note("  the pointer moved off before the release: pressed again")
		_mouse(at, true)
		await get_tree().process_frame
	_mouse(at, false)
	await get_tree().process_frame


func _mouse(at: Vector2, down: bool) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	_vp.push_input(move, true)
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	e.position = at
	e.global_position = at
	_vp.push_input(e, true)


func _touch(at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.pressed = down
	e.position = at
	_vp.push_input(e, true)


## A player's gesture on the right of the screen: a tap, or a swipe of a tenth of a second.
func _gesture(action: StringName) -> void:
	_note("gesture " + action)
	var from := _design * Vector2(0.74, 0.55)
	var way: Vector2 = {&"jump": Vector2(0, -150), &"down": Vector2(0, 150), &"right": Vector2(170, 0)}.get(action, Vector2.ZERO)
	_touch(from, true)
	if way != Vector2.ZERO:
		for i in 6:
			await get_tree().process_frame
			var d := InputEventScreenDrag.new()
			d.index = 0
			d.position = from + way * (i + 1) / 6.0
			d.relative = way / 6.0
			_vp.push_input(d, true)
	else:
		await _wait(0.07)
	_touch(from + way, false)


func _buttons(root: Node) -> Array:
	var out := []
	if not is_instance_valid(root):
		return out
	for b: Node in root.find_children("*", "BaseButton", true, false):
		var c := b as BaseButton
		if c.is_visible_in_tree() and not c.disabled and c.get_global_rect().size.x > 8.0:
			out.append(c)
	out.sort_custom(func(p: BaseButton, q: BaseButton) -> bool: return p.get_global_rect().get_area() > q.get_global_rect().get_area())
	return out


func _main_button(root: Node) -> BaseButton:
	var all := _buttons(root)
	return all[0] if not all.is_empty() else null


## The way home as a player takes it: a tap on the panel's HOME button (the screen change starts from that button).
func _home(g: Node) -> void:
	var b := _home_button(g._overlay)
	if b:
		await _tap(b, "the home button")
		_note("home")
	else:
		_note("home")
		g._go_home()


## A panel's HOME button: the one wired to the way home, else the leftmost beside the main one.
func _home_button(root: Node) -> BaseButton:
	var all := _buttons(root)
	for b: BaseButton in all:
		for c: Dictionary in b.pressed.get_connections():
			if (c.callable as Callable).get_method() == &"_go_home":
				return b
	if all.size() < 2:
		return null
	var rest := all.slice(1)
	rest.sort_custom(func(p: BaseButton, q: BaseButton) -> bool: return p.get_global_rect().position.x < q.get_global_rect().position.x)
	return rest[0]


func _names(root: Node) -> String:
	var out: PackedStringArray = []
	for b: BaseButton in _buttons(root):
		var r := b.get_global_rect()
		out.append("%s '%s' %dx%d@%d,%d" % [b.name, b.get("text") if b.get("text") else "", r.size.x, r.size.y, r.position.x, r.position.y])
	return "; ".join(out)


# ---------------------------------------------------------------------------------------------------------- recording

func _note(text: String) -> void:
	_events.append("%06d  f%05d  %s" % [Time.get_ticks_msec() - _t0, _n, text])


func _settled(screen: StringName) -> void:
	await _wait_for(func() -> bool: return Nav.current_name == screen and not Nav.is_busy(), 30.0)
	_note("screen " + screen)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _wait_for(done: Callable, seconds: float) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not done.call() and Time.get_ticks_msec() < until:
		await get_tree().process_frame


func _process(delta: float) -> void:
	# (the fourth pass: forced here, in the middle of the frame, the picture had this frame's shader values on the last
	# frame's sprites, whose redraws wait for the end of the frame: at each change of drawing the hero or a bandit came
	# out as a flat ink shape, or cut away, for one picture. A flaw of the film, with the Mac's screen asleep, never of
	# the game) forced once the frame's redraws are done
	if not DisplayServer.window_can_draw():
		_force_draw.call_deferred()
	_watch_dive()
	# (the frames a second, each second, and every long frame: a hitch is a flaw too)
	_frames += 1
	if delta > 0.05 and _on:
		_note("long frame %d ms" % int(delta * 1000.0))
	var sec := (Time.get_ticks_msec() - _t0) / 1000
	if sec != _sec:
		_rates.append(_frames)
		_frames = 0
		_sec = sec


func _force_draw() -> void:
	RenderingServer.force_draw(false)


var _dive := {}  ## the showing of Star Weave's dive prompt being followed: its first frame, its side, its worst figures
var _dive_probed := false

## (recording review, pass 9) Each showing of Star Weave's dive prompt ("Swipe down: dive!" beside him), noted as it
## ends: its frames, its side, how near a star-eater's pointer came to it (a pointer's disc is 59 at its widest: under
## that they touch), how far it stayed inside the safe area (a negative figure: outside it) and whether it ever lay
## on one of the top's plates.
func _watch_dive() -> void:
	var g: Node = Nav.current
	var hud: OrbitHud = (g.get("hud") as OrbitHud) if is_instance_valid(g) else null
	if hud != null and not _dive_probed and hud.dial_disc.z > 0.0 and g.get("phase") == &"play":
		_dive_probed = true
		_probe_dive(hud)
	if hud != null and hud._dive_shown > 0.5:
		var at: Vector2 = hud._dive_place()
		var parts: Array[Rect2] = [hud._dive_chevrons(at), hud._dive_words(at)]
		var room: Rect2 = hud._safe_rect()
		var near := 9999.0
		var inside := 9999.0
		var plate := false
		for r in parts:
			for d: Vector2 in hud._dart_at.values():
				near = minf(near, Vector2(maxf(maxf(r.position.x - d.x, d.x - r.end.x), 0.0),
						maxf(maxf(r.position.y - d.y, d.y - r.end.y), 0.0)).length())
			inside = minf(inside, minf(minf(r.position.x - room.position.x, room.end.x - r.end.x),
					minf(r.position.y - room.position.y, room.end.y - r.end.y)))
			for top: Rect2 in hud._dive_plates():
				plate = plate or top.intersects(r)
		if _dive.is_empty():
			_dive = {from = _n, side = hud._dive_side, near = near, inside = inside, plate = plate, drop = 0.0}
		_dive.near = minf(_dive.near, near)
		_dive.inside = minf(_dive.inside, inside)
		_dive.plate = _dive.plate or plate
		_dive.drop = maxf(_dive.drop, hud._dive_drop)
	elif not _dive.is_empty():
		_note("dive prompt f%05d-f%05d, side %+d, nearest pointer %d, inside the safe area by %d, dropped %d%s" % [
				_dive.from, _n, int(_dive.side), int(_dive.near), int(_dive.inside), int(_dive.drop),
				", ON A PLATE" if _dive.plate else ""])
		_dive = {}


## (pass 9) The dive prompt's place tried over every place his body can be in the frame (the camera keeps it within
## 0.62 of the way from the middle to each edge), at both his sides: how many places lie on one of the top's plates
## (and how many would, were it not dropped under them) or leave the safe area, and the furthest it is dropped.
func _probe_dive(hud: OrbitHud) -> void:
	var was := hud.hero_at
	var size := hud.get_rect().size
	var room: Rect2 = hud._safe_rect()
	var tried := 0
	var on_plate := 0
	var undropped := 0
	var outside := 0
	var drop := 0.0
	for side: float in [1.0, -1.0]:
		for ix in 41:
			for iy in 41:
				hud.hero_at = size * 0.5 + size * 0.5 * 0.62 * Vector2(ix / 20.0 - 1.0, iy / 20.0 - 1.0)
				var d: float = hud._dive_drop_for(side)
				var at := hud.hero_at + Vector2(150.0 * side, -40.0 + d)
				tried += 1
				drop = maxf(drop, d)
				var words: Rect2 = hud._dive_words(at)
				var plain := at - Vector2(0.0, d)
				for top: Rect2 in hud._dive_plates():
					if top.intersects(hud._dive_chevrons(at)) or top.intersects(words):
						on_plate += 1
						break
				for top: Rect2 in hud._dive_plates():
					if top.intersects(hud._dive_chevrons(plain)) or top.intersects(hud._dive_words(plain)):
						undropped += 1
						break
				if words.end.y > room.end.y + 4.0 or words.position.x < room.position.x or words.end.x > room.end.x:
					outside += 1
	hud.hero_at = was
	_note("dive probe: %d places, %d on a plate (%d were it not dropped), %d with its words out of the safe area, " % [
			tried, on_plate, undropped, outside] + "dropped %d at most" % int(drop))


## After each drawn frame: the picture, saved on another thread.
func _grab() -> void:
	if not _on:
		return
	var now := Time.get_ticks_msec() - _t0
	if now - _last < _gap:
		return
	_last = now
	_n += 1
	var img := _vp.get_texture().get_image()
	var path := "%s/%05d_%06d.jpg" % [_out, _n, now]
	_tasks.append(WorkerThreadPool.add_task(func() -> void:
		img.convert(Image.FORMAT_RGB8)
		img.save_jpg(path, 0.76)))


func _args() -> Dictionary:
	var out := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			out[a.substr(2, a.find("=") - 2)] = a.substr(a.find("=") + 1)
	return out
