extends Node
## Performance check: plays the level at a phone's size, off screen, the bot's recorded run giving
## the input (BotReplay: no look-ahead cost in the frame), and reports per phase (menu, the run,
## paused, the end panel, the menu again) the texture and video memory, draw calls, objects, the
## work done per frame (worst and 99th percentile), the memory the CPU side uses (RAM: sounds,
## scripts, nodes; debug builds) and the node count, against the budgets:
## texture memory under 80 MB, no frame of play over 16 ms of work (desktop), no node left behind
## once back on the menu. Exit code 1 if one fails. It also lists the pictures first loaded during
## the run (each one a hitch and more memory: they belong in the preload) and the memory over time.
##
## Work per frame = the wall time from one frame to the next, with vsync off and --fixed-fps 60
## (game time stays exact, frames don't wait for the screen): everything the frame did, scripts,
## drawing and the GPU, but also whatever else the machine did meanwhile. script_ms is the time of
## every node's _process (between a first and a last node), render_ms the CPU side of drawing the
## phone's screen, own_ms their sum. The budget holds when no frame's own_ms reaches 16 ms and the
## wall time's 99th percentile stays under 16 ms (single long wall frames with a small own_ms are
## other programs: they are listed, not counted). Godot's TIME_PROCESS monitor is the worst of the
## last second, not a frame's time: not used.
##
## Godot --path . --fixed-fps 60 --resolution 200x200 --always-on-top res://tests/perf.tscn -- \
##     [--device=iphone15_2556x1179 | --size=2556x1179] [--seconds=40] [--pause-at=20] [--ads=on]
##     [--jump-mb=4] [--hide=soil,tufts] [--textures=12] [--load-profile=12] [--out=build/perf/perf.json] [--world=2]
##     [--draws=20] [--shot=frame.png] [--redraws=14] [--plain]
## --device takes a size and notches from tests/capture.gd (default iphone15_2556x1179); --seconds
## plays that much of the run (default: the whole level, about 2 minutes); --pause-at pauses the
## run that many seconds in (default 20); --ads=on keeps room for the ad banner; --jump-mb lists every
## frame whose texture memory grew by more than that (default 4 MB), with the nodes added then;
## --hide hides the game screen's nodes with those names (wildcards: as tests/strip.gd), for an A/B
## of what one layer costs (run both on a quiet machine: the frame times move with its load);
## --textures lists, at the end of each phase, that many of the biggest pictures in memory (size,
## MB from the import settings) and what the menu holds after a run that it didn't before (all of
## them in the JSON); --load-profile lists where the level's longest opening frame spent its time:
## the longest gaps between one node entering the tree and the next (the work of the node before the
## gap, or of its parent's code after adding it), that many of them. --draws lists, at the pause, the layers that
## cost the most draw calls (_draws_by_layer()); with it --shot saves that frozen frame (old and new code compared).
## --redraws=N lists the N kinds of node that cost the most by drawing themselves again during the run (their draw code
## runs after every _process, outside script_ms: drawing_ms is its total per frame, deferred calls included).
## --plain leaves the render time unmeasured (render_ms 0): on this Mac's OpenGL each of its timestamps waits for the
## GPU to catch up, a third of a frame's wall time in the Savanna; with it the wall time is the CPU's alone.
## macOS skips drawing a covered window: such frames are drawn on demand (force_draw), so the
## numbers hold, but keep --always-on-top. The first run records the bot (about 5 minutes, then
## kept in build/qa/). Frame times are only meaningful on a quiet machine (others' renders and
## builds show up as long frames: compare script_ms and render_ms).
##
## Texture memory counts what Godot allocates, minus this tool's own off-screen picture of the
## phone's screen (measured before the game loads; a phone draws straight to its screen).

const Capture := preload("res://tests/capture.gd")
const TEXTURE_BUDGET_MB := 80.0  ## at 2556 x 1179 (the brief)
const FRAME_BUDGET_MS := 16.0  ## work per frame during play, on a desktop
const SETTLE := 0.6  ## seconds after a screen change before its frames count
const MB := 1024.0 * 1024.0

