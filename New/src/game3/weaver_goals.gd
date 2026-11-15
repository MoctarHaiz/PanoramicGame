class_name WeaverGoals
extends RefCounted
## World 3's goals: the WEAVER'S RANK. Three goals at a time, each a thing to do in one run (weave 3 loops, banish 2
## star-eaters, reach the Sun Gate without losing a star ...). A goal once met stays met (Save.goals_mask_3); all
## three met, the rank goes up (Save.goals_rank_3) and the next three are harder. The judges: "no reason to play
## again", "no missions, no goals per run".

## The sets, rank by rank: [kind, n]; after the last, round again, each n grown by GROW (per round).
const SETS := [
	[[&"loops", 2], [&"banish", 2], [&"beads", 40]],
	[[&"streak", 2], [&"wake", 2], [&"score", 300]],
	[[&"loops", 3], [&"gate", 0], [&"beads", 60]],
	[[&"streak", 3], [&"banish", 4], [&"fast", 60]],
	[[&"wake", 3], [&"score", 500], [&"flawless", 0]],
	[[&"loops", 4], [&"streak", 4], [&"beads", 80]],
]
const GROW := {&"loops": 1, &"banish": 2, &"beads": 10, &"streak": 1, &"wake": 0, &"score": 200, &"fast": -5,
		&"gate": 0, &"flawless": 0}
const MET := Color("5ff0e4")  ## a met goal's bead
## the goals only a finished run can meet (the others are met as they happen, and told then)
const AT_END: Array[StringName] = [&"gate", &"fast", &"flawless"]


## The three goals of `rank` (0 the first): [[kind, n], ...].
static func set_for(rank: int) -> Array:
	var base: Array = SETS[rank % SETS.size()]
	var round_ := rank / SETS.size()
	var out := []
	for g: Array in base:
		var n: int = g[1] + int(GROW[g[0]]) * round_
		if g[0] == &"fast":
			n = maxi(n, 40)
		elif g[0] == &"wake":
			n = mini(n, 3)
		elif g[0] == &"beads":
			n = mini(n, 110)
		out.append([g[0], n])
	return out


## Whether this run (`w`, running or over) meets `goal`.
static func met(goal: Array, w: OrbitWorld) -> bool:
	var n: int = goal[1]
	var won := w.state == OrbitWorld.State.WON
	match goal[0]:
		&"loops":
			return w.woven.size() >= n
		&"banish":
			return w.knocked >= n
		&"beads":
			return w.beads_got >= n
		&"streak":
			return w.best_streak >= n
		&"wake":
			return w.stars() >= n
		&"score":
			return w.score >= n
		&"gate":
			return won
		&"fast":
			return won and w.time <= float(n)
		&"flawless":
			return won and w.lights == OrbitWorld.LIGHTS
	return false


## What it asks, in the player's language.
static func text(goal: Array) -> String:
	return TranslationServer.translate("W3_GOAL_" + String(goal[0]).to_upper()).format([goal[1]])


## One goal's line: its bead (ticked when met; `pop` its size) and its words, `at` the bead's left, on the words'
## baseline.
static func draw_row(c: CanvasItem, at: Vector2, text: String, done: bool, size: int, pop := 1.0, a := 1.0) -> void:
	var b := at + Vector2(12.0, -size * 0.36)
	if done:
		BeadArt.shiny(c, b, 13.0 * pop, Color(MET, a))
		var tick := PackedVector2Array([b + Vector2(-6, 0) * pop, b + Vector2(-1, 5) * pop, b + Vector2(7, -6) * pop])
		c.draw_polyline(tick, Color(OrbitHud.INK, a), 4.0, true)
	else:
		BeadArt.dot(c, b, 13.0, Color(OrbitHud.INK, a))
		c.draw_arc(b, 10.0, 0.0, TAU, 24, Color(0.75, 0.68, 1.0, 0.9 * a), 3.0, true)
	var f: Font = Ui.font_strong
	var col := Color(0.62, 0.95, 0.9) if done else Color("fff1d6")
	c.draw_string_outline(f, at + Vector2(34.0, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 10, Color(OrbitHud.INK, a))
	c.draw_string(f, at + Vector2(34.0, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(col, a))
