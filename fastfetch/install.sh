#!/usr/bin/env bash
# Use the account picture (~/.face) as the Fastfetch emblem: black and white,
# with the theme's primary colour in the mid-tones and the background dimmed
# (fastfetch/portrait.py). The image is generated, never committed. A user
# path unit (kamal-emblem.path) rebuilds it when Ryoku rewrites kitty's theme
# or ~/.face changes, so the tint follows the wallpaper. Safe to re-run; run as
# your normal user.
#
#   fastfetch/install.sh              install / update
#   fastfetch/install.sh --uninstall  back to Ryoku's emblem
#   STYLE=tint|pixel|photo            tinted black and white (default), dithered
#                                     grey pixels, or the photo's own colours
#   BACKGROUND=keep|dissolve|cut      keep the background, dimmed (default),
#                                     fade its edges, or cut you out of it
#
# The dimming and cut-out use MODNet (Apache-2.0), a 25 MB portrait-matting model, run by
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
WIDTH=40 HEIGHT=20    # cells; the image is square and a cell is about 1:2
PAD_TOP=2             # blank lines above it; Ryoku's 5 sits the face too low

LIB=$HOME/.local/share/caelestia-ryoku/fastfetch
UNITS=${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user
CACHE=${XDG_CACHE_HOME:-$HOME/.cache}/caelestia-ryoku
VENV=$CACHE/portrait-venv
ORT_VERSION=1.32.0
MODEL=$CACHE/modnet.onnx
MODEL_URL=https://huggingface.co/Xenova/modnet/resolve/fa2fa546052fba4c08921230a26cc69a333fca12/onnx/model.onnx
MODEL_SHA=07c308cf0fc7e6e8b2065a12ed7fc07e1de8febb7dc7839d7b7f15dd66584df9

warn() { printf '\033[1;33mwarning:\033[0m %s\n' "$*" >&2; }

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

# Long readout lines cut off at the window edge instead of wrapping to column
# 0, under the emblem, in narrow windows. $1 is true to set it, false to drop it.
set_nowrap() {
    local model
    model=$(ryoku-hub fastfetch get | python3 -Ic '
import json, sys
m = json.load(sys.stdin)
if sys.argv[1] == "true":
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
    set_nowrap false
    systemctl --user disable --now kamal-emblem.path 2>/dev/null || true
    rm -f "$UNITS/kamal-emblem.path" "$UNITS/kamal-emblem.service"
    systemctl --user daemon-reload
    rm -f "$OUT"
    rm -rf "$VENV" "$MODEL" "$LIB"
    echo "removed: Fastfetch shows Ryoku's emblem again"
    exit 0
fi

if [[ ! -f $FACE ]]; then
    warn "$FACE not found; set an account picture first. Skipping the Fastfetch emblem"
    exit 0
fi

mkdir -p "$CACHE"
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

install -Dm755 "$HERE/refresh.sh" "$LIB/refresh.sh"
install -Dm644 "$HERE/portrait.py" "$LIB/portrait.py"
install -Dm644 "$HERE/corners.py" "$LIB/corners.py"
printf 'FACE=%q\nOUT=%q\nSTYLE=%q\nBACKGROUND=%q\n' \
    "$FACE" "$OUT" "${STYLE:-tint}" "${BACKGROUND:-keep}" > "$LIB/options.env"
"$LIB/refresh.sh"
install -Dm644 "$HERE/kamal-emblem.path" "$UNITS/kamal-emblem.path"
install -Dm644 "$HERE/kamal-emblem.service" "$UNITS/kamal-emblem.service"
systemctl --user daemon-reload
systemctl --user enable --now kamal-emblem.path >/dev/null 2>&1 \
    || warn "could not start kamal-emblem.path; the tint won't follow theme changes"
# A size you picked in the Hub is kept; Ryoku's default 28x14 is too small
# for a face, so that one is bumped.
if [[ $(current_source) == "$SRC" && $(current_size) != "28 14" ]]; then
    echo "Fastfetch emblem refreshed from $FACE"
else
    set_source "$SRC" "$WIDTH" "$HEIGHT" "$PAD_TOP"
    echo "Fastfetch emblem set to your portrait (shows on the next fastfetch)"
fi
set_nowrap true
