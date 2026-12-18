#!/usr/bin/env bash
# Rebuild the Fastfetch emblem: the KAMAL circuit chip (chip.py, the default)
# or the portrait from ~/.face (portrait.py). install.sh copies this script and
# the generators to ~/.local/share/caelestia-ryoku/fastfetch, writes the chosen
# style to options.env there, and runs it once. kamal-emblem.path runs it again
# whenever Ryoku rewrites kitty's theme, so the colour follows the wallpaper.
set -euo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
CACHE=${XDG_CACHE_HOME:-$HOME/.cache}/caelestia-ryoku
CARRIER=${XDG_CACHE_HOME:-$HOME/.cache}/ryoku/matugen-carrier.json
FACE=$HOME/.face STYLE=chip BACKGROUND=keep OUT= BLOCKS=144 ANIMATE=1
# shellcheck source=/dev/null
[[ -r $HERE/options.env ]] && . "$HERE/options.env"
[[ -n $OUT ]] || exit 0

# kitty stays on the dark palette (fixes/kitty), so take the dark primary.
tint=$(python3 -Ic 'import json,sys; print(json.load(open(sys.argv[1]))["colors"]["primary"]["dark"]["hex"])' \
    "$CARRIER" 2>/dev/null || echo "#c0c0c0")
cols=$(ryoku-hub fastfetch get 2>/dev/null \
    | python3 -Ic 'import json,sys; l=json.load(sys.stdin)["logo"]; print(l["width"], l["height"])' 2>/dev/null) || cols="32 16"
read -r cols rows <<< "$cols"

if [[ $STYLE == chip ]]; then
    args=(--tint "$tint" --cols "$cols" --rows "$rows")
    if [[ $ANIMATE == 1 ]]; then
        args+=(--animate "$HERE/emblem-anim.png")
    else
        rm -f "$HERE/emblem-anim.png"
    fi
    exec python3 -I "$HERE/chip.py" "$OUT" "${args[@]}"
fi

[[ -f $FACE ]] || exit 0

args=(--background "$BACKGROUND" --blocks "$BLOCKS")
# The animation renderer.sh plays; the still OUT stays for the Hub and fallback.
if [[ $ANIMATE == 1 ]]; then
    args+=(--animate "$HERE/emblem-anim.png")
else
    rm -f "$HERE/emblem-anim.png"
fi
# Round the corners like the windows (corners.py does the cell arithmetic).
read -ra corner_args <<< "$("$CACHE/portrait-venv/bin/python" -I "$HERE/corners.py" "$cols" 2>/dev/null || true)"
args+=("${corner_args[@]}")
case $STYLE in
    tint) args+=(--tint "$tint") ;;
    photo) args+=(--photo) ;;
    pixel) ;;
    *) echo "refresh: unknown STYLE=$STYLE" >&2; exit 1 ;;
esac
"$CACHE/portrait-venv/bin/python" -I "$HERE/portrait.py" "$CACHE/modnet.onnx" "$FACE" "$OUT" "${args[@]}" >/dev/null
