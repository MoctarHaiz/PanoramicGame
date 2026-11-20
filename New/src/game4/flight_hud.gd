class_name FlightHud
extends Control
## World 4's HUD, a cockpit's (not the other worlds'): dark instrument plates with a thin bright bezel.
## - top left: the FUEL gauge (a needle over a red reserve; a leak drips), beside it his racers left (a lost one
##   crossed out);
## - top middle: the route, airport to airport, each landed one stamped in its grade's tone, his racer on it, the
##   next airport's name;
## - top right: the score and the xN of landings in a row, the pause;
## - left, under the fuel: the RADAR scope, its beam sweeping: what is ahead of him and above or below (jets red, other
##   traffic amber, vultures, storms, the next runway green);
## - bottom middle: the radio: the tower's words typed in;
## - the annunciator, one warning at a time, the worst first: PULL UP, LIGHTNING, FIRE: DIVE, TRAFFIC: CLIMB or
##   DESCEND, GEAR STUCK: TAP (its taps), ENGINE OUT: GLIDE, LOW FUEL, FUEL LEAK;
## - on the way in, right: the PAPI's four lights and the SINK meter (how fast he sinks, in the landing grades' bands);
## - a jet coming, still off the screen: a red arrowhead on the right edge where it will come;
## - the pops: a landing's grade stamped big, its points, the marks, the xN; near misses, low passes, fire out, gear
##   down, Red Bobs.

signal pause_pressed

const BOB_TALLY := 0.6  ## (round 67) seconds between two Red Bobs taken that still add up in one "+N"
const PLATE := Color("161a22")
const BEZEL := Color("d9d2bf")
const AMBER := Color("ffb02e")
const GREEN := Color("7fe07a")
const RED := Color("ff4a36")
const CREAM := Color("fff1d6")
const INK := Color("0b0d12")
const TOP := 18.0
const PAUSE := 80.0
const FUEL_R := 44.0
const RADAR_R := 58.0
const PLANE_W := 50.0  ## his racers left, each this wide
const RADAR_RANGE := 4800.0  ## units ahead its edge shows
const TYPE_RATE := 46.0  ## letters a second
const RADIO_LIFE := 5.5  ## seconds a radio line stays
const RADIO_IN := 0.16  ## it rises in from under the screen's bottom edge
const RADIO_OUT := 0.22  ## and sinks back out under it, solid all the while (round 46)
const RADIO_WAIT := 0.5  ## a line may start this late, for a villager to walk out from under its place
const LEAVE := 0.24  ## seconds the plates take to slide off at the end
const SCORE_PUNCH := 0.3  ## (round 88) seconds a gain's punch of the score's digits takes to settle
const EDGE_GAP := 86.0  ## (round 103) px between two jets' arrows on the right edge (each 75 tall at its throb's peak)
const EDGE_SLIDE := 1600.0  ## (round 103) px/s an edge arrow slides to its place as a bunch spreads or closes (no jump)
const EDGE_PLATE := Vector2(140.0, 52.0)  ## (round 110) an edge warning's plate: its jet and arrowhead on it
const EDGE_ICON := Vector2(86.0, 36.0)  ## (round 111) the jet's picture on it: at most this wide and tall, nose left
const EDGE_ICON_RIM := 2.5  ## (round 112) px of the cream rim round that picture
const SCORE_KICK := 0.22  ## (round 88) the most it grows them by (so they stay inside the plate: tw < 200 px)

var world: FlightWorld
var view: FlightView
var stage_at := Vector2.ZERO  ## the stage's place and scale (the screen sets them: level units to the screen)
var stage_k := 1.0
var _hull_foot := 0.0  # (where the hull's plate ended when last drawn: top_foot())
var _left_rects: Array[Rect2] = []  # (the left column's gauge, plates and radar when last drawn: left_rects())
var _clock := 0.0
var _shown_score := 0.0
var _seen_score := 0  ## (the polish pass, round 88) the score when last seen: a gain punches its digits
var _score_punch := -10.0  ## ... when it last grew
var _score_kick := 0.0  ## ... how hard (a landing's hundreds harder than a Red Bob's ten)
var _radio := ""
var _radio_at := -10.0
var _radio_key := ""  ## the string key of the line shown (a fixed fault sinks its own call: hush())
var _radio_x := 0.0
var _radio_hop := -10.0  ## when the radio plate last began a hop aside: it sinks out, then rises at its new place
var _radio_to := 0.0  ## where that hop takes it
var _radio_said := -10.0  ## when the line was called (it may start a moment later: RADIO_WAIT)
var _leave_at := -1.0  ## when leave() was called (-1: playing)
var _warn_at := Vector2(-1.0, -1.0)  ## the warning plate's place on the screen, eased (y -1: none shown)
var _pops: Array = []  # [text, at (screen), age, colour, size, big]
var _bob_pop: Array = []  ## the Red Bobs' running "+N" while it shows (one of _pops), pop_bob()
var _bob_run := 0  ## ... the points it says
var _bob_punch := -10.0  ## ... when it last grew
var _tally_off := Vector2.ZERO  ## ... how far it has slid aside, clear of his pop (_tally_clear)
var _tally_eased := 0.0  ## ... the clock when that last eased
var _tally_back := -1.0  ## ... how far back over him it rides (level units; -1 a new run, -2 under his belly)
var _tally_slid := 0.0  ## ... the clock when that last slid
var _plates := StyleBoxFlat.new()
var _edge_plates: Array[StyleBoxFlat] = []  ## (round 110) an edge warning's plate: a fighter's (red rim), the cargo's (amber)
var _edge_icons := {}  ## (round 112) each jet kind's picture for its edge warning: [itself, its silhouette], small, mipmapped
var _warn_box := StyleBoxFlat.new()
var _lost_at := [-10.0, -10.0, -10.0]
var _flash := 0.0  # a bolt's white
var _edge_y := {}  ## (round 103) each off-screen jet's arrow's y on the right edge, eased (by its index in world.jets)
var _edge_eased := 0.0  ## ... the clock when that last eased


func setup(w: FlightWorld, v: FlightView) -> void:
	world = w
	view = v
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_plates.bg_color = Color(PLATE, 0.95)  # (0.88 let a red sight's arcs show through them)
	_plates.set_corner_radius_all(18)
	_plates.border_color = Color(BEZEL, 0.9)
	_plates.set_border_width_all(3)
	_plates.anti_aliasing = true
	for rim in [RED, AMBER]:
		var st := _plates.duplicate() as StyleBoxFlat
		st.border_color = rim
		st.set_border_width_all(4)
		_edge_plates.append(st)
	for kind: StringName in [&"fighter", &"delta", &"cargo"]:
		_edge_icons[kind] = _edge_icon(kind)
	_warn_box.set_corner_radius_all(14)
	_warn_box.set_border_width_all(4)
	_warn_box.border_color = INK
	_warn_box.anti_aliasing = true
	w.radio.connect(_on_radio)
	# (the polish pass, round 68: "Gear stuck! Tap, tap, tap..." still typed itself out and stayed 5 s after his taps
	# had shaken the gear down, "GEAR DOWN +30" under it: a fixed fault's call now sinks out at once)
	w.gear_freed.connect(func(_p: int) -> void: hush("W4_RADIO_GEAR"))
	w.fire_out.connect(func(_p: int) -> void: hush("W4_RADIO_FIRE"))
	w.crashed.connect(func(_at: Vector2, _why: StringName) -> void:
		var k := clampi(world.planes, 0, 2)
		_lost_at[k] = _clock)


func _safe_rect() -> Rect2:
	var r := get_rect()
	var i := Device.insets()
	return Rect2(r.position.x + i.x + 16.0, r.position.y + i.y, r.size.x - i.x - i.z - 32.0, r.size.y - i.y - i.w)


func pause_hit(pos: Vector2) -> bool:
	return _pause_rect().grow(16.0).has_point(pos)


