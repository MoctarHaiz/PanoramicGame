"""World 2 fish and pikes under the shore rule (World._spirit_swim): where each meets him (old rule: swimming on through rock;
new: turning back at a shore), how often it turns before, and its pool. Usage: python3 tools/fishpath.py assets/level/level2.txt
Every shoal should meet him in open water (turns 0), else it waits at an islet's foot where he comes down."""
import sys
g = [[int(v) for v in l.split(",")] for l in open(sys.argv[1]).read().strip().split("\n") if not l.startswith("!")]
ROWS, COLS = len(g), len(g[0])
lake = [-1] * COLS
for c in range(COLS):
    for r in range(ROWS):
        if g[r][c] == 93:
            lake[c] = r; break
T, SCROLL, HX = 32.0, 8.0 * 960 / 1320, 150.0
def run(c, kind, rule):
    x = c * T + T / 2; dx = 2.6 if kind == 95 else 0.4; half = 24 if kind == 95 else 62
    d, scroll, turns = 1, 0.0, 0
    while x - scroll > 1020: scroll += SCROLL
    for t in range(2000):
        nx = x - dx * d
        front = nx - half if d > 0 else nx + half
        fc = int(front // T)
        if rule and (fc < 0 or fc >= COLS or lake[fc] < 0):
            d = -d; turns += 1
        else:
            x = nx
        scroll += SCROLL
        if x - (scroll + HX) < 0:  # he reaches it
            return int(x // T), turns
    return None, turns
for c in range(COLS):
    for r in range(ROWS):
        k = g[r][c]
        if k in (95, 99):
            o, _ = run(c, k, False); n, turns = run(c, k, True)
            lo = c
            while lo > 0 and lake[lo - 1] >= 0: lo -= 1
            hi = c
            while hi < COLS - 1 and lake[hi + 1] >= 0: hi += 1
            flag = "  NARROW" if (hi - lo + 1) * T < (60 if k == 95 else 140) else ""
            print("%s %d r%d: meets old %s new %s, turns %d, pool %d-%d%s" % ("fish" if k == 95 else "PIKE", c, r, o, n, turns, lo, hi, flag))
