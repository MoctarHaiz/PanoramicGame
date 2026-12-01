extends Node
## Renders screens of the game at exact phone and tablet resolutions, off screen, to review the
## look and to make store screenshots. Game time is fixed (run with --fixed-fps 60), so pictures
## are repeatable.
##
## Godot --path . --fixed-fps 60 --resolution 200x200 --always-on-top res://tests/capture.tscn -- \
##     --out=DIR [--world=2] [--devices=a,b] [--shots=x,y] [--lang=fr|en,fr] [--ads=on] [--boxes=on]
## Pictures are taken without the ad banner (review rounds and store screenshots: a grey test box
## reads as an unfinished game); --ads=on shows where AdMob's banner goes, to check the layouts round it.
## --ad-height=96 sets that banner in design units (96: what the iPhone 16 Pro Max showed; default a 50 dp one).
## --boxes=on draws the collision boxes over the level (CollisionOverlay: what the rules test).
## Each picture is drawn on demand (_draw_now): macOS skips drawing covered windows.
## --lang=en,fr takes every picture in each language, into DIR/en/ and DIR/fr/.
## --level=FILE plays that file as the level (LevelPack): the stills stay the same while the level is being edited.
##
## Shots in the level start from worlds the bot reached first (before any picture), so every device
## shows the same moment. The bot's run is recorded once (BotReplay, build/qa/: about 5 minutes the
## first time, then instant) and replayed to each moment.
##
## Shots: the screens of a store release. boot, menu (a returning player), first_menu (the first
## launch: no best yet), start (the first run's card), lesson (the first run's first lesson: the
## world held, the hand) and lesson_pause (paused during it), game, throw (a ring flying at a bandit), hurt
## (the instant after a hit), climb, hang, home (1.2 s after he is home: in the doorway, the
## HUD gone), pause, resume (the countdown after Resume),
## gameover (caught), fell (game over by a fall), win (these three once the panel's reveal is over:
## the stars, the count, the new best), settings, settings_end (scrolled to the bottom).
## Not in the default list: share (the 1200 x 630 picture a player shares, ShareCard: the same on
## every device), controls (the pause with its Controls open: the five moves), credits (the settings' About).
## camp (a camp fire flaring up as he runs past it) and continue (caught past it: the panel's CONTINUE), 2026-11-15.
## tour (worlds 3 and 4): a whole bot run, a frame every --every seconds (3), --frames at most (60), --from seconds in.
## (world 3) --banner=0.05,2.5 takes frames that many seconds after each goal's banner shows, instead.
## (world 3) --coach=2,5 takes frames that many ticks after the new weaver's line at the bottom starts to come or go.
## (world 3) --leaving=0.3,0.1 (before a moment's line ends), --fuseout=0.2,0.5 (after the fuse burns out), --dive=0.3,0.7
## (as the dive's prompt passes those shares of shown, coming and going): pop_NN, fuse_NN, divein_NN, diveout_NN.
## (world 4) --at_x=4100,5000 takes a frame as he passes each x in the level, instead.
## (world 4) --radio=0.05,0.6 takes frames that many seconds after each radio line comes, --ended=0.05 after the logbook opens.
## (world 4) --started=0.05 after his first touch, --paused=0.05 after the pause opens 3 s into the flight.

const LevelPack := preload("res://tests/level_pack.gd")
## Screen size (landscape) and safe-area margins (left, top, right, bottom) in device pixels.
const DEVICES := {
	"phone_1280x720": {"size": Vector2i(1280, 720), "insets": Vector4(0, 0, 0, 0)},
	"phone_1920x1080": {"size": Vector2i(1920, 1080), "insets": Vector4(0, 0, 0, 0)},  # Play store pictures
	"pixel_2400x1080": {"size": Vector2i(2400, 1080), "insets": Vector4(118, 0, 0, 0)},
	"iphone15_2556x1179": {"size": Vector2i(2556, 1179), "insets": Vector4(177, 0, 177, 63)},
	"iphone17promax_2868x1320": {"size": Vector2i(2868, 1320), "insets": Vector4(186, 0, 186, 63)},
	"ipad13_2752x2064": {"size": Vector2i(2752, 2064), "insets": Vector4(0, 48, 0, 40)},
	"window_1790x1084": {"size": Vector2i(1790, 1084), "insets": Vector4(0, 0, 0, 0)},  # the editor's game window (the owner's recording, 2026-11-20)
}
const SHOTS := ["boot", "menu", "first_menu", "start", "lesson", "lesson_pause", "game", "throw", "hurt", "climb", "hang", "home", "pause", "resume",
		"gameover", "fell", "win", "settings", "settings_end"]
## Shots that start from another one's moment.
const MOMENT_OF := {"pause": "game", "controls": "game", "resume": "game", "throw": "game", "struck": "game", "stomp": "game", "hurt": "game", "gameover": "climb",
		"fell": "climb", "win": "home", "arrival": "home", "continue": "camp", "restart": "camp"}
## Moments of the bot's run used by the level shots: name -> condition on the world.
const MOMENTS := {
	# (on the low ground, the camera close: at tick 250 the bot is hanging, as in "hang"; on a ledge under the vine the
	# camera is drawn back to show it)
	"game": "ticks >= 250 and scroll + x > 6560 and on_ground and not hanging and y > 440 and flat",  # (round 12: the fight under the arc over bandit 230's meeting)
	"climb": "scroll > 5200 and y < 260",
	"hang": "hanging and scroll > 18000 and open",
	"home": "at_end and x > 330",
	"camp": "scroll + x > 9440",  # (2026-11-15) a little before the first camp fire (column 300): "camp" shows it flare up
	"pools": "scroll + x > 21560 and on_ground",  # (round 10, not in the default list) the strong bandit of column 675 ahead, the pools' arcs past it
}
## (world 2, the Moon Lake) the same shots at its own moments: "game" swimming under the surface, "climb" a leap out of it,
## "hang" the Great Ghost close behind him (staged at the leap's moment), "swim" a shoal or a pike in sight of him under the
## water.
const MOMENTS_MOON := {
	"game": "ticks >= 250 and on_ground and wisp",  # (the Great Ghost staged behind him: GAME_GHOST_GAP)
	"climb": "scroll > 3000 and leaping and (wisp or fish)",
	"swim": "swimming and flaring",
	"home": "at_end and x > 330",
	"camp": "scroll + x > 6560",  # (the first camp fire, column 210)
}

