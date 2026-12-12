#!/usr/bin/env python3
"""Regenerate the KAMAL pixel wordmark in the style of Ryoku's own logo.

    python3 -I wordmark/gen.py [OUT_DIR]      (default: this folder)

Writes two files:
  kamal-logo.png    928x160, the boot-splash logo (same 32px blocks, 5-row
                    glyphs and orange->yellow gradient as Ryoku's logo.png)
  kamal-reload.gif  the shell-reload cover: the logo with Ryoku's light sweep,
                    centred on a transparent 1920x1080 canvas. A custom cover
                    is stretched to fill the screen, so the padding keeps the
                    logo at the 928px size Ryoku draws its own wordmark at.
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
FRAMES, FRAME_MS = 24, 50                  # 1.2 s loop, like Ryoku's sweep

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


def render(sweep=None):
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    for r, c in blocks():
        base = colour(c)
        lit = tuple(round(a * (1 - SWEEP_ALPHA) + b * SWEEP_ALPHA) for a, b in zip(base, SWEEP))
        for y in range(r * CELL, (r + 1) * CELL):
            for x in range(c * CELL, (c + 1) * CELL):
                inside = sweep is not None and sweep[0] <= x < sweep[1]
                px[x, y] = (lit if inside else base) + (255,)
    return im


def padded(im):
    canvas = Image.new("RGBA", CANVAS, (0, 0, 0, 0))
    canvas.paste(im, ((CANVAS[0] - W) // 2, (CANVAS[1] - H) // 2))
    return canvas


def main():
    out = Path(sys.argv[1] if len(sys.argv) > 1 else Path(__file__).parent)
    out.mkdir(parents=True, exist_ok=True)
    render().save(out / "kamal-logo.png")

    band = max(36, int(W * 0.24))          # the sweep band moves right to left
    frames = []
    for k in range(FRAMES):
        x = int(W - (W + band) * k / FRAMES)
        frames.append(padded(render((x, x + band))))
    frames[0].save(out / "kamal-reload.gif", save_all=True, append_images=frames[1:],
                   duration=FRAME_MS, loop=0, disposal=2, transparency=0)


if __name__ == "__main__":
    main()