func _pause_rect() -> Rect2:
	var safe := _safe_rect()
	return Rect2(Vector2(safe.end.x - PAUSE, safe.position.y + TOP - 4.0), Vector2(PAUSE, PAUSE))


## The bottom of the top plates (the start card begins under it).
func band_bottom() -> float:
	return _pause_rect().end.y


## The run is over: the top plates slide up off the screen, the radar off its left edge, the radio line sinks out,
## all solid (the polish pass, round 47: it all faded out over 0.25 s, see-through over the logbook's opening).
func leave() -> void:
	if _leave_at < 0.0:
		_leave_at = _clock
		_radio_at = minf(_radio_at, _clock - (RADIO_LIFE - RADIO_OUT))


func to_screen(p: Vector2) -> Vector2:
	return stage_at + p * stage_k


## The radio line sinks out now (solid, as its end), if it is still the call `key`.
func hush(key: String) -> void:
	if _radio_key == key:
		_radio_at = minf(_radio_at, _clock - (RADIO_LIFE - RADIO_OUT))


func _on_radio(key: String, args: Array) -> void:
	_radio_key = key
	var words := tr(key)
	var names: Array = []
	for a: Variant in args:
		names.append(tr(str(a)))
	_radio = words.format(names)
	_radio_at = _clock
	_radio_said = _clock
	Audio.play_sfx(&"tick", 1.6, 0.5)


## A pop over the play: text at a level point (or the screen's middle when big).
func pop(text: String, at: Vector2, colour: Color, size := 40, big := false) -> void:
	_pops.append([text, to_screen(at) if not big else Vector2.ZERO, 0.0, colour, size, big])


## A Red Bob's "+10": bobs taken one after another add up in one pop, "+20", "+30" ..., stamped again over the last one
## taken, punched and a little bigger as it grows (the polish pass, round 67: each its own "+10" born where he was,
## they stacked on his nose, a clump of "+10+10+10" no one reads); a gap of BOB_TALLY s starts a new one.
func pop_bob(at: Vector2, pay: int, colour: Color) -> void:
	var going: bool = not _bob_pop.is_empty() and _bob_pop[2] < BOB_TALLY \
			and _pops.any(func(p: Array) -> bool: return is_same(p, _bob_pop))
	_bob_run = _bob_run + pay if going else pay
	if not going:
		_bob_pop = ["", Vector2.ZERO, 0.0, colour, TALLY_FS, false]
		_pops.append(_bob_pop)
		_tally_off = Vector2.ZERO
		_tally_back = -1.0
	var n: int = _bob_run / maxi(pay, 1)
	_bob_pop[0] = "+%d" % _bob_run
	_bob_pop[1] = to_screen(at)
	_bob_pop[2] = 0.0
	_bob_pop[4] = TALLY_FS + 2 * mini(n - 1, 6)
	_bob_punch = _clock


## A pop of his (a near miss, a fire put out): over him, or under him when over him it would rise into the top plates
## and be cut short under them (the polish pass, round 8: "FRÔLÉ +40" rose over the route's plate)
func pop_him(text: String, colour: Color, size := 40) -> void:
	var s := to_screen(view.plane_at() + Vector2(0, -120))
	var under := s.y - size * 0.7 - 60.0 * 0.75 < _plates_end(_safe_rect()) + 24.0
	if under:  # (just under his belly, sinking slowly away from him)
		s = to_screen(view.plane_at()) + Vector2(0, 62.0 * stage_k + 8.0 + size * 0.7)
	# one of his at a time (a dodge and a gear freed the same moment read "TRESQUIVÉ", and stacked they crowd the
	# warning): the last one says it, the one before shrinks away at once (POP_OUT)
	for p: Array in _pops:
		if p.size() > 6:
			p[2] = maxf(p[2], 1.1 - POP_OUT)
	_pops.append([text, s, 0.0, colour, size, false, true, -0.5 if under else 1.0])


## Where a small pop is now: rising (or, his under him, sinking) from where it was born.
func _pop_at(p: Array) -> Vector2:
	var rise: float = p[7] if p.size() > 7 else (-0.5 if is_same(p, _bob_pop) and _tally_back < -1.5 else 1.0)
	return p[1] + Vector2(0, -60.0 * p[2] * rise)


## His plane's outline on the screen: its drawing's ink (FlightView's "fly" art, in level units about where he is, x
## ahead, y down) turned with his pitch; the wheels hang lower with the gear down.
func _him_shape() -> PackedVector2Array:
	var p := view.plane_at()
	var turn := -view.plane_pitch()
	var drop := 30.0 if world.gear_down else 0.0
	var out := PackedVector2Array()
	for k in HIM_SHAPE.size():
		var v: Vector2 = HIM_SHAPE[k]
		if k >= HIM_TOP:
			v.y += drop
		out.append(to_screen(p + v.rotated(turn)))
	return out


## How far his outline reaches down a strip of the screen (x from lo to hi): its least and greatest y there.
func _him_in(shape: PackedVector2Array, lo: float, hi: float) -> Vector2:
	var strip := PackedVector2Array([Vector2(lo, -9999.0), Vector2(hi, -9999.0), Vector2(hi, 9999.0), Vector2(lo, 9999.0)])
	var span := Vector2(INF, -INF)
	for part: PackedVector2Array in Geometry2D.intersect_polygons(shape, strip):
		for q in part:
			span = Vector2(minf(span.x, q.y), maxf(span.y, q.y))
	return span


## Where the Red Bobs' "+N" shows: over him (the polish pass, round 87: born on the Red Bob he had just taken, at his
## nose, it sat over his propeller and cowling, "+50" across them, in every run of bobs; pushed off his nose to the
## side it needed the least move to, it went ahead of him or under his nose, onto the row of bobs still to take: a
## judge marked that down more). It rides over him, its foot TALLY_LIFT over his drawing, rising off once the run is
## over: over his head, or as far back over his body as the top plates need (climbing, his tail is lower), sliding
## there and back; only when a run starts with no room over him at all, under his belly's middle, sinking. Never
## ahead of him: the bobs still to take are there.
func _tally_place(fs: float, k: float, safe: Rect2) -> Vector2:
	var shape := _him_shape()
	var turn := -view.plane_pitch()
	var w := TALLY_HALF * k
	var up := fs * 0.65 * k
	var ceiling := _plates_end(safe) + POP_ROOM
	var step := (_clock - _tally_slid) * TALLY_SLIP
	_tally_slid = _clock
	var want := -1.0  # (how far back the first place over him with room for it is: -1 none)
	var b := 0.0
	while b <= TALLY_BACK:
		var x := to_screen(view.plane_at() + Vector2(-b, 0.0).rotated(turn)).x
		if _him_in(shape, x - w, x + w).x - TALLY_LIFT - fs >= ceiling:
			want = b
			break
		b += 6.0
	if _tally_back < 0.0 and _tally_back > -2.0:  # (a new run)
		_tally_back = want if want >= 0.0 else -2.0
	if _tally_back >= 0.0:
		_tally_back = move_toward(_tally_back, want if want >= 0.0 else TALLY_BACK, step)
		var x := to_screen(view.plane_at() + Vector2(-_tally_back, 0.0).rotated(turn)).x
		var over := _him_in(shape, x - w, x + w).x - TALLY_LIFT - fs * 0.35 * k
		return Vector2(x, maxf(over - 60.0 * _bob_pop[2], ceiling + up))
	var cx := to_screen(view.plane_at()).x
	return Vector2(cx, _him_in(shape, cx - w, cx + w).y + TALLY_LIFT + up + 30.0 * _bob_pop[2])


## The foot of the top plates (the route's: the deepest across the middle).
func _plates_end(safe: Rect2) -> float:
	return safe.position.y + TOP + 74.0


## The left column's gauge, plates and radar (screen rects): what he left behind fades before it slides under them
## (FlightView.hud_rects)
func left_rects() -> Array[Rect2]:
	return _left_rects


