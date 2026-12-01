class_name FlightView
extends Node2D
## World 4's picture (FlightWorld), in the level's units (the screen 640 tall at zoom 1, y down), drawn between the
## rules' ticks (alpha). Back to front:
## The land is Kabylie's, round Tizi Ouzou (the owner's wish, 2026-11-15):
## - far: the Djurdjura's long snowy limestone wall and its high peak (Lalla Khedidja) along the horizon, green
##   ridges with their villages and forested hills in front of it, over the hazy Sebaou valley, at a small share of
##   the camera's moves; hills: green ridges nearer, olive groves on their slopes, villages of red-tiled houses
##   packed on their crests; clouds behind: cumulus at their own depth;
## - the storms' dark bodies, their rain and their bolts;
## - the land: one slab with an inked top, spring green low, limestone grey high, red earth under it, a band of
##   grass, strata and maquis bushes; on it the props (olive and fig trees, prickly pear hedges, limestone boulders by
##   a dry-stone wall, donkeys with their baskets, villages), the radio masts (red and white
##   lattice, a red light blinking on top), the wrecks smoking;
## - the airports: buildings by kind (a control tower, a radar mast with its dish turning, hangars, a fuel truck that
##   drives to him while he rolls, parked jets at the air base, bunting at home), a windsock, the runway (asphalt,
##   piano keys, a dashed centre line, the touchdown marks, edge lights), its approach lights (the "rabbit" running in)
##   and its PAPI (four lights: white over red on the glide path, all white too high, all red too low);
## - the Red Bobs, the vultures flapping, the jets (contrails), the cargo plane, the helicopter;
## - the way in: the glide path dotted down to the touchdown marks, the marks lit; with the engine out, where his
##   glide meets the land;
## - his racer (its shadow on the land under it), its exhaust, its fire and smoke, a leak's spray; his parachute;
##   a crash's fireball and wreck;
## - clouds in front, at more than the camera's moves.

const DIR := "res://assets/art/world4/"
const INK := Color("21140e")
const PLANE_K := 0.68  ## the racer's art drawn at this scale (its 400 px: ~270 units)
const FLY_PIVOT := Vector2(207.0, 98.0)  ## px in its "fly" art: the racer's middle (FlightWorld.pos)
const GEAR_PIVOT := Vector2(200.0, 102.0)
const BOB_R := 30.0
const HOLES: Array[Vector2] = [Vector2(-30, -2), Vector2(44, 8), Vector2(-82, -10), Vector2(8, 14)]  ## where they hole him
const INK_RING: Array[Vector2] = [Vector2(1, 0), Vector2(0.7, 0.7), Vector2(0, 1), Vector2(-0.7, 0.7), Vector2(-1, 0),
		Vector2(-0.7, -0.7), Vector2(0, -1), Vector2(0.7, -0.7)]
const MEADOW := Color("88984f")  ## the land's top, low: Kabylie's spring green
const GRASS := Color("7f9a47")
const ROCK := Color("aba597")  ## ... high: limestone
const ROCK_DEEP := Color("6d675f")
const SOIL := Color("7b4129")  ## the red earth under it
const ROOF := Color("b4532f")  ## the villages' red clay tiles
const ROOF_SHADE := Color("85391f")
const WALL := Color("e6dcc6")
const WALL_SHADE := Color("b5aa98")
const HAZE := Color("c6cfdc")
const ASPHALT := Color("4a4a52")
const FLANK_SHADE := 520.0  ## units under the land's top by which it is half way to its deep tone
const FLANK_ROWS: Array[float] = [95.0, 215.0, 355.0, 515.0, 695.0, 895.0, 1115.0]  ## its ground cover: rows this deep
const FLANK_CELL := 200.0  ## ... one thing (or none) each so many units along, wider with the rows
const ROCK_FACE: PackedVector2Array = [Vector2(-24, 2), Vector2(-20, -14), Vector2(-8, -27), Vector2(10, -29), Vector2(24, -13),
		Vector2(21, 2), Vector2(-24, 2)]  ## a block of limestone, its foot at 0
const ROCK_SIDE: PackedVector2Array = [Vector2(10, -29), Vector2(24, -13), Vector2(21, 2), Vector2(6, 2), Vector2(2, -12)]
const PARKED_CUT := 392.0  ## the fighter's art px before its afterburner (parked: engine cold)
const PARKED_GROUND := 166.0  ## ... its wheels' feet (its drop tank's foot at 142)
const PARKED_GEAR: Array[Vector3] = [Vector3(96, 108, 9), Vector3(282, 139, 11), Vector3(318, 134, 11)]
const GRADE_TONES := {&"butter": Color("ffd84a"), &"smooth": Color("7fe07a"), &"firm": Color("ffab3a"),
		&"hard": Color("ff5a3a"), &"belly": Color("ff5a3a")}

const TELEPORT := 400.0  ## (pacing) units in a tick past which a thing jumped (came on): drawn there at once
var world: FlightWorld
var alpha := 1.0
var phase := &"ready"
var cam := Vector2.ZERO  ## the camera's middle (the screen sets it)
var view_rect := Rect2()  ## what the screen shows, in level units
## The level y the reticle round him stays under (the screen sets it each frame: the foot of the HUD's top plates)
var sights_top := -INF
## The HUD's left column (fuel gauge, racers' and hull's plates, radar) in level units (the screen sets it each frame)
var hud_rects: Array[Rect2] = []
## (the polish pass, round 14, the blind judge: "pickups and smoke should stay out of the HUD zone") the Red Bobs he
## left behind and his smoke fade as they come near it, gone before they slide under the gauge and the radar
const HUD_FADE := 40.0  ## units over which a Red Bob he passed fades out before the HUD's left column
const SMOKE_FADE := 110.0  ## a puff's middle, the same
const CLOUD_R := 30.0  ## a puff that ends at least this big is a cloud of smoke, drawn inked and solid
const CLOUD_FULL := 0.7  ## its radius at its fullest, of the size it was given (solid, it weighs more than a fade did)
const CLOUD_LEAST := 7.0  ## a cloud shrunk under this is gone (smaller, inked, it is a grain of pepper on the sky)
const BOOM_TIME := 0.8  ## a crash's fireball lasts this long
const WRECK_SMOKE_RISE := 1.6  ## a fresh wreck's column of smoke takes this long to climb to its full height
var fx := Node2D.new()
## Light that belongs behind his racer (his last landing's rays): over the land, under the air's layer.
var fx_back := Node2D.new()

var _clock := 0.0
var _tex := {}  # sheet -> Texture2D
var _reg := {}  # piece -> [sheet, Rect2]
var _feet := {}  # a villager's piece -> x (px) of its feet in it
var _bob_tex: Texture2D
var _bob_px := 128.0
var _layers := {}  # name -> [Node2D, parallax share]
var _puffs: Array = []  # [at, vel, age, life, r0, r1, colour, turn]
var _puff_clock := 0.0
var _boom := Vector2.INF  # the last crash's fireball
var _boom_age := 10.0
var _bolt := PackedVector2Array()  # the last bolt's zigzag
var _bolt_age := 10.0
var _bolt_storm: FlightWorld.Storm
## (the polish pass, round 28: his racer took off through the fuel truck: it was parked at the runway's far end, under
## his climb, and drove up to stop just ahead of his nose, where his take-off run starts) a runway's fuel truck comes
## once he has landed there: from past the screen's left edge, along the land, up behind him (its middle TRUCK_BEHIND
## units behind his: a gap behind his tail), never past him; it stays where it served him when he leaves. (Not parked
## ahead: he takes off from anywhere past his touchdown; nor before the runway: the approach lights, his way in.)
var _trucks := {}  # airport -> its fuel truck's x, once he has landed there
const TRUCK_ENTER := 260.0  ## units past the view's left edge it sets off from
const TRUCK_BEHIND := 255.0
const TRUCK_SPEED := 520.0  ## units a second
var _far_seeds: Array = []
var _cloud_seeds: Array = []
var _front_seeds: Array = []
var _dot_tex: Texture2D  # a round dot: the landscape's many small round things, two triangles each (not a circle's fan)
const FAR_PAD := 8000.0  ## the far layer is built this far past what the level's start and end show of it (_build_far)
const HILL_STEP := 160.0  ## the hills' ridge: a point every so many of their units
const HILL_SPAN := 16  ## a stretch of the hills, built once and kept (_build_hills): so many steps long
var _hill_passes: Array[Node2D] = []  # under the hills' layer: what is drawn first, each stretch a child of each
var _hills := {}  # a stretch's number -> its nodes, one under each pass
const LAND_SPAN := 20  ## a stretch of the land's cover, built once and kept (_build_land): so many of its steps long
var _land_passes: Array[Node2D] = []  # under the land's layer, over its slab: its cover, what is drawn first first
var _land := {}  # a stretch's number -> its nodes, one under each pass
var _land_things: Node2D  # over them: what moves or changes on the land (airports, masts, wrecks, villagers)


func setup(w: FlightWorld) -> void:
	world = w
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for sheet in ["plane", "jets", "airport", "props", "clouds", "far", "folk"]:
		_tex[sheet] = load(DIR + sheet + ".png")
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + sheet + ".json"))
		for piece: String in d:
			var r: Array = d[piece].region
			_reg[StringName(piece)] = [sheet, Rect2(r[0], r[1], r[2], r[3])]
			if d[piece].has("feet"):
				_feet[StringName(piece)] = float(d[piece].feet)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.92, 1.0])
	g.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	var dot := GradientTexture2D.new()
	dot.gradient = g
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	dot.width = 96
	dot.height = 96
	_dot_tex = dot
	BobView.load_art()
	_bob_tex = BobView._sheet
	_bob_px = BobView._frame_px
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var x := -6000.0
	while x < world.end_x + 6000.0:  # the far mountains (their own units: the far layer moves 0.12 of the camera):
		# the Djurdjura's wall, unbroken along the horizon, its high peak now and then ...
		_far_seeds.append([x, &"khedidja" if rng.randi() % 4 == 0 else &"djurdjura", rng.randf_range(1.5, 1.85), 0])
		x += rng.randf_range(850.0, 1150.0)
	x = -5400.0
	while x < world.end_x + 6000.0:  # ... and in front of it the green ridges with their villages, the forested hills
		_far_seeds.append([x, [&"crest", &"forest", &"crest"][rng.randi() % 3], rng.randf_range(1.15, 1.5), 1])
		x += rng.randf_range(1300.0, 2100.0)
	x = -4000.0
	while x < world.end_x + 8000.0:  # clouds behind (0.6 of the camera)
		_cloud_seeds.append([x, rng.randf_range(-1600.0, -520.0), [&"cumulus", &"puff", &"bank", &"towering", &"puff"][rng.randi() % 5],
				rng.randf_range(0.8, 1.4)])
		x += rng.randf_range(700.0, 1500.0)
	x = -2000.0
	while x < world.end_x + 12000.0:  # wisps in front (1.25)
		_front_seeds.append([x, rng.randf_range(-2600.0, -1100.0), [&"puff", &"bank", &"cumulus"][rng.randi() % 3], rng.randf_range(1.2, 1.9)])
		x += rng.randf_range(2600.0, 5200.0)
	for spec: Array in [[&"far", 0.12], [&"hills", 0.4], [&"clouds", 0.6], [&"sky", 1.0], [&"land", 1.0], [&"air", 1.0]]:
		var n := Node2D.new()
		n.name = String(spec[0]).capitalize()
		add_child(n)
		_layers[spec[0]] = [n, spec[1]]
	_build_far()
	var land: Node2D = _layers[&"land"][0]
	for turn in 6:  # the land's cover: strata, ground cover, the grass band, bushes and flowers, the inked top, props
		var n := Node2D.new()
		land.add_child(n)
		_land_passes.append(n)
	_land_things = Node2D.new()
	_land_things.name = &"Things"
	land.add_child(_land_things)
	_land_things.draw.connect(_draw_land_things)
	var props := Brush.new(_tex["props"])  # the props on the land, the whole level's (90 of them): one picture, kept
	for pr: Array in world.props:
		var kind := StringName(pr[1])
		var k := {&"olive": 0.9, &"fig": 0.9, &"cactus": 0.66, &"stones": 0.78, &"donkey": 0.62, &"village": 0.95}.get(kind, 0.8) as float
		_piece(props, kind, Vector2(float(pr[0]), float(pr[2]) + 10.0), k, Vector2(0.5, 1.0), 0.0, fposmod(float(pr[0]), 2.0) < 1.0)
	_kept(props, _land_passes[5])
	for turn in 5:  # the hills: their ground, what is worked on it, its groves, its slopes' things, the near things
		var n := Node2D.new()
		(_layers[&"hills"][0] as Node2D).add_child(n)
		_hill_passes.append(n)
	(_layers[&"clouds"][0] as Node2D).draw.connect(_draw_clouds_back)
	(_layers[&"sky"][0] as Node2D).draw.connect(_draw_storms)
	(_layers[&"land"][0] as Node2D).draw.connect(_draw_land)
	(_layers[&"air"][0] as Node2D).draw.connect(_draw_air)
	fx.name = &"Fx"
	add_child(fx)
	fx_back.name = &"FxBack"
	add_child(fx_back)
	move_child(fx_back, (_layers[&"air"][0] as Node2D).get_index())
	var front := Node2D.new()
	front.name = &"Front"
	add_child(front)
	_layers[&"front"] = [front, 1.25]
	front.draw.connect(_draw_front)


