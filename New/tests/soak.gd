extends Node
## Soak test: the real app, played the way a player plays it, at the iPhone 16 Pro Max's size (2868 x 1320, its
## camera island and home bar: capture.gd's iphone17promax_2868x1320, the same screen), seeded and repeatable.
##
## It boots the game as the phone does (the boot screen's warm-up, preload and ad start, then the menu) and plays
## cycles over all four worlds: on the menu it taps a world's card and PLAY (sometimes twice, sometimes during the
## wipe), now and then visits Settings (sound sliders, switches, the language back and forth); in a run it mixes a
## cheap bot's input with random taps and swipes (two fingers at times, the pause button by mistake), pauses and
## resumes (the pause button, Android's back, the app sent to the background), lets the run end or leaves it from
## the pause, taps through the ending, and on the end panel plays again, goes home, on to the next world, on from a
## camp fire or shares. At random moments it injects what real use brings:
##   - the app to the background and back (focus out, APPLICATION_PAUSED ... RESUMED, focus in; the first frame back
##     carries the whole time away, as a phone's does), a short focus loss (a notification, Control Center),
##   - a memory warning (NOTIFICATION_OS_MEMORY_WARNING), Android's back request (never on the menu: it quits there),
##   - the ads as on a phone, through the real AdsService and the AdMob plugin's own classes (an editor binary
##     answers them with the addon's mock plugins): the consent answered late (AdsService._after_consent, which
##     starts the SDK as on a phone), banners loaded and refreshed, interstitials loaded, shown, dismissed, failed
##     to show, dismissed twice, a late consent; also while paused, during a wipe, or after the screen that asked
##     is gone.
## It ends as a phone's app does when it is closed: a real quit, the engine's whole teardown (2.0.0 (10) aborted
## there on the owner's iPhone, in ScriptServer::finish_languages). So it runs as two child processes of itself and
## reads their exit status: first boot -> menu -> ads started -> quit, then the soak itself (quitting after its
## last run); a crash at exit (an exit status other than 0 or 1, or no last line) fails it. --child runs one
## child alone, in this process (--quit-after=menu: the first one).
## A phone pauses a run when it loses focus; on a desktop debug run the screens don't (their _notification), so the
## soak calls the same pause_game() the phone's path calls, at the same moment.
##
## It records: every script and engine error or warning (a Logger: any one fails the run), each frame's time (wall,
## and the game's own work: scripts + drawing the phone's screen) with, for frames over --spike-ms, what first
## appeared in that frame or the one before (nodes by script or class, a shader first drawn by a kind of node,
## a picture first loaded or first shown, a texture memory jump), and memory over time (static, textures as a phone
## holds them, objects, resources, nodes, orphan nodes) with the growth per cycle on the menu. Prints a short table,
## saves JSON in build/quality/soak/, exits 0 (pass) or 1 (fail).
##
## Godot --path . --fixed-fps 60 --resolution 200x200 --always-on-top --audio-driver Dummy res://tests/soak.tscn -- \
##     [--mode=short|long] [--seed=1] [--cycles=N] [--spike-ms=20] [--out=build/quality/soak] [--child [--quit-after=menu]]
## short: 6 runs (each world at least once), about 3 minutes of play, under 2 minutes on this Mac.
## long: 28 runs, over 10 minutes of play (some runs of world 1 played to his home by the recorded bot).
## --audio-driver Dummy keeps every sound path running, silently. Wall times move with whatever else the machine
## does: compare the own-work figures, and repeat a run before trusting one frame.

const Capture := preload("res://tests/capture.gd")
const DEVICE := "iphone17promax_2868x1320"
const MB := 1024.0 * 1024.0
const SETTLE := 0.6  ## seconds after a screen change before its frames count as play
const BUDGET_MB := 80.0
## The engine reports a frame's drawing time this many frames after it (its timestamps are read back late: a shader
## compiled in frame 10 showed in frame 11's wall time and in the figure read in frame 16, 2026-11-22 on this Mac)
const RENDER_LAG := 5
const FREEZE_MS := 33.0  ## a frame of play with this much of the game's own work is a visible freeze: fails
const BANNER_DESIGN := 96.0  ## the banner the iPhone 16 Pro Max showed in landscape: 96 design units (the device run of 2026-11-22)
const WORLDS := ["savanna", "moon", "stars", "sky"]
const SCREEN_OF := {&"game": true, &"orbit": true, &"flight": true}

## Never tapped: they leave the app (a browser, the store) or need a store.
const NEVER := ["open_store_review", "open_privacy_policy", "show_privacy_options", "buy_remove_ads", "restore"]

var _mode := "short"
var _seed := 1
var _runs_wanted := 6
var _run_cap := Vector2(12.0, 22.0)  # seconds of play before it leaves a run that hasn't ended
var _spike_ms := 20.0
var _out := "build/quality/soak"
var _rng := RandomNumberGenerator.new()  # the player's choices
var _chaos := RandomNumberGenerator.new()  # the events' moments (a stream of their own)

var _vp: SubViewport
var _px := Vector2i(2868, 1320)
var _design := Vector2.ZERO
var _host: Control
var _first := _First.new()
var _log := _Log.new()
var _last_frame := 0
var _probe_ms := 0.0  # this test's own looking since the last frame was measured (its pictures scans, its hit tests)
var _own_target := 0.0
var _hq := []
var _all_pictures := PackedStringArray()
var _cached := {}
var _seen := {}  # first-seen keys (shader@kind, picture, class)
var _fresh: Array[int] = []  # instance ids of nodes added since the last frame's end
var _added := {}
var _added_before := {}
var _firsts := PackedStringArray()
var _firsts_before := PackedStringArray()
var _pending_frames: Array[Dictionary] = []
var _lag_misses := 0
var _last_tex := 0.0
var _clock := 0.0  # game seconds since the soak began
var _wall_start := 0
var _frame := 0
var _moment := "boot"
var _where := "boot"  # boot, menu, settings, or the world being played
var _entered_at := 0.0  # _clock when the current screen opened (its first SETTLE seconds are its load)
var _last_screen: Node = null
var _spikes := []
var _stats := {}  # where -> {frames, wall_max, own_max, wall20, own20, load_frames ...}
var _timeline := []  # every second: [t, static MB, texture MB, video MB, objects, resources, nodes, orphans]
var _next_sample := 0.0
var _menu_samples := []  # each return to the menu, settled: {cycle, static, texture, objects, resources, nodes, orphans}
var _run_log := []  # each run: world, how it ended, seconds, memory at its start and end
var _runs_done := 0
var _events := {}  # what was injected: name -> count
var _jump_next := 0.0  # a background's time carried by the next frame (seconds; 0: none)
var _jumped := 0.0  # all the time carried so (the app away)
var _finger_busy := {}
var _mouse_finger := -1
var _peak_texture := 0.0
var _peak_where := {}  ## the texture memory's peak (outside loads) in each place: the menu, settings, each world
var _peak_pictures := {}  # the pictures alive at the texture peak (path -> phone MB)
var _peak_captured := 0.0
var _import_info := {}
var _buttons_sig := ""  # the visible buttons' layout last seen, and since when (a panel settles before its check)
var _buttons_since := 0.0
var _buttons_checked := ""
var _button_faults := {}  # "screen: button: fault" -> first time
var _buttons_seen := 0
var _layouts_checked := 0
var _pipeline_compiles := 0
var _orbit_bots := 0
var _panels_seen := {}  # a card's picture of the game behind it (GamePanel): instance id -> when it was first seen
var _panel_pictures := 0
var _panel_faults := []
var _panel_behind := {}  # instance id -> the frame its picture was taken of, read back here (the same size)
var _watched_screen: Node

# the ad stub (the real AdsService driven through the plugin's own classes)
var _consent_at := -1.0
var _ad_live: InterstitialAd
var _ad_showing: InterstitialAd
var _ad_close_at := 0.0
var _banner_refresh_at := 0.0
var _quit_after := ""
var _late_dismiss := []  # [time, ad]: a second dismissal that comes late (after the screen has gone)
var _next_event := {}  # event -> _clock when it next fires


## The first node to process each frame: notes the time (the frame's scripts run from here).
class _First extends Node:
	var at := 0

	func _init() -> void:
		process_priority = -1000000
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _process(_delta: float) -> void:
		at = Time.get_ticks_usec()


## Every error and warning the engine or a script reports, from any thread. This Mac's GL has no BPTC: the engine
## warns as it converts the high-quality pictures to RGBA8 (a phone holds them as ASTC, no warning): those are
## counted apart, as this Mac's.
class _Log extends Logger:
	const MAC_ONLY := ["not supported by hardware, converting to RGBA8"]
	var mutex := Mutex.new()
	var entries: Array = []
	var mac_only := 0
	var moment := ""

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool,
			error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
		var trace := ""
		for b in script_backtraces:
			if b and not b.is_empty():
				trace += b.format()
		var kind: String = ["ERROR", "WARNING", "SCRIPT ERROR", "SHADER ERROR"][clampi(error_type, 0, 3)]
		mutex.lock()
		if MAC_ONLY.any(func(m: String) -> bool: return m in rationale or m in code):
			mac_only += 1
			mutex.unlock()
			return
		entries.append({"kind": kind, "text": rationale if not rationale.is_empty() else code, "code": code,
				"at": "%s:%d @ %s()" % [file, line, function], "trace": trace.strip_edges(), "moment": moment,
				"thread": "worker" if OS.get_thread_caller_id() != OS.get_main_thread_id() else "main"})
		mutex.unlock()

	func _log_message(message: String, error: bool) -> void:
		if not error:
			return
		mutex.lock()
		entries.append({"kind": "STDERR", "text": message.strip_edges(), "code": "", "at": "", "trace": "", "moment": moment,
				"thread": "worker" if OS.get_thread_caller_id() != OS.get_main_thread_id() else "main"})
		mutex.unlock()

	func count() -> int:
		mutex.lock()
		var n := entries.size()
		mutex.unlock()
		return n


