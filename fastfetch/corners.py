#!/usr/bin/env python3
"""Print portrait.py's corner flags so the emblem matches the window rounding.

    corners.py COLS      COLS: the emblem's width in cells (Fastfetch config)

Hyprland's decoration:rounding is in screen pixels; the emblem is drawn COLS
kitty cells wide. The cell width is measured from kitty's font (fc-match +
Pillow) at 96 dpi times the focused monitor's scale. Prints nothing when
Hyprland is not running, which leaves the corners square.
"""
import json
import os
import re
import subprocess
import sys

from PIL import ImageFont


def hypr(*args):
    return json.loads(subprocess.run(["hyprctl", *args, "-j"], capture_output=True,
                                     text=True, check=True).stdout)


def kitty_font():
    family, size = "monospace", 11.0
    conf = os.path.join(os.environ.get("XDG_CONFIG_HOME", os.path.expanduser("~/.config")), "kitty")
    # current-font.conf is included after the font lines in kitty.conf, so it wins.
    for name in ("kitty.conf", "current-font.conf"):
        try:
            for line in open(os.path.join(conf, name)):
                if m := re.match(r"\s*font_family\s+(.+?)\s*$", line):
                    family = m.group(1)
                if m := re.match(r"\s*font_size\s+([\d.]+)", line):
                    size = float(m.group(1))
        except OSError:
            pass
    return family, size


def main():
    cols = int(sys.argv[1]) if len(sys.argv) > 1 else 40
    try:
        rounding = hypr("getoption", "decoration:rounding")["int"]
        power = hypr("getoption", "decoration:rounding_power").get("float", 2.0)
        mons = hypr("monitors")
        scale = next((m["scale"] for m in mons if m.get("focused")), mons[0]["scale"])
    except (OSError, subprocess.CalledProcessError, ValueError, KeyError, IndexError):
        return
    family, size = kitty_font()
    px = size * 96 / 72 * scale
    try:
        path = subprocess.run(["fc-match", "-f", "%{file}", family],
                              capture_output=True, text=True).stdout
        cell = round(ImageFont.truetype(path, px).getlength("M"))
    except OSError:
        cell = round(px * 0.6)
    print(f"--radius {rounding * scale / (cols * cell):.4f} --corner-power {power:g}")


if __name__ == "__main__":
    main()