var _vp: SubViewport
var _phase := ""  # the phase being sampled ("" = none)
var _samples := {}  # phase -> metric -> Array of values
var _own_target := 0.0  # bytes of texture memory of this tool's SubViewport
var _engine_base := 0.0  # bytes of texture memory before anything was loaded
var _undrawn := 0  # frames macOS didn't draw (covered window)
var _nodes := {}  # phase -> node count at its end
var _last_frame := 0  # Time.get_ticks_usec() of the last frame
var _timeline := []  # every 5 s of the run: [seconds, texture MB, nodes, draw calls]
var _phase_wall := {}  # phase -> wall seconds it lasted
var _first := _First.new()  # processes before every other node: the start of the frame's scripts
var _all_pictures := PackedStringArray()  # every picture in res://assets
var _hq := []  # [path, 4/3 with mipmaps else 1]: high-quality VRAM pictures, where this machine has no BPTC (_texture_now)
var _cached := {}  # picture path -> true once in the resource cache
var _late_loads := []  # [seconds into the run, path] of pictures first loaded during the run
var _run_clock := -1.0  # seconds into the run (-1: not in the run)
var _spikes := []  # frames of play over the budget (wall), or with 3/4 of it of own work: [s, work, script, render, drawing code and deferred calls, rendering server ms, s since the launch]
var _jumps := []  # texture memory jumps over 4 MB in a frame: [s, phase, MB, the nodes added then]
var _added := {}  # what entered the tree since the last frame: script or class -> count
var _added_before := {}  # ... and in the frame before (the one just drawn)
var _last_texture := 0.0
var _jump_mb := 4.0  # texture memory growth in one frame worth listing (--jump-mb)
var _list_textures := 0  # how many of the biggest textures to print per phase (--textures; 0: none)
var _textures := {}  # phase -> every texture in memory at its end: [MB, path or "", "w x h"], biggest first
var _profile_load := 0  # how many of the opening frame's longest gaps to list (--load-profile; 0: none)
var _load_events := []  # while the level opens: [usec, what entered the tree] ("" marks a frame's start)
var _script_end := 0  # usec at the end of the last frame's scripts (this node's _process)
var _pre_draw := 0  # usec when the rendering server began the last frame's drawing
var _post_draw := 0  # ... and ended it
var _redraw_list := 0  # how many kinds of redrawn node to list (--redraws; 0: none)
var _redraws := {}  # kind of node -> [times it drew itself during the run, usec of it]
var _redraw_root: Node
var _redraw_prev := ""  # the node whose draw code runs now ("": none yet this frame)
var _redraw_at := 0  # usec of the last draw signal
var _redraw_frames := 0  # frames of the run watched


## The first node to process each frame: notes the time.
class _First extends Node:
	var at := 0

	func _init() -> void:
		process_priority = -1000000
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _process(_delta: float) -> void:
		at = Time.get_ticks_usec()