## Each frame: the layers follow the camera at their shares, the effects age, all redrawn.
func update(delta: float) -> void:
	_clock += delta
	for k: StringName in _layers:
		var n: Node2D = _layers[k][0]
		n.position = cam * (1.0 - float(_layers[k][1]))
		if k != &"hills" and k != &"far":  # (those are built and kept: _tend_hills, _build_far)
			n.queue_redraw()
	_tend_hills()
	_tend_land()
	_land_things.queue_redraw()
	_age_puffs(delta)
	_boom_age += delta
	_bolt_age += delta
	_drive_truck(delta)


# --- helpers ---------------------------------------------------------------------------------------------------------

## A piece of art at `at`, its `pivot` (a share of its size) there, scaled, turned, mirrored, tinted.
func _piece(ci: Object, name: StringName, at: Vector2, k: float, pivot := Vector2(0.5, 1.0), turn := 0.0,
		flip := false, tint := Color.WHITE) -> void:
	var r: Array = _reg[name]
	var region: Rect2 = r[1]
	var size := region.size
	ci.draw_set_transform(at, turn, Vector2(-k if flip else k, k))
	ci.draw_texture_rect_region(_tex[r[0]], Rect2(-pivot * size, size), region, tint)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The same, inked: its silhouette first in ink a few units wider all round (the traffic's art is drawn thin; the
## racer's is inked), then it.
func _inked(ci: CanvasItem, name: StringName, at: Vector2, k: float, pivot := Vector2(0.5, 1.0), w := 6.0,
		flip := false) -> void:
	var r: Array = _reg[name]
	var region: Rect2 = r[1]
	var size := region.size
	var tex: Texture2D = _tex[r[0]]
	for d in INK_RING:
		ci.draw_set_transform(at + d * w, 0.0, Vector2(-k if flip else k, k))
		ci.draw_texture_rect_region(tex, Rect2(-pivot * size, size), region, Color(0.02, 0.0, 0.0))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_piece(ci, name, at, k, pivot, 0.0, flip)


func size_of(name: StringName) -> Vector2:
	return (_reg[name][1] as Rect2).size


## What a layer at share f shows (its own units).
func _seen(f: float, grow := 400.0) -> Rect2:
	var r := view_rect
	r.position += -cam * (1.0 - f)
	return r.grow(grow)


func plane_at() -> Vector2:
	return world.prev_pos.lerp(world.pos, alpha)


## (pacing, 2026-11-22) Where a jet, a vulture or a shot is drawn in this frame: between its place a tick before and
## now (alpha), as he is (plane_at()). Drawn at their ticks they moved every other frame on a 120 Hz screen (the rules
## run at 60) and stood still between, shuddering past his smooth racer.
func jet_at(j: FlightWorld.Jet) -> Vector2:
	return _drawn_at(j, j.at)


func bird_at(b: FlightWorld.Bird) -> Vector2:
	return _drawn_at(b, b.at)


func shot_at(sh: FlightWorld.Shot) -> Vector2:
	return _drawn_at(sh, sh.at)


var _ticks := {}  # (pacing) a thing -> [the world's time it was last seen at, its place then, its place a tick before]
var _ticks_pruned := 0.0


func _drawn_at(o: Object, now: Vector2) -> Vector2:
	var t := world.time
	var rec: Array = _ticks.get(o, [])
	if rec.is_empty():
		_ticks[o] = [t, now, now]
		return now
	if t != rec[0]:
		var n := maxf(roundf((t - float(rec[0])) / FlightWorld.TICK), 1.0)
		var was: Vector2 = rec[1]
		# a tick before (more than one went by in this frame: along the way it came); a jump (it came on) is not drawn
		rec[2] = now - (now - was) / n if now.distance_to(was) < TELEPORT * n else now
		rec[0] = t
		rec[1] = now
	if t - _ticks_pruned > 1.0 or t < _ticks_pruned:  # (those gone a second: let go)
		_ticks_pruned = t
		for k: Object in _ticks.keys():
			if t - float(_ticks[k][0]) > 1.0:
				_ticks.erase(k)
	return (rec[2] as Vector2).lerp(now, alpha)


func plane_pitch() -> float:
	return lerp_angle(world.prev_pitch, world.pitch, alpha)


# --- the far layers --------------------------------------------------------------------------------------------------

## (2026-11-24, the owner's "optimize") Each layer drawn in a few Brushes, one draw call each: the mountains' pictures,
## the haze, the ridges' pictures, then the valley with its villages and olive trees (they were ~80 calls).
## (2026-12-01, the rejection's "performance" pass) Built once for the whole level and kept: none of it moves, and the
## layer follows the camera at 0.12 of its way, so all he can ever see of it is some twenty mountains and as many
## villages and olive trees; it was worked out again every frame (0.33 ms of script: perf.tscn --redraws).
func _build_far() -> void:
	var layer: Node2D = _layers[&"far"][0]
	var brushes: Array[Brush] = [Brush.new(_tex["far"]), _flat(), Brush.new(_tex["far"]), _flat()]
	var ci: Brush = brushes[3]
	# (what the camera can show of it from the level's start to its end, FAR_PAD past each: the view and its margin)
	var seen := Rect2(-FAR_PAD, 0.0, float(_layers[&"far"][1]) * (world.end_x + FAR_PAD) + FAR_PAD * 2.0, 0.0)
	var base := 250.0
	var mist := Color("c9d5df")
	for row in 2:
		for s: Array in _far_seeds:
			if int(s[3]) != row:
				continue
			var k: float = s[2]
			var w := size_of(s[1]).x * k
			if float(s[0]) + w * 0.5 < seen.position.x or float(s[0]) - w * 0.5 > seen.end.x:
				continue
			_piece(brushes[row * 2], s[1], Vector2(s[0], base + (34.0 if row == 1 else 8.0)), k, Vector2(0.5, 1.0), 0.0, false,
					Color(0.95, 0.97, 1.0) if row == 1 else Color(0.9, 0.93, 1.0))
		if row == 0:  # the Djurdjura far away: the haze thickens down to its feet
			var top := base - 360.0
			brushes[1].draw_polygon(PackedVector2Array([Vector2(seen.position.x, top), Vector2(seen.end.x, top),
					Vector2(seen.end.x, base + 10.0), Vector2(seen.position.x, base + 10.0)]),
					PackedColorArray([Color(mist, 0.0), Color(mist, 0.0), Color(mist, 0.45), Color(mist, 0.45)]))
	# the valley under them (the Sebaou's): one ground going away, hazy blue-green at the mountains' feet, greener
	# toward him, its far olive trees and villages smaller and paler the farther
	var l := seen.position.x
	var r := seen.end.x
	var rows := [[base, Color("b9c6b2")], [base + 260.0, Color("a8b892")], [base + 900.0, Color("9cad82")], [base + 6000.0, Color("8c9f70")]]
	for k in rows.size() - 1:
		var y0: float = rows[k][0]
		var y1: float = rows[k + 1][0]
		ci.draw_polygon(PackedVector2Array([Vector2(l, y0), Vector2(r, y0), Vector2(r, y1), Vector2(l, y1)]),
				PackedColorArray([rows[k][1], rows[k][1], rows[k + 1][1], rows[k + 1][1]]))
	var x := floorf(l / 230.0) * 230.0
	while x < r:
		var h := fposmod(x * 0.731, 5.0)
		if h < 1.4:
			var d := fposmod(x * 0.377, 1.0)  # its distance: 0 at the mountains' feet
			var at := Vector2(x + h * 60.0, base + 20.0 + d * d * 520.0)
			if h < 0.35:
				_village(ci, at, 0.3 + 0.7 * d, int(x * 0.01), 0.55 - 0.3 * d)
			else:
				_far_olive(ci, at, 0.35 + 0.9 * d, Color("9fae8e").lerp(Color("6f8158"), d))
		x += 230.0
	for brush in brushes:
		_kept(brush, layer)


## A Brush for flat shapes and round dots: the dot's picture, its solid white middle for the flat ones.
func _flat() -> Brush:
	return Brush.new(_dot_tex)


func _hill_y(x: float) -> float:
	return 120.0 - 150.0 * (0.5 + 0.5 * sin(x / 1900.0)) - 90.0 * (0.5 + 0.5 * sin(x / 730.0 + 1.3)) - 30.0 * sin(x / 310.0)


## Kabylie's hills: green a step lighter and hazier than the land in front, in bands that come darker toward him,
## each a value step (its slopes, its maquis); along its crests the villages, red-tiled houses packed on the tops, a
## white minaret here and there; olive trees dotted down its slopes, bigger the nearer; in the nearer bands its own
## things small with distance (olive and fig trees, prickly pears, limestone, each on its shadow): one ground going
## away, not a green wall.
## (2026-11-24, the owner's "optimize") In Brushes, one draw call each (they were ~600 calls): the ground (its bands),
## what is worked on it (the terraces' walls, the warm patches), the groves on the terraces, the slopes' maquis, olive
## trees and villages and the near things' shadows, then the near things. (The groves now stand over the warm patches
## of the next stretch, as on the ground they grow from; a village's foot over the top terrace's olive trees, as before.)
## (2026-12-01, the rejection's "performance" pass) Built once, a stretch of HILL_SPAN steps at a time as it comes into
## view, and kept while it is near: all of it is a matter of x alone, yet it was worked out again every frame, ~600
## shapes in script: 2.6 ms of a 7.3 ms frame on a desktop (perf.tscn --hide=Hills). Each pass is a node, each stretch
## a child of each: all the ground first, then what is on it, as when it was one picture.
func _tend_hills() -> void:
	var seen := _seen(0.4, 600.0)
	var span := HILL_STEP * HILL_SPAN
	var first := int(floorf(seen.position.x / span))
	var last := int(floorf(seen.end.x / span))
	for i in range(first, last + 1):
		if not _hills.has(i):
			_build_hills(i)
	for i: int in _hills.keys():
		if i < first - 1 or i > last + 1:
			for n: Node2D in _hills[i]:
				n.queue_free()
			_hills.erase(i)


## A stretch of the hills: its points from x0 to x0 + HILL_SPAN steps (its last point is the next stretch's first: the
## bands meet edge to edge, the lines end to end, cut square).
func _build_hills(stretch: int) -> void:
	var ground := _flat()
	var ci := ground
	var worked := _flat()
	var groves := Brush.new(_tex["props"])
	var slopes := _flat()
	var near := Brush.new(_tex["props"])
	var x0 := stretch * HILL_STEP * HILL_SPAN
	var tones := [Color("a9b78e"), Color("96a978"), Color("839b65"), Color("718c54")]
	var drops := [0.0, 70.0, 170.0, 320.0]
	var ridge := PackedVector2Array()
	var edges: Array[PackedVector2Array] = []
	for b in tones.size():
		var pts := PackedVector2Array()
		for s in HILL_SPAN + 1:
			var x := x0 + s * HILL_STEP
			var dy: float = drops[b] + (18.0 * sin(x / 520.0 + b * 1.7) if b > 0 else 0.0)
			pts.append(Vector2(x, _hill_y(x) + dy * (1.0 + 0.25 * b)))
		if b == 0:
			ridge = pts
		edges.append(pts)
		var poly := pts.duplicate()
		poly.append(Vector2(pts[pts.size() - 1].x, 6000.0))
		poly.append(Vector2(pts[0].x, 6000.0))
		ci.draw_colored_polygon(poly, tones[b])
		if b > 0:
			ci.line(pts, Color(0.18, 0.26, 0.1, 0.3), 3.0, false)
	ci.line(ridge, Color("5f7045"), 3.5, false)
	# the slopes worked by hand: stretches of terraces along the contour (a dry-stone wall, its light top over a dark
	# foot) planted with olive groves in rows (the painted olive tree, small), and warm patches of dry grass and red
	# earth between them
	ci = worked
	var tall := [87.0, 168.0, 305.0, 300.0]
	for b in edges.size():
		var e := edges[b]
		var band := (tones[b] as Color)
		var wall := band.lerp(Color("ddd5c2"), 0.4)
		var foot := band.darkened(0.25)
		var warm := band.lerp(Color("b48c58"), 0.5)
		var sc := 0.55 + 0.2 * b
		var k := 0.05 + 0.025 * b
		var tint := Color(0.86, 0.9, 0.86).lerp(Color.WHITE, 0.33 * b / 3.0)
		var trees := 5 if b < 2 else 4
		for i in e.size() - 1:
			var a := e[i]
			var c := e[i + 1]
			var h := fposmod(floorf(a.x / HILL_STEP) * 0.4137 + b * 0.53, 1.0)
			if h < 0.5:
				for t in 2:
					var off: float = tall[b] * (0.3 + 0.38 * t)
					var p0 := a + Vector2(0, off)
					var p1 := c + Vector2(0, off)
					ci.draw_line(p0 + Vector2(0, 2.5 * sc), p1 + Vector2(0, 2.5 * sc), foot, 2.5 * sc)
					ci.draw_line(p0, p1, wall, 2.0 * sc)
					for q in trees:
						var j := fposmod(h * 7.0 + q * 0.37 + t * 0.21, 1.0)
						var at := p0.lerp(p1, (q + 0.25 + 0.5 * j) / trees) + Vector2(0, 1.0 * sc)
						_piece(groves, &"olive", at, k * (0.85 + 0.3 * j), Vector2(0.5, 0.97), 0.0, j > 0.5, tint)
			elif h < 0.75:  # dry grass, red earth
				var at := a.lerp(c, 0.5) + Vector2(0, tall[b] * 0.45)
				_dot(ci, at, 80.0 + 30.0 * b, Color(warm, 0.6), 0.2)
	# patches of darker maquis, olive trees dotted down the slopes, bigger toward him
	ci = slopes
	for b in range(1, edges.size()):
		var e := edges[b]
		var band := (tones[b] as Color)
		var patch := band.lerp(Color("5d7a3c"), 0.35)
		var olive := band.lerp(Color("4c5b38"), 0.6)
		var depth := 60.0 + 70.0 * b
		for i in e.size() - 1:
			var h := fposmod(e[i].x * 0.0731 + b * 0.37, 1.0)
			var h2 := fposmod(e[i].x * 0.1193 + b * 0.61, 1.0)
			if h < 0.5:
				var at := e[i].lerp(e[i + 1], h2) + Vector2(0, 20.0 + depth * h)
				_dot(ci, at, (70.0 + 140.0 * h2) * (0.7 + 0.25 * b), Color(patch, 0.55), 0.16)
			for q in 3:
				var u := fposmod(h * 3.7 + q * 0.43 + h2, 1.0)
				if u > 0.7:
					continue
				var d := fposmod(h2 * 5.3 + q * 0.29, 1.0)
				var at := e[i].lerp(e[i + 1], fposmod(u * 1.7 + q * 0.33, 1.0)) + Vector2(0, 8.0 + depth * d)
				_far_olive(ci, at, (0.45 + 0.22 * b) * (0.8 + 0.4 * d), olive)
	# the villages on the crests (each top of the ridge, and more along it), a few olive trees between them (each
	# stretch its own points but its last, the next one's first)
	for i in ridge.size() - 1:
		var p := ridge[i]
		var seed := int(floorf(p.x / HILL_STEP))
		var top := p.y <= _hill_y(p.x - HILL_STEP) and p.y < _hill_y(p.x + HILL_STEP)
		if top or posmod(seed * 7, 10) < 2:
			_village(ci, p + Vector2(0, 8.0), (1.25 if top else 1.0) + 0.1 * float(posmod(seed, 3)), seed, 0.15)
			continue
		var g := fposmod(p.x * 0.37, 7.0)
		if g < 2.0:
			_far_olive(ci, p + Vector2(g * 30.0, 3.0), 0.75 + 0.2 * g, Color("6f7d55"))
	# Kabylie's own things in the nearer bands, small with distance, each on its shadow
	for b in [2, 3]:
		var e := edges[b]
		var k := 0.2 if b == 2 else 0.3
		var tint := Color(0.9, 0.92, 0.9) if b == 2 else Color(0.97, 0.98, 0.96)
		for i in e.size() - 1:
			var h := fposmod(e[i].x * 0.271 + b * 3.1, 11.0)
			if h > 3.0:
				continue
			var kind: StringName = [&"olive", &"fig", &"cactus", &"stones"][int(fposmod(e[i].x * 0.013 + b, 4.0))]
			var at := e[i].lerp(e[i + 1], 0.5) + Vector2(0, 26.0 + 40.0 * (b - 2) + h * 14.0)
			var w := size_of(kind).x * k
			_dot(ci, at + Vector2(0, -2.0), w * 0.45, Color((tones[b] as Color).darkened(0.3), 0.7), 0.16)
			_piece(near, kind, at, k, Vector2(0.5, 0.97), 0.0, h > 1.5, tint)
	var nodes: Array[Node2D] = []
	var brushes: Array[Brush] = [ground, worked, groves, slopes, near]
	for turn in brushes.size():
		nodes.append(_kept(brushes[turn], _hill_passes[turn]))
	_hills[stretch] = nodes


## A node under `under` that shows what `brush` holds, and keeps it: painted again whenever the node is redrawn (on
## entering the tree, on being shown again).
func _kept(brush: Brush, under: Node2D) -> Node2D:
	var n := Node2D.new()
	n.draw.connect(func() -> void: brush.paint(n.get_canvas_item()))
	under.add_child(n)
	return n


## A far olive tree: a short trunk and a round, lumpy crown.
func _far_olive(ci: Object, at: Vector2, k: float, col: Color) -> void:
	ci.draw_line(at, at + Vector2(-2.0, -12.0) * k, col.darkened(0.25), 4.0 * k)
	_dot(ci, at + Vector2(-6.0, -18.0) * k, 10.0 * k, col)
	_dot(ci, at + Vector2(6.0, -19.0) * k, 11.0 * k, col)
	_dot(ci, at + Vector2(0.0, -26.0) * k, 10.0 * k, col.lightened(0.08))


## A round dot of radius r at `at`, squashed to an ellipse by `squash` (its height over its width).
func _dot(ci: Object, at: Vector2, r: float, col: Color, squash := 1.0) -> void:
	ci.draw_texture_rect(_dot_tex, Rect2(at.x - r, at.y - r * squash, r * 2.0, r * 2.0 * squash), false, col)


## A Kabyle village on a crest at `at` (its foot): its stone houses packed close, higher toward the middle, cream walls
## (the right side in shade), low red tile roofs, dark little windows; one in three has a white minaret. `haze` (0..1)
## fades it toward the sky's haze with distance.
func _village(ci: Object, at: Vector2, k: float, seed: int, haze: float) -> void:
	var mist := Color("c9d4dc")
	var wall := WALL.lerp(mist, haze)
	var wall_shade := WALL_SHADE.lerp(mist, haze)
	var roof := ROOF.lerp(mist, haze)
	var roof_shade := ROOF_SHADE.lerp(mist, haze)
	var dark := Color("4a3a32").lerp(mist, haze)
	var n := 5 + posmod(seed * 13, 4)
	var houses := []
	for j in n:
		var u := (j + 0.5) / n - 0.5  # -0.5 .. 0.5 across
		var hw := (13.0 + 5.0 * float(posmod(seed * 31 + j * 17, 3))) * k
		var hh := (16.0 + 6.0 * float(posmod(seed * 11 + j * 7, 3))) * k
		var lift := (1.0 - absf(u) * 2.0) * 22.0 * k  # higher toward the middle: the crest
		var row := posmod(j + seed, 2)
		houses.append([at.x + u * n * 22.0 * k, at.y - lift - row * 9.0 * k, hw, hh, row])
	houses.sort_custom(func(p: Array, q: Array) -> bool: return p[4] > q[4])  # the back row first
	if posmod(seed, 3) == 0:  # the minaret, in the back
		var mx := at.x + 4.0 * k
		var top := at.y - 74.0 * k
		ci.draw_rect(Rect2(mx - 5.0 * k, top, 10.0 * k, 64.0 * k), wall)
		ci.draw_rect(Rect2(mx + 1.0 * k, top, 4.0 * k, 64.0 * k), wall_shade)
		ci.draw_rect(Rect2(mx - 6.5 * k, top - 3.0 * k, 13.0 * k, 4.0 * k), wall_shade)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(mx - 5.0 * k, top - 3.0 * k), Vector2(mx, top - 11.0 * k),
				Vector2(mx + 5.0 * k, top - 3.0 * k)]), roof)
	for hs: Array in houses:
		var cx: float = hs[0]
		var base: float = hs[1]
		var hw: float = hs[2]
		var hh: float = hs[3]
		var body := Rect2(cx - hw, base - hh, hw * 2.0, hh)
		ci.draw_rect(body, wall)
		ci.draw_rect(Rect2(cx + hw * 0.3, base - hh, hw * 0.7, hh), wall_shade)
		ci.draw_rect(Rect2(cx - hw * 0.55, base - hh * 0.62, 3.5 * k, 4.5 * k), dark)
		ci.draw_rect(Rect2(cx + hw * 0.05, base - hh * 0.62, 3.5 * k, 4.5 * k), dark)
		var eave := base - hh
		var ridge_y := eave - hw * 0.42
		ci.draw_colored_polygon(PackedVector2Array([Vector2(cx - hw - 3.0 * k, eave + 1.0 * k), Vector2(cx, ridge_y),
				Vector2(cx + hw + 3.0 * k, eave + 1.0 * k)]), roof)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(cx, ridge_y), Vector2(cx + hw + 3.0 * k, eave + 1.0 * k),
				Vector2(cx + hw * 0.25, eave + 1.0 * k)]), roof_shade)
		if k > 0.6:
			ci.draw_line(Vector2(cx - hw - 3.0 * k, eave + 1.0 * k), Vector2(cx + hw + 3.0 * k, eave + 1.0 * k), dark, 1.5)


