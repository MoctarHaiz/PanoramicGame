extends SceneTree
## The game in its REAL window (the project's main scene, Device._fit() at work), one world played by its bot for a few
## seconds, then the window's own picture saved: what a screen of this shape truly shows (not a SubViewport's layout).
##   godot --path . --resolution 1024x768 --audio-driver Dummy --script window_shot.gd -- --world=1 --out=/abs/file.png [--wait=6]

var _world := 1
var _out := ""
var _wait := 6.0
var _started := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--world="):
			_world = int(a.trim_prefix("--world="))
		elif a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--wait="):
			_wait = float(a.trim_prefix("--wait="))


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return false


func _run() -> void:
	var save := root.get_node("Save")
	save.persist = false
	save.tutorial_seen = true
	save.tutorial_learned |= int(load("res://src/ui/tutorial.gd").MOON)
	var worlds: GDScript = load("res://src/game/worlds.gd")
	worlds.set("current", _world - 1)
	save.world = _world - 1
	change_scene_to_file("res://src/main.tscn")
	var nav := root.get_node("Nav")
	var t := 0.0
	while nav.current_name != &"menu" or nav.is_busy():
		await process_frame
		t += 1.0 / 60.0
		if t > 60.0:
			print("no menu after 60 s: ", nav.current_name)
			quit(1)
			return
	for i in 30:
		await process_frame
	_save(_out.replace(".png", "_menu.png"))
	var screen_name := &"game"
	if _world == 3:
		screen_name = &"orbit"
		nav.go(&"orbit", {})
	elif _world == 4:
		screen_name = &"flight"
		nav.go(&"flight", {})
	else:
		nav.go(&"game", {"world": load("res://src/game/world.gd").new()})
	while nav.is_busy() or nav.current_name != screen_name:
		await process_frame
	var game: Node = nav.current
	if _world == 3:
		game.autopilot = load("res://tests/orbit_bot.gd").new(1)
	elif _world == 4:
		game.autopilot = load("res://tests/flight_bot.gd").new(1)
	else:
		game.autopilot = load("res://tests/bot_replay.gd").recorded(1)
	await create_timer(_wait).timeout
	_save(_out)
	print("window ", root.size, " design ", root.content_scale_size, " view ", root.get_visible_rect().size)
	quit(0)


func _save(path: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(path)
	print("saved ", path, " ", img.get_size())