func _ready() -> void:
	Save.persist = false
	Save.tutorial_seen = true
	Save.tutorial_learned |= Tutorial.MOON  # (world 2's lessons too)
	var a := _args()
	var device: String = a.get("device", "iphone15_2556x1179")
	var px: Vector2i = Capture.DEVICES[device].size if Capture.DEVICES.has(device) else Vector2i(2556, 1179)
	var insets: Vector4 = Capture.DEVICES[device].insets if Capture.DEVICES.has(device) else Vector4.ZERO
	if a.has("size"):
		var parts: PackedStringArray = a.size.split("x")
		px = Vector2i(int(parts[0]), int(parts[1]))
		device = "%dx%d" % [px.x, px.y]
		insets = Vector4.ZERO
	var design := Vector2(640.0 * px.x / px.y, 640.0)
	var k := design.y / px.y
	Device.debug_insets = insets * k
	Device.banner_height = 50.0 * px.y / 411.0 * k if a.get("ads", "off") == "on" else 0.0
	if a.has("world"):  # (--world=2: the second world, its level and its art)
		Worlds.current = int(a.world) - 1
		Save.world = Worlds.current
	if a.has("level"):  # (--level=FILE: measured on that level, not the one being edited)
		preload("res://tests/level_pack.gd").use(a.level)
	var replay := BotReplay.recorded(1)  # before measuring: the first time it takes minutes
	_jump_mb = float(a.get("jump-mb", "4"))
	_list_textures = int(a.get("textures", "0"))
	_profile_load = int(a.get("load-profile", "0"))
	process_priority = 1000000  # last: _process measures the frame's scripts since _first
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_first)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_all_pictures = _pictures("res://assets")
	if not RenderingServer.has_os_feature("bptc"):
		for path in _all_pictures:
			var import := ConfigFile.new()
			if import.load(path + ".import") == OK and int(import.get_value("params", "compress/mode", 0)) == 2 \
					and import.get_value("params", "compress/high_quality", false):
				_hq.append([path, 4.0 / 3.0 if import.get_value("params", "mipmaps/generate", false) else 1.0])
	get_tree().node_added.connect(func(n: Node) -> void:
		var what: String = n.get_script().resource_path.get_file() if n.get_script() else n.get_class()
		_added[what] = _added.get(what, 0) + 1
		if _profile_load > 0 and _phase == "load":
			_load_events.append([Time.get_ticks_usec(), "%s %s" % [what, n.name]]))

	for i in 3:
		await get_tree().process_frame
	_engine_base = Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)
	_vp = SubViewport.new()
	_vp.size = px
	_vp.size_2d_override = Vector2i(design.round())
	_vp.size_2d_override_stretch = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	RenderingServer.viewport_set_measure_render_time(_vp.get_viewport_rid(), not a.has("plain"))
	RenderingServer.frame_pre_draw.connect(_on_pre_draw)
	RenderingServer.frame_post_draw.connect(func() -> void: _post_draw = Time.get_ticks_usec())
	_redraw_list = int(a.get("redraws", "0"))
	var host := Control.new()
	host.size = design
	_vp.add_child(host)
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in 3:
		await get_tree().process_frame
	_own_target = Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) - _engine_base
	Nav.custom_viewport = _vp
	Nav.attach(host)

	print("perf at %s (%d x %d), own render target %.1f MB, engine %.1f MB" % [device, px.x, px.y, _own_target / MB, _engine_base / MB])
	# The boot screen's warm-up (the effects' shaders, the confetti atlas: boot_screen.gd), timed apart
	# (a frame of the logo, not the level's opening), then the menu (the game's pictures preload
	# meanwhile, as after the logo).
	var warm_from := Time.get_ticks_usec()
	Fx.warm_up(host)
	print("  the boot's warm-up (Fx.warm_up): %.1f ms in one frame" % [(Time.get_ticks_usec() - warm_from) / 1000.0])
	GameArt.preload_art()
	Nav.go(&"menu")
	await _settle()
	await _sample("menu", 3.0)
	_note_loads(-1.0)  # what the menu and the preload brought in
	# The run: loading is timed apart (a screen change, not play).
	_phase = "load"
	var bests := [Save.best_bobs, Save.best_stars, Save.best_score_3, Save.best_stars_3, Save.best_progress_3,
			Save.best_score_4, Save.best_stars_4, Save.best_progress_4]
	var stars := Worlds.is_stars()  # (world 3, the Star Weave: its own screen and rules)
	var sky := Worlds.is_sky()  # (world 4, Sky Pilot: its own too)
	var screen_name := &"orbit" if stars else (&"flight" if sky else &"game")
	if stars:
		Nav.go(&"orbit", {})
	elif sky:
		Nav.go(&"flight", {})
	else:
		Nav.go(&"game", {"world": World.new()})
	while Nav.is_busy() or Nav.current_name != screen_name:
		await get_tree().process_frame
	var game: Node = Nav.current
	game.autopilot = OrbitBot.new(1) if stars else (FlightBot.new(1) if sky else replay)
	var running := func() -> bool:
		if sky:
			return game.world.state in [FlightWorld.State.READY, FlightWorld.State.RUNNING]
		return game.world.state == (OrbitWorld.State.RUNNING if stars else World.State.RUNNING)
	for name: String in String(a.get("hide", "")).split(",", false):  # A/B: what a layer costs
		for n: Node in game.find_children(name, "CanvasItem", true, false):
			n.visible = false
	if _redraw_list > 0:
		_watch_redraws(game)
	await _wait(SETTLE)
	_phase = "run"
	_run_clock = 0.0
	var seconds := float(a.get("seconds", "0"))
	var pause_at := float(a.get("pause-at", "20"))
	var t := 0.0
	var paused := false
	var next_mark := 0.0
	while running.call() and (seconds <= 0.0 or t < seconds):
		if t >= next_mark:
			next_mark += 5.0
			_note_loads(t)
			_timeline.append([snappedf(t, 0.1), snappedf(_texture_now() / MB, 0.1),
					Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
					_vp.get_render_info(Viewport.RENDER_INFO_TYPE_CANVAS, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)])
		if not paused and t >= pause_at:
			paused = true
			_phase = ""
			if int(a.get("draws", "0")) > 0:
				await _draws_by_layer(game, int(a.draws))
			game.pause_game()
			await _wait(SETTLE)
			await _sample("paused", 2.0)
			game.resume_game()
			_phase = "run"
		await get_tree().process_frame
		t += get_process_delta_time()
	_nodes["run"] = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	_run_clock = -1.0
	_phase = ""
	if not running.call():
		_phase = ""
		await _wait(3.5)  # the panel's arrival
		await _sample("results", 2.0)
	if stars:
		print("  the run: %s after %.1f s of play, score %d" % [OrbitWorld.State.keys()[game.world.state], game.world.time, game.world.score])
	elif sky:
		print("  the run: %s after %.1f s of play, score %d" % [FlightWorld.State.keys()[game.world.state], game.world.time, game.world.score])
	else:
		print("  the run: %s after %.1f s of play, %d Red Bobs" % [World.State.keys()[game.world.state], game.world.ticks * World.TICK, game.world.bobs])
	# Back on the menu: nothing of the run may stay behind. (The records go back as they were: a new
	# best adds a star to the menu, not a leak.)
	Save.best_bobs = bests[0]
	Save.best_stars = bests[1]
	Save.best_score_3 = bests[2]
	Save.best_stars_3 = bests[3]
	Save.best_progress_3 = bests[4]
	Save.best_score_4 = bests[5]
	Save.best_stars_4 = bests[6]
	Save.best_progress_4 = bests[7]
	Nav.go(&"menu")
	await _settle()
	await _wait(1.0)
	await _sample("menu_again", 2.0)
	var ok := _report(device, px, a.get("out", "build/perf/perf_%s.json" % device))
	get_tree().quit(0 if ok else 1)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var frame_ms := (now - _last_frame) / 1000.0
	_last_frame = now
	if not DisplayServer.window_can_draw():
		_undrawn += 1
		RenderingServer.force_draw(false)
	var texture := _texture_now()
	if _last_texture > 0.0 and texture - _last_texture > _jump_mb * MB:
		var added := _added_before.duplicate()
		added.merge(_added)
		_jumps.append([snappedf(_run_clock, 0.01), _phase, snappedf((texture - _last_texture) / MB, 0.1), added])
	_last_texture = texture
	_added_before = _added.duplicate()
	_added.clear()
	if _run_clock >= 0.0:
		_run_clock += get_process_delta_time()
	if _profile_load > 0 and _phase == "load":
		_load_events.append([now, ""])
	if _phase.is_empty():
		_script_end = Time.get_ticks_usec()
		_redraw_prev = ""
		_redraw_at = _script_end
		return
	_phase_wall[_phase] = _phase_wall.get(_phase, 0.0) + frame_ms / 1000.0
	var rid := _vp.get_viewport_rid()
	var scripts := (now - _first.at) / 1000.0
	# (the frame before's: its drawing came after this node's _process)
	var drawing := maxf(_pre_draw - _script_end, 0.0) / 1000.0 if _script_end > 0 else 0.0
	var server := maxf(_post_draw - _pre_draw, 0.0) / 1000.0 if _script_end > 0 else 0.0
	_script_end = Time.get_ticks_usec()
	_redraw_prev = ""
	_redraw_at = _script_end
	if _phase == "run":
		_redraw_frames += 1
	var render := RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu()
	if _phase == "run" and (frame_ms > FRAME_BUDGET_MS or scripts + render > FRAME_BUDGET_MS * 0.75):
		_spikes.append([snappedf(_run_clock, 0.01), snappedf(frame_ms, 0.1), snappedf(scripts, 0.1), snappedf(render, 0.1),
				snappedf(drawing, 0.1), snappedf(server, 0.1), snappedf(Time.get_ticks_msec() / 1000.0, 0.01)])
	var m: Dictionary = _samples.get_or_add(_phase, {})
	for pair: Array in [
			["work_ms", frame_ms],
			["own_ms", scripts + render],
			["script_ms", scripts],
			["render_cpu_ms", render],
			["drawing_ms", drawing],
			["server_ms", server],
			["gpu_ms", RenderingServer.viewport_get_measured_render_time_gpu(rid)],
			["draw_calls", _vp.get_render_info(Viewport.RENDER_INFO_TYPE_CANVAS, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)],
			["objects", _vp.get_render_info(Viewport.RENDER_INFO_TYPE_CANVAS, Viewport.RENDER_INFO_OBJECTS_IN_FRAME)],
			["primitives", _vp.get_render_info(Viewport.RENDER_INFO_TYPE_CANVAS, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)],
			["texture_mb", _texture_now() / MB],
			["video_mb", (Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) - _own_target) / MB],
			["buffer_mb", Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / MB],
			["ram_mb", Performance.get_monitor(Performance.MEMORY_STATIC) / MB],  # sounds, scripts, pictures' CPU copies (debug builds)
			["nodes", Performance.get_monitor(Performance.OBJECT_NODE_COUNT)],
			["tweens", get_tree().get_processed_tweens().size()],
			["orphans", Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)]]:
		m.get_or_add(pair[0], []).append(float(pair[1]))


