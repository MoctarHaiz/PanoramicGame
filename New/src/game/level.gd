@tool
class_name Level
extends RefCounted
## The map of the 2017 game: 800 columns by 20 rows of 32-unit tiles (Old/.../res/raw/level.csv,
## kept as assets/level/level.txt so Godot doesn't import it as translations). Tile ids index the
## 12-column tile set; what each id does comes from the old Tile.java.

const TILE := 32.0
const COLS := 800
const ROWS := 20
const WIDTH := COLS * TILE  # 25,600 units
const HEIGHT := ROWS * TILE  # 640 units
const PATH := "res://assets/level/level.txt"
const WATER_TOP := 4  ## old waterTop: the surface of a pool
const WATER_BODY := 16  ## old water under the surface (drawn only)
## New (the user, 2026-11-13: "propper positionning of the bandits in the whole world"): a cell that says a bandit starts
## here, on the grass under it: a plain one, one that leaps over a ring coming at it, a strong one (it leaps rings too).
## Drawn by nothing and solid for nothing, as every id over 85; painted in the level editor.
const BANDIT := 96
const BANDIT_LEAPS := 97
const BANDIT_STRONG := 98
## World 2, the Moon Kingdom (2026-11-14: the owner, "change the whole gameplay, the whole world, the element, the
## placement"), its own elements, in a level that says "!moon" on a line of its own (moon = true; world 1 has none):
const SPRING := 90  ## a spirit spring: a rune slab in the grass (a grass top as solid as any): it throws him into a moon-leap
const RUNE := 91  ## a rune stone (its foot cell: it stands 3 cells tall on the grass under it): a ring that strikes it lights it (solid for nothing)
const BRIDGE := 92  ## a cell of a moon bridge: nothing until the rune stone before it is lit, then a grass top
## World 2's lake and its spirits (2026-11-14, the owner: "world 2 gameplay is too similar to world 1 ... swimming, fishes,
## big ghost ... imagine a different way"): the Moon Lake fills the land between its islands from the surface down to the
## bottom of the play window, and he swims in it (World: swimming). Its cells hold nothing; its top cell in a column is the
## surface. The spirits start where their cell is (drawn by nothing, solid for nothing, as the bandits' cells):
const LAKE := 93  ## a cell of the Moon Lake's water
const WISP := 94  ## a wisp, a little spirit light of the Great Ghost: it drifts at him over land and water
const FISH := 95  ## a moon-fish of a shoal, under the water
const PIKE := 99  ## a ghost pike: it waits in the deep and lunges along its depth when he comes level with it

enum Kind {
	NONE,   ## empty (ids -1, 0 and 86+)
	TOP,    ## grass top: Panoramic and the bandits land on it (old type tileGrass1)
	SIDE,   ## wall: blocks the scrolling (old tileGrass2 and tileGrass3)
	WATER,  ## water surface: nothing holds you (old waterTop)
	BOB,    ## a Red Bob to collect (old bubble1 and bubble2)
	DECOR,  ## drawn only: water below the surface, trees, mushrooms, signs, crates, grass
	LAKE,   ## (world 2) the Moon Lake's water: he swims in it
}

var ids := PackedInt32Array()
var kinds := PackedByteArray()
var bobs_total := 0
## New: where the level's bandits start, by column: [column, row, id] for each bandit cell. Empty in a level with none:
## World then places them as the 2017 game did, one every 16 columns.
var spawns: Array = []
var moon := false  ## World 2's rules (the "!moon" line)
var springs: Array[Vector2i] = []  ## where its spirit springs are (cells)
var runes: Array[Vector2i] = []  ## its rune stones, left to right
var bridges: Array[Vector2i] = []  ## its bridges' cells, left to right
var spirits: Array = []  ## its wisps, fish and pikes: [column, row, id], left to right
## The Moon Lake's surface row in each column (its top LAKE cell), or -1 where there is no lake.
var lake_rows := PackedInt32Array()


## The level of the world being played (Worlds.level_path(): world 1's, PATH, unless world 2 is chosen).
static func load_default() -> Level:
	var level := Level.new()
	level.parse(FileAccess.get_file_as_string(Worlds.level_path()))
	return level


static func kind_of(id: int) -> Kind:
	if id == SPRING:
		return Kind.TOP
	if id == RUNE:
		return Kind.DECOR
	if id == LAKE:
		return Kind.LAKE
	if id <= 0 or id > 85:
		return Kind.NONE
	if id <= 3 or id in [22, 24, 28] or (id >= 37 and id <= 39) or (id >= 48 and id <= 59):
		return Kind.TOP
	if id in [13, 14, 15, 25, 26, 27] or (id >= 60 and id <= 83):
		return Kind.SIDE
	if id == 4:
		return Kind.WATER
	if id == 84 or id == 85:
		return Kind.BOB
	return Kind.DECOR


