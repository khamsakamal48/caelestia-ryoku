#!/usr/bin/env python3
"""Turn the account picture into a Fastfetch emblem in Ryoku's palette.

    python3 -I fastfetch/portrait.py [SRC] [OUT] [--zoom Z] [--center X,Y]

SRC  defaults to ~/.face (the account picture)
OUT  defaults to ~/Pictures/ryoemblems/kamal.png
--zoom    side of the square crop as a fraction of the shorter edge (0.70)
--center  crop centre as fractions of width,height (0.5,0.37: a head-and-
          shoulders photo has the face above the middle)

The picture is cropped square around the face, turned to a warm ink->cream
duotone (the cream of Ryoku's own emblem), its edges faded so a busy background
falls away, cut to a circle and ringed in Ryoku red. The output is a
1024x1024 transparent PNG; kitty draws it at full resolution.
Needs Pillow and NumPy (python-pillow, python-numpy).
"""
import argparse
import os
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageOps

S = 1024                      # output size
SS = 4                        # supersampling for the circle edges
INK = np.array([20, 16, 14])  # shadows: a warm near-black
CREAM = np.array([236, 226, 208])
RED = (226, 52, 42, 255)      # Ryoku's accent, as in the readout keys
FACE_R, RING_R, RING_W = 0.465, 0.49, 30 / SS / S  # radii as fractions of S


def disc(radius, outline=None, width=0):
    im = Image.new("L" if outline is None else "RGBA", (S * SS, S * SS), 0)
    c, r = S * SS // 2, int(S * SS * radius)
    box = (c - r, c - r, c + r, c + r)
    if outline is None:
        ImageDraw.Draw(im).ellipse(box, 255)
    else:
        ImageDraw.Draw(im).ellipse(box, outline=outline, width=width)
    return im.resize((S, S), Image.LANCZOS)


def portrait(src, zoom, center):
    im = ImageOps.exif_transpose(Image.open(src)).convert("RGB")
    w, h = im.size
    side = min(w, h) * zoom
    cx, cy = w * center[0], h * center[1]
    x0 = min(max(cx - side / 2, 0), w - side)
    y0 = min(max(cy - side / 2, 0), h - side)
    im = im.crop((round(x0), round(y0), round(x0 + side), round(y0 + side)))
    im = im.resize((S, S), Image.LANCZOS)

    lum = np.asarray(ImageOps.autocontrast(ImageOps.grayscale(im), cutoff=1), float) / 255
    # Vignette: full strength on the face, dimming towards the rim.
    yy, xx = np.mgrid[0:S, 0:S]
    d = np.hypot((xx - S * 0.5) / (S * 0.36), (yy - S * 0.46) / (S * 0.44))
    lum = np.clip(lum * np.clip(1.25 - 0.55 * d ** 2, 0.25, 1), 0, 1)[..., None]
    rgb = (INK * (1 - lum) + CREAM * lum).astype(np.uint8)

    out = Image.fromarray(rgb).convert("RGBA")
    out.putalpha(disc(FACE_R))
    return Image.alpha_composite(out, disc(RING_R, outline=RED, width=30))


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("src", nargs="?", default="~/.face")
    ap.add_argument("out", nargs="?", default="~/Pictures/ryoemblems/kamal.png")
    ap.add_argument("--zoom", type=float, default=0.70)
    ap.add_argument("--center", default="0.5,0.37")
    a = ap.parse_args()
    center = tuple(float(v) for v in a.center.split(","))
    out = Path(os.path.expanduser(a.out))
    out.parent.mkdir(parents=True, exist_ok=True)
    tmp = out.with_suffix(".tmp.png")
    portrait(os.path.expanduser(a.src), a.zoom, center).save(tmp)
    os.replace(tmp, out)
    print(out)


if __name__ == "__main__":
    main()