func _on_pre_draw() -> void:
	_pre_draw = Time.get_ticks_usec()
	_redraw_note("")


## --redraws: every canvas item of the screen tells when it draws itself again. A node's draw signal comes after its
## built-in drawing and before its script's _draw: the time up to the next signal is counted as its own (a node drawn
## by a function connected to its signal ran it just before: the time since the signal before is its own instead).
func _watch_redraws(root: Node) -> void:
	var all: Array[Node] = root.find_children("*", "CanvasItem", true, false)
	all.append(root)
	for n: Node in all:
		_watch_redraw(n)
	# (what the run makes later, a level's next stretch, a puff: watched once its maker has set it up, so that a
	# function its maker connects to its draw signal runs before this note)
	_redraw_root = root
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is CanvasItem and is_instance_valid(_redraw_root) and _redraw_root.is_ancestor_of(n):
			_watch_redraw.call_deferred(n))


func _watch_redraw(n: Node) -> void:
	var ci := n as CanvasItem
	if ci == null or not is_instance_valid(ci) or ci.has_meta(&"perf_watched"):
		return
	ci.set_meta(&"perf_watched", true)
	var script: Script = ci.get_script()
	var what: String = script.resource_path.get_file() if script else ci.get_class()
	var named := not String(ci.name).begins_with("@")
	var kind := "%s %s" % [what, _plain_name(ci.name)] if named else what
	var by_signal := script == null and not ci.draw.get_connections().is_empty()
	if by_signal:
		var host := ci.get_parent()
		var host_script: Script = host.get_script() if host else null
		var by: Callable = ci.draw.get_connections()[0].callable
		kind += " (drawn by %s, under %s)" % [by.get_method() if by.is_standard() else "a function",
				host_script.resource_path.get_file() if host_script else _plain_name(host.name) if host else "?"]
	ci.draw.connect(_redraw_note.bind(kind, by_signal))


