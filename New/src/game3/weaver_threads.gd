class_name WeaverThreads
extends RefCounted
## World 3's LONG THREAD: every star-bead he gathers, in any run, won or lost, is strung on it for good
## (Save.string_3). Each time the string is long enough his thread gets a new pattern of beads: the thread he lays in
## the sky is worn in it from then on (at once, mid-run). The end screens show the string filling with the run's
## beads and the next pattern to win (the judges: "no meta, no next unlock, nothing to collect").

## The patterns, in the order they are won: three tones in turn along the thread (soft: the night stays calm).
const TONES: Array = [
	[Color("fff4dc"), Color("fff4dc"), Color("ffd36b")],  # pearl and gold (his first)
	[Color("fff4dc"), Color("a9c4ff"), Color("a9c4ff")],  # moonlight
	[Color("f2e6ff"), Color("c7a4ff"), Color("f2e6ff")],  # violet dusk
	[Color("ffe7b8"), Color("ffb56b"), Color("ffe7b8")],  # sunrise
	[Color("fff0f2"), Color("ffb8c8"), Color("ffb8c8")],  # rose quartz
	[Color("fff4dc"), Color("7d8cff"), Color("ffd36b")],  # night sky
]
const BASE := 60  ## the beads the second pattern costs, less STEP ...
const STEP := 40  ## ... each one costing this many more than the last


## The string's length at which pattern `k` is won (0 for the first: his from the start).
static func at(k: int) -> int:
	var n := 0
	for j in range(1, k + 1):
		n += BASE + STEP * j
	return n


## How many patterns a string of `total` beads has won (1 at least).
static func count(total: int) -> int:
	var k := 1
	while k < TONES.size() and total >= at(k):
		k += 1
	return k


## The pattern worn with a string of `total` beads: the newest won.
static func worn(total: int) -> int:
	return count(total) - 1


static func tones(k: int) -> Array:
	return TONES[clampi(k, 0, TONES.size() - 1)]


static func name(k: int) -> String:
	return TranslationServer.translate("W3_THREAD_%d" % clampi(k, 0, TONES.size() - 1))


## A strand of pattern `k` from `a` to `b`: a fine string, `n` beads on it, a gentle wave (`wave` units).
static func draw_strand(c: CanvasItem, a: Vector2, b: Vector2, k: int, n: int, r: float, wave := 8.0, alpha := 1.0) -> void:
	var t := tones(k)
	var pts := PackedVector2Array()
	var d := (b - a)
	var side := Vector2(-d.y, d.x).normalized()
	for j in n:
		var u := j / float(n - 1)
		pts.append(a + d * u + side * sin(u * TAU * 1.5) * wave)
	c.draw_polyline(pts, Color(0.06, 0.03, 0.14, 0.7 * alpha), 4.0, true)
	c.draw_polyline(pts, Color(t[0], 0.5 * alpha), 2.0, true)
	for j in n:
		BeadArt.shiny(c, pts[j], r, Color(t[j % 3], alpha), 0.75)
