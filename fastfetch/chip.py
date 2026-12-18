#!/usr/bin/env python3
"""Draw the KAMAL circuit-chip Fastfetch emblem, still and animated.

    chip.py OUT --tint HEX [--animate PATH] [--cols 32] [--rows 16] [--name KAMAL]

A CPU die with the name set in JetBrains Mono ExtraBold, pins on all four
sides and circuit traces fanning out to vias. The animation never rests:
pulses of light keep running in along the traces (each pin flashes as one
arrives), Matrix-style code rain falls inside the die (kept faint behind the
name), and once a loop the name decodes: each letter spins through random
glyphs, K to L, and locks in with a flash while the die's outline flares. It is
one seamless LOOP_MS loop, which kitty repeats forever.

The board is pixel art on a small grid, scaled up by a whole number; the name
and the rain are drawn over it at screen resolution. The canvas is exactly the
emblem's box (COLS x ROWS kitty cells, cell size measured from kitty's font as
kitty sizes it), so kitty draws it 1:1 and nothing is blurred. Every colour
comes from --tint (install.sh passes the theme's primary).
Needs Pillow and NumPy.
"""
import argparse
import math
import os
import re
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

FPS_MS = 50                  # 20 fps
LOOP_MS = 4000               # one seamless loop; kitty repeats it forever
PULSE_SHARE = 0.3            # a pulse's run, as a share of the loop
DECODE_START = 0.06          # the name decodes K to L, starting here in the loop,
DECODE_STAGGER = 0.05        # ... each letter this much after the last,
DECODE_SPIN = 0.12           # ... spinning through glyphs this long,
DECODE_FLASH = 0.12          # ... and flashing as it locks in
DECODE_END = DECODE_START + 4 * DECODE_STAGGER + DECODE_SPIN
NAME_WIDTH = 0.80            # the name's width, as a share of the die's
RAIN_SIZE = 10               # code rain, in screen pixels
RAIN_STEP_X, RAIN_STEP_Y = 11, 12
RAIN_TRAIL = 8
CELL_FALLBACK = (9, 20)      # JetBrains Mono 11 pt at 96 dpi, as kitty draws it

DIE = 100                    # die side, in grid pixels
PINS = 7                     # per side
PIN_STEP = 10
PIN_LEN = 4
GRID_W = 144                 # grid width the layout is drawn for


# ---------------------------------------------------------------- geometry ---

def font(pattern, fallback):
    """A font file for a fontconfig pattern, or fallback's."""
    for pat in (pattern, fallback):
        path = subprocess.run(["fc-match", "-f", "%{file}", pat],
                              capture_output=True, text=True).stdout
        if path:
            return path
    raise SystemExit(f"chip: no font for {pattern!r}")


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

    def __init__(self, w, h):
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
        self.name = mix(t, white, 0.30)
        self.rain = mix(t, white, 0.32)
        self.lit = mix(t, white, 0.78)
        self.tick = mix(self.die, t, 0.35)


def rgba(c, a=1.0):
    return tuple(int(round(v)) for v in c) + (int(round(255 * a)),)


# ------------------------------------------------------------- grid layer ---

def put(img, pts, rgb, alpha=1.0):
    """Blend rgb over the listed pixels (img: H x W x 4 float)."""
    if not pts:
        return
    xs, ys = np.array(pts).T
    ok = (xs >= 0) & (xs < img.shape[1]) & (ys >= 0) & (ys < img.shape[0])
    xs, ys = xs[ok], ys[ok]
    img[ys, xs, :3] = img[ys, xs, :3] * (1 - alpha) + np.asarray(rgb) * alpha
    img[ys, xs, 3] = np.maximum(img[ys, xs, 3], 255 * alpha)


def die_edge(board):
    x0, y0, x1, y1 = board.die
    return ([(x, y0 + 1) for x in range(x0 + 2, x1 - 1)] + [(x, y1 - 1) for x in range(x0 + 2, x1 - 1)]
            + [(x0 + 1, y) for y in range(y0 + 2, y1 - 1)] + [(x1 - 1, y) for y in range(y0 + 2, y1 - 1)])


