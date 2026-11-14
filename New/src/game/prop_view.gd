@tool
class_name PropView
extends Node2D
## Props standing on the ground (tools/art/props.py, tools/art/trees.py), behind the runners and
## under the grass blades of the ground (WorldView adds this before TerrainView):
##   - each 2017 decoration of the map becomes a new prop (DECOR), placed by its anchor cell;
##   - long grass runs get a few low rocks, shrubs and aloes, from a fixed hash of the column, set a
##     little into the grass and a shade darker, so they read as standing back from the path;
##   - reeds stand in the water against each bank and at the foot of each pole in a pool (a
##     shoreline, instead of water cut square against the soil).
## Drawing only: nothing here is solid.
## Round 3: built a chunk of columns at a time as the camera gets there (ensure(), build_ahead()), each
## chunk one canvas item drawing its pictures (it was 400 sprites made when the level opened); reeds
## are mirrored in the water under them.

const DIR := "res://assets/art/world/"
## 2017 tile id -> [picture, where its foot goes in the cell (in cells, from the top left),
## drawn height in units (0: the picture's own size)]. Only one id of a multi-tile object anchors it.
const DECOR := {
	17: [&"tree_acacia_3", Vector2(1, 1), 150.0],  # tree (ids 5, 6, 17, 18)
	41: [&"tree_acacia_1", Vector2(1, 1), 140.0],  # tree (ids 29, 30, 41, 42)
	8: [&"prop_stump", Vector2(0.5, 1), 0.0],  # trunk
	7: [&"prop_aloe", Vector2(0.5, 1), 64.0],  # mushrooms
	19: [&"prop_aloe", Vector2(0.5, 1), 56.0],
	9: [&"prop_rock_a", Vector2(1, 1), 0.0],  # boulder (ids 9, 10)
	31: [&"prop_reeds", Vector2(1, 1), 0.0],  # bushes (pairs 31-32, 33-34, 43-44, 45-46)
	33: [&"prop_reeds", Vector2(1, 1), 0.0],
	43: [&"prop_bush_a", Vector2(1, 1), 0.0],
	45: [&"prop_reeds", Vector2(1, 1), 0.0],
}
## Dressing for grass runs: picture, weight, height range (units; 0 = own size).
const DRESSING := [
	[&"prop_rock_b", 3.0, 0.0],
	[&"prop_bush_b", 2.5, 0.0],
	[&"prop_rock_a", 1.5, 0.0],
	[&"prop_bush_a", 1.5, 0.0],
	[&"prop_aloe", 1.5, 52.0],
]
const ACACIAS: Array[StringName] = [&"tree_acacia_1", &"tree_acacia_2", &"tree_acacia_3", &"tree_acacia_4",
		&"tree_acacia_5", &"tree_acacia_6"]
const SINK := 5.0  ## dressing stands this far into the grass band
## (round 24) On the painted ground (TerrainView.lane_top) a prop stands this far up the picture from the walking line:
## at the ground's far edge (29.5 units up), its foot behind the edge's fringe (WorldView draws the ground's far half
## over the props), where the runners' feet never are (on the walking line it stood on the worn track).
const LANE_BACK := 25.0
const HOME_COL := 765  ## the homestead has its own composition from here
const CHUNK := 16  ## columns per chunk (as TerrainView)
const REFLECT := Color(0.42, 0.58, 0.68, 0.42)  ## a reed's reflection in the pool (round 3)

var _tex := {}
var _tree_anchor := {}  # tree picture -> x of its trunk (tools/art/trees.py)
var _items := []  # the props of the chunk being built: [[texture, rect, colour], ...]
var _built := {}  # first column of each chunk built so far -> true
var _first_col := 0
var _end_col := 0
var _level: Level
var _solid: Callable
var _dressing_total := 0.0
var _ink: ShaderMaterial  # round 21: the props' material (it clears the band round his hands)
var lane := Callable()  # TerrainView.lane_top, once the ground is built (WorldView)


class Chunk extends Node2D:
	## Pictures drawn once (Godot keeps the commands until a redraw).
	var items := []  # [texture, rect (a negative size mirrors), colour]

	func _draw() -> void:
		for it: Array in items:
			draw_texture_rect(it[0], it[1], false, it[2])


func build(level: Level, solid: Callable, first_col: int, end_col: int) -> void:
	var ink := ShaderMaterial.new()  # round 5: inked like the hero (ink.gdshader)
	ink.shader = preload("res://src/game/ink.gdshader")
	material = ink
	_ink = ink
	_level = level
	_solid = solid
	_first_col = first_col
	_end_col = end_col
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Worlds.art("tree_info.json")))
	for name: String in info:
		_tree_anchor[StringName(name)] = float(info[name].anchor_x)
	for d: Array in DRESSING:
		_dressing_total += d[1]


