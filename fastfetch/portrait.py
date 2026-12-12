#!/usr/bin/env python3
"""Turn the account picture into a pixel-art Fastfetch emblem.

    portrait.py MODEL [SRC] [OUT] [--pixels N] [--tones N] [--head F]
                [--background keep|dissolve|cut] [--tint HEX | --photo]

MODEL     MODNet portrait-matting ONNX model (fastfetch/install.sh fetches it)
SRC       the picture, default ~/.face (the account picture)
OUT       default ~/Pictures/ryoemblems/kamal.png
--pixels  pixel grid across the emblem (128)
--tones   grey levels (8)
--head    crop width as a multiple of the head's width (1.75)
--background
          keep: the photo's background, dimmed to half (default)
          dissolve: the same, its edges breaking up into the dither
          cut: the person alone, shoulders fading out at the bottom
--radius F, --corner-power P
          round the corners: radius as a fraction of the side, shape as
          Hyprland's rounding_power
--tint HEX  no pixels: black and white with HEX in the mid-tones
--photo   skip the grey and the pixels: the crop in its own colours

MODNet finds the person, which sets the head-and-shoulders crop and dims the
background (or cuts it away). The picture is turned to grey, then pixelated to a
PIXELS x PIXELS grid with a few grey tones and a 4x4 Bayer dither.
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
DIM = 0.5                        # background brightness when it is kept
BLACK, WHITE = np.array([8, 6, 6.]), np.array([252, 250, 250.])
MID_GREY = np.array([140, 140, 140.])
TINT = 0.85                      # how much of the mid-tones the tint takes
TINT_HI = 0.18                   # ... and of the highlights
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


def edge_fade(margin):
    """1 inside, falling to 0 over `margin` (fraction of the side) at each edge."""
    r = np.arange(WORK) / (WORK - 1)
    ramp = np.clip(np.minimum(r, 1 - r) / margin, 0, 1)
    return np.minimum.outer(ramp, ramp)


def hex_rgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float)


def tinted(gray, tint):
    """Black and white, with the tint washing only the mid-tones."""
    g = np.asarray(gray, float) / 255
    t = hex_rgb(tint)
    mid = MID_GREY * (1 - TINT) + t * 0.75 * TINT
    low = BLACK * 0.5 + mid * 0.5 * 0.7          # tinted shadows, still dark
    high = WHITE * (1 - TINT_HI) + t * TINT_HI
    stops = [(0, BLACK), (0.25, low), (0.5, mid), (1, high)]
    xs = [x for x, _ in stops]
    rgb = np.stack([np.interp(g, xs, [c[ch] for _, c in stops]) for ch in range(3)], -1)
    return Image.fromarray(rgb.astype(np.uint8)).convert("RGBA")


def smooth_alpha(alpha, background):
    """Alpha for the unpixelated styles: soft where the pixel ones dither."""
    if background == "cut":
        a = np.asarray(alpha, float)
        a = a * np.clip((1 - np.arange(WORK) / WORK) / 0.22, 0, 1)[:, None]
    elif background == "dissolve":
        a = 255 * edge_fade(0.16)
    else:
        a = np.full((WORK, WORK), 255.0)
    return Image.fromarray(a.astype(np.uint8))


def round_corners(im, radius, power):
    """Cut the corners like Hyprland's: a superellipse of `power` (2 is a circle)."""
    if radius <= 0:
        return im
    side, ss = im.size[0], 4                   # supersampled for a smooth edge
    n = side * ss
    r = radius * ss
    c = (np.arange(n) + 0.5)
    d = np.maximum(np.maximum(r - c, c - (n - r)), 0) / r      # 0 off the corners
    inside = (d[None, :] ** power + d[:, None] ** power) <= 1
    mask = Image.fromarray((inside * 255).astype(np.uint8)).resize((side, side), Image.BOX)
    a = np.asarray(im.getchannel("A"), float) * np.asarray(mask, float) / 255
    im = im.copy()
    im.putalpha(Image.fromarray(a.astype(np.uint8)))
    return im


