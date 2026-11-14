#!/usr/bin/env python3
"""World 2's level, the Moon Kingdom (assets/level/level2.txt), built from named pieces so it can be tuned and measured
(the owner, 2026-11-14: "change the whole gameplay, the whole world, the element, the placement ... a new world which is
very good to play"). World 2's own elements (World, Level: the "!moon" line): spirit springs (90) that throw him into a
moon-leap, rune stones (91) a ring lights, and the moon bridges (92) they build; Moon Masks (plain bandits there) blink.

The run, left to right (800 columns of 32 units; the ground at row 18, the vine over row 0):
  0-95     Moonrise Plain: a first spring lifts him to the vine through a rising arc of Red Bobs; a first Moon Mask
  95-160   the first rune bridge, over a dry ditch (a miss costs the bridge's Red Bobs and a climb out, not the run)
  160-260  the Moon Wall: twelve tiles of rock no jump clears; the spring before it does; Moon Masks behind it
  262-330  the Drowned Ruins: a lake under the vine, granite pinnacles; a spring at its shore lifts him up
  331-420  a rune bridge over the water; a Moon Mask waits on the far bank and crosses once it is built
  420-520  the Ruin Terraces: stone steps up to a spring that throws him to the vine
  520-640  the Starlit Lake: the long crossing on the vine, pinnacles, a spring on one of their tops
  640-700  Twin Runes: two bridges in quick rhythm
  700-765  the last fight: Moon Masks, a leaper, a brute
  765-800  home (the Moon Gate)

    python3 tools/level2.py      -> assets/level/level2.txt
"""
from pathlib import Path

COLS, ROWS = 800, 20
TOP, SIDE, BOB = 48, 60, 84
PLAIN, LEAPER, STRONG = 96, 97, 98
SPRING, RUNE, BRIDGE = 90, 91, 92
TREE, TREE2, ROCK, REEDS, BUSH = 17, 41, 9, 31, 43
GROUND = 18

g = [[-1] * COLS for _ in range(ROWS)]


def put(c, r, v):
    if 0 <= c < COLS and 0 <= r < ROWS:
        g[r][c] = v


def ground(c0, c1, row=GROUND):
    """Grass at `row` from c0 to c1 (inclusive), rock under it to the bottom."""
    for c in range(c0, c1 + 1):
        put(c, row, TOP)
        for r in range(row + 1, ROWS):
            put(c, r, SIDE)


def ledge(c0, c1, row):
    """A slab one cell thick in the air: grass on rock."""
    for c in range(c0, c1 + 1):
        put(c, row, TOP)
        put(c, row + 1, SIDE)


def pole(c, row):
    """A pinnacle one cell wide from the bottom up to `row` (drawn as a painted granite pinnacle in water)."""
    ground(c, c, row)


def bobs(c0, c1, row, every=1):
    for c in range(c0, c1 + 1, every):
        put(c, row, BOB)


def arc(c0, rows):
    """Red Bobs along a curve: one a column, at these rows."""
    for i, r in enumerate(rows):
        put(c0 + i, r, BOB)


def bandit(c, kind, row=GROUND):
    put(c, row - 1, kind)


def spring(c, row=GROUND):
    put(c, row, SPRING)


def rune(c, row=GROUND):
    """A rune stone standing on the grass at `row` (its foot cell is the one over the grass)."""
    put(c, row - 1, RUNE)


def bridge(c0, c1, row):
    for c in range(c0, c1 + 1):
        put(c, row, BRIDGE)


def deco(c, kind, row=GROUND):
    put(c, row - 1, kind)


# --- 0-95 Moonrise Plain ---------------------------------------------------------------------------------------------
ground(0, 95)
bobs(10, 18, 15)
spring(26)  # the first spring: up to the vine through a rising arc
arc(27, [14, 12, 10, 8, 6, 5, 4, 3, 3, 3])
bobs(38, 50, 3)  # along the vine: stay up for them
deco(8, TREE)
deco(44, ROCK)
bandit(78, PLAIN)  # the first Moon Mask (met once he is down from the vine): its eyes flare, then it blinks forward
bobs(54, 60, 15)
deco(76, BUSH)
bandit(93, LEAPER)

