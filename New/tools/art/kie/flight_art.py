#!/usr/bin/env python3
"""World 4's pictures (Sky Pilot: FlightView), cut from their kie.ai pictures (GPT Image 2.6 Sunburst, the hero's
stand as the style reference; prompts in gen/kie/world4/):
- sky.png: the day sky behind it all (w4_sky.png, drawn down to SKY_W px across, its colour a step calmer);
- plane.png: his racer flying (gear up), with its gear down, him under his parachute, its wreck;
- jets.png: two fighter jets, a cargo plane, a helicopter (all facing left), a vulture with its wings up and down;
- airport.png: the control tower, the radar's lattice tower, its dish, a hangar, a fuel truck, a fighter's wreck;
- props.png: Kabylie's (w4k_props.png): an olive tree, a fig tree, a prickly pear hedge, limestone boulders by a
  dry-stone wall, a donkey with its baskets, a village of red-tiled stone houses on a crest;
- clouds.png: four fair-weather clouds and two storm clouds;
- folk.png: Kabylie's villagers who shoot at him (w4k_folk.png): an old man in a white burnous with his moukhala, a
  young man in a brown burnous with a shotgun, a woman in the Kabyle dress with a rifle, a grandmother with a
  slingshot; each at rest and aiming up to the upper left ("feet": px from its left; "muzzle": the weapon's tip,
  px from its feet);
- far.png: Kabylie's far mountains (w4k_far.png): the Djurdjura's long snowy limestone crest, a high snowy peak
  (Lalla Khedidja), a green ridge with its village along the top, low forested hills.
- the sky is Kabylie's too (w4k_sky.png): the day over Tizi Ouzou. (The first savanna pictures, w4_*.png, are kept.)
Each sheet's pieces are found by their own pixels (a piece's stray bits, a propeller's blur or a raindrop, join the
piece whose grid cell their middle falls in), trimmed, drawn to their size in px (SIZES: across, or "h" tall) and
shelf-packed into one picture with its .json: per piece its region in it. The plane's pieces share one scale (the
gear's plane is the flying one with wheels: their top left corners matched).

    python3 tools/art/kie/flight_art.py [sheet ...]   (all, or only those, e.g. props far sky)
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageEnhance
from scipy import ndimage as ndi

NEW = Path(__file__).resolve().parents[3]
GEN = NEW / "tools/art/gen/kie"
OUT = NEW / "assets/art/world4"
SKY_W = 1600
## sheet: (columns, rows, [(piece, size px across, or ("h", px tall))...] in reading order)
SHEETS = {
    "plane": (2, 2, [("fly", 400), ("gear", None), ("chute", None), ("wreck", None)]),
    "jets": (3, 2, [("fighter", 460), ("delta", 460), ("cargo", 640), ("heli", 420), ("vulture_up", 190), ("vulture_down", 170)]),
    "airport": (3, 2, [("tower", ("h", 560)), ("radar", ("h", 470)), ("dish", 240), ("hangar", 560), ("truck", 330), ("jet_wreck", 440)]),
    "props": (3, 2, [("olive", 380), ("fig", 340), ("cactus", 330), ("stones", 320), ("donkey", ("h", 220)), ("village", 480)]),
    "clouds": (3, 2, [("cumulus", 560), ("towering", 360), ("bank", 480), ("puff", 200), ("storm", 680), ("squall", 400)]),
    "far": (2, 2, [("djurdjura", 760), ("khedidja", 640), ("crest", 680), ("forest", 640)]),
    "folk": (4, 2, [("elder", ("h", 300)), ("hunter", ("h", 300)), ("woman", ("h", 296)), ("granny", ("h", 284)),
                    ("elder_aim", "elder"), ("hunter_aim", "hunter"), ("woman_aim", "woman"), ("granny_aim", "granny")]),
}
SOURCE = {"props": "w4k_props", "far": "w4k_far", "folk": "w4k_folk"}
FEATHER = {"djurdjura": 0.12, "khedidja": 0.1, "crest": 0.16, "forest": 0.22}  ## piece -> share of its width faded at each end  ## sheet -> its picture in gen/kie (else w4_<sheet>)


def pieces_of(name: str, cols: int, rows: int) -> list:
    im = np.asarray(Image.open(GEN / ("%s.png" % SOURCE.get(name, "w4_" + name))).convert("RGBA"))
    h, w = im.shape[:2]
    solid = im[..., 3] > 20
    lab, n = ndi.label(ndi.binary_dilation(solid, iterations=6))
    masks = [np.zeros((h, w), bool) for _ in range(cols * rows)]
    for k, sl in enumerate(ndi.find_objects(lab), start=1):
        part = (lab[sl] == k) & solid[sl]
        if part.sum() < 30:
            continue
        ys, xs = np.nonzero(part)
        cy, cx = ys.mean() + sl[0].start, xs.mean() + sl[1].start
        cell = min(int(cy * rows / h), rows - 1) * cols + min(int(cx * cols / w), cols - 1)
        masks[cell][sl] |= part
    out = []
    for m in masks:
        m = ndi.binary_dilation(m, iterations=2)  # (the soft edge round the solid pixels)
        ys, xs = np.nonzero(m)
        y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
        cut = im[y0:y1, x0:x1].copy()
        cut[..., 3] = np.where(m[y0:y1, x0:x1], cut[..., 3], 0)
        out.append(cut)
    return out


def pack(pieces: list, width: int) -> tuple:
    """Shelf-packs the pictures (name, PIL image), tallest first, into one: the atlas and each one's region."""
    x = y = shelf = 0
    regions = {}
    for name, img in sorted(pieces, key=lambda p: -p[1].height):
        if x + img.width + 4 > width:
            x, y, shelf = 0, y + shelf + 4, 0
        regions[name] = [x + 2, y + 2, img.width, img.height]
        x += img.width + 4
        shelf = max(shelf, img.height)
    height = y + shelf + 4
    atlas = Image.new("RGBA", (width, height))
    for name, img in pieces:
        r = regions[name]
        atlas.paste(img, (r[0], r[1]))
    return atlas, regions