## The banner AdMob would show: its height as the plugin reports it (window pixels), so that AdsService's own sum
## gives this phone's banner in design units.
class _SoakBanner extends AdView:
	func _init() -> void:
		super("soak", AdSize.new(0, 0), AdPosition.BOTTOM)

	func get_height_in_pixels() -> int:
		var tree := Engine.get_main_loop() as SceneTree
		var root_h := tree.root.get_visible_rect().size.y
		return roundi(BANNER_DESIGN * DisplayServer.window_get_size().y / maxf(root_h, 1.0))


## A cheap player for worlds 1 and 2 (the look-ahead bot costs ~70 ms a plan and would read as hitches): swipes and
## taps at a person's rate, more rings when a bandit is near; or the recorded bot's run (a win), replayed.
## A careless one seldom throws (its runs end in a game over: the end panel, the interstitial every fifth one).
class _Pilot extends RefCounted:
	var rng := RandomNumberGenerator.new()
	var replay: Object = null
	var careless := false

	func _init(seed_value: int, recorded: Object = null, is_careless := false) -> void:
		rng.seed = seed_value
		replay = recorded
		careless = is_careless

	func act(w: World) -> void:
		if replay:
			replay.act(w)
			return
		var r := rng.randf()
		if r < 0.022:
			w.jump()
		elif r < 0.030:
			w.down()
		elif r < 0.050:
			w.step_forward()
		elif r < 0.050 + (0.12 if not w.bandits.is_empty() else 0.03) * (0.1 if careless else 1.0):
			w.throw()


func _ready() -> void:
	if not "--child" in OS.get_cmdline_user_args():
		_run_children.call_deferred()
		return
	var a := _args()
	_quit_after = a.get("quit-after", "")
	_mode = a.get("mode", "short")
	_seed = int(a.get("seed", "1"))
	_runs_wanted = int(a.get("cycles", "28" if _mode == "long" else "6"))
	if _mode == "long":
		_run_cap = Vector2(25.0, 70.0)
	_spike_ms = float(a.get("spike-ms", "20"))
	_out = a.get("out", _out)
	_rng.seed = _seed
	_chaos.seed = _seed * 7919 + 13
	OS.add_logger(_log)
	Save.persist = false  # nothing of the soak is written to the player's save
	Save.tutorial_seen = true
	Save.tutorial_learned = 0x7fffffff
	Save.game_overs_since_ad = 4  # the first game over brings the interstitial (then every fifth, as in the game)
	Save.world = 0
	Worlds.current = 0
	process_priority = 1000000  # last: _process measures the frame since _first
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_first)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_all_pictures = _pictures("res://assets")
	if not RenderingServer.has_os_feature("bptc"):  # (perf.gd: this Mac holds high-quality pictures as RGBA8)
		for path in _all_pictures:
			var import := ConfigFile.new()
			if import.load(path + ".import") == OK and int(import.get_value("params", "compress/mode", 0)) == 2 \
					and import.get_value("params", "compress/high_quality", false):
				_hq.append([path, 4.0 / 3.0 if import.get_value("params", "mipmaps/generate", false) else 1.0])
	get_tree().node_added.connect(_on_node_added)
	_px = Capture.DEVICES[DEVICE].size
	_design = Vector2(640.0 * _px.x / _px.y, 640.0)
	Device.debug_insets = Capture.DEVICES[DEVICE].insets * (_design.y / _px.y)
	for i in 3:
		await get_tree().process_frame
	var engine_base := Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)
	_vp = SubViewport.new()
	_vp.size = _px
	_vp.size_2d_override = Vector2i(_design.round())
	_vp.size_2d_override_stretch = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	RenderingServer.viewport_set_measure_render_time(_vp.get_viewport_rid(), true)
	_host = Control.new()
	_host.size = _design
	_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp.add_child(_host)
	_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in 3:
		await get_tree().process_frame
	_own_target = Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) - engine_base
	Nav.custom_viewport = _vp
	Nav.attach(_host)
	_ads_setup()
	for e: String in ["background", "focus", "memory_warning", "back", "late_consent"]:
		_next_event[e] = _event_gap(e)
	print("soak %s, seed %d, %d runs at %s (%d x %d), own render target %.1f MB" % [_mode, _seed, _runs_wanted, DEVICE,
			_px.x, _px.y, _own_target / MB])
	_wall_start = Time.get_ticks_msec()
	_last_frame = Time.get_ticks_usec()
	Nav.go(&"boot")  # the phone's first screen: warm-up, preload, the ads' start, then the menu
	if _quit_after == "menu":
		await _quit_from_menu()
		return
	await _play_all()
	_report_and_quit()