def base(board, pal, name_box):
    """The board in grid pixels: traces, pins, the die, and a bus under the name."""
    img = np.zeros((board.h, board.w, 4))
    x0, y0, x1, y1 = board.die
    for path in board.traces:
        put(img, path, pal.trace)
    for vx, vy in board.vias:
        ring = [(vx + a, vy + b) for a in (-1, 0, 1) for b in (-1, 0, 1) if (a, b) != (0, 0)]
        put(img, ring, pal.via)
    for pin in board.pins:
        put(img, pin, pal.pin)
    put(img, [(x, y) for x in range(x0, x1 + 1) for y in range(y0, y1 + 1)], pal.die)
    # Corners cut by a pixel, so the die doesn't read as a plain square.
    for x, y in ((x0, y0), (x1, y0), (x0, y1), (x1, y1)):
        img[y, x] = 0
    put(img, [(x, y) for x in range(x0 + 4, x1 - 3, 4) for y in range(y0 + 4, y1 - 3, 4)],
        pal.texture)
    put(img, die_edge(board), pal.outline)
    put(img, [(x0 + 6 + a, y0 + 6 + b) for a in range(3) for b in range(3)], pal.outline)  # pin 1
    nx0, _, nx1, ny1 = name_box
    put(img, [(x, ny1 + 5) for x in range(nx0, nx1, 2)], pal.tick)
    put(img, [(x, ny1 + 6) for x in range(nx0, nx1, 6)], pal.tick)
    put(img, [(x, ny1 + 9) for x in range(nx0 + 8, nx1 - 8)], pal.tick, 0.6)
    return img


def board_frame(board, pal, still, u):
    """Pulses on the traces and the outline's breath, at loop phase u."""
    img = still.copy()
    # Every trace sends one pulse in from its via per loop, each at its own
    # fixed phase, so there is always traffic somewhere on the board.
    for i, path in enumerate(board.traces):
        p = ((u + i * 0.618) % 1) / PULSE_SHARE
        if p <= 1.15:
            head = p * (len(path) - 1)
            for j, pt in enumerate(path):
                d = head - j
                if 0 <= d < 14:
                    put(img, [pt], pal.lit, (1 - d / 14) ** 1.2)
        if 1.0 <= p <= 1.6:                          # the pin flashes on arrival
            put(img, board.pins[i], pal.lit, 1 - (p - 1) / 0.6)
    # The outline flares as the name finishes decoding, then fades.
    glow = 0.5 * max(0.0, math.cos(2 * math.pi * (u - DECODE_END))) ** 6
    if glow > 0.01:
        put(img, die_edge(board), pal.lit, glow)
    return img


# --------------------------------------------------------- full-res layer ---

class Type:
    """The name and the code rain, drawn at screen resolution over the die."""

    def __init__(self, die_px, word):
        self.word = word
        x0, y0, x1, y1 = die_px
        name_path = font("JetBrainsMono Nerd Font:style=ExtraBold", "monospace:bold")
        probe = ImageFont.truetype(name_path, 100)
        size = int(100 * (x1 - x0) * NAME_WIDTH / probe.getlength(word))
        self.name_font = ImageFont.truetype(name_path, size)
        self.adv = self.name_font.getlength("M")
        l, t, r, b = self.name_font.getbbox(word)
        self.nx = (x0 + x1) / 2 - self.adv * len(word) / 2
        self.ny = (y0 + y1) / 2 - (b - t) / 2 - t - (y1 - y0) * 0.06
        self.name_px = (int(self.nx), int(self.ny + t), int(self.nx + self.adv * len(word)),
                        int(self.ny + b))
        # Rain: half-width katakana and digits, as in the film; digits only if
        # no font with kana is installed.
        rain_path = font("Noto Sans Mono CJK JP:style=Bold", "monospace:bold")
        self.rain_font = ImageFont.truetype(rain_path, RAIN_SIZE)
        kana = "ｱｲｳｴｵｶｷｸｹｺｻｼｽｾｿﾀﾁﾂﾃﾄﾅﾆﾇﾈﾉﾊﾋﾌﾍﾎﾏﾐﾑﾒﾓﾔﾕﾖﾗﾘﾙﾚﾛﾜﾝ"
        self.rain_chars = (kana if "CJK" in rain_path else "") + "0123456789"
        self.inner = (x0 + 5, y0 + 5, x1 - 5, y1 - 5)
        ix0, iy0, ix1, iy1 = self.inner
        self.cols = list(range(ix0 + 2, ix1 - RAIN_STEP_X + 2, RAIN_STEP_X))
        self.rows = (iy1 - iy0) // RAIN_STEP_Y

    def rain(self, layer, pal, u):
        draw = ImageDraw.Draw(layer)
        ix0, iy0, ix1, iy1 = self.inner
        n0, ny0, n1, ny1 = self.name_px
        span = self.rows + RAIN_TRAIL
        tick = int(u * 12)                               # glyphs re-roll 12x a loop
        for c, x in enumerate(self.cols):
            speed = 1 + (c * 5) % 3 // 2                 # 1 or 2 passes a loop
            head = int((c * 0.37 + u * speed) % 1 * span)
            for j in range(RAIN_TRAIL):
                row = head - j
                if not 0 <= row < self.rows:
                    continue
                y = iy0 + row * RAIN_STEP_Y
                a = 1.0 if j == 0 else 0.95 * (1 - j / RAIN_TRAIL) ** 0.6
                if ny0 - 8 <= y + RAIN_SIZE and y <= ny1 + 8:
                    a *= 0.28                            # stays quiet behind the name
                ch = self.rain_chars[(c * 31 + row * 17 + (tick if j == 0 else 0) * 7)
                                     % len(self.rain_chars)]
                draw.text((x, y), ch, font=self.rain_font,
                          fill=rgba(pal.lit if j == 0 else pal.rain, a))

    def name(self, im, pal, u, frame_no):
        draw = ImageDraw.Draw(im)
        scramble = "0123456789ABCDEF#$%&*+<>/?"
        for k, ch in enumerate(self.word):
            start = DECODE_START + k * DECODE_STAGGER
            end = start + DECODE_SPIN
            colour = pal.name
            if start <= u < end:                         # spinning through glyphs
                ch = scramble[(frame_no * 7 + k * 11) % len(scramble)]
                colour = pal.rain
            elif end <= u < end + DECODE_FLASH:          # locked in: a flash
                colour = mix(pal.name, pal.lit, 1 - (u - end) / DECODE_FLASH)
            x = self.nx + k * self.adv
            draw.text((x, self.ny), ch, font=self.name_font, fill=rgba(colour),
                      stroke_width=3, stroke_fill=rgba(pal.die))


