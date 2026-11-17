#!/usr/bin/env python3
"""World 4, Sky Pilot (FlightWorld): its level, assets/level/level4.json.

Panoramic flies his racer from airstrip to airstrip, seen from the side: six airports (the start's strip, a city, a
plateau in the mountains, a military base, a field for the emergencies, home), five legs between them. Units: as the
other worlds (the screen 640 tall at zoom 1); y grows downward, the ground is near 0, the mountains go up (negative).
- airports: x0, x1 (the runway), y (its top), kind, the name's key;
- ground: the land's top, a point every STEP units (flat on and round each runway, kept under its glide path);
- masts: radio masts (x, height): a crash;
- flocks: vultures (x, y, n): a strike sets his engine on fire;
- jets: military jets met head on (x, y, kind, pair): they show up off the right edge when he reaches x;
- cargo: a cargo plane (x, y), slow, flying left; helis: a helicopter hovering (x, y);
- storms: (x, y, width): turbulence and lightning inside;
- folk: the villagers below who shoot at him (x, kind: elder, hunter, woman, granny), men and women together,
  in the low valleys, never on a way in to a runway (they would shoot down a landing) nor under a jet or a storm;
- bobs: the Red Bobs in the sky (x, y);
- events: (x, kind): leak (the fuel leaks till he lands), gear (the gear sticks on the next approach),
  engine (the engine dies: a glide home);
- props, wrecks: what stands on the land (x, kind);
- stars: the run's score for one, two and three stars.

    python3 tools/level4.py   (then: godot --headless -s tests/flight_sim.gd)
"""
import json
import math
import random
from pathlib import Path

NEW = Path(__file__).resolve().parents[1]
STEP = 100
GLIDE = 0.2  ## the glide path's slope (FlightWorld.GLIDE)

AIRPORTS = [
	# x0, x1, y, kind, name
	(-400, 2400, 0, "strip", "W4_AP_0"),
	(11400, 14000, 0, "city", "W4_AP_1"),
	(25000, 27000, -700, "plateau", "W4_AP_2"),
	(38000, 41000, -150, "base", "W4_AP_3"),
	(51000, 53400, 0, "field", "W4_AP_4"),
	(63400, 66600, 0, "home", "W4_AP_5"),
]
END = 74000

## the land between the airports: (x, height) knots (negative: up), eased between
KNOTS = [
	(2400, 0), (4000, -60), (5200, 20), (6400, -260), (7200, -120), (8200, -40), (9600, 30), (11400, 0),
	(14000, 0), (15600, -150), (16800, -520), (17600, -300), (18800, -1050), (19600, -640), (20600, -980),
	(21600, -1250), (22400, -760), (23400, -620), (25000, -700),
	(27000, -700), (27500, -300), (28400, 60), (30000, 0), (31400, -340), (32600, -80), (34200, -200),
	(35600, 40), (38000, -150),
	(41000, -150), (42600, 0), (44000, -260), (45600, 20), (47200, -180), (48800, 30), (51000, 0),
	(53400, 0), (55000, -220), (56400, -620), (57400, -880), (58400, -420), (59600, -100), (61400, 20), (63400, 0),
	(66600, 0), (69000, -300), (71000, -700), (END, -400),
]

MAST_CLEAR = 130  ## a bob near a mast stays this far over its top ...
MAST_SPAN = 170  ## ... this far before and after it (his racer's half length and the mast's hit width) ...
CLIMB_SLOPE = 0.35  ## ... then lower by this much a unit before it (he climbs 0.45 at most: FlightWorld.PITCH_UP)
DIVE_SLOPE = 0.28  ## ... and after it (he dives 0.31 letting go: PITCH_DOWN)
BIRD_MEET = 262  ## a vulture drifts 50 u/s once he is 3200 away: it meets him (560 u/s) this far before its place
BIRD_CLEAR = 152  ## ... in a band its place's spread (30), its wobble (28), the hit (64) and a margin (30) over and under
BIRD_SPAN = 222  ## ... as wide as its wobble (40), his racer's half length (118) and the hit (64), before and after
JET_SPAN = 400  ## a jet passes him over this much of his way round where it meets him (it is 312 long, it closes
JET_CLEAR = 134  ## at 1380 u/s, he slows climbing) ... a band its wobble (24), its body (36), the hit (34), a margin (40)
CARGO_SPAN = 450  ## the cargo plane (552 long, closing at 800 u/s) ...
CARGO_CLEAR = 160  ## ... its wobble (24), body (62), the hit, a margin
HELI_SPAN = 340  ## a helicopter hovering: its sway (60), its body (128 + 48), his half length (118) ...
HELI_CLEAR = 166  ## ... its bob (34 + 10), body (48), the hit, a margin
LOW_ROOM = 200  ## a row sent under one keeps this much over the land
STORM_EXIT = 270  ## over a storm he leaves it this far over its middle (FlightBot aims at 340, leaves at 270) ...
STORM_DIVE = 0.28  ## ... diving at most this steeply after it (he dives 0.31 letting go)
GLIDE_SINK = 0.28  ## with the engine dead he sinks 0.07 a unit of way holding, 0.33 letting go: a glide row falls less
GLIDE_HOLD = 0.1  ## ... and more than this
MASTS = [(5000, 320), (7600, 330), (9000, 380), (29200, 300), (33300, 360), (36600, 340), (45000, 320), (49600, 300),
         (60600, 340)]
