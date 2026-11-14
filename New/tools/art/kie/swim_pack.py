#!/usr/bin/env python3
"""(world 2, the user, 2026-11-15: "there is no animation when he is swiming, generate animation and use it") His swim
cycle: assets/art/hero/hero_swim.png and hero_swim.json, a page of its own that only the Moon world loads
(HeroView.swim_frames(): world 1's memory is not touched).

The drawings: one Nano Banana 2 sheet, 2 columns by 4 rows (kie.py gen hero_swim_1 --prompt p_hero_swim.txt --ref
ref_hero_run3.png guide_2x4.png --aspect 1:1 --res 2K: drawn from three of his run's own drawings as the model, as
the jump's air poses were), cut by cells.py (hero_swim_1 2 4). Its cells, as drawn, are not one stroke in order (and
cell 2 has armour on both arms): ORDER plays the good ones as a front crawl, the far (armoured) arm's pull, then the
near arm's, then a glide with the far arm reaching.

Every drawing is placed by his head (the hair's middle, cells.py) plus one offset to his hips: the head holds still
through the stroke while the arms and the kick move (the loincloth's top, hips_of(), flaps from drawing to drawing).
Brought to his size by the hair's area against the air sheet's (drawn at K_AIR there).

    python3 tools/art/kie/cells.py hero_swim_1 2 4
    python3 tools/art/kie/swim_pack.py
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from hero_pack import GEN, K_AIR, AIR_SHEET, OUT, PAD, rgba, resized  # noqa: E402

SHEET = "hero_swim_1"
ORDER = [3, 4, 5, 1, 6, 7, 0]  # the cells (cells.py's numbers) in the stroke's order: a loop
FPS = 11.0  # drawings a second while he strokes (HeroView slows it at the surface)
COLS = 3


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
    cw = max(p.shape[1] for p in pics) + 2 * PAD
    ch = max(p.shape[0] for p in pics) + 2 * PAD
    rows = (len(pics) + COLS - 1) // COLS
    w, h = COLS * cw, rows * ch
    w, h = (w + 3) // 4 * 4, (h + 3) // 4 * 4  # (block compression: whole 4 px blocks)
    page = np.zeros((h, w, 4), np.float32)
    for n, (a, f) in enumerate(zip(pics, frames)):
        x0, y0 = (n % COLS) * cw + PAD, (n // COLS) * ch + PAD
        page[y0:y0 + a.shape[0], x0:x0 + a.shape[1]] = a
        f["page"] = 0
        f["region"] = [x0, y0, a.shape[1], a.shape[0]]
    Image.fromarray((page * 255.0 + 0.5).astype(np.uint8), "RGBA").save(OUT / "hero_swim.png", optimize=True)
    (OUT / "hero_swim.json").write_text(json.dumps({"page": "hero_swim.png", "fps": FPS, "loop": True, "frames": frames},
                                                   indent=1))
    print("hero_swim.png %d x %d, %d drawings, k %.3f, hips from the hair %s" % (w, h, len(frames), k, off.round(1)))


if __name__ == "__main__":
    main()
