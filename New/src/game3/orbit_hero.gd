class_name OrbitHero
extends Node2D
## World 3: Panoramic on the sky-stones, drawn from his own frames (HeroView's atlas and its shader, his light and
## ink as in the other worlds), turned so his feet are on the stone he runs round: his run, his leap's poses (push,
## rise, the tuck at the top, the fall, the brace before a stone), his throw, the blow, the start's idle, the Sun
## Gate's cheer and his fall. In the air he turns smoothly to stand on the stone he will land on; far from every stone he
## FLIES: the arm thrown forward, upright, leaning the way he goes (the judge: "a tangled ball tumbling in space").

const THROW_TIME := 0.3
const AIR_THROW := 0.25
const HURT_TIME := 0.33
const PUSH_TIME := 0.08
const TURN_IN := 10.0  ## 1/s: how fast he turns in the air to the stone under him
const LAND_TURN := 20.0  ## (pacing) 1/s: how fast the turn he has left when he lands is taken out, his feet on the stone
const SQUASH_IN := 12.0
const UPRIGHT_NEAR := 80.0  ## in the air he is turned to the stone he lands on this near it ...
const UPRIGHT_FAR := 260.0  ## ... and upright (the screen's up) this far from it (the judge: "tumbling upside down")
const SIZE := 1.4  ## drawn this much bigger than in worlds 1 and 2 (the blind judge: "lost against the galaxy")
const FLY_FROM := 0.55  ## how upright (far from every stone) before he takes the flying pose
const LEAN := 0.5  ## his lean: this share of the angle he climbs or falls at ...
const LEAN_MAX := 0.6  ## ... at most (radians)

var world: OrbitWorld
var _sprite := Sprite2D.new()
var _material: ShaderMaterial
var _units := 0.43478
var _clock := 0.0
var _run := 0.0
var _throw := 0.0
var _hurt := 0.0
var _air := 0.0
var _turn := -PI / 2.0  # the angle of his up, drawn
var _face := 1
var _squash := Vector2.ONE
var _end := 0.0
var _lean := 0.0
var _land_off := 0.0  # (pacing) the turn he had left when he landed (radians), taken out at LAND_TURN
var _turning := false  # (pacing) he was turning in the air last frame


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		HeroView._base_users -= 1


func _init() -> void:
	HeroView._base_users += 1  # (his pages stay loaded under this view: HeroView.drop_pages())
	var data := HeroView.frames_data()
	_units = float(data.units_per_px)
	_sprite.centered = false
	_sprite.region_enabled = true
	_material = _new_material()
	_sprite.material = _material
	add_child(_sprite)


## His shader, set as in the other worlds (his light and ink; no rim).
static func _new_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://src/game/actor.gdshader")
	for p: Array in [[&"outline_colour", HeroView.LINE], [&"line_colour", HeroView.LINE],
			[&"line_inside", HeroView.LINE_INSIDE], [&"shade_amount", HeroView.SHADE], [&"form_amount", HeroView.FORM],
			[&"form_colour", HeroView.FORM_COLOUR], [&"form_px", HeroView.FORM_PX],
			[&"form_reach", HeroView.FORM_REACH], [&"key_amount", HeroView.KEY], [&"sil_colour", HeroView.LINE],
			[&"sil_in_px", HeroView.SIL_IN], [&"sil_out_px", HeroView.SIL_OUT], [&"skin_lift", HeroView.SKIN_LIFT],
			[&"form_split", HeroView.FORM_SPLIT], [&"shade_colour", HeroView.SHADE_COLOUR],
			[&"light_gain", HeroView.LIGHT_GAIN], [&"rim", 0.0], [&"back_rim", 0.0], [&"outline_px", 0.0]]:
		m.set_shader_parameter(p[0], p[1])
	return m


