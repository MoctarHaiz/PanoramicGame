#!/usr/bin/env python3
"""World 2's level, the Moon Kingdom (assets/level/level2.txt), built from named pieces so it can be tuned and measured.

The owner, 2026-11-14: "world 2 gameplay is too similar to gameplay of world 1 and this is boring, imagine a different way
(swimming, ... fishes, dogs, big ghost ...)". World 2 is now a lake of islands at night, hunted by the Great Ghost:
- the Moon Lake (93) fills the land between the islands from the surface (row 12, the islands' grass) to the bottom: he
  plunges in and swims; a swipe down strokes him deeper, a swipe up leaps him out, the higher the deeper he was (World);
- the Great Ghost hunts him from behind the whole run: each Red Bob's light drives it back, and deep in the water it loses
  him; it takes a heart when it reaches him;
- its spirits: wisps (94) drift at him in the air, moon-fish (95) swim in shoals under the surface, ghost pikes (99) wait
  in the deep and lunge along their depth; a ring ends any of them;
- rune stones (91) a ring lights build their moon bridges (92) over the water and blast the ghost back; spirit springs
  (90) throw him high; Moon Masks (bandits) hold the islands.

The run, left to right (800 columns of 32 units; the islands' grass at row 12, the lake's bed the bottom of the window):
  0-34     Moonrise Isle: the start; a first wisp
  35-60    the First Water: a line of Red Bobs under the surface, then a dip: the first dive
  61-82    the Mask Isle: a Moon Mask; the ghost wakes behind him
  83-132   the Shoals: moon-fish near the surface, pearls deep under them; a leap out onto the next isle
  133-160  the Rune Isle: a rune stone builds a bridge over the next water and drives the ghost back
  161-200  the Bridge Water: the bridge, then wisps low over the open water (dive under them)
  201-215  the Spring Isle: a spring throws him over the next water along a high arc
  216-330  the Deep: an islet, then the long water: shoals near the top, a ghost pike in the deep, pearls between
  331-380  the Twin Masks: two Moon Masks and a wisp
  381-420  the Leaping Stones: islets to leap over from the deep, arcs of Red Bobs over each
  421-470  the second rune and its bridge
  471-540  the Wisp Isle: wisps at three heights, a Moon Mask, a brute
  541-650  the Grand Lake: shoals, two pikes, a spring islet in its middle, pearls deep and arcs high
  651-715  the Last Isle and the third rune's bridge
  716-760  the Last Water: shoals and wisps
  761-800  down the stairs to the Moon Gate (home, on world 1's ground row so the homestead stands as it does there)

    python3 tools/level2.py      -> assets/level/level2.txt
"""
from pathlib import Path

COLS, ROWS = 800, 20
TOP, SIDE, BOB = 48, 60, 84
PLAIN, LEAPER, STRONG = 96, 97, 98
SPRING, RUNE, BRIDGE = 90, 91, 92
LAKE, WISP, FISH, PIKE = 93, 94, 95, 99
TREE, TREE2, ROCK, REEDS, BUSH = 17, 41, 9, 31, 43
ISLE = 12  # the islands' grass row (the lake's surface row)
HOME_ROW = 18

g = [[-1] * COLS for _ in range(ROWS)]


def put(c, r, v):
    if 0 <= c < COLS and 0 <= r < ROWS:
        g[r][c] = v


def isle(c0, c1, row=ISLE):
    """An island: grass at `row` from c0 to c1 (inclusive), rock under it to the lake's bed."""
    for c in range(c0, c1 + 1):
        put(c, row, TOP)
        for r in range(row + 1, ROWS):
            put(c, r, SIDE)


def lake(c0, c1, row=ISLE):
    """The Moon Lake from its surface at `row` to the bed."""
    for c in range(c0, c1 + 1):
        for r in range(row, ROWS):
            put(c, r, LAKE)


def bobs(c0, c1, row, every=1):
    for c in range(c0, c1 + 1, every):
        put(c, row, BOB)


def arc(c0, rows):
    """Red Bobs along a curve: one a column, at these rows."""
    for i, r in enumerate(rows):
        if r is not None:
            put(c0 + i, r, BOB)


