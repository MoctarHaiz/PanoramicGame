class_name SpiritView
extends Node2D
## (world 2) The Moon Lake's spirits (World.spirits) in the actors' layer, in level units (it scrolls with the level):
## - a wisp: a spirit flame with a little mask face, drifting at him in the air; it flickers and breathes, its glow round it;
## - the moon-fish: they swim at him in shoals under the surface, wriggling;
## - a ghost pike: it waits in the deep, undulating; when he comes level with it its eye blazes and it draws back,
##   shivering (World.pike_flared), then lunges along its depth, its jaws wide, a wake streaming behind it.
## A spirit a ring ends (World.spirit_hit) or a wisp that bursts on him grows and fades out where it was.
## Their pictures: assets/art/world2/spirit_*.png (tools/art/kie/lake_art.py: ~2.6 px a unit; anchors in spirits.json),
## their glow in the threats' magenta.

const DIR := "res://assets/art/world2/"
const PX := 2.6  ## px a unit in their pictures
const GLOW := Color(0.92, 0.3, 1.0)  ## the threats' magenta (lake_art.py hostile(): the runes keep the cyan)
const FADE := 0.24  ## seconds an ended spirit takes to fade out
## (blind round j9_1: "the skull-ghost is small and the same purple and cyan as the wraith's runes and the rune pillar, so
## the target doesn't pop: a hot warning colour and about 1.5x size") drawn 1.3 times their size (their boxes in the rules
## stay as they were: a near miss stays a miss), a hot core under their magenta: the only hot colour in the night
const SIZE := 1.3
const HEAT := Color(1.0, 0.36, 0.14)
## (blind A/B, 2026-11-15: "make the small purple fish stand out from the dark water with a bright rim or eye glow") a
## moon-fish's eye burns: a hot pink glint on its own eye in the picture (spirits.json "eye"), FISH_EYE_PX across
const FISH_EYE := Color(1.0, 0.62, 0.95)
const FISH_EYE_PX := 40.0
## (round 46, the blind A/B of world 2's camp fire: "show a lane warning before it arrives, so the coin route doesn't lead
## the player straight into an unseen hit"; the j9_13 judge of it: "nothing ahead") a wisp wears the bandits' red "!"
## (BanditView.draw_alert) from when it comes into the picture, popping in, until ALERT_HOLD after it wakes, then fades
const ALERT_HOLD := 0.55
const ALERT_RISE := 30.0  ## units over its middle: the stroke's foot

var world: World
var view_from := 0.0  ## level x of the view's left and right (WorldView, each frame)
var view_to := 1.0e9
var _nodes := {}  # spirit id -> Node2D (its sprite "Body", its glow "Glow", for a pike its eye "Eye")
var _time := 0.0
static var _info: Dictionary
static var _tex := {}


static func info() -> Dictionary:
	if _info.is_empty():
		_info = JSON.parse_string(FileAccess.get_file_as_string(DIR + "spirits.json"))
	return _info


static func tex(name: String) -> Texture2D:
	if not _tex.has(name):
		_tex[name] = load(DIR + "spirit_" + name + ".png")
	return _tex[name]


func _init(w: World) -> void:
	world = w
	name = &"Spirits"