func _draw_clouds_back() -> void:
	var ci: Node2D = _layers[&"clouds"][0]
	var seen := _seen(0.6, 900.0)
	for s: Array in _cloud_seeds:
		var x := float(s[0]) - _clock * 14.0  # (a slow drift)
		if x < seen.position.x or x > seen.end.x:
			continue
		_piece(ci, s[2], Vector2(x, s[1]), s[3], Vector2(0.5, 0.5), 0.0, false, Color(1, 1, 1, 0.82))


func _draw_front() -> void:
	var ci: Node2D = _layers[&"front"][0]
	var seen := _seen(1.25, 1200.0)
	for s: Array in _front_seeds:
		var x := float(s[0])
		if x < seen.position.x or x > seen.end.x:
			continue
		# never a veil over him: a wisp that crosses him thins out round him
		var half := size_of(s[2]) * float(s[3]) * 0.5
		var off := Vector2(x, s[1]) - cam * 0.25 - plane_at()
		var e := maxf(absf(off.x) / (half.x + 260.0), absf(off.y) / (half.y + 160.0))
		var a := 0.42 * clampf((e - 0.8) / 0.7, 0.0, 1.0)
		_piece(ci, s[2], Vector2(x, s[1]), s[3], Vector2(0.5, 0.5), 0.0, false, Color(1, 1, 1, a))