## Round 21 (the judges, j17: "a sapling lines up with his forward hand: he carries a twig"): running on the
## ground, the band where his arms and hands are drawn (from his back to his forward hand's reach, from his
## shoulders to his waist) is kept clear of the props behind him (ink.gdshader fades them there, softly), in level
## units: the trees of the map are the only props that reach it (the dressing stands lower).
func _process(_delta: float) -> void:
	if not _ink:
		return
	var view := get_parent().get_parent() if get_parent() else null
	var w: Variant = view.get("world") if view else null
	if not (w is World):
		return
	var world := w as World
	var box := Vector4.ZERO
	if world.on_ground and not world.hanging and not world.climbing:
		var p := world.draw_hero()
		var feet := p.y + World.HERO_SIZE.y / 2.0
		var x := p.x + world.draw_scroll()
		box = Vector4(x - 40.0, feet - 158.0, x + 78.0, feet - 72.0)
	_ink.set_shader_parameter(&"clear", box)


## The props standing in columns c0 .. c1 - 1 (anchored there).
func _scan(c0: int, c1: int) -> void:
	for c in range(maxi(c0, 0), mini(c1, Level.COLS)):
		for r in Level.ROWS:
			var id := _level.id_at(c, r)
			if DECOR.has(id):
				var d: Array = DECOR[id]
				var foot: Vector2 = (Vector2(c, r) + d[1]) * Level.TILE
				foot.y -= _back(floori(foot.x / Level.TILE - 0.01), r + 1, 0.0)
				var pic: StringName = d[0]
				var height: float = d[2]
				var tint := Color.WHITE
				if _tree_anchor.has(pic):  # round 19 ("identical stamps"): each map tree its own acacia, size and shade
					pic = ACACIAS[_hash(c, r + 17, ACACIAS.size())]
					height *= 0.84 + 0.32 * _hash(c, r + 19, 100) / 100.0
					var v := 0.88 + 0.2 * _hash(c, r + 23, 100) / 100.0
					var warm := (_hash(c, r + 29, 100) / 100.0 - 0.5) * 0.12
					tint = Color(v + warm, v, v - warm)
				_add(pic, foot, height, _hash(c, r, 2) == 0, tint)
	_bank_reeds(_level, c0, c1)
	_far_shore(_level, c0, c1)
	for c in range(maxi(c0, _first_col + 2), mini(c1, mini(_end_col, HOME_COL))):
		for r in range(1, Level.ROWS):
			if not _dress_here(_level, _solid, c, r):
				continue
			var pick := float(_hash(c, r + 3, 1000)) / 1000.0 * _dressing_total
			for d: Array in DRESSING:
				pick -= d[1]
				if pick <= 0.0:
					var x := (c + 0.5) * Level.TILE + float(_hash(c, r + 5, 17)) - 8.0
					var shade := 0.82 + float(_hash(c, r + 9, 10)) * 0.01
					_add(d[0], Vector2(x, r * Level.TILE - _back(c, r, -SINK)), d[2], _hash(c, r + 7, 2) == 0,
							Color(shade, shade * 0.97, shade * 0.98))
					break


## Reeds in the water against every bank and pole: where solid ground meets a pool at the surface
## row, one clump (most of the time) standing a little out in the water, its foot under the surface.
func _bank_reeds(level: Level, first_col: int, end_col: int) -> void:
	var r := Level.ROWS - 2  # the pools' surface row
	for c in range(maxi(first_col, 0), mini(end_col, Level.COLS)):
		var k := level.kind_at(c, r)
		if k != Level.Kind.TOP and k != Level.Kind.SIDE:
			continue
		for side: int in [-1, 1]:
			if level.kind_at(c + side, r) != Level.Kind.WATER or _hash(c, side + 5, 10) < 2:
				continue
			var x := (c + 0.5 + side * 0.5) * Level.TILE + side * (5.0 + _hash(c, side + 7, 6))
			var height := 40.0 + _hash(c, side + 9, 18)
			_add(&"prop_reeds", Vector2(x, r * Level.TILE + 16.0), height, side < 0, Color(0.92, 0.94, 0.9))
			# its reflection: upside down under the surface, in the water's colours
			_add(&"prop_reeds", Vector2(x, r * Level.TILE + 6.0), -height * 0.7, side < 0, REFLECT)
		# round 6: rocks heaped at the foot of a pole standing in the pool
		if level.kind_at(c - 1, r) == Level.Kind.WATER and level.kind_at(c + 1, r) == Level.Kind.WATER:
			_add(&"prop_rock_a", Vector2((c + 0.5) * Level.TILE - 15.0, r * Level.TILE + 12.0), 20.0 + _hash(c, 3, 8), false,
					Color(0.82, 0.78, 0.76))
			_add(&"prop_rock_b", Vector2((c + 0.5) * Level.TILE + 17.0, r * Level.TILE + 11.0), 14.0 + _hash(c, 4, 6), true,
					Color(0.8, 0.76, 0.74))


