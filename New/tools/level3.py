#!/usr/bin/env python3
"""World 3, the Star Weave (OrbitWorld): its level, assets/level/level3.json.

Sky-stones (x, y, radius, kind) from the home stone on the left to the Sun Gate on the right, in four constellations:
rings of stones round the space a loop of threads can close on. Three of them hold an ANCESTOR, a sleeping great star
only a woven loop round it wakes (the run's three stars); star-beads hang along the leaps between the stones and in
clusters inside the rings (a loop takes those). Star-eaters crawl on some stones (w: their way round and pace).
Kinds: home (the start), grass, beads, moon (he runs faster on it), drum (it throws his leap further), dying (it fades
in half the time), gate (the Sun Gate: the end).

    python3 tools/level3.py   (then: godot --headless -s tests/orbit_reach.gd, the leaps each stone can make)
"""
import json
import math
from pathlib import Path

NEW = Path(__file__).resolve().parents[1]

STONES = [
	# x, y, r, kind
	(0, 0, 135, "home"),        # 0  the start
	(560, -260, 105, "grass"),  # 1  constellation 1: the first loop (0, 1, 2) round the first ancestor
	(600, 330, 110, "beads"),   # 2
	(1150, 0, 100, "drum"),     # 3  the way on
	(1650, -330, 110, "moon"),  # 4  constellation 2: round the second ancestor, star-eaters on two stones
	(2200, -50, 120, "grass"),  # 5
	(1750, 380, 105, "beads"),  # 6
	(2750, -350, 100, "grass"), # 7  the way on
	(3250, -100, 95, "dying"),  # 8  constellation 3: a quick ring, beads only
	(3300, -650, 105, "moon"),  # 9
	(3800, -420, 110, "beads"), # 10
	(4300, -150, 110, "grass"), # 11 constellation 4: five stones round the third ancestor
	(4800, -500, 105, "moon"),  # 12
	(5350, -250, 120, "beads"), # 13
	(5200, 300, 100, "drum"),   # 14
	(4700, 280, 105, "grass"),  # 15
	(5950, 0, 150, "gate"),     # 16 the Sun Gate
]

ANCESTORS = [(387, 23), (1850, 0), (4950, -40)]

BEASTS = [
	# stone, angle (radians, 0 right, clockwise), way and pace
	(5, 0.0, 1.0), (6, math.pi, -1.0),
	(9, -1.0, 1.0), (10, 2.0, -1.0),
	(12, 0.5, 1.0), (13, -2.5, -1.2), (15, 1.5, 1.0),
]

## leaps the star-beads hang along: (from, to, beads)
LEAPS = [(0, 1, 5), (1, 2, 4), (2, 0, 4), (2, 3, 5), (3, 4, 5), (4, 5, 5), (5, 6, 4), (6, 3, 4), (5, 7, 5),
         (7, 9, 4), (9, 10, 4), (10, 8, 4), (8, 7, 3), (10, 11, 5), (11, 12, 5), (12, 13, 5), (13, 14, 4),
         (14, 15, 4), (15, 11, 3), (13, 16, 5)]
## rings of beads round the inside of a constellation (a loop round them takes them): middle, radius, beads
RINGS = [((387, 23), 95, 6), ((1850, 0), 110, 8), ((3450, -390), 90, 7), ((4950, -40), 120, 10)]
LIFT = 150.0  ## units the middle of a leap's beads bows out from the straight line between the two stones


def leap_beads(a, b, n):
	ax, ay, ar, _ = STONES[a]
	bx, by, br, _ = STONES[b]
	dx, dy = bx - ax, by - ay
	d = math.hypot(dx, dy)
	ux, uy = dx / d, dy / d
	# from just off A's surface to just off B's, bowed away from the level's middle line (up if above it)
	p0 = (ax + ux * (ar + 120), ay + uy * (ar + 120))
	p1 = (bx - ux * (br + 120), by - uy * (br + 120))
	nx, ny = uy, -ux  # a normal
	mid_y = (ay + by) / 2
	if (mid_y + ny * 10) > mid_y and ny > 0:
		nx, ny = -nx, -ny
	out = []
	for i in range(n):
		t = (i + 0.5) / n
		x = p0[0] + (p1[0] - p0[0]) * t
		y = p0[1] + (p1[1] - p0[1]) * t
		bow = 4 * t * (1 - t) * LIFT * 0.5
		out.append([round(x + nx * bow, 1), round(y + ny * bow, 1)])
	return out


def ring_beads(mid, radius, n):
	return [[round(mid[0] + radius * math.cos(2 * math.pi * i / n + 0.3), 1),
	         round(mid[1] + radius * math.sin(2 * math.pi * i / n + 0.3), 1)] for i in range(n)]


def main():
	beads = []
	for a, b, n in LEAPS:
		beads += leap_beads(a, b, n)
	for mid, radius, n in RINGS:
		beads += ring_beads(mid, radius, n)
	level = {
		"stones": [{"x": x, "y": y, "r": r, "kind": k} for x, y, r, k in STONES],
		"beads": beads,
		"ancestors": [list(a) for a in ANCESTORS],
		"beasts": [{"stone": s, "a": a, "w": w} for s, a, w in BEASTS],
		"start": 0,
		"gate": len(STONES) - 1,
	}
	out = NEW / "assets/level/level3.json"
	out.write_text(json.dumps(level, indent=0))
	print("%s: %d stones, %d beads, %d ancestors, %d star-eaters" % (out.name, len(STONES), len(beads),
	      len(ANCESTORS), len(BEASTS)))


if __name__ == "__main__":
	main()
