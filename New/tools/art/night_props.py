#!/usr/bin/env python3
"""World 2's props (the Moon Kingdom): world 1's small props (bushes, reeds, aloe, rocks, a stump, a termite mound), drawn
again in the night's palette into assets/art/world2/ (Worlds.art() then gives them to world 2). In world 2 they were
world 1's sunlit olive and straw: warm yellow bushes on the cold moonlit plain. Each pixel keeps its value (a touch darker:
the night) and takes the colour world 2's own painted trees have at that value (sampled from tree_acacia_1.png and
fg_props.png: slate in the shade, steel blue in the mid tones, silver where the moon falls), keeping a little of its own
hue so a bush is not a rock.

    python3 tools/art/night_props.py
"""
from pathlib import Path

import numpy as np
from PIL import Image

NEW = Path(__file__).resolve().parents[2]
SRC = NEW / "assets/art/world"
OUT = NEW / "assets/art/world2"
PROPS = ["prop_aloe", "prop_bush_a", "prop_bush_b", "prop_reeds", "prop_rock_a", "prop_rock_b", "prop_stump", "prop_termite"]
# value -> the night's colour at that value (world 2's trees and front props, by value band)
STOPS = [(0.0, (0.03, 0.07, 0.12)), (0.1, (0.05, 0.11, 0.18)), (0.25, (0.16, 0.24, 0.33)), (0.47, (0.38, 0.47, 0.54)),
         (0.8, (0.75, 0.80, 0.83)), (1.0, (0.9, 0.93, 0.95))]
DARKER = 0.85  # the night a little darker than the day's picture
OWN = 0.1  # how much of its own colour each pixel keeps


def night(rgb: np.ndarray) -> np.ndarray:
    v = np.clip((rgb @ np.array([0.3, 0.59, 0.11])) * DARKER, 0.0, 1.0)
    xs = [s[0] for s in STOPS]
    out = np.stack([np.interp(v, xs, [s[1][k] for s in STOPS]) for k in range(3)], axis=-1)
    return out * (1.0 - OWN) + rgb * OWN


def main() -> None:
    for name in PROPS:
        a = np.asarray(Image.open(SRC / f"{name}.png").convert("RGBA")).astype(np.float64) / 255.0
        a[..., :3] = night(a[..., :3])
        Image.fromarray((np.clip(a, 0.0, 1.0) * 255.0 + 0.5).astype(np.uint8), "RGBA").save(OUT / f"{name}.png", optimize=True)
        print(name)


if __name__ == "__main__":
    main()
