extends Node
## The game played by its own bots on a real phone, every frame timed (the owner's iPhone 16 Pro Max, 2026-11-22:
## flicker, a jittery zoom, short freezes). It is an autoload of a test build only (never of the store's project):
##
##   xcrun devicectl device process launch --terminate-existing -e '{"CHAKAZULU_DEVICE_RUN":"1"}' \
##       --device <udid> com.HaizStudio.ChakaZulu
##
## Without that variable it does nothing. With it, it waits for the menu, then plays the four worlds three times:
##   pass 1  cold: each world's first run since the launch, timing only
##   pass 2  warm: the same again, timing only (a hitch that is gone was a first use)
##   pass 3  pictures: bursts of consecutive frames read back, to see a one-frame flicker (its frames are flagged)
## Nothing of the player's is written (Save.persist off) and no full-screen ad is shown. Results: user://device_run/
## (the app's Documents folder): seg_<n>.f32 (COLUMNS float32 a frame), b<burst>_<i>.jpg, meta.json, done.txt.

const DIR := "user://device_run"
## One float32 each, a frame.
const COLUMNS := ["dt_ms", "delta_ms", "process_ms", "flags", "scale", "cam_x", "cam_y", "scroll", "ticks", "hero_x",
		"hero_y", "static_mb"]
const F_CAPTURE := 1  ## a frame read back or a picture written: its time is the test's, not the game's
const F_BUSY := 2  ## a screen change under way
const F_HITSTOP := 4  ## the game holds the picture on purpose (a blow landing)
const F_RESULTS := 8
const F_ENDED := 16
const F_READY := 32
const BURST := 8  ## frames in a row
const PASSES := [
	{"name": "cold", "seconds": [120.0, 120.0, 45.0, 45.0], "pictures": false},  # (worlds 1 and 2: the whole level, 107 s)
	{"name": "warm", "seconds": [30.0, 30.0, 25.0, 25.0], "pictures": false},
	{"name": "pictures", "seconds": [30.0, 30.0, 18.0, 18.0], "pictures": true},
]

var _on := false
var _recording := false
var _rows := PackedFloat32Array()
var _frames := 0
var _last_us := 0
var _t0 := 0
var _segments: Array = []
var _events: Array = []
var _seconds: Array = []
var _second_at := 0.0
var _pictures := false
var _burst_left := 0
var _burst_id := 0
var _burst_images: Array = []
var _burst_wait := 0.0
var _capture_flag := false
var _last_scale := 0.0
var _last_screen := &""
var _last_banner := -1.0
var _world := 0
var _label: Label
var _time_scale := 1.0  ## CHAKAZULU_DEVICE_RUN_SCALE: the passes' lengths times this (a quick try)


func _ready() -> void:
	_on = OS.get_environment("CHAKAZULU_DEVICE_RUN") == "1" or "--device-run" in OS.get_cmdline_args() \
			or "--device-run" in OS.get_cmdline_user_args()
	set_process(_on)
	if not _on:
		return
	process_priority = 1000  # after the screens: the camera is placed when it is read
	if OS.get_environment("CHAKAZULU_DEVICE_RUN_SCALE").is_valid_float():
		_time_scale = OS.get_environment("CHAKAZULU_DEVICE_RUN_SCALE").to_float()
	Save.persist = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var old := DirAccess.open(DIR)
	if old:
		for f in old.get_files():
			old.remove(f)
	_t0 = Time.get_ticks_usec()
	_note("launch")
	_run.call_deferred()


func _notification(what: int) -> void:
	if not _on:
		return
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT: _note("focus out")
		NOTIFICATION_APPLICATION_FOCUS_IN: _note("focus in")
		NOTIFICATION_APPLICATION_PAUSED: _note("app paused")
		NOTIFICATION_APPLICATION_RESUMED: _note("app resumed")
		NOTIFICATION_OS_MEMORY_WARNING: _note("memory warning")


