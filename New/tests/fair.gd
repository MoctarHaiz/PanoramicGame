extends SceneTree
## How fair the level's bandits and water are, measured on the rules (for the gameplay review; not part of the suite):
##   Godot --headless --path . -s tests/fair.gd -- [--level=FILE] [--fresh=on] [--jumps=off] [--tap=N] [--out=FILE.json]
## A bot plays the level with no bandit in it; its input is kept in build/qa, keyed on the level's ground (moving a
## bandit keeps it; --fresh=on plays it again). That run is then played again:
## - with the level's bandits, him never answering and never dying: for each bandit, when it is first on screen, when and
##   where its blow reaches him (on the ground, in the air, climbing, on the vine; how long after he landed), and its
##   answer window: the ticks before that at which a player who starts to answer then, a ring at once and one every `tap`
##   ticks after it, takes no blow from it (one ring reaching it is not an answer: a plain one takes two, a leaper leaps
##   the first and comes on). A blow with a short window, or one that lands in the air or just after a landing, is one
##   the player could not answer;
## - alone: for each jump, the take-off window (the ticks at which a jump still lands him where the bot's did) and how long
##   he has been on the ground when it closes: a narrow window soon after a landing is water as the owner put it: "juste after whe the hero jumps".
## --level=FILE: that file as the level (tests/level_pack.gd). --jumps=off: the bandits only. --out: the numbers as JSON too.

const LevelPack := preload("res://tests/level_pack.gd")
const ANSWER_LOOK := 160  ## ticks an answer is followed
var tap := 10  ## ticks between a player's rings: four a second (--tap=N: another pace)
const RING_EVERY := 2  ## an answer is tried every so many ticks
const BACK := 44  ## ticks before the bot's take-off a jump is tried from, and after it
const ON := 24
const SHORT := 16  ## ticks (0.4 s): a window under it can't be answered; under twice it, it is tight


func _initialize() -> void:
	var a := {}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--") and "=" in arg:
			a[arg.substr(2, arg.find("=") - 2)] = arg.substr(arg.find("=") + 1)
	if a.has("level"):
		LevelPack.use(a.level)
	tap = int(a.get("tap", tap))
	var inputs := _path(a.get("fresh", "off") == "on")
	var out := {"bandits": _bandits(inputs), "jumps": _jumps(inputs) if a.get("jumps", "on") == "on" else []}
	if a.has("out"):
		var f := FileAccess.open(a.out, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(out, "\t"))
	quit()


## The bot's input on each tick of a run with no bandit in the level ({tick: [actions]}; "end": how it ended).
func _path(fresh: bool) -> Dictionary:
	var level := Level.load_default()
	var path := "res://build/qa/path_%d.json" % hash(level.kinds)  # (kinds: where the bandits start is not in them)
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) and not fresh else null
	var inputs := {}
	if data is Dictionary:
		for t: String in data.inputs:
			var actions: Array[StringName] = []
			for action: String in data.inputs[t]:
				actions.append(StringName(action))
			inputs[int(t)] = actions
		print("path: %s (kept)" % data.end)
		return inputs
	var w := World.new(level, false)
	var bot := Bot.new(1)
	bot.steps = false  # (he stays at the left of the window, as a player who never swipes right: the most warning)
	var t0 := Time.get_ticks_msec()
	while w.state == World.State.RUNNING and w.ticks < 9000:
		bot.act(w)
		if not w._actions.is_empty():
			inputs[w.ticks] = w._actions.duplicate()
		w.tick()
	var end := "%s %s at col %d, %.1f s" % [World.State.keys()[w.state], w.death_reason, int((w.scroll + w.x) / Level.TILE), w.ticks * World.TICK]
	print("path: %s (played in %d s)" % [end, (Time.get_ticks_msec() - t0) / 1000])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/qa"))
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"inputs": inputs, "end": end}))
	return inputs


## (world 2) Its rune stones lit and their bridges built from the start: the replays don't throw the bot's rings (the
## path's rings were all thrown at rune stones, as it had no bandit), and he crosses where the bot did.
static func _lit(w: World) -> World:
	for cell: Vector2i in w.level.bridges:
		w.level.build_bridge(cell.x, cell.y)
	w.lit_runes = w.level.runes.duplicate()
	return w


static func _act(w: World, inputs: Dictionary) -> void:
	for action: StringName in inputs.get(w.ticks, []):
		match action:
			&"jump": w.jump()
			&"down": w.down()
			&"right": w.step_forward()


static func _doing(w: World) -> String:
	return "vine" if w.hanging else "climb" if w.climbing else "ground" if w.on_ground else "air"


static func _col(w: World) -> int:
	return int((w.scroll + w.x) / Level.TILE)


