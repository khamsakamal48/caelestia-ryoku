#!/usr/bin/env python3
"""Draw the KAMAL circuit-chip Fastfetch emblem, still and animated.

    chip.py OUT --tint HEX [--animate PATH] [--cols 32] [--rows 16]

A CPU die with KAMAL engraved in the boot splash's block letters
(wordmark/glyphs.py), pins on all four sides and circuit traces fanning out to
vias. The animation never rests: pulses of light keep running in along the
traces (each pin flashes as one arrives), a wave of light rolls across the
letters K to L, and the die's outline breathes with it. It is one seamless
LOOP_MS loop, which kitty repeats forever.

It is pixel art on a small grid, scaled up by a whole number. The canvas is
exactly the emblem's box (COLS x ROWS kitty cells, cell size measured from
kitty's font as kitty sizes it), so kitty draws it 1:1 and nothing is blurred.
Every colour comes from --tint (install.sh passes the theme's primary).
Needs Pillow and NumPy.
"""
import argparse
import importlib.util
import math
import os
import re
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFont

FPS_MS = 50                  # 20 fps
LOOP_MS = 4000               # one seamless loop; kitty repeats it forever
PULSE_SHARE = 0.3            # a pulse's run, as a share of the loop
CELL_FALLBACK = (9, 20)      # JetBrains Mono 11 pt at 96 dpi, as kitty draws it

DIE = 100                    # die side, in grid pixels
PINS = 7                     # per side
PIN_STEP = 10
PIN_LEN = 4
BLOCK = 3                    # grid pixels per letter block
GRID_W = 144                 # grid width the layout is drawn for


# ---------------------------------------------------------------- geometry ---

def load_glyphs():
    """GLYPHS/WORD from glyphs.py: installed next to this file, or in the repo."""
    here = Path(__file__).resolve().parent
    for p in (here / "glyphs.py", here.parent / "wordmark" / "glyphs.py"):
        if p.is_file():
            sys.dont_write_bytecode = True     # no __pycache__ beside it
            spec = importlib.util.spec_from_file_location("glyphs", p)
            mod = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(mod)
            return mod.WORD, mod.GLYPHS
    raise SystemExit("chip: glyphs.py not found")


def kitty_cell():
    """(width, height) of a kitty cell in screen pixels, as kitty rounds them."""
    family, size = "monospace", 11.0
    conf = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config")) / "kitty"
    # current-font.conf is included after the font lines in kitty.conf, so it wins.
    for name in ("kitty.conf", "current-font.conf"):
        try:
            for line in open(conf / name):
                if m := re.match(r"\s*font_family\s+(.+?)\s*$", line):
                    family = m.group(1)
                if m := re.match(r"\s*font_size\s+([\d.]+)", line):
                    size = float(m.group(1))
        except OSError:
            pass
    scale = 1.0
    try:
        import json
        mons = json.loads(subprocess.run(["hyprctl", "monitors", "-j"], capture_output=True,
                                         text=True, check=True).stdout)
        scale = next((m["scale"] for m in mons if m.get("focused")), mons[0]["scale"])
    except (OSError, subprocess.CalledProcessError, ValueError, KeyError, IndexError):
        pass
    try:
        path = subprocess.run(["fc-match", "-f", "%{file}", family],
                              capture_output=True, text=True).stdout
        font = ImageFont.truetype(path, size * 96 / 72 * scale)
        asc, desc = font.getmetrics()
        return math.ceil(font.getlength("M")), asc + desc
    except OSError:
        return CELL_FALLBACK