## The parent: runs the two children (boot -> menu -> quit, then the soak) and reads how each one ended.
func _run_children() -> void:
	var exe := OS.get_executable_path()
	var base := PackedStringArray(["--path", ProjectSettings.globalize_path("res://"), "--fixed-fps", "60",
			"--resolution", "200x200", "--always-on-top", "--audio-driver", "Dummy", "res://tests/soak.tscn", "--"])
	var user := OS.get_cmdline_user_args()
	var children := [["boot, menu, ads started, quit", PackedStringArray(["--child", "--quit-after=menu"]), "QUIT TEST DONE"],
			["soak, then quit", PackedStringArray(["--child"]), "SOAK "]]  # (SOAK PASS or SOAK FAIL: it reached its end)
	var results := []
	for c: Array in children:
		var args := base.duplicate()
		args.append_array(user)
		args.append_array(c[1])
		print("\n=== child: %s" % c[0])
		var out := []
		var started := Time.get_ticks_msec()
		var code := OS.execute(exe, args, out, true, false)
		var text := "".join(out)
		print(text.strip_edges())
		var lines := text.strip_edges().split("\n")
		var crashed := "uncaught exception" in text or "Program crashed" in text or "handle_crash" in text \
				or "Segmentation fault" in text or not (code == 0 or code == 1)
		var finished: bool = (c[2] as String) in text
		results.append([c[0], code, crashed, finished, (Time.get_ticks_msec() - started) / 1000.0, lines[-1] if lines.size() else ""])
	print("\nsoak children (how each one ended):")
	var ok := true
	for r: Array in results:
		var good: bool = r[1] == 0 and not r[2] and r[3]
		ok = ok and good
		print("%s  %-32s exit status %d%s, %.0f s%s" % ["PASS" if good else "FAIL", r[0], r[1],
				", CRASHED AT EXIT" if r[2] else (" (a clean quit; its checks failed)" if r[1] == 1 and r[3] else ""),
				r[4], "" if r[3] else ", did not finish (last line: %s)" % r[5]])
	print("SOAK (with its quits) %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


## The first child: boot, the menu, the ads started as on a phone (the consent answered: the SDK starts, a banner,
## an interstitial loaded), then a real quit.
func _quit_from_menu() -> void:
	await _until_screen(&"menu")
	await _wait(0.5)
	Services.ads.call(&"_after_consent")
	var t := 0.0
	while not bool(Services.ads.get(&"_sdk_ready")) and t < 6.0:
		t += get_process_delta_time()
		await _frames(1)
	await _wait(1.5)
	var errors := _log.count()
	print("QUIT TEST: on the menu, ads SDK ready: %s, interstitial loaded: %s, %d errors (+%d of this Mac's); quitting" % [
			Services.ads.get(&"_sdk_ready"), Services.ads.get(&"_interstitial") != null, errors, _log.mac_only])
	for e: Dictionary in _log.entries:
		print("  %s: %s at %s" % [e.kind, e.text, e.at])
	print("  root's children: ", get_tree().root.get_children().map(func(n: Node) -> String: return "%s (%s)" % [n.name, n.get_class()]))
	print("QUIT TEST DONE")
	await _release_viewport()
	get_tree().quit(0 if errors == 0 else 1)


## Before the quit: the logger off (what the teardown reports is read by the parent from the output).
func _release_viewport() -> void:
	await _frames(2)
	OS.remove_logger(_log)


# ----------------------------------------------------------------------------------------------- the player

func _play_all() -> void:
	var order: Array[int] = []
	var guard := Time.get_ticks_msec()
	while _runs_done < _runs_wanted:
		if Time.get_ticks_msec() - guard > 1000 * 60 * (40 if _mode == "long" else 8):
			push_error("soak: stuck at %s (%s), gave up" % [Nav.current_name, _moment])
			return
		var name := Nav.current_name
		if Nav.is_busy() or name == &"boot" or name == &"":
			await _transition_taps()
			continue
		if name == &"menu":
			if order.is_empty():  # each world once in every four runs, in a seeded order
				order = [0, 1, 2, 3]
				_shuffle(order)
			await _on_menu(order)
		elif name == &"settings":
			await _on_settings()
		elif SCREEN_OF.has(name):
			var w := Worlds.current
			if not order.is_empty() and order[0] == w:
				order.pop_front()
			await _play_run()
		else:
			await _frames(1)


## While the wipe runs (or the boot): a finger now and then, as an impatient player's.
func _transition_taps() -> void:
	_moment = "transition"
	if _rng.randf() < 0.06:
		_tap_at(_random_point())
	await _frames(1)


func _on_menu(order: Array[int]) -> void:
	_moment = "menu"
	await _wait(_rng.randf_range(0.3, 1.6))
	if Nav.current_name != &"menu" or Nav.is_busy():
		return
	if _rng.randf() < 0.35:  # the settings, now and then
		var gear := _find_button(["gear"])
		if gear:
			await _tap_button(gear)
			await _until_screen(&"settings")
			return
	var want: int = order[0]
	if Worlds.current != want:
		var card := _world_card(want)
		if card:
			await _tap_button(card)
			await _wait(_rng.randf_range(0.2, 0.9))
		if Worlds.current != want:  # (a tap that missed, the art still loading: picked as the menu does)
			Save.set_option(&"world", want)
			Worlds.current = want
			GameArt.switch_world()
	var play := _find_button(["word_play.png", "PLAY"], ["again"])
	if play:
		await _tap_button(play)
	else:
		Nav.go(Worlds.screen())
	if _rng.randf() < 0.3:  # taps during the wipe
		for i in _rng.randi_range(1, 3):
			await _frames(_rng.randi_range(2, 12))
			_tap_at(_random_point())
	await _until_busy_over()


func _on_settings() -> void:
	_moment = "settings"
	await _wait(_rng.randf_range(0.4, 1.0))
	for i in _rng.randi_range(2, 6):
		if Nav.current_name != &"settings" or Nav.is_busy():
			return
		var r := _rng.randf()
		var screen: Node = Nav.current
		if r < 0.35:  # a switch (vibration, shake, calm motion)
			var switches := screen.find_children("*", "ToggleSwitch", true, false).filter(func(n: Node) -> bool: return n.is_visible_in_tree())
			if not switches.is_empty():
				_count("settings_switch")
				await _tap_control(switches[_rng.randi() % switches.size()])
		elif r < 0.65:  # a volume slider, to nothing and back up (the sound off and on)
			var sliders := screen.find_children("*", "VolumeSlider", true, false).filter(func(n: Node) -> bool: return n.is_visible_in_tree())
			if not sliders.is_empty():
				_count("settings_volume")
				var s: Control = sliders[_rng.randi() % sliders.size()]
				await _drag_control(s, 0.0)
				await _wait(_rng.randf_range(0.1, 0.5))
				if is_instance_valid(s) and s.is_visible_in_tree():
					await _drag_control(s, _rng.randf_range(0.5, 1.0))
		elif r < 0.85:  # the language, often twice (back to where it was)
			var lang := _find_button(["_switch_language"])
			if lang:
				_count("settings_language")
				await _tap_button(lang)
				if _rng.randf() < 0.7:
					await _wait(_rng.randf_range(0.2, 0.8))
					lang = _find_button(["_switch_language"])
					if lang:
						await _tap_button(lang)
		else:  # the credits, then closed
			var info := _find_button(["_show_credits"])
			if info:
				await _tap_button(info)
				await _wait(_rng.randf_range(0.3, 1.0))
				if _rng.randf() < 0.5:
					_send_back()
				else:
					await _tap_at(_design * Vector2(0.06, 0.5))
		await _wait(_rng.randf_range(0.15, 0.6))
	if Nav.current_name == &"settings" and not Nav.is_busy():
		var back := _find_button(["back"])
		if back and _rng.randf() < 0.6:
			await _tap_button(back)
		else:
			_send_back()
		await _until_busy_over()


## One run of the world on screen, from its start card to the screen after its end.
func _play_run() -> void:
	var name := Nav.current_name
	var screen: Node = Nav.current
	var world_id: String = WORLDS[Worlds.current]
	_moment = "%s start" % world_id
	await _wait(SETTLE)
	if not is_instance_valid(screen) or Nav.current != screen:
		return
	var run := {"world": world_id, "start_static_mb": _static_mb(), "start_texture_mb": snappedf(_texture_now() / MB, 0.1),
			"start_nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT), "end": "", "seconds": 0.0}
	var winner := _mode == "long" and world_id == "savanna" and _runs_done % 4 == 0 and _replay_cached()
	var careless := not winner and _rng.randf() < 0.5
	var pilot: Object
	match name:
		&"orbit":
			pilot = OrbitBot.new(_seed + _runs_done, 0.7 if careless else 0.35, 6)
		&"flight":
			pilot = FlightBot.new(_seed + _runs_done, 0.7 if careless else 0.35, 8)
		_:
			pilot = _Pilot.new(_seed + _runs_done, BotReplay.recorded(1) if winner else null, careless)
	# the first touch starts it (a tap), the pilot takes over a moment later (a person reading the card)
	await _wait(_rng.randf_range(0.2, 1.2))
	_tap_at(_play_point())
	await _wait(0.25)
	if not is_instance_valid(screen) or Nav.current != screen:
		return
	screen.set(&"autopilot", pilot)
	var cap := 9999.0 if winner else _rng.randf_range(35.0, 60.0) if careless else _rng.randf_range(_run_cap.x, _run_cap.y)
	var idle_at := _rng.randf_range(3.0, 8.0) if careless else 9999.0  # a careless player stops playing: it ends
	run.careless = careless
	var played := 0.0
	var next_touch := _rng.randf_range(0.3, 1.5)
	var next_pause := _rng.randf_range(4.0, 14.0)
	_moment = "%s play" % world_id
	while is_instance_valid(screen) and Nav.current == screen and not _run_over(screen):
		var dt := get_process_delta_time()
		played += dt
		if _is_paused(screen):
			await _while_paused(screen)
			continue
		if played >= idle_at and screen.get(&"autopilot") != null:
			screen.set(&"autopilot", null)
		if not winner:
			next_touch -= dt
			if next_touch <= 0.0:
				next_touch = _rng.randf_range(0.25, 1.6) * (4.0 if played >= idle_at else 1.0)
				_random_gesture(screen)
		next_pause -= dt
		if next_pause <= 0.0:
			next_pause = _rng.randf_range(6.0, 18.0)
			await _pause_somehow(screen)
			continue
		if played >= cap:  # it has played enough of this one: home from the pause, or Android's back twice
			_moment = "%s leave" % world_id
			await _pause_somehow(screen, true)
			if is_instance_valid(screen) and Nav.current == screen and _is_paused(screen):
				var home := _find_button(["_go_home"])
				if home:
					await _tap_button(home)
				else:
					Nav.go(&"menu")
			run.end = "left from the pause"
			break
		await _frames(1)
	run.seconds = snappedf(played, 0.1)
	if run.end == "" and is_instance_valid(screen) and _run_over(screen):
		run.end = _end_kind(screen)
	if is_instance_valid(screen) and Nav.current == screen and _run_over(screen):
		run.end = _end_kind(screen)
		await _after_end(screen, world_id)
	elif run.end == "":
		run.end = "left (%s)" % Nav.current_name
	run.end_static_mb = _static_mb()
	run.end_texture_mb = snappedf(_texture_now() / MB, 0.1)
	_run_log.append(run)
	_runs_done += 1
	await _until_busy_over()
	if Nav.current_name == &"menu":
		await _menu_sample()


## The ending, then the end panel's choice.
func _after_end(screen: Node, world_id: String) -> void:
	_moment = "%s ending" % world_id
	var t := 0.0
	while is_instance_valid(screen) and Nav.current == screen and not _end_panel_up(screen) and t < 12.0:
		if _rng.randf() < 0.03:  # taps to skip (the player was throwing when it ended)
			_tap_at(_play_point())
		t += get_process_delta_time()
		await _frames(1)
	if not is_instance_valid(screen) or Nav.current != screen:
		return
	_moment = "%s results" % world_id
	await _wait(_rng.randf_range(0.4, 3.0))  # its reveal
	var shared := false
	for attempt in 6:
		if not is_instance_valid(screen) or Nav.current != screen or Nav.is_busy():
			return
		var choices := {"home": 3.0, "again": 3.5, "next": 1.0, "continue": 1.5, "share": 0.0 if shared else 0.8,
				"arrival": 4.0, "back": 0.4}
		var pick := _weighted(choices)
		var b: BaseButton = null
		match pick:
			"home":
				b = _find_button(["_go_home"])
			"again":
				b = _find_button(["_play_again", "arrow-counter", "again"])
			"next":
				b = _find_button(["_go_next"])
			"continue":
				b = _find_button(["_go_on"])
			"share":
				b = _find_button(["share"])
			"arrival":  # his arrival home: CONTINUE on its card brings the panel
				b = _find_button(["ArrivalCard", "arrival"])
			"back":
				_send_back()
				await _wait(0.3)
				continue
		if not b:
			continue
		if pick == "share":
			shared = true
			_count("share")
			await _tap_button(b, false)
			await _wait(_rng.randf_range(0.5, 2.0))
			if _rng.randf() < 0.5:  # shared through another app: the game goes to the background meanwhile
				await _background(_chaos.randf_range(1.0, 20.0))
			continue
		await _tap_button(b)
		if pick == "arrival":
			await _wait(_rng.randf_range(0.6, 2.0))
			continue
		await _until_busy_over()
		return
	if is_instance_valid(screen) and Nav.current == screen:
		Nav.go(&"menu")


## Paused: waits a moment, then resumes (RESUME, or Android's back) or goes home.
func _while_paused(screen: Node) -> void:
	_moment = "%s paused" % WORLDS[Worlds.current]
	await _wait(_rng.randf_range(0.3, 2.5))
	if not is_instance_valid(screen) or Nav.current != screen or not _is_paused(screen):
		return
	var r := _rng.randf()
	if r < 0.08:
		var home := _find_button(["_go_home"])
		if home:
			await _tap_button(home)
			return
	if r < 0.6:
		var resume := _find_button(["resume_game", "RESUME", "word_resume"])
		if resume:
			await _tap_button(resume)
		else:
			screen.call(&"resume_game")
	else:
		_send_back()
	await _wait(0.2)
	_moment = "%s play" % WORLDS[Worlds.current]


## Pauses the run: the HUD's pause button, Android's back, or the app sent away and back.
func _pause_somehow(screen: Node, quiet := false) -> void:
	var r := _rng.randf()
	if r < 0.5:
		var pause := _find_button(["pause_pressed", "pause-fill", "HudPause", "pause"])
		if pause:
			await _tap_button(pause, not quiet)
		else:
			screen.call(&"pause_game")
	elif r < 0.8:
		_send_back()
	else:
		await _background(_chaos.randf_range(0.5, 30.0))
	await _wait(0.15)
	if is_instance_valid(screen) and Nav.current == screen and not _is_paused(screen) and not _run_over(screen):
		screen.call(&"pause_game")  # (a pause that didn't land: the button was covered, the run ended)


func _random_gesture(screen: Node) -> void:
	var r := _rng.randf()
	var p := _play_point()
	if r < 0.55:
		_tap_at(p)
	elif r < 0.70:
		_swipe(p, Vector2(_rng.randf_range(-20, 20), -_rng.randf_range(60, 160)))
	elif r < 0.78:
		_swipe(p, Vector2(_rng.randf_range(-20, 20), _rng.randf_range(60, 140)))
	elif r < 0.88:
		_swipe(p, Vector2(_rng.randf_range(60, 160), _rng.randf_range(-20, 20)))
	elif r < 0.91:
		_swipe(p, Vector2(-_rng.randf_range(60, 160), _rng.randf_range(-20, 20)))
	elif r < 0.95:  # two fingers
		_tap_at(p, 0)
		_tap_at(_play_point(), 1)
	elif r < 0.98:  # a double tap
		_double_tap(p)
	else:  # the pause button by mistake (a thumb at the corner)
		var pause := _find_button(["pause_pressed", "pause-fill", "HudPause"])
		if pause:
			_tap_button(pause, false)


# ----------------------------------------------------------------------------------------------- screens' state

func _is_paused(screen: Node) -> bool:
	return bool(screen.get(&"_paused"))


func _run_over(screen: Node) -> bool:
	if screen.get(&"_ended") != null:  # worlds 1 and 2
		return bool(screen.get(&"_ended"))
	return String(screen.get(&"phase")) in ["won", "dead"]


func _end_panel_up(screen: Node) -> bool:
	if screen.get(&"_results_shown") != null:
		return bool(screen.get(&"_results_shown")) or is_instance_valid(screen.get(&"_arrival"))
	return bool(screen.get(&"_results"))


func _end_kind(screen: Node) -> String:
	var w: Object = screen.get(&"world")
	if w is World:
		return "home" if w.state == World.State.WON else "game over"
	return "won" if String(screen.get(&"phase")) == "won" else "game over"


# ----------------------------------------------------------------------------------------------- input

func _to_px(p: Vector2) -> Vector2:
	return p * (float(_px.y) / _design.y)


## A finger down or up, as a phone's Input sends it: the mouse it emulates first (buttons read that), then the touch.
func _touch(index: int, p: Vector2, pressed: bool) -> void:
	var px := _to_px(p)
	if pressed and _mouse_finger == -1:
		_mouse_finger = index
		_mouse(px, true)
	elif not pressed and index == _mouse_finger:
		_mouse_finger = -1
		_mouse(px, false)
	var t := InputEventScreenTouch.new()
	t.index = index
	t.position = px
	t.pressed = pressed
	_vp.push_input(t)


func _mouse(px: Vector2, pressed: bool) -> void:
	var m := InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_LEFT
	m.pressed = pressed
	m.position = px
	m.global_position = px
	m.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	_vp.push_input(m)


func _drag(index: int, p: Vector2, rel: Vector2) -> void:
	var px := _to_px(p)
	var rel_px := _to_px(rel)
	if index == _mouse_finger:
		var mm := InputEventMouseMotion.new()
		mm.position = px
		mm.global_position = px
		mm.relative = rel_px
		mm.button_mask = MOUSE_BUTTON_MASK_LEFT
		_vp.push_input(mm)
	var d := InputEventScreenDrag.new()
	d.index = index
	d.position = px
	d.relative = rel_px
	d.velocity = rel_px * 60.0
	_vp.push_input(d)


func _tap_at(p: Vector2, finger := 0) -> void:
	if _finger_busy.get(finger, false):
		return
	_finger_busy[finger] = true
	_touch(finger, p, true)
	await _frames(_rng.randi_range(2, 7))
	_touch(finger, p, false)
	_finger_busy[finger] = false


func _double_tap(p: Vector2) -> void:
	await _tap_at(p)
	await _frames(_rng.randi_range(1, 5))
	await _tap_at(p + Vector2(_rng.randf_range(-4, 4), _rng.randf_range(-4, 4)))


func _swipe(p: Vector2, d: Vector2, finger := 0) -> void:
	if _finger_busy.get(finger, false):
		return
	_finger_busy[finger] = true
	_touch(finger, p, true)
	var steps := _rng.randi_range(3, 6)
	var last := p
	for i in steps:
		await _frames(1)
		var q := p + d * float(i + 1) / steps
		_drag(finger, q, q - last)
		last = q
	await _frames(1)
	_touch(finger, last, false)
	_finger_busy[finger] = false


## Taps a button where it is on screen; often twice (a double tap), now and then three times.
func _tap_button(b: Control, doubles := true) -> void:
	if not is_instance_valid(b):
		return
	var at := b.get_global_transform_with_canvas() * (b.size * 0.5)
	await _tap_at(at)
	if doubles and _rng.randf() < 0.25:
		_count("double_tap")
		await _frames(_rng.randi_range(1, 6))
		await _tap_at(at)
		if _rng.randf() < 0.2:
			await _frames(_rng.randi_range(1, 4))
			await _tap_at(at)


func _tap_control(c: Control) -> void:
	await _tap_button(c, false)


## Drags a slider to `k` of its length (pressed at its knob's side, moved, let go).
func _drag_control(s: Control, k: float) -> void:
	var xf := s.get_global_transform_with_canvas()
	var from := xf * Vector2(s.size.x * 0.5, s.size.y * 0.5)
	var to := xf * Vector2(s.size.x * k, s.size.y * 0.5)
	_touch(0, from, true)
	var last := from
	for i in 6:
		await _frames(1)
		var q := from.lerp(to, (i + 1) / 6.0)
		_drag(0, q, q - last)
		last = q
	await _frames(1)
	_touch(0, last, false)


func _send_back() -> void:
	if Nav.current_name in [&"menu", &"boot", &""]:  # (Android's back quits the game on the menu)
		return
	_count("back")
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)


## A point of the play area, where a thumb taps (not the HUD's band, not the banner).
func _play_point() -> Vector2:
	return Vector2(_rng.randf_range(0.12, 0.92) * _design.x, _rng.randf_range(0.25, 0.88) * _design.y)


func _random_point() -> Vector2:
	return Vector2(_rng.randf_range(0.03, 0.97) * _design.x, _rng.randf_range(0.05, 0.95) * _design.y)


## The visible buttons of the screen whose label (what their press calls, their icon or word, their text) has one of
## `any` and none of `none`.
func _find_button(any: Array, none: Array = []) -> BaseButton:
	if not is_instance_valid(Nav.current):
		return null
	var found: Array[BaseButton] = []
	for b: BaseButton in Nav.current.find_children("*", "BaseButton", true, false):
		if not b.is_visible_in_tree() or b.disabled:
			continue
		var tag := _tag(b)
		if NEVER.any(func(n: String) -> bool: return n in tag):
			continue
		if any.any(func(n: String) -> bool: return n in tag) and not none.any(func(n: String) -> bool: return n in tag):
			found.append(b)
	return found[_rng.randi() % found.size()] if not found.is_empty() else null


func _world_card(i: int) -> BaseButton:
	for b: BaseButton in Nav.current.find_children("*", "BaseButton", true, false):
		for c: Dictionary in b.get_signal_connection_list(&"pressed"):
			var cb: Callable = c.callable
			if cb.get_method() == &"_pick_world" and cb.get_bound_arguments() == [i]:
				return b
	return null


func _tag(b: Node) -> String:
	var parts := PackedStringArray([b.name])
	for c: Dictionary in b.get_signal_connection_list(&"pressed"):
		var cb: Callable = c.callable
		if cb.get_method() in [&"_on_pressed", &"_press"]:
			continue
		parts.append(String(cb.get_method()))
		if cb.get_object() and cb.get_object().get_script():
			parts.append((cb.get_object().get_script() as Script).resource_path.get_file())
	if b is Button:
		parts.append((b as Button).text)
	for n in b.find_children("*", "", true, false):
		if n is TextureRect and (n as TextureRect).texture:
			parts.append((n as TextureRect).texture.resource_path.get_file())
		elif n is Label:
			parts.append((n as Label).text)
		var tex: Variant = n.get(&"texture")
		if tex is Texture2D:
			parts.append((tex as Texture2D).resource_path.get_file())
	for key: StringName in [&"caption", &"icon_name", &"text"]:
		var v: Variant = b.get(key)
		if v is String and not v.is_empty():
			parts.append(v)
	var p := b.get_parent()
	while p and p != Nav.current:
		if p.get_script():
			parts.append((p.get_script() as Script).resource_path.get_file().get_basename())
		p = p.get_parent()
	return " ".join(parts)


# ----------------------------------------------------------------------------------------------- the events

func _event_gap(e: String) -> float:
	var mean: float = {"background": 30.0, "focus": 35.0, "memory_warning": 45.0, "back": 22.0, "late_consent": 60.0}[e]
	return _clock + _chaos.randf_range(0.2, 1.8) * mean


func _tick_events() -> void:
	for e: String in _next_event.keys():
		if _clock < _next_event[e]:
			continue
		_next_event[e] = _event_gap(e)
		match e:
			"background":
				_background(_chaos.randf_range(0.5, 40.0))
			"focus":
				_focus_blip()
			"memory_warning":
				_count("memory_warning")
				get_tree().root.propagate_notification(NOTIFICATION_OS_MEMORY_WARNING)
			"back":
				if Nav.current_name in SCREEN_OF or Nav.current_name == &"settings":
					_send_back()
			"late_consent":  # the consent form's answer, late (AdsService._after_consent)
				_count("ads_late_consent")
				Services.ads.call(&"_after_consent")


## The app to the background for `seconds` and back, as iOS tells Godot: focus out, paused, ... resumed, focus in;
## a phone pauses the run on the focus out (the screens' _notification; not on a desktop debug run: called here).
## The first frame back carries the time away (Engine.time_scale for that one frame).
func _background(seconds: float) -> void:
	_count("background")
	var was := _moment
	_moment = "background"
	var root := get_tree().root
	root.propagate_notification(NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_phone_pause()
	await _frames(1)
	root.propagate_notification(NOTIFICATION_APPLICATION_PAUSED)
	await _frames(_chaos.randi_range(1, 4))
	root.propagate_notification(NOTIFICATION_APPLICATION_RESUMED)
	root.propagate_notification(NOTIFICATION_WM_WINDOW_FOCUS_IN)
	root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	_jump_next = seconds
	_moment = was


## A notification banner pulled down or Control Center: focus out and in, no pause of the app.
func _focus_blip() -> void:
	_count("focus")
	var root := get_tree().root
	root.propagate_notification(NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_phone_pause()
	await _frames(_chaos.randi_range(5, 60))
	root.propagate_notification(NOTIFICATION_WM_WINDOW_FOCUS_IN)
	root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_IN)


## What the screens' _notification does on a phone when focus goes: the run pauses (world 3 and 4 deferred).
func _phone_pause() -> void:
	var s: Node = Nav.current
	if not is_instance_valid(s) or not SCREEN_OF.has(Nav.current_name):
		return
	if Nav.current_name == &"game":
		s.call(&"pause_game")
	elif String(s.get(&"phase")) == "play":
		s.call_deferred(&"pause_game")


# ----------------------------------------------------------------------------------------------- the ad stub

## A desktop run's AdsService finishes its consent at once and never starts the SDK; a phone's starts it when the
## consent form answers (AdsService._after_consent -> MobileAds.initialize, its listener -> the banner and the first
## interstitial). The soak answers it at a moment of its own; the editor's AdMob mocks answer the SDK, the banner
## and the loads as the plugin would.
func _ads_setup() -> void:
	_consent_at = _chaos.randf_range(0.5, 10.0)


func _tick_ads() -> void:
	var ads := Services.ads
	if _consent_at >= 0.0 and _clock >= _consent_at:
		_consent_at = -1.0
		_count("ads_consent_answered")
		ads.call(&"_after_consent")
	if not bool(ads.get(&"_sdk_ready")):
		return
	var banner: Variant = ads.get(&"_banner")
	if banner != null and not (banner is _SoakBanner):  # the banner AdsService made: ours in its place (the phone's
		var mine := _SoakBanner.new()  # height), its listener kept
		mine.ad_listener = (banner as AdView).ad_listener
		(banner as AdView).hide()  # (the editor's mock errs on a destroy before its load answers)
		ads.set(&"_banner", mine)
		_banner_refresh_at = _clock + _chaos.randf_range(0.3, 3.0)
	banner = ads.get(&"_banner")
	if banner is _SoakBanner and _clock >= _banner_refresh_at:  # loaded, then AdMob's refreshes (its listener: deferred)
		_banner_refresh_at = _clock + _chaos.randf_range(4.0, 30.0)
		_count("ads_banner_loaded")
		(banner as AdView).call(&"_on_ad_loaded", (banner as AdView).get(&"_uid"))
	# an interstitial loaded (the mock answers AdsService's loader); shown when AdsService takes it
	# (maybe_show_interstitial); it closes a moment later, sometimes oddly
	var current: Variant = ads.get(&"_interstitial")
	if _ad_live and current != _ad_live:
		_ad_showing = _ad_live
		_ad_close_at = _clock + _chaos.randf_range(0.3, 5.0)
		_count("ads_interstitial_shown")
	if current != _ad_live:
		_ad_live = current
		if current != null:
			_count("ads_interstitial_loaded")
	if _ad_showing and _clock >= _ad_close_at:
		var ad := _ad_showing
		_ad_showing = null
		var uid: int = ad.get(&"_uid")
		var r := _chaos.randf()
		var error := {"code": 1, "domain": "soak", "message": "soak"}
		if r < 0.7:
			ad.call(&"_on_interstitial_ad_dismissed_full_screen_content", uid)
		elif r < 0.85:
			_count("ads_failed_to_show")
			ad.call(&"_on_interstitial_ad_failed_to_show_full_screen_content", uid, error)
		elif r < 0.95:
			_count("ads_dismissed_twice")
			ad.call(&"_on_interstitial_ad_dismissed_full_screen_content", uid)
			_late_dismiss.append([_clock + _chaos.randf_range(0.0, 8.0), ad])
		else:
			_count("ads_dismissed_and_failed")
			ad.call(&"_on_interstitial_ad_dismissed_full_screen_content", uid)
			ad.call(&"_on_interstitial_ad_failed_to_show_full_screen_content", uid, error)
	for late: Array in _late_dismiss.duplicate():
		if _clock >= late[0]:
			_late_dismiss.erase(late)
			(late[1] as InterstitialAd).call(&"_on_interstitial_ad_dismissed_full_screen_content", (late[1] as InterstitialAd).get(&"_uid"))


# ----------------------------------------------------------------------------------------------- measuring

func _on_node_added(n: Node) -> void:
	_fresh.append(n.get_instance_id())


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var wall := (now - _last_frame) / 1000.0 - _probe_ms  # (less this test's own looking, last frame: not the game's)
	_probe_ms = 0.0
	_last_frame = now
	var dt := get_process_delta_time()
	if _jump_next > 0.0:  # the frame after a return from the background carried that time; the next ones don't
		_jumped += _jump_next
		Engine.time_scale = _jump_next / maxf(dt / maxf(Engine.time_scale, 0.0001), 0.0001)
		_jump_next = -1.0
	elif _jump_next < 0.0:
		Engine.time_scale = 1.0
		_jump_next = 0.0
	_clock += dt
	_frame += 1
	if not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false)
	if not _vp:
		return
	_log.moment = "%s | %s" % [_moment, Nav.current_name]
	# where we are, and whether these frames are play or a screen's loading
	if Nav.current != _last_screen:
		_last_screen = Nav.current
		_entered_at = _clock
	var name := Nav.current_name
	if SCREEN_OF.has(name):
		_where = WORLDS[Worlds.current]
	else:
		_where = String(name) if name != &"" else "boot"
	var loading := Nav.is_busy() or _clock - _entered_at < SETTLE
	# what first appeared this frame
	_firsts_before = _firsts
	_firsts = PackedStringArray()
	_added_before = _added
	_added = {}
	for id in _fresh:
		var n := instance_from_id(id) as Node
		if not is_instance_valid(n) or not n.is_inside_tree():
			continue
		var what := n.get_class()
		if n.get_script() and not (n.get_script() as Script).resource_path.is_empty():
			what = (n.get_script() as Script).resource_path.get_file()
		_added[what] = _added.get(what, 0) + 1
		_first_seen("node " + what)
		var ci := n as CanvasItem
		if ci and ci.material is ShaderMaterial and (ci.material as ShaderMaterial).shader:
			var sh := (ci.material as ShaderMaterial).shader
			var file := sh.resource_path.get_file() if not sh.resource_path.is_empty() else "inline#%d" % sh.get_instance_id()
			_first_seen("shader %s on %s" % [file, n.get_class()])
		var tex: Variant = n.get(&"texture")
		if tex is Texture2D and not (tex as Texture2D).resource_path.is_empty():
			_first_seen("shows " + (tex as Texture2D).resource_path.get_file())
	_fresh.clear()
	for path in _all_pictures:
		if not _cached.has(path) and ResourceLoader.has_cached(path):
			_cached[path] = true
			_first_seen("loads " + path.get_file())
	var compiles := int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS))
	if compiles != _pipeline_compiles:
		_firsts.append("pipelines +%d" % (compiles - _pipeline_compiles))
		_pipeline_compiles = compiles
	var texture := _texture_now()
	var jump := (texture - _last_tex) / MB if _last_tex > 0.0 else 0.0
	_last_tex = texture
	if not loading:
		_peak_texture = maxf(_peak_texture, texture)
		_peak_where[_where] = maxf(float(_peak_where.get(_where, 0.0)), texture)
		if _peak_texture > _peak_captured + 0.5 * MB:
			_peak_captured = _peak_texture
			var scan_at := Time.get_ticks_usec()
			_peak_pictures = _kept_pictures()
			_probe_ms += (Time.get_ticks_usec() - scan_at) / 1000.0
			_peak_pictures["(where)"] = "%s, %s at %.0f s" % [_where, _moment, _clock]
	# the frame's time: its scripts now, its drawing as the engine reports it RENDER_LAG frames later
	var firsts := _firsts_before.duplicate()
	firsts.append_array(_firsts)
	var added := _added_before.duplicate()
	for k: String in _added:
		added[k] = added.get(k, 0) + _added[k]
	_pending_frames.append({"t": snappedf(_clock, 0.01), "frame": _frame, "where": _where, "moment": _moment,
			"loading": loading, "wall": wall, "scripts": (now - _first.at) / 1000.0, "jump": jump,
			"firsts": firsts, "added": added})
	var rid := _vp.get_viewport_rid()
	var render := RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu()
	if _pending_frames.size() > RENDER_LAG:
		_account(_pending_frames.pop_front(), render)
	if _clock >= _next_sample:
		_next_sample = _clock + 1.0
		_timeline.append([snappedf(_clock, 0.1), _static_mb(), snappedf(texture / MB, 0.1),
				snappedf((Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) - _own_target) / MB, 0.1),
				Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
				Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])
	_tick_events()
	_tick_ads()
	var probe_at := Time.get_ticks_usec()
	_check_buttons(loading)
	_check_panel_pictures()
	_probe_ms += (Time.get_ticks_usec() - probe_at) / 1000.0