func update(scroll: float, delta: float) -> void:
	position.x = -scroll
	if world.state == World.State.RUNNING:
		_time += delta
	var a := world.alpha
	for sp: World.Spirit in world.spirits:
		var node: Node2D = _nodes.get(sp.id)
		if sp.gone:
			if node and not node.has_meta(&"fading"):
				_fade(node)
			continue
		# (round 27) one not come in yet (the rules wake it at their 960-unit window's edge) waits at its place where a wide
		# screen shows it: it had popped in two thirds across a phone's screen, and the camp fire's still showed no threat
		if sp.x < view_from - 200.0 or sp.x > view_to + 200.0:
			if node:
				node.visible = false
			continue
		if node == null:
			node = _make(sp)
		node.visible = true
		var x := lerpf(sp.prev_x, sp.x, a)
		var y := lerpf(sp.prev_y, sp.y, a)
		if not sp.active and sp.kind == Level.WISP:  # (where its wave starts from: no jump as it wakes)
			y = sp.base_y + sin(World.WISP_FREQ + sp.phase) * World.WISP_WAVE
		node.position = Vector2(x, y)
		if sp.kind != Level.WISP:  # (turned back at a shore it faces its new way, turning over a few frames)
			var face: float = move_toward(node.get_meta(&"face", 1.0), sp.dir, delta * 7.0)
			node.set_meta(&"face", face)
			node.scale.x = SIZE * (face if absf(face) > 0.15 else signf(face if face != 0.0 else sp.dir) * 0.15)
		var t := _time + sp.phase
		var body: Sprite2D = node.get_node(^"Body")
		var glow: Sprite2D = node.get_node(^"Glow")
		var heat: Sprite2D = node.get_node(^"Heat")
		heat.modulate.a = (0.44 + 0.14 * sin(t * 9.0)) if sp.kind != Level.PIKE else 0.2 + glow.modulate.a * 0.6
		match sp.kind:
			Level.WISP:
				_alert(node, sp, delta)
				var dy := sp.y - sp.prev_y
				body.rotation = clampf(dy * 0.05, -0.3, 0.3)
				var s := 1.0 + 0.06 * sin(t * 7.0)
				body.scale = Vector2(s, 2.0 - s) / PX
				glow.modulate.a = 0.42 + 0.14 * sin(t * 11.0) + 0.08 * sin(t * 23.0)
			Level.FISH:
				body.rotation = clampf((sp.y - sp.prev_y) * 0.07, -0.35, 0.35)
				body.skew = sin(t * 13.0) * 0.12
				glow.modulate.a = 0.28 + 0.06 * sin(t * 5.0)
				(body.get_node(^"Eye") as Sprite2D).modulate.a = 0.85 + 0.15 * sin(t * 6.0)
			Level.PIKE:
				var eye: Sprite2D = node.get_node(^"Eye")
				if sp.lunging:
					body.texture = tex("pike_open")
					body.offset = -_anchor("pike_open")
					body.position = Vector2.ZERO
					body.skew = sin(t * 20.0) * 0.05
					eye.modulate.a = 1.0
					glow.modulate.a = 0.5
				elif sp.flare > 0:  # its eye blazes, it draws back, shivering
					var k := 1.0 - float(sp.flare) / World.PIKE_WARN
					body.position = Vector2(8.0 * k + randf_range(-1.5, 1.5), randf_range(-1.0, 1.0))
					body.skew = 0.0
					eye.modulate.a = 0.6 + 0.4 * k
					eye.scale = Vector2.ONE * (0.25 + 0.2 * k)
					glow.modulate.a = 0.3 + 0.3 * k
				else:
					body.position = Vector2.ZERO
					body.skew = sin(t * 4.0) * 0.06
					eye.modulate.a = 0.25 + 0.1 * sin(t * 3.0)
					eye.scale = Vector2.ONE * 0.22
					glow.modulate.a = 0.12
				eye.position = body.position + (_eye("pike_open" if sp.lunging else "pike") - _anchor("pike_open" if sp.lunging else "pike")) / PX


## A wisp's "!": [seconds since it came into the picture, seconds left after its wake] in its sign's meta.
func _alert(node: Node2D, sp: World.Spirit, delta: float) -> void:
	var sign: Node2D = node.get_node(^"Alert")
	var st: Vector2 = sign.get_meta(&"t", Vector2(0.0, ALERT_HOLD))
	st.x += delta
	if sp.active:
		st.y = maxf(st.y - delta, 0.0)
	sign.set_meta(&"t", st)
	sign.visible = st.y > 0.0
	sign.queue_redraw()


func _draw_alert(sign: Node2D) -> void:
	var st: Vector2 = sign.get_meta(&"t", Vector2(0.0, ALERT_HOLD))
	var pop := 1.0 + 0.5 * maxf(1.0 - st.x / 0.18, 0.0)
	BanditView.draw_alert(sign, Vector2(0.0, -ALERT_RISE - 6.0 * minf(st.x / 0.18, 1.0)), pop, clampf(st.y / 0.15, 0.0, 1.0))


func _anchor(name: String) -> Vector2:
	var c: Array = info()[name]["centre"]
	return Vector2(c[0], c[1])


func _eye(name: String) -> Vector2:
	var c: Array = info()[name].get("eye", info()[name]["centre"])
	return Vector2(c[0], c[1])