# --- the storms ------------------------------------------------------------------------------------------------------

func _draw_storms() -> void:
	var ci: Node2D = _layers[&"sky"][0]
	var seen := view_rect.grow(1200.0)
	for s in world.storms:
		if s.at.x + s.w < seen.position.x or s.at.x - s.w > seen.end.x:
			continue
		var g := world.ground_y(s.at.x)
		var bottom := s.at.y + 200.0
		# the shade under it and its rain, slanting, falling
		var half := s.w * 0.4
		var shade := Color(0.16, 0.18, 0.3, 0.14)
		var clear := Color(shade, 0.0)
		var xs := [s.at.x - half * 1.1, s.at.x - half * 0.5, s.at.x + half * 0.5, s.at.x + half * 1.1]
		for c in 3:  # (soft at its sides and at the land: no ruled edge)
			var e0: Color = clear if c == 0 else shade
			var e1: Color = clear if c == 2 else shade
			ci.draw_polygon(PackedVector2Array([Vector2(xs[c], bottom), Vector2(xs[c + 1], bottom), Vector2(xs[c + 1], g),
					Vector2(xs[c], g)]), PackedColorArray([e0, e1, Color(e1, e1.a * 0.4), Color(e0, e0.a * 0.4)]))
		var n := int(half * 2.0 / 46.0)
		for k in n:
			var rx := s.at.x - half + k * 46.0 + fposmod(k * 37.0, 23.0)
			var fall := fposmod(_clock * 900.0 + k * 131.0, 260.0)
			var y := bottom + fall
			while y < g:
				ci.draw_line(Vector2(rx - (y - bottom) * 0.12, y), Vector2(rx - (y - bottom) * 0.12 - 9.0, y + 48.0), Color(0.75, 0.8, 0.95, 0.42), 3.0)
				y += 260.0
		var k := s.w * 1.05 / size_of(&"storm").x
		var lit := 1.0 + 0.8 * maxf(0.0, 1.0 - s.flash / 0.18)
		_piece(ci, &"storm", s.at + Vector2(0, -40.0), k, Vector2(0.5, 0.55), 0.0, false, Color(0.54 * lit, 0.57 * lit, 0.7 * lit))
		# its charge round him: crackles while he is in its dark body
		if s.charge > 0.05 and world.in_air():
			var p := plane_at()
			for j in 5:
				var a := _clock * 9.0 + j * 1.3
				var c := p + Vector2.from_angle(a) * (110.0 + 30.0 * sin(_clock * 23.0 + j))
				ci.draw_polyline(PackedVector2Array([c, c + Vector2(14, -18), c + Vector2(4, -26), c + Vector2(20, -46)]),
						Color(0.75, 0.9, 1.0, minf(1.0, s.charge * 2.0)), 4.0)
	# the last bolt
	if _bolt_age < 0.28 and _bolt.size() > 1:
		var a := 1.0 - _bolt_age / 0.28
		ci.draw_polyline(_bolt, Color(0.55, 0.7, 1.0, 0.45 * a), 26.0)
		ci.draw_polyline(_bolt, Color(1, 1, 1, a), 8.0)


## A bolt from the storm's body down to the land, or to him.
func bolt(s: FlightWorld.Storm, at_him: bool) -> void:
	_bolt_age = 0.0
	_bolt_storm = s
	var top := Vector2(s.bolt_x, s.at.y + 120.0)
	var end := plane_at() if at_him else Vector2(s.bolt_x + randf_range(-80, 80), world.ground_y(s.bolt_x))
	_bolt = PackedVector2Array([top])
	var n := 9
	for k in range(1, n):
		var p := top.lerp(end, float(k) / n)
		_bolt.append(p + Vector2(randf_range(-55, 55), randf_range(-20, 20)))
	_bolt.append(end)


# --- the land --------------------------------------------------------------------------------------------------------

func _draw_land() -> void:
	var ci: Node2D = _layers[&"land"][0]
	var seen := view_rect.grow(700.0)
	var x0 := maxf(seen.position.x, world.ground_x0)
	var x1 := minf(seen.end.x, world.ground_x0 + (world.ground.size() - 1) * world.ground_step)
	var step := world.ground_step
	var top := PackedVector2Array()
	var x := floorf(x0 / step) * step
	while x <= x1 + step:
		top.append(Vector2(x, world.ground_y(x)))
		x += step
	if top.size() < 2:
		return
	# the slab: per point a colour by height (savanna low, rock high), darker down. (The recordings' fourth pass: its
	# shade ran from the top to far under the frame, so what showed of a tall hill was one flat tone: now half of it
	# within FLANK_SHADE of the top, the rest below, whatever the frame.)
	var bottom := seen.end.y + 800.0
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var low := PackedVector2Array()
	var low_cols := PackedColorArray()
	for i in top.size():
		var p := top[i]
		var hi := clampf((-p.y - 250.0) / 700.0, 0.0, 1.0)
		# one light, from the left: a slope that climbs toward the right faces it, one that falls away is in shade
		var lit := clampf((top[maxi(i - 1, 0)].y - top[mini(i + 1, top.size() - 1)].y) / (2.0 * step) * 1.6, -1.0, 1.0)
		var tone := MEADOW.lerp(ROCK, hi)
		tone = tone.lightened(0.1 * lit) if lit > 0.0 else tone.darkened(-0.13 * lit)
		pts.append(p)
		cols.append(tone)
		# (down its flank the land is lower: meadow again under a rocky top, on its way to the deep tone)
		var hi2 := clampf((-p.y - FLANK_SHADE - 250.0) / 700.0, 0.0, 1.0)
		var tone2 := MEADOW.lerp(ROCK, hi2)
		tone2 = tone2.lightened(0.1 * lit) if lit > 0.0 else tone2.darkened(-0.13 * lit)
		low.append(p + Vector2(0, FLANK_SHADE))
		low_cols.append(tone2.lerp(SOIL.lerp(ROCK_DEEP, hi2), 0.4))
	var deep := low.duplicate()
	var deep_cols := low_cols.duplicate()
	for k in range(top.size() - 1, -1, -1):
		var p := top[k]
		pts.append(low[k])
		cols.append(low_cols[k])
		deep.append(Vector2(p.x, maxf(bottom, p.y + FLANK_SHADE + 400.0)))
		deep_cols.append(SOIL.lerp(ROCK_DEEP, clampf((-p.y - FLANK_SHADE - 650.0) / 700.0, 0.0, 1.0)))
	ci.draw_polygon(deep, deep_cols)
	ci.draw_polygon(pts, cols)


## The land's cover: the strata under its top, its flank's ground cover, the grass band and the bushes and flowers
## along its top, its inked top. Built once, a stretch of LAND_SPAN steps at a time as it comes into view, and kept
## while it is near, as the hills are (_tend_hills): a matter of x alone, it was worked out again every frame, with
## the airports ~100 draw calls and 1.4 ms of a frame on a desktop (perf.tscn --hide=Land, 2026-12-01). Each pass is a
## node, each stretch a child of each (all the strata, then all the ground cover...), over the slab, under the land's
## things; the props are one picture for the whole level (setup).
func _tend_land() -> void:
	var seen := view_rect.grow(700.0)
	var span := world.ground_step * LAND_SPAN
	var first := int(floorf(seen.position.x / span))
	var last := int(floorf(seen.end.x / span))
	for i in range(first, last + 1):
		if not _land.has(i):
			_build_land(i)
	for i: int in _land.keys():
		if i < first - 1 or i > last + 1:
			for n: Node2D in _land[i]:
				n.queue_free()
			_land.erase(i)


## A stretch of the land's cover. Its lines are pieces of the level's (Tris.piece): they take the point before the
## stretch and the point after it, and meet the next stretch's exactly.
func _build_land(stretch: int) -> void:
	var nodes: Array[Node2D] = []
	_land[stretch] = nodes
	var step := world.ground_step
	var from := stretch * step * LAND_SPAN
	var to := from + step * LAND_SPAN
	# (the land's own span, as its slab's: a step past its last point)
	var x0 := maxf(from, floorf(world.ground_x0 / step) * step)
	var x1 := minf(to, floorf((world.ground_x0 + world.ground.size() * step) / step) * step)
	var count := int(roundf((x1 - x0) / step)) + 1
	if count < 2:
		return
	var top := PackedVector2Array()
	for j in range(-1, count + 1):
		var x := x0 + j * step
		top.append(Vector2(x, world.ground_y(x)))
	# strata: soft darker lines under the top
	var strata := _flat()
	for depth: float in [70.0, 170.0, 300.0]:
		var line := PackedVector2Array()
		for p in top:
			line.append(p + Vector2(0, depth + 16.0 * sin(p.x / 400.0 + depth)))
		strata.piece(line, Color(0.25, 0.12, 0.05, 0.16), 6.0, false)
	var cover := _flat()
	_dress_flank(cover, from, to)
	# the grass band and bushes along the top
	var grass := _flat()
	var band := PackedVector2Array()
	for p in top:
		band.append(p + Vector2(0, 16.0))
	grass.piece(band, Color(GRASS, 0.9), 26.0, false)
	var growth := _flat()
	var ci := growth
	for j in range(1, count + 1 if x1 < to else count):  # (its own points: its last is the next stretch's first)
		var p := top[j]
		if world.airport_at(p.x) >= 0:
			continue
		var h := fposmod(p.x * 0.618, 3.0)
		if h < 1.4:  # the maquis: dark green bushes
			var bp := p + Vector2(h * 40.0, 4.0)
			_dot(ci, bp, 14.0 + 8.0 * h, Color("4f6a32"))
			_dot(ci, bp + Vector2(10, -6), 10.0 + 5.0 * h, Color("6a8640"))
		var f := fposmod(p.x * 0.377 + 0.5, 4.0)
		if f < 1.6:  # spring flowers in the grass: poppies or yellow mustard
			var col := Color("c8402a") if f < 0.8 else Color("e3c23e")
			for q in 5:
				var fp := p + Vector2(-30.0 + q * 15.0 + 6.0 * sin(p.x + q * 2.0), 8.0 + 9.0 * fposmod(q * 0.37 + f, 1.0))
				_dot(ci, fp, 4.5, col)
	var ink := _flat()
	ink.piece(top, INK, 6.0)
	var brushes: Array[Brush] = [strata, cover, grass, growth, ink]
	for turn in brushes.size():
		nodes.append(_kept(brushes[turn], _land_passes[turn]))