class Board:
    """The chip's parts on a W x H grid (x right, y down)."""

    def __init__(self, w, h, word, glyphs):
        self.w, self.h = w, h
        cx, cy = w // 2, h // 2
        self.die = (cx - DIE // 2, cy - DIE // 2, cx + DIE // 2, cy + DIE // 2)
        x0, y0, x1, y1 = self.die
        self.pins, self.traces, self.vias = [], [], []
        offs = [(i - (PINS - 1) / 2) for i in range(PINS)]
        for side in ("top", "bottom", "left", "right"):
            for k, o in enumerate(offs):
                along = int(round(o * PIN_STEP))
                if side in ("top", "bottom"):
                    px = cx + along
                    edge = y0 if side == "top" else y1
                    out = -1 if side == "top" else 1
                    room = edge if side == "top" else h - 1 - edge
                    pin = [(px + d, edge + out * s) for s in range(1, PIN_LEN + 1) for d in (-1, 0, 1)]
                    path = self._trace(px, edge + out * (PIN_LEN + 1), out, room - PIN_LEN - 6,
                                       int(o * 3), k, vertical=True)
                else:
                    py = cy + along
                    edge = x0 if side == "left" else x1
                    out = -1 if side == "left" else 1
                    room = edge if side == "left" else w - 1 - edge
                    pin = [(edge + out * s, py + d) for s in range(1, PIN_LEN + 1) for d in (-1, 0, 1)]
                    path = self._trace(py, edge + out * (PIN_LEN + 1), out, room - PIN_LEN - 6,
                                       int(o * 3), k + 3, vertical=False)
                self.pins.append(pin)
                self.traces.append(path)
                self.vias.append(path[0])
        # The name, centred a little above the middle of the die.
        # Empty trailing columns (K's) are trimmed so the letters sit evenly.
        widths = [max(len(row.rstrip(".")) for row in glyphs[ch]) for ch in word]
        cols = sum(widths) + len(word) - 1
        lx = cx - cols * BLOCK // 2
        ly = cy - 5 * BLOCK // 2 - 7
        self.letters = []
        at = 0
        for ch, wid in zip(word, widths):
            px = []
            for r, row in enumerate(glyphs[ch]):
                for c, bit in enumerate(row):
                    if bit == "#":
                        bx, by = lx + (at + c) * BLOCK, ly + r * BLOCK
                        px += [(bx + a, by + b) for a in range(BLOCK) for b in range(BLOCK)]
            self.letters.append(px)
            at += wid + 1
        self.name_box = (lx, ly, lx + cols * BLOCK, ly + 5 * BLOCK)

    @staticmethod
    def _trace(a, start, out, length, shift, k, vertical):
        """Points from the via (outer end) in to the pin, with one 45 degree jog.

        a: the pin's position along its side; start: where the trace leaves the
        pin, going `out`. The jog moves it `shift` sideways (fanning the traces
        apart in order, so they never cross); k staggers the lengths.
        """
        length = max(8, length - (k % 3) * 5)
        jog_at = 4 + (k % 2) * 3
        pts, pos, side = [], start, 0
        step = 1 if shift > 0 else -1
        for s in range(length):
            if s >= jog_at and abs(side) < abs(shift):
                side += step
            pts.append((a + side, pos) if vertical else (pos, a + side))
            pos += out
        return pts[::-1]


# ------------------------------------------------------------------ colour ---

def hex_rgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float)


def mix(a, b, t):
    return np.asarray(a, float) * (1 - t) + np.asarray(b, float) * t


class Palette:
    def __init__(self, tint):
        t = hex_rgb(tint)
        white = np.array([255, 255, 255.])
        self.die = mix([14, 13, 16], t, 0.07)
        self.texture = mix(self.die, t, 0.10)
        self.outline = mix(self.die, t, 0.75)
        self.trace = mix([20, 20, 24], t, 0.38)
        self.via = mix([20, 20, 24], t, 0.60)
        self.pin = mix([20, 20, 24], t, 0.70)
        self.letter = t
        self.lit = mix(t, white, 0.78)
        self.tick = mix(self.die, t, 0.35)


# ------------------------------------------------------------------ render ---

def put(img, pts, rgb, alpha=1.0):
    """Blend rgb over the listed pixels (img: H x W x 4 float)."""
    if not pts:
        return
    xs, ys = np.array(pts).T
    ok = (xs >= 0) & (xs < img.shape[1]) & (ys >= 0) & (ys < img.shape[0])
    xs, ys = xs[ok], ys[ok]
    img[ys, xs, :3] = img[ys, xs, :3] * (1 - alpha) + np.asarray(rgb) * alpha
    img[ys, xs, 3] = np.maximum(img[ys, xs, 3], 255 * alpha)


def base(board, pal):
    """The still chip, before any light."""
    img = np.zeros((board.h, board.w, 4))
    x0, y0, x1, y1 = board.die
    for path in board.traces:
        put(img, path, pal.trace)
    for vx, vy in board.vias:
        ring = [(vx + a, vy + b) for a in (-1, 0, 1) for b in (-1, 0, 1) if (a, b) != (0, 0)]
        put(img, ring, pal.via)
    for pin in board.pins:
        put(img, pin, pal.pin)
    die = [(x, y) for x in range(x0, x1 + 1) for y in range(y0, y1 + 1)]
    put(img, die, pal.die)
    # Corners cut by a pixel, so the die doesn't read as a plain square.
    for x, y in ((x0, y0), (x1, y0), (x0, y1), (x1, y1)):
        img[y, x] = 0
    # A faint dot lattice: the die's texture.
    put(img, [(x, y) for x in range(x0 + 4, x1 - 3, 4) for y in range(y0 + 4, y1 - 3, 4)],
        pal.texture)
    edge = ([(x, y0 + 1) for x in range(x0 + 2, x1 - 1)] + [(x, y1 - 1) for x in range(x0 + 2, x1 - 1)]
            + [(x0 + 1, y) for y in range(y0 + 2, y1 - 1)] + [(x1 - 1, y) for y in range(y0 + 2, y1 - 1)])
    put(img, edge, pal.outline)
    # Pin 1: a small dot in the top-left corner.
    put(img, [(x0 + 6 + a, y0 + 6 + b) for a in range(3) for b in range(3)], pal.outline)
    # Under the name: a row of "transistor" ticks, two rows of a bus.
    nx0, _, nx1, ny1 = board.name_box
    put(img, [(x, ny1 + 6) for x in range(nx0, nx1, 2)], pal.tick)
    put(img, [(x, ny1 + 7) for x in range(nx0, nx1, 6)], pal.tick)
    put(img, [(x, ny1 + 10) for x in range(nx0 + 8, nx1 - 8)], pal.tick, 0.6)
    for letter in board.letters:
        put(img, letter, pal.letter)
    return img


