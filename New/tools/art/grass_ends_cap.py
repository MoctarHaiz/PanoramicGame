"""grass_ends.png from grass_cap.png: the rounded ends of a top cut from the turf itself.

The owner, 2026-11-13, on a floating ledge: "the floating grass that looks weird (we feel there are many
incoherent grass that are used)". The ends (terrain.py's painted lime curls) and the drapes hanging from them were
drawn in another language than the turf along the tops (grass_cap.png, kie.ai). Here each end is a piece of that
same turf, its columns bent down over the corner (a quarter circle), so the band and its dark fringe wrap the open
side as one picture with the strip; it melts into the strip drawn under it (TerrainView: the cap runs on under the
end, short of its corner).

Layout as before (TerrainView END_OUT, END_FADE, END_W, END_H; 2 px a unit): two pieces of 108 x 100 px, the left
end (12 units past the open side, the cell, 10 units over the next cell) then the right end (its mirror).

    python3 tools/art/grass_ends_cap.py
"""
import os

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
WORLD = os.path.join(HERE, "..", "..", "assets", "art", "world")
PX = 2
END_OUT, END_FADE, T, END_H = 12, 10, 32, 50
W = (END_OUT + T + END_FADE) * PX  # 108
H = END_H * PX  # 100
SURFACE = 24  # px: the walking line in the strip (TerrainView CAP_ABOVE)
RC = 16.0  # px: the radius the walking line turns round at the corner
CX = END_OUT * PX + 12.0  # px: the corner's centre, 6 units inside the open side
CY = SURFACE + RC
THETA_MAX = 1.95  # how far round it wraps (radians from straight up: a little past level)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def left_end(cap: np.ndarray, at: int, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    # (2026-11-13: the picture's own colours. turf.gdshader's light was baked here before the bend, line for line, and the
    # ends drawn with plain ink: the strip's light moved on twice and the ends kept the old one (two yellow flames at the
    # ends of every mat, then a pale band that stopped at them). That shader sorts the picture's colours into its tones
    # now, whatever its rows, and draws the ends too: no copy of it to keep in step here.)
    src = cap[:, at:at + W].astype(np.float32)
    ys = np.arange(H, dtype=np.float32)[:, None] * np.ones((1, W), np.float32)
    xs = np.arange(W, dtype=np.float32)[None, :] * np.ones((H, 1), np.float32)
    # the turf wrapped round the corner: left of the corner's centre each pixel reads the strip by its angle (the
    # arc along the walking line) and its distance from the centre (height over the walking line)
    rho = np.hypot(xs - CX, ys - CY)
    theta = np.arctan2(CX - xs, CY - ys)  # 0 straight up, pi / 2 out over the open side, pi straight down
    wrap = (xs < CX) & (theta <= THETA_MAX)
    sx = np.where(wrap, CX - theta * RC, np.maximum(xs, CX))
    # (round the corner it reads the band's green under the straw lip: its outer face is turf, not the lit walking line)
    sy = np.where(wrap, CY - rho + 12.0 * smooth(0.3, 0.8, theta), ys)
    ix = np.clip(np.round(sx).astype(int), 0, W - 1)
    iy = np.round(sy).astype(int)
    out = src[np.clip(iy, 0, H - 1), ix]
    a = out[..., 3] * ((iy >= 0) & (iy < H))
    # the wrap ends a little past level, ragged (its own blades); under it the band and its fringe (the strip's at the
    # corner's centre) recede as they go down, a slope, not a cut
    jag = np.convolve(rng.uniform(-0.12, 0.12, W), np.ones(5) / 5, "same")[None, :]
    under = (xs < CX) & ~wrap
    recede = CX - RC * 0.9 + np.maximum(ys - CY, 0.0) * 0.8 + rng.uniform(-1.5, 1.5, H)[:, None]
    a *= np.where(under, smooth(recede - 2.0, recede + 2.0, xs) * (ys > CY), 1.0)
    # (not at the corner's centre itself, where the angle turns right round within a pixel: a slit one pixel high was
    # cut there, which turf.gdshader's ink line drew as a small cross on the mat's face)
    a *= np.where(wrap & (rho > 8.0), 1.0 - smooth(THETA_MAX - 0.3, THETA_MAX + 0.02 + jag, theta) * (ys < CY + 2), 1.0)
    # (2026-11-13, the director: "the ragged yellow bits at the two ends of the mat": round the corner the blades over the
    # walking line are left off, the band's clean rounded edge in the turf's own green; they stay where it joins the strip)
    a *= np.where(wrap, 1.0 - smooth(0.3, 0.75, theta) * smooth(RC + 1.0, RC + 3.5, rho), 1.0)
    # nothing reaching the piece's bottom (into the strip under it: turf.gdshader's MELT_FROM, MELT_TO, on the screen: an
    # alpha baked here was cut at its middle by that shader's crisp silhouette, a ruled end across the mat)
    a *= 1.0 - smooth(H - 14, H - 2, ys)
    out[..., 3] = a
    # the outer face turns from the light (darker as it turns down: a tone lower in turf.gdshader's sorting)
    shade = 1.0 - 0.16 * smooth(0.9, THETA_MAX, np.where(xs < CX, theta, 0.0))
    out[..., :3] *= shade[..., None]
    return np.clip(out, 0, 255).astype(np.uint8)


def main() -> None:
    cap = np.array(Image.open(os.path.join(WORLD, "grass_cap.png")).convert("RGBA"))
    left = left_end(cap, 610, 3)
    right = left_end(cap, 1330, 5)[:, ::-1]
    sheet = np.concatenate([left, right], axis=1)
    Image.fromarray(sheet, "RGBA").save(os.path.join(WORLD, "grass_ends.png"))
    print("grass_ends.png", sheet.shape)


if __name__ == "__main__":
    main()