## What moves or changes on the land, over its cover: the airports, the masts, the wrecks, the villagers.
func _draw_land_things() -> void:
	var ci := _land_things
	var seen := view_rect.grow(700.0)
	for i in world.airports.size():
		var a := world.airports[i]
		# (all of an airport lies between its approach lights, 800 before its runway, and its last building's far side:
		# it was drawn from 5300 ahead of the view to 2300 behind it, off screen most of that time)
		if a.x1 + 500.0 < seen.position.x or a.x0 - 1000.0 > seen.end.x:
			continue
		_draw_airport(ci, i, a)
	for m: Array in world.masts:
		if absf(float(m[0]) - cam.x) < view_rect.size.x:
			_draw_mast(ci, float(m[0]), float(m[1]), float(m[2]))
	for wr: Array in world.wrecks:
		var wx := float(wr[0])
		if wx < seen.position.x or wx > seen.end.x:
			continue
		var kind := StringName(wr[1])
		_piece(ci, kind, Vector2(wx, float(wr[2]) + 14.0), 0.7, Vector2(0.5, 1.0))
		_smoke_column(ci, Vector2(wx + 20.0, float(wr[2]) - 40.0), 0.7)
	for sh in world.shooters:
		if sh.at.x > seen.position.x and sh.at.x < seen.end.x:
			_villager(ci, sh)
	# his own wreck, a while
	if world.time - world.wreck_time < 40.0 and world.crashes > 0:
		_piece(ci, &"wreck", world.wreck + Vector2(0, 16.0), PLANE_K, Vector2(0.5, 1.0))
		_smoke_column(ci, world.wreck + Vector2(40.0, -30.0), 1.0, (world.time - world.wreck_time) / WRECK_SMOKE_RISE)
		if world.time - world.wreck_time < 6.0:
			_flames(ci, world.wreck + Vector2(60.0, -20.0), 1.4)


## The land's flank dressed as the hills behind it are (the recordings' fourth pass: a tall hill's flank was one flat
## khaki tone, a third of the screen, and on a tablet an airfield's foreground the same): row after row under its top,
## bigger toward him, clumps of maquis on their shadows, patches of dry grass with its tufts, poppies and mustard in
## greener grass, pale limestone; under an airfield, mown grass: clover, daisies, short tufts. Ground cover only,
## nothing with a size of its own: the land's things stand on its inked top. A stretch's: the cells that start from
## x0 up to x1 (_build_land).
func _dress_flank(ci: Object, x0: float, x1: float) -> void:
	for r in FLANK_ROWS.size():
		var depth: float = FLANK_ROWS[r]
		var s := 1.0 + 0.16 * r
		var cell := FLANK_CELL * s
		var shift := r * 97.0
		var c := ceilf((x0 + shift) / cell)
		while c * cell - shift < x1:
			var h := fposmod(c * 0.4137 + r * 0.53, 1.0)
			var h2 := fposmod(c * 0.7321 + r * 0.29, 1.0)
			var x := (c + 0.15 + 0.7 * h2) * cell - shift
			c += 1.0
			var at := Vector2(x, world.ground_y(x) + depth + 36.0 * (h2 - 0.5) * s)
			if world.airport_at(x) >= 0:  # mown grass: clover with its daisies, short tufts
				if h < 0.6:
					_dot(ci, at, 78.0 * s, Color("5c7a36", 0.55), 0.3)
					for q in 5:
						var dp := at + Vector2(-52.0 + q * 26.0 + 8.0 * sin(x + q * 2.3), -9.0 + 20.0 * fposmod(q * 0.41 + h2, 1.0)) * s
						_dot(ci, dp, 4.5 * s, Color("f4f0dc"))
				for q in 5:
					var tp := at + Vector2(-92.0 + 44.0 * q + 16.0 * sin(x * 1.3 + q * 1.9), 22.0 + 16.0 * cos(x + q * 2.1)) * s
					ci.draw_line(tp, tp + Vector2(-4.0, -11.0) * s, Color("4c6a2c", 0.9), 2.6 * s)
					ci.draw_line(tp + Vector2(5.0, 0.0) * s, tp + Vector2(8.0, -9.0) * s, Color("b7ca78", 0.9), 2.6 * s)
				continue
			if h < 0.3:  # a clump of maquis on its shadow, its top lit
				_dot(ci, at + Vector2(6.0, 8.0) * s, 40.0 * s, Color(0.16, 0.2, 0.08, 0.32), 0.34)
				_dot(ci, at + Vector2(-15.0, -9.0) * s, 21.0 * s, Color("4f6a32"))
				_dot(ci, at + Vector2(13.0, -12.0) * s, 25.0 * s, Color("4f6a32"))
				_dot(ci, at + Vector2(1.0, -24.0) * s, 19.0 * s, Color("6a8640"))
			elif h < 0.48:  # dry grass, its tufts
				_dot(ci, at, 170.0 * s, Color("c4b06c", 0.42), 0.16)
				for q in 4:
					var tp := at + Vector2(-90.0 + 58.0 * q + 20.0 * sin(x + q * 1.7), 6.0 * cos(x + q)) * s
					ci.draw_line(tp, tp + Vector2(-5.0, -15.0) * s, Color("8d7c3d", 0.85), 3.0 * s)
					ci.draw_line(tp + Vector2(6.0, 0.0) * s, tp + Vector2(10.0, -12.0) * s, Color("8d7c3d", 0.85), 3.0 * s)
			elif h < 0.64:  # spring flowers in greener grass
				_dot(ci, at, 130.0 * s, Color(GRASS, 0.6), 0.2)
				var col := Color("c8402a") if h < 0.56 else Color("e3c23e")
				for q in 6:
					var fp := at + Vector2(-80.0 + q * 32.0 + 9.0 * sin(x + q * 2.0), -10.0 + 22.0 * fposmod(q * 0.37 + h2, 1.0)) * s
					_dot(ci, fp, 5.0 * s, col)
			elif h < 0.76:  # limestone breaking through
				_dot(ci, at + Vector2(4.0, 6.0) * s, 44.0 * s, Color(0.2, 0.17, 0.12, 0.36), 0.3)
				_rock(ci, at + Vector2(24.0, 2.0) * s, 0.62 * s, h2 > 0.5)
				_rock(ci, at + Vector2(-8.0, 0.0) * s, s, h2 < 0.5)
			elif h > 0.88:  # a darker stretch of scrub
				_dot(ci, at, 190.0 * s, Color("5d7a3c", 0.4), 0.15)


## A block of limestone, its foot at `at`: a pale top, its right side in shade, a thin line of ink round it.
func _rock(ci: Object, at: Vector2, k: float, flip: bool) -> void:
	ci.draw_set_transform(at, 0.0, Vector2(-k if flip else k, k))
	ci.draw_colored_polygon(ROCK_FACE, WALL_SHADE if flip else WALL)
	ci.draw_colored_polygon(ROCK_SIDE, WALL if flip else WALL_SHADE)
	ci.draw_polyline(ROCK_FACE, Color(INK, 0.6), 2.5, true)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A villager below: standing, or (aiming, just fired) its weapon up at him, facing him; a kick back as it fires;
## aiming, a red "!" over its head.
func _villager(ci: CanvasItem, s: FlightWorld.Shooter) -> void:
	var since := world.time - s.fired
	var near := absf(s.at.x - world.pos.x) < 1500.0 and world.in_air()
	var name := StringName(String(s.kind) + "_aim") if s.aim > 0.0 or (since < 2.5 and near) else s.kind
	var size := size_of(name)
	var at := s.at + Vector2(0, 8)
	if since < 0.25:
		at.x -= s.face * 14.0 * (1.0 - since / 0.25)
	_dot(ci, s.at + Vector2(0, 6), 66.0, Color(0.1, 0.05, 0.02, 0.32), 0.2)
	_inked(ci, name, at, FlightWorld.FOLK_K, Vector2(float(_feet.get(name, size.x * 0.5)) / size.x, 1.0), 2.0, s.face > 0.0)
	if since < 2.5 and s.kind != &"granny":  # its gun still smoking
		var m := s.muzzle()
		for j in 4:
			var u := fposmod(_clock * 0.9 + j * 0.25, 1.0)
			_dot(ci, m + Vector2(sin(_clock * 3.0 + j) * 10.0 * u, -110.0 * u), 10.0 + 22.0 * u,
					Color(0.9, 0.88, 0.84, 0.5 * (1.0 - u) * clampf((2.5 - since) / 0.8, 0.0, 1.0)))
	if s.aim > 0.0:
		_bang(ci, at + Vector2(-s.face * 10.0, -size.y * FlightWorld.FOLK_K - 44.0), 25.0 * (1.0 + 0.18 * sin(_clock * 20.0)))


## A red "!" in a ring: someone about to shoot.
func _bang(ci: CanvasItem, at: Vector2, r: float) -> void:
	_dot(ci, at, r + 6.0, INK)
	_dot(ci, at, r, Color("e8452c"))
	ci.draw_rect(Rect2(at.x - r * 0.15, at.y - r * 0.64, r * 0.3, r * 0.78), Color.WHITE)
	_dot(ci, at + Vector2(0, r * 0.47), r * 0.18, Color.WHITE)


## A wreck's column of smoke. `grown` (0..1) is how far up it has risen yet: a fresh wreck's column climbs out of it
## (it stood whole, 330 high, on the frame of the crash).
func _smoke_column(ci: CanvasItem, at: Vector2, k: float, grown := 1.0) -> void:
	var bank: Array = []
	for j in 8:
		var u := fposmod(_clock * 0.2 + j / 8.0, 1.0)
		if u > grown:
			continue
		var p := at + Vector2(46.0 * u * u * k + sin(_clock + j) * 7.0, -330.0 * u * k)
		var r := (22.0 + 30.0 * u) * k * minf(u / 0.07, 1.0) * (1.0 - smoothstep(0.6, 1.0, u))
		if r > 1.5:
			bank.append([p, r, Color(0.33, 0.31, 0.33), j * 1.9 + u * 2.0])
	_clouds(ci, bank)


## Clouds of smoke, each [its middle, its radius, its tone, its turn], in the racer's own line language: a billow of
## three lobes, one ink rim round the bank of them (their ink first, then their bodies), a lighter tone on their upper
## left. (the recordings' review, 2026-11-20, third pass: each puff was a flat see-through disc, growing as it faded:
## "ghost circles" over the land behind a holed racer, round a crash and over a wreck. One round ball each, they
## read as cannonballs: hence the lobes)
func _clouds(ci: CanvasItem, bank: Array, rim := true) -> void:
	var lobes: Array = []  # [middle, radius, tone]
	for c: Array in bank:
		var at: Vector2 = c[0]
		var r := float(c[1])
		var turn := float(c[3])
		var tone := Color(c[2] as Color, 1.0)
		lobes.append([at, r * 0.8, tone])
		lobes.append([at + Vector2.from_angle(turn) * r * 0.52, r * 0.56, tone])
		lobes.append([at + Vector2.from_angle(turn + 2.4) * r * 0.5, r * 0.48, tone])
	if rim:
		for l: Array in lobes:
			_dot(ci, l[0], float(l[1]) + maxf(2.5, float(l[1]) * 0.08), INK)
	for l: Array in lobes:
		_dot(ci, l[0], l[1], l[2])
	for l: Array in lobes:
		var r := float(l[1])
		_dot(ci, (l[0] as Vector2) + Vector2(-0.16, -0.2) * r, r * 0.74, (l[2] as Color).lightened(0.09))


func _flames(ci: CanvasItem, at: Vector2, k: float) -> void:
	# tongues streaming back over him in the wind, inked: red round orange round a yellow core
	var tongues := []
	for j in 5:
		var f := 0.75 + 0.25 * sin(_clock * 29.0 + j * 2.1)
		var base := at + Vector2((j - 2.0) * 12.0 * k, 0)
		var h := (62.0 + 26.0 * float(j % 2) - 8.0 * absf(j - 2.0)) * f * k
		var tip := base + Vector2(-h * 0.85, -h * 0.55 + sin(_clock * 13.0 + j) * 9.0 * k)
		tongues.append([base, tip])
	for layer: Array in [[INK, 1.35], [Color("d8341f"), 1.0], [Color("ff8a1e"), 0.68], [Color("ffd84a"), 0.36]]:
		for t: Array in tongues:
			var base: Vector2 = t[0]
			var tip: Vector2 = base.lerp(t[1], 0.35 + 0.65 * float(layer[1]) / 1.35)
			var w := 15.0 * k * float(layer[1])
			var side := (tip - base).orthogonal().normalized() * w
			ci.draw_colored_polygon(PackedVector2Array([base + side, tip, base - side]), layer[0])
			ci.draw_circle(base, w, layer[0])