## One frame's figures into the table and the spike list: rec is what was seen in that frame (its wall time, its
## scripts, what first appeared), render the drawing time the engine measured for it, reported RENDER_LAG frames later.
func _account(rec: Dictionary, render: float) -> void:
	var wall: float = rec.wall
	var loading: bool = rec.loading
	var own: float = rec.scripts + render
	var s: Dictionary = _stats.get_or_add(rec.where, {"frames": 0, "load_frames": 0, "wall_max": 0.0, "own_max": 0.0,
			"wall20": 0, "own20": 0, "load_wall20": 0, "load_own20": 0, "load_own_max": 0.0, "freezes": 0})
	if loading:
		s.load_frames += 1
		s.load_own_max = maxf(s.load_own_max, own)
		if wall > _spike_ms:
			s.load_wall20 += 1
		if own > _spike_ms:
			s.load_own20 += 1
	else:
		s.frames += 1
		s.wall_max = maxf(s.wall_max, wall)
		s.own_max = maxf(s.own_max, own)
		if wall > _spike_ms:
			s.wall20 += 1
		if own > _spike_ms:
			s.own20 += 1
		if own > FREEZE_MS and rec.where in WORLDS:
			s.freezes += 1
	if own > wall + 4.0 and own > _spike_ms:
		_lag_misses += 1  # (a frame's own work longer than its wall time: the lag below is wrong for this machine)
	if (wall > _spike_ms or own > _spike_ms) and rec.frame > 3:
		_spikes.append({"t": rec.t, "frame": rec.frame, "where": rec.where, "moment": rec.moment,
				"loading": loading, "wall_ms": snappedf(wall, 0.1), "own_ms": snappedf(own, 0.1),
				"script_ms": snappedf(rec.scripts, 0.1), "render_ms": snappedf(render, 0.1),
				"texture_jump_mb": snappedf(rec.jump, 0.1), "firsts": rec.firsts, "added": rec.added})