## The foot of all the top plates, his hull's under the racers too when it shows (screen y): the reticle round him
## stays under it (FlightView.sights_top)
func top_foot() -> float:
	var foot := _plates_end(_safe_rect())
	if world and world.hull < FlightWorld.HULL and world.in_air():
		foot = maxf(foot, _hull_foot)
	return foot


## A landing's grade: stamped big in the middle.
func stamp(grade: StringName, points: int, marks: bool) -> void:
	var tone: Color = FlightView.GRADE_TONES.get(grade, CREAM)
	_pops.append([tr("W4_" + String(grade).to_upper()), Vector2.ZERO, 0.0, tone, 92, true])
	# (the recording review of 2026-11-20: a belly landing pays nothing, and "+0" under its name read as a counter
	# gone wrong: a landing that pays nothing is stamped with its name alone)
	if points > 0:
		var line := "+%d" % points
		if world.mult > 1 and grade in [&"butter", &"smooth"]:
			line += "   x%d" % world.mult
		_pops.append([line, Vector2(0, 86), 0.0, CREAM, 52, true])
	if marks:
		_pops.append([tr("W4_MARKS").format([FlightWorld.MARKS_PAY]), Vector2(0, 150), 0.0, Color("ffe9a0"), 34, true])


func flash() -> void:
	_flash = 1.0


func _process(delta: float) -> void:
	_clock += delta
	_flash = maxf(0.0, _flash - delta * 4.0)
	_shown_score = move_toward(_shown_score, float(world.score), maxf(60.0, absf(world.score - _shown_score) * 6.0) * delta)
	if world.score > _seen_score:
		_score_punch = _clock
		_score_kick = clampf(0.15 + (world.score - _seen_score) / 2500.0, 0.15, SCORE_KICK)
	_seen_score = world.score
	var keep: Array = []
	for p: Array in _pops:
		p[2] += delta
		if p[2] < (2.0 if p[5] else 1.1):
			keep.append(p)
	_pops = keep
	queue_redraw()


func _draw() -> void:
	if not world:
		return
	var safe := _safe_rect()
	var v := get_rect().size
	if _flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, v), Color(1, 1, 1, 0.45 * _flash))
	_left_rects.clear()
	var out := 0.0  # (leaving: 0 to 1, eased in)
	if _leave_at >= 0.0:
		out = pow(clampf((_clock - _leave_at) / LEAVE, 0.0, 1.0), 2.0)
		if out >= 1.0 and _clock - _radio_at > RADIO_LIFE:
			return
	draw_set_transform(Vector2(0.0, -out * (TOP + FUEL_R * 2.0 + 40.0)), 0.0, Vector2.ONE)
	_draw_fuel(Vector2(safe.position.x + FUEL_R + 12.0, safe.position.y + TOP + FUEL_R + 6.0))
	_draw_planes(Vector2(safe.position.x + FUEL_R * 2.0 + 40.0, safe.position.y + TOP + 6.0))
	_draw_route(safe)
	_draw_score(safe)
	draw_set_transform(Vector2(-out * (safe.position.x + FUEL_R * 2.0 + 60.0), 0.0), 0.0, Vector2.ONE)
	# (the recordings' fourth pass: wider than the gauge over it, on a tablet its bezel touched the screen's left edge)
	_draw_radar(Vector2(maxf(safe.position.x + FUEL_R + 12.0, RADAR_R + 21.0), safe.position.y + TOP + FUEL_R * 2.0 + RADAR_R + 52.0))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_radio(safe)
	if _leave_at >= 0.0:
		return  # (the rest, called out in flight, is gone at once)
	_draw_traffic_edge(safe)
	_draw_landing(safe)
	_draw_pops(safe)
	_draw_warning(safe)  # (over the pops: a pop never garbles it)


# --- the instruments -------------------------------------------------------------------------------------------------

func _draw_fuel(c: Vector2) -> void:
	var r := FUEL_R
	_left_rects.append(Rect2(c - Vector2.ONE * (r + 6.0), Vector2.ONE * (r + 6.0) * 2.0))
	draw_circle(c, r + 6.0, Color(BEZEL, 0.95))
	draw_circle(c, r + 2.0, PLATE)
	# the scale: from E (lower left) round the top to F (lower right)
	var a0 := deg_to_rad(150.0)
	var a1 := deg_to_rad(390.0)
	draw_arc(c, r - 8.0, a0, a0 + (a1 - a0) * 0.2, 16, RED, 5.0)
	for k in 9:
		var a := lerpf(a0, a1, k / 8.0)
		var d := Vector2.from_angle(a)
		draw_line(c + d * (r - 13.0), c + d * (r - 3.0), CREAM if k % 2 == 0 else Color(CREAM, 0.5), 3.0 if k % 2 == 0 else 2.0)
	var f: Font = Ui.font_strong
	draw_string(f, c + Vector2.from_angle(a0) * (r - 24.0) + Vector2(-6, 7), "E", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, RED)
	draw_string(f, c + Vector2.from_angle(a1) * (r - 24.0) + Vector2(-4, 7), "F", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, CREAM)
	var low := world.fuel < 22.0 and not world.engine_out
	var blink := low and fposmod(_clock, 0.5) < 0.25
	var label := tr("W4_FUEL")
	var lw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	draw_string(f, c + Vector2(-lw * 0.5, r * 0.8), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, RED if blink else Color(CREAM, 0.8))
	var a := lerpf(a0, a1, clampf(world.fuel / 100.0, 0.0, 1.0))
	var d := Vector2.from_angle(a)
	draw_line(c - d * 8.0, c + d * (r - 10.0), INK, 7.0)
	draw_line(c - d * 6.0, c + d * (r - 12.0), AMBER, 4.0)
	draw_circle(c, 6.5, BEZEL)
	if world.leak:  # drops falling from the gauge
		for k in 3:
			var u := fposmod(_clock * 1.4 + k / 3.0, 1.0)
			var p := c + Vector2(r * 0.55 + k * 9.0, r + 6.0 + u * 40.0)
			draw_circle(p, 5.0, Color(1.0, 0.6, 0.8, 1.0 - u))


## His racers left, each this wide: smaller on a narrow screen (an iPad), the route's plate clear of them.
func _plane_w() -> float:
	return PLANE_W if get_rect().size.x >= 1000.0 else 38.0


