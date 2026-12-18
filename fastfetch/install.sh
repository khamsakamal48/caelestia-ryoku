#!/usr/bin/env bash
# Set the Fastfetch emblem to the KAMAL circuit chip (fastfetch/chip.py): a CPU
# die with KAMAL in the boot splash's block letters, pulses running in along
# its traces, coloured from the theme's primary. Or, with STYLE=tint|pixel|photo,
# your account picture (~/.face, fastfetch/portrait.py). The image is generated,
# never committed. A user path unit (kamal-emblem.path) rebuilds it when Ryoku
# rewrites kitty's theme or ~/.face changes, so the colour follows the
# wallpaper. Safe to re-run; run as your normal user.
#
#   fastfetch/install.sh              install / update
#   fastfetch/install.sh --uninstall  back to Ryoku's emblem
#   STYLE=chip|tint|pixel|photo       the circuit chip (default); or the portrait:
#                                     tinted black and white, dithered grey
#                                     pixels, or the photo's own colours
#   BACKGROUND=keep|dissolve|cut      portrait: keep the background, dimmed
#                                     (default), fade its edges, or cut you out
#   BLOCKS=144                        portrait: light pixelation (0: smooth)
#   ANIMATE=1|0                       animated (default: the chip's pulses, the
#                                     portrait's light sweep, every ~9 s) or still
#
# The animation is played by renderer.sh, hooked in with Ryoku's renderer line
# in the Fastfetch config. While it is set, Ryoku Hub > Fastfetch locks the
# readout rows (emblem and colours stay editable); ANIMATE=0 removes the hook.
#
# The portrait's dimming and cut-out use MODNet (Apache-2.0), a 25 MB portrait-matting model, run by
# onnxruntime from a private venv. Both live in ~/.cache/caelestia-ryoku, so
# nothing is installed system-wide.
# The PNG lands in <Pictures>/ryoemblems, the folder Ryoku Hub > Fastfetch lists
# in its emblem picker, so it shows there as KAMAL next to Ryoku's own marks.
set -euo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
FACE=${FACE:-$HOME/.face}
PICS=$(xdg-user-dir PICTURES 2>/dev/null || echo "$HOME/Pictures")
OUT=$PICS/ryoemblems/kamal.png
# The Hub writes sources with a leading ~ so the config stays portable.
SRC=${OUT/#$HOME/\~}
RYOKU_EMBLEM="~/.local/share/ryoku/assets/brand/fastfetch-emblem.png"
WIDTH=32 HEIGHT=16    # cells; the image is square and a cell is about 1:2
PAD_TOP=2             # blank lines above it; Ryoku's 5 sits the face too low

LIB=$HOME/.local/share/caelestia-ryoku/fastfetch
UNITS=${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user
FF_CONFIG=${XDG_CONFIG_HOME:-$HOME/.config}/fastfetch/config.jsonc
RENDERER_ID=caelestia-ryoku/emblem
RENDERER=$HOME/.local/share/ryoku/fastfetch/$RENDERER_ID
RENDERER_LINE="// ryoku:renderer $RENDERER_ID"
CACHE=${XDG_CACHE_HOME:-$HOME/.cache}/caelestia-ryoku
VENV=$CACHE/portrait-venv
ORT_VERSION=1.32.0
MODEL=$CACHE/modnet.onnx
MODEL_URL=https://huggingface.co/Xenova/modnet/resolve/fa2fa546052fba4c08921230a26cc69a333fca12/onnx/model.onnx
MODEL_SHA=07c308cf0fc7e6e8b2065a12ed7fc07e1de8febb7dc7839d7b7f15dd66584df9

warn() { printf '\033[1;33mwarning:\033[0m %s\n' "$*" >&2; }

# Ryoku's ryoku-fastfetch execs a renderer named by a `// ryoku:renderer` line
# in the config. Add ours (on top) or remove it; another renderer is left alone.
set_renderer() {
    if [[ $1 == true ]]; then
        install -Dm755 "$HERE/renderer.sh" "$RENDERER"
        if ! grep -q '^//[[:space:]]*ryoku:renderer' "$FF_CONFIG"; then
            sed -i "1i $RENDERER_LINE" "$FF_CONFIG"
        elif ! grep -qxF "$RENDERER_LINE" "$FF_CONFIG"; then
            warn "another Fastfetch renderer is set; the emblem stays still"
        fi
    else
        sed -i "\#^$RENDERER_LINE\$#d" "$FF_CONFIG" 2>/dev/null || true
        rm -f "$RENDERER"
        rmdir "$(dirname "$RENDERER")" 2>/dev/null || true
    fi
}

current_source() {
    ryoku-hub fastfetch get | python3 -Ic 'import json,sys; print(json.load(sys.stdin)["logo"]["source"])'
}

current_size() {
    ryoku-hub fastfetch get | python3 -Ic 'import json,sys; l=json.load(sys.stdin)["logo"]; print(l["width"], l["height"])'
}

# Point the emblem at $1 through the Hub's own model, the same write
# Ryoku Hub > Fastfetch > Emblem makes; the rest of the readout is kept.
# $2/$3/$4 set width, height and top padding in cells; omit them to keep the
# current layout.
set_source() {
    local model
    model=$(ryoku-hub fastfetch get | python3 -Ic '
import json, sys
m = json.load(sys.stdin)
m["logo"].update(kind="image", source=sys.argv[1], dither=False)
if len(sys.argv) > 3:
    m["logo"].update(width=int(sys.argv[2]), height=int(sys.argv[3]),
                     paddingTop=int(sys.argv[4]))
print(json.dumps(m))' "$@")
    ryoku-hub fastfetch save "$model" >/dev/null
}

# Keep the readout clear of the emblem in narrow windows. With the 32-cell emblem
# the values start at column 49, and a half-screen kitty is ~97 columns. Fastfetch
# prints while the window is still full width; when Hyprland then halves it,
# kitty re-wraps any longer line onto the next row, under the emblem (kitty
# re-wraps on resize whatever DECAWM said). So the long values are shortened to
# end by column ~84: CPU and GPU print just their names, PKGS a short count.
# disableLinewrap cuts lines at the edge in windows narrower than that.
# $1 is true to set all this, false to drop it.
set_readout() {
    local model
    model=$(ryoku-hub fastfetch get | python3 -Ic '
import json, sys
m = json.load(sys.stdin)
on = sys.argv[1] == "true"
fmt = {"cpu": "{name}", "gpu": "{name}",
       "packages": "{pacman} pacman · {flatpak-all} flatpak · {appimage} appimage"}
for r in m["rows"]:
    mod = r.get("module") if r.get("kind") == "module" else None
    if mod in fmt:
        if on:
            r["raw"]["format"] = fmt[mod]
        elif r["raw"].get("format") == fmt[mod]:
            del r["raw"]["format"]
if on:
    m["display"]["disableLinewrap"] = True
else:
    m["display"].pop("disableLinewrap", None)
print(json.dumps(m))' "$1")
    ryoku-hub fastfetch save "$model" >/dev/null
}

if [[ ${1:-} == --uninstall ]]; then
    if [[ $(current_source) == "$SRC" ]]; then
        set_source "$RYOKU_EMBLEM" 28 14 5   # Ryoku's default layout
    fi
    set_readout false
    systemctl --user disable --now kamal-emblem.path 2>/dev/null || true
    rm -f "$UNITS/kamal-emblem.path" "$UNITS/kamal-emblem.service"
    systemctl --user daemon-reload
    rm -f "$OUT"
    set_renderer false
    rm -rf "$VENV" "$MODEL" "$LIB"
    echo "removed: Fastfetch shows Ryoku's emblem again"
    exit 0
fi

STYLE=${STYLE:-chip}
mkdir -p "$CACHE"
if [[ $STYLE == chip ]]; then
    # The chip needs only Pillow and NumPy; drop the portrait's venv and model.
    rm -rf "$VENV" "$MODEL"
else
    if [[ ! -f $FACE ]]; then
        warn "$FACE not found; set an account picture first. Skipping the Fastfetch emblem"
        exit 0
    fi
    if [[ ! -x $VENV/bin/python ]] || ! "$VENV/bin/python" -Ic "import onnxruntime as o; assert o.__version__ == '$ORT_VERSION'" 2>/dev/null; then
        echo "setting up onnxruntime $ORT_VERSION in $VENV"
        rm -rf "$VENV"
        # System site-packages supplies Pillow and NumPy from pacman.
        python3 -m venv --system-site-packages "$VENV"
        "$VENV/bin/pip" install -q --disable-pip-version-check "onnxruntime==$ORT_VERSION"
    fi
    if ! echo "$MODEL_SHA  $MODEL" | sha256sum -c --status 2>/dev/null; then
        echo "downloading the portrait model (25 MB)"
        curl -fsSL -o "$MODEL.part" "$MODEL_URL"
        echo "$MODEL_SHA  $MODEL.part" | sha256sum -c --status || { rm -f "$MODEL.part"; warn "model checksum mismatch"; exit 1; }
        mv "$MODEL.part" "$MODEL"
    fi
fi

install -Dm755 "$HERE/refresh.sh" "$LIB/refresh.sh"
install -Dm644 "$HERE/portrait.py" "$LIB/portrait.py"
install -Dm644 "$HERE/corners.py" "$LIB/corners.py"
install -Dm644 "$HERE/chip.py" "$LIB/chip.py"
install -Dm644 "$HERE/../wordmark/glyphs.py" "$LIB/glyphs.py"
printf 'FACE=%q\nOUT=%q\nSTYLE=%q\nBACKGROUND=%q\nBLOCKS=%q\nANIMATE=%q\n' \
    "$FACE" "$OUT" "$STYLE" "${BACKGROUND:-keep}" "${BLOCKS:-144}" "${ANIMATE:-1}" > "$LIB/options.env"
install -Dm644 "$HERE/kamal-emblem.path" "$UNITS/kamal-emblem.path"
install -Dm644 "$HERE/kamal-emblem.service" "$UNITS/kamal-emblem.service"
systemctl --user daemon-reload
systemctl --user enable --now kamal-emblem.path >/dev/null 2>&1 \
    || warn "could not start kamal-emblem.path; the tint won't follow theme changes"
# A size you picked in the Hub is kept. Ryoku's default 28x14 is too small for
# a face and 40x20 (this script's old size) too wide for a split window, so
# those two are replaced.
size=$(current_size)
if [[ $(current_source) == "$SRC" && $size != "28 14" && $size != "40 20" ]]; then
    echo "Fastfetch emblem refreshed ($STYLE)"
else
    set_source "$SRC" "$WIDTH" "$HEIGHT" "$PAD_TOP"
    echo "Fastfetch emblem set ($STYLE; shows on the next fastfetch)"
fi
set_readout true
# Built after the size is settled: the corner radius depends on the width.
"$LIB/refresh.sh"
if [[ ${ANIMATE:-1} == 1 ]]; then set_renderer true; else set_renderer false; fi