## (world 2) The Great Ghost's reach behind him in the "game" shot, its hand in the frame's left side: the moment
## waited for it to come that close (ghost_near() > 0.2), which only some runs of the bot let it (each Red Bob drives
## it back), and a change to the level or the bot moved the shot (2026-11-15).
const GAME_GHOST_GAP := 245.0

var _out := ""
var _ads := false  # (--ads=on: the test banner's box, to check the layouts round it)
var _ad_units := 0.0
var _moments := {}  # name -> World snapshot


func _ready() -> void:
	Save.persist = false
	var args := _args()
	if args.has("world"):  # (--world=2: the second world's level and art; 1 by default)
		Worlds.current = int(args.world) - 1
		Save.world = Worlds.current
	var out: String = args.get("out", "user://captures")
	var langs: PackedStringArray = String(args.get("lang", "")).split(",", false)
	_ads = args.get("ads", "off") == "on"  # (a release never shows this box: tests/ is not exported)
	_ad_units = float(args.get("ad-height", "0"))  # (--ad-height=96: the banner the iPhone 16 Pro Max showed, design units)
	CollisionOverlay.shown = args.get("boxes", "off") == "on"  # (QA) the rules' boxes over the level shots
	var devices: Array = args.get("devices", ",".join(DEVICES.keys())).split(",")
	var shots: Array = args.get("shots", ",".join(SHOTS)).split(",")
	if args.has("level"):  # (--level=FILE: the stills play that level, not the one being edited)
		LevelPack.use(args.level)
	var needed := {}
	var moments: Dictionary = MOMENTS_MOON if Worlds.is_moon() else MOMENTS
	for shot: String in shots:
		var m: String = MOMENT_OF.get(shot, shot)
		if moments.has(m):
			needed[m] = moments[m]
	if not needed.is_empty():
		_collect_moments(needed)
	for lang in (langs if not langs.is_empty() else PackedStringArray([""])):
		_out = out.path_join(lang) if langs.size() > 1 else out
		DirAccess.make_dir_recursive_absolute(_out)
		if not lang.is_empty():
			Save.language = lang
			Save.apply_language()
		for device: String in devices:
			for shot: String in shots:
				await _capture(device, shot)
		print("captures saved to ", ProjectSettings.globalize_path(_out))
	get_tree().quit()


## The bot's recorded run is replayed once, headless; the world is copied at each moment.
func _collect_moments(needed: Dictionary) -> void:
	var replay := BotReplay.recorded(1)
	var w := World.new()
	var t0 := Time.get_ticks_msec()
	while w.state == World.State.RUNNING and w.ticks < 9000 and _moments.size() < needed.size():
		replay.act(w)
		w.tick()
		for name: String in needed:
			if not _moments.has(name) and _check(w, needed[name]):
				_moments[name] = BotReplay.snapshot(w)
				print("  moment %s at %.1f s, column %d" % [name, w.ticks * World.TICK, int((w.scroll + w.x) / World.TILE)])
	print("  moments found in %d ms" % (Time.get_ticks_msec() - t0))


## Grass at his feet's level all the way over the next `reach` units: no pool, no drop, no step.
func _flat_ahead(w: World, reach: float) -> bool:
	var row := floori((w.y + World.HERO_SIZE.y / 2 + 1.0) / Level.TILE)
	var c0 := floori((w.scroll + w.x) / Level.TILE)
	for c in range(maxi(c0, 0), mini(floori((w.scroll + w.x + reach) / Level.TILE), Level.COLS - 1) + 1):
		if row < 1 or row >= Level.ROWS or w.level.kind_at(c, row) != Level.Kind.TOP or w.level.kind_at(c, row - 1) == Level.Kind.TOP:
			return false
	return true


func _check(w: World, condition: String) -> bool:
	var e := Expression.new()
	e.parse(condition, ["ticks", "scroll", "x", "y", "hanging", "at_end", "on_ground", "flat", "open", "swimming", "deep",
			"leaping", "near", "fish", "flaring", "wisp"])
	# flat: no pool or drop in the next 900 units (the staged shots let him run on with no pilot)
	var flat := _flat_ahead(w, 900.0)
	# open: nothing stands under him or beside his legs (hanging between two stacks, not over one's top: blind
	# round 14, "his boots touch the pinnacle's tuft: does he hang or stand?")
	var deep := w.swimming and w.y > w.lake_top(w.scroll + w.x) + 60.0
	var leaping := w.level.moon and not w.swimming and w.vy < -14.0 and w.y < 330.0
	var fish := false  # a spirit under the water in sight ahead of him
	for sp: World.Spirit in w.spirits:
		if sp.active and not sp.gone and sp.kind != Level.WISP and sp.x - w.scroll - w.x > 80.0 and sp.x - w.scroll - w.x < 520.0:
			fish = true
	var wisp := false  # a wisp in the air ahead of him, coming at him
	for sp: World.Spirit in w.spirits:
		if sp.active and not sp.gone and sp.kind == Level.WISP and sp.x - w.scroll - w.x > 160.0 and sp.x - w.scroll - w.x < 560.0:
			wisp = true
	var flaring := false  # a ghost pike ahead, its eye blazing (it lunges next)
	for sp: World.Spirit in w.spirits:
		if sp.kind == Level.PIKE and not sp.gone and (sp.flare > 0 or sp.lunging) and sp.x - w.scroll - w.x > 120.0 \
				and sp.x - w.scroll - w.x < 640.0:
			flaring = true
	return e.execute([w.ticks, w.scroll, w.x, w.y, w.hanging, w.at_end, w.on_ground, flat, _open_under(w), w.swimming, deep,
			leaping, w.ghost_near(), fish, flaring, wisp])


func _open_under(w: World) -> bool:
	var col := floori((w.scroll + w.x) / Level.TILE)
	for c in range(col - 3, col + 4):
		for r in range(floori(w.y / Level.TILE), Level.ROWS - 2):
			var kind := w.level.kind_at(c, r)
			if kind == Level.Kind.TOP or kind == Level.Kind.SIDE:
				return false
	return true


