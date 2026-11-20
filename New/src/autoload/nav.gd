extends CanvasLayer
## Moves between screens with a sunset circle wipe, and routes the Android back button. The
## screen being left comes a little closer round the tapped button as the colour covers it; the next
## one settles into place (from a little closer) as the colour opens.

const SCREENS := {
	&"boot": "res://src/screens/boot_screen.gd",
	&"menu": "res://src/screens/menu_screen.gd",
	&"game": "res://src/game/game_screen.gd",
	&"orbit": "res://src/game3/orbit_screen.gd",  ## world 3, the Star Weave
	&"flight": "res://src/game4/flight_screen.gd",  ## world 4, Sky Pilot

	&"settings": "res://src/screens/settings_screen.gd",
}
const COVER_TIME := 0.28
const REVEAL_TIME := 0.36
const SETTLE_TAIL := 0.12  ## the next screen goes on settling this long after the colour has opened
const MAX_STEP := 1.0 / 30.0  ## the most one frame may move the wipe on (a long frame must not eat it)
## Scale the screen being left grows to. (the recordings' review, 2026-11-20, third pass: it sank back to 0.965, and a
## screen smaller than the window showed what lies behind it: a pale border crept in round Sky Pilot's logbook on the
## way home, a dark one round a paused Savanna. A screen that grows has no edge to show.)
const PUSH := 1.03
const SETTLE := 1.04  ## scale the next screen settles from

var current: Screen
var current_name := &""
var _host: Control
var _wipe: ColorRect
var _busy := false
var _by_key := false  ## the back key asks for the change: no button was tapped

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_wipe = ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/ui/wipe.gdshader")
	mat.set_shader_parameter("color", Ui.BRAND)
	_wipe.material = mat
	_wipe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wipe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wipe.visible = false
	add_child(_wipe)

## The Control that holds the current screen (set by the main scene).
func attach(host: Control) -> void:
	_host = host

## Opens a screen. `from` is where the wipe starts, in screen units. Left out, it starts at the button under the finger,
## the one that was tapped, and in the middle of the screen when there is none. (the recordings' review, 2026-11-20,
## third pass: HOME on a pause panel or on a results card opened the colour in the middle of the screen, on nothing.)
func go(name: StringName, data := {}, from := Vector2(-1, -1)) -> void:
	if _busy:
		return
	_busy = true
	get_tree().paused = false
	var view := _host.get_viewport_rect().size
	var center := from if from.x >= 0 else _tapped(view)
	if current:
		_wipe.mouse_filter = Control.MOUSE_FILTER_STOP
		Audio.play_sfx(&"wipe", 1.0, 0.8)
		await _wipe_step(center, view, false)
	_swap(name, data)
	if _wipe.visible:
		# (the owner's recording, 2026-11-20: the colour covered, stayed flat, then the next screen was there in one
		# frame, the opening circle never seen. The next screen's first frames are long ones, it loads and draws its
		# pictures, and a tween of 0.36 s was over inside them. Now the colour waits until that screen has been drawn
		# under it, and no frame moves the wipe on by more than MAX_STEP.)
		await get_tree().process_frame  # let the new screen lay itself out under the cover
		current.pivot_offset = center
		current.scale = Vector2.ONE * SETTLE
		await get_tree().process_frame  # its first drawn frames, the long ones, pass under the cover
		await get_tree().process_frame
		await _wipe_step(center, view, true)
		if is_instance_valid(current) and not is_equal_approx(current.scale.x, 1.0):  # the settle's last hair
			current.create_tween().tween_property(current, "scale", Vector2.ONE, SETTLE_TAIL)
	_wipe.visible = false
	_wipe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false

## The middle of the button under the finger, or the middle of the screen (no button there, or the back key asked).
func _tapped(view: Vector2) -> Vector2:
	var under := _host.get_viewport().gui_get_hovered_control()
	if _by_key or not (under is BaseButton) or not under.is_visible_in_tree():
		return view / 2
	return (under.get_global_transform_with_canvas() * (under.size * 0.5)).clamp(Vector2.ZERO, view)

func reset() -> void:
	current = null
	current_name = &""
	_busy = false
	_wipe.visible = false

func is_busy() -> bool:
	return _busy

func _swap(name: StringName, data: Dictionary) -> void:
	if current:
		current.queue_free()
	current = load(SCREENS[name]).new()
	current_name = name
	_host.add_child(current)
	current.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	current.enter(data)
	Services.analytics.set_crash_key("screen", String(name))

## The colour covers the screen (reveal off) or opens on the next one (reveal on), from `center`. The screen under it
## moves with it round that point: the one being left comes closer, the next one settles from a little closer. Stepped
## by hand, each frame's step capped at MAX_STEP: a long frame (the next screen loading) holds the wipe still for
## that frame and never skips it.
func _wipe_step(center: Vector2, view: Vector2, reveal: bool) -> void:
	_wipe.visible = true
	var mat := _wipe.material as ShaderMaterial
	mat.set_shader_parameter("reveal", reveal)
	mat.set_shader_parameter("center", center / view)
	mat.set_shader_parameter("rect_size", view)
	mat.set_shader_parameter("progress", 0.0)
	var screen := current
	if screen:
		screen.pivot_offset = center
	var time := REVEAL_TIME if reveal else COVER_TIME
	var t := 0.0
	while t < time:
		await get_tree().process_frame
		t = minf(t + minf(get_process_delta_time(), MAX_STEP), time)
		var p := t / time
		mat.set_shader_parameter("progress", 1.0 - pow(1.0 - p, 3.0) if reveal else pow(p, 3.0))
		if is_instance_valid(screen):
			if reveal:  # (it settles a little longer than the colour takes to open)
				screen.scale = Vector2.ONE * lerpf(SETTLE, 1.0, 1.0 - pow(1.0 - t / (time + SETTLE_TAIL), 3.0))
			else:
				screen.scale = Vector2.ONE * lerpf(1.0, PUSH, pow(p, 3.0))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and current and not _busy:
		_by_key = true
		current.back()
		_by_key = false