def curve(points, every=1):
    """Red Bobs along a smooth line through these (column, row) points, one each `every` columns (blind round j9_4, of
    the straight rows: "dead-straight lines with no risk attached; route them past the skull spirit"). A wisp drifts at
    him and meets him about 7 columns before its own, a moon-fish about 9 (2026-11-15, the bot's runs): a jump's arc is
    drawn there, its top at row 5 (his centre rises from 10 to 4)."""
    for c in range(points[0][0], points[-1][0] + 1, every):
        for (a, ra), (b, rb) in zip(points, points[1:]):
            if a <= c <= b:
                t = (c - a) / max(b - a, 1)
                r = int(ra + (rb - ra) * t * t * (3 - 2 * t) + 0.5)
                assert g[r][c] in (-1, LAKE), "a Red Bob over a spirit or a wall at %d, %d" % (c, r)
                put(c, r, BOB)
                break


def bandit(c, kind, row=ISLE):
    put(c, row - 1, kind)


def spring(c, row=ISLE):
    put(c, row, SPRING)


def rune(c, row=ISLE):
    """A rune stone standing on the grass at `row` (its foot cell is the one over the grass)."""
    put(c, row - 1, RUNE)


def bridge(c0, c1, row=ISLE):
    for c in range(c0, c1 + 1):
        put(c, row, BRIDGE)


def wisp(c, row):
    put(c, row, WISP)


def fish(c, row):
    put(c, row, FISH)


def shoal(c, row, n=3, gap=2, slant=1):
    """A shoal: `n` moon-fish in a slanting line (`slant` 0: all at `row`)."""
    for i in range(n):
        fish(c + i * gap, row + (i % 2) * slant)


def pike(c, row):
    put(c, row, PIKE)


def deco(c, kind, row=ISLE):
    put(c, row - 1, kind)


# --- 0-34 Moonrise Isle ----------------------------------------------------------------------------------------------
isle(0, 34)
bobs(12, 18, 10)
wisp(30, 10)  # the first wisp, at his head: a ring, or a jump
curve([(19, 10), (23, 5), (27, 10)])  # ... the jump's arc, where it meets him
deco(6, TREE)
deco(24, ROCK)

# --- 35-60 the First Water -------------------------------------------------------------------------------------------
lake(35, 60)
bobs(37, 44, 14)  # just under the surface: he takes them as he floats
arc(46, [15, 16, 17, 17, 16, 15])  # a dip: the first dive
bobs(53, 58, 14)

# --- 61-82 the Mask Isle (the ghost wakes at column 50) ---------------------------------------------------------------
isle(61, 82)
bobs(63, 69, 10)
bandit(78, PLAIN)
deco(72, BUSH)

# --- 83-132 the Shoals -----------------------------------------------------------------------------------------------
lake(83, 132)
# (the polish pass, 2026-11-16: a line at row 14 here, the shoal's own depth, led the novice into it: 4 of 6 lost a heart
# at 86-87. It now dives with him under the shoal's reach, onto the deep pearls)
curve([(85, 14), (88, 16), (90, 17)])
# (round 15: each first fish meets him 14 columns or more into the water; the middle shoal removed, the last moved to
# meet him at 107-111 while the Red Bob line keeps him deep)
shoal(105, 13, 4)
shoal(115, 13, 3)
curve([(95, 17), (99, 18), (109, 18), (113, 17)], 2)  # pearls deep, under the shoals (they meet him at 87-103, rows 13-15)
arc(118, [16, 15, 13, 11, 9, 8, 8, 9, 10])  # up from the deep and out: a leap onto the isle

# --- 133-160 the Rune Isle -------------------------------------------------------------------------------------------
isle(133, 160)
# His ring's line kept clear to the wisp (j9_10: "the chakram, the gems and the wisp overlap on one line, you can't read
# what is being hit"): the line he runs through at his shins, under it (an A/B judge found the isle bare with only 3:
# "a single safe coin arc over flat, even ground"), and an arc over where the wisp meets him, the reward for jumping it.
bobs(139, 146, 11)  # (up to his take-off at 147 for the arc)
rune(152)
wisp(158, 9)
deco(136, TREE2)
curve([(148, 7), (151, 4), (154, 7)])  # (a jump from 147: none on his chest's line, where the ring flies)

# --- 161-200 the Bridge Water ----------------------------------------------------------------------------------------
lake(161, 200)
bridge(161, 176)
bobs(163, 165, 10)  # along the bridge, a hop on it
curve([(166, 10), (169, 5), (172, 10)])
bobs(173, 175, 10)
curve([(163, 14), (167, 17), (173, 17), (177, 14)], 2)  # ... or a dive under it
wisp(184, 11)  # low over the water: under them
wisp(190, 11)
wisp(196, 11)
bobs(182, 198, 16, 2)