## Every screen and card, once it has settled: while the banner is up, no button may lie under its strip (AdMob's
## banner is a view of its own over the game: a tap there opens the ad), and a finger on each visible button
## must reach it (the control under that point is the button or inside it; a full-screen scrim of a card on top of
## it is fine). The banner's strip: Device.banner_height over the home bar (Device.bottom_with_banner()).
func _check_buttons(loading: bool) -> void:
	if loading or Nav.is_busy() or _mouse_finger != -1 or not is_instance_valid(Nav.current):
		return
	var buttons: Array[BaseButton] = []
	var sig := PackedStringArray([String(Nav.current_name), str(Device.banner_height)])
	for b: BaseButton in Nav.current.find_children("*", "BaseButton", true, false):
		if b.is_visible_in_tree() and not b.disabled and b.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			buttons.append(b)
			var r := _screen_rect(b)
			sig.append("%d:%d,%d,%d,%d" % [b.get_instance_id(), r.position.x, r.position.y, r.size.x, r.size.y])
	var key := "|".join(sig)
	if key != _buttons_sig:
		_buttons_sig = key
		_buttons_since = _clock
		return
	if _clock - _buttons_since < 0.5 or key == _buttons_checked:
		return
	_buttons_checked = key
	_layouts_checked += 1
	var screen := String(Nav.current_name)
	if SCREEN_OF.has(Nav.current_name):
		screen = WORLDS[Worlds.current]
	var strip := Rect2()
	if Device.banner_height > 0.0:
		var bottom := _design.y - Device.insets().w
		strip = Rect2(0.0, bottom - Device.banner_height, _design.x, Device.banner_height)
	for b in buttons:
		_buttons_seen += 1
		var r := _screen_rect(b)
		var what := "%s: %s" % [screen, _tag(b).left(60)]
		if strip.has_area() and r.intersects(strip):
			_button_fault(what, "under the banner's strip (button %d..%d, strip from %d)" % [r.position.y, r.end.y, strip.position.y])
		var hit := _control_at(r.get_center())
		if hit and hit != b and not b.is_ancestor_of(hit):
			var full := hit.size.x >= _design.x * 0.95 and hit.size.y >= _design.y * 0.95
			var scrim := full and not hit.is_ancestor_of(b)
			if not scrim:
				_button_fault(what, "a finger there reaches %s (%s), not the button" % [hit.name, hit.get_class()])