func _capture(device: String, shot: String) -> void:
	var d: Dictionary = DEVICES[device]
	var px: Vector2i = d.size
	# The real window's rule (Device._fit() with the project's stretch): 640 tall, as wide as the screen's shape.
	var design := Device.design_on(Vector2(px))
	var k := design.y / px.y
	Device.debug_insets = d.insets * k
	Device.banner_height = (_ad_units if _ad_units > 0.0 else 50.0 * px.y / 411.0 * k) if _ads and Config.is_debug else 0.0  # a 50 dp banner
	_reset_state()
	seed(shot.hash())  # the effects' random sparks and leaves: the same on every device and run

	var vp := SubViewport.new()
	vp.size = px
	vp.size_2d_override = Vector2i(design.round())
	vp.size_2d_override_stretch = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var host := Control.new()
	host.size = design
	vp.add_child(host)
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Nav.custom_viewport = vp
	Nav.attach(host)
	var banner: CanvasLayer = _fake_banner(vp, design) if Device.banner_height > 0 else null
	var picture: Image = null  # a shot that is not the screen (share)

	match shot:
		"tour" when Worlds.is_stars() or Worlds.is_sky():  # (not in the default list) a whole bot run, a frame every
			await _tour(vp, device)  # --every seconds (3 by default, --frames at most): <device>__tour_NN.png
		_ when Worlds.is_stars() and shot in STAR_SHOTS:
			await _capture_stars(shot)
		_ when Worlds.is_sky() and shot in SKY_SHOTS:
			await _capture_sky(shot)
		"game", "climb", "hang", "swim" when Worlds.is_moon():  # (world 2: its moments as they come, the bot playing on)
			if shot == "game" and _moments.has("game"):
				var m: World = _moments["game"]
				m.ghost_gap = minf(m.ghost_gap, GAME_GHOST_GAP)
			await _start_game(shot if shot != "hang" else "climb")
			if shot == "game":  # (staged) his ring on its way along his chest's line to the wisp, he runs on unpiloted: the
				await get_tree().process_frame  # bot played on from the moment and in some runs jumped at nothing (2026-11-15)
				Nav.current.autopilot = null  # (after the frame where the autopilot starts the run)
				Nav.current.world.throw()
			if shot == "hang":  # the Great Ghost upon him (the bot never lets it come this close)
				var w: World = Nav.current.world
				w.ghost_awake = true
				for i in 110:  # (it rises into sight over GhostView.WAKE_TIME)
					w.ghost_gap = 50.0
					await get_tree().process_frame
				w.ghost_gap = 50.0
				await _wait(0.4)  # (a push in the hold, a rune lit, flashed it: the flash fades first)
				w.ghost_gap = 50.0
			await _wait(0.35)
		"boot":
			Nav.go(&"boot")
			await _wait(0.2)  # (its first frame is a long one, the effects' shaders compiling: on a busy machine it ate
			await _wait(0.5)  # one 0.7 s wait whole, and the picture was taken before its plaque had faded in)
		"menu":
			Save.games_played = 6
			Save.best_bobs = 64
			Save.best_stars = 2
			Nav.go(&"menu")
			await _wait(2.6)  # (its intro has played: the logo is down, the buttons are in)
		"first_menu":
			Save.tutorial_seen = false
			Nav.go(&"menu")
			await _wait(1.3)
		"start":  # the first run: the start card waits for a touch
			Save.tutorial_seen = false
			Nav.go(&"game", {})
			await _wait(1.0)
		"climb":
			await _start_game(shot)
			await _wait(1.0)
		"pools":
			await _start_game(shot)
			await _wait(0.6)
		"hang":  # on the vine between two stacks (not over one's top: "does he hang or stand?")
			await _start_game(shot)
			await _wait(0.8)
			# (round 17: the camera has closed in on him: GameScreen._place_camera)
			await _wait_for(func() -> bool:
				var g: Node = Nav.current
				var close: float = g.base_zoom((g._clip.size.x - Device.insets().x) / g._k)
				return g.world.hanging and _open_under(g.world) and g._zoom > close * 0.97, 8.0)
			# (blind round 17: "a passive frontal dangle": at an end of his swing; round 21: "a tucked, seated pose: a
			# full-stretch swing pose on a strong diagonal (legs trailing, scarf streaming)": the back end, his body
			# stretched out behind his hands; it was the front end, his knees drawn up)
			await _wait_for(func() -> bool:
				var g: Node = Nav.current
				return g.world.hanging and _open_under(g.world) and g.view._hero._swing > HeroView.SWING_WIND + 0.88 * HeroView.SWING_AMP, 6.0)
		"game":  # the blow: a ring knocks a bandit out, the frame after its freeze
			await _start_game("game")
			await _wait(0.3)
			var game: Node = Nav.current
			await _clear_stage(game)
			# (round 31: 370 ahead, it was 300: the A/B judge, "keep gems out of the impact zone": the arc's lowest Red Bob sat
			# behind the ring as it struck)
			var b := _bandit_ahead(game.world, 370.0)
			b.health = 1
			await _wait(0.12)
			game.world.throw()
			await _wait_for(func() -> bool: return b.health <= 0, 2.0)
			# (round 24: just out of its freeze, the ring still on what it struck: RingView.BACK_HOLD; it was 0.12. Round 31:
			# 0.12 again, with the launch that pops it off its feet (BanditView.KO_POP): "lift the enemy off the ground with
			# a short launch while the slash stays on the body"; at 0.09 its feet were still on the ground)
			await _wait(0.12)
		"home":  # in the doorway, the HUD gone (not caught in the middle of its fade)
			await _start_game(shot)
			await get_tree().process_frame  # (the autopilot starts the run)
			Nav.current.autopilot = null  # the run home is his own: no rings thrown at the hut
			await _wait_for(func() -> bool: return Nav.current.world.state != World.State.RUNNING, 5.0)
			await _wait(1.2)
		"throw":  # a bandit ahead, a ring on its way
			await _start_game("game")
			await _wait(0.3)
			var game: Node = Nav.current
			await _clear_stage(game)
			# (blind round 21: "the throw goes low right while its target is high right": "stage the throw as one line": a
			# bandit charging him along the ground, the ring half way to it: thrower, ring and target on one line; it
			# was a jumper in its leap over the ring; blind round 28, in three pairs: "the enemy sits at the far screen edge,
			# partly cropped": it starts 440 units ahead, not 520, and is met whole inside the frame)
			var target := _bandit_ahead(game.world, 440.0)
			# (round 9) struck once already, back on its feet and charging: its health pips over its head, its stars
			target.health -= 1
			target.hurt = true
			await _wait(0.12)
			game.view._bandits[target.id]._spot = 0.0  # (its "!" is for the moment it wakes: long past, for one this near)
			game.world.throw()
			await _wait_for(func() -> bool:
				if game.world.rings.is_empty():
					return false
				var ring_x: float = game.world.rings[0].x
				return ring_x - game.world.x > 150.0 and target.x - game.world.scroll - ring_x < 175.0, 1.0)
		"struck":  # (round 9, not in the default list) a ring's first blow on a bandit: its recoil, its health pips
			await _start_game("game")
			await _wait(0.3)
			var game: Node = Nav.current
			await _clear_stage(game)
			var b := _bandit_ahead(game.world, 360.0)
			await _wait(0.12)
			game.view._bandits[b.id]._spot = 0.0
			game.world.throw()
			await _wait_for(func() -> bool: return b.health < World.BANDIT_HEALTH, 2.0)
			await _wait(0.1)
		"stomp":  # (round 13, not in the default list) he comes down on a bandit's head: just after the bounce
			await _start_game("game")
			await _wait(0.3)
			var game: Node = Nav.current
			game.autopilot = null
			await _clear_stage(game)
			var b := _bandit_ahead(game.world, 460.0)
			# (a jump from 355 units or a little nearer comes down on its head: 335 is two ticks into that; on the rules
			# before round 13 the same jump landed him on it, a heart lost: the old side of its blind check)
			await _wait_for(func() -> bool: return b.x - game.world.scroll - game.world.x <= 335.0, 3.0)
			game.world.jump()
			var lives: int = game.world.lives
			await _wait_for(func() -> bool: return ("stomped" in b and b.stomped) or game.world.lives < lives, 2.0)
			await _wait(0.1)
		"hurt":  # a bandit runs into him: the instant after the blow
			await _start_game("game")
			await _wait(0.3)
			var game: Node = Nav.current
			game.autopilot = null
			var lives: int = game.world.lives
			game.world.mercy = 0
			_bandit_ahead(game.world, 150.0)
			await _wait_for(func() -> bool: return game.world.lives < lives, 3.0)
			await _wait(0.12)
		"lesson", "lesson_pause":  # the first run's first lesson (the world held, the hand), and paused in it
			Save.tutorial_seen = false
			Save.tutorial_learned = 0
			Nav.go(&"game", {})
			await _wait(1.0)
			var game: Node = Nav.current
			game._start()
			await _wait_for(func() -> bool: return is_instance_valid(game._tutorial) and game._tutorial.lesson != 0, 10.0)
			await _wait(0.8)
			if shot == "lesson_pause":
				game.pause_game()
				await _wait(0.6)
		"screens" when not Worlds.is_stars() and not Worlds.is_sky():  # (worlds 1 and 2: --cardin=0.25 after the
			await _capture_screens(vp, device)  # screen opens, --started= after the first touch, --resumed= after the
			# pause closes, --ended= after the HUD leaves as he falls: <device>__card_NN, start_NN, resume_NN, end_NN)
		"arrival" when not Worlds.is_stars() and not Worlds.is_sky():  # (worlds 1 and 2: his arrival home, frames at
			# --arrived=0.5,1.0 on the ending's own clock, World.end_time: <device>__arrive_NN)
			await _start_game("home")
			await get_tree().process_frame
			var g: Node = Nav.current
			g.autopilot = null
			if _args().has("lives"):  # (--lives=2 --bobs=200: a run home short of three stars, for the panel's stars)
				g.world.lives = int(_args().lives)
			if _args().has("bobs"):
				g.world.bobs = int(_args().bobs)
			await _wait_for(func() -> bool: return g.world.state != World.State.RUNNING, 8.0)
			var n := 0
			for s: String in String(_args().get("arrived", "")).split(",", false):
				var at := float(s)
				await _wait_for(func() -> bool: return g.world.end_time >= at, 5.0)
				_draw_now()
				n += 1
				_save(vp.get_texture().get_image(), device, "arrive_%02d" % n)
			if _args().has("panel"):  # then the results panel's reveal, --panel=0.37,1.01 after it opens: panel_NN
				await _wait_for(func() -> bool: return g._results_shown, 8.0)
				await _marks(vp, device, _args(), "panel", "panel")
		"lessons" when not Worlds.is_stars() and not Worlds.is_sky():  # (worlds 1 and 2: the first run's first lesson,
			await _capture_lessons(vp, device)  # --lessonin= after its card comes, --lessonout= after it is learned)
		"pause", "controls":
			await _start_game("game")
			await _wait(0.5)
			# (not with a ring on its way out or back: at half a second the returning ring was over his face)
			await _wait_for(func() -> bool: return Nav.current.world.rings.is_empty(), 2.0)
			await _wait(0.5)
			Nav.current.pause_game()
			await _wait(0.6)
			if shot == "controls":  # its gamepad plate opens the moves
				for n in Nav.current.find_children("*", "", true, false):
					if n is GamePanel:  # (its buttons: resume, home, controls, music, sounds)
						((n as GamePanel).card.find_children("*", "JuicyButton", true, false)[2] as JuicyButton).pressed.emit()
				await _wait(0.6)
		"resume":  # the countdown's first number
			await _start_game("game")
			await _wait(0.5)
			Nav.current.pause_game()
			await _wait(0.6)
			Nav.current.resume_game()
			await _wait(0.2)
		"camp":  # (2026-11-15, not in the default list) he runs past a camp fire: it flares up, "Camp fire!"
			await _start_game("camp")
			await _wait_for(func() -> bool: return Nav.current.world.camp >= 0, 3.0)
			# (j9_2: at 0.35 s "the only threat is cut off at the right edge": its notice still shows at 0.8 s; j9_9, at 0.8 s
			# the bandit after the fire was knocked out and gone, the rings flying at nothing: "no enemy or hazard on screen,
			# the two flying rings look like they're attacking the player": at 0.6 s it is whole in the frame, charging, its
			# "!" and red pool, his ring on its way to it)
			await _wait(0.6)
		"continue":  # (not in the default list) a run caught past a camp fire: the panel's CONTINUE
			await _start_game("camp")
			var game: Node = Nav.current
			await _wait_for(func() -> bool: return game.world.camp_world != null, 6.0)
			game.autopilot = null
			game.world._die(&"bandit")
			await _results(game)
		"restart":  # (not in the default list) CONTINUE pressed: the run waits at its camp fire for a tap
			await _start_game("camp")
			var game: Node = Nav.current
			await _wait_for(func() -> bool: return game.world.camp_world != null, 6.0)
			game.autopilot = null
			game.world._die(&"bandit")
			await _results(game)
			game._go_on()
			await _wait_for(func() -> bool: return Nav.current != game and not Nav.is_busy(), 8.0)
			await _wait(1.2)
		"gameover", "fell":
			await _start_game("climb")
			await _wait(0.4)
			var game: Node = Nav.current
			game.autopilot = null
			game.world._die(&"bandit" if shot == "gameover" else &"fall")
			await _results(game)
		"win":
			await _start_game("home")
			await get_tree().process_frame
			Nav.current.autopilot = null
			await _results(Nav.current)
		"settings", "credits":
			Nav.go(&"settings")
			await _wait(1.0)
			if shot == "credits":
				Nav.current._show_credits()
				await _wait(0.6)
		"settings_end":  # every scrolling list scrolled to its end
			Nav.go(&"settings")
			await _wait(0.8)
			for s: ScrollContainer in Nav.current.find_children("*", "ScrollContainer", true, false):
				s.scroll_vertical = 100000
			await _wait(0.3)
		"share":  # the card of a three-star run home, as the share button makes it
			await get_tree().process_frame  # (not while the tree sets up the first scene: as after a tap)
			picture = await ShareCard.render(82, 3)
	if banner:  # only where the game asks for one (not during play: [ads] banner_in_play)
		banner.visible = Services.ads.get(&"_banner_wanted") != false
	_draw_now()
	_save(picture if picture else vp.get_texture().get_image(), device, shot)
	if Nav.current:
		Nav.current.queue_free()
	Nav.reset()
	Nav.custom_viewport = get_tree().root
	if banner:
		banner.queue_free()
	vp.queue_free()
	await get_tree().process_frame