# --- 201-215 the Spring Isle -----------------------------------------------------------------------------------------
isle(201, 215)
bobs(202, 207, 10)
spring(212)
arc(213, [8, 6, 4, 3, 3, 3, 4, 5, 6, 8, 10])  # the spring's arc over the water

# --- 216-330 the Deep ------------------------------------------------------------------------------------------------
lake(216, 330)
# an islet to come down on (or past it into the water); (round 24, the j9_9 judge of the camp fire's spring: "the right
# 60% is empty sky and water with only a sliver of landing pad: make the next platform bigger") ten columns, was five
isle(229, 238)
# (round 27, the j9_10 judge of the camp fire's spring: "add a threat on the next platform beside the coin row, with a
# higher coin line for risk/reward") a wisp comes at him over the islet from past its end: his ring's line to it clear,
# the line at his shins, an arc over where it meets him (his whole spring flight to see it and throw)
# (round 47, its blind A/B: "give the second gap two real routes, a safe low line of coins and a high, bigger-value arc
# that brushes the ghost's path, instead of one coin arc that the ghost simply cuts through") the shin line runs on under
# the arc to the islet's end: ring the wisp and run on low, or leap it high (its bush moved off the line)
bobs(230, 238, 11)
# (polish round 95: was row 8. A ring flies at his chest, its box 4 units over his centre to 32 under; a wisp at row 8
# waves between 246 and 298, its box never under 316: no ring from the ground reached it, yet its wave brought it down
# onto his head. Coming off the spring tapping rings, 11 of 37 runs were stung; at row 10, on his ring's line, none)
wisp(243, 10)
curve([(234, 7), (237, 4), (240, 7)])
deco(229, BUSH)
# (the polish pass, 2026-11-16: a shoal at 244 swam under the islet's rock to meet him; kept to its water it waited at
# the islet's foot where he comes down, the wisp over him at the same time: the Deep now opens on the wisp alone)
pike(262, 17)  # in the deep: it lunges along its depth when he comes level with it
curve([(251, 15), (254, 13), (260, 13)])  # over the pike, out of its sight (it sees him within 70 units of its depth)
bobs(266, 280, 16, 2)
shoal(272, 13, 3)
arc(286, [15, 13, 11, 10, 10, 11, 13, 15])  # a leap in open water
# (round 79: at 298, row 14, its fish met him at 290-296, where the leap's arc brings him back into the water at row 15:
# the Red Bobs led him into it. Now it meets him at 302-306, once the line has taken him down to rows 17-18)
shoal(310, 13, 3)
pike(318, 15)
curve([(300, 16), (304, 18), (314, 18), (317, 17)], 2)  # under the pike's reach: it lunges along row 15
curve([(321, 14), (323, 13), (328, 13)])  # ... and up over its body to the float line (blind A/B: not through it)

# --- 331-380 the Twin Masks ------------------------------------------------------------------------------------------
isle(331, 380)
bobs(333, 340, 10)
bandit(352, PLAIN)
wisp(360, 10)  # (polish round 95: was 8, over his ring's line and down onto his head: 18 of 33 tapping runs stung)
bandit(372, LEAPER)
bobs(358, 366, 11)  # ... at his shins, his ring's line clear to the wisp (round 27's rule)
deco(344, TREE)
deco(368, ROCK)

# --- 381-420 the Leaping Stones --------------------------------------------------------------------------------------
lake(381, 420)
bobs(383, 388, 16)
isle(392, 393)  # an islet: leap over it from the deep (or climb onto it)
arc(390, [10, 8, 7, 7, 8, 10])
bobs(396, 400, 17)
isle(404, 405)
arc(402, [9, 7, 6, 6, 7, 9])
shoal(409, 16, 2)  # (was 3 at 408, row 15: they swam through the islet at 404 to meet him diving for 396-400; kept to
# this little pool they patrol its deep, under the leap)
isle(414, 415)
arc(412, [10, 8, 7, 7, 8, 10])
bobs(417, 420, 14)

# --- 421-470 the second rune and its bridge --------------------------------------------------------------------------
isle(421, 448)
bobs(423, 430, 10)
rune(440)
bandit(446, PLAIN)
lake(449, 470)
bridge(449, 462)
bobs(450, 452, 10)
curve([(453, 10), (456, 5), (459, 10)])  # a hop on the bridge
bobs(460, 462, 10)
shoal(460, 15, 4)  # (was 452: it met him under the rune's isle, through its rock; now under the bridge, after the shore)
bobs(463, 469, 14)
deco(432, BUSH)