func _run() -> void:
	await _wait_for(func() -> bool: return Nav.current_name == &"menu" and not Nav.is_busy(), 40.0)
	_note("menu reached")
	var layer := CanvasLayer.new()
	layer.layer = 120
	_label = Label.new()
	_label.position = Vector2(70, 4)
	_label.add_theme_font_size_override(&"font_size", 13)
	_label.modulate = Color(1, 1, 1, 0.55)
	layer.add_child(_label)
	add_child(layer)
	_begin("menu", -1, "start")
	await _wait(4.0)
	await _end()
	for p: Dictionary in PASSES:
		_pictures = p.pictures
		for k in 4:
			await _play(k, p.name, p.seconds[k] * _time_scale)
	_pictures = false
	_label.text = "TEST RUN DONE. You can close the game."
	_note("done")
	_write_meta(true)
	if not Config.is_mobile:  # a try on a computer ends by itself
		get_tree().quit()


## One world played by its bot for `seconds` (a run that ends is looked at on its end card, then begun again).
func _play(k: int, pass_name: String, seconds: float) -> void:
	_world = k
	_label.text = "test run: %s, world %d" % [pass_name, k + 1]
	Save.game_overs_since_ad = 0  # no full-screen ad in a bot's run
	var t := Time.get_ticks_usec()
	if Worlds.current != k:
		Worlds.current = k
		GameArt.switch_world()
		_note("world %d art asked for: %d ms" % [k + 1, (Time.get_ticks_usec() - t) / 1000])
	await _wait(1.0)
	_begin("w%d" % (k + 1), k, pass_name)
	var left := seconds
	var run := 0
	while left > 0.0:
		run += 1
		t = Time.get_ticks_usec()
		Nav.go(Worlds.screen(), {})
		await _wait_for(func() -> bool: return not Nav.is_busy() and Nav.current_name == Worlds.screen(), 20.0)
		_note("w%d run %d on screen after %d ms" % [k + 1, run, (Time.get_ticks_usec() - t) / 1000])
		var g: Node = Nav.current
		g.set(&"autopilot", _bot(k, run))
		var began := Time.get_ticks_usec()
		if _pictures and run == 1:  # the pause panel, its picture of the game behind made on the GPU: seen on the phone
			await _wait(minf(6.0, left * 0.3))
			if is_instance_valid(g) and not _over(g, k) and g.has_method(&"pause_game"):
				_note("w%d pause" % (k + 1))
				g.call(&"pause_game")
				await _wait(1.4)
				await _shot("pause_w%d" % (k + 1))
				if is_instance_valid(g):
					g.call(&"resume_game")
					_note("w%d resume" % (k + 1))
		await _wait_for(func() -> bool: return _over(g, k), left)
		left -= (Time.get_ticks_usec() - began) / 1e6
		if is_instance_valid(g) and _over(g, k):
			_note("w%d run %d over: %s" % [k + 1, run, _how(g, k)])
			await _wait_for(func() -> bool: return g.get(&"_results_shown") == true or g.get(&"_results") == true, 14.0)
			_note("w%d end card" % (k + 1))
			await _wait(2.5)
			await _shot("card_%s_w%d_%d" % [pass_name, k + 1, run])
			left -= 4.0
			Save.game_overs_since_ad = 0
	_note("w%d leaving" % (k + 1))
	Nav.go(&"menu")
	await _wait_for(func() -> bool: return not Nav.is_busy() and Nav.current_name == &"menu", 20.0)
	await _wait(1.5)
	await _end()


## One picture of the screen as it is now (a quarter of its size); its frame is left out of the pacing.
func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img and not img.is_empty():
		img.shrink_x2()
		img.shrink_x2()
		img.save_jpg("%s/%s.jpg" % [DIR, shot_name], 0.85)
	_capture_flag = true
	_note("picture " + shot_name)