## Each card over the game (pause, end card, camp: GamePanel), 0.3 s after it opened: its picture of the game
## behind (Ui.blurred_snapshot, made on the GPU) is there and is a picture (not one flat colour: blank, black).
## The first of each mood is saved beside the report (a small PNG) to be looked at.
func _check_panel_pictures() -> void:
	if not is_instance_valid(Nav.current):
		return
	if Nav.current != _watched_screen:
		_watched_screen = Nav.current
		_watched_screen.child_entered_tree.connect(_on_screen_child)
	for p: Node in Nav.current.get_children():
		if not p is GamePanel or not p.is_inside_tree():
			continue
		var id := p.get_instance_id()
		if not _panels_seen.has(id):
			_panels_seen[id] = _clock
			continue
		if _panels_seen[id] < 0.0 or _clock - float(_panels_seen[id]) < 0.3:
			continue
		_panels_seen[id] = -1.0  # (checked)
		_panel_pictures += 1
		var mood := String(p.get(&"_mood"))
		var what := "%s %s at %.1f s" % [_where, mood if mood != "" else "pause", _clock]
		var picture: TextureRect = p.get(&"_picture")
		var img := picture.texture.get_image() if picture and picture.texture else null
		if not img or img.is_empty():
			_panel_faults.append(what + ": no picture")
			continue
		img.convert(Image.FORMAT_RGBA8)
		var lo := 1.0
		var hi := 0.0
		for y in range(4, img.get_height() - 4, maxi(img.get_height() / 12, 1)):
			for x in range(4, img.get_width() - 4, maxi(img.get_width() / 16, 1)):
				var v := img.get_pixel(x, y).get_luminance()
				lo = minf(lo, v)
				hi = maxf(hi, v)
		if hi - lo < 0.04:
			_panel_faults.append(what + ": one flat colour (%.2f..%.2f), %dx%d" % [lo, hi, img.get_width(), img.get_height()])
		var behind: Image = _panel_behind.get(id)
		_panel_behind.erase(id)
		if behind and behind.get_size() == img.get_size():  # the frame it stands for, as the CPU made it before
			var off := 0.0
			var n := 0
			for y in range(0, img.get_height(), 5):
				for x in range(0, img.get_width(), 5):
					var a := img.get_pixel(x, y)
					var b := behind.get_pixel(x, y)
					off += (absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)) / 3.0
					n += 1
			off = off / maxi(n, 1) * 255.0
			if off > 3.0:
				_panel_faults.append(what + ": not the frame behind it (off by %.1f of 255 on average)" % off)
		elif behind:
			_panel_faults.append(what + ": %s, the frame behind %s" % [img.get_size(), behind.get_size()])
		var file := ProjectSettings.globalize_path("res://" + _out.trim_prefix("res://")).path_join(
				"panel_%s.png" % (mood if mood != "" else "pause"))
		if not FileAccess.file_exists(file):
			DirAccess.make_dir_recursive_absolute(file.get_base_dir())
			img.save_png(file)
			if behind:
				behind.save_png(file.replace(".png", "_cpu.png"))