# --- 471-540 the Wisp Isle -------------------------------------------------------------------------------------------
isle(471, 540)
bobs(473, 477, 10)
wisp(488, 10)  # head height: ring it, or jump it
curve([(478, 10), (481, 5), (484, 10)])  # ... the jump's arc, where it meets him
# (polish round 95: was row 7, "over a jump: don't jump into it", the line running under it at row 10; but its wave
# came down onto his head as he ran under it, 29 of 33 runs stung tapping rings or not, and no ring reached it. Higher
# up, at row 5, its wave went behind the HUD plates: now on his ring's line, the line at his shins)
wisp(498, 10)
bobs(489, 493, 11)
wisp(506, 10)
curve([(496, 10), (499, 5), (502, 10)])
bandit(516, PLAIN)
bobs(508, 514, 10)
bandit(532, STRONG)
wisp(524, 9)
deco(484, TREE2)
deco(526, ROCK)

# --- 541-650 the Grand Lake ------------------------------------------------------------------------------------------
lake(541, 650)
curve([(543, 14), (547, 17), (550, 18)])  # (was a line at row 14, into the shoal: the novice lost hearts at 549-550)
shoal(563, 13, 4)  # (round 15: was 556, it met him at the splash)
curve([(552, 18), (556, 18), (564, 18), (568, 15)], 2)  # a dive under the shoal, then the leap
pike(576, 16)
arc(570, [15, 13, 11, 9, 8, 8, 9, 11, 13, 15])
isle(592, 597)  # the spring islet
spring(596)
bobs(593, 595, 10)
arc(597, [7, 5, 3, 3, 3, 3, 4, 5, 7, 9, 11])
shoal(620, 14, 4)  # (was 612: it met him where the spring's arc drops him in: 3 of 6 novices hit at 602-607)
bobs(610, 624, 17, 2)
wisp(620, 11)
pike(634, 17)
bobs(628, 636, 15)
bobs(640, 648, 14)

# --- 651-715 the Last Isle and the third rune --------------------------------------------------------------------------
isle(651, 690)
bobs(653, 660, 10)
bandit(668, PLAIN)
rune(684)
lake(691, 715)
bridge(691, 705)
curve([(692, 10), (695, 5), (698, 10)])  # two hops along the bridge
curve([(699, 10), (702, 5), (705, 10)])
curve([(692, 14), (696, 18), (702, 18), (706, 14)], 2)  # ... or a dive under the shoal
shoal(707, 14, 3)  # (was 698: it met him in the isle's rock at its end; now past the dive's deepest, row 18)
deco(662, TREE)

# --- 716-760 the Last Water -------------------------------------------------------------------------------------------
lake(716, 744)
curve([(718, 14), (721, 17), (724, 17)])  # (was a line at row 14, into the shoal: 4 of 6 novices hit at 714-719)
shoal(730, 13, 3, slant=0)  # (round 15: was 724, it met him at the splash. Polish round 91: was 4 fish slanting to
# row 14: the lower ones reached a row over the Red Bob line at 17 and the fourth met him at 730 as he floated up after
# his second dive: 3 of 4 swims following the Red Bobs with two swipes down were stung; now 3 fish level at row 13)
wisp(732, 10)  # (polish round 91: was 11, its flame over the shoal's fish: a purple smear; now clear over the water)
bobs(728, 740, 17, 2)
arc(738, [15, 13, 11, 10, 10, 11])
isle(745, 760)
bobs(747, 752, 10)
bandit(765, PLAIN, 15)  # (on the step down, not at his landing: tests/fair.gd)

# --- 761-800 down to the Moon Gate ------------------------------------------------------------------------------------
isle(761, 766, 15)
isle(767, 800, HOME_ROW)
bobs(762, 766, 13)

out = Path(__file__).resolve().parents[1] / "assets/level/level2.txt"
out.write_text("!moon\n" + "\n".join(",".join(str(v) for v in row) for row in g) + "\n")
count = lambda *ids: sum(sum(row.count(i) for i in ids) for row in g)
print("%s: %d Red Bobs, %d bandits, %d wisps, %d fish, %d pikes, %d springs, %d rune stones, %d bridge cells" % (
    out.name, count(BOB), count(PLAIN, LEAPER, STRONG), count(WISP), count(FISH), count(PIKE), count(SPRING), count(RUNE),
    count(BRIDGE)))