def portrait(model, src, n, tones, head, background="cut", photo=False, tint=None):
    im = ImageOps.exif_transpose(Image.open(src)).convert("RGB")
    alpha = matte(model, im)
    box = head_crop(alpha, head)
    if photo:
        # The picture as it is: only cropped, colours untouched, no pixels.
        out = im.crop(box).resize((WORK, WORK), Image.LANCZOS).convert("RGBA")
        out.putalpha(smooth_alpha(alpha.crop(box).resize((WORK, WORK), Image.LANCZOS), background))
        return out
    gray = ImageOps.grayscale(im.crop(box).resize((WORK, WORK), Image.LANCZOS))
    gray = ImageOps.autocontrast(gray, cutoff=1)
    alpha = alpha.crop(box).resize((WORK, WORK), Image.LANCZOS)
    alpha_full = alpha
    if background != "cut":
        # Keep the background but dim it, so bright lights behind you don't
        # outshine your face.
        m = np.asarray(alpha, float) / 255
        g = np.asarray(gray, float) * (DIM + (1 - DIM) * m)
        gray = Image.fromarray(g.astype(np.uint8))
    if background == "cut":
        # The shoulders dissolve over the bottom fifth instead of ending in a cut.
        fade = np.clip((1 - np.arange(WORK) / WORK) / 0.22, 0, 1)[:, None]
        a = np.asarray(alpha, float) * fade
    elif background == "dissolve":
        # Background kept; all four edges break up into the dither.
        a = 255 * edge_fade(0.16)
    else:  # keep: the full square, hard edges
        a = np.full((WORK, WORK), 255.0)
    if tint:
        out = tinted(gray, tint)
        out.putalpha(smooth_alpha(alpha_full, background))
        return out
    alpha = Image.fromarray(a.astype(np.uint8))
    small = pixelate(gray, alpha, n, tones)
    # Whole-number upscale, so kitty gets crisp square pixels.
    return small.resize((n * (WORK // n),) * 2, Image.NEAREST)


def blocky(im, n):
    """A light pixelation for the smooth styles: n blocks across, no dither."""
    if n <= 0:
        return im
    side = im.size[0]
    return im.resize((n, n), Image.BOX).resize((side, side), Image.NEAREST)


SWEEP_FRAMES, SWEEP_MS, HOLD_MS = 28, 45, 7000
ANIM_SIDE = 576
SWEEP_GAIN = 0.32            # how much the band lifts toward white
SWEEP_WIDTH = 0.22           # band width, as a fraction of the diagonal


def sweep(im):
    """Frames of a soft light band crossing the image diagonally, then a hold.

    The same idea as the KAMAL reload cover's sweep: the band moves from the
    top left to the bottom right in about 1.3 s, then the still portrait holds
    for HOLD_MS before the loop repeats.
    """
    rgb = np.asarray(im, float)
    side = im.size[0]
    yy, xx = np.mgrid[0:side, 0:side] / side
    diag = (xx + yy * 0.6) / 1.6             # 0 at the top left, 1 at the bottom right
    frames, durations = [], []
    for k in range(SWEEP_FRAMES):
        centre = -SWEEP_WIDTH + (1 + 2 * SWEEP_WIDTH) * k / (SWEEP_FRAMES - 1)
        band = np.clip(1 - np.abs(diag - centre) / SWEEP_WIDTH, 0, 1) ** 2 * SWEEP_GAIN
        f = rgb.copy()
        f[..., :3] += (255 - f[..., :3]) * band[..., None]
        frames.append(Image.fromarray(f.astype(np.uint8), "RGBA"))
        durations.append(SWEEP_MS)
    frames.append(im)                         # the still frame, held
    durations.append(HOLD_MS)
    return frames, durations


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("model")
    ap.add_argument("src", nargs="?", default="~/.face")
    ap.add_argument("out", nargs="?", default="~/Pictures/ryoemblems/kamal.png")
    ap.add_argument("--pixels", type=int, default=128)
    ap.add_argument("--tones", type=int, default=8)
    ap.add_argument("--head", type=float, default=1.75)
    ap.add_argument("--background", choices=["cut", "dissolve", "keep"], default="keep",
                    help="keep the background, dimmed, as a square (default), "
                         "with dithered edges, or cut the person out")
    ap.add_argument("--radius", type=float, default=0,
                    help="corner radius as a fraction of the side (install.sh "
                         "matches the window rounding)")
    ap.add_argument("--corner-power", type=float, default=2,
                    help="corner shape: 2 is a circular arc, higher is squarer "
                         "(Hyprland's decoration:rounding_power)")
    ap.add_argument("--tint", metavar="HEX",
                    help="smooth black and white, mid-tones washed with this colour "
                         "(install.sh passes the theme's primary)")
    ap.add_argument("--photo", action="store_true",
                    help="the cropped picture in full colour: no grey, no pixels, no dimming")
    ap.add_argument("--blocks", type=int, default=0,
                    help="lightly pixelate --tint/--photo to this many blocks across "
                         "(0: smooth)")
    ap.add_argument("--animate", metavar="PATH",
                    help="also write an animated PNG to PATH: a light sweep, "
                         "then a long hold (fastfetch/renderer.sh plays it)")
    a = ap.parse_args()
    im = portrait(a.model, os.path.expanduser(a.src), a.pixels, a.tones, a.head,
                  a.background, a.photo, a.tint)
    finish = lambda f: round_corners(blocky(f, a.blocks) if (a.tint or a.photo) else f,
                                     a.radius * f.size[0], a.corner_power)
    save(finish(im), a.out)
    if a.animate:
        # Kitty draws it ~300 px wide; 576 px (4 px per block at 144) keeps the
        # file small enough to send on every terminal open.
        frames, durations = sweep(im.resize((ANIM_SIDE, ANIM_SIDE), Image.LANCZOS))
        frames = [finish(f) for f in frames]
        save(frames[0], a.animate, save_all=True, append_images=frames[1:],
             duration=durations, loop=0, disposal=1, blend=0)


def save(im, path, **kw):
    """Write atomically, so fastfetch never reads half a file."""
    out = Path(os.path.expanduser(path))
    out.parent.mkdir(parents=True, exist_ok=True)
    tmp = out.with_suffix(".tmp.png")
    im.save(tmp, format="PNG", **kw)
    os.replace(tmp, out)

if __name__ == "__main__":
    main()
