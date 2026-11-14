#!/usr/bin/env python3
"""The bandits' two looks (2026-11-12; of three designs shown, the user first chose B, the savanna raiders, "and let
me see them in the game", then, having seen them: "use the 2 versions of the bandits"): look b, the savanna raiders
(assets/art/bandit/<kind>.png), and look a, the user's own two bandits redrawn in the hero's proportions
(<kind>_a.png). Each bandit in the game is one or the other (BanditView.LOOKS).

Their motion is the bandits' own: every drawing of the sheets in the game (the run's 12, the stance, the punch's 2,
the recoil, the leap and the jump's 4) is laid on a pose sheet, and GPT Image 2.6 Sunburst redraws each sheet with
the new character in the same pose in the same cell (kie.py --model sunburst --transparent; prompts
tools/art/gen/kie/world/raider_*.txt, the design sheet as its reference). Each redrawn figure is then given the old
drawing's pivot, measured from its own lowest point and its own middle, at the old drawing's size on the whole
(one scale for a sheet: nothing pulses), and packed with the same data as before (frames, heads, the run's pace).

    python3 tools/art/kie/raiders.py pack b|a|m        gen/kie/raiders/[a_|m_]<kind>_<run|poses>.png -> assets/art/bandit/
                                                       (m: world 2's Moon Masks, 2026-11-14: raider_m_*.txt, the design
                                                       sheet world2/bandits.png cut to ref_m_small/ref_m_big.jpg)
    python3 tools/art/kie/raiders.py gif               build/review/raider_runs.gif (the four runs at their pace)
    python3 tools/art/kie/raiders.py sheets            the pose sheets, gen/kie/raiders/<kind>_<run|poses>_sheet.jpg +
                                                       .json: made ONCE, from the bandits' sheets of commit 8e819d2
                                                       (the motion's source); it refuses to make them from a redrawn sheet
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

NEW = Path(__file__).resolve().parents[3]
GEN = NEW / "tools/art/gen/kie/raiders"
ART = NEW / "assets/art/bandit"
KINDS = ("bandit", "bandit_strong")
## a pose sheet: its frames (indices in the old sheet), columns, rows; the cell of the sheet given to the generator
SHEETS = {"run": (list(range(12)), 4, 3), "poses": ([12, 13, 14, 15, 16, 17, 18, 19, 20], 3, 3)}
SHEET_PX = (1920, 1080)
## a run's own pace (drawings a second), where its stride is not the old bandit's: the caped brute's is longer (his
## planted boot goes back 62 px a drawing, measured on the packed sheet, the old one's 47): at the old 13.7 a second
## his boots slid on the ground
RUN_FPS = {"bandit_strong_a": 10.3}
## drawings painted again alone, each from its own prompt (raider_<kind>_<name>.txt): frame -> name
REDONE = {15: "hit"}
## a sheet's heads drawn this many times their size about the neck, the body unchanged (the owner, 2026-11-14: "the
## bandit are smaller when they are waiting but become bigger when they start running (big head)": Sunburst drew the
## run of look a with a head 1.35 times its stance's, matched by its face on the stance's at every scale: 0.70 to 0.78,
## median 0.74; the other three sheets' runs are within 5 % of their stance)
HEAD_FIT = {"a_bandit_run": 0.69}
## drawings of a sheet drawn this many times the sheet's scale (the caped brute's four jump drawings came out about
## 0.83 of his stance and run, matched by the face: he shrank as he leapt; at 1.18 his face matched and his body
## stood bigger than his stance: 1.12, between them)
FRAME_FIT = {"a_bandit_strong": {17: 1.12, 18: 1.12, 19: 1.12, 20: 1.12}}
HEAD_TALL = 0.36  ## its head, of its figure's height (fit_head)
PINCH_OUT = 1.7  ## the warp reaches this many times the head's ellipse out
SOLE_REACH = 30  ## px over its pivot's line a boot's lowest point may be and still have a sole (14 units: HeroView.SOLE_FADE)
FOOT = 34  # px over a cell's bottom edge where a drawing's pivot (the ground under it) is put
PAD = 3
ATLAS_W = 1024


def rgba(path) -> np.ndarray:
    return np.asarray(Image.open(path).convert("RGBA")).astype(np.float32) / 255.0


def old_frames(kind: str, ref: str = "") -> tuple:
    """The sheet in the game (or at a git ref) and its data."""
    data = json.loads((ART / f"{kind}.json").read_text())
    return rgba(ART / f"{kind}.png"), data


def middle(a: np.ndarray) -> float:
    """The middle of its trunk: the median opaque column of the middle half of its height (not its cape or braid)."""
    ys, xs = np.nonzero(a[..., 3] > 0.5)
    y0, y1 = ys.min(), ys.max()
    band = (ys > y0 + (y1 - y0) * 0.25) & (ys < y0 + (y1 - y0) * 0.75)
    return float(np.median(xs[band]))


def sheets() -> None:
    if (GEN / "bandit_run_sheet.json").exists():
        raise SystemExit("the pose sheets are made: they come from the bandits' sheets of commit 8e819d2, not from a redrawn one")
    GEN.mkdir(parents=True, exist_ok=True)
    for kind in KINDS:
        atlas, d = old_frames(kind)
        for name, (frames, cols, rows) in SHEETS.items():
            cw, ch = SHEET_PX[0] // cols, SHEET_PX[1] // rows
            tall = max(d["frames"][i][5] for i in frames)  # the tallest reach over a pivot
            k = min((ch - FOOT - 12) / tall, 1.0)
            sheet = Image.new("RGB", SHEET_PX, (226, 222, 214))
            meta = []
            for n, i in enumerate(frames):
                x, y, w, h, px, py = d["frames"][i]
                f = atlas[int(y):int(y + h), int(x):int(x + w)]
                im = Image.fromarray((f * 255 + 0.5).astype(np.uint8), "RGBA").resize((round(w * k), round(h * k)), Image.LANCZOS)
                cx, cy = (n % cols) * cw + cw // 2, (n // cols) * ch + ch - FOOT  # the pivot, in the sheet
                sheet.paste(im, (round(cx - px * k), round(cy - py * k)), im)
                ys, xs = np.nonzero(f[..., 3] > 0.5)
                meta.append({"frame": i, "k": k, "height": float(ys.max() - ys.min() + 1),
                             "under": float(py - (ys.max() + 1)),  # px from its lowest point down to its pivot
                             "aside": float(px - middle(f)), "head": d["head"][i]})
            sheet.save(GEN / f"{kind}_{name}_sheet.jpg", quality=93)
            (GEN / f"{kind}_{name}_sheet.json").write_text(json.dumps(meta))
            print(GEN / f"{kind}_{name}_sheet.jpg", "x%.2f" % k)


def figures(path: Path, cols: int, rows: int) -> list:
    """The figures of a redrawn sheet, each whole (a braid's tuft or a cape's tip apart from it goes with the cell its
    middle is in), premultiplied."""
    a = rgba(path)
    a[..., :3] *= a[..., 3:4]
    h, w = a.shape[:2]
    lab, n = ndi.label(a[..., 3] > 0.3)
    owner = {}
    for i, sl in enumerate(ndi.find_objects(lab), 1):
        piece = lab[sl] == i
        if int(piece.sum()) < 300:
            continue
        cy, cx = ndi.center_of_mass(piece)
        owner[i] = int((cy + sl[0].start) / (h / rows)) * cols + int((cx + sl[1].start) / (w / cols))
    out = []
    for c in range(cols * rows):
        mine = np.isin(lab, [i for i, o in owner.items() if o == c])
        ys, xs = np.nonzero(mine)
        y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
        soft = ndi.binary_dilation(mine, iterations=3)[y0:y1, x0:x1]
        out.append(a[y0:y1, x0:x1] * soft[..., None])
    return out


def resized(a: np.ndarray, k: float) -> np.ndarray:
    size = (max(round(a.shape[1] * k), 1), max(round(a.shape[0] * k), 1))
    return np.clip(np.dstack([np.asarray(Image.fromarray(a[..., q]).resize(size, Image.LANCZOS)) for q in range(4)]), 0, 1)


def head_of(a: np.ndarray) -> tuple:
    """The middle of its head: the top sixth of its height (its horns or its braid's root with it)."""
    ys, xs = np.nonzero(a[..., 3] > 0.5)
    y0, y1 = ys.min(), ys.max()
    top = ys < y0 + (y1 - y0) * 0.17
    return float(np.median(xs[top])), float(y0 + (y1 - y0) * 0.1)


def fit_head(f: np.ndarray, s: float) -> np.ndarray:
    """A drawing (premultiplied) with its head `s` times its size, as a liquify pinch draws it: an ellipse round the
    head (HEAD_TALL of the figure's height, as wide as its wrap's dome, centred under the dome) drawn `s` times its size
    about its middle, and the band round it out to PINCH_OUT times the ellipse stretched to meet the drawing unchanged
    (one continuous warp: no seam, no gap at the scarf, the neck a little longer)."""
    al = f[..., 3]
    rgb = f[..., :3] / np.maximum(al[..., None], 1e-4)
    ys = np.nonzero(al > 0.5)[0]
    top, tall = int(ys.min()), float(ys.max() - ys.min())
    dark = (al > 0.5) & (rgb.max(-1) < 0.34) & (rgb.max(-1) - rgb.min(-1) < 0.1)
    dark[int(top + tall * 0.2):] = False
    lab, _ = ndi.label(ndi.binary_closing(dark, iterations=2))
    ty, tx = np.nonzero(lab[top:top + 6] > 0)
    cap = lab == lab[top + ty[0], tx[0]]
    cy, cx = np.nonzero(cap)
    dome = [c for c in range(cx.min(), cx.max() + 1) if cap[:, c].any() and np.nonzero(cap[:, c])[0].min() < cy.min() + 14]
    rx = (max(dome) - min(dome)) * 0.5 + 6.0
    ry = tall * HEAD_TALL * 0.5
    ox, oy = (max(dome) + min(dome)) * 0.5, top + ry
    h, w = al.shape
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    dx, dy = (xx - ox) / rx, (yy - oy) / ry
    rho = np.sqrt(dx * dx + dy * dy)  # dest radius, in ellipses
    src = np.where(rho <= s, rho / s, 1.0 + (rho - s) * (PINCH_OUT - 1.0) / (PINCH_OUT - s))
    src = np.where(rho >= PINCH_OUT, rho, src)
    k = src / np.maximum(rho, 1e-6)
    sx, sy = ox + (xx - ox) * k, oy + (yy - oy) * k
    return np.dstack([ndi.map_coordinates(f[..., q], [sy, sx], order=3, mode="constant") for q in range(4)]).clip(0, 1)


def soles(f: np.ndarray, px: float, py: float) -> list:
    """Its boots near the ground (as hero_frames.json's "soles"): each run of columns whose lowest drawn pixel is within
    SOLE_REACH px over the pivot's line, [left, right, its lowest point], px from the pivot."""
    solid = f[..., 3] > 0.5
    cols = np.nonzero(solid.any(axis=0))[0]
    low = {int(c): int(np.nonzero(solid[:, c])[0].max()) + 1 for c in cols}
    near = [c for c in sorted(low) if low[c] >= py - SOLE_REACH]
    out, run = [], []
    for c in near + [None]:
        if c is not None and (not run or c - run[-1] <= 2):
            run.append(c)
            continue
        if len(run) >= 6:
            out.append([round(run[0] - px, 1), round(run[-1] + 1 - px, 1), round(max(low[q] for q in run) - py, 1)])
        run = [c] if c is not None else []
    return out


def eyes_of(f: np.ndarray, px: float, py: float) -> list:
    """(world 2's Moon Masks) the middle of its mask's glowing eyes, from its pivot (px), or None: the turquoise pixels
    in the top third of the figure (BanditView.flare draws the flare there)."""
    a = f[..., 3] > 0.5
    ys, xs = np.nonzero(a)
    top = ys.min() + (ys.max() - ys.min()) * 0.33
    r, g, b = f[..., 0], f[..., 1], f[..., 2]
    glow = a & (g > 0.4) & (b > 0.35) & (g - r > 0.15)  # (the big one's teal lines on black ebony are darker)
    glow[int(top):] = False
    gy, gx = np.nonzero(glow)
    if len(gx) < 4:
        return None
    return [round(float(gx.mean()) - px, 1), round(float(gy.mean()) - py, 1)]


def pack(look: str) -> None:
    pre, post = {"b": ("", ""), "a": ("a_", "_a"), "m": ("m_", "_m")}[look]
    for kind in KINDS:
        _, old = old_frames(kind)
        frames = {}
        for name, (ids, cols, rows) in SHEETS.items():
            meta = json.loads((GEN / f"{kind}_{name}_sheet.json").read_text())
            figs = figures(GEN / f"{pre}{kind}_{name}.png", cols, rows)
            heights = [np.nonzero(f[..., 3] > 0.5)[0].ptp() + 1 for f in figs]
            # one scale for the sheet: its drawings as tall as the old ones on the whole (the median of the ratios)
            k = float(np.median([m["height"] / h for m, h in zip(meta, heights)]))
            print(f"{kind} {name}: x{k:.3f} (each drawing's own would be",
                  " ".join("%.2f" % (m["height"] / h) for m, h in zip(meta, heights)) + ")")
            for m, f, h in zip(meta, figs, heights):
                one = GEN / f"{pre}{kind}_{REDONE.get(m['frame'], '')}.png"
                if m["frame"] in REDONE and one.exists():
                    # a pose painted again alone (the sheet's came out as another man): as tall as the sheet's was
                    f = figures(one, 1, 1)[0]
                    f = resized(f, h * k / (np.nonzero(f[..., 3] > 0.5)[0].ptp() + 1))
                else:
                    f = resized(f, k * FRAME_FIT.get(f"{pre}{kind}", {}).get(m["frame"], 1.0))
                if f"{pre}{kind}_{name}" in HEAD_FIT:
                    f = fit_head(f, HEAD_FIT[f"{pre}{kind}_{name}"])
                ys, xs = np.nonzero(f[..., 3] > 0.5)
                pivot = (middle(f) + m["aside"], float(ys.max() + 1) + m["under"])
                frames[m["frame"]] = (f, pivot)
        order = sorted(frames)
        sizes = [(frames[i][0].shape[1] + 2 * PAD, frames[i][0].shape[0] + 2 * PAD) for i in order]
        at, x, y, row = [], 0, 0, 0
        for w, h in sizes:  # rows of drawings, in their order
            if x + w > ATLAS_W:
                x, y, row = 0, y + row, 0
            at.append((x, y))
            x += w
            row = max(row, h)
        atlas = np.zeros((y + row, ATLAS_W, 4), np.float32)
        rects, heads, feet, eyes = [], [], [], []
        for i, (ax, ay), (w, h) in zip(order, at, sizes):
            f, (px, py) = frames[i]
            atlas[ay + PAD:ay + PAD + f.shape[0], ax + PAD:ax + PAD + f.shape[1]] = f
            rects.append([ax, ay, w, h, round(px + PAD, 2), round(py + PAD, 2)])
            hx, hy = head_of(f)
            heads.append([round(hx - px, 1), round(hy - py, 1)])
            feet.append(soles(f, px, py))
            eyes.append(eyes_of(f, px, py) if look == "m" else None)
        al = atlas[..., 3:4]
        rgb = np.where(al > 1e-4, atlas[..., :3] / np.maximum(al, 1e-4), 0.0)
        Image.fromarray((np.dstack([rgb, al[..., 0]]).clip(0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(ART / f"{kind}{post}.png")
        data = dict(old)
        data.update({"frames": rects, "head": heads, "soles": feet})
        if look == "m":
            data["eyes"] = eyes
        if kind + post in RUN_FPS:
            data["run_fps"] = RUN_FPS[kind + post]
        (ART / f"{kind}{post}.json").write_text(json.dumps(data, indent=1))
        print(f"{kind}{post}: {len(rects)} drawings, {atlas.shape[1]}x{atlas.shape[0]}")


def gif() -> None:
    out = NEW / "build/review"
    out.mkdir(parents=True, exist_ok=True)
    strips = []
    for kind in ("bandit", "bandit_a", "bandit_strong", "bandit_strong_a"):
        if (ART / f"{kind}.json").exists():
            strips.append((rgba(ART / f"{kind}.png"), json.loads((ART / f"{kind}.json").read_text())))
    w, h = 460, 400
    n = 24
    pics = []
    for t in range(n):
        im = Image.new("RGB", (w * len(strips), h), (222, 196, 140))
        for j, (atlas, d) in enumerate(strips):
            i = int(t / n * 2 * 12 * d["run_fps"] / max(s[1]["run_fps"] for s in strips)) % 12
            x, y, fw, fh, px, py = d["frames"][i]
            f = Image.fromarray((atlas[int(y):int(y + fh), int(x):int(x + fw)] * 255 + 0.5).astype(np.uint8), "RGBA")
            im.paste(f, (round(j * w + w / 2 - px), round(h - 30 - py)), f)
        pics.append(im)
    pics[0].save(out / "raider_runs.gif", save_all=True, append_images=pics[1:], duration=round(1000 * 2 * 12 / n / max(s[1]["run_fps"] for s in strips)), loop=0)
    print(out / "raider_runs.gif")


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    if cmd == "sheets":
        sheets()
    elif cmd == "pack":
        pack(sys.argv[2] if len(sys.argv) > 2 else "b")
    elif cmd == "gif":
        gif()
    else:
        raise SystemExit(__doc__)
