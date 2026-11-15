#!/usr/bin/env python3
"""(world 2, the owner, 2026-11-15: "yes smooth it") His swim from six drawings to twelve. The first sheet (hero_swim_1)
gave six good drawings of the stroke (cells 02 and 03 drew armour on both arms); played in a loop they popped ("big
poses jump without in-between frames": the blind judge). Nano Banana 2 draws the six in-betweens on a chart where each
one's empty cell lies between its two neighbours in the same row (between.py's lesson: an in-between at a row's end
comes out in the wrong part of the cycle), every key placed by its head at the same spot of its cell, and the prompt
says what each arm does in each gap.

    python3 tools/art/kie/swim_between.py make   # -> gen/kie/swim_between_chart.png (1:1)
    python3 tools/art/kie/kie.py gen hero_swim_between --prompt gen/kie/p_swim_between.txt \
        --ref gen/kie/swim_between_chart.png --aspect 1:1 --res 2K
    python3 tools/art/kie/swim_between.py cut    # -> gen/kie/hero_swim_2/00-11.png + cells.json (swim_pack.py)
    python3 tools/art/kie/swim_between.py fixmake 11  # one in-between on magenta -> gen/kie/swim_fix_11_in.png
    python3 tools/art/kie/kie.py gen hero_swim_fix_11 --prompt gen/kie/p_swim_fix_11.txt \
        --ref gen/kie/swim_fix_11_in.png gen/kie/hero_swim_1/07.png --aspect 4:3 --res 1K
    python3 tools/art/kie/swim_between.py fix 11      # the edit cut and put in its place

What came out (2026-11-15): in-betweens 1, 3 and 5 right; 7 (drawn for 01 -> 05) has his bare fist raised over his
shoulder: played between 05 and 06 (his bare arm's recovery; 01 and 05 are nearly alike, no drawing between them);
9 came out in the wrong part of the stroke (his armoured arm forward): not used; 11 (his armoured arm over his head)
had armour on both arms, the wrong way round: put right by one 1K edit (fix). Then the blind judge on the cycle: the
motion better (6.5 against 5.5) but the look worse (6.0 against 7.0): 11's armoured arm over his head "crowds his face"
and wears a heavy shoulder plate none of his other drawings have. So 11 was drawn again on a row of its own (rowmake,
rowcut, fix), his armoured arm coming forward low, under his chin:
    python3 tools/art/kie/swim_between.py rowmake 11
    python3 tools/art/kie/kie.py gen hero_swim_row_11 --prompt gen/kie/p_swim_row_11.txt \
        --ref gen/kie/swim_row_11_in.png --aspect 21:9 --res 2K
    python3 tools/art/kie/swim_between.py rowcut 11 && python3 tools/art/kie/swim_between.py fix 11

Then 7's raised fist ("a punch or a flex") became his open hand coming over his head (fixmake 7, p_swim_fix_07.txt
with hero_swim_1/06.png as the bare arm's reference, fix 7); 1 was left out (with 0 and 2, three reaching drawings
"hold one frozen reach pose"). Two more edits asking to move 7's hand off his brow ("a salute") failed: one drew both
arms bare and the next reach, one gave the same picture back.

Blind judges, each against the committed 7-drawing cycle (11 fps, a stroke in 0.64 s): 11 drawings at 12 fps lost
slightly (motion 6.5 against 7.0), 10 at 12 fps lost slightly (6.0 against 7.0: "gliding, not stroking", a stroke in
0.83 s), 10 at 15 fps won (motion 7.0 against 6.2, look 7.3 against 7.1, hero 7.4 against 7.2: the old one's arm
"jumps from the hip to fully forward with no in-between frame"). So more drawings smooth the swim only at the same
stroke pace: raise the fps with the drawings.

The in-betweens are brought to the keys' pixel size (their hair's area: the median of their two neighbours').
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi

sys.path.insert(0, str(Path(__file__).resolve().parent))
from cells import key, measure  # noqa: E402

GEN = Path(__file__).resolve().parents[1] / "gen/kie"
SRC = "hero_swim_1"
OUT = "hero_swim_2"
KEYS = ["07", "00", "04", "01", "05", "06"]  # the good cells in the stroke's order (a loop)
CELL = (1000, 450)  # a chart cell (px)
SIDE = 3000  # the chart, square
HEAD = (700, 95)  # where each key's hair middle sits in its cell
LINE = (214, 0, 214)  # the cells' borders (keyed out as magenta)


def rgba(path: Path) -> np.ndarray:
    return np.asarray(Image.open(path).convert("RGBA")).astype(np.float32) / 255.0


def top() -> int:
    return (SIDE - len(KEYS) * CELL[1]) // 2


def make() -> None:
    cells = json.loads((GEN / SRC / "cells.json").read_text())
    chart = Image.new("RGB", (SIDE, SIDE), (255, 0, 255))
    d = ImageDraw.Draw(chart)
    y0 = top()
    for r in range(len(KEYS)):
        for c in range(3):
            x, y = c * CELL[0], y0 + r * CELL[1]
            d.rectangle([x, y, x + CELL[0] - 1, y + CELL[1] - 1], outline=LINE, width=4)
        for c, k in ((0, KEYS[r]), (2, KEYS[(r + 1) % len(KEYS)])):
            im = Image.open(GEN / SRC / (k + ".png")).convert("RGBA")
            h = cells[k]["hair"]
            chart.paste(im, (round(c * CELL[0] + HEAD[0] - h["x"]), round(y0 + r * CELL[1] + HEAD[1] - h["y"])), im)
    out = GEN / "swim_between_chart.png"
    chart.save(out)
    print(out, chart.size)


def cut() -> None:
    cells = json.loads((GEN / SRC / "cells.json").read_text())
    img = Image.open(GEN / "hero_swim_between.png").convert("RGB")
    s = img.width / SIDE
    a = key(np.asarray(img).astype(np.float32) / 255.0)
    solid = ndi.binary_opening(a[..., 3] > 0.5, iterations=2)
    lab, n = ndi.label(solid)
    dst = GEN / OUT
    dst.mkdir(exist_ok=True)
    info = {}
    for r in range(len(KEYS)):
        before, after = KEYS[r], KEYS[(r + 1) % len(KEYS)]
        # the key before it, as drawn by the first sheet
        Image.open(GEN / SRC / (before + ".png")).save(dst / ("%02d.png" % (2 * r)))
        info["%02d" % (2 * r)] = cells[before]
        # the in-between: the pieces whose middle lies in the row's middle cell
        x0, y0 = CELL[0] * s, (top() + r * CELL[1]) * s
        x1, y1 = x0 + CELL[0] * s, y0 + CELL[1] * s
        mine = []
        for i, sl in enumerate(ndi.find_objects(lab), 1):
            piece = lab[sl] == i
            if piece.sum() < 200:
                continue
            cy, cx = ndi.center_of_mass(piece)
            cy, cx = cy + sl[0].start, cx + sl[1].start
            if x0 <= cx < x1 and y0 <= cy < y1:
                mine.append(i)
        keep = ndi.binary_dilation(np.isin(lab, mine), iterations=3)
        ys, xs = np.nonzero(keep)
        bx0, by0, bx1, by1 = max(xs.min() - 3, 0), max(ys.min() - 3, 0), xs.max() + 4, ys.max() + 4
        c = a[by0:by1, bx0:bx1].copy()
        c[..., 3] *= keep[by0:by1, bx0:bx1]
        m = measure(c)
        if m["hair"]["x"] < c.shape[1] * 0.4:  # (drawn facing the other way: turned back)
            c = c[:, ::-1].copy()
            m = measure(c)
        want = float(np.median([cells[before]["hair"]["area"], cells[after]["hair"]["area"]]))
        k = (want / max(m["hair"]["area"], 1.0)) ** 0.5
        pm = c.copy()
        pm[..., :3] *= pm[..., 3:4]
        size = (round(c.shape[1] * k), round(c.shape[0] * k))
        q = np.clip(np.dstack([np.asarray(Image.fromarray(pm[..., j]).resize(size, Image.LANCZOS)) for j in range(4)]), 0, 1)
        al = q[..., 3:4]
        c = np.dstack([np.where(al > 1e-4, q[..., :3] / np.maximum(al, 1e-4), 0.0).clip(0, 1), al[..., 0]])
        Image.fromarray((c * 255 + 0.5).astype(np.uint8), "RGBA").save(dst / ("%02d.png" % (2 * r + 1)))
        info["%02d" % (2 * r + 1)] = measure(c)
        print("in-between %d (%s -> %s): x%.2f, hair %.0f (keys %.0f, %.0f)" % (2 * r + 1, before, after, k,
              info["%02d" % (2 * r + 1)]["hair"]["area"], cells[before]["hair"]["area"], cells[after]["hair"]["area"]))
    (dst / "cells.json").write_text(json.dumps(info, indent=1))
    # a preview: the twelve in order, each placed by its head
    th = 460
    prev = Image.new("RGB", (1000 * 4, th * 3), (40, 60, 90))
    for i in range(12):
        im = Image.open(dst / ("%02d.png" % i))
        h = info["%02d" % i]["hair"]
        prev.paste(im, (round((i % 4) * 1000 + HEAD[0] - h["x"]), round((i // 4) * th + HEAD[1] - h["y"])), im)
    prev.save(dst / "preview.png")
    print(dst / "preview.png")


def fixmake(n: int) -> None:
    """One in-between on magenta (4:3), for an edit (its arms' armour put right)."""
    im = Image.open(GEN / OUT / ("%02d.png" % n)).convert("RGBA")
    w = round(max(im.width * 1.25, im.height * 1.25 * 4 / 3))
    canvas = Image.new("RGB", (w, w * 3 // 4), (255, 0, 255))
    canvas.paste(im, ((canvas.width - im.width) // 2, (canvas.height - im.height) // 2), im)
    out = GEN / ("swim_fix_%02d_in.png" % n)
    canvas.save(out)
    print(out, canvas.size)


def fix(n: int) -> None:
    """The edit (gen/kie/hero_swim_fix_NN.png) cut, brought to the in-between's size (its hair), put in its place."""
    info = json.loads((GEN / OUT / "cells.json").read_text())
    a = key(np.asarray(Image.open(GEN / ("hero_swim_fix_%02d.png" % n)).convert("RGB")).astype(np.float32) / 255.0)
    lab, cnt = ndi.label(ndi.binary_opening(a[..., 3] > 0.5, iterations=2))
    sizes = ndi.sum(lab > 0, lab, range(1, cnt + 1))
    keep = ndi.binary_dilation(np.isin(lab, [i + 1 for i, z in enumerate(sizes) if z > 0.02 * sizes.max()]), iterations=3)
    ys, xs = np.nonzero(keep)
    c = a[max(ys.min() - 3, 0):ys.max() + 4, max(xs.min() - 3, 0):xs.max() + 4].copy()
    c[..., 3] *= keep[max(ys.min() - 3, 0):ys.max() + 4, max(xs.min() - 3, 0):xs.max() + 4]
    # (its two neighbours' hair: sized from its own last version, each edit came out a few % smaller)
    want = float(np.median([info["%02d" % (n - 1)]["hair"]["area"], info["%02d" % ((n + 1) % 12)]["hair"]["area"]]))
    k = (want / max(measure(c)["hair"]["area"], 1.0)) ** 0.5
    pm = c.copy()
    pm[..., :3] *= pm[..., 3:4]
    size = (round(c.shape[1] * k), round(c.shape[0] * k))
    q = np.clip(np.dstack([np.asarray(Image.fromarray(pm[..., j]).resize(size, Image.LANCZOS)) for j in range(4)]), 0, 1)
    al = q[..., 3:4]
    c = np.dstack([np.where(al > 1e-4, q[..., :3] / np.maximum(al, 1e-4), 0.0).clip(0, 1), al[..., 0]])
    Image.fromarray((c * 255 + 0.5).astype(np.uint8), "RGBA").save(GEN / OUT / ("%02d.png" % n))
    info["%02d" % n] = measure(c)
    (GEN / OUT / "cells.json").write_text(json.dumps(info, indent=1))
    print("fixed %d: x%.2f, hair %.0f" % (n, k, info["%02d" % n]["hair"]["area"]))


def rowmake(n: int) -> None:
    """One gap again on a chart of its own (21:9): its row's two keys, the middle empty (redrawn: `fix` cuts it)."""
    cells = json.loads((GEN / SRC / "cells.json").read_text())
    r = n // 2
    w, h = round(3 * CELL[0] * 1.1), round(3 * CELL[0] * 1.1 * 9 / 21)
    chart = Image.new("RGB", (w, h), (255, 0, 255))
    d = ImageDraw.Draw(chart)
    x0, y0 = (w - 3 * CELL[0]) // 2, (h - CELL[1]) // 2
    for c in range(3):
        d.rectangle([x0 + c * CELL[0], y0, x0 + (c + 1) * CELL[0] - 1, y0 + CELL[1] - 1], outline=LINE, width=4)
    for c, k in ((0, KEYS[r]), (2, KEYS[(r + 1) % len(KEYS)])):
        im = Image.open(GEN / SRC / (k + ".png")).convert("RGBA")
        hh = cells[k]["hair"]
        chart.paste(im, (round(x0 + c * CELL[0] + HEAD[0] - hh["x"]), round(y0 + HEAD[1] - hh["y"])), im)
    out = GEN / ("swim_row_%02d_in.png" % n)
    chart.save(out)
    print(out, chart.size)


def rowcut(n: int) -> None:
    """The middle of a row chart's redraw (gen/kie/hero_swim_row_NN.png) -> gen/kie/hero_swim_fix_NN.png (for `fix`)."""
    img = Image.open(GEN / ("hero_swim_row_%02d.png" % n)).convert("RGB")
    w = round(3 * CELL[0] * 1.1)
    s = img.width / w
    x0 = (w - 3 * CELL[0]) // 2 + CELL[0]
    mid = img.crop((round(x0 * s) + 6, 6, round((x0 + CELL[0]) * s) - 6, img.height - 6))
    out = Image.new("RGB", (mid.width + 40, mid.height + 40), (255, 0, 255))
    out.paste(mid, (20, 20))
    out.save(GEN / ("hero_swim_fix_%02d.png" % n))
    print(GEN / ("hero_swim_fix_%02d.png" % n), mid.size)


if __name__ == "__main__":
    cmd = sys.argv[1]
    if cmd in ("fixmake", "fix", "rowmake", "rowcut"):
        {"fixmake": fixmake, "fix": fix, "rowmake": rowmake, "rowcut": rowcut}[cmd](int(sys.argv[2]))
    else:
        {"make": make, "cut": cut}[cmd]()
