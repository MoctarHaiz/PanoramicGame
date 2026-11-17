#!/usr/bin/env python3
"""(the owner, 2026-11-16, on the hero kneeling in the savanna when swiped down: "generate an animation cycle like he
is on a skateboard or something more african since it is in the savanna, imagine") Swiped down, he drops his cowhide
war shield (an isihlangu, its staff and lacing, its rim beaded like his ring) and sand-surfs on it: his ride cycle,
assets/art/hero/hero_ride.png and hero_ride.json, a page of its own (HeroView.frames_data(): &"ride").

The drawings: one Nano Banana 2 sheet, 2 columns by 4 rows (kie.py gen hero_ride_1 --prompt p_hero_ride.txt --ref
ref_hero_run3.png guide_2x4.png ref_hero_ring.png --aspect 1:1 --res 2K), cut by ride_cut.py. Its cells 2 and 4
(his armoured fist raised, his head far forward) differ most from the rest (ride_order(): the mean colour step
between two drawings at their best fit); the six others play as one loop of a slow bob, the order the steps are
least in.

Every drawing stands on the shield's underside (its lowest row: the ground) and is set across by his body: each
drawing's left-right place is the one that fits it best on the drawings before and after it, so his body holds
still over the shield while his scarf flutters and his knees give. Brought to his size by his head against his run's
(k: the drawings are drawn larger than his air sheet's, the hair's area misleads here).

(polish round 27) The page holds his shield alone too (ride_shield.py: the first drawing's shield, his boots taken
off it), and its origin: the point that lies on the first drawing's origin, where he stands; when he plunges into the
Moon Lake off it, it stays on the water (HeroView.shield_left()).

    python3 tools/art/kie/ride_cut.py
    python3 tools/art/kie/ride_shield.py
    python3 tools/art/kie/ride_pack.py
"""
import json
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from hero_pack import GEN, OUT, PAD, rgba, resized  # noqa: E402
from swim_pack import pack  # noqa: E402
from PIL import Image  # noqa: E402

CUT = GEN / "hero_ride_cut"
## the loop: from his highest stance down to his lowest and up again in one step (hair above the shield 431, 426,
## 425, 423, 417, 402 px), each step one of the least
ORDER = [0, 7, 3, 6, 5, 1]
FPS = 10.0
K = 0.56  # the sheet's px -> atlas px: his head a little under his run's (the shield long under him: "large relative to the hero")


def body(a: np.ndarray, bottom: int) -> np.ndarray:
    """His body above the shield, on a canvas set on the shield's lowest row, at half size."""
    top = a[: max(1, bottom - 120)]
    can = np.zeros((380, a.shape[1] + 200, 4), np.float32)
    h = min(380, top.shape[0])
    can[380 - h:, 100:100 + a.shape[1]] = top[-h:]
    return can[::2, ::2]


def step(p: np.ndarray, q: np.ndarray, dx: int) -> float:
    w = min(p.shape[1], q.shape[1])
    p, q = p[:, :w], np.roll(q[:, :w], dx, axis=1)
    m = np.maximum(p[..., 3], q[..., 3])
    d = np.abs(p[..., :3] * p[..., 3:] - q[..., :3] * q[..., 3:]).sum(-1) + np.abs(p[..., 3] - q[..., 3])
    return float((d * m).sum() / m.sum())


def fit(p: np.ndarray, q: np.ndarray) -> tuple:
    """(the colour step, q's shift in sheet px) at q's best left-right fit on p."""
    s, dx = min((step(p, q, dx), dx) for dx in range(-30, 31))
    return s, dx * 2


def main() -> None:
    cells = json.loads((CUT / "cells.json").read_text())
    raw = [rgba(CUT / ("%02d.png" % i)) for i in ORDER]
    bodies = [body(a, cells["%02d" % i]["shield"]["bottom"]) for a, i in zip(raw, ORDER)]
    # each drawing's place (sheet px) from its fit on the one before; the loop's leftover spread over it
    n = len(ORDER)
    shifts = []
    for j in range(n):
        s, dx = fit(bodies[j], bodies[(j + 1) % n])
        shifts.append(dx)
        print("%02d -> %02d  step %.3f  shift %+d" % (ORDER[j], ORDER[(j + 1) % n], s, dx))
    place = np.cumsum([0] + shifts[:-1]).astype(np.float64)
    place -= np.arange(n) * (sum(shifts) / n)
    hips = np.median([cells["%02d" % i]["hips"]["x"] + place[j] for j, i in enumerate(ORDER)])
    pics, frames = [], []
    for j, (a, i) in enumerate(zip(raw, ORDER)):
        r = resized(a, K)
        x = round((hips - place[j]) * K, 1)  # his hips over his box, in this drawing's own px
        pics.append(r)
        frames.append({"hips": [x, round(r.shape[0] * 0.45, 1)], "origin": [x, float(r.shape[0] - 1)]})
    cut = json.loads((CUT / "shield.json").read_text())
    assert cut["cell"] == "%02d" % ORDER[0]
    shield = resized(rgba(CUT / "shield.png"), K)
    pics.append(shield)
    w, h, spots = pack([(p.shape[1] + 2 * PAD, p.shape[0] + 2 * PAD) for p in pics])
    page = np.zeros((h, w, 4), np.float32)
    for (a, f), (x0, y0) in zip(zip(pics, frames + [{}]), spots):
        x0, y0 = x0 + PAD, y0 + PAD
        page[y0:y0 + a.shape[0], x0:x0 + a.shape[1]] = a
        f["page"] = 0
        f["region"] = [x0, y0, a.shape[1], a.shape[0]]
    first = frames[0]["origin"]
    lone = {"region": [spots[-1][0] + PAD, spots[-1][1] + PAD, shield.shape[1], shield.shape[0]],
            "origin": [first[0], round(first[1] - cut["top"] * K, 1)]}
    Image.fromarray((page * 255.0 + 0.5).astype(np.uint8), "RGBA").save(OUT / "hero_ride.png", optimize=True)
    (OUT / "hero_ride.json").write_text(json.dumps({"page": "hero_ride.png", "fps": FPS, "loop": True,
                                                    "frames": frames, "shield": lone}, indent=1))
    print("hero_ride.png %d x %d, %d drawings, places %s" % (w, h, n, place.round(1)))


if __name__ == "__main__":
    main()
