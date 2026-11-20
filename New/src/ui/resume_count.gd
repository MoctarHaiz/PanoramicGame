class_name ResumeCount
## The 3, 2, 1 after Resume, in every world: a moment to find him again before the world moves. Each number pops in
## the screen's middle on a dark disc in a thin line on a hard ink drop (it reads on any ground), the next one
## replaces it at once, the last shrinks away whole as the world moves.
## (the recordings' review, 2026-11-20: worlds 3 and 4 went straight back to play as the pause closed, a leap or a
## dive asked for at once; worlds 1 and 2 counted. They all count now, each on its own HUD's colours.)

const COUNT := 3  ## 3, 2, 1 before the world moves again
const STEP := 0.5  ## seconds per number
const R := 58.0  ## the disc's radius (before the badge's scale)


## Counts on `host` after `lead` seconds while `still` says so (not paused again); `z` the badge's layer, `disc`,
## `ring` and `ink` its colours. Returns the seconds the world waits.
static func run(host: Control, lead: float, z: int, still: Callable, disc := Hud.DARK, ring := Color("ffc928"),
		ink := Hud.INK) -> float:
	var tree := host.get_tree()
	for i in COUNT:
		tree.create_timer(lead + i * STEP).timeout.connect(func() -> void:
			if is_instance_valid(host) and host.is_inside_tree() and still.call():
				pop(host, COUNT - i, z, disc, ring, ink))
	tree.create_timer(lead + COUNT * STEP).timeout.connect(func() -> void:
		if is_instance_valid(host) and host.is_inside_tree() and still.call():
			Audio.play_tuned(&"count", COUNT))  # GO: the countdown's chord
	return lead + COUNT * STEP


## One number: it pops in the middle of `host`.
static func pop(host: Control, n: int, z: int, disc := Hud.DARK, ring := Color("ffc928"), ink := Hud.INK) -> void:
	Audio.play_tuned(&"count", COUNT - n)  # 3, 2, 1 climb A, C#, E
	Haptics.select()
	# New (UX): drawn at a size the font has cached already (64, "Tap to start") and scaled up, so
	# no new 96 px glyph atlas is made (about 8 MB of texture)
	# (polish round 53: the bare number stood on whatever was behind, a dark pillar or a cloud, and read weak: it sits
	# on a dark disc in a thin gold line on a hard ink drop, the HUD's pause plate, so it reads on any ground)
	var label := Ui.display_text(str(n), 64, Ui.WHITE, Ui.NIGHT, Ui.BRAND_LIGHT)
	label.depth = 4.0
	label.refresh()
	var badge := Control.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.z_index = z
	badge.size = Vector2(R, R) * 2.0
	badge.draw.connect(func() -> void:
		var c := badge.size / 2
		badge.draw_circle(c + Hud.DROP * 2.0, R, ink)
		badge.draw_circle(c, R, ink)
		badge.draw_circle(c, R - 4.0, Color(disc, 0.94))
		badge.draw_arc(c, R - 7.0, 0.0, TAU, 64, ring, 3.0, true))
	badge.add_child(label)
	host.add_child(badge)
	label.size = label.get_combined_minimum_size()
	label.position = badge.size / 2 - label.size / 2 + Vector2(0.0, 2.0)
	badge.position = host.get_viewport_rect().size / 2 - badge.size / 2
	badge.pivot_offset = badge.size / 2
	var k := 1.6
	badge.scale = Vector2.ONE * 0.5 * k
	var t := badge.create_tween()
	t.tween_property(badge, "scale", Vector2.ONE * 1.1 * k, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(badge, "scale", Vector2.ONE * k, 0.08)
	# (polish round 52: each number faded as it shrank, a see-through ghost under the next one: now the next number
	# replaces it at once, and the last shrinks away whole and solid as the world moves)
	if n > 1:
		t.tween_interval(STEP - 0.22)
	else:
		t.tween_interval(STEP - 0.22 - 0.12)
		t.tween_property(badge, "scale", Vector2.ONE * 0.3 * k, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(badge.queue_free)
