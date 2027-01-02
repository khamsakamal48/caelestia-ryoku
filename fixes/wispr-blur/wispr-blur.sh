#!/usr/bin/env bash
# wispr-blur.sh -- stop Wispr Flow's status pill from counting as an open window,
# which blurred the wallpaper on every empty workspace.
# Run by wispr-blur.path after Ryoku replaces its shell files.
#   wispr-blur.sh [--undo]
set -euo pipefail

JS="${WISPR_BLUR_JS:-${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/shell/modules/desktop/WindowPresence.js}"
[[ -f $JS ]] || { echo "wispr-blur: $JS not found" >&2; exit 1; }

tmp=$(mktemp "$JS.XXXXXX")
trap 'rm -f "$tmp"' EXIT
cp -p "$JS" "$tmp"
python3 -I - "$tmp" "${1:-}" <<'PY'
import sys
path, undo = sys.argv[1], sys.argv[2] == "--undo"
old = "        count++;\n"
skip = '        if (window.appId === "wispr-flow" && window.title === "Status")\n            continue;\n'
text = open(path).read()
if text.count(old) != 1:
    sys.exit("wispr-blur: Ryoku changed how it counts windows; leaving it alone")
text = text.replace(skip, "")
open(path, "w").write(text if undo else text.replace(old, skip + old))
PY
cmp -s "$tmp" "$JS" || mv "$tmp" "$JS"