func parse(text: String) -> void:
	ids.resize(COLS * ROWS)
	ids.fill(-1)
	kinds.resize(COLS * ROWS)
	kinds.fill(Kind.NONE)
	spawns = []
	springs.clear()
	runes.clear()
	bridges.clear()
	spirits = []
	moon = false
	var row := 0
	for line in text.split("\n", false):
		if line.strip_edges() == "!moon":
			moon = true
		if line.begins_with("!") or row >= ROWS:
			continue
		var col := 0
		for cell in line.split(","):
			if cell.is_empty() or col >= COLS:
				continue
			var id := cell.to_int()
			if not moon and id > 85 and (id < BANDIT or id > BANDIT_STRONG):
				# (2026-11-15) the 2017 map's row of ids 88 to 95 in the long river drew nothing, but world 2's
				# springs, runes, bridges, lake and spirits took those ids: world 1 had ledges and wisps in its river
				id = -1
			ids[row * COLS + col] = id
			kinds[row * COLS + col] = kind_of(id)
			if id >= BANDIT and id <= BANDIT_STRONG:
				spawns.append([col, row, id])
			elif id == SPRING:
				springs.append(Vector2i(col, row))
			elif id == RUNE:
				runes.append(Vector2i(col, row))
			elif id == BRIDGE:
				bridges.append(Vector2i(col, row))
			elif id in [WISP, FISH, PIKE]:
				spirits.append([col, row, id])
			col += 1
		row += 1
	for list: Array[Vector2i] in [springs, runes, bridges]:
		list.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x or (a.x == b.x and a.y < b.y))
	spawns.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	spirits.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	lake_rows.resize(COLS)
	lake_rows.fill(-1)
	for c in COLS:
		for r in ROWS:
			if kinds[r * COLS + c] == Kind.LAKE:
				# (a moon bridge's cell over the water stands on its surface: built, he climbs onto it from the water)
				lake_rows[c] = r - 1 if r > 0 and ids[(r - 1) * COLS + c] == BRIDGE else r
				break
	_flood_pits()
	bobs_total = kinds.count(Kind.BOB)


## New: in 2017 some pits were bare holes (under the stairs, between the pillars, the long stretch
## after them): the savanna painted behind them read as ground at the height of the real ground, so
## a deadly drop looked safe. Every pit is now a pool, like the others: the same holes to fall
## through, now plain to see (water holds nothing either).
func _flood_pits() -> void:
	for c in COLS:
		var surface := (ROWS - 2) * COLS + c
		var bottom := (ROWS - 1) * COLS + c
		if kinds[surface] != Kind.NONE or kinds[bottom] in [Kind.TOP, Kind.SIDE, Kind.LAKE]:
			continue
		ids[surface] = WATER_TOP
		kinds[surface] = Kind.WATER
		if kinds[bottom] == Kind.NONE:
			ids[bottom] = WATER_BODY
			kinds[bottom] = kind_of(WATER_BODY)


## (world 2) The Moon Lake's surface row in column `col`, or -1.
func lake_row(col: int) -> int:
	if col < 0 or col >= COLS or lake_rows.is_empty():
		return -1
	return lake_rows[col]


func id_at(col: int, row: int) -> int:
	if col < 0 or col >= COLS or row < 0 or row >= ROWS:
		return -1
	return ids[row * COLS + col]


func kind_at(col: int, row: int) -> int:
	if col < 0 or col >= COLS or row < 0 or row >= ROWS:
		return Kind.NONE
	return kinds[row * COLS + col]


## (world 2) a bridge's cell is built: a grass top from now on (its id stays BRIDGE: the views draw it as a slab).
func build_bridge(col: int, row: int) -> void:
	kinds[row * COLS + col] = Kind.TOP


## A collected Red Bob disappears from the map.
func clear(col: int, row: int) -> void:
	ids[row * COLS + col] = -1
	kinds[row * COLS + col] = Kind.NONE


func copy() -> Level:
	var l := Level.new()
	l.ids = ids.duplicate()
	l.kinds = kinds.duplicate()
	l.bobs_total = bobs_total
	l.spawns = spawns  # (never changed after parse(): shared)
	l.moon = moon
	l.springs = springs  # (the same: shared)
	l.runes = runes
	l.bridges = bridges
	l.spirits = spirits
	l.lake_rows = lake_rows
	return l
