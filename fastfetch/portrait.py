#!/usr/bin/env python3
"""Turn the account picture into a pixel-art Fastfetch emblem.

    portrait.py MODEL [SRC] [OUT] [--pixels N] [--tones N] [--head F]

MODEL     MODNet portrait-matting ONNX model (fastfetch/install.sh fetches it)
SRC       the picture, default ~/.face (the account picture)
OUT       default ~/Pictures/ryoemblems/kamal.png
--pixels  pixel grid across the emblem (80)
--tones   grey levels (8)
--head    crop width as a multiple of the head's width (1.75)

The person is cut out of the background with MODNet, cropped to head and
shoulders, turned to grey, then pixelated to a PIXELS x PIXELS grid with a few
grey tones and a 4x4 Bayer dither, the same dither the edges and the fade at the
shoulders use. Nothing frames it: the pixels sit straight on the terminal.
Needs Pillow, NumPy and onnxruntime.
"""
import argparse
import os
from pathlib import Path

import numpy as np
import onnxruntime as ort
from PIL import Image, ImageFilter, ImageOps

MATTE = 512                      # MODNet's reference size (a multiple of 32)
WORK = 1024                      # working resolution before pixelation
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16 + 1 / 32
INK, PAPER = 34, 254             # darkest/lightest grey; the floor keeps a black
                                 # shirt visible against a dark terminal


def matte(model, im):
    """Alpha (0..255, full size) of the person in im."""
    x = np.asarray(im.resize((MATTE, MATTE), Image.BILINEAR), np.float32) / 255
    x = ((x - 0.5) / 0.5).transpose(2, 0, 1)[None]
    sess = ort.InferenceSession(model, providers=["CPUExecutionProvider"])
    a = sess.run(None, {sess.get_inputs()[0].name: x})[0][0, 0]
    alpha = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).resize(im.size, Image.LANCZOS)
    # Choke the edge a little so no light fringe from the old background is left.
    return alpha.filter(ImageFilter.MinFilter(5)).filter(ImageFilter.GaussianBlur(1.5))


def head_crop(alpha, head):
    """A square box around the head and shoulders, sized from the head's width."""
    w, h = alpha.size
    a = np.asarray(alpha) > 128
    rows = np.where(a.any(1))[0]
    if rows.size == 0:
        raise SystemExit("no person found in the picture")
    top = rows[0]
    band = a[top + int(h * 0.12): top + int(h * 0.22)]   # the head, below the hair
    cols = np.where(band.any(0))[0] if band.any() else np.where(a.any(0))[0]
    cx = (cols[0] + cols[-1]) / 2
    side = min(int((cols[-1] - cols[0]) * head), w, h)
    x0 = int(min(max(cx - side / 2, 0), w - side))
    y0 = int(min(max(top - side * 0.05, 0), h - side))
    return x0, y0, x0 + side, y0 + side


def pixelate(gray, alpha, n, tones):
    g = np.asarray(gray.resize((n, n), Image.BOX), float) / 255
    a = np.asarray(alpha.resize((n, n), Image.BOX), float) / 255
    t = np.tile(BAYER, (n // 4 + 1, n // 4 + 1))[:n, :n]
    g *= tones - 1
    g = (np.floor(g) + (g - np.floor(g) > t)) / (tones - 1)
    out = np.zeros((n, n, 4), np.uint8)
    out[..., :3] = (INK + g * (PAPER - INK)).astype(np.uint8)[..., None]
    # The cutoff drops the faintest fade, where only every fourth Bayer row
    # passes and leaves a detached line of dots.
    out[..., 3] = ((a > t) & (a > 0.2)) * 255
    return Image.fromarray(out)


def portrait(model, src, n, tones, head):
    im = ImageOps.exif_transpose(Image.open(src)).convert("RGB")
    alpha = matte(model, im)
    box = head_crop(alpha, head)
    gray = ImageOps.grayscale(im.crop(box).resize((WORK, WORK), Image.LANCZOS))
    gray = ImageOps.autocontrast(gray, cutoff=1)
    alpha = alpha.crop(box).resize((WORK, WORK), Image.LANCZOS)
    # The shoulders dissolve over the bottom fifth instead of ending in a cut.
    fade = np.clip((1 - np.arange(WORK) / WORK) / 0.22, 0, 1)[:, None]
    alpha = Image.fromarray((np.asarray(alpha, float) * fade).astype(np.uint8))
    small = pixelate(gray, alpha, n, tones)
    # Whole-number upscale, so kitty gets crisp square pixels.
    return small.resize((n * (WORK // n),) * 2, Image.NEAREST)


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("model")
    ap.add_argument("src", nargs="?", default="~/.face")
    ap.add_argument("out", nargs="?", default="~/Pictures/ryoemblems/kamal.png")
    ap.add_argument("--pixels", type=int, default=80)
    ap.add_argument("--tones", type=int, default=8)
    ap.add_argument("--head", type=float, default=1.75)
    a = ap.parse_args()
    out = Path(os.path.expanduser(a.out))
    out.parent.mkdir(parents=True, exist_ok=True)
    tmp = out.with_suffix(".tmp.png")
    portrait(a.model, os.path.expanduser(a.src), a.pixels, a.tones, a.head).save(tmp)
    os.replace(tmp, out)
    print(out)


if __name__ == "__main__":
    main()