func _make(sp: World.Spirit) -> Node2D:
	var node := Node2D.new()
	var pic := "wisp"
	var glow_units := 80.0
	var glow_alpha := 0.4
	match sp.kind:
		Level.FISH:
			pic = "fish_a" if sp.id % 2 == 0 else "fish_b"
			glow_units = 70.0
		Level.PIKE:
			pic = "pike"
			glow_units = 150.0
			glow_alpha = 0.15
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var glow := Sprite2D.new()
	glow.name = &"Glow"
	glow.texture = MoonView.soft()
	glow.material = add
	glow.modulate = Color(GLOW, glow_alpha)
	glow.scale = Vector2(1.0, 0.6 if sp.kind != Level.WISP else 1.0) * glow_units / glow.texture.get_width()
	node.add_child(glow)
	var heat := Sprite2D.new()
	heat.name = &"Heat"
	heat.texture = MoonView.soft()
	heat.material = add
	heat.modulate = Color(HEAT, 0.5 if sp.kind != Level.PIKE else 0.3)
	heat.scale = Vector2(1.0, 0.55 if sp.kind != Level.WISP else 1.0) * glow_units * 0.5 / heat.texture.get_width()
	node.add_child(heat)
	var body := Sprite2D.new()
	body.name = &"Body"
	body.texture = tex(pic)
	body.centered = false
	body.offset = -_anchor(pic)
	body.scale = Vector2.ONE / PX
	node.add_child(body)
	if sp.kind == Level.FISH:  # (a child of its picture: it turns and bends with it)
		var glint := Sprite2D.new()
		glint.name = &"Eye"
		glint.texture = MoonView.soft()
		glint.material = add
		glint.modulate = FISH_EYE
		glint.position = _eye(pic) - _anchor(pic)
		glint.scale = Vector2.ONE * FISH_EYE_PX / glint.texture.get_width()
		body.add_child(glint)
	if sp.kind == Level.PIKE:
		var eye := Sprite2D.new()
		eye.name = &"Eye"
		eye.texture = MoonView.soft()
		eye.material = add
		eye.modulate = Color(GLOW, 0.3)
		eye.scale = Vector2.ONE * 0.22
		node.add_child(eye)
	if sp.kind == Level.WISP:
		var sign := Node2D.new()
		sign.name = &"Alert"
		sign.scale = Vector2.ONE / SIZE  # (the bandits' size)
		sign.draw.connect(_draw_alert.bind(sign))
		node.add_child(sign)
	node.scale = Vector2.ONE * SIZE
	node.set_meta(&"face", sp.dir)  # (one met already turned back faces its way at once)
	add_child(node)
	_nodes[sp.id] = node
	return node


## (polish round 96) A spirit a ring ended (WorldView, World.spirit_hit): knocked on the ring's way, it squashes under
## the blow, then shrinks away solid, turning, as its flame drops fly (Fx.spirit_pop). It swelled and faded where it
## was, as one that bursts on him still does: a pale ghost of itself over the burst, "a small, faint burst".
const STRUCK_SQUASH := 0.05
const STRUCK_SHRINK := 0.2
const STRUCK_KNOCK := Vector2(22.0, -10.0)
func struck(sp: World.Spirit) -> void:
	var node: Node2D = _nodes.get(sp.id)
	if node == null or node.has_meta(&"fading"):
		return
	node.set_meta(&"fading", true)
	if not node.visible:
		return
	var face := signf(node.scale.x)
	var t := node.create_tween()
	t.tween_property(node, ^"scale", Vector2(face * 1.3, 0.72) * SIZE, STRUCK_SQUASH).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(node, ^"position", node.position + STRUCK_KNOCK * 0.3, STRUCK_SQUASH)
	t.tween_property(node, ^"scale", Vector2(face, 1.0) * SIZE * 0.1, STRUCK_SHRINK).set_trans(Tween.TRANS_BACK) \
			.set_ease(Tween.EASE_IN)
	t.parallel().tween_property(node, ^"position", node.position + STRUCK_KNOCK, STRUCK_SHRINK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(node, ^"rotation", 0.8, STRUCK_SHRINK)
	t.tween_callback(node.hide)


## An ended spirit: it swells and fades where it was.
func _fade(node: Node2D) -> void:
	node.set_meta(&"fading", true)
	if not node.visible:
		return
	var t := node.create_tween().set_parallel()
	t.tween_property(node, ^"scale", Vector2(signf(node.scale.x), 1.0) * SIZE * 1.5, FADE).set_ease(Tween.EASE_OUT) \
			.set_trans(Tween.TRANS_CUBIC)
	t.tween_property(node, ^"modulate:a", 0.0, FADE)
	t.chain().tween_callback(node.hide)