func _plain_name(n: StringName) -> String:
	var out := ""
	for ch in String(n):
		if not ch.is_valid_int():
			out += ch
	return out


func _redraw_note(kind: String, by_signal := false) -> void:
	var now := Time.get_ticks_usec()
	if _phase == "run":
		var to := kind if by_signal else _redraw_prev
		if to == "":  # (not a script's _draw: deferred calls, and what the engine itself draws of this node before its signal)
			to = "(the engine's own drawing and deferred calls, before %s)" % kind if kind != "" else "(after the frame's last draw: timers, tweens, the engine's own)"
		var row: Array = _redraws.get_or_add(to, [0, 0])
		row[1] += now - _redraw_at
		if kind != "":
			_redraws.get_or_add(kind, [0, 0])[0] += 1
	_redraw_prev = "" if by_signal else kind
	_redraw_at = now


func _print_redraws() -> void:
	var rows := []
	var total := 0.0
	for kind: String in _redraws:
		var r: Array = _redraws[kind]
		total += r[1]
		rows.append([r[1] / 1000.0 / maxf(_redraw_frames, 1.0), float(r[0]) / maxf(_redraw_frames, 1.0), kind])
	rows.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	print("nodes drawing themselves again during the run (%.2f ms a frame in all; ms a frame, times a frame, node):" % [
			total / 1000.0 / maxf(_redraw_frames, 1.0)])
	for r: Array in rows.slice(0, _redraw_list):
		print("  %6.3f  %6.1f  %s" % r)