func _bot(k: int, run: int) -> Object:
	match k:
		2:
			return OrbitBot.new(run)
		3:
			return FlightBot.new(run)
	# (the recorded run of tests/bot_replay.gd: its key is worked out from script sources an export does not hold,
	# so the test build carries the two recordings as files of its own)
	var replay := BotReplay.new()
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tests/device_bot_%d.json" % k))
	if data is Dictionary:
		for t: String in data.inputs:
			var actions: Array[StringName] = []
			for a: String in data.inputs[t]:
				actions.append(StringName(a))
			replay.inputs[int(t)] = actions
	else:
		_note("no recording for world %d" % (k + 1))
	return replay


func _over(g: Node, k: int) -> bool:
	if not is_instance_valid(g):
		return true
	if k < 2:
		return g.world.state != World.State.RUNNING
	return g.phase == &"won" or g.phase == &"dead"


func _how(g: Node, k: int) -> String:
	if k < 2:
		return "%s at tick %d, %.0f%% of the way" % ["won" if g.world.state == World.State.WON else "lost (%s)" % g.world.death_reason,
				g.world.ticks, 100.0 * float(g.world.progress())]
	return String(g.phase)


# ---------------------------------------------------------------- measuring

func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	var dt := (now - _last_us) / 1000.0 if _last_us > 0 else 0.0
	_last_us = now
	if Nav.current_name != _last_screen:
		_last_screen = Nav.current_name
		_note("screen " + String(_last_screen))
	if Device.banner_height != _last_banner:
		_last_banner = Device.banner_height
		_note("banner height %.0f" % _last_banner)
	var clock := (now - _t0) / 1e6
	if clock - _second_at >= 1.0:
		_second_at = clock
		_seconds.append([snappedf(clock, 0.01),
				snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, 0.1),
				snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
				snappedf(OS.get_static_memory_usage() / 1048576.0, 0.1),
				int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
				int(Performance.get_monitor(Performance.OBJECT_COUNT)),
				int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
				int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))])
	if not _recording:
		return
	var g: Node = Nav.current
	var flags := 0
	var zoom := 0.0
	var cam := Vector2.ZERO
	var scroll := 0.0
	var ticks := 0.0
	var hero := Vector2.ZERO
	if Nav.is_busy():
		flags |= F_BUSY
	if is_instance_valid(g) and g.get(&"_stage") is Node2D and g.get(&"world") != null:
		var stage: Node2D = g.get(&"_stage")
		zoom = stage.scale.x
		cam = stage.position
		var tick: Variant = g.world.get(&"ticks")  # (worlds 3 and 4 keep a clock in seconds instead)
		ticks = float(tick) if tick != null else float(g.world.get(&"time"))
		if g.get(&"_results_shown") == true or g.get(&"_results") == true:
			flags |= F_RESULTS
		if _world < 2 and g.get(&"_freeze") != null:
			if g._freeze > 0.0:
				flags |= F_HITSTOP
			if g._ended:
				flags |= F_ENDED
			if g._ready_to_start:
				flags |= F_READY
			scroll = lerpf(g.world.prev_scroll, g.world.scroll, g.world.alpha)
			var h: Node2D = g.view.get(&"_hero")
			if h:
				hero = h.get_global_transform_with_canvas().origin
		elif _world >= 2:
			if g.phase == &"won" or g.phase == &"dead":
				flags |= F_ENDED
			if g.phase == &"ready":
				flags |= F_READY
	if _capture_flag:
		flags |= F_CAPTURE
		_capture_flag = false
	if _pictures:
		flags |= _picture_step(dt, zoom)
	_rows.append_array(PackedFloat32Array([dt, delta * 1000.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			float(flags), zoom, cam.x, cam.y, scroll, ticks, hero.x, hero.y, OS.get_static_memory_usage() / 1048576.0]))
	_frames += 1
	_last_scale = zoom


