#!/usr/bin/env python3
"""(the owner, 2026-11-16: the shield ride) Cuts hero_ride_1 (a 2 x 4 sheet with black grid lines and cell numbers,
which cells.py's figure search reads as one blob) into its 8 drawings: each cell taken inside its grid lines, keyed
off its magenta (cells.key), only the figure's own blobs kept (the number dropped), trimmed. Writes
tools/art/gen/kie/hero_ride_cut/NN.png and cells.json: each drawing's shield (its underside's lowest row, its two
ends and middle at that level), its hair (the black blob at the top: its area, for his size) and its hips.

    python3 tools/art/kie/ride_cut.py
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

sys.path.insert(0, str(Path(__file__).resolve().parent))
from cells import key  # noqa: E402

GEN = Path(__file__).resolve().parents[1] / "gen/kie"
SHEET, COLS, ROWS = "hero_ride_1", 2, 4
OUT = GEN / "hero_ride_cut"
INSET = 14  # px inside each cell's grid line


def main() -> None:
    OUT.mkdir(exist_ok=True)
    rgb = np.asarray(Image.open(GEN / (SHEET + ".png")).convert("RGB"), np.float32) / 255.0
    h, w = rgb.shape[:2]
    cw, ch = w // COLS, h // ROWS
    info = {}
    for n in range(COLS * ROWS):
        cx, cy = (n % COLS) * cw, (n // COLS) * ch
        cell = rgb[cy + INSET:cy + ch - INSET, cx + INSET:cx + cw - INSET]
        a = key(cell)
        solid = a[..., 3] > 0.5
        lab, k = ndi.label(solid)
        sizes = ndi.sum(solid, lab, range(1, k + 1))
        keep = np.zeros_like(solid)
        big = sizes.max()
        for i, s in enumerate(sizes, 1):
            if s > big * 0.02:  # the figure and the shield (and his scarf's loose tails); not the cell's number
                ys, xs = np.nonzero(lab == i)
                if not (ys.max() < 80 and xs.max() < 80):
                    keep |= lab == i
        keep = ndi.binary_dilation(keep, iterations=3)
        a[..., 3] *= keep
        ys, xs = np.nonzero(a[..., 3] > 0.02)
        y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
        a = a[y0:y1, x0:x1]
        Image.fromarray((a * 255 + 0.5).astype(np.uint8), "RGBA").save(OUT / ("%02d.png" % n))
        al = a[..., 3] > 0.5
        bottom = int(np.nonzero(al.any(axis=1))[0].max())
        # the shield: the rows near the bottom; its ends where those rows are covered
        band = al[bottom - 40:bottom + 1]
        cols = np.nonzero(band.any(axis=0))[0]
        # the hair: near-black pixels in the top third
        c = a[..., :3]
        dark = (c.max(axis=-1) < 0.16) & al
        dark[a.shape[0] // 3:] = False
        hy, hx = np.nonzero(dark)
        # the hips: the top of the white loincloth (bright, low-saturation pixels) in the middle third
        bright = (c.min(axis=-1) > 0.72) & (c.max(axis=-1) - c.min(axis=-1) < 0.12) & al
        bright[: a.shape[0] // 4] = False
        bright[int(a.shape[0] * 0.62):] = False
        by, bx = np.nonzero(bright)
        info["%02d" % n] = {
            "size": [int(a.shape[1]), int(a.shape[0])],
            "shield": {"bottom": bottom, "x0": int(cols.min()), "x1": int(cols.max())},
            "hair": {"area": int(dark.sum()), "x": float(hx.mean()), "y": float(hy.mean())},
            "hips": {"x": float(np.median(bx)), "y": float(np.percentile(by, 5))},
        }
        print(n, info["%02d" % n])
    (OUT / "cells.json").write_text(json.dumps(info, indent=1))


if __name__ == "__main__":
    main()