func _draw_mast(ci: CanvasItem, x: float, h: float, g: float) -> void:
	var top := g - h
	var half := 30.0
	var red := Color("d8341f")
	var white := Color("f2ece0")
	var bands := 6
	for b in bands:  # the lattice, red and white bands
		var y0 := g - h * b / bands
		var y1 := g - h * (b + 1) / bands
		var w0 := half * (1.0 - 0.75 * b / bands)
		var w1 := half * (1.0 - 0.75 * (b + 1) / bands)
		var c := red if b % 2 == 0 else white
		ci.draw_line(Vector2(x - w0, y0), Vector2(x - w1, y1), INK, 9.0)
		ci.draw_line(Vector2(x + w0, y0), Vector2(x + w1, y1), INK, 9.0)
		ci.draw_line(Vector2(x - w0, y0), Vector2(x - w1, y1), c, 5.0)
		ci.draw_line(Vector2(x + w0, y0), Vector2(x + w1, y1), c, 5.0)
		ci.draw_line(Vector2(x - w0, y0), Vector2(x + w1, y1), c, 3.0)
		ci.draw_line(Vector2(x + w0, y0), Vector2(x - w1, y1), c, 3.0)
		ci.draw_line(Vector2(x - w1, y1), Vector2(x + w1, y1), INK, 3.0)
	ci.draw_line(Vector2(x, top), Vector2(x, top - 40.0), INK, 4.0)
	var on := fposmod(_clock, 1.2) < 0.6
	ci.draw_circle(Vector2(x, top - 44.0), 9.0, INK)
	ci.draw_circle(Vector2(x, top - 44.0), 6.5, Color(1.0, 0.25, 0.15) if on else Color(0.45, 0.1, 0.08))
	if on:
		ci.draw_circle(Vector2(x, top - 44.0), 22.0, Color(1.0, 0.3, 0.2, 0.25))


# --- the airports ----------------------------------------------------------------------------------------------------

func _draw_airport(ci: CanvasItem, i: int, a: FlightWorld.Airport) -> void:
	var y := a.y
	var len := a.x1 - a.x0
	var by := y - 2.0  # the buildings' feet (behind the runway)
	# (the polish pass, round 26: his racer took off through the radar masts. Their lattice is the masts' in the hills,
	# the red and white ones that bring him down, and he flew through it unharmed: the city's stood where he lifts off,
	# the air base's at its runway's end, under his climb. A take-off can start anywhere past the touchdown (a press
	# 0.45 s after it), so no place on a runway he leaves is clear of his climb: the radars stand only at the start's
	# strip (behind him) and at home (he rolls past it to his stop); the plateau's dish, under his climb past the hangar,
	# stands before it, where he rolls)
	match a.kind:
		&"strip":
			_radar(ci, Vector2(a.x0 - 10.0, by), 0.6)
			_piece(ci, &"tower", Vector2(a.x0 + 170.0, by), 0.7)
			_piece(ci, &"hangar", Vector2(a.x0 + len * 0.72, by), 0.6)
			_windsock(ci, Vector2(a.x0 + len * 0.45, by))
		&"city":
			_piece(ci, &"hangar", Vector2(a.x0 + len * 0.25, by), 0.75)
			_piece(ci, &"tower", Vector2(a.x0 + len * 0.55, by), 0.9)
			_windsock(ci, Vector2(a.x0 + len * 0.95, by))
		&"plateau":
			_piece(ci, &"hangar", Vector2(a.x0 + len * 0.6, by), 0.55)
			_piece(ci, &"dish", Vector2(a.x0 + len * 0.46, by), 0.55)
			_windsock(ci, Vector2(a.x0 + len * 0.34, by))
		&"base":
			# (the polish pass, round 100: two hangars alike, each with the same fighter parked the same way at its door,
			# read as one picture pasted twice) the second a size smaller, the base's helicopter on the apron before it,
			# nose the other way
			_piece(ci, &"hangar", Vector2(a.x0 + len * 0.2, by), 0.75)
			_piece(ci, &"hangar", Vector2(a.x0 + len * 0.42, by), 0.64)
			_parked_jet(ci, a.x0 + len * 0.2 + 30.0, by, 0.46)  # in front of its hangar's door
			_piece(ci, &"heli", Vector2(a.x0 + len * 0.42 + 40.0, by + 2.0), 0.5)
			_piece(ci, &"tower", Vector2(a.x0 + len * 0.84, by), 0.8)
		&"field":
			_piece(ci, &"hangar", Vector2(a.x0 + len * 0.6, by), 0.65)
			_piece(ci, &"dish", Vector2(a.x0 + len * 0.82, by), 0.5)
			_windsock(ci, Vector2(a.x0 + len * 0.35, by))
		&"home":
			_piece(ci, &"hangar", Vector2(a.x0 + len * 0.18, by), 0.8)
			_piece(ci, &"tower", Vector2(a.x0 + len * 0.48, by), 1.0)
			_radar(ci, Vector2(a.x0 + len * 0.66, by), 0.85)
			_piece(ci, &"village", Vector2(a.x0 + len * 0.86, by), 0.8)
			_bunting(ci, a.x0 + len * 0.3, a.x0 + len * 0.42, by)
			_windsock(ci, Vector2(a.x1 - 120.0, by))
	# the fuel truck: behind him once he has landed (_drive_truck); home's by the village, past his stop
	if i == world.airports.size() - 1:
		_piece(ci, &"truck", Vector2(a.x0 + len * 0.9, by), 0.55)
	elif _trucks.has(i):
		var tx: float = _trucks[i]
		_piece(ci, &"truck", Vector2(tx, world.ground_y(tx) - 2.0), 0.55)
	_runway(ci, i, a)


## A fighter parked at the air base, its nose to the right: on its wheels (struts and tyres in ink), its engine cold
## (the art's afterburner cut off). (The tour: two jets in flight, flames lit, sat on the runway where he rolls, and
## he went through them.)
func _parked_jet(ci: CanvasItem, x: float, by: float, k: float) -> void:
	var r: Array = _reg[&"fighter"]
	var region: Rect2 = r[1]
	region.size.x = PARKED_CUT
	var o := Vector2(region.size.x * 0.5, PARKED_GROUND)  # (the art's px: its middle, on the ground)
	ci.draw_set_transform(Vector2(x, by), 0.0, Vector2(-k, k))
	for g: Vector3 in PARKED_GEAR:  # (x, its belly there, the tyre's radius)
		var hub := Vector2(g.x, PARKED_GROUND - g.z) - o
		ci.draw_line(Vector2(g.x, g.y) - o, hub, INK, 9.0)
		_dot(ci, hub, g.z + 3.0, INK)
		_dot(ci, hub, g.z - 1.5, Color("3b3b42"))
	ci.draw_texture_rect_region(_tex[r[0]], Rect2(-o, region.size), region)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _runway(ci: CanvasItem, i: int, a: FlightWorld.Airport) -> void:
	var y := a.y
	var top := y - 8.0
	ci.draw_rect(Rect2(a.x0 - 40.0, top, a.x1 - a.x0 + 80.0, 34.0), INK)
	ci.draw_rect(Rect2(a.x0 - 34.0, top + 3.0, a.x1 - a.x0 + 68.0, 26.0), ASPHALT)
	ci.draw_rect(Rect2(a.x0 - 34.0, top + 3.0, a.x1 - a.x0 + 68.0, 6.0), Color("6a6a74"))
	# piano keys at both ends, the dashed centre line, the touchdown marks
	for end: float in [a.x0, a.x1 - 150.0]:
		for k in 6:
			ci.draw_rect(Rect2(end + k * 26.0, top + 11.0, 14.0, 14.0), Color("eeeeea"))
	var x := a.x0 + 240.0
	while x < a.x1 - 240.0:
		ci.draw_rect(Rect2(x, top + 16.0, 60.0, 5.0), Color("e8e8e0"))
		x += 120.0
	var lit := world.next_airport() == i and world.in_air() and a.grade == &""
	var mk := Color("ffe9a0") if lit else Color("eeeeea")
	for k in 3:
		ci.draw_rect(Rect2(a.x0 + FlightWorld.MARKS.x + 60.0 + k * 220.0, top + 9.0, 110.0, 18.0), mk)
	if lit:  # the marks lit: land here
		var pulse := 0.5 + 0.5 * sin(_clock * 5.0)
		ci.draw_rect(Rect2(a.x0 + FlightWorld.MARKS.x, top - 10.0, FlightWorld.MARKS.y - FlightWorld.MARKS.x, 50.0),
				Color(1.0, 0.9, 0.4, 0.14 + 0.12 * pulse))
	# edge lights
	x = a.x0 - 30.0
	while x <= a.x1 + 30.0:
		ci.draw_circle(Vector2(x, top + 1.0), 4.5, Color("fff3c0"))
		x += 110.0
	# the approach lights: posts down from the land, a light running in
	var rabbit := fposmod(_clock * 2.4, 1.0)
	for k in range(1, 9):
		var lx := a.x0 - 60.0 - k * 90.0
		var g := world.ground_y(lx)
		var ly := minf(g - 12.0, y - 16.0)
		if g - ly > 6.0:
			ci.draw_line(Vector2(lx, g), Vector2(lx, ly), INK, 5.0)
		var on := absf((1.0 - rabbit) * 9.0 - k) < 0.7
		ci.draw_circle(Vector2(lx, ly), 9.0, INK)
		ci.draw_circle(Vector2(lx, ly), 6.5, Color(1, 1, 1) if on else Color("ffcf6a"))
		if on:
			ci.draw_circle(Vector2(lx, ly), 22.0, Color(1, 1, 0.9, 0.35))
	# the PAPI: beside the marks, four lights
	if i > 0:
		var px := a.x0 + 300.0
		ci.draw_rect(Rect2(px - 46.0, y - 40.0, 92.0, 26.0), INK)
		ci.draw_line(Vector2(px - 30.0, y - 14.0), Vector2(px - 30.0, y - 4.0), INK, 5.0)
		ci.draw_line(Vector2(px + 30.0, y - 14.0), Vector2(px + 30.0, y - 4.0), INK, 5.0)
		var whites := papi(i)
		for k in 4:
			var c := Color(1, 1, 1) if k < whites else Color(1.0, 0.18, 0.12)
			ci.draw_circle(Vector2(px - 33.0 + k * 22.0, y - 27.0), 8.0, c)


## The PAPI's white lights (0 too low .. 4 too high; 2: on the glide path) for airport i as he flies now.
func papi(i: int) -> int:
	var a := world.airports[i]
	var touch := a.x0 + 200.0
	var p := plane_at()
	if p.x >= touch - 40.0:
		return 2
	var slope := (a.y - FlightWorld.WHEELS - p.y) / (touch - p.x)
	var r := slope / FlightWorld.GLIDE
	if r > 1.5:
		return 4
	if r > 1.18:
		return 3
	if r > 0.82:
		return 2
	if r > 0.5:
		return 1
	return 0


func _windsock(ci: CanvasItem, at: Vector2) -> void:
	ci.draw_line(at, at + Vector2(0, -150), INK, 7.0)
	ci.draw_line(at, at + Vector2(0, -150), Color("d8d0c0"), 3.5)
	var flap := sin(_clock * 6.0) * 6.0
	var p0 := at + Vector2(0, -148)
	for k in 5:
		var u0 := k / 5.0
		var u1 := (k + 1) / 5.0
		var c := Color("ff6a1a") if k % 2 == 0 else Color("f6f0e6")
		var w0 := 18.0 * (1.0 - u0 * 0.5)
		var w1 := 18.0 * (1.0 - u1 * 0.5)
		var a0 := p0 + Vector2(-80.0 * u0, 6.0 * u0 + flap * u0)
		var a1 := p0 + Vector2(-80.0 * u1, 6.0 * u1 + flap * u1)
		ci.draw_colored_polygon(PackedVector2Array([a0 + Vector2(0, -w0 * 0.5), a1 + Vector2(0, -w1 * 0.5), a1 + Vector2(0, w1 * 0.5),
				a0 + Vector2(0, w0 * 0.5)]), c)
	ci.draw_polyline(PackedVector2Array([p0 + Vector2(0, -9), p0 + Vector2(-80, -4.5 + 6 + flap), p0 + Vector2(-80, 4.5 + 6 + flap),
			p0 + Vector2(0, 9), p0 + Vector2(0, -9)]), INK, 3.0)


