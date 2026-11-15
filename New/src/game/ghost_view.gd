class_name GhostView
extends Node2D
## (world 2) The Great Ghost hunting him from behind (World.ghost_gap), in the play window's units, over the level and
## behind him: once it wakes (World.ghost_awake) its masked face always peeks in at the screen's left, the dark of it
## spreading in behind; as it closes on him it glides in and its long arm reaches out of its shroud for him, its hand at
## the gap's end, the dark deeper, its eyes brighter. His light (World.ghost_pushed: a Red Bob, a knock-out, a rune) flashes
## on it and drives it back; when it reaches him (World.haunted) its hand snaps over him and it falls back to its reach.
## Its pictures: assets/art/world2/ghost_body.png and ghost_arm.png (tools/art/kie/lake_art.py; anchors in spirits.json).

const BODY_PATH := "res://assets/art/world2/ghost_body.png"  ## (loaded when it is made: a preload held them in world 1's
const ARM_PATH := "res://assets/art/world2/ghost_arm.png"  ## memory too, from the first use of this script)
const BODY_H := 440.0  ## units it stands, hood to the ends of its shroud
const PEEK := 70.0  ## units its eyes are in from the screen's left, far off
const LOOM := 170.0  ## ... and upon him
const EYES_OVER := 120.0  ## units its eyes float over his middle (it looms over him from behind, in the open sky)
const EYES_TOP := 196.0  ## the highest and lowest its eyes go (its mask clear of the HUD row)
const EYES_LOW := 300.0
const ARM_DROP := 110.0  ## units its arm comes out of its shroud under its eyes
const ARM_SHOW := 170.0  ## units of its arm at least out in the open, its face held back that far from its fingertips
## (close upon him its face stayed in and its hand was lost behind its own shroud)
## The gap drawn, a share of World.ghost_gap (a clock, no hit box: its hand still reaches him as the rules' gap closes).
## Blind round j9_2: "the chaser is parked at the left edge with about 40% of the screen between it and the hero, so it
## doesn't feel like it is closing in": its hand is always on his heels, nearer as it gains.
const DRAWN_GAP := 0.6
const WAKE_TIME := 1.6  ## seconds it takes to rise into sight once awake
const GLOW := Color(0.92, 0.3, 1.0)  ## the threats' magenta (lake_art.py hostile())
const FLASH_FULL := 40.0  ## units of push that flash it fully (a Red Bob's 3 only flickers it: it stays its dark shroud)

var world: World
var _body_tex: Texture2D
var _arm_tex: Texture2D
var view_left := 0.0  ## units left of the play window's left in sight (WorldView, each frame)
var _body: Sprite2D
var _arm: Sprite2D
var _eyes: Sprite2D
var _dark: Sprite2D
var _mat: ShaderMaterial
var _arm_mat: ShaderMaterial
var _gap := World.GHOST_MAX  # the gap as drawn (eased)
var _eye_y := 300.0
var _hand_y := 360.0
var _shown := 0.0  # 0..1: risen into sight
var _flash := 0.0
var _time := 0.0
var _snap := 0.0  # 1: its hand snapping over him (haunted), easing off
var _rising := false  # it woke in sight (World.ghost_woke): it rises over WAKE_TIME; found awake (a run picked up from a
# saved moment), it is there at once