## A card entering the screen takes its picture of the frame drawn next (GamePanel._snapshot_then_enter): that frame
## is read back here too, shrunk as the CPU did before the picture was made on the GPU, to check it against.
func _on_screen_child(n: Node) -> void:
	if n is GamePanel:
		RenderingServer.frame_post_draw.connect(_read_behind.bind(n.get_instance_id()), CONNECT_ONE_SHOT)


func _read_behind(id: int) -> void:  # (by id: a card closed at once is freed before the frame is drawn)
	var p := instance_from_id(id) as GamePanel
	if not p or not is_instance_valid(_vp):
		return
	var at := Time.get_ticks_usec()
	var img := _vp.get_texture().get_image()
	if img and not img.is_empty():
		img.convert(Image.FORMAT_RGBA8)
		img.shrink_x2()
		if p.get(&"_mood") == &"":  # the pause's third
			img.resize(roundi(img.get_width() * 2.0 / 3.0), roundi(img.get_height() * 2.0 / 3.0), Image.INTERPOLATE_LANCZOS)
		else:
			img.shrink_x2()
		_panel_behind[id] = img
	_probe_ms += (Time.get_ticks_usec() - at) / 1000.0


func _screen_rect(c: Control) -> Rect2:
	return c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)


## The control a finger at `p` (design units) lands on: a hover (no button held) and the viewport's answer.
func _control_at(p: Vector2) -> Control:
	var m := InputEventMouseMotion.new()
	m.position = _to_px(p)
	m.global_position = m.position
	_vp.push_input(m)
	return _vp.gui_get_hovered_control()


func _button_fault(what: String, fault: String) -> void:
	var key := "%s: %s" % [what, fault]
	if not _button_faults.has(key):
		_button_faults[key] = snappedf(_clock, 0.1)


func _first_seen(key: String) -> void:
	if not _seen.has(key):
		_seen[key] = _clock
		_firsts.append(key)


## Back on the menu after a run, settled: the cycle's memory.
func _menu_sample() -> void:
	await _wait(1.2)
	if Nav.current_name != &"menu" or Nav.is_busy():
		return
	var scan_at := Time.get_ticks_usec()
	_menu_samples.append({"run": _runs_done, "static_mb": _static_mb(), "texture_mb": snappedf(_texture_now() / MB, 0.1),
			"objects": Performance.get_monitor(Performance.OBJECT_COUNT),
			"resources": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
			"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			"orphans": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), "world_kept": WORLDS[Worlds.current],
			"pictures": _kept_pictures()})
	_probe_ms += (Time.get_ticks_usec() - scan_at) / 1000.0


## The pictures alive now (some reference holds them: ResourceLoader's cache keeps only what is referenced), with
## what each one costs a phone (MB: ASTC 4x4 for the VRAM-compressed ones, RGBA8 for the others; mipmaps +1/3).
func _kept_pictures() -> Dictionary:
	var out := {}
	for path in _all_pictures:
		if not ResourceLoader.has_cached(path):
			continue
		var tex := load(path) as Texture2D
		if not tex:
			continue
		if not _import_info.has(path):
			var import := ConfigFile.new()
			var info := [4.0, 1.0]
			if import.load(path + ".import") == OK:
				info = [1.0 if int(import.get_value("params", "compress/mode", 0)) == 2 else 4.0,
						4.0 / 3.0 if import.get_value("params", "mipmaps/generate", false) else 1.0]
			_import_info[path] = info
		out[path.trim_prefix("res://assets/")] = snappedf(tex.get_width() * tex.get_height() * _import_info[path][0] * _import_info[path][1] / MB, 0.01)
	return out


func _static_mb() -> float:
	return snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / MB, 0.1)


## The texture memory a phone holds now, in bytes (perf.gd's sum: the soak's own render target left out, the
## high-quality pictures counted as the phone's ASTC).
func _texture_now() -> float:
	var bytes := Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) - _own_target
	for h: Array in _hq:
		if ResourceLoader.has_cached(h[0]):
			var tex := load(h[0]) as Texture2D
			if tex:
				bytes -= tex.get_width() * tex.get_height() * 3.0 * float(h[1])
	return bytes


# ----------------------------------------------------------------------------------------------- the report

