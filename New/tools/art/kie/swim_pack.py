#!/usr/bin/env python3
"""(world 2, the user, 2026-11-15: "there is no animation when he is swiming, generate animation and use it", then "yes
smooth it") His swim cycle: assets/art/hero/hero_swim.png and hero_swim.json, a page of its own that only the Moon world
loads (HeroView.swim_frames(): world 1's memory is not touched).

The drawings: one Nano Banana 2 sheet, 2 columns by 4 rows (kie.py gen hero_swim_1 --prompt p_hero_swim.txt --ref
ref_hero_run3.png guide_2x4.png --aspect 1:1 --res 2K: drawn from three of his run's own drawings as the model, as
the jump's air poses were), cut by cells.py (hero_swim_1 2 4). Its cells, as drawn, are not one stroke in order (and
cells 2 and 3 have armour on both arms). Its six good drawings, with five in-betweens drawn for them (swim_between.py:
hero_swim_2, the keys at its even numbers), play as one front crawl: his armoured arm reaching, its pull and push, his
bare arm's recovery over his shoulder and its reach, his armoured arm's recovery over his head (the first cycle, seven
drawings at 11 a second, popped: "big poses jump without in-between frames", the blind judge).

Every drawing is placed by his head (the hair's middle, cells.py) plus one offset to his hips: the head holds still
through the stroke while the arms and the kick move (the loincloth's top, hips_of(), flaps from drawing to drawing).
Brought to his size by the hair's area against the air sheet's (drawn at K_AIR there).

    python3 tools/art/kie/cells.py hero_swim_1 2 4
    python3 tools/art/kie/swim_between.py cut   (and its fix: hero_swim_2)
    python3 tools/art/kie/swim_pack.py

The drawings are packed on shelves (the narrowest page by area): the page's memory counts against world 2's 80 MB.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from hero_pack import GEN, K_AIR, AIR_SHEET, OUT, PAD, rgba, resized  # noqa: E402

SHEET = "hero_swim_2"
## the drawings (hero_swim_2's numbers) in the stroke's order, a loop: 9 (drawn between 05 and 06 the wrong way) is out,
## 7 (drawn for 01 -> 05; edited from a raised fist, "a punch or a flex", to his open hand coming over his head) plays
## between 05 and 06; 1 is out too (with 0 and 2, three reaching drawings "hold one frozen reach pose")
ORDER = [0, 2, 3, 4, 5, 6, 8, 7, 10, 11]
## drawings a second while he strokes (HeroView slows it at the surface): a stroke in 0.67 s, the 7-drawing cycle's pace
## (7 at 11 fps, 0.64 s); at 12 fps (0.83 s) the blind judge saw him "gliding, not stroking"
FPS = 15.0


def shelves(sizes: list, width: int) -> tuple:
    """Shelf packing at a page width: the tallest first, left to right, a new shelf when one is full."""
    order = sorted(range(len(sizes)), key=lambda i: -sizes[i][1])
    spots = [(0, 0)] * len(sizes)
    x = y = shelf = 0
    for i in order:
        w, h = sizes[i]
        if x + w > width:
            x, y, shelf = 0, y + shelf, 0
        spots[i] = (x, y)
        x += w
        shelf = max(shelf, h)
    return y + shelf, spots


def pack(sizes: list) -> tuple:
    """(page width, height, each drawing's top left): the page of least area (whole 4 px blocks: block compression)."""
    best = None
    for width in range(max(w for w, _ in sizes), 2049, 4):
        h, spots = shelves(sizes, width)
        h = (h + 3) // 4 * 4
        if best is None or width * h < best[0] * best[1]:
            best = (width, h, spots)
    return best


def main() -> None:
    cells = json.loads((GEN / SHEET / "cells.json").read_text())
    air = json.loads((GEN / AIR_SHEET / "cells.json").read_text())
    hair_air = float(np.median([c["hair"]["area"] for c in air.values()]))
    hair_swim = float(np.median([cells["%02d" % i]["hair"]["area"] for i in ORDER]))
    k = K_AIR * (hair_air / hair_swim) ** 0.5
    # his hips from his head: the median over the drawings used (so one offset for all)
    off = np.median([[cells["%02d" % i]["hips"]["x"] - cells["%02d" % i]["hair"]["x"],
                      cells["%02d" % i]["hips"]["y"] - cells["%02d" % i]["hair"]["y"]] for i in ORDER], axis=0)
    pics, frames = [], []
    for i in ORDER:
        c = cells["%02d" % i]
        a = resized(rgba(GEN / SHEET / ("%02d.png" % i)), k)
        hips = [round((c["hair"]["x"] + off[0]) * k, 1), round((c["hair"]["y"] + off[1]) * k, 1)]
        pics.append(a)
        frames.append({"hips": hips, "origin": [hips[0], float(a.shape[0] - 1)]})
    w, h, spots = pack([(p.shape[1] + 2 * PAD, p.shape[0] + 2 * PAD) for p in pics])
    page = np.zeros((h, w, 4), np.float32)
    for (a, f), (x0, y0) in zip(zip(pics, frames), spots):
        x0, y0 = x0 + PAD, y0 + PAD
        page[y0:y0 + a.shape[0], x0:x0 + a.shape[1]] = a
        f["page"] = 0
        f["region"] = [x0, y0, a.shape[1], a.shape[0]]
    Image.fromarray((page * 255.0 + 0.5).astype(np.uint8), "RGBA").save(OUT / "hero_swim.png", optimize=True)
    (OUT / "hero_swim.json").write_text(json.dumps({"page": "hero_swim.png", "fps": FPS, "loop": True, "frames": frames},
                                                   indent=1))
    print("hero_swim.png %d x %d, %d drawings, k %.3f, hips from the hair %s" % (w, h, len(frames), k, off.round(1)))


if __name__ == "__main__":
    main()