def frame(board, pal, still, t):
    """The chip at t ms into the loop. Everything is periodic in LOOP_MS, so
    the last frame runs straight into the first and the motion never stops."""
    img = still.copy()
    u = t / LOOP_MS
    # Pulses: every trace sends one in from its via per loop, each at its own
    # fixed phase, so there is always traffic somewhere on the board.
    for i, path in enumerate(board.traces):
        phase = (i * 0.618) % 1                      # golden-ratio scatter
        p = ((u + phase) % 1) / PULSE_SHARE
        if p <= 1.15:
            head = p * (len(path) - 1)
            for j, pt in enumerate(path):
                d = head - j
                if 0 <= d < 14:
                    put(img, [pt], pal.lit, (1 - d / 14) ** 1.2)
        if 1.0 <= p <= 1.6:                          # the pin flashes on arrival
            put(img, board.pins[i], pal.lit, 1 - (p - 1) / 0.6)
    # A wave of light rolls across the name, K to L, once per loop.
    for k, letter in enumerate(board.letters):
        level = max(0.0, math.cos(2 * math.pi * (u - k * 0.09))) ** 4 * 0.9
        if level > 0.01:
            put(img, letter, mix(pal.letter, pal.lit, level))
    # The die's outline breathes with the wave.
    glow = 0.45 * max(0.0, math.cos(2 * math.pi * (u - 0.18))) ** 2
    if glow > 0.01:
        x0, y0, x1, y1 = board.die
        edge = ([(x, y0 + 1) for x in range(x0 + 2, x1 - 1)] + [(x, y1 - 1) for x in range(x0 + 2, x1 - 1)]
                + [(x0 + 1, y) for y in range(y0 + 2, y1 - 1)] + [(x1 - 1, y) for y in range(y0 + 2, y1 - 1)])
        put(img, edge, pal.lit, glow)
    return img


def to_image(img, scale, box):
    """Grid -> screen pixels: whole-number upscale, centred in the cell box."""
    small = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGBA")
    big = small.resize((small.width * scale, small.height * scale), Image.NEAREST)
    out = Image.new("RGBA", box, (0, 0, 0, 0))
    out.paste(big, ((box[0] - big.width) // 2, (box[1] - big.height) // 2))
    return out


def save(im, path, **kw):
    """Write atomically, so fastfetch never reads half a file."""
    out = Path(os.path.expanduser(path))
    out.parent.mkdir(parents=True, exist_ok=True)
    tmp = out.with_suffix(".tmp.png")
    im.save(tmp, format="PNG", **kw)
    os.replace(tmp, out)


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("out")
    ap.add_argument("--tint", default="#a0c8f9", help="the theme's primary colour")
    ap.add_argument("--animate", metavar="PATH", help="also write the animated PNG here")
    ap.add_argument("--cols", type=int, default=32, help="emblem width in cells")
    ap.add_argument("--rows", type=int, default=16, help="emblem height in cells")
    a = ap.parse_args()

    cw, ch = kitty_cell()
    box = (a.cols * cw, a.rows * ch)
    # Whole-number scale for a grid about GRID_W wide (2 at 9 px cells).
    scale = max(1, box[0] // GRID_W)
    board = Board(box[0] // scale, box[1] // scale, *load_glyphs())
    pal = Palette(a.tint)
    still = base(board, pal)
    save(to_image(still, scale, box), a.out)
    if a.animate:
        frames, durations = [], []
        for t in range(0, LOOP_MS, FPS_MS):
            frames.append(to_image(frame(board, pal, still, t), scale, box))
            durations.append(FPS_MS)
        save(frames[0], a.animate, save_all=True, append_images=frames[1:],
             duration=durations, loop=0, disposal=1, blend=0)


if __name__ == "__main__":
    main()