def compose(grid, scale, box, typ, pal, u, frame_no, animate=True):
    """Grid upscaled by a whole number, then the rain and the name over it."""
    small = Image.fromarray(np.clip(grid, 0, 255).astype(np.uint8), "RGBA")
    big = small.resize((small.width * scale, small.height * scale), Image.NEAREST)
    out = Image.new("RGBA", box, (0, 0, 0, 0))
    out.paste(big, OFFSET(box, big))
    layer = Image.new("RGBA", box, (0, 0, 0, 0))
    typ.rain(layer, pal, u)
    out.alpha_composite(layer)
    typ.name(out, pal, u if animate else 0.99, frame_no)
    return out


def OFFSET(box, big):
    return ((box[0] - big.width) // 2, (box[1] - big.height) // 2)


def paletted(frames):
    """The frames on one shared 255-colour palette, index 255 transparent.

    The animation is sent to kitty on every terminal open; this takes it from
    ~1 MB of RGBA to under half that, invisibly (alpha is only ever 0 or 255,
    and the anti-aliased type sits on the opaque die).
    """
    w, h = frames[0].size
    sample = frames[::8]
    mosaic = Image.new("RGB", (w, h * len(sample)))
    for i, f in enumerate(sample):
        mosaic.paste(f.convert("RGB"), (0, h * i))
    pal = mosaic.quantize(colors=255, method=Image.Quantize.MEDIANCUT)
    colours = (pal.getpalette()[:255 * 3] + [0] * 768)[:768]
    out = []
    for f in frames:
        idx = np.asarray(f.convert("RGB").quantize(palette=pal, dither=Image.Dither.NONE)).copy()
        idx[np.asarray(f)[..., 3] < 128] = 255
        p = Image.fromarray(idx, "P")
        p.putpalette(colours)
        out.append(p)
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
    ap.add_argument("--name", default="KAMAL")
    a = ap.parse_args()

    cw, ch = kitty_cell()
    box = (a.cols * cw, a.rows * ch)
    # Whole-number scale for a grid about GRID_W wide (2 at 9 px cells).
    scale = max(1, box[0] // GRID_W)
    board = Board(box[0] // scale, box[1] // scale)
    ox, oy = ((box[0] - board.w * scale) // 2, (box[1] - board.h * scale) // 2)
    x0, y0, x1, y1 = board.die
    die_px = (ox + x0 * scale, oy + y0 * scale, ox + (x1 + 1) * scale, oy + (y1 + 1) * scale)
    typ = Type(die_px, a.name.upper())
    n0, ny0, n1, ny1 = typ.name_px
    name_box = ((n0 - ox) // scale, (ny0 - oy) // scale, (n1 - ox) // scale, (ny1 - oy) // scale)
    pal = Palette(a.tint)
    still = base(board, pal, name_box)
    # The still (Hub preview, fallback): the settled name, a moment of rain.
    save(compose(still, scale, box, typ, pal, 0.8, 0, animate=False), a.out)
    if a.animate:
        frames = []
        for n, t in enumerate(range(0, LOOP_MS, FPS_MS)):
            u = t / LOOP_MS
            frames.append(compose(board_frame(board, pal, still, u), scale, box, typ, pal, u, n))
        frames = paletted(frames)
        # disposal 0: Pillow can't write paletted frames with disposal 1, and
        # blend 0 makes each frame replace its region anyway.
        save(frames[0], a.animate, save_all=True, append_images=frames[1:],
             duration=FPS_MS, loop=0, disposal=0, blend=0, transparency=255)


if __name__ == "__main__":
    main()