func _radar(ci: CanvasItem, at: Vector2, k: float) -> void:
	_piece(ci, &"radar", at, k)
	# the dish on its platform, turning (its width swings, mirrored half the turn)
	var h := size_of(&"radar").y * k
	var turn := _clock * 1.6
	var sx := cos(turn)
	var d := size_of(&"dish")
	var dk := k * 0.75
	var top := at + Vector2(-size_of(&"radar").x * k * 0.12, -h + 14.0 * k)
	ci.draw_set_transform(top, 0.0, Vector2(dk * absf(sx) * signf(sx + 0.0001), dk))
	var r: Array = _reg[&"dish"]
	ci.draw_texture_rect_region(_tex[r[0]], Rect2(Vector2(-d.x * 0.5, -d.y), d), r[1])
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _bunting(ci: CanvasItem, x0: float, x1: float, y: float) -> void:
	var tones := [Color("e8452e"), Color("ffd23a"), Color("3a8fd8"), Color("7fbf3a")]
	for x: float in [x0, x1]:
		ci.draw_line(Vector2(x, y), Vector2(x, y - 230.0), INK, 8.0)
		ci.draw_line(Vector2(x, y), Vector2(x, y - 230.0), Color("f2ece0"), 4.0)
	var n := 12
	for k in n:
		var u0 := float(k) / n
		var u1 := float(k + 1) / n
		var p0 := Vector2(lerpf(x0, x1, u0), y - 220.0 + 40.0 * sin(u0 * PI))
		var p1 := Vector2(lerpf(x0, x1, u1), y - 220.0 + 40.0 * sin(u1 * PI))
		var mid := (p0 + p1) * 0.5 + Vector2(sin(_clock * 4.0 + k) * 3.0, 34.0)
		ci.draw_colored_polygon(PackedVector2Array([p0, p1, mid]), tones[k % 4])
		ci.draw_line(p0, p1, INK, 2.5)


## The fuel truck: while he rolls after a landing, it drives in from the left and up behind him (never past him).
func _drive_truck(delta: float) -> void:
	var i := world.rolling_on
	if world.mode == FlightWorld.Mode.ROLL and not world.departing and i > 0 and i < world.airports.size() - 1:
		if not _trucks.has(i):
			_trucks[i] = minf(view_rect.position.x - TRUCK_ENTER, world.pos.x - TRUCK_BEHIND)
		var x: float = _trucks[i]
		_trucks[i] = move_toward(x, maxf(world.pos.x - TRUCK_BEHIND, x), TRUCK_SPEED * delta)


# --- the air ---------------------------------------------------------------------------------------------------------

func _draw_air() -> void:
	var ci: Node2D = _layers[&"air"][0]
	var seen := view_rect.grow(500.0)
	_draw_way_in(ci)
	# the Red Bobs
	var behind := plane_at().x - 120.0
	for k in world.bobs.size():
		if world.bob_taken_at[k] >= 0.0:
			continue
		var b := world.bobs[k]
		if b.x < seen.position.x or b.x > seen.end.x:
			continue
		var at := b + Vector2(0, sin(_clock * 3.4 + k * 0.9) * 6.0)
		var a := _hud_clear(at, BOB_R + 8.0, HUD_FADE) if b.x < behind else 1.0  # (one he passed, near the HUD)
		if a <= 0.0:
			continue
		ci.draw_circle(at, BOB_R + 7.0, Color(0.2, 0.0, 0.06, 0.45 * a))
		ci.draw_arc(at, BOB_R + 3.0, 0.0, TAU, 24, Color(1.0, 0.82, 0.36, 0.95 * a), 3.0)
		var face := k % 4 if fposmod(_clock * 0.7 + k * 0.37, 4.0) < 3.8 else 1
		ci.draw_texture_rect_region(_bob_tex, Rect2(at - Vector2.ONE * BOB_R * 1.1, Vector2.ONE * BOB_R * 2.2),
				Rect2(face * _bob_px, 0, _bob_px, _bob_px), Color(1, 1, 1, a))
	# vultures: wings up and down
	for b in world.birds:
		if b.at.x < seen.position.x or b.at.x > seen.end.x:
			continue
		if not b.alive:
			_feathers(ci, b, world.time - b.struck)
			continue
		var up := fposmod(b.phase * 2.2, 1.0) < 0.5
		_inked(ci, &"vulture_up" if up else &"vulture_down", bird_at(b), 0.55, Vector2(0.5, 0.5), 6.0, b.flee >= 0.0 and b.away.x > 0.0)
	# the jets, the cargo planes, the helicopters
	for j in world.jets:
		if not j.on or j.at.x < seen.position.x - 600.0 or j.at.x > seen.end.x + 400.0:
			continue
		var at := jet_at(j)
		match j.kind:
			&"heli":
				_inked(ci, &"heli", at + Vector2(0, -10), 0.7, Vector2(0.5, 0.5))
				var rotor := at + Vector2(-10, -58)
				var sweep := absf(sin(_clock * 40.0))
				ci.draw_line(rotor - Vector2(150 * sweep, 0), rotor + Vector2(150 * sweep, 0), Color(0.15, 0.15, 0.12, 0.6), 4.0)
			&"cargo":
				_contrail(ci, at + Vector2(240, -30), 700.0)
				_inked(ci, &"cargo", at, 0.95, Vector2(0.5, 0.5))
			_:
				_contrail(ci, at + Vector2(150, 4), 900.0)
				_inked(ci, j.kind, at, 0.72, Vector2(0.5, 0.5))
				var burn := 0.6 + 0.4 * sin(_clock * 47.0)
				ci.draw_circle(at + Vector2(168, 2), 16.0 * burn, Color(1.0, 0.7, 0.3, 0.55))
	# the villagers' sights (dotted from the weapon to him, firmer as the aim ends) and their shots
	var me := plane_at()
	for s in world.shooters:
		if s.aim <= 0.0:
			continue
		var u := 1.0 - s.aim / FlightWorld.AIM_TIME
		var m := s.muzzle()
		var to := me - m
		var n := int((to.length() - 150.0) / 64.0)
		var flow := fposmod(_clock * 3.0, 1.0)
		for k in n:
			_dot(ci, m + to.normalized() * (k + flow) * 64.0, 9.0, Color(0.95, 0.25, 0.15, 0.3 + 0.5 * u))
	for sh in world.shots:
		var at := shot_at(sh)
		if sh.stone:
			ci.draw_line(at - sh.vel * 0.05, at, Color(1, 1, 1, 0.35), 8.0)
			ci.draw_circle(at, 21.0, INK)
			ci.draw_circle(at, 16.0, Color("8f877a"))
			ci.draw_circle(at + Vector2(-4, -5), 6.0, Color("c9c1b2"))
		else:
			var tail := at - sh.vel.normalized() * minf(170.0, sh.age * 1000.0)
			ci.draw_line(tail, at, Color(1.0, 0.5, 0.12, 0.5), 24.0)
			ci.draw_line(tail.lerp(at, 0.35), at, Color(1.0, 0.92, 0.6, 0.85), 10.0)
			ci.draw_circle(at, 22.0, INK)
			ci.draw_circle(at, 17.0, Color("ff8a1e"))
			ci.draw_circle(at, 8.0, Color("fff0b8"))
	# the puffs behind (exhaust, smoke, spray, tyre smoke), gone before the HUD's left column: the small ones wisps
	# that fade, the big ones clouds of smoke, inked, swelling then shrinking away
	var clouds: Array = []
	for p: Array in _puffs:
		var u: float = p[2] / p[3]
		var c: Color = p[6]
		var clear := _hud_clear(p[0], 0.0, SMOKE_FADE)
		if float(p[5]) >= CLOUD_R:
			var r := lerpf(p[4], float(p[5]) * CLOUD_FULL, 1.0 - pow(1.0 - minf(u / 0.22, 1.0), 2.0)) \
					* (1.0 - smoothstep(0.7, 1.0, u)) * smoothstep(0.2, 0.85, clear)
			if r >= CLOUD_LEAST:
				clouds.append([p[0], r, c, float(p[7]) + float(p[2]) * 0.7])
			continue
		var a := c.a * (1.0 - u) * clear
		if a > 0.0:
			_dot(ci, p[0], lerpf(p[4], p[5], u), Color(c, a))
	_clouds(ci, clouds)
	# him
	match world.mode:
		FlightWorld.Mode.CHUTE:
			var c := world.prev_chute.lerp(world.chute, alpha)
			_piece(ci, &"chute", c, 0.62, Vector2(0.5, 0.72), sin(_clock * 2.2) * 0.1)
		_:
			_draw_plane(ci)
			_draw_sights_on(ci)
	# a crash's fireball: an inked burst of lobes, orange round yellow round a pale heart, out at once then shrinking
	# away over the smoke it leaves (the recordings' review, 2026-11-20, third pass: it was three flat see-through
	# discs, the widest 320 across, fading as they grew)
	if _boom_age < BOOM_TIME:
		var u := _boom_age / BOOM_TIME
		var k := (1.0 - pow(1.0 - minf(u / 0.22, 1.0), 3.0)) * (1.0 - smoothstep(0.5, 1.0, u))
		var big := 150.0 * k
		if big > CLOUD_LEAST:
			var fire: Array = [[_boom, big * 0.62, Color("ff7a1a"), _boom_age * 2.0]]
			var heart: Array = [[_boom, big * 0.4, Color("ffd24a"), 1.0 - _boom_age * 2.0]]
			for j in 7:
				var out := Vector2.from_angle(j * TAU / 7.0 + 0.4 + _boom_age * 0.8)
				var far := 0.62 + 0.14 * float(j % 2)
				fire.append([_boom + out * big * far, big * (0.4 - 0.08 * float(j % 3)), Color("ff7a1a"), out.angle()])
				heart.append([_boom + out * big * far * 0.5, big * 0.2, Color("ffd24a"), out.angle()])
			_clouds(ci, fire)
			_clouds(ci, heart, false)
			_dot(ci, _boom, big * 0.24, Color("fff6d8"))


func _contrail(ci: CanvasItem, from: Vector2, length: float) -> void:
	var n := 8
	for k in n:
		var u0 := float(k) / n
		var u1 := float(k + 1) / n
		ci.draw_line(from + Vector2(length * u0, 0), from + Vector2(length * u1, 0), Color(1, 1, 1, 0.5 * (1.0 - u0)), 10.0 + 14.0 * u0)


func _draw_plane(ci: CanvasItem) -> void:
	var p := plane_at()
	var th := plane_pitch()
	# its shadow on the land under it
	var g := world.ground_y(p.x)
	var alt := g - p.y
	if alt < 900.0:
		var s := 1.0 - alt / 900.0
		ci.draw_set_transform(Vector2(p.x, g + 4.0), 0.0, Vector2(1.0, 0.22))
		ci.draw_circle(Vector2.ZERO, 120.0 * (0.5 + 0.5 * s), Color(0.1, 0.05, 0.02, 0.32 * s))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var shake := Vector2.ZERO
	if world.gust != 0.0:
		shake = Vector2(0, sin(_clock * 37.0) * minf(absf(world.gust) * 0.03, 4.0))
	var gear := world.gear_down
	var name := &"gear" if gear else &"fly"
	var pivot := (GEAR_PIVOT if gear else FLY_PIVOT) / size_of(name)
	var tint := Color.WHITE
	if world.fire > 0.0:
		tint = Color(1.0, 0.86, 0.8)
	_piece(ci, name, p + shake, PLANE_K, pivot, -th, false, tint)
	var holes := (FlightWorld.HULL - world.hull) * 2  # the villagers' balls through his skin
	for k in mini(holes, HOLES.size()):
		var h := p + shake + HOLES[k].rotated(-th)
		var back := Vector2(-1.0, 0.0).rotated(-th)
		var side := back.orthogonal()
		# soot blown back along his skin
		ci.draw_colored_polygon(PackedVector2Array([h + side * 9.0, h + back * 70.0 + side * 4.0, h + back * 78.0,
				h + back * 70.0 - side * 4.0, h - side * 9.0]), Color(0.08, 0.06, 0.06, 0.55))
		# the torn skin round it
		var star := PackedVector2Array()
		for j in 10:
			star.append(h + Vector2.from_angle(j * TAU / 10.0 + k) * (15.0 if j % 2 == 0 else 8.0))
		ci.draw_colored_polygon(star, INK)
		ci.draw_circle(h, 7.5, Color("1a1210"))
		if fposmod(_clock * 7.0 + k * 1.7, 1.0) < 0.25:  # sparks
			ci.draw_circle(h + Vector2.from_angle(_clock * 13.0 + k) * 10.0, 3.5, Color(1.0, 0.8, 0.3))
	if world.fire > 0.0:
		_flames(ci, p + Vector2(110.0, -8.0).rotated(-th), 1.1)