## (world 3, the Star Weave) its shots: the start card; "game", aiming on a stone, the gold path on the next one; "leap",
## in the air laying the thread; "weave", a beat after the second loop closes (an ancestor woken); "fight", the
## chakram round a stone at a star-eater; "pause"; "home", the Sun Gate's star chart; "gameover", the night's (a leap
## into the void after two loops, his last star).
const STAR_SHOTS := ["start", "game", "leap", "weave", "fight", "pause", "home", "gameover"]


func _capture_stars(shot: String) -> void:
	Save.goals_rank_3 = 0  # (the weaver's first goals, none met: the same pictures on any machine)
	Save.goals_mask_3 = 0
	# the long thread: the win strings on its second pattern, the loss falls short of the third
	Save.string_3 = {"home": 60, "gameover": 150}.get(shot, 0)
	Save.best_progress_3 = 0.62  # (his best so far: its mark on the star chart)
	Nav.go(&"orbit", {})
	await get_tree().process_frame
	var g: Node = Nav.current
	if shot == "start":
		await _wait(1.0)
		return
	g.autopilot = OrbitBot.new(7)
	var w: OrbitWorld = g.world
	match shot:
		"game":
			# (aiming to close a loop: what it would win shown before he leaps)
			var aiming := func() -> bool: return not w.in_air() and not g.view._preview.is_empty() \
					and g.view._preview.end == &"stone" and int(g.view._preview.stone) != w.stone \
					and not g.view._promise.is_empty()
			await _wait_for(func() -> bool: return w.woven.size() >= 1 and aiming.call(), 40.0)
			for k in 8:  # (he runs on once the bot lets go: shoot only while the gold path still lands on a stone)
				g.autopilot = null
				await _wait(0.05)
				if aiming.call():
					break
				g.autopilot = OrbitBot.new(7)
				await _wait_for(aiming, 10.0)
		"leap":
			await _wait_for(func() -> bool: return w.woven.size() >= 1 and w.in_air() and w.chain.size() >= 3 \
					and w.air_time > 0.35, 60.0)
		"weave":
			await _wait_for(func() -> bool: return w.woven.size() >= 2, 90.0)
			await _wait(0.3)
		"fight":
			await _wait_for(func() -> bool: return w.chakram_on and w.chakram_stone >= 0 and w.chakram_turned > 0.6 \
					and w.stone == w.chakram_stone \
					and w.beasts.any(func(b: OrbitWorld.Beast) -> bool: return b.alive and b.stone == w.chakram_stone), 90.0)
		"pause":
			await _wait(4.0)
			g.pause_game()
			await _wait(0.8)
		"home":
			Engine.time_scale = 4.0
			await _wait_for(func() -> bool: return w.state in [OrbitWorld.State.WON, OrbitWorld.State.DEAD], 60.0)
			Engine.time_scale = 1.0
			await _wait_for(func() -> bool: return g._results, 6.0)
			await _wait(5.2)  # (the goals met tick in after the stars, then the long thread fills)
		"gameover":
			await _wait_for(func() -> bool: return w.woven.size() >= 2 and not w.in_air(), 90.0)  # (lost midway, as a run is)
			g.autopilot = null
			w.lights = 1
			for k in 360:  # a leap into the void
				var a := TAU * k / 360.0 - PI
				if w._assisted(a) == a and w.predict(a).end == &"void":
					w.ang = a
					w._place_on(w.stone, a)
					break
			w.leap()
			await _wait_for(func() -> bool: return g._results, 8.0)
			await _wait(5.2)