# (round 32: the flock at 16300 flew at -900, the height of the arc of Red Bobs at 15000 and of the climb from it to the
# row at 17200: following either flew him into it; now -700, under them)
FLOCKS = [(5600, -330, 3), (16300, -700, 3), (22500, -1150, 3), (31200, -650, 4), (43200, -500, 3), (46900, -520, 3),
          (55600, -620, 3), (61800, -460, 3)]
JETS = [
	# x, y, kind, pair
	(29600, -560, "fighter", False), (32400, -480, "delta", True), (35000, -560, "fighter", True),
	(46400, -420, "delta", False), (56800, -1200, "fighter", True),
]
CARGO = [(6900, -520), (33200, -560)]
HELIS = [(37000, -620), (41800, -560)]
STORMS = [(20800, -1500, 1600), (44200, -760, 1400), (57600, -1330, 1300)]
FOLK = [(4000, "elder"), (4160, "woman"), (17450, "hunter"), (17610, "granny"), (17770, "elder"), (30300, "woman"),
	(30460, "hunter"), (48300, "granny"), (48460, "elder")]
EVENTS = [(42200, "leak"), (47800, "gear"), (58800, "engine")]
WRECKS = [(6200, "wreck"), (17300, "jet_wreck"), (30600, "jet_wreck"), (33900, "wreck"), (36200, "jet_wreck"),
          (44800, "wreck"), (55500, "jet_wreck")]


def ease(t):
	return t * t * (3 - 2 * t)


def base_height(x):
	for (xa, ha), (xb, hb) in zip(KNOTS, KNOTS[1:]):
		if xa <= x <= xb:
			return ha + (hb - ha) * ease((x - xa) / (xb - xa))
	return KNOTS[-1][1] if x > KNOTS[-1][0] else 0


def ground():
	rng = random.Random(4)
	phase = [rng.uniform(0, 6.3) for _ in range(3)]
	pts = []
	for x in range(-2000, END + 1, STEP):
		y = base_height(x)
		y += 26 * math.sin(x / 530 + phase[0]) + 14 * math.sin(x / 210 + phase[1]) + 8 * math.sin(x / 97 + phase[2])
		for x0, x1, ay, _, _ in AIRPORTS:
			if x0 - 300 <= x <= x1 + 300:
				y = ay
			elif x0 - 4500 < x < x0:  # under the glide path, with room
				y = max(y, ay - max(0.0, (x0 - x) * GLIDE - 200))
				if x > x0 - 700:
					y = ay + (y - ay) * ease((x0 - 300 - x) / 400) if x < x0 - 300 else ay
			elif x1 < x < x1 + 3000:  # under the climb out
				y = max(y, ay - max(0.0, (x - x1) * 0.3 - 160))
				if x < x1 + 700:
					y = ay + (y - ay) * ease((x - x1 - 300) / 400) if x > x1 + 300 else ay
		pts.append([x, round(y, 1)])
	return pts


