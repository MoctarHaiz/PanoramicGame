class_name StarButton
extends JuicyButton
## World 3's own button (the owner: "COMPLETELY different ... user interface": not the other worlds' red brush and
## brass plates): a night-blue plate, round or a pill, lit from above, ringed with glass beads (the main one's
## gold, turning slowly round it like a thread through a needle), its word or glyph in cream on ink. An off
## toggle's beads go dim and its glyph grey.

const INK := Color("120a24")
const NIGHT_TOP := Color("3b2878")
const NIGHT_LOW := Color("1b0f3d")
const MAIN_TOP := Color("5a3a9c")
const MAIN_LOW := Color("2a1660")
const GOLD := Color("ffd36b")
const CREAM := Color("fff1d6")
const RIM := 5.0  ## the ink round it

var caption := ""
var main := false
var dim := false
var glyph: BoldIcon
var _spin := 0.0


static func make(text: String, icon_name: String, size_px: Vector2, is_main := false) -> StarButton:
	var b := StarButton.new()
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # (BeadArt's beads)
	b.caption = text
	b.main = is_main
	b.custom_minimum_size = size_px
	b.size = size_px
	var empty := StyleBoxEmpty.new()
	for st: StringName in [&"normal", &"hover", &"pressed", &"focus", &"disabled", &"hover_pressed"]:
		b.add_theme_stylebox_override(st, empty)
	if icon_name != "":
		b.glyph = Ui.bold_icon(icon_name, size_px.y * (0.36 if text != "" else 0.44), CREAM, INK)
		b.glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(b.glyph)
	if text != "":  # (a longer caption, French: the pill grows to hold it, never the words out past its end)
		var need := Ui.font_slant.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size_px.y * 0.4)).x + size_px.y * 0.5
		if b.glyph:
			need += size_px.y * 0.32 + size_px.y * 0.36 + 10.0
		if need > size_px.x:
			b.custom_minimum_size.x = need
			b.size.x = need
	b.resized.connect(b._place_glyph)
	b._place_glyph()
	return b


func _ready() -> void:
	super._ready()
	set_process(true)


func _process(delta: float) -> void:
	super._process(delta)
	_spin += delta * (0.05 if main else 0.0)
	if main:
		queue_redraw()


func set_dim(on: bool) -> void:
	dim = on
	if glyph:
		glyph.modulate = Color(0.55, 0.5, 0.7) if on else Color.WHITE
	queue_redraw()


func _place_glyph() -> void:
	if not glyph:
		return
	var gs := glyph.get_combined_minimum_size()
	if gs == Vector2.ZERO:
		gs = glyph.size
	var x := (size.x - gs.x) * 0.5
	if caption != "":
		x = size.y * 0.32
	glyph.position = Vector2(x, (size.y - gs.y) * 0.5 - 2.0)


## The plate's outline, inset by `inset` (round: a circle; long: a pill).
func outline(inset: float, n := 48) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var r := size.y * 0.5 - inset
	if size.x <= size.y * 1.15:
		for k in n:
			pts.append(size * 0.5 + Vector2.from_angle(TAU * k / n) * r)
		return pts
	var left := Vector2(size.y * 0.5, size.y * 0.5)
	var right := Vector2(size.x - size.y * 0.5, size.y * 0.5)
	var half := n / 2
	for k in half + 1:
		pts.append(right + Vector2.from_angle(-PI / 2.0 + PI * k / half) * r)
	for k in half + 1:
		pts.append(left + Vector2.from_angle(PI / 2.0 + PI * k / half) * r)
	return pts


func _draw() -> void:
	var outer := outline(0.0)
	# its shadow, the ink round it, the face lit from above
	var shadow := PackedVector2Array()
	for p in outer:
		shadow.append(p + Vector2(0, 6))
	draw_colored_polygon(shadow, Color(0.02, 0.0, 0.08, 0.55))
	draw_colored_polygon(outer, INK)
	var face := outline(RIM)
	var cols := PackedColorArray()
	var top := MAIN_TOP if main else NIGHT_TOP
	var low := MAIN_LOW if main else NIGHT_LOW
	if dim:
		top = top.darkened(0.35)
		low = low.darkened(0.35)
	for p in face:
		cols.append(top.lerp(low, clampf(p.y / size.y, 0.0, 1.0)))
	draw_polygon(face, cols)
	# a soft sheen on its upper half
	var sheen := PackedVector2Array()
	for p in outline(RIM + 6.0):
		if p.y < size.y * 0.42:
			sheen.append(p)
	if sheen.size() > 2:
		draw_colored_polygon(sheen, Color(1, 1, 1, 0.07))
	_beads()
	if caption != "":
		var f: Font = Ui.font_slant
		var fs := int(size.y * 0.4)
		var w := f.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var x := (size.x - w) * 0.5
		if glyph:
			x = maxf(x, size.y * 0.32 + glyph.size.x + 10.0)
		var at := Vector2(x, size.y * 0.5 + fs * 0.36)
		draw_string_outline(f, at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 10, INK)
		draw_string(f, at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, GOLD if main else CREAM)


## The ring of beads on its rim: evenly along the outline, the main one's turning.
func _beads() -> void:
	var path := outline(RIM * 0.5, 96)
	var total := 0.0
	for k in path.size():
		total += path[k].distance_to(path[(k + 1) % path.size()])
	var r := 3.4 if size.y < 90.0 else 4.2
	var n := maxi(8, int(total / (r * 3.4)))
	var step := total / n
	var shift := fposmod(_spin * total, step)
	var k := 0
	var walked := 0.0
	var next := shift
	var i := 0
	while k < n and i < path.size() * 2:
		var a := path[i % path.size()]
		var b := path[(i + 1) % path.size()]
		var seg := a.distance_to(b)
		while next <= walked + seg and k < n:
			var p := a.lerp(b, (next - walked) / maxf(seg, 0.001))
			var tone: Color = GOLD if main else OrbitView.BEAD_TONES[k % OrbitView.BEAD_TONES.size()]
			if dim:
				tone = Color(0.36, 0.32, 0.5)
			BeadArt.shiny(self, p, r + 1.4, tone, 0.55 if not dim else 0.2)
			k += 1
			next += step
		walked += seg
		i += 1