## (world 4, Sky Pilot) its shots: the start card; "game", cruising with a fighter close; "approach", low on the way in
## to the second airport, its runway ahead; "storm", inside a storm's rough air; "trouble", a problem on board (the
## fire, the leak, the gear or the engine); "folk", the first villagers below shooting at him (a ball on its way, one
## still aiming: its "!", the sight, the reticle round him); "holed", a beat after a ball holed him (flown straight on:
## the holes, the smoke, the HULL bar); "crash", a beat after the racer came down, Panoramic under his chute;
## "pause"; "home", the logbook of a won run; "gameover", the logbook of a lost one.
const SKY_SHOTS := ["start", "game", "approach", "storm", "trouble", "folk", "holed", "crash", "pause", "home", "gameover", "card"]


func _capture_sky(shot: String) -> void:
	Save.best_progress_4 = 0.0
	Save.best_score_4 = 0
	Nav.go(&"flight", {})
	await get_tree().process_frame
	var g: Node = Nav.current
	if shot == "start":
		await _wait(1.0)
		return
	g.autopilot = FlightBot.new(7)
	var w: FlightWorld = g.world
	match shot:
		"game", "card":  # ("card": the menu's world card, tools/art/world_cards.py: no HUD)
			if shot == "card":
				g.hud.visible = false
			await _wait_for(func() -> bool: return w.jets.any(func(j: FlightWorld.Jet) -> bool:
					return j.on and j.kind in [&"fighter", &"delta"] and j.at.x > w.pos.x + 150.0 \
					and j.at.x < w.pos.x + 900.0), 60.0)
		"approach":
			await _wait_for(func() -> bool: return w.next_airport() == 1 and w.in_air() \
					and w.airports[1].x0 - w.pos.x < 1100.0 and w.airports[1].x0 - w.pos.x > 500.0, 90.0)
		"storm":
			await _wait_for(func() -> bool: return w.storms.any(func(s: FlightWorld.Storm) -> bool:
					return s.rough_has(w.pos) and absf(s.at.x - w.pos.x) < 300.0), 120.0)
		"trouble":
			await _wait_for(func() -> bool: return w.fire > 0.5 or (w.leak and w.fuel < 70.0) or w.gear_stuck \
					or w.engine_out, 150.0)
			await _wait(1.1)
		"folk":
			await _wait_for(func() -> bool: return w.shots.any(func(s: FlightWorld.Shot) -> bool: return s.age > 0.12) \
					and w.shooters.any(func(s: FlightWorld.Shooter) -> bool: return s.aim > 0.0), 70.0)
		"holed":
			g.autopilot.dodges = false
			await _wait_for(func() -> bool: return w.hits >= 1, 70.0)
			await _wait(0.7)
		"crash":
			await _wait_for(func() -> bool: return w.landings() >= 1 and w.in_air() and w.climb_out <= 0.0 \
					and w.ground_y(w.pos.x) - w.pos.y > 300.0, 90.0)
			g.autopilot = null
			w.set_hold(false)
			await _wait_for(func() -> bool: return w.mode == FlightWorld.Mode.CHUTE, 10.0)
			await _wait(1.1)
		"pause":
			await _wait(5.0)
			g.pause_game()
			await _wait(0.8)
		"home":
			Engine.time_scale = 4.0
			await _wait_for(func() -> bool: return w.state in [FlightWorld.State.WON, FlightWorld.State.DEAD], 500.0)
			Engine.time_scale = 1.0
			await _wait_for(func() -> bool: return g._results, 8.0)
			await _wait(3.4)
		"gameover":
			await _wait_for(func() -> bool: return w.landings() >= 2 and w.in_air() and w.climb_out <= 0.0 \
					and w.ground_y(w.pos.x) - w.pos.y > 300.0, 120.0)
			g.autopilot = null
			w.planes = 1
			w.set_hold(false)
			await _wait_for(func() -> bool: return g._results, 12.0)
			await _wait(3.4)


