#!/usr/bin/env bash
#
# kitty-dark.sh -- keep kitty on the dark palette while Ryoku is in light mode.
#
# Ryoku's matugen pass writes ~/.config/kitty/current-theme.conf in the live
# mode and leaves both variants in ~/.cache/ryoku/matugen-carrier.json
# (colors.<name>.dark.hex). This writes the dark variants to
# ~/.config/kitty/user.conf, which kitty.conf includes last, so it wins.
# Run by kitty-dark.path whenever current-theme.conf changes.

set -euo pipefail

CARRIER="${XDG_CACHE_HOME:-$HOME/.cache}/ryoku/matugen-carrier.json"
OUT="${XDG_CONFIG_HOME:-$HOME/.config}/kitty/user.conf"
MARK="# managed by caelestia-ryoku fixes/kitty (kitty-dark.sh)"

if [[ -e $OUT ]] && ! grep -qF "$MARK" "$OUT"; then
    echo "kitty-dark: $OUT is not ours; leaving it alone" >&2
    exit 1
fi
[[ -r $CARRIER ]] || exit 0

tmp="$OUT.tmp"
python3 -I - "$CARRIER" "$MARK" > "$tmp" <<'PY'
import json, sys
c = json.load(open(sys.argv[1]))["colors"]
d = lambda k: c[k]["dark"]["hex"]
print(sys.argv[2])
print(f"background {d('background')}")
print(f"foreground {d('foreground')}")
print(f"cursor {d('cursor')}")
print(f"cursor_text_color {d('background')}")
print(f"selection_background {d('color8')}")
print(f"selection_foreground {d('foreground')}")
for i in range(16):
    print(f"color{i} {d(f'color{i}')}")
PY
mv "$tmp" "$OUT"
pkill -USR1 -x kitty || true
