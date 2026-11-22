#!/usr/bin/env python3
"""Reads what tests/device_run.gd measured on a phone and says where the frames went wrong.

    python3 tools/device_run_report.py <folder pulled from the phone> [--sheets <folder for picture strips>]

Tables: frame pacing per world and pass, the list of hitches with what the game was doing, the camera's zoom
(reversals = jitter), the scroll's evenness on screen, memory over the run, and the picture bursts that hold a frame
unlike its two neighbours (a flicker).
"""
import json
import sys
from pathlib import Path

import numpy as np

F_CAPTURE, F_BUSY, F_HITSTOP, F_RESULTS, F_ENDED, F_READY = 1, 2, 4, 8, 16, 32


def load(folder: Path):
    meta = json.loads((folder / "meta.json").read_text())
    cols = meta["columns"]
    segs = []
    for s in meta["segments"]:
        if "file" not in s or not (folder / s["file"]).exists():
            continue
        a = np.frombuffer((folder / s["file"]).read_bytes(), dtype="<f4").reshape(-1, len(cols))
        segs.append((s, {c: a[:, i] for i, c in enumerate(cols)}))
    return meta, segs


def near_event(meta, t, span=0.6):
    best = ""
    for at, text in meta["events"]:
        if abs(at - t) <= span and not text.startswith("burst"):
            best = text
    return best


def flags_text(f):
    f = int(f)
    out = []
    for bit, name in ((F_BUSY, "screen change"), (F_HITSTOP, "hit-stop"), (F_RESULTS, "end card"), (F_ENDED, "run over"),
                      (F_READY, "start card")):
        if f & bit:
            out.append(name)
    return ", ".join(out) or "play"


def pacing(meta, segs):
    print("\n## Frame pacing (frames the test itself slowed are left out)\n")
    print("| part | pass | seconds | frames | usual frame ms | fps | 99% ms | worst ms | late >1.5x | dropped >2x | >50 ms | >100 ms |")
    print("|---|---|---|---|---|---|---|---|---|---|---|---|")
    hitches = []
    for s, c in segs:
        dt = c["dt_ms"]
        ok = (c["flags"].astype(int) & F_CAPTURE) == 0
        ok[0] = False
        d = dt[ok]
        if d.size < 10:
            continue
        med = float(np.median(d))
        print("| %s | %s | %.0f | %d | %.2f | %.0f | %.1f | %.0f | %d | %d | %d | %d |" % (
            s["name"], s["pass"], dt.sum() / 1000, d.size, med, 1000 / med, np.percentile(d, 99), d.max(),
            (d > 1.5 * med).sum(), (d > 2.05 * med).sum(), (d > 50).sum(), (d > 100).sum()))
        t = s["t"] + np.cumsum(dt) / 1000
        for i in np.nonzero(ok & (dt > max(2.6 * med, 30.0)))[0]:
            hitches.append((s, float(t[i]), float(dt[i]), float(c["process_ms"][min(i + 1, dt.size - 1)]),
                            c["flags"][i], i))
    print("\n## Hitches (a frame of 30 ms or more), with what the game was doing\n")
    print("| part | pass | at s | frame ms | script ms | during | nearest note |")
    print("|---|---|---|---|---|---|---|")
    for s, t, d, p, f, i in sorted(hitches, key=lambda h: -h[2])[:60]:
        print("| %s | %s | %.1f | %.0f | %.1f | %s | %s |" % (s["name"], s["pass"], t, d, p, flags_text(f), near_event(meta, t)))
    return hitches


def camera(segs):
    print("\n## Camera in worlds 1 and 2: the zoom's steadiness and the scroll's evenness\n")
    print("| part | pass | zoom range | zoom moves (frames) | reversals while zooming | worst zoom step %/frame | scroll step error px (typical) | (worst 1%) | engine delta spread ms |")
    print("|---|---|---|---|---|---|---|---|---|")
    for s, c in segs:
        if s["world"] not in (0, 1):
            continue
        fl = c["flags"].astype(int)
        play = (fl & (F_CAPTURE | F_BUSY | F_RESULTS | F_READY | F_HITSTOP)) == 0
        z = c["scale"]
        ok = play & (z > 0)
        ok[1:] &= ok[:-1]
        dz = np.zeros_like(z)
        dz[1:] = np.where(z[:-1] > 0, z[1:] / np.maximum(z[:-1], 1e-6) - 1.0, 0.0)
        moving = ok & (np.abs(dz) > 0.0006)
        rev = 0
        for i in np.nonzero(moving)[0]:
            if i > 0 and moving[i - 1] and dz[i] * dz[i - 1] < 0:
                rev += 1
        # the scroll: how far the ground moved on screen this frame against a steady pace (its own 9-frame average)
        sc = c["scroll"]
        step = np.zeros_like(sc)
        step[1:] = (sc[1:] - sc[:-1]) * z[1:]
        run = ok & (step > 0.05)
        err = np.array([])
        if run.sum() > 50:
            k = np.ones(9) / 9
            smooth = np.convolve(step, k, mode="same")
            steady = run & (np.convolve(run.astype(float), k, mode="same") > 0.99)
            err = np.abs(step - smooth)[steady]
        delta = c["delta_ms"][ok]
        print("| %s | %s | %.2f-%.2f | %d | %d | %.2f | %s | %s | %.2f |" % (
            s["name"], s["pass"], z[ok].min() if ok.any() else 0, z[ok].max() if ok.any() else 0, moving.sum(), rev,
            100 * np.abs(dz[moving]).max() if moving.any() else 0,
            "%.2f" % np.median(err) if err.size else "-", "%.2f" % np.percentile(err, 99) if err.size else "-",
            np.percentile(delta, 95) - np.percentile(delta, 5) if delta.size else 0))