# --- 95-160 the first rune bridge, over a dry ditch -----------------------------------------------------------------
ground(96, 118, 17)
rune(112, 17)
ground(119, 127, 19)  # the ditch's floor (a miss: down into it, a climb out the far side)
bridge(119, 127, 17)
bobs(120, 126, 15)
ground(128, 160, 17)
deco(140, REEDS, 17)

# --- 160-260 the Moon Wall -------------------------------------------------------------------------------------------
ground(161, 199)
bandit(184, STRONG)  # (met on the flat, not as he steps down from the ditch's far bank)
spring(195)  # no jump clears the wall: the spring does
arc(196, [13, 10, 8, 6, 5, 4])
ground(200, 214, 6)  # twelve tiles of rock
bobs(203, 212, 4)
ground(215, 260)
bobs(218, 226, 15)
bandit(244, PLAIN)  # (met after he is down from the wall: a bandit meets him ~15 columns before where it starts)
deco(230, TREE2)
bandit(256, PLAIN)

# --- 262-330 the Drowned Ruins: a lake under the vine -----------------------------------------------------------------
spring(257)  # (on the plain before it: up to the vine)
arc(258, [12, 8, 5, 3])
for c in range(270, 330, 12):
    pole(c, 6)
bobs(264, 326, 3, 2)
arc(300, [5, 5])
deco(259, REEDS)

# --- 331-420 a rune bridge over the water ----------------------------------------------------------------------------
ground(331, 350)
ground(351, 368, 16)
rune(362, 16)
bridge(369, 380, 16)
bobs(370, 379, 14)
ground(381, 400, 16)
bandit(394, PLAIN, 16)  # waits on the far bank: it crosses once the bridge is built
ground(401, 428)
deco(410, TREE)
bandit(428, LEAPER)

# --- 420-520 the Ruin Terraces ---------------------------------------------------------------------------------------
ground(429, 440, 15)
ground(441, 452, 12)
bobs(442, 450, 10)
ground(453, 466, 9)
spring(466, 9)  # on the top terrace's edge: up to the vine (mid-terrace, an arc of Red Bobs after it drew a hop over it:
# he landed past it and dropped to the plain, the vine's line lost; nothing to hop for before it now)
ground(467, 520)
bobs(469, 502, 3, 3)  # along the vine over the plain (a hop off the terrace reaches the first two at most)
bandit(504, PLAIN)  # (met after he is down from the vine: at 499 its blow came 0.78 s after the landing, tests/fair.gd)
bandit(511, STRONG)
deco(495, ROCK)

# --- 520-640 the Starlit Lake ----------------------------------------------------------------------------------------
spring(517)
arc(518, [12, 7, 4])
for c in range(528, 640, 14):
    pole(c, 6)
spring(570, 6)  # on a pinnacle's top: a dropped hero is thrown back up to the vine
bobs(522, 636, 3, 2)
arc(584, [6, 6, 6])
arc(612, [5, 4, 5])

# --- 640-700 Twin Runes ----------------------------------------------------------------------------------------------
ground(641, 650)
ground(651, 662, 17)
rune(657, 17)
bridge(663, 670, 17)
bobs(664, 669, 15)
ground(671, 678, 17)
rune(675, 17)
bridge(679, 688, 17)
bobs(680, 687, 15)
ground(689, 700, 17)

# --- 700-765 the last fight ------------------------------------------------------------------------------------------
ground(701, 800)
bandit(728, PLAIN)  # (met after he is down from the bridges' bank)
bobs(718, 726, 15)
bandit(740, PLAIN)
bandit(752, LEAPER)
bandit(763, STRONG)
deco(722, TREE2)

out = Path(__file__).resolve().parents[1] / "assets/level/level2.txt"
out.write_text("!moon\n" + "\n".join(",".join(str(v) for v in row) for row in g) + "\n")
n = sum(row.count(BOB) for row in g)
print("%s: %d Red Bobs, %d bandits, %d springs, %d rune stones, %d bridge cells" % (
    out.name, n, sum(row.count(PLAIN) + row.count(LEAPER) + row.count(STRONG) for row in g),
    sum(row.count(SPRING) for row in g), sum(row.count(RUNE) for row in g), sum(row.count(BRIDGE) for row in g)))
