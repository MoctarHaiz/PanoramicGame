class_name CampView
extends Node2D
## The camp fires along the way (World.camps(); the owner, 2026-11-15: "allow a way to let users be able to win. it
## is too hard"): each a hearth of embers until he runs past it; then it flares up and burns, its flame on the way home lights
## (Hud), and a run that ends after it goes on from there (CONTINUE). The home's own fire and its art (HomeView.Fire),
## which both worlds load already: no new picture.

const SCALE := 1.7  # (the home's fire is 2.0: this one stands on the lane behind him)
const BACK := 6.0  # units behind the walking line, on the turf of a lone top
# (the recording review of 2026-11-20, second look: a run that goes on from a camp starts where he was saved, a step
# past the camp's column, and he waited on the start card standing right in front of its fire, a flame's tip over his
# shoulder: the fire burns a step behind the column, and he starts beside it)
# (third look, on film: one step back left the fire half hidden behind his back leg, his ring and his scarf: it burns
# a full stance behind him, wherever the ground runs flat that far)
const BEHIND: Array[float] = [112.0, 80.0, 44.0]  # units before the camp's column: the first with one flat top under it

var world: World
var built := false
var _fires: Array = []


func _init(w: World) -> void:
	world = w
	name = &"Camps"


## Lays a fire at each camp's column, on the top he runs on there; `lane` (TerrainView.lane_top) puts it back on
## the painted ground as the props stand.
func build(solid: Callable, lane: Callable) -> void:
	built = true
	var cols := world.camps()
	for i in cols.size():
		var c: int = cols[i]
		var r := 1
		while r < Level.ROWS - 1 and not (solid.call(c, r) and not solid.call(c, r - 1)):
			r += 1
		var back := PropView.LANE_BACK if lane.is_valid() and lane.call(c, r) else BACK
		var f := HomeView.Fire.new()
		var at := (c + 0.5) * Level.TILE
		for step: float in BEHIND:
			var flat := true
			for k in range(int(floor((at - step) / Level.TILE)) - 1, c):
				if not solid.call(k, r) or solid.call(k, r - 1):
					flat = false
					break
			if flat:
				at -= step
				break
		f.position = Vector2(at, r * Level.TILE - back)
		f.scale = Vector2(SCALE, SCALE)
		f.lit = i <= world.camp  # (a run gone on from a camp: the fires behind him burn)
		add_child(f)
		_fires.append(f)
	world.camp_lit.connect(_on_lit)


func _on_lit(i: int) -> void:
	if i < 0 or i >= _fires.size():
		return
	var f: HomeView.Fire = _fires[i]
	f.lit = true
	f.flare = 1.0
	f.flare_up()
	var t := f.create_tween()
	t.tween_property(f, "flare", 0.0, 1.6)
	# (blind round j9_1 asked for the notice by the flames, j9_2 for it under the HUD: it shows under the way home's
	# bar, where the camp fire's flame is lit too: Hud._camp_lit)