def ground_at(pts, x):
	i = int((x - pts[0][0]) // STEP)
	i = max(0, min(i, len(pts) - 2))
	(xa, ya), (xb, yb) = pts[i], pts[i + 1]
	return ya + (yb - ya) * (x - xa) / (xb - xa)


def cruise_y(pts, x):
	"""Where a pilot flies over x: CRUISE over the land and the mast tops ahead (as FlightBot)."""
	top = min(ground_at(pts, x + k) for k in range(0, 2000, 100))
	for mx, mh in MASTS:
		if x - 200 < mx < x + 1900:
			top = min(top, ground_at(pts, mx) - mh + 120)
	return top - 380


def meets():
	"""Where the things that fly meet him, as boxes (x0, x1, top, bottom) a bob must keep out of: a flock's vultures
	(each drifts BIRD_MEET towards him), a jet (and its pair), the cargo plane, a helicopter."""
	out = []
	for fx, fy, n in FLOCKS:
		xs = [fx + k * 150 - BIRD_MEET for k in range(n)]
		ys = [fy + (k % 2) * 110 - 50 for k in range(n)]
		out.append((min(xs) - BIRD_SPAN, max(xs) + BIRD_SPAN, min(ys) - BIRD_CLEAR, max(ys) + BIRD_CLEAR))
	for jx, jy, _, pair in JETS:
		out.append((jx - JET_SPAN, jx + (420 if pair else 0) + JET_SPAN, jy - JET_CLEAR,
				jy + (210 if pair else 0) + JET_CLEAR))
	for cx, cy in CARGO:
		out.append((cx - CARGO_SPAN, cx + CARGO_SPAN, cy - CARGO_CLEAR, cy + CARGO_CLEAR))
	for hx, hy in HELIS:
		out.append((hx - HELI_SPAN, hx + HELI_SPAN, hy - HELI_CLEAR, hy + HELI_CLEAR))
	return out


def bobs(pts):
	out = []
	rows = []  # each call's bobs: [first, end) in out
	def arc(x, dy, n, gap=115, bow=0.0):  # a line of them by his way (dy: under it, negative: over it), bowed
		rows.append((len(out), len(out) + n))
		for k in range(n):
			u = k / max(1, n - 1)
			bx = x + k * gap
			out.append([round(bx), round(cruise_y(pts, bx) + dy - bow * math.sin(u * math.pi))])
	def low(x, n, over=210, gap=120):  # a row low over the land: a dare
		rows.append((len(out), len(out) + n))
		for k in range(n):
			gx = x + k * gap
			out.append([round(gx), round(ground_at(pts, gx) - over)])
	def glide(ap, n=7):  # down the glide path to a runway: the way in
		rows.append((len(out), len(out) + n))
		x0, _, ay, _, _ = AIRPORTS[ap]
		for k in range(n):
			d = 2300 - k * 300
			out.append([round(x0 + 380 - d), round(ay - 62 - d * GLIDE)])
	arc(3200, 0, 7, bow=110)
	low(4700, 6)
	arc(6600, -60, 6, bow=-90)
	arc(8100, 40, 6, bow=100)
	glide(1)
	arc(15000, 0, 7, bow=120)
	arc(17200, -40, 6, bow=-90)
	arc(19000, 0, 6, bow=110)
	arc(21900, 20, 6, bow=-90)
	glide(2)
	arc(28000, 0, 7, bow=120)
	arc(30300, 160, 6, bow=-80)
	arc(31900, -20, 6, bow=120)
	low(34400, 6)
	arc(35800, 0, 6, bow=100)
	glide(3)
	arc(42600, 0, 6, bow=100)
	low(45300, 6)
	arc(47000, -30, 7, bow=120)
	arc(49200, 60, 5, bow=-60)
	glide(4)
	arc(54200, 0, 6, bow=120)
	arc(56200, -40, 6, bow=-80)
	low(59900, 5, over=240)
	arc(60800, 40, 6, bow=100)
	glide(5)
	# (the polish pass, round 31: the low row at 4700 ran through the mast at 5000, the one at 59900 ended under the
	# mast at 60600: taking them flew him into it) no bob lower than a path he can fly over a mast: MAST_CLEAR over its
	# top round it, falling away at a slope he can climb before it (CLIMB_SLOPE) and dive after it (DIVE_SLOPE)
	for b in out:
		for mx, mh in MASTS:
			dx = b[0] - mx
			if abs(dx) < 1200:
				need = ground_at(pts, mx) - mh - MAST_CLEAR + max(0, abs(dx) - MAST_SPAN) * (
					CLIMB_SLOPE if dx < 0 else DIVE_SLOPE)
				b[1] = round(min(b[1], need))
	# (the polish pass, round 40: past the storm at 20800, too near the land to pass under, he leaves it over its top;
	# the row after it and the glide's first bobs lay 300 to 500 under any dive from there, out of reach, and the
	# vultures at 22700 stood across that dive: every run took a strike there, or overflew the runway) past a storm he
	# can only leave over its top, no bob lies lower than a dive from there (STORM_EXIT over it, at STORM_DIVE)
	for sx, sy, sw in STORMS:
		if sy + 330 < min(ground_at(pts, x) for x in range(sx - sw // 2, sx + sw // 2, STEP)) - 200:
			continue  # (he can pass under it)
		ex, ey = sx + sw // 2, sy - STORM_EXIT
		for b in out:
			if b[0] > ex:
				b[1] = round(min(b[1], ey + (b[0] - ex) * STORM_DIVE))
	# (round 32: a row ran on at the height of the vultures, a jet or the cargo plane it meets: the line led into them)
	# where each meets him, a box (meets()); a bob he could not leave for over or under it in time, at the slopes he
	# flies, goes to its nearer side, the whole row the same way (round the box's top, or its bottom when that leaves
	# LOW_ROOM over the land)
	for x0, x1, top, bottom in meets():
		for r0, r1 in rows:
			row = out[r0:r1]
			over, under = [], []
			for b in row:
				d = max(0, x0 - b[0], b[0] - x1)
				up = top + d * (CLIMB_SLOPE if b[0] < x0 else DIVE_SLOPE)
				down = bottom - d * (DIVE_SLOPE if b[0] < x0 else CLIMB_SLOPE)
				if up < b[1] < down:
					over.append((b, up))
					under.append((b, down))
			if not over:
				continue
			can_under = all(y <= ground_at(pts, b[0]) - LOW_ROOM for b, y in under)
			cost = lambda moves: sum(abs(y - b[1]) for b, y in moves)
			for b, y in (under if can_under and cost(under) < cost(over) else over):
				b[1] = round(y)
	# (round 32: past the engine's death he only glides; the rows there sat 600 to 1000 under any glide from the line
	# before, out of his reach, and a glider low enough to take the low one met the mast at 60600: he cannot climb)
	# the bobs past it lie on one glide from the height the line before left him at: as steep as keeps it over every
	# vulture's box and mast ahead, then GLIDE_SINK down, and along the runway's glide path once it meets it
	ex = next(x for x, e in EVENTS if e == "engine")
	sy = max((b for b in out if b[0] < ex), key=lambda b: b[0])[1]
	tops = [(x1, top) for x0, x1, top, _ in meets() if x1 > ex]
	tops += [(mx + MAST_SPAN, ground_at(pts, mx) - mh - MAST_CLEAR) for mx, mh in MASTS if mx > ex]
	slope = min([GLIDE_SINK] + [(top - sy) / (x1 - ex) for x1, top in tops])
	assert slope >= GLIDE_HOLD, "a glide from the engine's death cannot clear what flies or stands ahead"
	last = max([x1 for x1, _ in tops] + [ex])
	x0, _, ay, _, _ = AIRPORTS[-1]
	for b in out:
		if b[0] > ex:
			y = sy + slope * (min(b[0], last) - ex) + GLIDE_SINK * max(0, b[0] - last)
			b[1] = round(min(y, ay - 62 - (x0 + 380 - b[0]) * GLIDE))
	return out


def props(pts):
	rng = random.Random(44)
	out = []
	x = -1500
	while x < END - 500:
		x += rng.randint(260, 640)
		if any(x0 - 900 <= x <= x1 + 900 for x0, x1, *_ in AIRPORTS):
			continue
		if any(abs(x - mx) < 260 for mx, _ in MASTS) or any(abs(x - wx) < 400 for wx, _ in WRECKS) \
				or any(abs(x - fx) < 240 for fx, _ in FOLK):
			continue
		h = -base_height(x)
		if h > 500:  # high up (Kabylie's crests): limestone and olive trees
			kind = rng.choice(["stones", "stones", "olive"])
		else:  # the hills round Tizi Ouzou: olive and fig trees, prickly pear hedges, donkeys, villages
			kind = rng.choices(["olive", "fig", "cactus", "stones", "donkey", "village"], [6, 2, 2, 2, 1, 1.5])[0]
		out.append([x, kind])
	for x0, x1, _, kind, _ in AIRPORTS:  # a village by each town's runway (red tile roofs on the crest)
		if kind in ("city", "field", "home"):
			out.append([x0 - 600, "village"])
	return sorted(out)


def main():
	pts = ground()
	level = {
		"airports": [{"x0": x0, "x1": x1, "y": y, "kind": k, "name": n} for x0, x1, y, k, n in AIRPORTS],
		"ground": pts,
		"step": STEP,
		"masts": [[x, h] for x, h in MASTS],
		"flocks": [list(f) for f in FLOCKS],
		"jets": [list(j) for j in JETS],
		"cargo": [list(c) for c in CARGO],
		"helis": [list(h) for h in HELIS],
		"storms": [list(s) for s in STORMS],
		"folk": [list(f) for f in FOLK],
		"bobs": bobs(pts),
		"events": [list(e) for e in EVENTS],
		"props": props(pts),
		"wrecks": [list(w) for w in WRECKS],
		"end": END,
		"stars": [600, 1300, 2000],
	}
	for m in level["masts"]:
		m.append(round(ground_at(pts, m[0]), 1))
	for w in level["wrecks"]:
		w.append(round(ground_at(pts, w[0]), 1))
	for p in level["props"]:
		p.append(round(ground_at(pts, p[0]), 1))
	out = NEW / "assets/level/level4.json"
	out.write_text(json.dumps(level, separators=(",", ":")))
	print(out, "%d ground points, %d bobs, %d props" % (len(pts), len(level["bobs"]), len(level["props"])))


if __name__ == "__main__":
	main()
