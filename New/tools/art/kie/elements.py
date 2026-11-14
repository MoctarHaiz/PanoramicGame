#!/usr/bin/env python3
"""World 2's elements (MoonView): cut from their kie.ai sheet (gen/kie/world2/elements.png, GPT Image 2.6 Sunburst on a
transparent background, the style frame as its reference; prompt world2/elements.txt), left to right: the rune stone
dormant and lit, the spirit spring's disc, three bridge blocks. Each is trimmed to its own pixels and drawn down to the
size the game shows it at (about 2.6 px a unit), into assets/art/world2/.

    python3 tools/art/kie/elements.py
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

NEW = Path(__file__).resolve().parents[3]
SHEET = NEW / "tools/art/gen/kie/world2/elements.png"
OUT = NEW / "assets/art/world2"
## name -> its size in the game's pictures (px: height for the stones, width for the rest; MoonView's units x ~2.6)
NAMES = [("rune_dormant", ("h", 320)), ("rune_lit", ("h", 320)), ("spring", ("w", 200)),
         ("slab_0", ("w", 96)), ("slab_1", ("w", 96)), ("slab_2", ("w", 96))]


def main() -> None:
    im = np.asarray(Image.open(SHEET).convert("RGBA"))
    solid = im[..., 3] > 24
    lab, n = ndi.label(ndi.binary_dilation(solid, iterations=6))  # (a grass tuft just apart from its stone joins it)
    boxes = [b for b in ndi.find_objects(lab) if (b[0].stop - b[0].start) * (b[1].stop - b[1].start) > 4000]
    boxes.sort(key=lambda b: b[1].start)
    if len(boxes) != len(NAMES):
        raise SystemExit("expected %d pieces, found %d" % (len(NAMES), len(boxes)))
    # the two stones the same size, drawn on one canvas (the lit one is laid over the dormant one: MoonView)
    stones = boxes[:2]
    h = max(b[0].stop - b[0].start for b in stones)
    w = max(b[1].stop - b[1].start for b in stones)
    for (name, (side, px)), b in zip(NAMES, boxes):
        if name.startswith("rune"):
            y1 = b[0].stop
            cx = (b[1].start + b[1].stop) // 2
            piece = im[y1 - h:y1, cx - w // 2:cx - w // 2 + w]
        else:
            piece = im[b[0], b[1]]
        img = Image.fromarray(piece, "RGBA")
        k = px / (img.height if side == "h" else img.width)
        img = img.resize((max(1, round(img.width * k)), max(1, round(img.height * k))), Image.LANCZOS)
        img.save(OUT / f"{name}.png", optimize=True)
        print(f"{name}: {img.width}x{img.height}")


if __name__ == "__main__":
    main()