def memory(meta):
    sec = np.array(meta["seconds"], dtype=float)
    if sec.size == 0:
        return
    print("\n## Memory over the run\n")
    print("| | at the start | in the middle | at the end | highest |")
    print("|---|---|---|---|---|")
    n = len(sec)
    for i, name in ((1, "pictures in memory MB"), (2, "video memory MB"), (3, "engine memory MB"), (4, "nodes"), (5, "objects"),
                    (6, "draw calls a frame")):
        col = sec[:, i]
        print("| %s | %.0f | %.0f | %.0f | %.0f |" % (name, np.median(col[: max(n // 10, 1)]), np.median(col[n // 2 - 3: n // 2 + 3]),
                                              np.median(col[-max(n // 10, 1):]), col.max()))


def bursts(folder: Path, sheets: Path | None):
    try:
        from PIL import Image
    except ImportError:
        print("\n(no Pillow: the picture bursts were not read)")
        return
    groups = {}
    for p in sorted(folder.glob("b*_*.jpg")):
        groups.setdefault(p.name.split("_")[0], []).append(p)
    if not groups:
        return
    print("\n## Picture bursts: a frame unlike both its neighbours is a flicker\n")
    print("| burst | frames | usual change | odd frames (change to each neighbour, neighbours to each other) |")
    print("|---|---|---|---|")
    flagged = []
    for name, files in groups.items():
        ims = [np.asarray(Image.open(p).convert("L").resize((358, 165)), dtype=np.float32) for p in files]
        if len(ims) < 3:
            continue
        d1 = [float(np.abs(ims[i + 1] - ims[i]).mean()) for i in range(len(ims) - 1)]
        usual = float(np.median(d1))
        odd = []
        for i in range(1, len(ims) - 1):
            across = float(np.abs(ims[i + 1] - ims[i - 1]).mean())
            if d1[i - 1] > 2.2 * across + 0.6 and d1[i] > 2.2 * across + 0.6:
                odd.append("frame %d (%.1f, %.1f, %.1f)" % (i, d1[i - 1], d1[i], across))
        luma = [float(im.mean()) for im in ims]
        jump = max(abs(luma[i + 1] - luma[i]) for i in range(len(luma) - 1))
        if odd or jump > 6.0:
            flagged.append((name, files))
        print("| %s | %d | %.2f | %s%s |" % (name, len(ims), usual, "; ".join(odd) or "none",
                                         " (brightness jump %.1f)" % jump if jump > 6.0 else ""))
    if sheets:
        sheets.mkdir(parents=True, exist_ok=True)
        todo = flagged[:6] if flagged else []
        for name, files in todo:
            ims = [Image.open(p) for p in files]
            w, h = ims[0].size
            sheet = Image.new("RGB", (w * 4, h * ((len(ims) + 3) // 4)))
            for i, im in enumerate(ims):
                sheet.paste(im, ((i % 4) * w, (i // 4) * h))
            sheet.save(sheets / ("%s.jpg" % name), quality=88)
        print("\n%d burst(s) flagged%s" % (len(flagged), ", strips in %s" % sheets if todo else ""))


def main():
    folder = Path(sys.argv[1])
    sheets = Path(sys.argv[sys.argv.index("--sheets") + 1]) if "--sheets" in sys.argv else None
    meta, segs = load(folder)
    d = meta["device"]
    print("Device: %s, %s, screen %sx%s at %.0f Hz, window %sx%s, renderer %s (%s), finished: %s" % (
        d["model"], d["os"], d["screen"][0], d["screen"][1], d["refresh"], d["window"][0], d["window"][1], d["renderer"],
        d["driver"], meta["done"]))
    pacing(meta, segs)
    camera(segs)
    memory(meta)
    bursts(folder, sheets)
    print("\n## The run's notes\n")
    for at, text in meta["events"]:
        if not text.startswith("burst"):
            print("%8.2f  %s" % (at, text))


if __name__ == "__main__":
    main()