## Blind round 12 ("a flat water strip with a ruled edge"): the water's far shore is no ruled line: low reeds, bushes
## and rocks stand along it, behind its inked lip, smaller than the path's (they are across the water), in clumps with
## open shore between them.
func _far_shore(level: Level, first_col: int, end_col: int) -> void:
	var r := Level.ROWS - 2
	for c in range(maxi(first_col, 0), mini(end_col, Level.COLS)):
		if level.kind_at(c, r) != Level.Kind.WATER or _hash(c / 3, 41, 10) >= 6:
			continue
		for i in 1 + _hash(c, 42, 2):
			var pick := _hash(c, 43 + i, 10)
			var pic: StringName = &"prop_reeds" if pick < 5 else (&"prop_bush_b" if pick < 8 else &"prop_rock_b")
			var height := (24.0 + _hash(c, 45 + i, 18)) * (1.0 if pick < 5 else 0.62)
			var x := (c + 0.5) * Level.TILE + float(_hash(c, 47 + i, 29)) - 14.0
			var v := 0.86 + 0.05 * _hash(c, 49 + i, 3)
			_add(pic, Vector2(x, r * Level.TILE + 6.0), height, _hash(c, 51 + i, 2) == 0, Color(v, v * 0.98, v * 0.95))


## How far up from the walking line a prop on the top at (c, r) stands: LANE_BACK on the painted ground, `other` on
## the turf of a stack or a lone cell.
func _back(c: int, r: int, other: float) -> float:
	return LANE_BACK if lane.is_valid() and lane.call(c, r) else other


## A grass top in the middle of a run of at least 6, not under Red Bobs, about one in eight.
func _dress_here(level: Level, solid: Callable, c: int, r: int) -> bool:
	if not solid.call(c, r) or solid.call(c, r - 1) or level.kind_at(c, r) != Level.Kind.TOP:
		return false
	if _hash(c, r, 100) >= 13:
		return false
	for dc in range(-3, 4):
		if not solid.call(c + dc, r) or solid.call(c + dc, r - 1):
			return false
	for dr in range(1, 4):
		if level.kind_at(c, r - dr) == Level.Kind.BOB:
			return false
	return true


## A picture standing with its foot at `foot` (level units), `height` units tall (0: its own size; less
## than 0: upside down, hanging from `foot`: a reflection), kept for its chunk.
func _add(name: StringName, foot: Vector2, height: float, flip: bool, colour: Color) -> void:
	if not _tex.has(name):
		_tex[name] = load(Worlds.art(String(name) + ".png"))
	var tex: Texture2D = _tex[name]
	var k := 0.5 if height == 0.0 else absf(height) / tex.get_height()  # pictures are 2 px per unit
	var size := tex.get_size() * k
	var ax: float = _tree_anchor.get(name, tex.get_width() / 2.0) * k
	var rect := Rect2(foot.x - ax, foot.y - size.y, size.x, size.y)
	if flip:  # a negative width mirrors the picture in place (round 19: trees too, about their trunk)
		rect.position.x = foot.x - (size.x - ax)
		rect.size.x = -rect.size.x
	if height < 0.0:  # upside down under the foot (a negative height mirrors the picture in place)
		rect = Rect2(rect.position.x, foot.y, rect.size.x, -size.y)
	_items.append([tex, rect, colour])


## Draws the chunks of props between level x0 and x1 (units) not drawn yet (and one chunk either side:
## trees reach past their column).
func ensure(x0: float, x1: float) -> void:
	var c := _first_col + maxi(floori((x0 / Level.TILE - _first_col) / CHUNK) - 1, 0) * CHUNK
	while c < _end_col and c * Level.TILE < x1 + CHUNK * Level.TILE:
		_build_chunk(c)
		c += CHUNK


## Draws the next chunk not drawn yet after level x (units), if any: a frame's share of the work.
func build_ahead(x: float) -> void:
	var c := _first_col + floori((x / Level.TILE - _first_col) / CHUNK) * CHUNK
	while c < _end_col:
		if not _built.has(c):
			_build_chunk(c)
			return
		c += CHUNK


func _build_chunk(c0: int) -> void:
	if _built.has(c0):
		return
	_built[c0] = true
	_items = []
	_scan(c0, mini(c0 + CHUNK, _end_col))
	if _items.is_empty():
		return
	var chunk := Chunk.new()
	chunk.items = _items
	chunk.use_parent_material = true  # (the ink round each prop)
	add_child(chunk)


static func _hash(a: int, b: int, n: int) -> int:
	var h := (a * 73856093) ^ (b * 83492791) ^ 0x27d4eb2d
	h = (h ^ (h >> 15)) * 2246822519
	return posmod(h ^ (h >> 13), n)
