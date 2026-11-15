#!/usr/bin/env python3
"""World 2's lake (LakeView, SpiritView, GhostView): cut from their kie.ai pictures (GPT Image 2.6 Sunburst, the style
frame and the crocodile as references; prompts in gen/kie/world2/):
- spirits.png (transparent): a wisp, two moon-fish, the ghost pike with its jaws closed and lunging;
- ghost.png (transparent): the Great Ghost's body and its reaching arm;
- underwater.png: the inside of the Moon Lake (LakeView mirrors it left to right as it repeats).
Each piece is trimmed to its own pixels and drawn down to the size the game shows it at (about 2.6 px a unit; the ghost
at its own size), into assets/art/world2/, with its anchors in spirits.json (px in each picture):
- a spirit's "centre" is its hit box's middle (World.WISP_BOX, FISH_BOX, PIKE_BOX), "eye" its glowing eye;
Their glow is turned from the pictures' cyan to the threats' magenta (hostile()).
- the ghost's "eyes" is the middle of its mask's eye slits, the arm's "tip" its fingertips' reach, "hand" its palm.

    python3 tools/art/kie/lake_art.py
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

NEW = Path(__file__).resolve().parents[3]
GEN = NEW / "tools/art/gen/kie/world2"
OUT = NEW / "assets/art/world2"
PX = 2.6  # px a unit
## spirits.png, top row then bottom row, left to right: name -> units across as the game draws it
SPIRITS = [("wisp", 88.0), ("fish_a", 70.0), ("fish_b", 64.0), ("pike", 184.0), ("pike_open", None)]
GHOST_K = 0.75  ## the Great Ghost's pictures drawn down to (it stands 440 units: ~1.9 px a unit, the phone's)
HOSTILE = 302.0  ## deg: the threats' glow (spirits, the Great Ghost): magenta, apart from the runes' cyan and the bobs' red
DEEP_W = 1280  ## px the lake's inside is across (~290 units tall in the game: ~1.9 px a unit)


# (2026-11-15) the fish's eyes, measured on the saved pictures: what the turquoise search found on them was a fin's glint
EYE_BY_HAND = {"fish_a": [21.0, 41.0], "fish_b": [19.3, 55.3]}


def pieces(im: np.ndarray, grow: int) -> list:
    solid = im[..., 3] > 24
    lab, _ = ndi.label(ndi.binary_dilation(solid, iterations=grow))
    boxes = [b for b in ndi.find_objects(lab) if (b[0].stop - b[0].start) * (b[1].stop - b[1].start) > 6000]
    return boxes


def trim(a: np.ndarray) -> np.ndarray:
    ys, xs = np.nonzero(a[..., 3] > 8)
    return a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


def turquoise(a: np.ndarray) -> np.ndarray:
    """Its glowing pixels: cold turquoise (green and blue well over red)."""
    r, g, b = (a[..., i].astype(float) for i in range(3))
    return (a[..., 3] > 200) & (g > 150) & (b > 140) & (g - r > 60)


def hostile(a: np.ndarray) -> np.ndarray:
    """Its glow in the threats' colour (the blind judge, 2026-11-14: "the incoming ghost-skull uses the same cyan as the
    friendly rune-stone ring ... give threats their own hostile colour"; the fish "decoration in the same teal as the
    water"): every cyan-to-teal pixel (hue 150-215 deg, saturated) turned to HOSTILE's magenta, its value kept, its
    saturation a little up; the runes, the springs and the water keep the cyan, the Red Bobs the red."""
    rgb = a[..., :3].astype(float) / 255.0
    mx, mn = rgb.max(-1), rgb.min(-1)
    d = np.maximum(mx - mn, 1e-6)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60.0
    sat = np.where(mx > 0, d / np.maximum(mx, 1e-6), 0)
    w = np.clip((sat - 0.18) / 0.2, 0, 1) * np.clip(1 - np.abs(h - 182.0) / 40.0, 0, 1)
    nh = HOSTILE / 60.0
    ns = np.clip(sat * 1.15, 0, 1)
    c = mx * ns
    x = c * (1 - abs(nh % 2 - 1))
    k = int(nh)
    base = [(c, x, 0), (x, c, 0), (0, c, x), (0, x, c), (x, 0, c), (c, 0, x)][k % 6]
    m = mx - c
    new = np.stack([np.broadcast_to(v, mx.shape) + m for v in base], -1)
    out = a.copy()
    out[..., :3] = np.clip((rgb * (1 - w[..., None]) + new * w[..., None]) * 255.0, 0, 255).astype(np.uint8)
    return out


def save(a: np.ndarray, name: str, k: float) -> Image.Image:
    img = Image.fromarray(a, "RGBA")
    if abs(k - 1.0) > 1e-3:
        img = img.resize((max(1, round(img.width * k)), max(1, round(img.height * k))), Image.LANCZOS)
    img.save(OUT / f"{name}.png", optimize=True)
    print(f"{name}: {img.width}x{img.height}")
    return img


def main() -> None:
    info = {}
    # --- the spirits ---
    im = np.asarray(Image.open(GEN / "spirits.png").convert("RGBA"))
    boxes = pieces(im, 16)  # (the wisp's sparks join it)
    if len(boxes) != len(SPIRITS):
        raise SystemExit("spirits: expected %d pieces, found %d" % (len(SPIRITS), len(boxes)))
    mid = im.shape[0] / 2
    boxes.sort(key=lambda b: ((b[0].start + b[0].stop) / 2 > mid, b[1].start))
    pike_k = 1.0
    for (name, units), b in zip(SPIRITS, boxes):
        a = trim(im[b[0], b[1]].copy())
        h, w = a.shape[:2]
        if units is None:
            k = pike_k  # (the lunge drawn on the same scale as the closed jaws)
        else:
            k = units * PX / w
            if name == "pike":
                pike_k = k
        alpha = a[..., 3] > 128
        ys, xs = np.nonzero(alpha)
        if name == "wisp":  # its round head (the left half of it: the tail streams right)
            sel = xs < w * 0.5
            centre = (xs[sel].mean(), ys[sel].mean())
        elif name.startswith("pike"):  # its body without the jaws: the middle of the back part
            sel = xs > w * 0.3
            centre = (xs[sel].mean(), ys[sel].mean())
        else:
            centre = (xs.mean(), ys.mean())
        eye = turquoise(a)
        eye[:, int(w * 0.35):] = False  # (the eye is at the head, left; the fins' glow is further back)
        ey, ex = np.nonzero(eye)
        piece = {"centre": [round(centre[0] * k, 1), round(centre[1] * k, 1)]}
        if len(ex):
            piece["eye"] = [round(float(np.median(ex)) * k, 1), round(float(np.median(ey)) * k, 1)]
        if name in EYE_BY_HAND:
            piece["eye"] = EYE_BY_HAND[name]
        img = save(hostile(a), "spirit_" + name, k)
        piece["size"] = [img.width, img.height]
        info[name] = piece
    # --- the Great Ghost ---
    im = np.asarray(Image.open(GEN / "ghost.png").convert("RGBA"))
    boxes = sorted(pieces(im, 10), key=lambda b: b[1].start)
    if len(boxes) != 2:
        raise SystemExit("ghost: expected 2 pieces, found %d" % len(boxes))
    body = trim(im[boxes[0][0], boxes[0][1]].copy())
    h, w = body.shape[:2]
    eyes = turquoise(body)
    eyes[int(h * 0.3):, :] = False  # (its mask's eyes: the runes down the shroud glow too)
    ey, ex = np.nonzero(eyes)
    img = save(hostile(body), "ghost_body", GHOST_K)
    info["ghost_body"] = {"eyes": [round(float(ex.mean()) * GHOST_K, 1), round(float(ey.mean()) * GHOST_K, 1)],
                          "size": [img.width, img.height]}
    arm = trim(im[boxes[1][0], boxes[1][1]].copy())
    h, w = arm.shape[:2]
    ys, xs = np.nonzero(arm[..., 3] > 128)
    tip_x = xs.max()
    hand = xs > w * 0.78
    img = save(hostile(arm), "ghost_arm", GHOST_K)
    info["ghost_arm"] = {"tip": [round(float(tip_x) * GHOST_K, 1), round(float(ys[xs > tip_x - 40].mean()) * GHOST_K, 1)],
                         "hand": [round(float(xs[hand].mean()) * GHOST_K, 1), round(float(ys[hand].mean()) * GHOST_K, 1)],
                         "size": [img.width, img.height]}
    # --- the lake's inside ---
    deep = Image.open(GEN / "underwater.png").convert("RGB")
    deep = deep.resize((DEEP_W, round(deep.height * DEEP_W / deep.width)), Image.LANCZOS)
    deep.save(OUT / "lake_deep.png", optimize=True)
    print(f"lake_deep: {deep.width}x{deep.height}")
    (OUT / "spirits.json").write_text(json.dumps(info, indent=1) + "\n")
    print(json.dumps(info))


if __name__ == "__main__":
    main()