## (worlds 3 and 4, the polish pass) the bot plays a whole run; a frame is saved every --every seconds of game time,
## --frames at most, to look the run over picture by picture for flaws (the last frame: the result).
## (worlds 1 and 2) the screens' moments of change, each at its marks: the start card coming (--cardin), going at the
## first touch (--started), the resume countdown after a pause (--resumed), the HUD leaving as the run ends (--ended).
func _capture_screens(vp: SubViewport, device: String) -> void:
	var a := _args()
	Save.tutorial_seen = true
	Save.tutorial_learned = Tutorial.ALL | Tutorial.MOON
	Nav.go(&"game", {})
	var g: Node = Nav.current
	var t_card: float = await _marks(vp, device, a, "cardin", "card")
	await _wait(1.2 - t_card)
	g._start()
	g.autopilot = Bot.new(7)
	var t_start: float = await _marks(vp, device, a, "started", "start")
	await _wait(3.0 - t_start)
	g.pause_game()
	await _wait(0.6)
	g.resume_game()
	await _marks(vp, device, a, "resumed", "resume")
	await _wait(2.0)
	g.autopilot = null
	g.world.lives = 1
	g.world.mercy = 0
	_bandit_ahead(g.world, 150.0)
	await _wait_for(func() -> bool: return g.world.state != World.State.RUNNING, 5.0)
	if g.world.state == World.State.RUNNING:  # (stopped by a pinnacle, the bandit behind it: end the run as a blow would)
		g.world._die(&"bandit")
	await _wait_for(func() -> bool: return g._results_shown, 8.0)
	await _marks(vp, device, a, "ended", "end")


## (worlds 1 and 2) the first lesson's hint coming (--lessonin=0.05,0.1: lessonin_NN) and going once it is learned
## (--lessonout=0.05,0.1: lessonout_NN).
func _capture_lessons(vp: SubViewport, device: String) -> void:
	var a := _args()
	Save.tutorial_seen = false
	Save.tutorial_learned = 0
	Nav.go(&"game", {})
	await _wait(1.0)
	var g: Node = Nav.current
	g._start()
	await _wait_for(func() -> bool: return is_instance_valid(g._tutorial) and g._tutorial.lesson != 0, 10.0)
	var t_in: float = await _marks(vp, device, a, "lessonin", "lessonin")
	await _wait(1.0 - t_in)
	g._tutorial._learn()
	await _marks(vp, device, a, "lessonout", "lessonout")


## Frames at these marks (seconds from now, --key=0.05,0.1) named name_01...; the last mark back.
func _marks(vp: SubViewport, device: String, a: Dictionary, key: String, name: String) -> float:
	var t0 := 0.0
	var n := 0
	for s: String in String(a.get(key, "")).split(",", false):
		await _wait(float(s) - t0)
		t0 = float(s)
		_draw_now()
		n += 1
		_save(vp.get_texture().get_image(), device, "%s_%02d" % [name, n])
	return t0