## Pass 3: a burst of BURST frames in a row every few seconds, sooner when the camera zooms fast, kept at a quarter
## of their size and written once the burst is over (one a frame). Returns F_CAPTURE on the frames it touches.
func _picture_step(dt: float, zoom: float) -> int:
	_burst_wait -= dt / 1000.0
	if _burst_left > 0:
		var img := get_viewport().get_texture().get_image()
		img.shrink_x2()
		img.shrink_x2()
		_burst_images.append([img, _frames])
		_burst_left -= 1
		_capture_flag = true
		return F_CAPTURE
	if not _burst_images.is_empty():
		var entry: Array = _burst_images.pop_front()
		(entry[0] as Image).save_jpg("%s/b%03d_%06d.jpg" % [DIR, _burst_id, entry[1]], 0.82)
		_capture_flag = true
		return F_CAPTURE
	var zooming := _last_scale > 0.0 and zoom > 0.0 and absf(zoom / _last_scale - 1.0) > 0.004
	if _burst_wait <= 0.0 or (zooming and _burst_wait <= 2.2):
		_burst_wait = 4.5
		_burst_id += 1
		_burst_left = BURST
		_events.append([snappedf((Time.get_ticks_usec() - _t0) / 1e6, 0.001), "burst %d at frame %d%s" % [_burst_id,
				_frames, " (zooming)" if zooming else ""]])
	return 0


func _begin(seg_name: String, world: int, pass_name: String) -> void:
	_rows = PackedFloat32Array()
	_frames = 0
	_burst_wait = 3.0
	_segments.append({"name": seg_name, "world": world, "pass": pass_name, "t": (Time.get_ticks_usec() - _t0) / 1e6})
	_recording = true


func _end() -> void:
	_recording = false
	while not _burst_images.is_empty():
		var entry: Array = _burst_images.pop_front()
		(entry[0] as Image).save_jpg("%s/b%03d_%06d.jpg" % [DIR, _burst_id, entry[1]], 0.82)
	_burst_left = 0
	var seg: Dictionary = _segments[-1]
	seg.frames = _frames
	seg.file = "seg_%02d.f32" % (_segments.size() - 1)
	var f := FileAccess.open("%s/%s" % [DIR, seg.file], FileAccess.WRITE)
	if f:
		f.store_buffer(_rows.to_byte_array())
		f.close()
	_rows = PackedFloat32Array()
	_write_meta(false)
	await get_tree().process_frame


func _write_meta(done: bool) -> void:
	var screen := DisplayServer.screen_get_size()
	var meta := {
		"columns": COLUMNS, "segments": _segments, "events": _events, "seconds": _seconds,
		"seconds_columns": ["t", "texture_mb", "video_mb", "static_mb", "nodes", "objects", "draw_calls", "orphans"],
		"device": {"model": OS.get_model_name(), "os": OS.get_name() + " " + OS.get_version(), "screen": [screen.x, screen.y],
			"refresh": DisplayServer.screen_get_refresh_rate(), "window": [get_window().size.x, get_window().size.y],
			"view": [get_viewport().get_visible_rect().size.x, get_viewport().get_visible_rect().size.y],
			"max_fps": Engine.max_fps, "vsync": DisplayServer.window_get_vsync_mode(), "debug": OS.is_debug_build(),
			"renderer": RenderingServer.get_video_adapter_name(), "driver": RenderingServer.get_video_adapter_api_version(),
			"low_processor": OS.low_processor_usage_mode, "cores": OS.get_processor_count()},
		"done": done,
	}
	var f := FileAccess.open(DIR + "/meta.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(meta))
		f.close()
	if done:
		var d := FileAccess.open(DIR + "/done.txt", FileAccess.WRITE)
		if d:
			d.store_string("done")
			d.close()


func _note(text: String) -> void:
	_events.append([snappedf((Time.get_ticks_usec() - _t0) / 1e6, 0.001), text])
	print("[device run] %.2f %s" % [(Time.get_ticks_usec() - _t0) / 1e6, text])


func _wait(seconds: float) -> void:
	var until := Time.get_ticks_usec() + int(seconds * 1e6)
	while Time.get_ticks_usec() < until:
		await get_tree().process_frame


func _wait_for(done: Callable, seconds: float) -> void:
	var until := Time.get_ticks_usec() + int(seconds * 1e6)
	while Time.get_ticks_usec() < until and not done.call():
		await get_tree().process_frame