func _init(w: World) -> void:
	world = w
	name = &"Ghost"
	_body_tex = load(BODY_PATH)
	_arm_tex = load(ARM_PATH)
	var k := BODY_H / _body_tex.get_height()
	var info := SpiritView.info()
	_dark = Sprite2D.new()  # the dark it brings, from the screen's left
	var g := Gradient.new()
	g.set_color(0, Color(0.01, 0.03, 0.06, 0.85))
	g.set_color(1, Color(0.01, 0.03, 0.06, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 64
	gt.height = 4
	_dark.texture = gt
	_dark.centered = false
	add_child(_dark)
	_arm_mat = _material()
	_arm = Sprite2D.new()
	_arm.texture = _arm_tex
	_arm.centered = false
	var tip: Array = info["ghost_arm"]["tip"]
	_arm.offset = -Vector2(tip[0], tip[1])  # (placed and turned at its fingertips)
	_arm.scale = Vector2.ONE * k
	_arm.material = _arm_mat
	_arm_mat.set_shader_parameter(&"hold_x", 0.45)
	add_child(_arm)
	_mat = _material()
	_body = Sprite2D.new()
	_body.texture = _body_tex
	_body.centered = false
	var eyes: Array = info["ghost_body"]["eyes"]
	_body.offset = -Vector2(eyes[0], eyes[1])  # (placed at its eyes)
	_body.scale = Vector2.ONE * k
	_body.material = _mat
	add_child(_body)
	_eyes = Sprite2D.new()
	_eyes.texture = MoonView.soft()
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_eyes.material = add
	_eyes.modulate = Color(GLOW, 0.0)
	_eyes.scale = Vector2(0.55, 0.3)
	add_child(_eyes)
	w.ghost_pushed.connect(func(a: float) -> void: _flash = maxf(_flash, clampf(a / FLASH_FULL, 0.12, 1.0)))
	w.ghost_woke.connect(func() -> void: _rising = true)
	w.haunted.connect(func(_l: int) -> void:
		_snap = 1.0
		_gap = -30.0)
	visible = false


func _material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://src/game/ghost.gdshader")
	return m


func update(delta: float) -> void:
	var playing := world.state == World.State.RUNNING
	var dt := delta if playing else 0.0
	_time += dt
	if world.ghost_awake and not _rising and _shown == 0.0:
		_shown = 1.0
		_rising = true
	_shown = move_toward(_shown, 1.0 if world.ghost_awake and world.state != World.State.WON else 0.0, delta / WAKE_TIME)
	visible = _shown > 0.0
	if not visible:
		return
	var p := world.draw_hero()
	# the gap as drawn: it closes fast, falls back slower (a drift, not a jump)
	var to := world.ghost_gap if world.state != World.State.WON else World.GHOST_MAX + 200.0
	_gap = lerpf(_gap, to, 1.0 - exp(-dt * (9.0 if to < _gap else 2.4)))
	_flash = maxf(_flash - dt * 3.0, 0.0)
	_snap = maxf(_snap - dt * 2.5, 0.0)
	var near := clampf(1.0 - _gap / World.GHOST_MAX, 0.0, 1.0)
	var left := -view_left
	var lead := p.x - _gap * DRAWN_GAP  # its fingertips
	var reach := _arm_tex.get_width() * _arm.scale.x * 0.9
	var face_x := clampf(lead - reach, left + lerpf(PEEK, LOOM, near), left + LOOM + 40.0)
	face_x = minf(face_x, maxf(lead - ARM_SHOW, left + PEEK))
	face_x -= (1.0 - _shown) * 160.0
	_eye_y = lerpf(_eye_y, clampf(p.y - EYES_OVER, EYES_TOP, EYES_LOW), 1.0 - exp(-dt * 2.0))
	_hand_y = lerpf(_hand_y, p.y, 1.0 - exp(-dt * 6.0))
	var bob := sin(_time * 1.3) * 9.0
	var shake := Vector2(randf_range(-3.0, 3.0), randf_range(-2.0, 2.0)) * _flash
	_body.position = Vector2(face_x, _eye_y + bob) + shake
	_body.rotation = sin(_time * 0.9) * 0.025 - _flash * 0.06
	_eyes.position = _body.position
	_eyes.modulate.a = (0.35 + 0.45 * near + 0.1 * sin(_time * 5.0)) * _shown
	# its arm: out of its shroud under its face, its fingertips at the gap's end (behind its shroud while the gap is wide)
	var shoulder := _body.position + Vector2(-20.0, ARM_DROP)
	var tip := Vector2(maxf(lead, shoulder.x + 30.0), _hand_y)
	if _snap > 0.0:
		tip = tip.lerp(Vector2(p.x + 24.0, p.y - 10.0), _snap)
	_arm.position = tip + shake
	_arm.rotation = clampf((tip - shoulder).angle(), -0.5, 1.1)
	_arm.visible = tip.x > shoulder.x + 40.0
	var a := _shown * (0.9 + 0.08 * near)
	for m: ShaderMaterial in [_mat, _arm_mat]:
		m.set_shader_parameter(&"time", _time)
		m.set_shader_parameter(&"flash", _flash)
		m.set_shader_parameter(&"opacity", a)
	_dark.position = Vector2(left - 10.0, -200.0)
	_dark.scale = Vector2((face_x - left + 260.0) / 64.0, (World.VIEW_H + 400.0) / 4.0)
	_dark.modulate.a = _shown * (0.45 + 0.4 * near)