def sheet(name: str) -> None:
    cols, rows, names = SHEETS[name]
    cuts = pieces_of(name, cols, rows)
    imgs, info = [], {}
    k = None
    ks = {}
    for (piece, size), cut in zip(names, cuts):
        if isinstance(size, str):  # the same scale as that piece (a pose of the same figure)
            k = ks[size]
        elif size is not None:
            k = size[1] / cut.shape[0] if isinstance(size, tuple) else size / cut.shape[1]
        ks[piece] = k
        img = Image.fromarray(cut).resize((max(1, round(cut.shape[1] * k)), max(1, round(cut.shape[0] * k))), Image.LANCZOS)
        if piece in FEATHER:  # (its ends were cut straight: they fade into the haze)
            a = np.asarray(img).astype(np.float32)
            w = a.shape[1]
            x = np.arange(w, dtype=np.float32)
            a[..., 3] *= np.clip(np.minimum(x, w - 1 - x) / (FEATHER[piece] * w), 0.0, 1.0)[None, :]
            img = Image.fromarray(a.astype(np.uint8))
        imgs.append((piece, img))
        info[piece] = {}
        if name == "folk":  # its feet (px from its left: the middle of its lowest rows) and the weapon's tip (its
            a = np.asarray(img)[..., 3] > 128  # most up-left solid pixel), from its feet
            ys, xs = np.nonzero(a)
            feet = float(xs[ys > img.height * 0.93].mean())
            info[piece]["feet"] = round(feet, 1)
            if piece.endswith("_aim"):
                i = np.argmin(xs + ys)
                info[piece]["muzzle"] = [round(float(xs[i] - feet)), int(ys[i] - img.height)]
    width = max(1024, min(2048, 1 << int(np.ceil(np.log2(max(i.width for _, i in imgs) + 4)))))
    atlas, regions = pack(imgs, width)
    atlas.save(OUT / ("%s.png" % name), optimize=True)
    for piece in info:
        info[piece]["region"] = regions[piece]
    (OUT / ("%s.json" % name)).write_text(json.dumps(info, indent=1))
    print("%-8s %s %s" % (name, atlas.size, " ".join("%s %dx%d" % (p, i.width, i.height) for p, i in imgs)))


def sky() -> None:
    img = Image.open(GEN / "w4k_sky.png").convert("RGB")
    img = img.resize((SKY_W, round(img.height * SKY_W / img.width)), Image.LANCZOS)
    img = ImageEnhance.Color(img).enhance(0.8)  # (the owner: "still too much saturation")
    img.save(OUT / "sky.png", optimize=True)
    print("sky.png", img.size)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for s in (sys.argv[1:] or SHEETS):
        if s != "sky":
            sheet(s)
    if not sys.argv[1:] or "sky" in sys.argv[1:]:
        sky()