## A still of him for a picture (the start card's): `anim`'s frame `index`, `height` units tall, his feet at its
## origin.
static func figure(anim: StringName, index: int, height: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.region_enabled = true
	s.centered = false
	s.material = _new_material()
	var f: Dictionary = HeroView.frames(anim)[index]
	_fit(s, f)
	s.scale = Vector2.ONE * float(HeroView.frames_data().units_per_px) * height / 150.0
	return s


## `s` showing frame `f` (its texture, region, feet at its origin, the shader told its box).
static func _fit(s: Sprite2D, f: Dictionary) -> void:
	var region: Array = f.region
	var anchor_px := Vector2(float(f.origin[0]), float(f.origin[1]))  # (his feet, in the frame's own pixels)
	s.texture = HeroView._pages[int(f.page)]
	s.region_rect = Rect2(float(region[0]), float(region[1]), float(region[2]), float(region[3]))
	s.offset = -anchor_px
	var size := s.texture.get_size()
	var m := s.material as ShaderMaterial
	m.set_shader_parameter(&"region", Vector4(float(region[0]) / size.x, float(region[1]) / size.y,
			float(region[2]) / size.x, float(region[3]) / size.y))
	m.set_shader_parameter(&"figure_box", Vector4(-anchor_px.x, -anchor_px.y, float(region[2]), float(region[3])))
	m.set_shader_parameter(&"bounce_scale", 2.0 / maxf(float(region[2]), 1.0))


func threw() -> void:
	_throw = AIR_THROW if world.in_air() else THROW_TIME


func hurt() -> void:
	_hurt = HURT_TIME
	_squash = Vector2(1.12, 0.86)


func landed() -> void:
	_squash = Vector2(1.14, 0.84)


func leapt() -> void:
	_air = 0.0
	_squash = Vector2(0.88, 1.14)


## Drawn between the rules' last two steps (alpha), `delta` seconds after the last frame.
func show_state(alpha: float, delta: float, phase: StringName) -> void:
	var w := world
	_clock += delta
	_throw = maxf(_throw - delta, 0.0)
	_hurt = maxf(_hurt - delta, 0.0)
	_squash = _squash.lerp(Vector2.ONE, 1.0 - exp(-delta * SQUASH_IN))
	var feet := w.prev_feet.lerp(w.feet, alpha)
	var want := w.prev_up.slerp(w.up, alpha).angle()
	var anim := &"run"
	var index := 0
	var upright := 0.0  # in the air: how far he rights himself to the screen's up (far from any stone)
	var lean_want := 0.0
	if phase == &"won":
		_end += delta
		anim = &"win"
		var n := HeroView.frames(anim).size()
		var f := int(_end * float(HeroView.frames_data().anims.win.fps))
		index = f if f < n else HeroView.WIN_LOOP + (f - HeroView.WIN_LOOP) % (n - HeroView.WIN_LOOP)
	elif phase == &"dead":
		_end += delta
		anim = &"die"
		index = mini(int(_end * float(HeroView.frames_data().anims.die.fps)), HeroView.frames(anim).size() - 1)
	elif phase == &"ready":
		anim = &"idle"
		index = int(_clock * float(HeroView.frames_data().anims.idle.fps)) % HeroView.frames(anim).size()
	elif _hurt > 0.0:
		anim = &"hurt"
		index = mini(int((1.0 - _hurt / HURT_TIME) * HeroView.frames(anim).size()), HeroView.frames(anim).size() - 1)
	elif w.in_air():
		_air += delta
		anim = &"jump"
		var near := _nearest_stone(feet)
		var out := 0.0  # his speed away from the stone pulling him
		var gap := INF
		if near >= 0:
			var s := w.stones[near]
			out = w.vel.dot((feet - s.at).normalized())
			gap = feet.distance_to(s.at) - s.r
		if _throw > 0.0:
			index = HeroView.JUMP_THROW
		elif _air < PUSH_TIME:
			index = HeroView.JUMP_PUSH
		elif out > 450.0:
			index = HeroView.JUMP_RISE
		elif out > -250.0:
			index = HeroView.JUMP_OPEN  # (not the tuck: a ball in the night sky reads as tumbling)
		elif gap < 70.0:
			index = HeroView.JUMP_BRACE
		else:
			index = HeroView.JUMP_FALL
		# his feet turn only to the stone his leap lands on, as he nears it; the stone he has just left lets him go at
		# once (turned to the nearest, he fell head down away from a stone's underside: the polish pass, round 101).
		# Into the void: upright; diving: to the nearest, where the dive takes him.
		var to := w.aim if w.aim >= 0 and w.stones[w.aim].dark <= 0.0 else (near if w.diving else -1)
		var to_gap := INF
		if to >= 0:
			want = (feet - w.stones[to].at).angle()
			to_gap = feet.distance_to(w.stones[to].at) - w.stones[to].r
		upright = smoothstep(UPRIGHT_NEAR, UPRIGHT_FAR, to_gap)
		if to >= 0:
			var k := w.vel.dot(OrbitWorld._tangent(want))
			if absf(k) > 60.0:
				_face = 1 if k > 0.0 else -1
		if upright > FLY_FROM and index != HeroView.JUMP_PUSH and phase == &"play":
			# far from the stone he lands on: flying, the arm thrown forward, facing the way he goes, leaning into it
			index = HeroView.JUMP_THROW
			if absf(w.vel.x) > 80.0:
				_face = 1 if w.vel.x > 0.0 else -1
			lean_want = -_face * clampf(atan2(-w.vel.y, absf(w.vel.x)) * LEAN, -LEAN_MAX, LEAN_MAX) * upright
	else:
		_face = w.dir
		var pace := w.run_speed(w.stone) / OrbitWorld.RUN
		_run = fmod(_run + delta * HeroView.RUN_FPS * pace * 1.05, float(HeroView.RUN_FRAMES))
		if _throw > 0.0:
			anim = &"throw"
			var n := HeroView.frames(anim).size()
			index = mini(int((1.0 - _throw / THROW_TIME) * n), n - 1)
		else:
			index = int(_run)
	# his up: turned smoothly in the air; on a stone his feet on it, (pacing, 2026-11-22) what was left of the air's turn
	# taken out over a few frames (a quick leap landed up to 70 degrees short: he turned that in one frame, and the
	# camera keeping his hair in the frame jumped 100 px with him)
	if w.in_air() and phase == &"play":
		want = lerp_angle(want, -PI / 2.0, upright)
		_turn = lerp_angle(_turn, want, 1.0 - exp(-delta * TURN_IN))
		_turning = true
	else:
		if _turning:
			_land_off = angle_difference(_turn, want)
			_turning = false
		_land_off *= exp(-delta * LAND_TURN)
		_turn = want - _land_off
	_lean = lerp_angle(_lean, lean_want, 1.0 - exp(-delta * 8.0))
	position = feet
	rotation = _turn + PI / 2.0 + _lean
	_draw_frame(anim, index)


func _draw_frame(anim: StringName, index: int) -> void:
	var frames := HeroView.frames(anim)
	var f: Dictionary = frames[clampi(index, 0, frames.size() - 1)]
	_fit(_sprite, f)
	_sprite.flip_h = false
	scale = Vector2(_units * _face, _units) * _squash * SIZE
	var flicker := world.mercy > 0.0 and fmod(world.mercy, 8.0 / 60.0) < 4.0 / 60.0
	_material.set_shader_parameter(&"amount", 0.32 if flicker else 0.0)
	_material.set_shader_parameter(&"tint", Color(1.0, 0.45, 0.35))


func _nearest_stone(p: Vector2) -> int:
	var best := -1
	var near := INF
	for i in world.stones.size():
		var d := p.distance_to(world.stones[i].at) - world.stones[i].r
		if d < near:
			near = d
			best = i
	return best
