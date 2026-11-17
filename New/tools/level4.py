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
MASTS = [(5000, 320), (7600, 330), (9000, 380), (29200, 300), (33300, 360), (36600, 340), (45000, 320), (49600, 300),
         (60600, 340)]
FLOCKS = [(5600, -330, 3), (16300, -900, 3), (22700, -1450, 3), (31200, -650, 4), (43200, -500, 3), (46900, -520, 3),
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


def bobs(pts):
	out = []
	def arc(x, dy, n, gap=115, bow=0.0):  # a line of them by his way (dy: under it, negative: over it), bowed
		for k in range(n):
			u = k / max(1, n - 1)
			bx = x + k * gap
			out.append([round(bx), round(cruise_y(pts, bx) + dy - bow * math.sin(u * math.pi))])
	def low(x, n, over=210, gap=120):  # a row low over the land: a dare
		for k in range(n):
			gx = x + k * gap
			out.append([round(gx), round(ground_at(pts, gx) - over)])
	def glide(ap, n=7):  # down the glide path to a runway: the way in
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
	arc(22300, 20, 6, bow=-90)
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
		y0 = b[1]
		for mx, mh in MASTS:
			dx = b[0] - mx
			if abs(dx) < 1200:
				need = ground_at(pts, mx) - mh - MAST_CLEAR + max(0, abs(dx) - MAST_SPAN) * (
					CLIMB_SLOPE if dx < 0 else DIVE_SLOPE)
				b[1] = round(min(b[1], need))
		if b[1] == y0:
			continue
		# ... and one lifted so is not lifted into a vulture's way: one met drifts BIRD_MEET towards him; in its band
		# (BIRD_CLEAR over or under where it meets him) the bob goes over it, the same slopes round it
		for fx, fy, n in FLOCKS:
			for k in range(n):
				cx, cy = fx + k * 150 - BIRD_MEET, fy + (k % 2) * 110 - 50
				dx = b[0] - cx
				need = cy - BIRD_CLEAR + max(0, abs(dx) - BIRD_SPAN) * (CLIMB_SLOPE if dx < 0 else DIVE_SLOPE)
				if abs(dx) < BIRD_SPAN + 200 and need < b[1] < cy + BIRD_CLEAR:
					b[1] = round(need)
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
