class_name GameArt
extends RefCounted
## Shared sizes for drawing the actors. The art itself lives with each view (HeroView, BanditView,
## BobView, TerrainView, SavannaView, PropView, HomeView); docs/art/asset-manifest.json lists it all.

## Drawn size of Panoramic (head to boots) and the bandits, in design units, and where feet stand.
## (world 2) world 1's pictures the Moon Kingdom never draws: the vine and its boughs (the lake took their place).
const MOON_UNUSED := ["canopy.png", "vine.png"]
const HERO_DRAW_HEIGHT := 150.0
const BANDIT_DRAW_HEIGHT := 92.0
const FEET_SINK := 15.0 * World.KY  ## old tileAndFeetShading: the feet stand a little in the grass

## Folders whose pictures are loaded on background threads while the logo and the menu show, then
## kept, so starting a run doesn't stall on decoding textures (about 0.3 s on a desktop at first).
## (the world's own pictures are the chosen world's: world_files(); 2026-11-14, a second world: only one world's art
## is kept, so the texture budget holds for each)
const PRELOAD_DIRS := ["res://assets/art/hero", "res://assets/art/bandit", "res://assets/art/bob"]
const LEVEL_SCRIPT := "res://src/game/game_screen.gd"  ## kept loaded with the art (preload_art)
## Menu-only pictures (the menu and the cards load them themselves): not kept, so they leave memory
## with the menu.
const MENU_ONLY := ["sunset_", "hero_menu", "hero_win", "hero_defeat"]
## (world 2) Its own pictures in the shared folders: not kept in world 1 (HeroView.world_frames())
const MOON_ONLY := ["hero_swim"]

static var _pending := PackedStringArray()
static var _kept: Array[Resource] = []


static func preload_art() -> void:
	if not _pending.is_empty() or not _kept.is_empty():
		return
	var files := world_files()
	if Worlds.is_sky():  # (world 4: its own pictures and the Red Bob; he is drawn in his racer)
		files.append(BobView.DIR + "bob.png")
		for path in files:
			if ResourceLoader.load_threaded_request(path) == OK:
				_pending.append(path)
		return
	if Worlds.is_stars():  # (world 3: its own pictures and his frames; no bandit, no Red Bob, none of world 1's)
		for file in ResourceLoader.list_directory("res://assets/art/hero"):
			if file.begins_with("hero_atlas_") and file.ends_with(".png"):
				files.append("res://assets/art/hero/" + file)
		for path in files:
			if ResourceLoader.load_threaded_request(path) == OK:
				_pending.append(path)
		return
	var bandits := BanditView.world_kinds(Worlds.is_moon())  # (the chosen world's bandits alone)
	for dir: String in PRELOAD_DIRS:
		for file in ResourceLoader.list_directory(dir):
			if file.ends_with(".png") and (not dir.ends_with("/bandit") or StringName(file.get_basename()) in bandits):
				files.append(dir.path_join(file))
	for path in files:
		if MENU_ONLY.any(func(p: String) -> bool: return path.get_file().begins_with(p)):
			continue
		if not Worlds.is_moon() and MOON_ONLY.any(func(p: String) -> bool: return path.get_file().begins_with(p)):
			continue
		if ResourceLoader.load_threaded_request(path) == OK:
			_pending.append(path)
	# New (env, round 3): the level's scripts too (loading and compiling them took ~160 ms in the frame
	# the level opened, under the wipe)
	if ResourceLoader.load_threaded_request(LEVEL_SCRIPT) == OK:
		_pending.append(LEVEL_SCRIPT)


## The chosen world's pictures (Worlds.art: its own, else world 1's), but those it never draws (MOON_UNUSED).
static func world_files() -> PackedStringArray:
	var names := PackedStringArray()
	if Worlds.is_stars() or Worlds.is_sky():
		for file in ResourceLoader.list_directory(Worlds.info().art):
			if file.ends_with(".png"):
				names.append(Worlds.info().art + file)
		return names
	var unused: Array = MOON_UNUSED if Worlds.is_moon() else []
	for world: Dictionary in [Worlds.LIST[0], Worlds.info()]:
		for file in ResourceLoader.list_directory(world.art):
			if file.ends_with(".png") and not names.has(file) and not file in unused:
				names.append(file)
	var out := PackedStringArray()
	for file in names:
		out.append(Worlds.art(file))
	return out


## The world chosen on the menu changed: the other world's pictures leave memory and the new one's are loaded.
static func switch_world() -> void:
	for path in _pending:
		ResourceLoader.load_threaded_get(path)  # (a request must be collected before it can be dropped)
	_pending.clear()
	_kept.clear()
	TerrainView._spires = null  # (the last world's pinnacles, 3 MB: a world without them kept them all session)
	trim()
	preload_art()


## What the chosen world never draws leaves memory: no bandit in Star Weave or Sky Pilot, none of his drawings in Sky
## Pilot (he flies his racer), neither his shield ride nor his swim in Star Weave. After a Savanna run they stayed all
## session: Sky Pilot held 24 MB it never drew, Star Weave 6. Asked for when the chosen world changes, and again the
## frame after those two worlds' screens open: his pages are never let go under a view drawing him (the level left
## by NEXT WORLD is still there when the choice changes), and by then that screen is gone.
static func trim() -> void:
	BanditView.drop_other_world()
	if Worlds.is_sky():
		HeroView.drop_pages(true)
	elif Worlds.is_stars():
		HeroView.drop_pages(false)


## trim() at the next frame (a screen opening: the screen it replaces is gone by then).
static func trim_soon(tree: SceneTree) -> void:
	if not tree.process_frame.is_connected(trim):
		tree.process_frame.connect(trim, CONNECT_ONE_SHOT)


## A picture now: if the menu's preload has it on a thread still, it is waited for and kept (a plain load() of a path
## being loaded on a thread gave a blank white picture: the pinnacles under the vine drew as white slabs, 2026-11-14).
static func fetch(path: String) -> Resource:
	var i := _pending.find(path)
	if i >= 0:
		var res := ResourceLoader.load_threaded_get(path)
		_pending.remove_at(i)
		if res:
			_kept.append(res)
			return res
	return load(path)


## Keeps what has finished loading (called every frame by the menu; cheap).
static func collect_preloaded() -> void:
	for path in _pending.duplicate():
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			_kept.append(ResourceLoader.load_threaded_get(path))
			_pending.remove_at(_pending.find(path))
			if path == LEVEL_SCRIPT:  # (env) and the level's shaders compiled, unseen, before it opens
				load("res://src/game/world_view.gd").call(&"warm_up")
		elif status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_pending.remove_at(_pending.find(path))


static func preloaded_count() -> int:
	return _kept.size()