func _tour(vp: SubViewport, device: String) -> void:
	var a := _args()
	var every := float(a.get("every", "3"))
	var frames := int(a.get("frames", "60"))
	Save.best_progress_3 = 0.0
	Save.best_progress_4 = 0.0
	Nav.go(&"orbit" if Worlds.is_stars() else &"flight", {})
	await get_tree().process_frame
	var g: Node = Nav.current
	var seed_value := int(a.get("seed", "7"))  # (--seed=N --miss=0.3: another bot run, missing that share of its moves)
	var miss := float(a.get("miss", "0"))
	var late := int(a.get("late", "0"))  # (--late=8: its thumb that many ticks late)
	g.autopilot = OrbitBot.new(seed_value, miss) if Worlds.is_stars() else FlightBot.new(seed_value, miss, late)
	# (world 4) instead: frames these seconds after each take-off (--after=0.5,1.2), or after each touchdown (--landed=)
	var marks: String = a.get("after", a.get("landed", ""))
	if marks != "" and Worlds.is_sky():
		var k := 0
		while k < frames:
			if a.has("after"):
				await g.world.took_off
			else:
				await g.world.touched
			var t0 := 0.0
			for s: String in marks.split(","):
				await _wait(float(s) - t0)
				t0 = float(s)
				_draw_now()
				k += 1
				_save(vp.get_texture().get_image(), device, "tour_%02d" % k)
		return
	# (world 4) instead: a frame as he passes each of these x in the level (--at_x=4100,4600,5000)
	if a.has("at_x") and Worlds.is_sky():
		var k := 0
		for s: String in String(a.at_x).split(","):
			await _wait_for(func() -> bool: return float(g.world.pos.x) >= float(s) or int(g.world.state) >= 2, 600.0)
			_draw_now()
			k += 1
			_save(vp.get_texture().get_image(), device, "tour_%02d" % k)
		return
	# (world 4) instead: frames these seconds after each radio line comes in at the bottom (--radio=0.05,0.6,5.4),
	# then these after the logbook opens (--ended=0.05,0.15)
	# (worlds 3 and 4: --started, --paused, --ended; --radio is world 4's)
	if (a.has("radio") or a.has("ended") or a.has("started") or a.has("paused")) and (Worlds.is_sky() or Worlds.is_stars()):
		var hud: Node = g.hud
		var k := 0
		# (--started=0.05,0.1: frames after his first touch sends the start card away)
		await _wait_for(func() -> bool: return g.phase == &"play", 60.0)
		var t1 := 0.0
		var n1 := 0
		for s: String in String(a.get("started", "")).split(",", false):
			await _wait(float(s) - t1)
			t1 = float(s)
			_draw_now()
			n1 += 1
			_save(vp.get_texture().get_image(), device, "start_%02d" % n1)
		# (--paused=0.05,0.1: 3 s into the flight, the pause opens: frames after it)
		if a.has("paused"):
			await _wait(3.0 - t1)
			g.pause_game()
			var t2 := 0.0
			var n2 := 0
			for s: String in String(a.paused).split(","):
				await _wait(float(s) - t2)
				t2 = float(s)
				_draw_now()
				n2 += 1
				_save(vp.get_texture().get_image(), device, "pause_%02d" % n2)
			g.resume_game()
		var last := INF  # (each line's age: a frame as it passes each mark, a new line starting the marks over)
		while a.has("radio") and k < frames and int(g.world.state) < 2:
			await get_tree().process_frame
			var age := float(hud._clock) - float(hud._radio_at)
			if age < last:
				last = -0.001
			for s: String in String(a.radio).split(","):
				if last < float(s) and age >= float(s) and k < frames:
					_draw_now()
					k += 1
					_save(vp.get_texture().get_image(), device, "tour_%02d" % k)
			last = age
		if a.has("ended"):
			Engine.time_scale = 4.0
			await _wait_for(func() -> bool: return g._results, 900.0)
			Engine.time_scale = 1.0
			var t0 := 0.0
			var e := 0
			for s: String in String(a.ended).split(","):
				await _wait(float(s) - t0)
				t0 = float(s)
				_draw_now()
				e += 1
				_save(vp.get_texture().get_image(), device, "end_%02d" % e)
		return
	# (world 3) instead: frames these seconds after each goal's banner shows (--banner=0.05,2.5)
	var at_banner: String = a.get("banner", "")
	if at_banner != "" and Worlds.is_stars():
		var hud: Node = g.hud
		var k := 0
		while k < frames and int(g.world.state) < 2:
			await _wait_for(func() -> bool: return not hud._banners.is_empty() and float(hud._banners[0][1]) >= 0.0, 600.0)
			if hud._banners.is_empty():
				return
			var shown: Array = hud._banners[0]
			var t0 := 0.0
			for s: String in at_banner.split(","):
				await _wait(float(s) - t0)
				t0 = float(s)
				_draw_now()
				k += 1
				_save(vp.get_texture().get_image(), device, "tour_%02d" % k)
			await _wait_for(func() -> bool: return hud._banners.is_empty() or hud._banners[0] != shown, 10.0)
		return
	# (world 3) instead: frames that many ticks after the new weaver's line at the bottom starts to come or go
	# (--coach=2,5), and how often it is between shown and gone, in the log
	if a.has("coach") and Worlds.is_stars():
		var hud: Node = g.hud
		var after: Array = []
		for s: String in String(a.coach).split(","):
			after.append(int(s))
		var k := 0
		var ticks := [0, 0, 0]  # gone, between, shown
		var turns := 0
		var last := 0.0
		var going := 0  # 1 coming, -1 going, 0 still
		var since := -1
		while int(g.world.state) < 2:
			await get_tree().process_frame
			var c := float(hud._coach_shown)
			ticks[0 if c <= 0.02 else (2 if c >= 0.98 else 1)] += 1
			var now := signi(roundi((c - last) * 1000.0))
			last = c
			if now != 0 and now != going:
				turns += 1
				since = 0
			going = now if now != 0 else (0 if c <= 0.0 or c >= 1.0 else going)
			if since >= 0:
				since += 1
				if since in after and k < frames:
					_draw_now()
					k += 1
					_save(vp.get_texture().get_image(), device, "tour_%02d" % k)
		print("coach line: gone %d, between %d, shown %d frames, %d turns" % (ticks + [turns]))
		return
	# (world 3) instead, in one run: frames these seconds before a moment's line ends (--leaving=0.3,0.1 -> pop_NN), these
	# seconds after the streak's fuse burns out (--fuseout=0.2,0.5 -> fuse_NN), and as the dive's prompt passes these
	# shares of shown, coming (--dive=0.3,0.7 -> divein_NN) and going (diveout_NN)
	if (a.has("leaving") or a.has("fuseout") or a.has("dive")) and Worlds.is_stars():
		var hud: Node = g.hud
		var marks_l: Array = Array(String(a.get("leaving", "")).split(",", false)).map(func(s: String) -> float: return float(s))
		var marks_f: Array = Array(String(a.get("fuseout", "")).split(",", false)).map(func(s: String) -> float: return float(s))
		var marks_d: Array = Array(String(a.get("dive", "")).split(",", false)).map(func(s: String) -> float: return float(s))
		var n := {"pop": 0, "fuse": 0, "divein": 0, "diveout": 0}
		var left := INF  # the oldest line's time left (last tick)
		var born := -1.0
		var burnt := INF  # seconds since the fuse burnt out (last tick)
		var dive := 0.0
		while int(g.world.state) < 2 and n.pop + n.fuse + n.divein + n.diveout < frames:
			await get_tree().process_frame
			var clock := float(hud._clock)
			var shots: Array[String] = []
			if not hud._pops.is_empty():
				var b := float(hud._pops[0][3])
				var now := OrbitHud.POP_LIFE - (clock - b)
				if b == born:
					for m: float in marks_l:
						if left > m and now <= m:
							shots.append("pop")
				born = b
				left = now
			else:
				born = -1.0
			var since := clock - float(hud._fuse_out_at)
			for m: float in marks_f:
				if burnt < m and since >= m:
					shots.append("fuse")
			burnt = since
			var d := float(hud._dive_shown)
			for m: float in marks_d:
				if dive < m and d >= m:
					shots.append("divein")
				elif dive > m and d <= m:
					shots.append("diveout")
			dive = d
			for kind: String in shots:
				n[kind] += 1
				_draw_now()
				_save(vp.get_texture().get_image(), device, "%s_%02d" % [kind, n[kind]])
		print("leaving shots: %s" % n)
		return
	# (world 3) instead: frames these seconds after a moment's line comes while an older one still shows (--pushed=0.03,0.1)
	var at_push: String = a.get("pushed", "")
	if at_push != "" and Worlds.is_stars():
		var hud: Node = g.hud
		var k := 0
		var last := -1.0  # the newest line's birth (-1: none showing)
		while k < frames and int(g.world.state) < 2:
			await get_tree().process_frame
			if hud._pops.is_empty():
				last = -1.0
				continue
			var newest := float(hud._pops[-1][3])
			if last >= 0.0 and newest > last + 0.05:
				var t0 := 0.0
				for s: String in at_push.split(","):
					await _wait(float(s) - t0)
					t0 = float(s)
					_draw_now()
					k += 1
					_save(vp.get_texture().get_image(), device, "tour_%02d" % k)
			last = float(hud._pops[-1][3]) if not hud._pops.is_empty() else -1.0
		return
	await _wait(float(a.get("from", "0")))  # (--from=85: the first frame that many seconds later, then every --every)
	for n in frames:
		await _wait(every)
		_draw_now()
		_save(vp.get_texture().get_image(), device, "tour_%02d" % (n + 1))
		var w: Object = g.world
		if int(w.state) >= 2:  # (State WON or DEAD in both worlds: the result's panel, once in)
			await _wait(4.0)
			_draw_now()
			_save(vp.get_texture().get_image(), device, "tour_%02d" % (n + 2))
			return