## Every bandit against the bot's run: one row each (see the top of the file).
func _bandits(inputs: Dictionary) -> Array:
	var w := _lit(World.new())
	var rows := {}
	for b in w.bandits:
		rows[b.id] = {"id": b.id, "col": int(b.x / Level.TILE), "kind": "strong" if b.strong else "leaps" if b.jumper else "plain",
				"placed": not b.gone, "wake": -1, "wake_col": -1, "wake_doing": "", "touch": -1, "touch_col": -1, "touch_doing": "",
				"since_land": -1, "window": 0, "first_ring": -1, "held": -1, "end": "", "dy": 0.0}
	var last_land := [0]
	w.landed.connect(func() -> void: last_land[0] = w.ticks)
	while w.state == World.State.RUNNING and w.ticks < 9000:
		_act(w, inputs)
		w.lives = 99
		w.mercy = 0
		w.tick()
		var live := false
		for b in w.bandits:
			var row: Dictionary = rows[b.id]
			if not row.placed or not b.active or row.end != "":
				continue
			if row.wake < 0:
				row.wake = w.ticks
				row.wake_col = _col(w)
				row.wake_doing = _doing(w)
			if b.holding and row.held < 0:
				row.held = int(b.x / Level.TILE)
			if b.touched_hero and row.touch < 0:
				row.touch = w.ticks
				row.touch_col = _col(w)
				row.touch_doing = _doing(w)
				row.since_land = w.ticks - last_land[0]
				row.dy = (b.y + World.BANDIT_SIZE.y / 2) - (w.y + World.HERO_SIZE.y / 2)
			if b.gone:
				row.end = "gone at col %d" % int(b.x / Level.TILE)
			elif row.touch < 0:
				live = true
		if live and w.ticks % RING_EVERY == 0:
			for id: int in _answered(w, inputs):
				var row: Dictionary = rows[id]
				if row.touch < 0:
					row.window += RING_EVERY
					if row.first_ring < 0:
						row.first_ring = w.ticks - row.wake
	var list := rows.values()
	list.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.col < q.col)
	print("\nbandit | start | kind   | seen at (he is)   | blow at (he is)          | after landing | answer window | verdict")
	var count := {"fair": 0, "tight": 0, "UNFAIR": 0, "no blow": 0, "not placed": 0}
	for row: Dictionary in list:
		row.verdict = _verdict(row)
		count[row.verdict] += 1
		if not row.placed:
			continue
		var blow := "none (%s)" % ("holds at col %d" % row.held if row.held >= 0 and row.end == "" else row.end if row.end != "" else "runs on")
		if row.touch >= 0:
			blow = "col %3d %-6s dy %+4.0f%s" % [row.touch_col, row.touch_doing, row.dy, " (holding)" if row.held >= 0 else ""]
		print("%6d | %5d | %-6s | col %3d %-6s    | %-24s | %-13s | %4.2f s        | %s" % [row.id, row.col, row.kind, row.wake_col,
				row.wake_doing, blow, "%.2f s" % (row.since_land * World.TICK) if row.touch >= 0 else "", row.window * World.TICK, row.verdict])
	print("bandits: %d placed of %d; %s" % [list.size() - count["not placed"], list.size(), count])
	return list


static func _verdict(row: Dictionary) -> String:
	if not row.placed:
		return "not placed"
	if row.touch < 0:
		return "no blow"
	if row.window < SHORT or row.touch_doing != "ground" or row.since_land < SHORT:
		return "UNFAIR"
	return "tight" if row.window < SHORT * 2 or row.since_land < SHORT * 2 else "fair"


## The bandits in play now whose blow never reaches him if the player starts to answer now: a ring now and one every
## `tap` ticks until none of them is left. (2026-11-13: it counted a ring that reached a bandit or made it leap. A bandit
## that leapt a ring then fell into the ground and was thrown back by the wall rule, so every leaper and strong one
## measured fair on its first ring; with that rule closed they leap it and come on, as they should.)
func _answered(w: World, inputs: Dictionary) -> Array:
	var c := w.clone()
	var mine: Array[World.Bandit] = []
	for b in c.bandits:
		if b.active and not b.gone and not b.touched_hero:
			mine.append(b)
	for t in ANSWER_LOOK:
		_act(c, inputs)
		if t % tap == 0:
			c.throw()
		c.lives = 99
		c.mercy = 0
		c.tick()
		var open := false
		for b in mine:
			open = open or not (b.gone or b.touched_hero)
		if not open or c.state != World.State.RUNNING:
			break
	var saved := []
	for b in mine:
		if not b.touched_hero:
			saved.append(b.id)
	return saved


