#!/usr/bin/env python3
"""Regenerate the KAMAL pixel wordmark in the style of Ryoku's own logo.

    python3 -I wordmark/gen.py [OUT_DIR]      (default: this folder)

Writes two files:
  kamal-logo.png    928x160, the boot-splash logo (same 32px blocks, 5-row
                    glyphs and orange->yellow gradient as Ryoku's logo.png)
  kamal-reload.webp the shell-reload cover: the logo with Ryoku's light sweep,
                    centred on a transparent 1920x1080 canvas. A custom cover
                    is stretched to fill the screen, so the padding keeps the
                    logo at the 928px size Ryoku draws its own wordmark at.
                    Animated WebP at 60 fps: Ryoku animates its own sweep every
                    display frame, and a GIF can't keep up (its delays come in
                    10 ms steps, and the band jumped ~48px a frame at 20 fps).
Needs Pillow (python-pillow).
"""
import sys
from pathlib import Path

from PIL import Image

WORD = "KAMAL"
GLYPHS = {
    "K": ["#..#.", "#.#..", "##...", "#.#..", "#..#."],
    "A": ["#####", "#...#", "#####", "#...#", "#...#"],
    "M": ["#...#", "##.##", "#.#.#", "#...#", "#...#"],
    "L": ["#....", "#....", "#....", "#....", "#####"],
}
CELL = 32                                  # px per block, as in Ryoku's logo
START, END = (242, 86, 35), (255, 210, 74) # Ryoku's gradient end colours
SWEEP = (0xE2, 0xF0, 0xFF)                 # Ryoku's loading-sweep tint ...
SWEEP_ALPHA = 0.28                         # ... and its opacity
CANVAS = (1920, 1080)
LOOP_MS, FPS = 1200, 60                    # Ryoku's 1.2 s sweep, one frame per
FRAMES = LOOP_MS * FPS // 1000             # refresh of a 60 Hz display

COLS = len(WORD) * 6 - 1                   # 5-wide glyphs, 1 blank column between
W, H = COLS * CELL, 5 * CELL


def colour(col):
    t = col / (COLS - 1)
    return tuple(round(a + (b - a) * t) for a, b in zip(START, END))


def blocks():
    for i, ch in enumerate(WORD):
        for r, row in enumerate(GLYPHS[ch]):
            for c, bit in enumerate(row):
                if bit == "#":
                    yield r, i * 6 + c


def render(lit=False):
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for r, c in blocks():
        rgb = colour(c)
        if lit:
            rgb = tuple(round(a * (1 - SWEEP_ALPHA) + b * SWEEP_ALPHA) for a, b in zip(rgb, SWEEP))
        im.paste(rgb + (255,), (c * CELL, r * CELL, (c + 1) * CELL, (r + 1) * CELL))
    return im


def swept(base, lit, x0, x1):
    """base with the band [x0, x1) taken from lit."""
    x0, x1 = max(0, x0), min(W, x1)
    im = base.copy()
    if x0 < x1:
        im.paste(lit.crop((x0, 0, x1, H)), (x0, 0))
    return im


def padded(im):
    canvas = Image.new("RGBA", CANVAS, (0, 0, 0, 0))
    canvas.paste(im, ((CANVAS[0] - W) // 2, (CANVAS[1] - H) // 2))
    return canvas


def main():
    out = Path(sys.argv[1] if len(sys.argv) > 1 else Path(__file__).parent)
    out.mkdir(parents=True, exist_ok=True)
    base, lit = render(), render(lit=True)
    base.save(out / "kamal-logo.png")

    # The band moves right to left, linearly, as Ryoku's NumberAnimation does.
    band = max(36, int(W * 0.24))
    frames = []
    for k in range(FRAMES):
        x = round(W - (W + band) * k / FRAMES)
        frames.append(padded(swept(base, lit, x, x + band)))
    # Whole-ms delays that add up to exactly LOOP_MS (17, 17, 16, ...).
    ends = [round(LOOP_MS * (k + 1) / FRAMES) for k in range(FRAMES)]
    durations = [b - a for a, b in zip([0] + ends, ends)]
    frames[0].save(out / "kamal-reload.webp", save_all=True, append_images=frames[1:],
                   duration=durations, loop=0, lossless=True, quality=100, method=6,
                   minimize_size=True)


if __name__ == "__main__":
    main()
