#!/usr/bin/env python3
"""(polish round 27, world 2: "the shield vanishes in one frame as he starts to swim") His cowhide shield alone, the
one he rides in his first ride drawing (hero_ride_cut/00.png), his boots and legs taken off it: when he plunges into
the Moon Lake off it, it stays on the water behind him (WorldView: HeroView.shield_left()).

The cut: the shield is what lies under each column's lowest opaque run (his legs and loincloth are above it, apart);
where his boots stand on it (its two spans) its top edge is the curve fitted on the columns either side, the boots'
blue and silver (and a little round them) are filled row by row from the hide on their left and right, smoothed up
and down, the staff drawn again through them from the staff beside them and the rim's edge from a clean column.

    python3 tools/art/kie/ride_shield.py   (then ride_pack.py, which packs it on the ride's page)
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
from hero_pack import GEN, rgba  # noqa: E402

CUT = GEN / "hero_ride_cut"
CELL = "00"  # the ride's first drawing (ride_pack.ORDER[0]): its frame and the shield's origin agree
SPANS = [(185, 345), (530, 658)]  # columns his boots (and the legs above them) cover the shield in
## the staff's top and bottom ink rows at the clean columns each side of each span, and the column its look is taken from
STAFF = [((184, 412, 425), (346, 413, 426), 356), ((520, 407, 420), (640, 405, 413), 516)]
RIM_COLUMN = 400


def main() -> None:
    a = rgba(CUT / ("%s.png" % CELL))
    h, w = a.shape[:2]
    al = a[..., 3] > 0.5
    r, b = a[..., 0], a[..., 2]
    v = a[..., :3].max(-1)
    tops = np.full(w, -1)
    for x in range(w):  # each column's lowest opaque run: the shield (and the staff's ends)
        ys = np.nonzero(al[:, x])[0]
        if len(ys):
            y = ys.max()
            while y > 0 and al[y - 1, x]:
                y -= 1
            tops[x] = y
    bad = np.zeros(w, bool)
    for s, e in SPANS:
        bad[s:e] = True
    xs = np.arange(w)
    ok = ~bad & (xs >= 100) & (xs <= 830)
    fit = np.polyval(np.polyfit(xs[ok], tops[ok], 4), xs)
    top = np.where(bad, np.round(fit), tops).astype(int)
    # his boots: blue and silver (b >= r), each row filled across between its first and last, and a little round them
    boot = np.zeros((h, w), bool)
    for s, e in SPANS:
        cool = al[:, s:e] & (b[:, s:e] >= r[:, s:e] - 0.02) & (v[:, s:e] > 0.25)
        dark = al[:, s:e] & (v[:, s:e] < 0.3)
        for y in range(330, h):
            near = np.nonzero(cool[y] | (dark[y] & (y < top[s:e] + 15)))[0]
            if len(near):
                boot[y, s + near.min():s + near.max() + 1] = True
    boot = np.asarray(Image.fromarray((boot * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(9))) > 0
    inside = np.zeros((h, w), bool)
    for x in range(w):
        if tops[x] >= 0:
            inside[top[x]:, x] = True
    inside &= al | boot
    boot &= inside
    out = a.copy()
    for y in range(h):  # the gaps filled from the hide either side
        row, x = boot[y], 0
        while x < w:
            if not row[x]:
                x += 1
                continue
            x0 = x
            while x < w and row[x]:
                x += 1
            left = [i for i in range(x0 - 5, x0) if i >= 0 and inside[y, i] and not boot[y, i]]
            right = [i for i in range(x, x + 5) if i < w and inside[y, i] and not boot[y, i]]
            if not left and not right:
                continue
            if x0 >= SPANS[1][0] and left:  # (right of his front boot: the lacing's white slots, not hide)
                right = left
            cl = a[y, left or right, :3].mean(0)
            cr = a[y, right or left, :3].mean(0)
            t = (np.arange(x0, x) - x0 + 0.5) / (x - x0)
            out[y, x0:x, :3] = cl[None] * (1 - t[:, None]) + cr[None] * t[:, None]
            out[y, x0:x, 3] = 1.0
    smooth = out.copy()
    for y in range(h):  # up and down a little, so the rows don't band
        if boot[y].any():
            smooth[y, boot[y], :3] = out[max(0, y - 3):y + 4][:, boot[y], :3].mean(0)
    out = smooth
    for (xa, ta, ba), (xb, tb, bb), ref in STAFF:  # the staff through the boots
        prof = a[ta - 1:ba + 2, ref].copy()
        for x in range(xa + 1, xb):
            if not boot[:, x].any():
                continue
            k = (x - xa) / (xb - xa)
            t, bt = ta + k * (tb - ta), ba + k * (bb - ba)
            n = int(round(bt - t)) + 3
            y0 = int(round(t)) - 1
            src = np.linspace(0, len(prof) - 1, n)
            col = np.stack([np.interp(src, np.arange(len(prof)), prof[:, c]) for c in range(4)], -1)
            m = boot[y0:y0 + n, x]
            out[y0:y0 + n, x][m] = col[m]
    rim = a[tops[RIM_COLUMN] - 1:tops[RIM_COLUMN] + 5, RIM_COLUMN].copy()
    for x in range(w):  # nothing above the shield; its rim's edge where the boots stood
        if tops[x] < 0:
            continue
        out[:max(top[x] - 1, 0), x, 3] = 0.0
        if bad[x]:
            out[top[x] - 1:top[x] + 5, x] = rim
    y0 = int(top[100:830].min()) - 3
    Image.fromarray((out[y0:] * 255.0 + 0.5).astype(np.uint8), "RGBA").save(CUT / "shield.png", optimize=True)
    (CUT / "shield.json").write_text(json.dumps({"cell": CELL, "top": y0}))
    print("shield.png %d x %d, from row %d of cell %s" % (w, h - y0, y0, CELL))


if __name__ == "__main__":
    main()