## The texture memory a phone holds now, in bytes (this tool's render target left out). A machine without
## BPTC (this Mac's OpenGL) holds a high-quality VRAM picture as RGBA8, 4 bytes a pixel, where a phone holds
## it as ASTC 4x4, 1 byte: the 3 bytes over are taken off (polish round 37: 3 MB of world 1's "83").
func _texture_now() -> float:
	var bytes := Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) - _own_target
	for h: Array in _hq:
		if ResourceLoader.has_cached(h[0]):
			var tex := load(h[0]) as Texture2D  # (from the cache: no load)
			if tex:
				bytes -= tex.get_width() * tex.get_height() * 3.0 * float(h[1])
	return bytes


## Notes the pictures that entered the resource cache since the last call (-1: before the run).
func _note_loads(t: float) -> void:
	if _all_pictures.is_empty():
		_all_pictures = _pictures("res://assets")
	for path in _all_pictures:
		if not _cached.has(path) and ResourceLoader.has_cached(path):
			_cached[path] = true
			if t >= 0.0:
				_late_loads.append([snappedf(t, 0.1), path])


func _pictures(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f in ResourceLoader.list_directory(dir):
		if f.ends_with("/"):
			out.append_array(_pictures(dir.path_join(f)))
		elif f.ends_with(".png") or f.ends_with(".webp") or f.ends_with(".jpg"):
			out.append(dir.path_join(f))
	return out


## Waits for the screen change, then lets the new screen settle.
func _settle() -> void:
	while Nav.is_busy():
		await get_tree().process_frame
	await _wait(SETTLE)


func _sample(phase: String, seconds: float) -> void:
	_phase = phase
	await _wait(seconds)
	_nodes[phase] = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	if _list_textures > 0:
		_textures[phase] = _texture_list()
	_phase = ""


## Every picture of res://assets held in memory now, biggest first: [MB, path, "w x h"]. The size is
## worked out from its import (VRAM compressed: 1 byte a pixel, else 4; a third more with mipmaps):
## Godot doesn't tell scripts the memory of one texture. The rest of the monitor's total (glyphs,
## render targets, pictures drawn in code) is listed as "(other)".
func _texture_list() -> Array:
	var out := []
	var listed := 0.0
	for path in _all_pictures:
		if not ResourceLoader.has_cached(path):
			continue
		var tex := load(path) as Texture2D  # (from the cache: no load)
		if tex == null:
			continue
		var import := ConfigFile.new()
		import.load(path + ".import")
		var per_px := 1.0 if int(import.get_value("params", "compress/mode", 0)) == 2 else 4.0
		var mips := 4.0 / 3.0 if import.get_value("params", "mipmaps/generate", false) else 1.0
		var bytes := tex.get_width() * tex.get_height() * per_px * mips
		listed += bytes
		out.append([snappedf(bytes / MB, 0.01), path.trim_prefix("res://assets/"), "%dx%d" % [tex.get_width(), tex.get_height()]])
	var total := _texture_now()
	out.append([snappedf((total - listed) / MB, 0.01), "(other)", ""])
	out.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	return out


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


## Prints the table and the verdicts, saves them as JSON. Returns true if every budget holds.
func _report(device: String, px: Vector2i, out: String) -> bool:
	var table := {}
	print("\n%-11s %6s %8s %8s %8s %7s %8s %8s %8s %6s %6s %7s %7s %9s %7s" % ["phase", "frames", "work avg", "work p99", "work max", ">16ms",
			"script", "render", "texture", "video", "RAM", "draws", "objects", "primitive", "nodes"])
	for phase: String in ["menu", "load", "run", "paused", "results", "menu_again"]:
		if not _samples.has(phase):
			continue
		var m: Dictionary = _samples[phase]
		var row := {"frames": m.work_ms.size(), "wall_s": snappedf(_phase_wall.get(phase, 0.0), 0.1)}
		for key: String in m:
			row[key + "_max"] = snappedf(m[key].max(), 0.01)
			row[key + "_mean"] = snappedf(_mean(m[key]), 0.01)
		row.work_ms_p99 = snappedf(_percentile(m.work_ms, 0.99), 0.01)
		row.script_ms_p99 = snappedf(_percentile(m.script_ms, 0.99), 0.01)
		row.render_cpu_ms_p99 = snappedf(_percentile(m.render_cpu_ms, 0.99), 0.01)
		row.frames_over_budget = m.work_ms.filter(func(v: float) -> bool: return v > FRAME_BUDGET_MS).size()
		table[phase] = row
		print("%-11s %6d %8.2f %8.2f %8.2f %7d %8.2f %8.2f %7.1fM %5.1fM %5.0fM %6.0f %7.0f %9.0f %7.0f" % [phase, row.frames, row.work_ms_mean,
				row.work_ms_p99, row.work_ms_max, row.frames_over_budget, row.script_ms_p99, row.render_cpu_ms_p99,
				row.texture_mb_max, row.video_mb_max, row.ram_mb_max, row.draw_calls_max, row.objects_max, row.primitives_max, row.nodes_max])
	print("(work: wall ms per frame; script and render: 99th percentile ms)")
	if table.has("run"):
		var r: Dictionary = table.run
		print("a frame of play, mean ms: scripts %.2f, then drawing code and deferred calls %.2f, then the rendering server %.2f (of it %.2f its own work), the rest %.2f" % [
				r.script_ms_mean, r.drawing_ms_mean, r.server_ms_mean, r.render_cpu_ms_mean,
				r.work_ms_mean - r.script_ms_mean - r.drawing_ms_mean - r.server_ms_mean])
	if _redraw_list > 0:
		_print_redraws()
	var texture_peak := 0.0
	for phase: String in table:
		if phase != "load":
			texture_peak = maxf(texture_peak, table[phase].texture_mb_max)
	var run: Dictionary = table.get("run", {})
	var own_worst: float = run.get("own_ms_max", 0.0)
	var leaked: int = int(_nodes.get("menu_again", 0) - _nodes.get("menu", 0))
	var orphans: float = table.get("menu_again", {}).get("orphans_max", 0.0)
	var checks := [
		["texture memory %.1f MB%s (budget %.0f MB at 2556 x 1179)" % [texture_peak, " on a phone (%d high-quality pictures counted as ASTC: this machine has no BPTC, it holds them as RGBA8)" % _hq.size() if _hq else "",
				TEXTURE_BUDGET_MB], texture_peak < TEXTURE_BUDGET_MB],
		["frames of play: worst %.2f ms of the game's own work (scripts + drawing), wall time p99 %.2f ms (budget %.0f ms)" % [
				own_worst, run.get("work_ms_p99", 0.0), FRAME_BUDGET_MS],
				table.has("run") and own_worst < FRAME_BUDGET_MS and run.get("work_ms_p99", 99.0) < FRAME_BUDGET_MS],
		["back on the menu: %+d nodes, %d orphan nodes" % [leaked, orphans], leaked <= 0 and orphans == 0],
	]
	var ok := true
	print("")
	for c: Array in checks:
		print("%s  %s" % ["PASS" if c[1] else "FAIL", c[0]])
		ok = ok and c[1]
	print("loading the level: worst frame %.0f ms (not play: a screen change)" % table.get("load", {}).get("work_ms_max", 0.0))
	print("texture memory through the run (s, MB, nodes, draw calls): ", _timeline)
	print("pictures first loaded during the run (s, path): ", _late_loads)
	print("frames of play over %.0f ms (s, work, script, render, drawing + deferred, server, s since the launch): %s" % [FRAME_BUDGET_MS, _spikes])
	print("texture memory jumps (s into the run, phase, MB, nodes added that frame): ")
	for j: Array in _jumps:
		print("  ", j)
	if _undrawn > 0:
		print("(%d frames drawn on demand: the window was covered)" % _undrawn)
	for phase: String in _textures:
		var all: Array = _textures[phase]
		var sum := 0.0
		for t: Array in all:
			sum += t[0]
		print("biggest textures at the end of %s (%d pictures, %.1f MB in all):" % [phase, all.size() - 1, sum])
		for t: Array in all.slice(0, _list_textures):
			print("  %6.2f MB  %-11s %s" % [t[0], t[2], t[1]])
	if _profile_load > 0:
		_print_load_profile()
	if _textures.has("menu") and _textures.has("menu_again"):
		var before := {}
		for t: Array in _textures.menu:
			before[t[1] + " " + t[2]] = before.get(t[1] + " " + t[2], 0) + 1
		var kept := []
		for t: Array in _textures.menu_again:
			var key: String = t[1] + " " + t[2]
			if before.get(key, 0) > 0:
				before[key] -= 1
			else:
				kept.append(t)
		print("on the menu after the run, not before it: ", kept)
	var path := ProjectSettings.globalize_path(out)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"device": device, "size": [px.x, px.y], "own_target_mb": snappedf(_own_target / MB, 0.01),
				"engine_mb": snappedf(_engine_base / MB, 0.01), "undrawn_frames": _undrawn, "phases": table, "timeline": _timeline, "late_loads": _late_loads, "spikes": _spikes, "texture_jumps": _jumps, "textures": _textures,
				"checks": checks.map(func(c: Array) -> Dictionary: return {"what": c[0], "pass": c[1]}), "pass": ok}, "  "))
		print("saved ", path)
	return ok