func _report_and_quit() -> void:
	await _wait(1.0)
	var wall_s := (Time.get_ticks_msec() - _wall_start) / 1000.0
	var errors: Array = []
	_log.mutex.lock()
	errors = _log.entries.duplicate()
	_log.mutex.unlock()
	print("\nsoak %s seed %d: %d runs, %.0f s of play (+%.0f s away in the background) in %.0f s (wall)" % [_mode, _seed,
			_runs_done, _clock - _jumped, _jumped, wall_s])
	print("%-10s %6s %7s %7s %6s %6s %7s %7s %7s" % ["where", "frames", "own max", "wall max", ">20own", ">20wall", "load>20", "loadmax", "freezes"])
	for where: String in ["boot", "menu", "settings"] + WORLDS:
		if not _stats.has(where):
			continue
		var s: Dictionary = _stats[where]
		print("%-10s %6d %7.1f %7.1f %6d %6d %7d %7.1f %7d" % [where, s.frames, s.own_max, s.wall_max, s.own20, s.wall20,
				s.load_own20, s.load_own_max, s.freezes])
	print("(own: the game's work, scripts + drawing, ms; load: a screen's first %.1f s and the wipes)" % SETTLE)
	# memory per run and per cycle
	print("\nruns (world, end, seconds, static MB start->end, texture MB start->end):")
	for r: Dictionary in _run_log:
		print("  %-8s %-20s %6.1f  %6.1f -> %6.1f  %5.1f -> %5.1f" % [r.world, r.end, r.seconds, r.start_static_mb,
				r.get("end_static_mb", 0.0), r.start_texture_mb, r.get("end_texture_mb", 0.0)])
	var growth := _growth()
	print("\nmenu after each run (run: static MB, texture MB, objects, resources, nodes, orphans):")
	for m: Dictionary in _menu_samples:
		print("  %2d: %6.1f %6.1f %7d %6d %5d %4d  (%s)" % [m.run, m.static_mb, m.texture_mb, m.objects, m.resources, m.nodes, m.orphans, m.world_kept])
	for i in range(1, _menu_samples.size()):
		var was: Dictionary = _menu_samples[i - 1].pictures
		var now: Dictionary = _menu_samples[i].pictures
		var more := now.keys().filter(func(k: String) -> bool: return not was.has(k))
		var less := was.keys().filter(func(k: String) -> bool: return not now.has(k))
		var mb_more := 0.0
		for k: String in more:
			mb_more += now[k]
		var mb_less := 0.0
		for k: String in less:
			mb_less += was[k]
		more.sort_custom(func(x: String, y: String) -> bool: return now[x] > now[y])
		print("  after run %d (%s): pictures kept %+d (%.1f MB), let go %d (%.1f MB): %s" % [_menu_samples[i].run,
				_menu_samples[i].world_kept, more.size(), mb_more, less.size(), mb_less,
				", ".join(more.slice(0, 8).map(func(k: String) -> String: return "%s %.1f" % [k, now[k]]))])
	print("growth per run on the menu (world by world, over %d runs): static %+.2f MB, texture %+.2f MB, objects %+.1f, resources %+.1f, nodes %+.2f, orphans %+.2f" % [
			growth.runs, growth.static_mb, growth.texture_mb, growth.objects, growth.resources, growth.nodes, growth.orphans])
	# hitches and what came first
	var play_spikes := _spikes.filter(func(sp: Dictionary) -> bool: return not sp.loading and sp.own_ms > _spike_ms)
	print("\nframes over %.0f ms of own work: %d in play, %d in loading/wipes; over %.0f ms wall: %d (all)" % [_spike_ms,
			play_spikes.size(), _spikes.filter(func(sp: Dictionary) -> bool: return sp.loading and sp.own_ms > _spike_ms).size(),
			_spike_ms, _spikes.filter(func(sp: Dictionary) -> bool: return sp.wall_ms > _spike_ms).size()])
	print("(drawing times paired with their frame %d frames late; frames whose own work outran their wall time: %d)" % [
			RENDER_LAG, _lag_misses])
	var worst := _spikes.duplicate()
	worst.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.own_ms > y.own_ms)
	print("worst frames (t, where, moment, own/wall ms, script/render, texture jump, what first appeared):")
	for sp: Dictionary in worst.slice(0, 14):
		print("  %7.2f %-8s %-18s %5.1f/%5.1f  %5.1f/%5.1f  %+5.1fMB  %s" % [sp.t, sp.where, sp.moment.left(18), sp.own_ms, sp.wall_ms,
				sp.script_ms, sp.render_ms, sp.texture_jump_mb, ", ".join(sp.firsts.slice(0, 6)) if not sp.firsts.is_empty() else str(sp.added.keys().slice(0, 5))])
	print("events injected: ", _events)
	print("texture memory peak (phone, outside loads): %.1f MB (budget %.0f), %s; its pictures by folder (phone MB):" % [
			_peak_texture / MB, BUDGET_MB, _peak_pictures.get("(where)", "")])
	var folders := {}
	for k: String in _peak_pictures:
		if k != "(where)":
			var f := k.get_base_dir()
			folders[f] = folders.get(f, 0.0) + float(_peak_pictures[k])
	var names := folders.keys()
	names.sort_custom(func(x: String, y: String) -> bool: return folders[x] > folders[y])
	print("  " + ", ".join(names.map(func(f: String) -> String: return "%s %.1f" % [f, folders[f]])))
	print("  peak in each place (phone MB): " + ", ".join(_peak_where.keys().map(func(w: String) -> String:
			return "%s %.1f" % [w, _peak_where[w] / MB])))
	var big := _peak_pictures.keys().filter(func(k: String) -> bool: return k != "(where)")
	big.sort_custom(func(x: String, y: String) -> bool: return _peak_pictures[x] > _peak_pictures[y])
	print("  largest: " + ", ".join(big.slice(0, 12).map(func(k: String) -> String: return "%s %.1f" % [k, _peak_pictures[k]])))
	# errors
	var unique := {}
	for e: Dictionary in errors:
		var key: String = e.kind + " " + e.text + " " + e.at
		if not unique.has(key):
			unique[key] = e.duplicate()
			unique[key].count = 0
		unique[key].count += 1
	print("\nerrors and warnings: %d (%d different)" % [errors.size(), unique.size()])
	for key: String in unique:
		var e: Dictionary = unique[key]
		print("  %dx %s: %s\n     at %s [%s thread, during %s]" % [e.count, e.kind, e.text, e.at, e.thread, e.moment])
		if not e.trace.is_empty():
			print("     " + e.trace.replace("\n", "\n     "))
	# verdicts
	var orphan_end: int = _menu_samples[-1].orphans if not _menu_samples.is_empty() else 0
	var orphan_first: int = _menu_samples[0].orphans if not _menu_samples.is_empty() else 0
	var freezes := 0
	for w: String in WORLDS:
		freezes += int(_stats.get(w, {}).get("freezes", 0))
	var enough: bool = growth.runs >= 3.0
	print("buttons: %d checked on %d settled layouts; faults: %d" % [_buttons_seen, _layouts_checked, _button_faults.size()])
	for k: String in _button_faults:
		print("  %6.1f s  %s" % [_button_faults[k], k])
	var checks := [
		["%d runs played over the four worlds" % _runs_done, _runs_done >= _runs_wanted and WORLDS.all(func(w: String) -> bool: return _stats.has(w))],
		["no script or engine error or warning (%d; %d of this Mac's BPTC conversion apart)" % [errors.size(), _log.mac_only], errors.is_empty()],
		["every visible button reachable, none under the banner's strip (%d faults, %d layouts)" % [_button_faults.size(), _layouts_checked],
				_button_faults.is_empty() and _layouts_checked > 0],
		["every card's picture of the game behind it is there (%d cards: %s)" % [_panel_pictures,
				"; ".join(_panel_faults) if not _panel_faults.is_empty() else "none blank"], _panel_faults.is_empty() and _panel_pictures > 0],
		["no frame of play with over %.0f ms of the game's own work (%d)" % [FREEZE_MS, freezes], freezes == 0],
		["texture memory under %.0f MB at phone size (%.1f MB)" % [BUDGET_MB, _peak_texture / MB], _peak_texture / MB < BUDGET_MB],
		["nothing grows run after run on the menu (%s: nodes %+.2f, orphans %+.2f, objects %+.1f, static %+.2f MB, texture %+.2f MB a run)" % [
				"over %d runs" % growth.runs if enough else "too few runs of one world to tell", growth.nodes, growth.orphans, growth.objects, growth.static_mb, growth.texture_mb],
				not enough or (growth.nodes <= 1.0 and growth.objects <= 40.0 and growth.static_mb <= 0.5 and growth.texture_mb <= 0.5 and orphan_end <= orphan_first)],
	]
	var ok := true
	print("")
	for c: Array in checks:
		print("%s  %s" % ["PASS" if c[1] else "FAIL", c[0]])
		ok = ok and c[1]
	var dir := ProjectSettings.globalize_path("res://" + _out.trim_prefix("res://"))
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join("soak_%s_seed%d.json" % [_mode, _seed])
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"mode": _mode, "seed": _seed, "device": DEVICE, "runs": _run_log, "stats": _stats,
				"menu": _menu_samples, "growth": growth, "spikes": _spikes, "timeline": _timeline, "events": _events,
				"errors": errors, "button_faults": _button_faults, "peak_pictures": _peak_pictures, "firsts": _seen, "peak_texture_mb": snappedf(_peak_texture / MB, 0.1), "peak_by_place": _peak_where, "play_seconds": snappedf(_clock, 0.1),
				"wall_seconds": snappedf(wall_s, 0.1), "checks": checks.map(func(c: Array) -> Dictionary: return {"what": c[0], "pass": c[1]}),
				"pass": ok}, " "))
		f.close()
		print("saved ", path)
	print("SOAK %s" % ("PASS" if ok else "FAIL"))
	await _release_viewport()
	get_tree().quit(0 if ok else 1)


## Least-squares slope per run of the menu samples, from the second one (the first visit fills caches).
## Growth per run on the menu, compared world by world: the menu keeps the chosen world's art (GameArt), so a sample
## after a world 1 run holds more than one after a world 3 run, and that is no leak. For each world with two samples
## or more, (last - first) / runs between them; averaged, weighted by those runs. "runs" in the result: the runs
## spanned (0: too few samples to tell).
func _growth() -> Dictionary:
	var out := {"static_mb": 0.0, "texture_mb": 0.0, "objects": 0.0, "resources": 0.0, "nodes": 0.0, "orphans": 0.0}
	var by_world := {}
	for p: Dictionary in _menu_samples.slice(1):  # (the first: before the menu's own caches have filled)
		by_world.get_or_add(p.world_kept, []).append(p)
	var span := 0.0
	for w: String in by_world:
		var pts: Array = by_world[w]
		if pts.size() < 2:
			continue
		var runs := float(pts[-1].run - pts[0].run)
		span += runs
		for key: String in out:
			out[key] += float(pts[-1][key]) - float(pts[0][key])
	for key: String in out:
		out[key] = snappedf(out[key] / span, 0.01) if span > 0.0 else 0.0
	out["runs"] = span
	return out


# ----------------------------------------------------------------------------------------------- small helpers

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _wait(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		await get_tree().process_frame
		t += minf(get_process_delta_time(), 0.1)  # (a background's jump doesn't skip the soak's own waits)


func _until_busy_over() -> void:
	var t := 0
	while Nav.is_busy() and t < 600:
		await get_tree().process_frame
		t += 1
	await _frames(2)


func _until_screen(name: StringName) -> void:
	var t := 0
	while (Nav.is_busy() or Nav.current_name != name) and t < 600:
		await get_tree().process_frame
		t += 1


func _count(what: String) -> void:
	_events[what] = _events.get(what, 0) + 1


func _weighted(choices: Dictionary) -> String:
	var total := 0.0
	for k: String in choices:
		total += choices[k]
	var r := _rng.randf() * total
	for k: String in choices:
		r -= choices[k]
		if r <= 0.0:
			return k
	return choices.keys()[0]


func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp: Variant = a[i]
		a[i] = a[j]
		a[j] = tmp


func _replay_cached() -> bool:
	var path := "%s/bot_%d_%s.json" % [BotReplay.CACHE_DIR, 1, BotReplay._sources_hash()]
	return FileAccess.file_exists(path)


func _pictures(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f in ResourceLoader.list_directory(dir):
		if f.ends_with("/"):
			out.append_array(_pictures(dir.path_join(f)))
		elif f.ends_with(".png") or f.ends_with(".webp") or f.ends_with(".jpg"):
			out.append(dir.path_join(f))
	return out


func _args() -> Dictionary:
	var out := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			out[a.substr(2, a.find("=") - 2)] = a.substr(a.find("=") + 1)
	return out