func _draw_planes(at: Vector2) -> void:
	var size := view.size_of(&"fly")
	var pw0 := _plane_w()
	var k := pw0 / size.x
	var box := Rect2(at - Vector2(10, 4), Vector2(3 * (pw0 + 8.0) + 12.0, 44.0))
	draw_style_box(_plates, box)
	_left_rects.append(box)
	for i in 3:
		var p := at + Vector2(i * (pw0 + 8.0) + 2.0, 6.0 + (PLANE_W - pw0) * 0.25)
		var alive := i < world.planes
		var r: Array = view._reg[&"fly"]
		var lost := _clock - float(_lost_at[i])
		var tint := Color.WHITE if alive else Color(0.45, 0.45, 0.5, 0.7)
		if not alive and lost < 0.6:
			tint = Color(1.0, 0.4, 0.3)
		draw_texture_rect_region(view._tex[r[0]], Rect2(p, size * k), r[1], tint)
		if not alive:
			var m := p + size * k * 0.5
			draw_line(m + Vector2(-15, -12), m + Vector2(15, 12), INK, 8.0)
			draw_line(m + Vector2(15, -12), m + Vector2(-15, 12), INK, 8.0)
			draw_line(m + Vector2(-15, -12), m + Vector2(15, 12), RED, 4.5)
			draw_line(m + Vector2(15, -12), m + Vector2(-15, 12), RED, 4.5)
	# holed by the villagers: under them his hull, a bar of HULL pieces (the last one blinks red)
	if world.hull < FlightWorld.HULL and world.in_air():
		var f: Font = Ui.font_strong
		var lw := f.get_string_size(tr("W4_HULL"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 18.0
		# (its pieces never squeezed by a long word, CARLINGUE, beside small racers on an iPad: there the word goes over
		# the pieces, the plate as wide as the racers' (the polish pass: wider, it ran under the route's plate)
		var stacked := lw + FlightWorld.HULL * 34.0 + 10.0 > box.size.x
		var hb := Rect2(box.position + Vector2(0, box.size.y + 6.0), Vector2(box.size.x, 50.0 if stacked else 30.0))
		draw_style_box(_plates, hb)
		_hull_foot = hb.end.y
		_left_rects.append(hb)
		draw_string(f, hb.position + Vector2(10, 21), tr("W4_HULL"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(CREAM, 0.85))
		var cells_x := 10.0 if stacked else lw
		var cells_y := 28.0 if stacked else 8.0
		var pw := (hb.size.x - cells_x - 10.0 + (5.0 if stacked else 0.0)) / FlightWorld.HULL
		for i in FlightWorld.HULL:
			var cell := Rect2(hb.position + Vector2(cells_x + i * pw, cells_y), Vector2(pw - 5.0, 14.0))
			var on := i < world.hull
			var col := (RED if world.hull <= 1 else AMBER) if on else Color(CREAM, 0.15)
			if on and world.hull <= 1 and fposmod(_clock, 0.4) < 0.2:
				col = CREAM
			draw_rect(cell, col)


func _draw_route(safe: Rect2) -> void:
	var v := get_rect().size
	# between his racers left and the xN pill left of the score
	var left := safe.position.x + FUEL_R * 2.0 + 40.0 + 3 * (_plane_w() + 8.0) + 26.0
	var right := _pause_rect().position.x - 22.0 - 150.0 - 92.0
	var w := clampf(right - left - 60.0, 160.0, 520.0)
	var x0 := (left + right) * 0.5 - w * 0.5
	var y := safe.position.y + TOP + 22.0
	draw_style_box(_plates, Rect2(x0 - 30.0, y - 22.0, w + 60.0, 70.0))
	var a0 := world.airports[0].x1
	var span := world.home().x0 - a0
	draw_line(Vector2(x0, y), Vector2(x0 + w, y), Color(CREAM, 0.35), 4.0)
	var at := clampf((view.plane_at().x - a0) / span, 0.0, 1.0)
	draw_line(Vector2(x0, y), Vector2(x0 + w * at, y), AMBER, 4.0)
	var nxt := world.next_airport()
	for i in world.airports.size():
		var a := world.airports[i]
		var u := clampf(((a.x0 + a.x1) * 0.5 - a0) / span, 0.0, 1.0) if i > 0 else 0.0
		if i == world.airports.size() - 1:
			u = 1.0
		var p := Vector2(x0 + w * u, y)
		var tone := Color(CREAM, 0.5)
		if a.grade != &"":
			tone = FlightView.GRADE_TONES.get(a.grade, CREAM)
		elif i == 0:
			tone = CREAM
		draw_circle(p, 10.0, INK)
		draw_circle(p, 7.5, tone)
		if i == nxt:
			draw_arc(p, 14.0 + 2.0 * sin(_clock * 6.0), 0.0, TAU, 20, GREEN, 3.0)
	# his racer on it
	var pr: Array = view._reg[&"fly"]
	var ps := view.size_of(&"fly") * (48.0 / view.size_of(&"fly").x)
	draw_texture_rect_region(view._tex[pr[0]], Rect2(Vector2(x0 + w * at, y) - Vector2(ps.x * 0.5, ps.y * 0.62), ps), pr[1])
	if nxt >= 0:
		var f: Font = Ui.font_strong
		var name := tr(world.airports[nxt].name).to_upper()
		var dist := maxi(0, int((world.airports[nxt].x0 - view.plane_at().x) / 100.0))
		var line := "%s  ·  %d" % [name, dist] if dist > 0 else name
		# (the recordings' review, third pass: on an iPad the plate is narrow, and "LARBAÂ NATH IRATHEN · 103" ran out
		# of both its ends: a size or two smaller there, to fit inside its rim)
		var ls := 18
		while ls > 12 and f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, ls).x > w + 60.0 - 28.0:
			ls -= 1
		var lw := f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, ls).x
		# (low enough under the next stop's ring that it never strikes an accent through: DRAÂ)
		draw_string(f, Vector2(x0 + w * 0.5 - lw * 0.5, y + 39.0 - (18 - ls) * 0.4), line, HORIZONTAL_ALIGNMENT_LEFT, -1, ls, Color(GREEN, 0.95))


func _draw_score(safe: Rect2) -> void:
	var pr := _pause_rect()
	draw_style_box(_plates, pr)
	var c := pr.get_center()
	draw_rect(Rect2(c + Vector2(-15, -18), Vector2(10, 36)), CREAM)
	draw_rect(Rect2(c + Vector2(5, -18), Vector2(10, 36)), CREAM)
	var f: Font = Ui.font_slant
	var text := str(int(round(_shown_score)))
	var fs := 46
	var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var box := Rect2(pr.position.x - 22.0 - maxf(150.0, tw + 44.0), pr.position.y, maxf(150.0, tw + 44.0), PAUSE)
	draw_style_box(_plates, box)
	# (the polish pass, round 88: it counted up and nothing else, "the score doesn't react" to a run of Red Bobs) a gain
	# punches its digits about their middle, harder for more, and lights them toward cream as it lands: inside the
	# plate at SCORE_KICK
	var u := maxf(0.0, 1.0 - (_clock - _score_punch) / SCORE_PUNCH)
	var k := 1.0 + _score_kick * u * u
	var mid := Vector2(box.end.x - 22.0 - tw * 0.5, box.position.y + 42.0)
	draw_set_transform(mid, 0.0, Vector2(k, k))
	draw_string(f, Vector2(-tw * 0.5, 16.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, AMBER.lerp(CREAM, 0.7 * u))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if world.mult > 1:
		var m := "x%d" % world.mult
		var mw := f.get_string_size(m, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
		var mb := Rect2(box.position.x - mw - 34.0, box.position.y + 14.0, mw + 22.0, 52.0)
		var st := _warn_box.duplicate() as StyleBoxFlat
		st.bg_color = GREEN
		st.set_border_width_all(3)
		draw_style_box(st, mb)
		draw_string(f, Vector2(mb.position.x + 11.0, mb.position.y + 41.0), m, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, INK)


func _draw_radar(c: Vector2) -> void:
	var r := RADAR_R
	_left_rects.append(Rect2(c - Vector2.ONE * (r + 7.0), Vector2(r + 7.0, r + 7.0) * 2.0 + Vector2(0, 26.0)))  # (its tag under it)
	draw_circle(c, r + 7.0, Color(BEZEL, 0.95))
	draw_circle(c, r + 3.0, Color("0c1a12"))
	for k in [0.33, 0.66, 1.0]:
		draw_arc(c, r * k, 0.0, TAU, 40, Color(0.4, 0.95, 0.5, 0.25), 2.0)
	draw_line(c - Vector2(r, 0), c + Vector2(r, 0), Color(0.4, 0.95, 0.5, 0.2), 2.0)
	draw_line(c - Vector2(0, r), c + Vector2(0, r), Color(0.4, 0.95, 0.5, 0.2), 2.0)
	# the beam: a fading wedge sweeping round
	var sweep := fposmod(_clock * 2.2, TAU)
	for k in 10:
		var a := sweep - k * 0.06
		draw_colored_polygon(PackedVector2Array([c, c + Vector2.from_angle(a) * r, c + Vector2.from_angle(a - 0.07) * r]),
				Color(0.4, 1.0, 0.5, 0.22 * (1.0 - k / 10.0)))
	var me := view.plane_at()
	var scale := r / RADAR_RANGE
	var blip := func(p: Vector2, col: Color, size: float) -> void:
		var d := (p - me) * scale
		d.x -= r * 0.35  # (he sits left of the middle: it looks ahead)
		if d.length() > r - size:
			return
		var age := fposmod(sweep - (d.angle()), TAU)
		var glow := 0.45 + 0.55 * clampf(1.0 - age / TAU * 1.6, 0.0, 1.0)
		draw_circle(c + d, size, Color(col, glow))
	var nxt := world.next_airport()
	if nxt >= 0:
		var a := world.airports[nxt]
		var d := (Vector2(a.x0, a.y) - me) * scale - Vector2(r * 0.35, 0)
		if d.length() < r:
			draw_rect(Rect2(c + d - Vector2(4, 4), Vector2(maxf(8.0, (a.x1 - a.x0) * scale), 8.0)), GREEN)
	for s in world.storms:
		blip.call(s.at, Color(0.5, 0.7, 1.0), 10.0)
	for b in world.birds:
		if b.alive and b.flee < 0.0:
			blip.call(b.at, Color(0.9, 0.75, 0.5), 2.5)
	for j in world.jets:
		if j.on and not j.done:
			var col := RED if j.kind in [&"fighter", &"delta"] else AMBER
			blip.call(j.at, col, 5.5)
	for s in world.shooters:  # the villagers below: red, blinking while one aims
		if s.aim <= 0.0 or fposmod(_clock, 0.3) < 0.18:
			blip.call(s.at, RED, 4.0)
	# him: a little white racer
	var mc := c - Vector2(r * 0.35, 0)
	draw_colored_polygon(PackedVector2Array([mc + Vector2(9, 0), mc + Vector2(-7, -5.5), mc + Vector2(-7, 5.5)]), CREAM)
	var f: Font = Ui.font_strong
	var lw := f.get_string_size(tr("W4_RADAR"), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var tag := Rect2(c + Vector2(-lw * 0.5 - 10.0, r + 9.0), Vector2(lw + 20.0, 24.0))
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(PLATE, 0.92)
	plate.set_corner_radius_all(12)
	plate.border_color = Color(BEZEL, 0.9)
	plate.set_border_width_all(2)
	draw_style_box(plate, tag)
	draw_string(f, Vector2(c.x - lw * 0.5, tag.position.y + 18.0), tr("W4_RADAR"), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, GREEN)


func _draw_radio(safe: Rect2) -> void:
	var age := _clock - _radio_at
	if _radio == "" or age > RADIO_LIFE:
		return
	var v := get_rect().size
	# (the polish pass, round 46: its words came in a letter at a time in a plate already as long as the whole line,
	# "Radar: traff" and an empty plate, and it faded out over 0.4 s, a see-through ghost over the hills: now its words
	# come whole, a word at a time, its plate growing with them, and it rises in from under the screen's edge and
	# sinks back out, solid)
	var shown := _radio
	var n := int(age * TYPE_RATE)
	if n < _radio.length():  # (the word the typing has reached, whole)
		var cut := _radio.find(" ", maxi(n, 1))
		if cut > 0:
			shown = _radio.substr(0, cut)
	var f: Font = Ui.font_body
	var fs := 24
	var tw := f.get_string_size(_radio, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var box := Rect2(v.x * 0.5 - (tw + 90.0) * 0.5, safe.end.y - 66.0, tw + 90.0, 50.0)
	# never over the villagers below: where it stands, else the middle, else the bottom's left or right end, the first
	# clear of them all, with room on its right for the next one walking in (the polish pass, round 70: the first
	# villager in reach alone chose its end, and once it walked past the middle the plate slid the whole bottom across
	# to the other end, over its skirt and its musket: now it sinks out where it stands and rises at its new place)
	# (the recording review of 2026-11-20: "Hit! Two more and" sank out half typed and rose at the other end, a
	# villager a step from the place it had just chosen: the villagers only pass leftwards as he flies on, so a new
	# place is the first that stays clear for the rest of the line, one a villager has already passed; else the one
	# clear the longest)
	# (the second look: the place clear the longest was clear for a third of a second, and the plate hopped all the
	# same: a place counts from the moment the plate has risen there, one a villager is about to walk out of, and the
	# line waits up to half a second under the edge for such a place rather than start where it cannot stay)
	var speed := maxf(world.vel.x * stage_k, 1.0)
	var hop := _clock - _radio_hop
	if age < 0.05:
		var rest := RADIO_LIFE - age
		var place := _radio_place(box, safe, speed, RADIO_IN, box.position.x)
		var waited := _clock - _radio_said
		if place.y < rest and waited < RADIO_WAIT \
				and _radio_place(box, safe, speed, RADIO_IN + RADIO_WAIT - waited, box.position.x).y >= rest:
			_radio_at = _clock
			return
		_radio_x = place.x
		_radio_hop = -10.0
		hop = 10.0
	elif hop > RADIO_OUT + RADIO_IN and _radio_clear_for(_radio_x, box.size.x, speed, maxf(RADIO_IN - age, 0.0)) <= 0.0:
		var to := _radio_place(box, safe, speed, RADIO_OUT + RADIO_IN, _radio_x).x
		if absf(to - _radio_x) > 1.0:
			_radio_to = to
			_radio_hop = _clock
			hop = 0.0
	if hop >= RADIO_OUT and hop < RADIO_OUT + RADIO_IN:
		_radio_x = _radio_to
	box.position.x = _radio_x
	# (its plate just fits the words shown, a word longer with each: round 47, growing it to the next word showed an
	# empty tail, read as a bug)
	box.size.x = minf(f.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 90.0, box.size.x)
	var rise := 1.0 - clampf(age / RADIO_IN, 0.0, 1.0)
	var sink := clampf((age - (RADIO_LIFE - RADIO_OUT)) / RADIO_OUT, 0.0, 1.0)
	var off := 0.0  # (the hop aside: out, then in)
	if hop < RADIO_OUT:
		off = hop / RADIO_OUT
	elif hop < RADIO_OUT + RADIO_IN:
		off = 1.0 - (hop - RADIO_OUT) / RADIO_IN
	var down := maxf(maxf(rise * rise, sink * sink), off * off) * (v.y - box.position.y + 8.0)
	draw_set_transform(Vector2(0.0, down), 0.0, Vector2.ONE)
	var st := _plates.duplicate() as StyleBoxFlat
	st.bg_color = Color(PLATE, 0.9)
	st.border_color = Color(GREEN, 0.8)
	draw_style_box(st, box)
	# a little tower mast, its light blinking
	var m := box.position + Vector2(30.0, 37.0)
	draw_line(m, m + Vector2(0, -26), CREAM, 4.0)
	draw_line(m + Vector2(-9, 0), m + Vector2(0, -26), CREAM, 3.0)
	draw_line(m + Vector2(9, 0), m + Vector2(0, -26), CREAM, 3.0)
	if fposmod(_clock, 0.6) < 0.3:
		draw_circle(m + Vector2(0, -28), 4.5, RED)
	draw_string(f, Vector2(box.position.x + 56.0, box.position.y + 34.0), shown, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, CREAM)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A place for the radio's plate and the seconds it stays clear of the villagers there (x, seconds), counted from
## `lead` seconds on, when the plate has risen: the middle, else the bottom's left or right end, the first that stays
## clear for the rest of the line; else the one clear the longest (`stay` when none is clear at all).
func _radio_place(box: Rect2, safe: Rect2, speed: float, lead: float, stay: float) -> Vector2:
	var rest := RADIO_LIFE - (_clock - _radio_at)
	var place := Vector2(stay, 0.0)
	for x0: float in [box.position.x, safe.position.x + 12.0, safe.end.x - 12.0 - box.size.x]:
		var t := _radio_clear_for(x0, box.size.x, speed, lead)
		if t > place.y:
			place = Vector2(x0, t)
		if t >= rest:
			break
	return place


## Seconds until a villager below stands under the radio's plate, `w` wide at `x0` (0: one does; INF: none will, those
## on the screen already past it), the ground passing at `speed` px a second, all counted from `from` seconds on.
func _radio_clear_for(x0: float, w: float, speed: float, from := 0.0) -> float:
	var t := INF
	for s in world.shooters:
		var sx := to_screen(s.at).x - speed * from
		if sx <= x0 - 70.0:
			continue
		if sx < x0 + w + 200.0:
			return 0.0
		t = minf(t, (sx - (x0 + w + 200.0)) / speed)
	return t


## A jet on its way, still off the screen ahead: on the right edge, at its height, a plate of the HUD with its "!" and
## an arrowhead, in red (a fighter) or amber (the cargo).
func _draw_traffic_edge(safe: Rect2) -> void:
	var v := get_rect().size
	var marks := []  # [its y on the edge, its kind, its index]
	for i in world.jets.size():
		var j := world.jets[i]
		if not j.on or j.done or not j.kind in [&"fighter", &"delta", &"cargo"]:
			continue
		var s := to_screen(j.at)
		if s.x < v.x - 40.0:
			continue
		marks.append([clampf(s.y, safe.position.y + 120.0, safe.end.y - 120.0), j.kind, i])
	var dt := clampf(_clock - _edge_eased, 0.0, 0.1)
	_edge_eased = _clock
	if marks.is_empty():
		_edge_y = {}
		return
	var ys := []
	marks.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for m: Array in marks:
		ys.append(m[0])
	ys = _spread(ys, safe.position.y + 120.0, safe.end.y - 120.0)
	var eased := {}
	for n in marks.size():
		var id: int = marks[n][2]
		eased[id] = move_toward(_edge_y[id], ys[n], EDGE_SLIDE * dt) if _edge_y.has(id) else float(ys[n])
	_edge_y = eased
	for n in marks.size():
		var y: float = _edge_y[marks[n][2]]
		var cargo: bool = marks[n][1] == &"cargo"
		var colour := AMBER if cargo else RED
		var x := safe.end.x - 30.0
		# (the polish pass, round 110: an inked red arrowhead and "!" laid bare on the landscape, "The red arrowheads
		# and "!" marks sit on red village roofs and look a lot like the red smiley fighter gems nearby", and "Each
		# warning is also stuck at the very edge, separate from the "!"": now the two on one plate of the HUD, as
		# its other plates, its rim in the warning's colour; the arrowhead still throbs on it)
		var plate := Rect2(x + 30.0 - EDGE_PLATE.x, y - EDGE_PLATE.y / 2.0, EDGE_PLATE.x, EDGE_PLATE.y)
		draw_style_box(_edge_plates[int(cargo)], plate)
		var throb := 1.0 + 0.12 * sin(_clock * 14.0)
		var pts := PackedVector2Array([Vector2(x + 16, y), Vector2(x - 8, y - 17), Vector2(x - 8, y + 17)])
		var arrow := PackedVector2Array()
		for p in pts:
			arrow.append(Vector2(x, y) + (p - Vector2(x, y)) * throb)
		draw_colored_polygon(arrow, colour)
		# (the polish pass, round 111: a "!" on each plate, "Amber versus red is the only cue for cargo plane versus
		# fighter", "with no jet icon, so a colour-blind player can't tell them apart", and "The plates are chunky": now
		# the jet's own picture there, its nose to the left as it flies, on a slimmer plate with a smaller arrowhead)
		var r: Array = view._reg[marks[n][1]]
		var region: Rect2 = r[1]
		var k := minf(EDGE_ICON.x / region.size.x, EDGE_ICON.y / region.size.y)
		var mid := Vector2((plate.position.x + 8.0 + x - 14.0) / 2.0, y)
		var icon := Rect2(mid - region.size * k / 2.0, region.size * k)
		# (round 112: "The silhouette chips are small and low-contrast. The grey jets sit on a dark chip, and in the
		# full-screen views the shapes shrink to near-blobs": the sheet's 460 px jet drawn at 86 px with no mipmaps
		# broke into jagged pixels; now its own small picture, smoothly shrunk, in a cream rim as a sticker's)
		var pics: Array = _edge_icons[marks[n][1]]
		for d in FlightView.INK_RING:
			draw_texture_rect(pics[1], Rect2(icon.position + d * EDGE_ICON_RIM, icon.size), false, CREAM)
		draw_texture_rect(pics[0], icon, false)



## A jet's picture for its edge warning, shrunk smoothly to twice its size there (mipmapped, the sheet is not), and
## its silhouette, all white (round 112).
func _edge_icon(kind: StringName) -> Array:
	var r: Array = view._reg[kind]
	var region: Rect2 = r[1]
	var img := (view._tex[r[0]] as Texture2D).get_image().get_region(Rect2i(region))
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var k := 2.0 * minf(EDGE_ICON.x / region.size.x, EDGE_ICON.y / region.size.y)
	img.resize(roundi(region.size.x * k), roundi(region.size.y * k), Image.INTERPOLATE_LANCZOS)
	var blank := img.duplicate() as Image
	for y in blank.get_height():
		for x in blank.get_width():
			blank.set_pixel(x, y, Color(1, 1, 1, img.get_pixel(x, y).a))
	img.generate_mipmaps()
	blank.generate_mipmaps()
	return [ImageTexture.create_from_image(img), ImageTexture.create_from_image(blank)]

## `ys` (sorted) moved apart the least, so that each is EDGE_GAP below the one above it: a bunch too close is spread
## about where its members were, all kept between `lo` and `hi` (two jets' edge arrows stacked, touching, their "!"
## over each other: the polish pass, round 103).
func _spread(ys: Array, lo: float, hi: float) -> Array:
	var groups := []  # [first index, count, the sum of their own ys]
	for i in ys.size():
		groups.append([i, 1, float(ys[i])])
		while groups.size() > 1:
			var b: Array = groups[-1]
			var a: Array = groups[-2]
			if _group_top(b, lo, hi) - (_group_top(a, lo, hi) + (a[1] - 1) * EDGE_GAP) >= EDGE_GAP:
				break
			groups.pop_back()
			groups[-1] = [a[0], a[1] + b[1], a[2] + b[2]]
	var out := []
	for g: Array in groups:
		var top := _group_top(g, lo, hi)
		for k in g[1]:
			out.append(top + k * EDGE_GAP)
	return out


func _group_top(g: Array, lo: float, hi: float) -> float:
	var span: float = (g[1] - 1) * EDGE_GAP
	return clampf(g[2] / g[1] - span * 0.5, lo, maxf(lo, hi - span))


## On the way in: the PAPI's lights and the SINK meter, right of the middle.
func _draw_landing(safe: Rect2) -> void:
	var i := world.next_airport()
	if i < 0 or not world.in_air() or not world.gear_down:
		return
	var a := world.airports[i]
	var p := view.plane_at()
	if a.x0 - p.x > 2400.0 or a.grade != &"":
		return
	var v := get_rect().size
	var x := safe.end.x - 64.0
	var top := v.y * 0.34
	var h := v.y * 0.32
	draw_style_box(_plates, Rect2(x - 44.0, top - 66.0, 104.0, h + 108.0))
	# the PAPI
	var whites := view.papi(i)
	for k in 4:
		draw_circle(Vector2(x - 24.0 + k * 22.0, top - 50.0), 9.0, INK)
		draw_circle(Vector2(x - 24.0 + k * 22.0, top - 50.0), 7.0, Color(1, 1, 1) if k < whites else RED)
	# the sink meter: 0 at the top, the crash at the bottom
	var most := 300.0
	var bands := [[50.0, Color("ffd84a")], [100.0, Color("7fe07a")], [175.0, Color("ffab3a")], [250.0, Color("ff5a3a")], [most, Color("7a1a12")]]
	var from := 0.0
	for b: Array in bands:
		var y0 := top + h * from / most
		var y1 := top + h * float(b[0]) / most
		draw_rect(Rect2(x - 16.0, y0, 32.0, y1 - y0), b[1])
		from = b[0]
	draw_rect(Rect2(x - 16.0, top, 32.0, h), INK, false, 3.0)
	var sink := clampf(world.vel.y, 0.0, most)
	var sy := top + h * sink / most
	draw_colored_polygon(PackedVector2Array([Vector2(x + 20, sy), Vector2(x + 44, sy - 14), Vector2(x + 44, sy + 14)]), CREAM)
	draw_line(Vector2(x - 20, sy), Vector2(x + 20, sy), CREAM, 4.0)
	var f: Font = Ui.font_strong
	var t := tr("W4_SINK")
	draw_string(f, Vector2(x - f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x * 0.5 + 8.0, top + h + 32.0), t,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(CREAM, 0.85))


## One warning at a time, the worst first.
func _draw_warning(safe: Rect2) -> void:
	if world.state != FlightWorld.State.RUNNING:
		return
	var text := ""
	var tone := RED
	var taps := -1
	if world.in_air():
		var charge := 0.0
		for s in world.storms:
			charge = maxf(charge, s.charge)
		var traffic := false
		var climb := true
		var shots := false
		for s in world.shooters:
			shots = shots or s.aim > 0.0
		for j in world.jets:
			if j.on and not j.done and j.told and j.kind in [&"fighter", &"delta"] and j.at.x > world.pos.x - 100.0:
				traffic = true
				climb = j.climb
		if world.pull_up:
			text = tr("W4_PULL_UP")
		elif charge > 0.05:
			text = tr("W4_STORM")
		elif world.fire > 0.0:
			text = tr("W4_FIRE")
		elif traffic:
			text = tr("W4_CLIMB") if climb else tr("W4_DESCEND")
		elif shots:
			text = tr("W4_SHOTS")
		elif world.gear_stuck:
			text = tr("W4_GEAR_TAP")
			tone = AMBER
			taps = world.gear_taps
		elif world.engine_out:
			text = tr("W4_ENGINE_OUT")
			tone = AMBER
		elif world.leak:
			text = tr("W4_LEAK")
			tone = AMBER
		elif world.fuel < 22.0:
			text = tr("W4_FUEL_LOW")
			tone = AMBER
	if text == "":
		_warn_at = Vector2(-1.0, -1.0)
		return
	var v := get_rect().size
	var f: Font = Ui.font_slant
	var fs := 40
	var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var on := fposmod(_clock, 0.5) < 0.32 or tone == AMBER
	var box := Rect2(v.x * 0.5 - (tw + 60.0) * 0.5, safe.position.y + TOP + 92.0, tw + 60.0, 60.0)
	# never over him (the polish pass, an iPad: "the TRAFFIC banner covers most of the plane"), nor over the Red Bobs
	# ahead or the jet it warns of (the polish pass, round 8: it hid an arc of bobs): the free band nearest the top,
	# above the radio's plate, and nearest where it stands (it does not hop)
	var top := box.position.y
	var low := maxf(top, safe.end.y - 80.0 - box.size.y - 40.0)
	var pc := to_screen(view.plane_at())
	var half := Vector2(150.0, 62.0) * stage_k
	var him := Rect2(pc - half, half * 2.0).grow(12.0)
	var things: Array[Rect2] = []
	var br := Vector2.ONE * (FlightView.BOB_R * stage_k + 6.0)
	for k in world.bobs.size():
		var c := to_screen(world.bobs[k])
		if world.bob_taken_at[k] < 0.0 and c.x > -br.x and c.x < v.x + br.x:
			things.append(Rect2(c - br, br * 2.0))
	for p: Array in _pops:  # (and his pops: "+20" under it reads "TR…"; not a bob's small "+10")
		if not p[5] and p[4] >= 36:
			var fp: int = p[4]
			var pw := Ui.font_slant.get_string_size(p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fp).x
			var pa := _pop_at(p)
			things.append(Rect2(pa.x - pw * 0.5, pa.y - fp * 0.7, pw, fp * 1.1))
	var jets := things.size()
	var hj := Vector2(130.0, 50.0) * stage_k
	for j in world.jets:
		if j.on and not j.done:
			things.append(Rect2(to_screen(j.at) - hj, hj * 2.0))
	var hb := Vector2(75.0, 50.0) * stage_k  # (and the vultures, as the jets: the polish pass, round 19, it hid one)
	for b in world.birds:
		var bc := to_screen(b.at)
		if b.alive and bc.x > -hb.x and bc.x < v.x + hb.x:
			things.append(Rect2(bc - hb, hb * 2.0))
<<<<<<< HEAD
=======
	# (the polish pass, round 69: and the radio masts, a crash as a jet is: it stood over a mast's top just ahead of his
	# nose. Keeping it off the whole stretch ahead of his nose too was worse: it left the top for the Red Bobs' arcs)
	for m: Array in world.masts:
		var mx := float(m[0])
		var m0 := to_screen(Vector2(mx - 46.0, float(m[2]) - float(m[1]) - 30.0))
		var m1 := to_screen(Vector2(mx + 46.0, float(m[2])))
		if m1.x > 0.0 and m0.x < v.x:
			things.append(Rect2(m0, m1 - m0))
	# (the polish pass, round 74: and the reticle round him while someone aims, FlightView._draw_sights_on: "SHOTS:
	# CLIMB!" stood on its arcs, the ring running into the plate, a knot of red round him)
	var ring := -1.0
	for sh in world.shooters:
		if sh.aim > 0.0:
			ring = maxf(ring, lerpf(195.0, 140.0, 1.0 - sh.aim / FlightWorld.AIM_TIME) + 26.0)
	ring *= stage_k
>>>>>>> 4091dbc (Polish pass, round 74: in world 4, the warning plate keeps off the red reticle round him while a villager aims. "SHOTS: CLIMB!" (and "TRAFFIC: CLIMB!" when a jet came by at the same time) stood just under him on the reticle's lower arcs, cutting them off: the ring ran into the plate, a knot of red round the plane. Now the reticle's ring, at its size that instant and a little more for its ticks, counts as a thing the plate keeps off, as a jet or a vulture does: it stands a step aside or lower and the ring shows whole.)
	var tail := Vector2(64.0, 40.0 if taps >= 0 else 0.0)  # (the arrow beside it, the gear's taps under it)
	# (the polish pass, round 19: when no band across the middle was free it lay over a vulture or a Red Bob: it may
	# stand a step or two aside, between the left column and the landing gauge, the middle first)
	var x_lo := safe.position.x + 24.0
	for lr in _left_rects:
		x_lo = maxf(x_lo, lr.end.x + 24.0)
	var x_hi := safe.end.x - 130.0 - box.size.x - tail.x
	var want := Vector2(box.position.x, top)
	var best := INF
	for dx: float in [0.0, -150.0, 150.0, -300.0, 300.0]:
		var x := box.position.x + dx
		if dx != 0.0 and (x < x_lo or x > x_hi):
			continue
		var y := top
		while y <= low + 0.5:
			var r := Rect2(Vector2(x, y), box.size + tail)
			var cost := (y - top) * 0.01 + absf(dx) * 0.02
			if _warn_at.y >= 0.0:
				cost += _warn_at.distance_to(Vector2(x, y)) * 0.01
			if r.intersects(him):
				cost += 1000.0
			if ring > 0.0 and pc.distance_to(pc.clamp(r.position, r.end)) < ring + 12.0:
				cost += 20.0
			for i in things.size():
				if r.intersects(things[i]):
					cost += 20.0 if i >= jets else 4.0
			if cost < best:
				best = cost
				want = Vector2(x, y)
			y += 16.0
	_warn_at = want if _warn_at.y < 0.0 else _warn_at.lerp(want, minf(1.0, get_process_delta_time() * 10.0))
	box.position = _warn_at
	var st := _warn_box.duplicate() as StyleBoxFlat
	# (the polish pass, round 20: its blink's off phase was a dark red plate under red words, unread a third of the
	# time: now the night plate ringed in its red, the words its bright red)
	st.bg_color = tone if on else PLATE
	if not on:
		st.border_color = tone
	draw_style_box(st, box)
	draw_string(f, Vector2(box.position.x + 30.0, box.position.y + 47.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, INK if on else tone)
	if taps >= 0:
		for k in FlightWorld.GEAR_TAPS:
			var c := Vector2(box.get_center().x - (FlightWorld.GEAR_TAPS - 1) * 14.0 + k * 28.0, box.end.y + 20.0)
			draw_circle(c, 10.0, INK)
			draw_circle(c, 7.0, AMBER if k < taps else Color(CREAM, 0.3))
	# with the arrow it asks for: up, down
	if text in [tr("W4_PULL_UP"), tr("W4_CLIMB"), tr("W4_DESCEND"), tr("W4_FIRE"), tr("W4_SHOTS")]:
		var up := text != tr("W4_DESCEND") and text != tr("W4_FIRE")
		var ax := box.end.x + 36.0
		var ay := box.get_center().y
		var s := -1.0 if up else 1.0
		var bounce := sin(_clock * 10.0) * 5.0 * s
		var tri := PackedVector2Array([Vector2(ax, ay + s * 26.0 + bounce), Vector2(ax - 22, ay - s * 4.0 + bounce), Vector2(ax + 22, ay - s * 4.0 + bounce)])
		draw_colored_polygon(tri, tone)
		draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), INK, 4.0)
		draw_rect(Rect2(ax - 8, ay - s * 4.0 + bounce + (0.0 if s < 0 else -22.0), 16, 22), tone)


const POP_IN := 0.12  ## s a small pop takes to pop up from half its size, a little past full
const POP_OUT := 0.12  ## s a pop takes to shrink away whole at its end
const POP_ROOM := 8.0  ## px a small pop's top keeps under the top plates: it stops rising there
const POP_GAP := 0.9  ## (round 73) the gap, in the tally's own font sizes, the Red Bobs' "+N" keeps from his pop
const TALLY_SLIDE := 1400.0  ## px/s it slides aside at (no jump as his pop pops in or it rises against it)
const TALLY_FS := 34  ## (round 88) the Red Bobs' "+N" font size at its first bob (was 30: "+10" easy to miss)
const TALLY_LIFT := 12.0  ## (round 87) px the Red Bobs' "+N" keeps off his plane's drawing (its ink outline takes 4)
const TALLY_HALF := 34.0  ## (round 87) px each side of its place whose drawing it keeps over (or under)
const TALLY_BACK := 114.0  ## (round 87) level units back from his middle it may ride over him, to his fin
const TALLY_SLIP := 260.0  ## (round 87) level units a second it slides along him
## (round 87) his plane's ink in its "fly" art (level units about FlightWorld.pos, x ahead, y down), measured from the
## art: over the tail, the fin, the cockpit, his head, the cowling and the propeller's disc; then under them
const HIM_SHAPE := [Vector2(-140, -30), Vector2(-112, -47), Vector2(-82, -22), Vector2(-52, -46), Vector2(-22, -58),
		Vector2(15, -63), Vector2(32, -33), Vector2(96, -27), Vector2(110, -51), Vector2(134, -51),
		Vector2(134, 49), Vector2(110, 49), Vector2(60, 40), Vector2(10, 41), Vector2(-60, 32), Vector2(-112, 23),
		Vector2(-140, 12)]
const HIM_TOP := 10  ## the first of HIM_SHAPE's points under him (they drop with the gear)

## The pops, solid from their first frame to their last (the polish pass, round 72: each faded out over its last 0.35 s,
## and a small one faded again as it rose near the top plates: see-through "+10"s and "PERFECT!"s over the hills and
## the sky, the faded ghost the judges mark down everywhere else). A small one pops up, rises, stops under the top
## plates and shrinks away whole at its end; a big one is stamped down and shrinks away whole.
func _draw_pops(safe: Rect2) -> void:
	var v := get_rect().size
	var f: Font = Ui.font_slant
	var laid: Array = []  # [pop, at, k, text width]
	for p: Array in _pops:
		var age: float = p[2]
		var big: bool = p[5]
		var life := 2.0 if big else 1.1
		var fs: int = p[4]
		var tw := f.get_string_size(p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var at: Vector2
		var k := 1.0
		if big:
			k = 1.0 + 0.6 * maxf(0.0, 1.0 - age / 0.16)  # stamped down
			at = Vector2(v.x * 0.5, v.y * 0.38) + p[1]
		else:
			at = _pop_at(p)
			at.y = maxf(at.y, _plates_end(safe) + POP_ROOM + fs * 0.7)
			if is_same(p, _bob_pop):  # (the bobs' tally: punched as it grows, off his plane)
				k = 1.0 + 0.45 * maxf(0.0, 1.0 - (_clock - _bob_punch) / 0.14)
				at = _tally_place(fs, k, safe)
			else:
				var u := clampf(age / POP_IN, 0.0, 1.0)
				k = lerpf(0.5, 1.0, u) + 0.12 * sin(u * PI)
		var out := 1.0 - clampf((life - age) / POP_OUT, 0.0, 1.0)
		k *= 1.0 - out * out
		if big:  # (the recordings' review, third pass: a landing's stamp left line by line, each shrinking where it
			# stood, three scraps of small print in the air: its lines close on the stamp's middle and leave as one)
			at = Vector2(v.x * 0.5, v.y * 0.38) + (p[1] as Vector2) * (1.0 - out * out)
		if k >= 0.02:
			laid.append([p, at, k, tw])
	_tally_clear(laid, safe)
	for l: Array in laid:
		var p: Array = l[0]
		var at: Vector2 = l[1]
		var k: float = l[2]
		var tw: float = l[3]
		var fs: int = p[4]
		var text: String = p[0]
		var big: bool = p[5]
		draw_set_transform(at, -0.06 if big and p[1] == Vector2.ZERO else 0.0, Vector2(k, k))
		draw_string_outline(f, Vector2(-tw * 0.5, fs * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(8, fs / 5), INK)
		draw_string(f, Vector2(-tw * 0.5, fs * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, p[3])
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A laid-out pop's box on the screen (its text, scaled about its place).
func _pop_box(l: Array) -> Rect2:
	var fs: float = l[0][4]
	var k: float = l[2]
	var tw: float = l[3]
	return Rect2(l[1] + Vector2(-tw * 0.5, -fs * 0.65) * k, Vector2(tw, fs) * k)


## The Red Bobs' "+N" steps clear of his pop (the polish pass, round 73: it rose from his nose into "DODGED +20" and sat
## on its end, small and raised like an exponent, "+20+10"). It keeps POP_GAP of its own size away, on the side it is
## on (ahead of his pop, as the bobs he takes are ahead of his nose), and under his pop when there is no room beside it.
func _tally_clear(laid: Array, safe: Rect2) -> void:
	var tally: Array = []
	for l: Array in laid:
		if is_same(l[0], _bob_pop):
			tally = l
	var step := (_clock - _tally_eased) * TALLY_SLIDE
	_tally_eased = _clock
	if tally.is_empty():
		return
	var born: Vector2 = tally[1]
	var gap: float = POP_GAP * float(_bob_pop[4]) * float(tally[2])
	for l: Array in laid:
		var p: Array = l[0]
		if p.size() <= 6 or p[5]:  # (his pops only)
			continue
		var his := _pop_box(l).grow(gap)
		var box := _pop_box(tally)
		if not his.intersects(box):
			continue
		var at: Vector2 = tally[1]
		if box.get_center().x >= his.get_center().x and his.end.x + box.size.x <= safe.end.x:
			at.x += his.end.x - box.position.x
		elif box.get_center().x < his.get_center().x and his.position.x - box.size.x >= safe.position.x:
			at.x -= box.end.x - his.position.x
		else:
			at.y += his.end.y - box.position.y
		tally[1] = at
	_tally_off = _tally_off.move_toward(tally[1] - born, step)
	tally[1] = born + _tally_off