## Every jump of the bot's run, alone in the level: its take-off window and the ground he had before it.
func _jumps(inputs: Dictionary) -> Array:
	var level := Level.load_default()
	var w := _lit(World.new(level, false))
	var before: Array[World] = []  # the world before each of the last BACK ticks
	var events := [false, false]  # jumped, landed on this tick
	w.jumped.connect(func() -> void: events[0] = true)
	w.landed.connect(func() -> void: events[1] = true)
	var last_land := 0
	var open: Dictionary = {}  # the jump in the air
	var vine := false  # he has hung since he last stood: his drop is no take-off (he lets go when he likes)
	var rows := []
	while w.state == World.State.RUNNING and w.ticks < 9000:
		before.append(w.clone())
		if before.size() > BACK + 1:
			before.pop_front()
		events[0] = false
		events[1] = false
		var was_blocked := w.blocked
		var from := Vector2i(_col(w), roundi((w.y + World.HERO_SIZE.y / 2) / Level.TILE))
		_act(w, inputs)
		w.tick()
		if events[1]:
			if not open.is_empty() and not open.blocked:
				var to := Vector2i(_col(w), roundi((w.y + World.HERO_SIZE.y / 2) / Level.TILE))
				rows.append(_window(open, to, level))
			open = {}
			vine = false
			last_land = w.ticks
		if events[0]:  # (after the landing: a jump asked in the air leaves the ground on the tick he lands)
			if not open.is_empty():
				open.second = w.ticks - 1 - open.tick  # the bot's second jump, in the air
			elif not vine:
				open = {"tick": w.ticks - 1, "col": from.x, "row": from.y, "blocked": was_blocked, "on_ground": last_land,
						"before": before.duplicate(), "second": -1}
		if w.hanging:
			open = {}  # (onto the vine: no landing to miss)
			vine = true
	print("\njump from (col,row) -> lands (col,row) | water under | take-off window        | on the ground before it closes | verdict")
	var hard := 0
	for row: Dictionary in rows:
		if not row.water:
			continue
		hard += int(row.verdict != "fair")
		print("  (%3d,%2d) -> (%3d,%2d)              | %-11s | %2d ticks (%.2f s) %+d..%+d | %.2f s                         | %s" % [
				row.col, row.row, row.to_col, row.to_row, "yes", row.window, row.window * World.TICK, row.early, row.late,
				row.ground * World.TICK, row.verdict])
	print("jumps over water: %d, not fair: %d" % [rows.filter(func(r: Dictionary) -> bool: return r.water).size(), hard])
	return rows


## A jump's window: at which ticks round the bot's take-off a jump (and nothing else, or with the bot's second jump as
## long after it) lands him on the same ground: on it or on its edge (his body is a column wide either side of his middle).
func _window(jump: Dictionary, to: Vector2i, level: Level) -> Dictionary:
	var first := to.x  # the first column of the ground he landed on
	while first > 0 and level.kind_at(first - 1, to.y) == Level.Kind.TOP:
		first -= 1
	var water := false
	for c in range(jump.col + 1, to.x):
		var solid := false
		for r in range(mini(jump.row, to.y), Level.ROWS):
			if level.kind_at(c, r) in [Level.Kind.TOP, Level.Kind.SIDE]:
				solid = true
		water = water or not solid
	var states: Array = jump.before
	var good := []
	for k in range(-mini(BACK, states.size() - 1), ON + 1):
		for second: int in ([-1, jump.second] if jump.second >= 0 else [-1]):
			var at := _lands(states[states.size() - 1 + mini(k, 0)], maxi(k, 0), second)
			# (a jump asked for in the air is kept JUMP_BUFFER ticks: one made earlier than that only lands him where he was)
			if at.y == to.y and at.x >= first - 1:
				good.append(k)
				break
	var row := {"col": jump.col, "row": jump.row, "to_col": to.x, "to_row": to.y, "water": water, "window": good.size(),
			"early": good[0] if good else 0, "late": good[-1] if good else 0,
			"ground": (jump.tick + (good[-1] if good else 0)) - jump.on_ground}
	row.verdict = "UNFAIR" if row.window < 6 else "tight" if row.window < 10 or row.ground < SHORT else "fair"
	return row


## Where he lands (column, row; -1: nowhere alive) jumping `later` ticks after `state`, and again `second` ticks after
## that if it is not -1.
func _lands(state: World, later: int, second: int) -> Vector2i:
	var c: World = state.clone()
	for t in later:  # later than the bot: he runs on first
		c.tick()
		if c.state != World.State.RUNNING or c.hanging:
			return Vector2i(-1, -1)
	var landed := [Vector2i(-1, -1)]
	c.landed.connect(func() -> void:
		if landed[0].x < 0:
			landed[0] = Vector2i(_col(c), roundi((c.y + World.HERO_SIZE.y / 2) / Level.TILE)))
	c.jump()
	for t in 70:
		if t == second and t > 0:
			c.jump()
		c.tick()
		if landed[0].x >= 0 or c.state != World.State.RUNNING or c.hanging:
			break
	return landed[0] if c.state == World.State.RUNNING else Vector2i(-1, -1)
