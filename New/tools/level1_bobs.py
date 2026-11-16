#!/usr/bin/env python3
"""World 1's Red Bob routes (the owner, 2026-11-15: "do the best level of all the mobile games ... the gameplay should be
neat"; blind round 9's judge, of the fights: "the lane is a flat strip with one enemy and no pickups").

Adds to assets/level/level.txt, on empty cells only (run again, it adds nothing):
- an arc over each pool and each gap between the long pool's stepping ledges, on the path of his jump (a jump spans
  about 4.5 columns and lifts his middle from row 16 to 9.5 over the ground, tests: World.jump; his body is 2 columns
  wide and 4 rows tall, so a bob within about 2 rows of his middle is his): the bobs say where to jump and pay a
  well-timed one;
- a prize behind each bandit that waits on the low ground: a short hump of bobs just past its cell, his once it is
  knocked out (nothing is added where Red Bobs, water or a wall are already there);
- strings of 3 under the vine from the pinnacles to the river's far bank, taken hanging (the polish pass, round 11).

    python3 tools/level1_bobs.py
"""
import os

BOB = 84
EMPTY = (-1, 0)
WATER = 4
HERE = os.path.dirname(os.path.abspath(__file__))
PATH = os.path.join(HERE, "..", "assets", "level", "level.txt")

lines = open(PATH).read().split("\n")
grid_rows = [i for i, l in enumerate(lines) if l and not l.startswith("!")][:20]
cells = [lines[i].split(",") for i in grid_rows]
W = len(cells[0])


def at(c, r):
    v = cells[r][c]
    return int(v) if v.strip() else -1


def put(c, r):
    if at(c, r) == BOB:
        return 0
    assert at(c, r) in EMPTY, "not empty at %d, %d: %d" % (c, r, at(c, r))
    cells[r][c] = str(BOB)
    return 1


added = 0
# the arc of a jump from the ground (his middle at row 16) over a gap starting at p0: a column before it to the fourth
# after its start (a 4-wide pool's far bank; a 5-wide one's last water)
ARC = [14, 12, 10, 10, 12, 14]


def arc(p0, lift=0, end=None):
    global added
    for k, r in enumerate(ARC):
        row = r - lift
        if end is not None and k == len(ARC) - 1:
            row = end
        added += put(p0 - 1 + k, row)


# pools on the low ground (row 18)
pools = []
c = 0
while c < W:
    if at(c, 18) == WATER:
        s = c
        while c < W and at(c, 18) == WATER:
            c += 1
        pools.append((s, c - 1))
    else:
        c += 1
LEDGE_ROW = 16
for p0, p1 in pools:
    if p1 - p0 + 1 > 6:  # the long pool: from gap to gap between its stepping ledges (their top is row 16: lift 2)
        ledges = [c for c in range(p0, p1 + 1) if at(c, LEDGE_ROW) not in EMPTY]
        gaps = []
        c = p0
        while c <= p1:
            if c not in ledges:
                s = c
                while c <= p1 and c not in ledges:
                    c += 1
                gaps.append((s, c - 1))
            else:
                c += 1
        for i, (g0, g1) in enumerate(gaps):
            if i == 0:  # from the ground onto the first ledge
                arc(g0, 0, end=12)
            elif g1 - g0 + 1 >= 4:
                arc(g0, 2)
        continue
    if p0 >= 740 and at(p0 - 1, 17) not in EMPTY:  # from the top of the step before home (a row up)
        arc(p0, 1)
        continue
    if any(at(cc, rr) == BOB or at(cc, rr) == 85 for cc in range(p0 - 2, p1 + 3) for rr in range(4, 18)):
        continue  # it has its own already
    if any(at(cc, rr) not in EMPTY for cc in range(p0 - 1, p0 + 5) for rr in range(9, 17)):
        continue  # (the pool with a stone in it: rock over it)
    arc(p0)