func _start_game(moment: String) -> void:
	var w: World = BotReplay.snapshot(_moments[moment]) if _moments.has(moment) else World.new()
	Nav.go(&"game", {"world": w})
	await get_tree().process_frame
	await get_tree().process_frame
	Nav.current.autopilot = Bot.new(7)


## The play to itself for a staged moment: the autopilot off, the bandits near him gone, and the time for a
## knocked-out one to finish its flight and for the rings in the air to land.
func _clear_stage(game: Node) -> void:
	game.autopilot = null
	for b: World.Bandit in game.world.bandits:
		if absf(b.x - game.world.scroll - game.world.x) < 1500.0:
			b.gone = true
	await _wait(0.7)
	game.world.rings.clear()  # (a ring still flying met the bandit staged next: a second ring on its way back)
	await _wait(0.1)
	# (blind round 15: "two red pickups sliced by the left edge like a glitch") the Red Bobs he has run past, about to
	# leave by the screen's left edge, are not in the still
	for bob: Node2D in game.view._bobs.values():
		if bob.position.x < game.world.scroll + game.world.x - 60.0:
			bob.set_process(false)  # (it shows and hides itself each frame: behind a bandit)
			bob.visible = false


## Brings the level's last bandit that is not a strong one (far away) `ahead` units in front of Panoramic, on his
## ground (closer if a wall stands in the way: never drawn inside a pillar); the others near him go.
func _bandit_ahead(w: World, ahead: float) -> World.Bandit:
	var wall := w.wall_ahead(w.x, w.y, ahead + 40.0, w.scroll)
	if wall >= 0.0:
		ahead = maxf(wall - w.x - 40.0, 90.0)
	for b in w.bandits:
		if absf(b.x - w.scroll - w.x) < 1500.0:
			b.gone = true
	var b: World.Bandit = w.bandits.filter(func(o: World.Bandit) -> bool: return not o.strong)[-1]
	b.gone = false
	b.active = true
	b.health = World.BANDIT_HEALTH
	b.jumper = false  # (the level's last one leaps a ring: the still of the blow was him alone, a heart down)
	b.dodges = 0
	b.x = w.scroll + w.x + ahead
	b.y = w.ground_y + 10.0
	b.prev_x = b.x
	b.prev_y = b.y
	return b


## Waits for the end panel (after his death or his arrival home), then for its whole reveal: the stars,
## the count rolling up, the way bar, the "new best" stamp (about 2.4 s for a win, 2.6 with a new best,
## 1.5 for a loss: REVEAL covers them all, so the numbers are final).
const REVEAL := 3.4


func _results(game: Node) -> void:
	await _wait_for(func() -> bool: return game._results_shown, 8.0)
	await _wait(REVEAL)


## Waits until `done` is true, at most `seconds`.
func _wait_for(done: Callable, seconds: float) -> void:
	var t := 0.0
	while not done.call() and t < seconds:
		await get_tree().process_frame
		t += get_process_delta_time()


## A grey stand-in where AdMob's banner goes (debug builds), so layouts can be checked.
func _fake_banner(vp: SubViewport, design: Vector2) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = 90
	vp.add_child(layer)
	var r := ColorRect.new()
	r.color = Color(0.15, 0.15, 0.15, 0.9)
	var w := 320.0 * Device.banner_height / 50.0
	r.size = Vector2(w, Device.banner_height)
	r.position = Vector2((design.x - w) / 2, design.y - Device.banner_height - Device.debug_insets.w)
	layer.add_child(r)
	var l := Label.new()
	l.text = "Ad banner (test)"
	l.add_theme_font_size_override(&"font_size", 14)
	l.position = r.position + Vector2(10, 6)
	layer.add_child(l)
	return layer


func _reset_state() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	Save.best_bobs = 0
	Save.best_stars = 0
	Save.games_played = 0
	Save.game_overs_since_ad = 0
	Save.tutorial_seen = true
	Save.tutorial_learned |= Tutorial.MOON  # (world 2's lessons too)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _save(img: Image, device: String, shot: String) -> void:
	var path := "%s/%s__%s.png" % [_out, device, shot]
	img.save_png(path)
	print("  ", device, " ", shot, " ", img.get_size())


func _args() -> Dictionary:
	var out := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			out[a.substr(2, a.find("=") - 2)] = a.substr(a.find("=") + 1)
	return out


## Draws this frame now. macOS doesn't draw a covered window, or one on another desktop, while the
## game keeps running: waiting for the next drawn frame could skip moments or wait forever.
func _draw_now() -> void:
	RenderingServer.force_draw(false)


## ... and what the game itself waits a drawn frame for would wait forever there (a panel's picture of the scene behind
## it, GamePanel._snapshot_then_enter: the pause, level won and game over stills came out with the HUD hidden and no
## panel, two runs in three): every frame the window is not drawn is drawn here.
func _process(_delta: float) -> void:
	if not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false)