## Someone below aiming at him: a red reticle round him, closing in and turning as the shot nears.
func _draw_sights_on(ci: CanvasItem) -> void:
	var u := -1.0
	for s in world.shooters:
		if s.aim > 0.0:
			u = maxf(u, 1.0 - s.aim / FlightWorld.AIM_TIME)
	if u < 0.0:
		return
	var c := plane_at()
	var r := lerpf(195.0, 140.0, u)  # (from 250 it reached over the HUD's plates on an iPad: round him, not round the screen)
	var turn := _clock * 2.4
	for k in 4:
		var a := turn + k * TAU / 4.0
		_arc_under(ci, c, r, a - 0.42, a + 0.42, INK, 13.0)
		_arc_under(ci, c, r, a - 0.4, a + 0.4, Color("e8452c"), 7.0)
		var d := Vector2.from_angle(a + TAU / 8.0)
		_line_under(ci, c + d * (r - 26.0), c + d * (r + 16.0), INK, 11.0)
		_line_under(ci, c + d * (r - 22.0), c + d * (r + 12.0), Color("e8452c"), 5.0)


## 0..1: how clear a point of the level is of the HUD's left column (hud_rects): 0 within `inset` units of it, 1 from
## `inset` + `fade` on
func _hud_clear(p: Vector2, inset: float, fade: float) -> float:
	var d := INF
	for r: Rect2 in hud_rects:
		d = minf(d, p.distance_to(Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))))
	return clampf((d - inset) / fade, 0.0, 1.0)


## (the polish pass, round 13: him high, the reticle's arcs ran up into the gaps between the HUD's top plates and over
## the route's) an arc of the reticle, cut where it would rise over sights_top
func _arc_under(ci: CanvasItem, c: Vector2, r: float, a0: float, a1: float, col: Color, width: float) -> void:
	var pts := PackedVector2Array()
	var prev := Vector2.ZERO
	for i in 17:
		var p := c + Vector2.from_angle(lerpf(a0, a1, i / 16.0)) * r
		var inside := p.y >= sights_top
		if i > 0 and inside != (prev.y >= sights_top):
			pts.append(prev.lerp(p, (sights_top - prev.y) / (p.y - prev.y)))
		if inside:
			pts.append(p)
		else:
			if pts.size() >= 2:
				ci.draw_polyline(pts, col, width)
			pts.clear()
		prev = p
	if pts.size() >= 2:
		ci.draw_polyline(pts, col, width)


## A tick of the reticle, cut at sights_top.
func _line_under(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, width: float) -> void:
	if a.y < sights_top and b.y < sights_top:
		return
	if a.y < sights_top:
		a = a.lerp(b, (sights_top - a.y) / (b.y - a.y))
	elif b.y < sights_top:
		b = b.lerp(a, (sights_top - b.y) / (a.y - b.y))
	ci.draw_line(a, b, col, width)


## The way in to the next runway: the glide path dotted down to its marks; with the engine out, where his glide meets
## the land (green on a runway, red off it).
func _draw_way_in(ci: CanvasItem) -> void:
	if not world.in_air():
		return
	var i := world.next_airport()
	if i < 0:
		return
	var a := world.airports[i]
	var touch := Vector2(a.x0 + 200.0, a.y - FlightWorld.WHEELS)
	var p := plane_at()
	if touch.x - p.x > 7000.0 or p.x > touch.x:
		return
	var from := maxf(p.x + 120.0, touch.x - 4600.0)
	var x := touch.x - floorf((touch.x - from) / 110.0) * 110.0
	var flow := fposmod(_clock * 220.0, 110.0)
	while x <= touch.x:
		var gx := x - flow
		if gx > p.x + 120.0:
			var gy := touch.y - (touch.x - gx) * FlightWorld.GLIDE
			var near := clampf(1.0 - (gx - p.x) / 2400.0, 0.25, 1.0)
			ci.draw_circle(Vector2(gx, gy), 7.0, Color(INK, 0.5 * near))
			ci.draw_circle(Vector2(gx, gy), 4.5, Color(0.7, 1.0, 0.7, 0.85 * near))
		x += 110.0
	if world.engine_out:
		var rx := world.reach(false)
		var ok := world.airport_at(rx) >= 0
		var c := Color(0.5, 1.0, 0.5) if ok else Color(1.0, 0.3, 0.2)
		var gy := world.ground_y(rx)
		var bob := sin(_clock * 6.0) * 6.0
		ci.draw_colored_polygon(PackedVector2Array([Vector2(rx - 26, gy - 70 + bob), Vector2(rx + 26, gy - 70 + bob), Vector2(rx, gy - 26 + bob)]), INK)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(rx - 18, gy - 65 + bob), Vector2(rx + 18, gy - 65 + bob), Vector2(rx, gy - 33 + bob)]), c)


# --- the puffs -------------------------------------------------------------------------------------------------------

func puff(at: Vector2, vel: Vector2, life: float, r0: float, r1: float, colour: Color) -> void:
	if _puffs.size() > 160:
		_puffs.pop_front()
	_puffs.append([at, vel, 0.0, life, r0, r1, colour, randf() * TAU])


func _age_puffs(delta: float) -> void:
	var keep: Array = []
	for p: Array in _puffs:
		p[2] += delta
		if p[2] < p[3]:
			p[0] += p[1] * delta
			keep.append(p)
	_puffs = keep
	if phase != &"play" or not world.in_air():
		return
	_puff_clock += delta
	var th := plane_pitch()
	var p := plane_at()
	while _puff_clock >= 0.05:
		_puff_clock -= 0.05
		var tail := p + Vector2(-60.0, 26.0).rotated(-th)
		if world.fire > 0.0:  # black smoke from the engine
			puff(p + Vector2(90.0, -10.0).rotated(-th), Vector2(-180, -40), 1.4, 18.0, 70.0, Color(0.12, 0.1, 0.1, 0.75))
		elif not world.engine_out:
			puff(p + Vector2(70.0, 30.0).rotated(-th), Vector2(-120, 10), 0.6, 6.0, 18.0, Color(0.9, 0.9, 0.92, 0.35))
		if world.hull < FlightWorld.HULL:  # holed: smoking from the holes, black and thick at the last
			var last := world.hull <= 1
			var hole: Vector2 = HOLES[int(_clock * 20.0) % ((FlightWorld.HULL - world.hull) * 2)]
			puff(p + hole.rotated(-th), Vector2(-170.0 + randf_range(-12, 12), -40.0 + randf_range(-14, 10)), 1.4 if last else 1.1,
					randf_range(12.0, 16.0), randf_range(60.0, 76.0) if last else randf_range(44.0, 56.0),
					Color(0.17, 0.15, 0.16, 0.85) if last else Color(0.37, 0.35, 0.37, 0.78))
		if world.leak:
			puff(tail + Vector2(30, -4), Vector2(-60, 30), 0.9, 4.0, 14.0, Color(0.95, 0.75, 0.9, 0.5))


## A struck vulture: its feathers burst out and drift down, shrinking away (it no longer just vanishes).
func _feathers(ci: CanvasItem, b: FlightWorld.Bird, t: float) -> void:
	if t < 0.0 or t > 1.1:
		return
	var k := clampf((1.1 - t) / 0.4, 0.0, 1.0)  # (they shrink away at the end, never a see-through ghost)
	var spread := 30.0 + 170.0 * (1.0 - exp(-4.0 * t))
	for i in 9:
		var ang := i * TAU / 9.0 + 0.3
		var c := b.at + Vector2(cos(ang), sin(ang)) * spread * (0.75 + 0.25 * float(i % 3)) + Vector2(0.0, 70.0 * t * t)
		var turn := ang + sin(t * 7.0 + i) * 0.9 + i
		var d := Vector2(cos(turn), sin(turn))
		var n := Vector2(-d.y, d.x)
		var ln := (15.0 + 3.0 * float(i % 3)) * k
		var wd := 6.0 * k
		var leaf := PackedVector2Array([c - d * ln, c - d * ln * 0.25 + n * wd, c + d * ln * 0.45 + n * wd * 0.6,
				c + d * ln, c + d * ln * 0.45 - n * wd * 0.6, c - d * ln * 0.25 - n * wd])
		var tone := Color(0.45, 0.33, 0.21) if i % 2 else Color(0.29, 0.2, 0.13)
		ci.draw_colored_polygon(leaf, tone)
		leaf.append(leaf[0])
		ci.draw_polyline(leaf, Color(0.02, 0.0, 0.0), 2.5 * k)
		ci.draw_line(c - d * ln * 1.15, c + d * ln * 0.7, Color(0.85, 0.78, 0.66), 1.5 * k)  # its quill


## A crash: the fireball, debris and smoke.
func boom(at: Vector2) -> void:
	_boom = at
	_boom_age = 0.0
	for k in 12:
		# (a bank of smoke that holds together round the wreck and rises: flung far, each cloud was a rock in the air;
		# the fire is the fireball's own, the orange clouds among them were blobs left on the land when it had gone)
		var v := Vector2.from_angle(randf() * TAU) * randf_range(20.0, 110.0) + Vector2(0.0, -50.0)
		puff(at, v, randf_range(0.8, 1.5), 24.0, 86.0, Color(0.3, 0.27, 0.27, 0.8))


## A villager fires: a flash at its weapon's tip, white powder smoke rolling out along the shot.
func muzzle(s: FlightWorld.Shooter) -> void:
	var m := s.muzzle()
	puff(m, s.dir * 120.0, 0.14, 26.0, 60.0, Color(1.0, 0.85, 0.4, 0.95))
	if s.kind == &"granny":
		return
	for k in 7:
		puff(m + s.dir * k * 12.0, s.dir * randf_range(50.0, 170.0) + Vector2(randf_range(-30, 30), -40.0), randf_range(0.9, 1.6),
				14.0, 58.0, Color(0.93, 0.91, 0.86, 0.75))


## A ball through his skin: sparks and a burst of black.
func holed(at: Vector2) -> void:
	for k in 10:
		var v := Vector2.from_angle(randf() * TAU) * randf_range(220.0, 560.0)
		puff(at, v, randf_range(0.18, 0.32), 9.0, 3.0, Color(1.0, 0.75, 0.3, 1.0) if k % 2 else Color(1.0, 0.95, 0.7, 1.0))
	for k in 4:
		# (the first of his smoke, at the trail's own pace: flung wide, they were lumps in the air beside it)
		puff(at, Vector2(randf_range(-200, -140), randf_range(-55, -25)), 0.8, 14.0, 50.0, Color(0.3, 0.28, 0.3, 0.75))


## A touchdown: tyre smoke.
func touchdown(at: Vector2, hard: bool) -> void:
	for k in (10 if hard else 6):
		puff(at + Vector2(randf_range(-20, 20), 0), Vector2(randf_range(-200, -40), randf_range(-60, -10)), 0.9, 10.0, 46.0,
				Color(0.92, 0.92, 0.9, 0.7))