# a prize behind each bandit waiting on the low ground (row 17, on row 18's grass)
HUMP = [16, 15, 15, 16]
for c in range(W):
    if 96 <= at(c, 17) <= 98:
        span = range(c + 2, c + 2 + len(HUMP))
        if any(at(cc, 18) in EMPTY or at(cc, 18) == WATER for cc in span):
            continue
        if any(at(cc, rr) not in EMPTY for cc in range(c + 1, c + 7) for rr in range(12, 18)):
            continue
        for cc, r in zip(span, HUMP):
            added += put(cc, r)

# (round 12, the blind judge of round 11, at every fight: "a gem trail above the enemy so the player can choose to fight
# it or jump over it") an arc over where he meets each bandit he can leap: a jump taken 9.5 to 11.9 columns before a
# plain one's or a leaper's cell carries him over it unhurt (0.35 s; a strong one gives 0.2 s, and is left to the ring),
# measured from the bot's run with every other bandit gone; the arc is that jump's from the middle of the window. Leaping
# it, he takes the arc and leaves it standing; ringing it, he takes its drop (World.drop_of). Not over the first bandit
# (the one the lesson rings), and no bob beside another route's.
# (round 14) Its top a row lower than a pool's arc: the camera pushes in on a fight, and there row 10 lay under the HUD's
# counter (the blind judge: "the top two gems sit just under the ×4 badge and look out of reach and part of the UI");
# row 11 is still his at the top of the leap (his middle rises to 9.5).
TAKE_OFF = 10.7
LOW_RUN = 3  ## Red Bobs in the low route along the ground
FIGHT_ARC = [14, 12, 11, 11, 12, 14]
first = min(c for c in range(W) if 96 <= at(c, 17) <= 98)
for c in range(W):
    if at(c, 17) not in (96, 97) or c == first:
        continue
    p0 = int(c - TAKE_OFF + 0.27 + 0.5)
    own = [(p0 - 1 + k, r) for k, r in enumerate(FIGHT_ARC)]
    if any(at(cc, 18) in EMPTY or at(cc, 18) == WATER for cc, _ in own):
        continue
    for cc, r in own:
        near = [(cc + dc, r + dr) for dc in (-1, 0, 1) for dr in (-1, 0, 1) if (dc, dr) != (0, 0)]
        if any(at(nc, nr) in (84, 85) and (nc, nr) not in own for nc, nr in near):
            continue
        added += put(cc, r)
    # (round 44, the A/B judges of the throw and the camp: "add a second route, a low gem line along the ground, so the
    # player chooses between the high arc over the enemy and a riskier low path") under the arc's rise, on the ground
    # where it comes: leaping it he passes over them; ringing it first he runs on through them (a knock-out on them
    # shakes them loose: World._loosen)
    low = [(p0 - 1 + k, 17) for k in range(LOW_RUN)]
    if all(at(cc, r) in EMPTY or at(cc, r) == BOB for cc, r in low):
        for cc, r in low:
            added += put(cc, r)

# (the polish pass, round 11: from the pinnacles to the far bank of the river, cols 536-636, he hangs from the vine for
# 14 s and nothing came his way: the bot's run counted 240 Red Bobs for 20 s) strings of 3 at row 1 under the vine, where
# his hanging body takes them (the rules hold him at y 0, his box 128 tall; he is drawn under the vine with his head
# there): over each gap between the pinnacles' tops (row 5, every 9 columns), then on over the river at the same beat
VINE_ROW = 1
tops = [c for c in range(500, 640) if at(c, 5) not in EMPTY and all(at(c, r) in EMPTY for r in range(0, 5))]
GROUND = set(range(1, 4)) | {22, 24, 28} | set(range(37, 40)) | set(range(48, 60))  # (grass tops: Level.kind_of)
bank = min(c for c in range(tops[-1] + 1, W) if any(at(c, r) in GROUND for r in range(5, 20)))
c = tops[0] + 3
while c + 2 < bank - 1:
    for cc in range(c, c + 3):
        added += put(cc, VINE_ROW)
    c += 9

for i, row in zip(grid_rows, cells):
    lines[i] = ",".join(row)
open(PATH, "w").write("\n".join(lines))
total = sum(1 for row in cells for v in row if v.strip() and int(v) in (84, 85))
print("added %d Red Bobs, %d in all" % (added, total))
