#!/usr/bin/env python3
"""World 3's pictures (the Star Weave: OrbitView), cut from their kie.ai pictures (GPT Image 2.6 Sunburst, the hero's
stand as the style reference; prompts in gen/kie/world3/):
- w3_sky.png: the night sky behind it all (sky.png, drawn down to 1600 px across);
- w3_stones.png (transparent): six sky-stones in a 3 x 2 grid: grass, beads, moonstone, home, drum, dying;
- w3_beasts.png (transparent): the star-eater crawling (two steps) and pouncing.
Each stone is trimmed to its own pixels and drawn down so its BALL's radius is BALL px (the tree, the hut, the
crystals stand out of it); the ball is found by fitting a circle to the lower part of its outline once the thin
things standing out of it are opened away. Packed into stones.png with stones.json: per stone its region in the
atlas and its ball's middle in it (px). The beasts likewise into beasts.png/beasts.json: region and feet (the
middle of the bottom of its picture), BEAST_LEN px nose to tail.

    python3 tools/art/kie/stars_art.py
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

NEW = Path(__file__).resolve().parents[3]
GEN = NEW / "tools/art/gen/kie"
OUT = NEW / "assets/art/world3"
BALL = 150.0  ## px: a stone's ball radius in stones.png
STONES = ["grass", "beads", "moon", "home", "drum", "dying"]
BEAST_LEN = 250.0  ## px nose to tail
BEASTS = ["crawl_a", "crawl_b", "pounce"]
SKY_W = 1600


def trim(im: np.ndarray) -> tuple:
    a = im[..., 3] > 12
    ys, xs = np.nonzero(a)
    return ys.min(), ys.max() + 1, xs.min(), xs.max() + 1


def fit_ball(alpha: np.ndarray) -> tuple:
    """The ball's middle (x, y) and radius in px, in the piece's own picture."""
    solid = alpha > 128
    opened = ndi.binary_opening(solid, structure=np.ones((3, 3)), iterations=14)
    lab, n = ndi.label(opened)
    sizes = ndi.sum(opened, lab, range(1, n + 1))
    ball = lab == (int(np.argmax(sizes)) + 1)
    edge = ball & ~ndi.binary_erosion(ball)
    ys, xs = np.nonzero(edge)
    top, bottom = ys.min(), ys.max()
    keep = ys > top + 0.35 * (bottom - top)  # the lower part: no tree, hut or crest on it
    x, y = xs[keep].astype(float), ys[keep].astype(float)
    a = np.c_[2 * x, 2 * y, np.ones_like(x)]
    sol, *_ = np.linalg.lstsq(a, x * x + y * y, rcond=None)
    cx, cy = sol[0], sol[1]
    return cx, cy, float(np.sqrt(sol[2] + cx * cx + cy * cy))


def pack(pieces: list, width: int) -> tuple:
    """Shelf-packs the pictures (name, PIL image) into one: the atlas and each one's region."""
    x = y = shelf = 0
    regions = {}
    for name, img in pieces:
        if x + img.width + 4 > width:
            x, y, shelf = 0, y + shelf + 4, 0
        regions[name] = [x + 2, y + 2, img.width, img.height]
        x += img.width + 4
        shelf = max(shelf, img.height)
    height = 1 << int(np.ceil(np.log2(y + shelf + 4)))
    atlas = Image.new("RGBA", (width, height))
    for name, img in pieces:
        r = regions[name]
        atlas.paste(img, (r[0], r[1]))
    return atlas, regions


def stones() -> None:
    im = np.asarray(Image.open(GEN / "w3_stones.png").convert("RGBA"))
    h, w = im.shape[:2]
    pieces, info = [], {}
    for i, name in enumerate(STONES):
        row, col = divmod(i, 3)
        cell = im[row * h // 2:(row + 1) * h // 2, col * w // 3:(col + 1) * w // 3].copy()
        y0, y1, x0, x1 = trim(cell)
        cell = cell[y0:y1, x0:x1]
        cx, cy, r = fit_ball(cell[..., 3])
        k = BALL / r
        img = Image.fromarray(cell).resize((round(cell.shape[1] * k), round(cell.shape[0] * k)), Image.LANCZOS)
        pieces.append((name, img))
        info[name] = {"ball": [round(cx * k, 1), round(cy * k, 1)], "r": BALL}
        print("%-6s ball r %.0f px -> x%.3f, %dx%d" % (name, r, k, img.width, img.height))
    atlas, regions = pack(pieces, 1024)
    atlas.save(OUT / "stones.png", optimize=True)
    for name in info:
        info[name]["region"] = regions[name]
    (OUT / "stones.json").write_text(json.dumps(info, indent=1))
    print("stones.png", atlas.size)


def beasts() -> None:
    im = np.asarray(Image.open(GEN / "w3_beasts.png").convert("RGBA"))
    solid = im[..., 3] > 24
    lab, _ = ndi.label(ndi.binary_dilation(solid, iterations=12))
    boxes = [b for b in ndi.find_objects(lab) if (b[0].stop - b[0].start) * (b[1].stop - b[1].start) > 20000]
    boxes.sort(key=lambda b: b[1].start)
    assert len(boxes) == 3, len(boxes)
    pieces, info = [], {}
    k = None
    for name, b in zip(BEASTS, boxes):
        cell = im[b].copy()
        y0, y1, x0, x1 = trim(cell)
        cell = cell[y0:y1, x0:x1]
        if k is None:  # (all three at the first one's scale: the pounce is longer, stretched out)
            k = BEAST_LEN / cell.shape[1]
        img = Image.fromarray(cell).resize((round(cell.shape[1] * k), round(cell.shape[0] * k)), Image.LANCZOS)
        pieces.append((name, img))
        info[name] = {"feet": [round(img.width * 0.52, 1), float(img.height)]}
    atlas, regions = pack(pieces, 1024)
    atlas.save(OUT / "beasts.png", optimize=True)
    for name in info:
        info[name]["region"] = regions[name]
    (OUT / "beasts.json").write_text(json.dumps(info, indent=1))
    print("beasts.png", atlas.size)


def sky() -> None:
    img = Image.open(GEN / "w3_sky.png").convert("RGB")
    img = img.resize((SKY_W, round(img.height * SKY_W / img.width)), Image.LANCZOS)
    img.save(OUT / "sky.png", optimize=True)
    print("sky.png", img.size)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    stones()
    beasts()
    sky()