## What each layer costs in draw calls (--draws=N): the run frozen where it pauses, every layer of the screen down to
## five levels (and a layer's children, while it holds fewer than 40) hidden alone for two frames; the N that save the
## most are listed, with the frame's own count. Batches merge across a hidden layer, so the savings overlap: a ranking.
func _draws_by_layer(game: Node, n: int) -> void:
	var draws := func() -> int:
		return _vp.get_render_info(Viewport.RENDER_INFO_TYPE_CANVAS, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	game.process_mode = Node.PROCESS_MODE_DISABLED
	for i in 3:
		await get_tree().process_frame
	var base: int = draws.call()
	var shot := String(_args().get("shot", ""))
	if shot != "":  # (--shot=path.png: the frozen frame as a picture, to set an old and a new build's side by side)
		_vp.get_texture().get_image().save_png(shot)
	var layers: Array[CanvasItem] = []
	var walk := func(node: Node, depth: int, me: Callable) -> void:
		for child in node.get_children():
			if child is CanvasItem and (child as CanvasItem).visible:
				layers.append(child)
			if depth < 5 and child.get_child_count() < 40:
				me.call(child, depth + 1, me)
	walk.call(game, 0, walk)
	var saved := []
	for layer in layers:
		layer.visible = false
		await get_tree().process_frame
		await get_tree().process_frame
		saved.append([base - int(draws.call()), layer])
		layer.visible = true
	saved.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	print("draw calls at %d in the frozen frame; the layers that save the most when hidden (saved, layer):" % base)
	for s: Array in saved.slice(0, n):
		var node: Node = s[1]
		var what: String = node.get_script().resource_path.get_file() if node.get_script() else node.get_class()
		for c: Dictionary in node.get_signal_connection_list(&"draw"):  # (a plain node drawn by another's method)
			var by: Object = (c.callable as Callable).get_object()
			what += ", drawn by %s.%s" % [by.get_script().resource_path.get_file() if by and by.get_script() else by,
					(c.callable as Callable).get_method()]
		print("  %5d  %s  (%s)" % [s[0], String(game.get_path_to(node)), what])
	game.process_mode = Node.PROCESS_MODE_INHERIT
	await get_tree().process_frame


## The level's longest opening frame, cut at each node entering the tree: the longest gaps, with the
## node before and after each (what ran in between is the first one's setup or its parent's code).
func _print_load_profile() -> void:
	var frames := []  # [start, end, events inside]
	var start := -1
	for i in _load_events.size():
		if _load_events[i][1] == "":
			if start >= 0:
				frames.append([start, i])
			start = i
	var worst := [0, 0]
	for f: Array in frames:
		if _load_events[f[1]][0] - _load_events[f[0]][0] > _load_events[worst[1]][0] - _load_events[worst[0]][0]:
			worst = f
	var total: float = (_load_events[worst[1]][0] - _load_events[worst[0]][0]) / 1000.0
	var gaps := []
	for i in range(worst[0], worst[1]):
		gaps.append([(_load_events[i + 1][0] - _load_events[i][0]) / 1000.0, _load_events[i][1], _load_events[i + 1][1]])
	gaps.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	print("the level's longest opening frame: %.1f ms, %d nodes entered the tree; its longest gaps (ms, after, before):" % [total, worst[1] - worst[0] - 1])
	for g: Array in gaps.slice(0, _profile_load):
		print("  %6.1f  after %-40s before %s" % [g[0], g[1] if not g[1].is_empty() else "(the frame's start)", g[2] if not g[2].is_empty() else "(the frame's end)"])


static func _mean(values: Array) -> float:
	var s := 0.0
	for v: float in values:
		s += v
	return s / maxf(values.size(), 1)


static func _percentile(values: Array, p: float) -> float:
	var sorted := values.duplicate()
	sorted.sort()
	return sorted[int(round(p * (sorted.size() - 1)))] if not sorted.is_empty() else 0.0


func _args() -> Dictionary:
	var out := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			out[a.substr(2, a.find("=") - 2)] = a.substr(a.find("=") + 1)
	return out
